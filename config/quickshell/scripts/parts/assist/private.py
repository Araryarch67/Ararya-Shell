"""What must not leave this computer: hide() takes it out of every text."""
import getpass, ipaddress, os, re, socket
from .base import HOME, sh

ANSI = re.compile(r"\x1b\[[0-9;?]*[ -/]*[@-~]|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)|\x1b[@-_]|[\x00-\x08\x0b-\x1f\x7f]")
RULES = [
    (r"-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?(-----END [A-Z ]*PRIVATE KEY-----|$)", "[private key]"),
    (r"\b(AIza[\w-]{20,}|AQ\.[\w-]{20,}|gh[pousr]_\w{20,}|github_pat_\w{20,}|glpat-[\w-]{16,}|hf_\w{20,}|npm_\w{20,}|ya29\.[\w-]{20,}|dckr_pat_[\w-]{16,}|base64:[\w+/=]{40,}|[MNO][\w-]{23,27}\.[\w-]{6}\.[\w-]{27,}|[sr]k[-_](?:live|test)_\w{10,}|sk-[\w-]{16,}|xox[abprs]-[\w-]{10,}|AKIA[0-9A-Z]{16}|eyJ[\w-]{10,}\.[\w-]{10,}\.[\w-]*)", "[token]"),
    (r"(?i)\b(bearer|basic)\s+[\w.+/=~-]{12,}", r"\1 [token]"),
    (r"(\w+://)[^\s/@:]*:[^\s/@]+@", r"\1[login]@"),
    (r"(?i)([?&](?:key|sig|signature|auth|code|access|session|sid|pass)=)[^\s&#\"']+", r"\1[hidden]"),
    (r"(?i)(\bidentified\s+by\s+)('[^'\n]*'|\"[^\"\n]*\")", r"\1[hidden]"),
    (r"""(?ix)((?:[\w.-]*(?:password|passwd|passphrase|(?<![a-z])pwd(?=\s*=\S)|(?<![a-z])pass(?=\s*=)|_pass(?=\s*=)|secret|api[_-]?key|token|psk|cookie|credential)[\w-]*)["']?\s*(?:=|:)\s*)(?!\[)("[^"\n]*"|'[^'\n]*'|[^\s,;]+)""", r"\1[hidden]"),
    (r"\b[\w.+-]+@[\w-]+(?:\.[\w-]+)*\.(?!service|socket|target|timer|slice|scope|mount|path|device)[a-zA-Z]{2,}\b", "[email]"),
    (r"\b(?:[0-9a-fA-F]{2}[:_-]){5}[0-9a-fA-F]{2}\b", "[address]"),
    (r"(?<![\d.v-])(?!127\.|0\.0\.0\.0|255\.)(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)(?![\d.-])", "[ip]"),
    (r"(?i)((?:ssid|connection|serial(?: ?number)?)['\"]?\s*[:=]\s*)(?!\[)('[^'\n]*'|\"[^\"\n]*\"|[^\s,;]+)", r"\1[hidden]"),
]
RULES = [(re.compile(a), b) for a, b in RULES]

def six(m):
    try: return m[0] if ipaddress.IPv6Address(m[0]).is_loopback else "[ip]"
    except ValueError: return m[0]

_names = None

def names():
    """Your name, this computer's name and the Wi-Fi networks it knows."""
    global _names
    if _names is None:
        import pwd
        me = pwd.getpwuid(os.getuid()); full = me.pw_gecos.split(",")[0].strip(); _names = []
        for row in sh("nmcli", "-t", "-f", "TYPE,NAME", "connection").splitlines():
            kind, _, n = row.partition(":"); n = n.replace("\\:", ":")
            if "wireless" in kind or "vpn" in kind or "wireguard" in kind: _names.append((n, "[network]"))
        for row in sh("bluetoothctl", "devices", t=4).splitlines():
            if row.startswith("Device ") and len(row.split(" ", 2)) == 3: _names.append((row.split(" ", 2)[2], "[bluetooth device]"))
        host = socket.gethostname()
        _names += [(full, "[name]"), (host if host not in ("archlinux", "arch", "localhost") else "", "[computer]")]
        _names = sorted(((n, w) for n, w in _names if len(n) > 2), key=lambda x: -len(x[0]))
    return _names

def hide(s):
    s = ANSI.sub("", s).replace(str(HOME), "~"); me = getpass.getuser()
    for n, w in names(): s = re.sub(rf"(?<!\w){re.escape(n)}(?!\w)", w, s)
    for a, b in RULES: s = a.sub(b, s)
    s = re.sub(r"(?<![\w:.])(?=[0-9a-fA-F:]*:[0-9a-fA-F]*:)[0-9a-fA-F:]{5,39}(?![\w:])", six, s)
    if len(me) > 2: s = re.sub(rf"(?i)(?<![A-Za-z0-9]){re.escape(me)}(?![A-Za-z0-9])(?![ -]?(?:shell|settings|hub|store|dev|disks|fonts|monitor|updates|assistant|lock|restore|backup|phone|arcade|emulator|gemini)\b)", "user", s)
    return s
