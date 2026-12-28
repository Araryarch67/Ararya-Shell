"""VPN connections: adding a file, signing in, and finding out whether the other side really answers."""
import json, os, re, shutil, socket, subprocess, tempfile, time
from pathlib import Path
import gi
gi.require_version("NM", "1.0")
from gi.repository import Gio, GLib, NM
from . import save

S, W = NM.ActiveConnectionState, NM.ActiveConnectionStateReason
WHY = {W.LOGIN_FAILED: ("login", "The VPN did not accept the name or the password"), W.NO_SECRETS: ("login", "The VPN asks for a password"), W.CONNECT_TIMEOUT: ("timeout", "The VPN server does not answer"),
    W.SERVICE_START_FAILED: ("plugin", "The VPN program did not start"), W.SERVICE_START_TIMEOUT: ("plugin", "The VPN program did not start"), W.SERVICE_STOPPED: ("server", "The VPN server ended the connection, or did not answer"), W.IP_CONFIG_INVALID: ("server", "The VPN server gave no usable address"),
    W.USER_DISCONNECTED: ("stopped", "Stopped"), W.DEVICE_DISCONNECTED: ("internet", "There is no internet to reach the VPN server")}
WIREGUARD = "wireguard"


def kind(c):
    t = c.get_connection_type(); v = c.get_setting_vpn()
    return WIREGUARD if t == WIREGUARD else v.get_service_type().rsplit(".", 1)[-1] if v else ""
def openvpn():
    """also where our library comes from Nix, and only looks in its own folder"""
    return any(p.get_service().endswith(".openvpn") for p in NM.VpnPluginInfo.list_load()) or any(f for d in ("usr/lib", "usr/lib64", "usr/local/lib", "etc") for f in Path("/", d, "NetworkManager/VPN").glob("*openvpn*.name")) \
        or any(Path("/usr/lib").glob("*-linux-gnu*/NetworkManager/VPN/*openvpn*.name"))
def about(c):
    """what the window needs to know: which kind, the account, and whether a password is still missing"""
    v = c.get_setting_vpn()
    if not v: return {"kind": kind(c), "user": "", "account": False, "ask": False}
    account = kind(c) == "openvpn" and v.get_data_item("connection-type") in ("password", "password-tls")
    flags = v.get_data_item("password-flags") or "0"
    return {"kind": kind(c), "user": v.get_data_item("username") or "", "account": account, "ask": account and (flags != "0" or not v.get_data_item("username"))}


def what(path):
    text = Path(path).read_text(errors="replace")[:200_000]
    if re.search(r"^\s*\[Interface\]", text, re.M | re.I): return WIREGUARD
    if re.search(r"^\s*(remote|client|<connection>)\b", text, re.M) or path.endswith(".ovpn"): return "openvpn"
    raise ValueError("This is neither a WireGuard nor an OpenVPN file")
def nm(*a): return subprocess.run(["nmcli", *a], capture_output=True, text=True, timeout=25, env=os.environ | {"LC_ALL": "C.UTF-8"})
def short(name, taken):
    """WireGuard names its network card after the file, and the kernel takes 15 plain letters"""
    n = re.sub(r"[^A-Za-z0-9_-]+", "-", name).strip("-")[:15] or "vpn"; i = 1; one = n
    while one in taken: i += 1; one = f"{n[:15 - len(str(i))]}{i}"
    return one


def rx(dev):
    try: return int(Path(f"/sys/class/net/{dev}/statistics/rx_bytes").read_text())
    except (OSError, ValueError): return 0
def poke(dev, to):
    """WireGuard only calls the server when there is something to send"""
    for a in to:
        try:
            with socket.socket(socket.AF_INET6 if ":" in a else socket.AF_INET, socket.SOCK_DGRAM) as s: s.setsockopt(socket.SOL_SOCKET, socket.SO_BINDTODEVICE, dev.encode()); s.sendto(b"\0", (a, 9))
        except OSError: pass


# some systems, such as Ubuntu for servers, keep all but Wi-Fi away from NetworkManager
# with a cable that another program holds: NetworkManager only looks on there, and an OpenVPN can go through it
CABLE = """printf '%s\\n' '# Written by Ararya Shell Settings, for VPNs' '[main]' 'no-auto-default=*' '[keyfile]' 'unmanaged-devices+=except:type:wireguard;except:type:tun;except:type:ethernet' '[device-ararya-cable]' 'match-device=type:ethernet' 'managed=1' > /etc/NetworkManager/conf.d/92-ararya-vpn.conf
nmcli general reload conf || exit
# netplan says it in udev as well, which only this overrules without a restart
LC_ALL=C nmcli -t -f DEVICE,TYPE,STATE device | sed -n 's/:ethernet:unmanaged$//p' | while read -r d; do nmcli device set "$d" managed yes; done"""
# the package came after NetworkManager had started, and not every system tells it
RESTART = """PATH=$PATH:/usr/sbin:/sbin:/usr/local/lib/ararya/services
systemctl restart NetworkManager || exit
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do LC_ALL=C nmcli -t -f STATE general 2>/dev/null | grep -q ^connected && break; sleep 1; done"""
LET_IN = """printf '%s\\n' '# Written by Ararya Shell Settings, for VPNs' '[keyfile]' 'unmanaged-devices+=except:type:wireguard;except:type:tun' > /etc/NetworkManager/conf.d/92-ararya-vpn.conf
nmcli general reload conf"""


class Vpn:
    """Part of Net in net.py"""
    WAIT = 12           # seconds a WireGuard server has to answer

    def add_vpn(self, path):
        k = what(path); label = re.sub(r"\.(conf|ovpn)$", "", Path(path).name)
        if k == "openvpn" and not openvpn(): return say_plugin(self)
        with tempfile.TemporaryDirectory(prefix="ararya-vpn-") as t:       # only we can look into it, the file has the key
            if k == WIREGUARD:
                taken = {n for _, n in socket.if_nameindex()} | {c.get_interface_name() for c in self.c.get_connections()}
                f = Path(t) / (short(label, taken) + ".conf"); shutil.copyfile(path, f); path = str(f)
            r = nm("connection", "import", "type", k, "file", path)
        if r.returncode: raise ValueError(re.sub(r"^Error: (failed to import '[^']*': )?", "", (r.stderr.strip().splitlines() or ["The file could not be read"])[0])[:200])
        ident = re.search(r"\(([0-9a-f-]{36})\)", r.stdout)[1]
        # it waits for its switch, and its name servers are asked the plain way: they are inside the tunnel
        nm("connection", "modify", ident, "connection.autoconnect", "no", "connection.id", label); nm("connection", "modify", ident, "connection.dns-over-tls", "no")
        if k == WIREGUARD: nm("connection", "down", ident)
        self.tell_vpn(added=ident, text=f"{label} is added. Its switch connects it")

    def do_login(self, o):
        """name and password, or the password of the key; then it connects"""
        c = self.c.get_connection_by_uuid(o["uuid"])
        if not c: return self.trouble("This VPN is not there anymore")
        n = NM.SimpleConnection.new_clone(c)
        try: n.update_secrets("vpn", c.get_secrets("vpn", None))
        except GLib.Error: pass
        v = n.get_setting_vpn()
        if o.get("user"): v.add_data_item("username", o["user"].strip())
        for key, name in (("password", "password"), ("key", "cert-pass")):
            if o.get(key): v.add_secret(name, o[key]); v.set_secret_flags(name, NM.SettingSecretFlags.NONE)
        save.change(c, save.data(n), lambda bad: self.trouble(bad) if bad else self.do_up({"uuid": o["uuid"]}))

    def under(self):
        """a connection that a VPN can go through, where NetworkManager itself holds none"""
        return next((a for a in self.c.get_active_connections() if a.get_state() == S.ACTIVATED and a.get_connection_type() in ("802-3-ethernet", "802-11-wireless")), None)

    def let_in(self, c, script=LET_IN):
        """asks for the password once, and tries again"""
        t = self.trying; t["let"] = script
        if t["timer"]: GLib.source_remove(t["timer"])
        t["timer"] = GLib.timeout_add_seconds(150, self.late)
        def again():
            if self.trying is not t: return False
            now = self.c.get_connection_by_uuid(t["uuid"])          # after a restart it is another one
            if now: self.up(now)
            return not now
        def ended(p, r):
            try: p.wait_check_finish(r)
            except GLib.Error: return self.trying is t and self.over(False, "settings", "NetworkManager may not touch VPNs on this system, so nothing was changed")
            GLib.timeout_add(2500, again)
        Gio.Subprocess.new([*(os.environ.get("ARARYA_ROOT") or "pkexec").split(), "sh", "-c", script], Gio.SubprocessFlags.STDOUT_SILENCE | Gio.SubprocessFlags.STDERR_SILENCE).wait_check_async(None, ended)

    def follow_vpn(self, ac, c):
        t = self.trying; t["vpn"] = kind(c)
        def state(a, new, reason):
            if self.trying is not t: return
            if new == int(S.ACTIVATED): self.answered(ac, c) if t["vpn"] == WIREGUARD else self.over(True)
            elif new in (int(S.DEACTIVATED), int(S.DEACTIVATING)):
                if new == int(S.DEACTIVATING) and reason not in set(map(int, WHY)): return          # why comes with the last step
                why, text = WHY.get(W(reason), ("server", "The VPN server ended the connection. Check the name and the password") if about(c)["account"] else ("other", "The VPN did not connect"))
                if t.get("ask"): why = "login"
                self.over(False, why, text)
        t["hooks"].append((ac, ac.connect("state-changed", state))); state(ac, int(ac.get_state()), int(ac.get_state_reason()))

    def answered(self, ac, c):
        """NetworkManager calls a WireGuard tunnel connected as soon as it exists. It is when something came back"""
        t = self.trying
        if t.get("probe"): return
        t["probe"] = True; end = time.monotonic() + self.WAIT; dev = ac.get_devices()[0].get_iface() if ac.get_devices() else c.get_interface_name(); n = [0]
        w = c.get_setting_by_name("wireguard"); ranges = [p.get_allowed_ip(i, "") for p in (w.get_peer(j) for j in range(w.get_peers_len())) for i in range(p.get_allowed_ips_len())]
        i4 = ac.get_ip4_config(); to = [*(i4.get_nameservers() if i4 else []), *(("1.1.1.1" if "." in r else "2606:4700:4700::1111") if r.endswith("/0") else r.split("/")[0] for r in ranges if r)][:6]
        def look():
            if self.trying is not t: return False
            if rx(dev) > 0: self.over(True); return False
            if time.monotonic() > end:
                self.over(False, "timeout", "The VPN server does not answer, so it is off again and the internet goes the usual way")
                self.c.deactivate_connection_async(ac, None, lambda s, r: self.quiet(s.deactivate_connection_finish, r)); return False
            if n[0] % 8 == 0: poke(dev, to)
            n[0] += 1; return True
        if look(): GLib.timeout_add(250, look)


def say_plugin(net): net.tell_vpn(plugin="networkmanager-openvpn", ok=False, text="OpenVPN files need one more package")
