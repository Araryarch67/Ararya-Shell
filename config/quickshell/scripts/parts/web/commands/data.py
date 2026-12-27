"""Databases."""
import json, os
from .. import backups, databases, systemd
from ..base import short, SQL, Stop
from . import flag, word


@word("db")
def db(w, a, x):
    k = flag(a, "--on") or next((s for s in SQL if systemd.active(f"ararya-dev-{s}.service")), "mariadb")
    if k not in SQL: raise Stop("--on mariadb or --on postgresql")
    if x[0] in ("", "list"): return [print(f"{d['name']}  {d['size'] // 1024} KB") for d in databases.databases(k)] and None
    if x[0] == "create": databases.make_db(k, x[1])
    elif x[0] == "drop": return print(json.dumps({"done": True, "kept": short(databases.drop(k, databases.known(x[1])))}))
    elif x[0] == "backup": return print(json.dumps({"done": True, "kept": short(backups.backup(k, x[1])) if x[1] and not x[1].startswith("--") else f"{len(backups.backups())} databases"}))
    elif x[0] == "import": databases.bring(k, backups.named(x[1]), x[2])
    elif x[0] == "kept": return print(json.dumps(backups.kept()))
    elif x[0] == "restore": return print(json.dumps({"done": True, "kept": short(f) if (f := backups.undo(x[1])) else ""}))
    elif x[0] == "shell": os.execv(databases.client(k)[0], [str(y) for y in databases.client(k, x[1])])
    else: raise Stop("list, create, drop, backup, kept, restore, import or shell")
    return True

@word("look")
def look_(w, a, x):
    return print(json.dumps(databases.look(x[0], x[1], x[2], x[3])))
