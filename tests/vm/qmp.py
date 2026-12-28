"""qmp.py shot FILE | keys TEXT : looks at the screen of the machine, and types on its keyboard (a newline is Enter)"""
import json, os, socket, sys, time
s = socket.socket(socket.AF_UNIX); s.connect(os.environ.get("QMP", "qmp")); f = s.makefile("rw")
def do(name, **a):
    f.write(json.dumps({"execute": name, "arguments": a}) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "error" in r: sys.exit(str(r))
        if "return" in r: return
f.readline(); do("qmp_capabilities")
if sys.argv[1] == "shot": do("screendump", filename=os.path.abspath(sys.argv[2]), format="png")
elif sys.argv[1] == "reset": do("system_reset")
else:
    for c in sys.argv[2]: do("send-key", keys=[{"type": "qcode", "data": {"\n": "ret", " ": "spc", "-": "minus", "/": "slash", "\b": "backspace"}.get(c, c)}]); time.sleep(.08)
