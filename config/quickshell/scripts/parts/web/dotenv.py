"""The .env file of a project."""
import json, re
from pathlib import Path
from .base import put, text

def env_read(f):
    out = {}
    for l in text(f).splitlines():
        m = re.match(r"\s*(?:export\s+)?([A-Za-z_]\w*)\s*=\s*(.*)$", l)
        if m:
            v = m[2].strip()
            if v[:1] in "\"'" and v[:1] and v.find(v[0], 1) > 0: v = v[1:v.find(v[0], 1)]
            else: v = re.sub(r"\s+#.*$", "", v)
            out[m[1]] = v
    return out

def env_write(f, new):
    """Changes these keys where they are, also when Laravel left them as a comment. The rest stays as it is."""
    lines = text(f).splitlines(); left = dict(new)
    def line(k, v): v = str(v); return f"{k}=" + (json.dumps(v, ensure_ascii=False) if re.search(r"[\s#\"'\\]", v) else v)
    for tries in (r"\s*(?:export\s+)?({})\s*=", r"\s*#\s*({})\s*="):
        for i, l in enumerate(lines):
            for k in list(left):
                if re.match(tries.format(re.escape(k)), l): lines[i] = line(k, left.pop(k))
    lines += [line(k, v) for k, v in left.items()]
    mode = Path(f).stat().st_mode & 0o777 if Path(f).exists() else 0o600
    put(f, "\n".join(lines) + "\n", mode)
