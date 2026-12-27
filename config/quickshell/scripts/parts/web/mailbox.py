"""Mail that goes nowhere: a small server that keeps what the sites send."""
import asyncio, base64, contextlib, email.policy, html, json, re, shutil, time
from pathlib import Path
from .base import DATA, RUN, Stop, text

BOX = DATA / "mail"

async def talk(r, w):
    async def say(s): w.write(s.encode() + b"\r\n"); await w.drain()
    who, rcpt, sender = "", [], ""
    try:
        await say("220 Ararya Dev")
        while l := await asyncio.wait_for(r.readline(), 300):
            s = l.decode(errors="replace").strip(); v = s[:4].upper()
            if v == "EHLO": await say("250-Ararya Dev"); await say("250-AUTH PLAIN LOGIN"); await say("250-8BITMIME"); await say("250-SMTPUTF8"); await say("250 SIZE 52428800")
            elif v == "HELO": await say("250 Ararya Dev")
            elif v == "AUTH":
                a = s.split()
                def dec(x):
                    try: return base64.b64decode(x).decode(errors="replace")
                    except ValueError: return ""
                if len(a) > 1 and a[1].upper() == "LOGIN":
                    if len(a) < 3: await say("334 VXNlcm5hbWU6"); a.append((await r.readline()).decode().strip())
                    who = dec(a[2]); await say("334 UGFzc3dvcmQ6"); await r.readline()
                else:
                    if len(a) < 3: await say("334 "); a.append((await r.readline()).decode().strip())
                    who = (dec(a[2]).split("\0") + ["", ""])[1]
                await say("235 Welcome")
            elif v == "MAIL": sender, rcpt = s.partition(":")[2].split(" ")[0].strip("<> "), []; await say("250 Fine")
            elif v == "RCPT": rcpt.append(s.partition(":")[2].split(" ")[0].strip("<> ")); await say("250 Fine")
            elif v == "DATA":
                await say("354 Go on"); body, size = [], 0
                while (x := await asyncio.wait_for(r.readline(), 120)) not in (b".\r\n", b".\n", b""):
                    size += len(x)
                    if size <= 52428800: body.append(x[1:] if x.startswith(b"..") else x)
                if size > 52428800: await say("552 Too big"); continue
                BOX.mkdir(parents=True, exist_ok=True, mode=0o700); i = str(time.time_ns())
                (BOX / (i + ".json")).write_text(json.dumps({"who": who, "from": sender, "to": rcpt})); (BOX / (i + ".new")).write_bytes(b"".join(body)); (BOX / (i + ".new")).rename(BOX / (i + ".eml"))
                for old in sorted(BOX.glob("*.eml"))[:-500]: old.unlink(missing_ok=True); old.with_suffix(".json").unlink(missing_ok=True)
                rcpt = []; await say("250 Kept")
            elif v in ("RSET", "NOOP"): await say("250 Fine")
            elif v == "QUIT": await say("221 Bye"); break
            else: await say("502 Unknown")
    except (OSError, ValueError, asyncio.TimeoutError, asyncio.IncompleteReadError): pass
    finally: w.close()

async def postbox(p):
    async with await asyncio.start_server(talk, "127.0.0.1", p, limit=1 << 20) as s: await s.serve_forever()

def letter(i):
    if not re.fullmatch(r"\d+", i) or not (BOX / (i + ".eml")).is_file(): raise Stop("That mail is not there any more")
    with open(BOX / (i + ".eml"), "rb") as f: m = email.message_from_binary_file(f, policy=email.policy.default)
    try: x = json.loads(text(BOX / (i + ".json"), "{}"))
    except ValueError: x = {}
    return m, x

def head(i):
    m, x = letter(i)
    def h(k):
        try: return str(m[k] or "")
        except Exception: return ""
    return dict(id=i, time=int(i) // 10**9, subject=h("subject") or "(no subject)", sender=h("from") or x.get("from", ""), to=h("to") or ", ".join(x.get("to", [])), who=x.get("who", ""))

def mails(): return [head(p.stem) for p in sorted(BOX.glob("*.eml"), reverse=True)[:200]]

def part(m, kind):
    try: b = m.get_body((kind,)); return b.get_content() if b else ""
    except Exception: return ""

def plain(h):
    h = re.sub(r"(?is)<(style|script|head)\b.*?</\1>|<!--.*?-->", "", h)
    h = re.sub(r"<[^>]+>", "", re.sub(r"(?i)<br\s*/?>|</(p|div|tr|h\d|li)>", "\n", h))
    return re.sub(r"\n\s*\n\s*\n+", "\n\n", re.sub(r"[ \t]+", " ", html.unescape(h))).strip()

def read(i):
    m, x = letter(i); t, h = part(m, "plain"), part(m, "html")
    if not t and h: t = plain(h)
    return head(i) | dict(text=t[:60000], html=bool(h), links=list(dict.fromkeys(re.findall(r"https?://[^\s\"'<>)\]]+", html.unescape(h or t))))[:12], files=[f.get_filename() or "file" for f in m.iter_attachments()])

def show(i):
    m, _ = letter(i); d = RUN / "mail" / i; shutil.rmtree(d, ignore_errors=True); d.mkdir(parents=True, mode=0o700); h = part(m, "html") or "<pre>" + html.escape(part(m, "plain")) + "</pre>"
    for n, p in enumerate(m.walk()):       # pictures inside the mail
        cid = str(p.get("content-id") or "").strip("<> ")
        if cid and p.get_content_maintype() == "image" and "cid:" + cid in h:
            with contextlib.suppress(Exception): f = d / f"{n}.{re.sub('[^a-z0-9]', '', p.get_content_subtype())}"; f.write_bytes(p.get_payload(decode=True)); h = h.replace("cid:" + cid, f.name)
    for p in m.iter_attachments():
        with contextlib.suppress(Exception): (d / re.sub(r"[^\w.-]", "_", Path(p.get_filename() or "file").name)).write_bytes(p.get_payload(decode=True) or b"")
    f = d / "mail.html"; f.write_text('<!doctype html><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="script-src \'none\'; object-src \'none\'; frame-src \'none\'; base-uri \'none\'; form-action \'none\'">' + h); return f
