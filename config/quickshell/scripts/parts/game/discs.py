"""Reads what a PlayStation disc or folder is, without an emulator."""
import contextlib, re, struct
from . import consoles, shelf

WORDS = {"ps1": "ps1", "psx": "ps1", "playstation": "ps1", "playstation1": "ps1", "ps2": "ps2", "playstation2": "ps2", "ps3": "ps3", "playstation3": "ps3", "ps4": "ps4", "playstation4": "ps4", "psp": "psp"}
DISCS = {".iso", ".chd", ".cue", ".bin", ".img", ".cso", ".pbp", ".m3u", ".ecm", ".zso"}

def sony():
    t = shelf.table(consoles.SONY)
    return {"folders": t.get("folders", []), "played": t.get("played", {})}

def sfo(f):
    """the little table with name and number that every game since the PSP carries"""
    try: b = f.read_bytes()[:200_000]
    except OSError: return {}
    out = {}
    with contextlib.suppress(struct.error, ValueError):
        magic, _, keys, data, n = struct.unpack_from("<4s4I", b)
        if magic != b"\0PSF": return {}
        for i in range(min(n, 200)):
            k, kind, size, _, at = struct.unpack_from("<HHIII", b, 20 + i * 16)
            if kind == 0x204: out[b[keys + k:b.index(b"\0", keys + k)].decode()] = b[data + at:data + at + size].split(b"\0")[0].decode(errors="replace").replace("\n", " ").strip()
    return out

def which_disc(f):
    """the console a disc image is for, from what is in it; "" when it is something else"""
    kind = f.suffix.lower(); hint = next((WORDS[p] for p in (re.sub(r"[^a-z0-9]", "", x.name.lower()) for x in f.parents) if p in WORDS), "")
    try:
        with open(f, "rb") as d:
            head = d.read(64)
            if kind == ".pbp": d.seek(int.from_bytes(head[36:40], "little")); return "ps1" if d.read(8) in (b"PSISOIMG", b"PSTITLEI") else "psp"
            if kind == ".cso": return hint or "psp"
            if kind == ".zso": return hint or "ps2"
            if kind == ".chd": return hint or ("" if head[:8] != b"MComprHD" else "ps2" if int.from_bytes(head[32:40], "big") > 950_000_000 else "ps1")
            if kind in (".cue", ".m3u", ".ecm"): return hint or "ps1"
            for size, skip in ((2048, 0), (2352, 24), (2352, 16)):       # plain, or with the extra bytes of a CD
                def sector(n, k=1):
                    out = b""
                    for i in range(k): d.seek((n + i) * size + skip); out += d.read(2048)
                    return out
                v = sector(16)
                if v[1:6] != b"CD001": continue
                if sector(1)[:12] == b"PlayStation3": return "ps3"
                if v[8:16] == b"PSP GAME": return "psp"
                if v[8:19] != b"PLAYSTATION": return ""
                root = sector(int.from_bytes(v[158:162], "little"), min(16, -(-int.from_bytes(v[166:170], "little") // 2048)))
                i = root.find(b"SYSTEM.CNF")
                return "ps2" if i > 33 and b"BOOT2" in sector(int.from_bytes(root[i - 31:i - 27], "little")) else "ps1"
    except OSError: pass
    return ""

def tidy(name):
    return re.sub(r"\s+", " ", re.sub(r"[(\[][^)\]]*[)\]]", "", name).replace("_", " ")).strip(" -.") or name
