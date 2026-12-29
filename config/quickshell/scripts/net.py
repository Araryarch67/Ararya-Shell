#!/usr/bin/env python3
"""Networks for Ararya Shell Settings, through NetworkManager. Works with wpa_supplicant and with iwd below it.
  net.py serve            says what there is as JSON lines and takes orders as JSON lines on stdin, so passwords never show up in a process list
  net.py eap-config FILE  reads the file a campus gives out for eduroam (cat.eduroam.org)"""
import base64, hashlib, ipaddress, json, os, re, subprocess, sys, uuid
import xml.etree.ElementTree as ET
from pathlib import Path
import gi
gi.require_version("NM", "1.0")
from gi.repository import Gio, GLib, NM

sys.path.insert(0, str(Path(__file__).resolve().parent))
from parts.net import cable, save, vpn

HOME = Path.home()
CERTS = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "ararya/certs"
CONF = Path("/etc/NetworkManager/conf.d/90-ararya-wifi.conf")
R, S = NM.DeviceStateReason, NM.ActiveConnectionState


def say(**k): sys.stdout.write(json.dumps(k, ensure_ascii=False) + "\n"); sys.stdout.flush()
def name(raw): return bytes(raw).decode("utf-8", "replace") if raw else ""


def eap_config(path):
    """eduroam CAT profiles: XML with the method, the certificate and the names of the servers."""
    if os.path.getsize(path) > 2_000_000: raise ValueError("That file is too large")
    text = Path(path).read_text(encoding="utf-8", errors="replace")
    if "<!ENTITY" in text: raise ValueError("Not a campus file")
    root = ET.fromstring(text)
    for e in root.iter(): e.tag = e.tag.split("}")[-1]
    find = lambda at, p: (at.findtext(p) or "").strip()
    out = []
    for m in root.iter("AuthenticationMethod"):
        kind = {"25": "peap", "21": "ttls", "13": "tls", "52": "pwd", "43": "fast"}.get(find(m, "EAPMethod/Type"))
        if not kind: continue
        inner = m.find("InnerAuthenticationMethod"); way = ""
        if inner is not None:
            way = {"26": "mschapv2", "6": "gtc", "4": "md5"}.get(find(inner, "EAPMethod/Type")) or {"1": "pap", "2": "chap", "3": "mschapv2" if kind != "ttls" else "mschapv2-plain"}.get(find(inner, "NonEAPAuthMethod/Type"), "")
            if inner.find("EAPMethod") is None and way == "mschapv2": way = "mschapv2-plain"
        side, me = m.find("ServerSideCredential"), m.find("ClientSideCredential")
        cas = [c.text for c in side.findall("CA") if c.text] if side is not None else []
        servers = [s.text.strip() for s in side.findall("ServerID") if s.text] if side is not None else []
        out.append({"method": kind, "inner": way, "domain": ";".join(servers), "anonymous": find(me, "OuterIdentity") if me is not None else "", "suffix": find(me, "InnerIdentitySuffix") if me is not None else "", "cas": cas})
    if not out: raise ValueError("No way to sign in was found in it")
    best = out[0]
    ca = "system"
    if best["cas"]:
        pem = "".join("-----BEGIN CERTIFICATE-----\n" + "\n".join(re.findall(".{1,64}", re.sub(r"\s", "", c))) + "\n-----END CERTIFICATE-----\n" for c in best.pop("cas"))
        for c in re.findall(r"-----BEGIN CERTIFICATE-----(.*?)-----END", pem, re.S): base64.b64decode(c, validate=False)
        CERTS.mkdir(parents=True, exist_ok=True); f = CERTS / (hashlib.sha256(pem.encode()).hexdigest()[:16] + ".pem"); f.write_text(pem); ca = str(f)
    ssids = [s.text.strip() for s in root.iter("SSID") if s.text]
    return best | {"ca": ca, "ssids": list(dict.fromkeys(ssids)) or ["eduroam"], "campus": next((e.text.strip() for e in root.iter("DisplayName") if e.text), "")}


def security(aps):
    """What a network asks for, the best it offers."""
    F, K = getattr(NM, "80211ApFlags"), getattr(NM, "80211ApSecurityFlags")
    all_ = 0
    for a in aps: all_ |= int(a.get_wpa_flags()) | int(a.get_rsn_flags())
    if all_ & int(K.KEY_MGMT_EAP_SUITE_B_192) and not all_ & int(K.KEY_MGMT_802_1X): return "eap192"
    if all_ & int(K.KEY_MGMT_802_1X): return "eap"
    if all_ & int(K.KEY_MGMT_PSK): return "psk"
    if all_ & int(K.KEY_MGMT_SAE): return "sae"
    if all_ & int(K.KEY_MGMT_OWE): return "owe"
    return "wep" if any(int(a.get_flags()) & int(F.PRIVACY) for a in aps) else "open"


def kind_of(c):
    s = c.get_setting_wireless_security()
    if not s: return "open"
    k = s.get_key_mgmt()
    return {"wpa-eap": "eap", "wpa-eap-suite-b-192": "eap192", "wpa-psk": "psk", "sae": "sae", "owe": "owe"}.get(k, "wep")


def build(o, c=None):
    """A connection from what the form says; c is one to change."""
    new = c is None
    c = c or NM.SimpleConnection.new()
    if new:
        s = NM.SettingConnection.new(); s.props.id = o["ssid"]; s.props.uuid = str(uuid.uuid4()); s.props.type = "802-11-wireless"; c.add_setting(s)
        w = NM.SettingWireless.new(); w.props.ssid = GLib.Bytes.new(o["ssid"].encode()); w.props.mode = "infrastructure"; w.props.hidden = bool(o.get("hidden")); c.add_setting(w)
        c.add_setting(NM.SettingIP4Config(method="auto")); c.add_setting(NM.SettingIP6Config(method="auto"))
    sec = o.get("sec", "open")
    c.remove_setting(NM.SettingWirelessSecurity); c.remove_setting(NM.Setting8021x)
    if sec == "open": return c
    k = NM.SettingWirelessSecurity.new(); c.add_setting(k)
    if sec == "owe": k.props.key_mgmt = "owe"
    elif sec in ("psk", "sae"): k.props.key_mgmt = "sae" if sec == "sae" else "wpa-psk"; k.props.psk = o["password"]
    elif sec == "wep": k.props.key_mgmt = "none"; k.props.wep_key0 = o["password"]; k.props.auth_alg = "open"
    else:
        k.props.key_mgmt = "wpa-eap-suite-b-192" if sec == "eap192" else "wpa-eap"
        e, x = o["eap"], NM.Setting8021x.new(); c.add_setting(x)
        m, inner = e["method"], e.get("inner", "")
        # "auto": the network picks between the two that take a name and a password. iwd only looks at the first
        for one in (("peap", "ttls") if m == "auto" else (m,)): x.add_eap_method(one)
        if m == "auto": m, inner = "peap", "mschapv2"
        x.props.identity = e["identity"]
        if e.get("anonymous") and m in ("peap", "ttls", "fast"): x.props.anonymous_identity = e["anonymous"]
        if m == "tls":
            ok = lambda r: r if isinstance(r, bool) else r[0]
            key = e.get("key") or e["cert"]; pw = e.get("keyPassword") or ""
            if not ok(x.set_private_key(key, pw, NM.Setting8021xCKScheme.PATH, NM.Setting8021xCKFormat.UNKNOWN)): raise ValueError("The key could not be read")
            if not key.lower().endswith((".p12", ".pfx")): x.set_client_cert(e["cert"], NM.Setting8021xCKScheme.PATH, NM.Setting8021xCKFormat.UNKNOWN)
        else:
            x.props.password = e["password"]
            if m == "peap": x.props.phase2_auth = inner or "mschapv2"; x.props.phase1_peapver = e.get("peapver") or None
            elif m == "fast": x.props.phase2_auth = inner or "mschapv2"; x.props.phase1_fast_provisioning = "1"
            elif m == "ttls":
                if inner in ("mschapv2", "gtc", "md5"): x.props.phase2_autheap = inner
                else: x.props.phase2_auth = {"mschapv2-plain": "mschapv2"}.get(inner, inner) or "pap"
        ca = e.get("ca", "system")
        if m != "pwd" and ca != "none":
            if ca == "system": x.props.system_ca_certs = True
            else: x.set_ca_cert(ca, NM.Setting8021xCKScheme.PATH, NM.Setting8021xCKFormat.UNKNOWN)
            if e.get("domain"): x.props.domain_suffix_match = e["domain"]
        if e.get("tls10"): x.props.phase1_auth_flags = int(NM.Setting8021xAuthFlags.TLS_1_0_ENABLE) | int(NM.Setting8021xAuthFlags.TLS_1_1_ENABLE)
    return c


WHY = {R.NO_SECRETS: ("password", "The password was not accepted"), R.SUPPLICANT_DISCONNECT: ("password", "The network turned it down. Check the password"), R.SUPPLICANT_FAILED: ("password", "The network turned it down. Check the password"),
    R.SUPPLICANT_CONFIG_FAILED: ("settings", "These settings do not fit together"), R.SUPPLICANT_TIMEOUT: ("timeout", "The network did not answer in time"), R.SSID_NOT_FOUND: ("range", "That network is not in range"),
    R.IP_CONFIG_UNAVAILABLE: ("ip", "Connected, but it gave no address"), R.DHCP_FAILED: ("ip", "Connected, but it gave no address"), R.DHCP_ERROR: ("ip", "Connected, but it gave no address"), R.DHCP_START_FAILED: ("ip", "Connected, but it gave no address"),
    R.IP_ADDRESS_DUPLICATE: ("ip", "Another device already has that address"), R.USER_REQUESTED: ("stopped", "Stopped"), R.NEW_ACTIVATION: ("stopped", "Stopped"), R.FIRMWARE_MISSING: ("driver", "The Wi-Fi card misses its firmware"),
    R.SHARED_START_FAILED: ("share", "Sharing did not start. It needs the package dnsmasq"), R.SHARED_FAILED: ("share", "Sharing did not start. It needs the package dnsmasq")}
AGENT = Gio.DBusNodeInfo.new_for_xml("""<node><interface name="org.freedesktop.NetworkManager.SecretAgent">
<method name="GetSecrets"><arg type="a{sa{sv}}" direction="in"/><arg type="o" direction="in"/><arg type="s" direction="in"/><arg type="as" direction="in"/><arg type="u" direction="in"/><arg type="a{sa{sv}}" direction="out"/></method>
<method name="CancelGetSecrets"><arg type="o" direction="in"/><arg type="s" direction="in"/></method>
<method name="SaveSecrets"><arg type="a{sa{sv}}" direction="in"/><arg type="o" direction="in"/></method><method name="DeleteSecrets"><arg type="a{sa{sv}}" direction="in"/><arg type="o" direction="in"/></method></interface></node>""")


class Net(vpn.Vpn):
    def __init__(self):
        self.c = NM.Client.new(None)
        self.wait = 0; self.last = ""; self.trying = None; self.seen = set(); self.off = not self.c.get_nm_running(); self.anew = False
        for s in ("notify", "device-added", "device-removed", "connection-added", "connection-removed", "active-connection-added", "active-connection-removed"): self.c.connect(s, self.soon)
        self.agent()
        self.tell()
        GLib.timeout_add_seconds(12, lambda: self.scan() or True)
        GLib.timeout_add_seconds(3, lambda: self.soon() or True)
        self.scan()

    def agent(self):
        """While we connect, a wrong password comes back to our form instead of opening a window of another program."""
        try:
            bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)
            def asked(conn, sender, path, iface, method, params, call):
                if method != "GetSecrets": return call.return_value(None)
                who = params.unpack()[0].get("connection", {}).get("uuid")
                if self.trying and who == self.trying["uuid"] and params.unpack()[2] == "vpn": self.trying["ask"] = [h for h in params.unpack()[3] if not h.startswith("x-")] or ["password"]
                call.return_dbus_error("org.freedesktop.NetworkManager.SecretAgent." + ("UserCanceled" if self.trying and who == self.trying["uuid"] else "NoSecrets"), "no")
            bus.register_object("/org/freedesktop/NetworkManager/SecretAgent", AGENT.interfaces[0], asked, None, None)
            bus.call_sync("org.freedesktop.NetworkManager", "/org/freedesktop/NetworkManager/AgentManager", "org.freedesktop.NetworkManager.AgentManager", "Register", GLib.Variant("(s)", ("ararya.shell",)), None, 0, 3000, None)
            self.bus = bus
        except GLib.Error as e: print("agent:", e.message, file=sys.stderr)

    # what there is
    def soon(self, *a):
        if not self.wait: self.wait = GLib.timeout_add(250, self.tell)

    def wifi(self): return next((d for d in self.c.get_devices() if d.get_device_type() == NM.DeviceType.WIFI), None)
    def scan(self):
        d = self.wifi()
        if d and self.c.wireless_get_enabled() and not self.trying: d.request_scan_async(None, lambda s, r: self.quiet(s.request_scan_finish, r))
    @staticmethod
    def quiet(f, r):
        try: f(r)
        except GLib.Error: pass

    def mend(self):
        """a VPN that comes or goes makes NetworkManager write the name servers anew"""
        Gio.Subprocess.new([sys.executable, "-I", cable.__file__], Gio.SubprocessFlags.STDOUT_SILENCE | Gio.SubprocessFlags.STDERR_SILENCE)

    def saved(self):
        out = []
        for c in self.c.get_connections():
            s = c.get_setting_connection(); t = s.get_connection_type()
            if t in ("loopback", "bridge", "tun", "dummy", "veth", "wifi-p2p"): continue
            w, i4, i6, x = c.get_setting_wireless(), c.get_setting_ip4_config(), c.get_setting_ip6_config(), c.get_setting_802_1x()
            a = i4.get_address(0) if i4 and i4.get_num_addresses() else None
            out.append({"uuid": c.get_uuid(), "name": c.get_id(), "type": {"802-11-wireless": "wifi", "802-3-ethernet": "wired", "wireguard": "vpn", "vpn": "vpn"}.get(t, t), "vpn": t, "auto": s.get_autoconnect(), "priority": s.get_autoconnect_priority(), "last": s.get_timestamp(), "metered": int(s.get_metered()),
                "ssid": name(w.get_ssid().get_data()) if w and w.get_ssid() else "", "hotspot": bool(w and w.get_mode() == "ap"), "sec": kind_of(c) if w else "", "hidden": bool(w and w.get_hidden()),
                "mac": (w.get_cloned_mac_address() if w else (c.get_setting_wired().get_cloned_mac_address() if c.get_setting_wired() else "")) or "",
                "ip": i4.get_method() if i4 else "auto", "address": f"{a.get_address()}/{a.get_prefix()}" if a else "", "gateway": (i4.get_gateway() or "") if i4 else "", "dns": [i4.get_dns(n) for n in range(i4.get_num_dns())] if i4 else [], "ownDns": bool(i4 and i4.get_ignore_auto_dns()), "ip6": i6.get_method() if i6 else "auto",
                "tunnel": vpn.about(c) if t in ("vpn", "wireguard") else None, "eap": {"method": x.get_eap_method(0) if x.get_num_eap_methods() else "", "inner": x.get_phase2_autheap() or x.get_phase2_auth() or "", "identity": x.get_identity() or "", "anonymous": x.get_anonymous_identity() or "", "domain": x.get_domain_suffix_match() or "", "checked": bool(x.get_system_ca_certs() or x.get_ca_cert_scheme() != NM.Setting8021xCKScheme.UNKNOWN)} if x else None})
        return sorted(out, key=lambda c: -c["last"])

    def tell(self):
        self.wait = 0
        if self.off and self.c.get_nm_running(): self.anew = True      # it was turned on: the window starts us anew, so we can sign in there
        if self.anew and not self.trying: os._exit(0)
        self.off = not self.c.get_nm_running()
        c, d = self.c, self.wifi()
        saved = self.saved(); by = {}
        for s in saved:
            if s["type"] == "wifi" and not s["hotspot"]: by.setdefault(s["ssid"], s["uuid"])
        groups = {}
        if d and c.wireless_get_enabled():
            for a in d.get_access_points():
                n = name(a.get_ssid().get_data()) if a.get_ssid() else ""
                if n: groups.setdefault(n, []).append(a)
        now = d.get_active_access_point() if d else None
        ac = d.get_active_connection() if d else None
        here = name(now.get_ssid().get_data()) if now and now.get_ssid() else ""
        up = ac.get_uuid() if ac else ""
        nets = [{"ssid": n, "strength": max(a.get_strength() for a in g), "sec": security(g), "bands": sorted({2 if a.get_frequency() < 3000 else 6 if a.get_frequency() >= 5955 else 5 for a in g}), "count": len(g), "on": n == here and bool(ac) and ac.get_state() == S.ACTIVATED, "busy": n == here and bool(ac) and ac.get_state() == S.ACTIVATING, "uuid": by.get(n, "")} for n, g in groups.items()]
        nets.sort(key=lambda n: (not n["on"], not n["uuid"], -(n["strength"] // 20), n["ssid"].lower()))
        def ips(dev):
            i = dev.get_ip4_config()
            return {"address": [f"{a.get_address()}/{a.get_prefix()}" for a in i.get_addresses()], "gateway": i.get_gateway() or "", "dns": i.get_nameservers()} if i else {"address": [], "gateway": "", "dns": []}
        wired = [{"dev": x.get_iface(), "plugged": x.get_carrier(), "speed": x.get_speed(), "on": x.get_state() == NM.DeviceState.ACTIVATED, "mac": x.get_hw_address(), "uuid": x.get_active_connection().get_uuid() if x.get_active_connection() else ""} | ips(x) for x in c.get_devices() if x.get_device_type() == NM.DeviceType.ETHERNET]
        active = {a.get_uuid(): int(a.get_state()) for a in c.get_active_connections()}
        for s in saved: s["on"] = active.get(s["uuid"]) == int(S.ACTIVATED); s["busy"] = active.get(s["uuid"]) == int(S.ACTIVATING)
        for s in saved:           # not on before the other side answered
            if self.trying and self.trying.get("vpn") and s["uuid"] == self.trying["uuid"]: s["on"], s["busy"] = False, True
        state = {"off": self.off, "wifi": ({"dev": d.get_iface(), "mac": d.get_hw_address(), "speed": d.get_bitrate() // 1000, "freq": now.get_frequency() if now else 0, "bssid": now.get_bssid() if now else "", "strength": now.get_strength() if now else 0, "uuid": up, "ap": bool(int(d.get_capabilities()) & int(getattr(NM, "DeviceWifiCapabilities").AP))} | ips(d)) if d else None,
            "on": c.wireless_get_enabled(), "hard": c.wireless_hardware_get_enabled(), "nets": nets, "saved": saved, "wired": wired, "backend": "iwd" if CONF.exists() and "iwd" in CONF.read_text() else "wpa_supplicant", "iwd": os.path.exists("/usr/lib/iwd/iwd"),
            "portal": c.get_connectivity() == NM.ConnectivityState.PORTAL, "check": c.connectivity_check_get_uri() or "", "dnsmasq": bool(GLib.find_program_in_path("dnsmasq")), "openvpn": vpn.openvpn(), "nixos": os.path.exists("/etc/NIXOS"), "trying": self.trying["ssid"] if self.trying else ""}
        text = json.dumps(state, ensure_ascii=False)
        if text != self.last: self.last = text; say(state=state)
        return False

    # connecting
    def over(self, ok, why="", text=""):
        t, self.trying = self.trying, None
        if not t: return
        for o, h in t["hooks"]:
            if o.handler_is_connected(h): o.disconnect(h)
        if t["timer"]: GLib.source_remove(t["timer"])
        if t.get("vpn"): self.mend()
        if not ok and t["new"]:
            c = self.c.get_connection_by_uuid(t["uuid"])
            if c: c.delete_async(None, lambda s, r: self.quiet(s.delete_finish, r))
        elif not ok and t.get("back"):          # a new password that did not work: the old one returns
            c = self.c.get_connection_by_uuid(t["uuid"])
            if c: save.change(c, t["back"], lambda bad: None)
        say(result={"ok": ok, "ssid": t["ssid"], "why": why, "text": text, "eap": t["eap"], "checked": t["checked"], "uuid": t["uuid"], "vpn": t.get("vpn", ""), "ask": t.get("ask", [])}); self.soon()

    def follow(self, ac):
        t = self.trying
        if not t: return
        d = self.wifi()
        def state(*a):
            if not self.trying: return
            s = ac.get_state()
            if s == S.ACTIVATED: self.over(True)
            elif s in (S.DEACTIVATED, S.DEACTIVATING): GLib.timeout_add(150, fail)
        def fail():
            if not self.trying: return False
            why, text = WHY.get(R(t.get("reason", 0)), ("other", "It did not work"))
            if t["eap"] and why in ("password", "timeout") and t["checked"]: text = "Not accepted: the account, the password or the certificate check"
            self.over(False, why, text); return False
        def dev(d, new, old, reason):
            if new in (int(NM.DeviceState.FAILED), int(NM.DeviceState.NEED_AUTH)) and reason: t["reason"] = reason
            if new == int(NM.DeviceState.FAILED): fail()
        t["hooks"].append((ac, ac.connect("notify::state", state)))
        if d: t["hooks"].append((d, d.connect("state-changed", dev)))
        state()

    def begin(self, ssid, ident, new, eap=False, checked=False, back=None):
        if self.trying: self.over(False, "stopped", "Stopped")
        self.trying = {"ssid": ssid, "uuid": ident, "new": new, "eap": eap, "checked": checked, "hooks": [], "timer": 0, "back": back}
        self.trying["timer"] = GLib.timeout_add_seconds(50, self.late); self.soon()
    def late(self):
        if self.trying:
            self.trying["timer"] = 0; ident = self.trying["uuid"] if self.trying.get("vpn") else ""; self.over(False, "timeout", "The network did not answer in time")
            # a VPN would go on trying, and the next try with another password is refused
            for a in self.c.get_active_connections():
                if ident and a.get_uuid() == ident: self.c.deactivate_connection_async(a, None, lambda s, r: self.quiet(s.deactivate_connection_finish, r))
        return False

    def do_connect(self, o):
        d, old = self.wifi(), self.c.get_connection_by_uuid(o.get("uuid") or "")
        if not d: raise ValueError("There is no Wi-Fi card")
        back = save.data(old) if old else None
        conn = build(o, NM.SimpleConnection.new_clone(old) if old else None)
        conn.normalize({}); conn.verify()
        ap = next((a.get_path() for a in sorted(d.get_access_points(), key=lambda a: -a.get_strength()) if a.get_ssid() and name(a.get_ssid().get_data()) == o["ssid"]), None)
        eap = o.get("eap") or {}
        self.begin(o["ssid"], conn.get_uuid(), not old, o.get("sec", "").startswith("eap"), eap.get("ca", "system") != "none", back)
        if old: save.change(old, save.data(conn), lambda bad: self.over(False, "settings", bad) if bad else self.up(old, ap))
        else: save.join(self.c, conn, d, ap, self.joined)

    def joined(self, ac, bad): self.over(False, "settings", bad) if bad else self.follow(ac)

    def up(self, c, ap=None):
        def done(cl, r):
            try: ac = cl.activate_connection_finish(r)
            except GLib.Error as e:
                if vpn.kind(c) and self.trying:
                    let = self.trying.get("let")
                    if "unmanaged" in e.message and not let: return self.let_in(c)
                    if "not installed" in e.message and let != vpn.RESTART and vpn.openvpn(): return self.let_in(c, vpn.RESTART)
                    if "source connection" in e.message:
                        if self.under() and not self.trying.get("under"): self.trying["under"] = self.under().get_path(); return self.up(c, self.trying["under"])
                        if let != vpn.CABLE: return self.let_in(c, vpn.CABLE)
                return self.over(False, "settings", e.message)
            if not self.trying: return
            self.follow_vpn(ac, c) if vpn.kind(c) else self.follow(ac)
        t = c.get_connection_type()
        self.c.activate_connection_async(c, self.wifi() if t == "802-11-wireless" else None, ap, None, done)

    def do_up(self, o):
        c = self.c.get_connection_by_uuid(o["uuid"]); x = c.get_setting_802_1x()
        if self.trying and self.trying["uuid"] == o["uuid"]: return
        self.begin(o.get("ssid") or c.get_id(), c.get_uuid(), False, bool(x), bool(x and (x.get_system_ca_certs() or x.get_ca_cert_scheme() != NM.Setting8021xCKScheme.UNKNOWN))); self.up(c)

    def do_down(self, o):
        if self.trying and (not o.get("uuid") or self.trying["uuid"] == o.get("uuid")): self.over(False, "stopped", "Stopped")
        for a in self.c.get_active_connections():
            if a.get_uuid() == o.get("uuid"): self.c.deactivate_connection_async(a, None, lambda s, r: (self.quiet(s.deactivate_connection_finish, r), self.mend()))

    def do_forget(self, o): self.c.get_connection_by_uuid(o["uuid"]).delete_async(None, lambda s, r: self.quiet(s.delete_finish, r))
    def do_wifi(self, o): self.c.dbus_set_property(NM.DBUS_PATH, NM.DBUS_INTERFACE, "WirelessEnabled", GLib.Variant("b", o["on"]), -1, None, None)
    def do_scan(self, o): self.scan()

    def do_password(self, o):
        c = self.c.get_connection_by_uuid(o["uuid"])
        sec = "802-1x" if c.get_setting_802_1x() else "802-11-wireless-security"
        v = c.get_secrets(sec, None).unpack().get(sec, {})
        say(password={"uuid": o["uuid"], "text": v.get("psk") or v.get("password") or v.get("wep-key0") or v.get("private-key-password") or ""})

    def do_change(self, o):
        """Things of a saved network that need no password."""
        c = self.c.get_connection_by_uuid(o["uuid"]); n = NM.SimpleConnection.new_clone(c); s, i4, i6 = n.get_setting_connection(), n.get_setting_ip4_config(), n.get_setting_ip6_config()
        for setting in (x for x in ("802-11-wireless-security", "802-1x") if n.get_setting_by_name(x)):
            try: n.update_secrets(setting, c.get_secrets(setting, None))
            except GLib.Error: pass
        if "auto" in o: s.props.autoconnect = o["auto"]
        if "priority" in o: s.props.autoconnect_priority = int(o["priority"])
        if "metered" in o: s.props.metered = NM.Metered(int(o["metered"]))
        if "mac" in o:
            w = n.get_setting_wireless() or n.get_setting_wired(); w.props.cloned_mac_address = o["mac"] or None
        if "ip" in o:
            i4.clear_addresses(); i4.clear_dns(); i4.props.gateway = None
            if o["ip"] == "manual":
                try: a = ipaddress.IPv4Interface(o.get("address", "").strip() if "/" in o.get("address", "") else o.get("address", "").strip() + "/24")
                except ValueError: raise ValueError("Write the address like 192.168.1.20/24")
                i4.add_address(NM.IPAddress.new(2, str(a.ip), a.network.prefixlen))
                if (o.get("gateway") or "").strip():
                    try: i4.props.gateway = str(ipaddress.IPv4Address(o["gateway"].strip()))
                    except ValueError: raise ValueError("The router address does not look right")
            i4.props.method = o["ip"]
            for d in o.get("dns", []):
                try: i4.add_dns(str(ipaddress.IPv4Address(d)))
                except ValueError: raise ValueError(d + " is not a DNS address like 1.1.1.1")
            i4.props.ignore_auto_dns = bool(o.get("dns"))
        if "ip6" in o and i6: i6.props.method = o["ip6"]
        n.normalize({}); n.verify()
        def done(bad):
            if bad: return say(note={"ok": False, "text": bad})
            say(note={"ok": True, "text": "Saved"})
            a = next((a for a in self.c.get_active_connections() if a.get_uuid() == o["uuid"]), None)
            if a and {"ip", "ip6", "mac"} & set(o): self.c.activate_connection_async(c, a.get_devices()[0] if a.get_devices() else None, None, None, lambda s, r: self.quiet(s.activate_connection_finish, r))
        save.change(c, save.data(n), done)

    def do_hotspot(self, o):
        old = next((c for c in self.c.get_connections() if c.get_setting_wireless() and c.get_setting_wireless().get_mode() == "ap"), None)
        if not o["on"]:
            if old: self.do_down({"uuid": old.get_uuid()})
            return
        if len(o["password"]) < 8: raise ValueError("The password needs at least 8 characters")
        conn = build({"ssid": o["ssid"], "sec": "psk", "password": o["password"]})
        conn.get_setting_connection().props.id = "Hotspot"; conn.get_setting_connection().props.autoconnect = False
        conn.get_setting_wireless().props.mode = "ap"; conn.get_setting_wireless().props.band = "a" if o.get("fast") else "bg"
        k = conn.get_setting_wireless_security(); k.add_proto("rsn"); k.add_pairwise("ccmp"); k.add_group("ccmp")
        conn.get_setting_ip4_config().props.method = "shared"
        def go(*a):
            self.begin(o["ssid"], conn.get_uuid(), True)
            save.join(self.c, conn, self.wifi(), None, self.joined)
        if old: old.delete_async(None, go)
        else: go()

    def do_import(self, o):
        path = o["path"]
        if path.endswith((".eap-config", ".xml")): return say(campus=eap_config(path))
        self.add_vpn(path)
    def tell_vpn(self, ok=True, **k): say(vpn=k | {"ok": ok})

    def order(self, line):
        if self.off: return self.trouble("NetworkManager is not running, turn it on first")
        try: o = json.loads(line); getattr(self, "do_" + o["do"])(o)
        except GLib.Error as e: self.trouble(e.message)
        except (ValueError, KeyError, AttributeError, OSError, ET.ParseError, subprocess.TimeoutExpired) as e: self.trouble(str(e) if isinstance(e, (ValueError, OSError)) and not isinstance(e, json.JSONDecodeError) else "That did not work (" + type(e).__name__ + ")")
    def trouble(self, text):
        if self.trying: self.over(False, "settings", text)
        else: say(note={"ok": False, "text": re.sub(r"^802-1x\.|^802-11-wireless-security\.", "", text)})


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "eap-config": return print(json.dumps(eap_config(sys.argv[2])))
    if sys.argv[1:] != ["serve"]: sys.exit(__doc__)
    try: n = Net()
    except GLib.Error as e: say(state=None, error=e.message); sys.exit(1)
    loop = GLib.MainLoop()
    left = b""
    def read(fd, cond):
        nonlocal left
        got = os.read(0, 65536) if cond & GLib.IO_IN else b""
        if not got: loop.quit(); return False
        *lines, left = (left + got).split(b"\n")
        for l in lines: n.order(l.decode("utf-8", "replace"))
        return True
    GLib.io_add_watch(0, GLib.PRIORITY_DEFAULT, GLib.IO_IN | GLib.IO_HUP, read)
    loop.run()


if __name__ == "__main__": main()
