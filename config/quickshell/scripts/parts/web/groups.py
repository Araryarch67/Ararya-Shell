"""Sites that start and stop together."""
from . import config, engines, power, projects
from .base import SERVICES, Stop

def group(o):
    """Sites and services that start and stop together, in this order: services first."""
    n = o.get("name", "").strip()[:40]
    if not n: raise Stop("Give the group a name")
    with config.change() as c:
        if o.get("remove"): c["groups"].pop(n, None)
        else: c["groups"][n] = dict(sites=[x for x in o.get("sites", []) if x in projects.found(c)], services=[x for x in o.get("services", []) if x in SERVICES or x in c["own"]])

def together(n, on):
    c = config.load(); g = c["groups"].get(n)
    if not g: raise Stop(f"There is no group called {n}")
    if on:
        for k in g["services"]: engines.serve(k, True)
        for x in g["sites"]: power.onoff(True, x)
    else:
        for x in g["sites"]: power.onoff(False, x)
        # what another site still needs is not known here, so only what the group names goes
        for k in reversed(g["services"]): engines.serve(k, False)
