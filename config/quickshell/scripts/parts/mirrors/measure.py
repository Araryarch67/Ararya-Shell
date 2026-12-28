"""How fast a server really is from here: first who is near, then a piece of a real file."""
import collections, queue, socket, ssl, threading, time, urllib.request, zlib
from urllib.parse import urlsplit

MARGIN = 1.1          # a tenth faster, or it is not worth a change
NAME = {"User-Agent": "mirror-test/1.0"}
def host(u): return urlsplit(u).hostname or ""


def text(url, most=8_000_000):
    with urllib.request.urlopen(urllib.request.Request(url, headers=NAME | {"Accept-Encoding": "gzip"}), timeout=12) as r:
        b = r.read(most); b = zlib.decompressobj(31).decompress(b, most) if r.headers.get("Content-Encoding") == "gzip" else b
        return b.decode("utf-8", "replace")


def knock(u):
    """seconds until it opens the door. Its name is looked up before the clock starts"""
    p = urlsplit(u)
    try:
        kind, _, _, _, at = socket.getaddrinfo(p.hostname, p.port or (443 if p.scheme == "https" else 80), type=socket.SOCK_STREAM)[0]
        with socket.socket(kind, socket.SOCK_STREAM) as s: s.settimeout(1.5); t = time.monotonic(); s.connect(at); return time.monotonic() - t
    except (OSError, UnicodeError): return None


def near(urls, n, long=6):
    """the first n that open the door, at most two of one owner. Who takes longer than all others together is not waited for"""
    one, got = {}, queue.Queue()
    for u in urls: one.setdefault(host(u), u)
    todo = queue.SimpleQueue(); [todo.put(u) for u in one.values()]
    def work():
        while True:
            try: u = todo.get_nowait()
            except queue.Empty: return
            got.put((knock(u), u))
    for _ in range(min(64, len(one))): threading.Thread(target=work, daemon=True).start()
    took, end = [], time.monotonic() + long
    for _ in one:
        try: t, u = got.get(timeout=max(0.01, end - time.monotonic()))
        except queue.Empty: break
        if t is not None: took.append((t, u))
    out, owner = [], collections.Counter()
    for _, u in sorted(took):
        o = ".".join(host(u).split(".")[-2:]); owner[o] += 1
        if owner[o] <= 2 or o.replace(".", "").isdigit(): out.append(u)
    return out[:n]


def speed(url, most, long):
    """bytes a second, 0 when it does not have the file. Stops after so many bytes or seconds, so little is downloaded"""
    got, t = 0, time.monotonic()
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers=NAME | {"Range": f"bytes=0-{most - 1}"}), timeout=4) as r:
            while got < most and time.monotonic() - t < long:
                d = r.read1(65536)
                if not d: break
                got += len(d)
    except (OSError, ssl.SSLError, ValueError): return 0
    return round(got / max(time.monotonic() - t, 0.001)) if got > 20_000 else 0
