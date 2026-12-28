#!/usr/bin/env python3
"""The look of Ararya Shell in Firefox: on FONT [clean] | off | state | gemini on | gemini off
clean also puts away what has nothing to do with browsing: widgets, stories, ads, VPN, promotions, reports, and AI except the chatbot in the sidebar.
gemini on | off installs the add-on in assets/firefox-gemini, our own AI chat in the sidebar, and puts away Firefox's chatbot. Asks for the
password: Firefox on Arch takes add-ons without Mozilla's signature only from its own folder.
Works in every Firefox profile. Your own userChrome.css, userContent.css and user.js stay, ours is added to them."""
import io, json, os, re, shutil, signal, subprocess, sys, tempfile, time, zipfile
from configparser import ConfigParser, Error
from pathlib import Path

HOME = Path.home()
OURS = Path(__file__).resolve().parent.parent / "assets/firefox"
ROOTS = [Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "mozilla/firefox", HOME / ".mozilla/firefox", HOME / "snap/firefox/common/.mozilla/firefox", HOME / ".var/app/org.mozilla.firefox/.mozilla/firefox", HOME / ".var/app/org.mozilla.firefox/config/mozilla/firefox"]
OPEN, CLOSE = "// Ararya Shell: lets Firefox read chrome/userChrome.css", "// Ararya Shell: end"
WHEEL = "// Ararya Shell: Settings > Date and system > Mouse"
LOOK = {"toolkit.legacyUserProfileCustomizations.stylesheets": (True, False)}
ADDON, FIREFOX = "browser/extensions/gemini@ararya.shell.xpi", next((p for p in map(Path, ("/usr/lib/firefox", "/usr/lib64/firefox", "/usr/lib/firefox-esr")) if p.is_dir()), Path("/usr/lib/firefox"))
# with our own AI chat, Firefox's chatbot goes. The first one makes Firefox look for add-ons in its folder at every start, not only after an update
OWN = {"extensions.startupScanScopes": (4, 0), "browser.ml.chat.enabled": (False, True), "browser.ml.chat.menu": (False, True), "browser.ml.chat.shortcuts": (False, True), "browser.ml.chat.page": (False, True), "browser.ai.control.sidebarChatbot": ("blocked", "available")}
N, U = "browser.newtabpage.activity-stream.", "browser.urlbar."
# what to set, and what Firefox has by itself, for putting it back
CLEAN = {
    N + "widgets.enabled": (False, True), N + "widgets.system.enabled": (False, True), N + "showWeather": (False, True), N + "feeds.section.topstories": (False, True), N + "feeds.section.highlights": (False, False),
    N + "showSponsored": (False, True), N + "showSponsoredTopSites": (False, True), N + "showSponsoredCheckboxes": (False, True), N + "default.sites": ("", None), N + "discoverystream.promoCard.enabled": (False, True), N + "telemetry": (False, True),
    N + "asrouter.userprefs.cfr.addons": (False, True), N + "asrouter.userprefs.cfr.features": (False, True), "browser.topsites.contile.enabled": (False, True), "messaging-system.askForFeedback": (False, True),
    U + "suggest.trending": (False, True), U + "suggest.weather": (False, True), U + "suggest.yelp": (False, True), U + "suggest.yelpRealtime": (False, True), U + "suggest.sports": (False, True), U + "suggest.importantDates": (False, True), U + "suggest.realtimeOptIn": (False, True),
    U + "suggest.addons": (False, True), U + "suggest.mdn": (False, True), U + "suggest.amp": (False, True), U + "suggest.wikipedia": (False, True), U + "suggest.quicksuggest.all": (False, False), U + "suggest.quicksuggest.sponsored": (False, False), U + "suggest.temporal": (False, True),
    "browser.ai.control.default": ("blocked", "available"), "browser.ai.control.translations": ("available", "default"), "browser.ai.control.sidebarChatbot": ("available", "default"), "browser.ml.chat.enabled": (True, True), "browser.ml.chat.menu": (True, True), "browser.ml.linkPreview.enabled": (False, True), "browser.tabs.groups.smart.enabled": (False, True), "browser.smartwindow.enabled": (False, False),
    "browser.search.visualSearch.featureGate": (False, True), "browser.ipProtection.enabled": (False, False), "browser.vpn_promo.enabled": (False, True), "browser.promo.pin.enabled": (False, True), "browser.promo.relay.enabled": (False, True), "browser.promo.focus.enabled": (False, True),
    "browser.contentblocking.report.show_mobile_app": (False, True), "browser.contentblocking.report.hide_vpn_banner": (True, False), "browser.preferences.moreFromMozilla": (False, True), "browser.discovery.enabled": (False, True), "extensions.htmlaboutaddons.recommendations.enabled": (False, True), "browser.uitour.enabled": (False, True),
    "identity.fxaccounts.toolbar.pxiToolbarEnabled": (False, True), "browser.toolbars.share-button.enabled": (False, True),
    "app.shield.optoutstudies.enabled": (False, True), "app.normandy.enabled": (False, True), "datareporting.healthreport.uploadEnabled": (False, True), "datareporting.usage.uploadEnabled": (False, True), "browser.crashReports.unsubmittedCheck.autoSubmit2": (False, False),
}
def ask(label, value): return json.dumps({"label": label, "value": value, "targeting": "contentType == 'page'"})
CLEAN |= {
    # the chatbot in the sidebar knows the open page: right-click on it, or the button below the chat
    "browser.ml.chat.page": (True, True), "browser.ml.chat.sidebar": (True, True), "browser.ml.chat.shortcuts": (True, True), "browser.ml.chat.page.menuBadge": (False, True), "browser.ml.chat.page.footerBadge": (False, True),
    "browser.ml.chat.prompts.20": (ask("Ask about this page", "Read %pageUrl% and tell me in one sentence what it is about. Then I will ask questions about it."), None),
    "browser.ml.chat.prompts.21": (ask("Key points", "List the key points of %pageUrl% as short bullets."), None),
    "browser.ml.chat.prompts.22": (ask("Explain it simply", "Explain %pageUrl% in simple words, as if I were new to the topic."), None),
    # names of websites are asked at Cloudflare, encrypted. 2: where that is blocked, for example on a login page of a Wi-Fi, the network answers
    "network.trr.mode": (2, 0), "network.trr.uri": ("https://mozilla.cloudflare-dns.com/dns-query", ""),
}
ACCOUNT = {"identity.fxaccounts.toolbar.enabled": (False, True)}       # only where nobody is signed in
IMPORT = '@import url("ararya/{}"); /* Ararya Shell */\n'


def profiles():
    found = []
    for root in ROOTS:
        ini = ConfigParser(interpolation=None, strict=False)
        try: ini.read(root / "profiles.ini", encoding="utf-8")
        except (Error, OSError, UnicodeDecodeError): continue
        for s in ini.sections():
            if not s.startswith("Profile") or not ini[s].get("Path"): continue
            p = root / ini[s]["Path"] if ini[s].get("IsRelative", "1") == "1" else Path(ini[s]["Path"])
            if p.is_dir() and p not in found: found.append(p)
    return found


def read(p):
    try: return p.read_text(encoding="utf-8")
    except FileNotFoundError: return ""


def write(p, text):
    if read(p) == text and p.exists(): return False
    if not text.strip():
        p.unlink(missing_ok=True); return True
    p.parent.mkdir(parents=True, exist_ok=True)
    tmp = p.with_name(p.name + ".ararya"); tmp.write_text(text, encoding="utf-8"); tmp.replace(p.resolve())     # a linked file stays a link
    return True


def clean(text, name): return text.replace(IMPORT.format(name), "")
def plain(text): return re.sub(re.escape(OPEN) + r".*?" + re.escape(CLOSE) + r"\n?", "", text, flags=re.S)


def block(prefs, col):
    rows = "".join(f'user_pref("{k}", {json.dumps(v[col])});\n' for k, v in prefs.items() if v[col] is not None)
    return f"{OPEN}\n{rows}{CLOSE}\n" if rows else ""


def running(p):
    """Firefox keeps a link named lock while the profile is open: address:+process."""
    try: pid = os.readlink(p / "lock").rsplit("+", 1)[1]
    except (OSError, IndexError): return False
    return os.path.exists(f"/proc/{pid}")


def on(font, tidy):
    if not profiles() and shutil.which("firefox"): first()
    font = re.sub(r'["\\{}<>;\n]', "", font)
    changed = 0
    for p in profiles():
        for f in OURS.glob("*.css"):
            changed += write(p / "chrome/ararya" / f.name, f.read_text(encoding="utf-8").replace("%FONT%", font) if tidy or f.name != "clean.css" else "/* off */\n")
        for name in ("userChrome.css", "userContent.css"):
            f = p / "chrome" / name; changed += write(f, IMPORT.format(name) + clean(read(f), name))
        f = p / "user.js"; mine = plain(read(f)); gone = {} if tidy else {k: v for k, v in (CLEAN | ACCOUNT).items() if OPEN in read(f) and f'"{k}"' in read(f)}
        prefs = dict(LOOK) | (CLEAN if tidy else {}) | (ACCOUNT if tidy and not (p / "signedInUser.json").exists() else {})
        rows = block(prefs, 0) if not gone else block(prefs, 0).replace(CLOSE + "\n", "") + block(gone, 1).replace(OPEN + "\n", "")
        changed += write(f, mine + ("\n" if mine and not mine.endswith("\n") else "") + rows)
    return changed


def wheel(paste):
    """wheel.py: a click with the wheel pastes, or not. Read when Firefox starts. A line of your own in user.js stays in charge"""
    for p in profiles():
        f = p / "user.js"; old = read(f); mine = "".join(l for l in old.splitlines(True) if WHEEL not in l)
        if '"middlemouse.paste"' not in mine: mine += ("\n" if mine and not mine.endswith("\n") else "") + f'user_pref("middlemouse.paste", {json.dumps(paste)}); {WHEEL}\n'
        write(f, mine)


def off():
    for p in profiles():
        for name in ("userChrome.css", "userContent.css"):
            f = p / "chrome" / name
            if f.exists(): write(f, clean(read(f), name))
        shutil.rmtree(p / "chrome/ararya", ignore_errors=True)
        if (p / "chrome").is_dir() and not any((p / "chrome").iterdir()): (p / "chrome").rmdir()
        f, old = p / "user.js", read(p / "user.js")
        if OPEN not in old: continue
        mine = {k: v for k, v in (LOOK | CLEAN | ACCOUNT).items() if f'"{k}"' in old}
        if running(p): write(f, plain(old) + block(mine, 1))        # it writes its settings when it closes; this puts them back at the next start
        else:
            write(f, plain(old)); js = p / "prefs.js"
            if js.exists(): write(js, "".join(l for l in read(js).splitlines(True) if not any(l.startswith(f'user_pref("{k}",') for k in mine)))


def packed():
    """The add-on as one file, the same bytes every time."""
    out = io.BytesIO(); src = OURS.parent / "firefox-gemini"
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for f in sorted(src.iterdir()): z.writestr(zipfile.ZipInfo(f.name, (2026, 1, 1, 0, 0, 0)), f.read_bytes(), zipfile.ZIP_DEFLATED)
    return out.getvalue()


def chatbot(own):
    """Firefox's own chatbot makes room, or comes back."""
    for p in profiles():
        f = p / "user.js"; old = read(f)
        if not own and "extensions.startupScanScopes" not in old: continue
        keep = "".join(l for l in old.splitlines(True) if not (l.startswith("user_pref(") and l.split('"')[1] in OWN)); rows = block(OWN, 0 if own else 1)
        if not own: rows = rows.replace('"extensions.startupScanScopes", 0', '"extensions.startupScanScopes", 4')      # it has to notice that the add-on is gone
        write(f, keep.replace(CLOSE + "\n", rows.replace(OPEN + "\n", "")) if OPEN in keep else keep + ("\n" if keep and not keep.endswith("\n") else "") + rows)


def gemini():
    try: return "on" if (FIREFOX / ADDON).read_bytes() == packed() else "old"
    except OSError: return "off" if (FIREFOX / "browser").is_dir() else "none"


def gemini_set(want):
    if want:
        with tempfile.NamedTemporaryFile(suffix=".xpi") as f:
            f.write(packed()); f.flush()
            ok = subprocess.run(["pkexec", "install", "-Dm644", f.name, str(FIREFOX / ADDON)], stdin=subprocess.DEVNULL).returncode == 0
    else: ok = subprocess.run(["pkexec", "rm", "-f", str(FIREFOX / ADDON)], stdin=subprocess.DEVNULL).returncode == 0
    if ok: chatbot(want)
    return ok


def first():
    """Firefox makes its profile when it first starts, so start it once without a window."""
    run = subprocess.Popen(["firefox", "--headless", "about:blank"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    for _ in range(60):
        time.sleep(0.25)
        if any((p / "prefs.js").exists() for p in profiles()) or run.poll() is not None: break
    try: os.killpg(run.pid, signal.SIGTERM); run.wait(8)
    except (ProcessLookupError, subprocess.TimeoutExpired): pass


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "state"
    own = gemini() in ("on", "old")
    if what == "on": print(json.dumps({"changed": on(sys.argv[2] if len(sys.argv) > 2 else "Space Grotesk", "clean" in sys.argv[3:]), "profiles": len(profiles())}))
    elif what == "off": off()
    elif what == "gemini" and sys.argv[2:] in (["on"], ["off"]): sys.exit(0 if gemini_set(sys.argv[2] == "on") else 1)
    else: print(json.dumps({"installed": bool(shutil.which("firefox")), "gemini": gemini(), "profiles": len(profiles())}))
    if own and what in ("on", "off"): chatbot(True)
