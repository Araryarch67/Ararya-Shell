#!/usr/bin/env python3
"""The words of a song.  lyrics.py TITLE ARTIST ALBUM SECONDS [URL OF THE FILE]
Prints {"source", "synced", "lines": [{"at": seconds, "text"}]} or {"error"}.
Looks beside the file first, then at LRCLIB, then at Better Lyrics (its own, KuGou and QQ Music). What it finds stays in the cache."""
import hashlib, json, os, re, sys, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path
from xml.etree import ElementTree

CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "ararya/lyrics"
LRCLIB = os.environ.get("ARARYA_LRCLIB", "https://lrclib.net"); BETTER = os.environ.get("ARARYA_BETTER", "https://api.betterlyrics.org")
STAMP = re.compile(r"\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]")


def lrc(text):
    out = []; shift = 0
    for l in text.splitlines()[:3000]:
        if m := re.match(r"\s*\[offset:\s*([+-]?\d+)\s*\]", l): shift = int(m[1]) / 1000; continue
        at = [int(m[1]) * 60 + int(m[2]) + (float("0." + m[3]) if m[3] else 0) for m in STAMP.finditer(l)]
        words = re.sub(r"<[\d:.]+>", "", STAMP.sub("", l)).strip()
        out += [{"at": round(max(0, a - shift), 2), "text": words[:300]} for a in at]
    return sorted(out, key=lambda x: x["at"])


def clock(s):
    if not s: return None
    if s.endswith("ms"): return float(s[:-2]) / 1000
    if s.endswith("s"): return float(s[:-1])
    t = 0.0
    for p in s.split(":"): t = t * 60 + float(p)
    return t


def ttml(text):
    if "<!DOCTYPE" in text or "<!ENTITY" in text: return []
    try: root = ElementTree.fromstring(text)
    except ElementTree.ParseError: return []
    out = []
    for p in root.iter("{http://www.w3.org/ns/ttml}p"):
        words = "".join(w for e in [p] for w in spoken(e)); at = p.get("begin")
        try: at = clock(at)
        except ValueError: at = None
        if words.strip(): out.append({"at": None if at is None else round(at, 2), "text": re.sub(r"\s+", " ", words).strip()[:300]})
    return out


def spoken(e):
    """The words of a line, without translations and the voices behind it."""
    if e.text: yield e.text
    for c in e:
        if not any(k.endswith("role") and v in ("x-translation", "x-roman", "x-bg") for k, v in c.attrib.items()): yield from spoken(c)
        if c.tail: yield c.tail


def ask(url, **q):
    r = urllib.request.Request(url + "?" + urllib.parse.urlencode({k: v for k, v in q.items() if v}), headers={"User-Agent": "Ararya-Shell", "Accept": "application/json"})
    with urllib.request.urlopen(r, timeout=8) as f: return json.loads(f.read(2_000_000))


def pack(source, lines):
    synced = bool(lines) and all(l["at"] is not None for l in lines) and lines[-1]["at"] > 0
    return {"source": source, "synced": synced, "lines": lines} if any(l["text"] for l in lines) else None
def plain(source, text): return pack(source, [{"at": None, "text": l.strip()[:300]} for l in text.strip().splitlines()[:1000]])


def clean(title, artist):
    """Players in a browser say "Artist - Title (Official Video)" and "Artist - Topic"."""
    artist = re.sub(r"(?i)\s*(- topic|vevo|official)$", "", artist).strip()
    t = re.sub(r"(?i)\s*[\(\[【][^\)\]】]*\b(official|video|audio|lyrics?|visuali[sz]er|mv|m/v|hd|4k|remaster(ed)?|full)\b[^\)\]】]*[\)\]】]", "", title)
    t = re.sub(r"(?i)\s*[|｜]\s*.*$|\s+(official\s+)?(music\s+video|lyric\s+video|mv)$", "", t).strip() or title
    if m := re.match(r"(.+?)\s+[-–—]\s+(.+)", t):
        a = m[1].casefold()
        if not artist or a in artist.casefold() or artist.casefold() in a: return m[2].strip(), artist or m[1].strip()
    return t, artist


def beside(url):
    if not url.startswith("file://"): return None
    f = Path(urllib.parse.unquote(urllib.parse.urlsplit(url).path)).with_suffix(".lrc")
    try: text = f.read_text("utf-8", "replace")[:500_000]
    except OSError: return None
    return pack("The file beside the song", lrc(text)) or plain("The file beside the song", text)


def lrclib(title, artist, album, secs):
    def take(d): return (pack("LRCLIB", lrc(d.get("syncedLyrics") or "")) or plain("LRCLIB", d.get("plainLyrics") or "")) if not d.get("instrumental") else {"source": "LRCLIB", "synced": False, "lines": [], "instrumental": True}
    if artist and secs:
        try:
            if got := take(ask(LRCLIB + "/api/get", track_name=title, artist_name=artist, album_name=album, duration=secs)): 
                if got["synced"] or got.get("instrumental"): return got
        except urllib.error.HTTPError as e:
            if e.code not in (400, 404): raise
    same = lambda a, b: a.casefold() in b.casefold() or b.casefold() in a.casefold()
    found = [d for d in ask(LRCLIB + "/api/search", track_name=title, artist_name=artist) if same(title, d.get("trackName") or "") and (not artist or same(artist, d.get("artistName") or "")) and (not secs or abs((d.get("duration") or 0) - secs) <= 4)]
    found.sort(key=lambda d: (not d.get("syncedLyrics"), abs((d.get("duration") or 0) - secs)))
    return take(found[0]) if found else None


def better(way):
    def get(title, artist, album, secs):
        d = ask(BETTER + way, s=title, a=artist, al=album, d=secs); text = d.get("ttml") or d.get("lyrics") or ""
        name = {"kugou": "KuGou, through Better Lyrics", "qq": "QQ Music, through Better Lyrics"}.get(d.get("provider"), "Better Lyrics")
        return pack(name, ttml(text) if text.lstrip().startswith("<") else lrc(text))
    return get


def main():
    title, artist, album, secs = (sys.argv[1:] + [""] * 4)[:4]; url = (sys.argv + [""] * 6)[5]; secs = round(float(secs or 0))
    if not 1 <= secs <= 3600: secs = 0
    if got := beside(url): print(json.dumps(got)); return
    title, artist = clean(title.strip()[:200], artist.strip()[:200]); album = album.strip()[:200]
    if not title: print(json.dumps({"error": "This has no title"})); return
    f = CACHE / (hashlib.sha256(json.dumps([title, artist, secs]).encode()).hexdigest()[:32] + ".json")
    try:
        d = json.loads(f.read_text())
        if d.get("lines") or d.get("instrumental") or time.time() - f.stat().st_mtime < 3 * 86400: print(json.dumps(d)); return
    except (OSError, ValueError): pass
    best = None; down = 0; ways = [lrclib, better("/getLyrics"), better("/kugou/getLyrics"), better("/qq/getLyrics")]
    for w in ways if artist else ways[:1]:
        try: got = w(title, artist, album, secs)
        except urllib.error.HTTPError as e: down += e.code != 404; continue
        except (OSError, ValueError, TypeError, AttributeError): down += 1; continue
        if got and (got["synced"] or got.get("instrumental")): best = got; break
        best = best or got
    if not best and down: print(json.dumps({"error": "The lyrics services could not be reached", "again": True})); return
    best = best or {"error": "No lyrics found for this one"}
    CACHE.mkdir(parents=True, exist_ok=True); f.write_text(json.dumps(best))
    for old in sorted(CACHE.glob("*.json"), key=lambda x: x.stat().st_mtime)[:-500]: old.unlink(missing_ok=True)
    print(json.dumps(best))


main()
