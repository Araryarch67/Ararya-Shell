"""Fetching one large file, with its progress on the screen."""
import hashlib, time, urllib.request
from .base import Bad, BIG, say

def safe(url, host=""):
    """https, and only from that house. A server on this computer is for the tests"""
    p = urllib.request.urlparse(url)
    return p.scheme == "http" and p.hostname == "127.0.0.1" or p.scheme == "https" and (not host or p.hostname == host or (p.hostname or "").endswith("." + host))

def load(url, to, size=0, kind="sha512", host=""):
    """into the file `to`; answers its checksum. Without a size, the one the server tells counts"""
    if not safe(url, host): raise Bad("Not a safe address")
    sha, n, shown, t0 = hashlib.new(kind, usedforsecurity=False), 0, 0.0, time.time()
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Ararya-Shell"}), timeout=30) as web, open(to, "wb") as out:
            if not safe(web.geturl(), host): raise Bad("Not a safe address")
            size = size or int(web.headers.get("Content-Length") or 0)
            if not 0 < size <= BIG: raise Bad("Not a safe download")
            while b := web.read(1 << 18):
                out.write(b); sha.update(b); n += len(b)
                if n > size + 1000: raise Bad("The file is larger than it should be")
                if time.time() - shown > 0.4: shown = time.time(); say(step="load", part=n / size, speed=n / max(0.1, shown - t0))
    except OSError: raise Bad("The download stopped. Check the internet connection")
    if n < size: raise Bad("The download stopped halfway. Try again")
    return sha.hexdigest()
