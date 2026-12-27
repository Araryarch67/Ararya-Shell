"""The model, and how it answers."""
from .. import history, live, people
from . import on


@on("style")
def style_(m):
    if not ("style" in m and isinstance(m["style"], dict)): return
    live.style = {"length": m["style"].get("length") if m["style"].get("length") in ("short", "long") else "", "note": str(m["style"].get("note", ""))[:1500]}; history.keep_settings(); live.sessions = {}; people.state()

@on("model")
def model_(m):
    if live.engine == "gemini": live.model = m["model"]
    else: live.picks[live.engine] = m["model"]
    history.keep(); people.state()
