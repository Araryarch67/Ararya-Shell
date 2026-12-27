"""Starting and stopping: everything, one site, its helpers and the services."""
import json
from .. import engines, extras, groups, helpers, power
from ..base import Stop
from . import word


@word("start")
def start(w, a, x):
    power.onoff(True, x[0])
    return True

@word("stop")
def stop(w, a, x):
    power.onoff(False, x[0])
    return True

@word("restart")
def restart(w, a, x):
    power.halt(); power.onoff(True)
    return True

@word("run", "halt")
def run(w, a, x):
    helpers.helper(x[0], x[1], w == "run")
    return True

@word("service")
def service(w, a, x):
    if x[0] not in ("start", "stop"): raise Stop("start or stop?")
    engines.serve(x[1], x[0] == "start")
    return True

@word("command")
def command(w, a, x):
    power.option(x[0], "cmd", x[1].strip())
    return True

@word("group")
def group_(w, a, x):
    if x[0] in ("start", "stop"): groups.together(x[1], x[0] == "start")
    else: groups.group(json.loads(x[0]))
    return True

@word("own")
def commands_(w, a, x):
    extras.own_set(json.loads(x[0]))
    return True

@word("cron")
def cron_(w, a, x):
    extras.cron(json.loads(x[0]))
    return True
