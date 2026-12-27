"""What sites and their helpers said."""
import json, os
from pathlib import Path
from .. import config, overview, projects, systemd
from ..base import run
from . import word


@word("log")
def log_(w, a, x):
    return print(json.dumps(overview.log(x[0])))

@word("said")
def said(w, a, x):
    return print(json.dumps(run("journalctl", "--user", "-u", systemd.unit(projects.site(config.load(), x[0])["name"], x[1]), "-n", "300", "-o", "cat", "--no-pager")[1].splitlines()))

@word("logs")
def logs(w, a, x):
    s = projects.site(config.load(), x[0]); os.execvp("tail", ["tail", "-n", "60", "-F", *map(str, sorted((Path(s["dir"]) / "storage/logs").glob("*.log")))])
    return True
