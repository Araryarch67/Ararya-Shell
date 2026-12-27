"""Talking to the window: one line of JSON for each thing."""
import json, os, threading
from . import live

lock = threading.Lock()

def out(**e):
    with lock:
        try: print(json.dumps(e), flush=True)
        except BrokenPipeError: os._exit(0)

wire = None          # in an MCP server: where the window listens, or "" without a window

def show(card):
    if wire is None: live.view.append({"card": card}); out(card=card)
    elif wire: tell_window(card=card)

def tell_window(**e):
    with open(wire, "a") as f: f.write(json.dumps(e) + "\n")
