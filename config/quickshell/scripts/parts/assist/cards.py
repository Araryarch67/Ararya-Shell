"""Offers with a button: a repair or a command. The person decides."""
import re, time
from . import machine, private, window

CARDS = {}
RISK = re.compile(r"(?i)\brm\s+(-\w*[rf]|--rec|--force)|\bdd\b.*\bof=|\bmkfs|\bwipefs|\bfdisk|\bparted|\bsgdisk|\bshred\b|\b(pacman|yay|paru)\s+-R|--nodeps|--overwrite|>\s*/dev/(sd|nvme|vd)|(curl|wget)\b.*\|\s*(sudo\s+)?\w*sh\b|\bchmod\s+-R|\bchown\s+-R|\bgit\s+(reset\s+--hard|clean)|:\(\)\s*\{|\buserdel|\bpasswd\b|\bvisudo|/etc/(passwd|shadow|sudoers|fstab)|\bsnapper\b.*(undo|delete|rollback)|\bbtrfs\s+(subvolume\s+delete|check)|\bfind\b.*-delete|\btruncate\b|\bbase64\b|\beval\b|\bnc\b|\bcryptsetup|\bbootctl|\befibootmgr|\bpoweroff|\breboot|\bkill(all)?\s+-9\s+(-1|1)\b|\b(ba|z|da)?sh\s+<\(|\|\s*(sudo\s+)?(python|perl|node|ruby)\w*\b|\bsystemctl\s+(\S+\s+)*(mask|disable)\b|\bsudo\s+(rm|mv|tee|sh|bash)\b|\bmv\b.*\s/dev/null|\bcrontab\s+-r|\bflatpak\s+uninstall|[^\x00-\x7f]")

def propose_repair(id, why=""):
    if not CARDS: machine.check_up()
    r = CARDS.get(id)
    if not r or not r["fix"] or r["install"]: return "There is no such repair. Use an id from check_up."
    window.show({"kind": "repair", "id": id, "title": r["name"], "note": why or r["note"], "word": r["fix"]}); return "Shown as a button. You will hear if it was used."

def propose_command(command, why):
    command = private.ANSI.sub("", command).strip()
    if not command or len(command) > 1500 or re.search(r"[\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]", command): return "This command cannot be shown."
    global count
    count += 1; window.show({"kind": "command", "id": f"{int(time.time())}-{count}", "title": why, "command": command, "risky": bool(RISK.search(command))})
    return "Shown with a button. The person decides; you will get the output if they run it and send it. Stop here and wait if you need it."

count = 0
