"""Anime games always run with the newest DW-Proton that is here."""
import json, re
from . import builds, shelf
from .base import ADVICE, Bad, CONF, write

MARKED = CONF / "ararya/game-anime.json"          # the ones you told us about
KNOWN = re.compile(r"(?i)hoyoplay|genshin|honkai|star ?rail|zenless|petit planet|nexus ?anima|wuthering waves|punishing.{0,2}gray raven|arknights|endfield|blue archive|\bnikke\b|snowbreak|girls.? ?frontline|neural cloud|azur (lane|promilia)|reverse.{0,2}1999|strinova|tower of fantasy|aether gazer|duet night abyss|neverness to everness|\bananta\b|stella sora|umamusume|brown ?dust|chaos zero nightmare|epic seven|limbus company|mongil|path to nowhere|counter.?side|eternal return|persona ?5.{0,3}phantom|solo leveling|infinity nikki")

def known(*words): return bool(KNOWN.search("  ".join(words)))

def own(k, g):
    """a program of the shelf. The folder counts too, so another name does not hide it"""
    return known(g["name"], g.get("link", ""), "/".join(g["exe"].split("/")[-5:])) or bool(shelf.table(MARKED).get("own:" + k))

def dw(tools): return [t for t in tools if t["own"] and (t.get("source") == "dw" or t["name"].lower().startswith("dwproton"))]

def newest(tools=None):
    """its name, or nothing"""
    return max(dw(builds.installed() if tools is None else tools), key=lambda t: [int(n) for n in re.findall(r"\d+", t["name"])], default={"name": ""})["name"]

def mark(app, on):
    with shelf.alone(MARKED):
        t = shelf.table(MARKED); t.pop(app, None)
        if on: t[app] = True
        write(MARKED, json.dumps(t))
    return {"done": True}

def sort(games, tools):
    """says which games these are. Ours take the newest at once; for those of Steam and Heroic it has to be saved in there"""
    best, marked = newest(tools), shelf.table(MARKED)
    for i, g in games.items():
        if g["from"] == "Lutris" or i[:3] == "ps:": continue
        sure = g.get("advice") == "dw" or known(g["name"], "/".join(g.get("exe", "").split("/")[-5:]))
        g["anime"] = "known" if sure else "marked" if marked.get(i) else ""
        if g["anime"] and i[:4] == "own:": g["tool"] = best
    return best

def tool(k, g):
    """the Proton of a game that starts now"""
    if not own(k, g): return g.get("tool", "")
    best = newest()
    if not best: raise Bad("Anime games need DW-Proton. Get it under Proton in Ararya Game")
    return best
