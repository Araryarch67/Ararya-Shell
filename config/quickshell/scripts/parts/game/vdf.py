"""Steam's text files: lists of [key, text or list], so order and doubles stay."""
import re
from .base import Bad

def parse(text):
    root = []; stack = [root]; key = None
    for m in re.finditer(r'"((?:[^"\\]|\\.)*)"|([{}])|//[^\n]*|([^\s{}"]+)', text, re.S):
        if m[2] == "{":
            if key is None: raise Bad("This Steam file looks damaged")
            new = []; stack[-1].append([key, new]); stack.append(new); key = None
        elif m[2] == "}":
            if len(stack) == 1 or key is not None: raise Bad("This Steam file looks damaged")
            stack.pop()
        elif m[1] is not None or m[3]:
            word = m[1] if m[1] is not None else m[3]       # as it is written, so what is not touched stays the same
            if key is None: key = word
            else: stack[-1].append([key, word]); key = None
    if len(stack) != 1 or key is not None: raise Bad("This Steam file looks damaged")
    return root

def dump(tree, deep=0):
    tab = "\t" * deep
    q = lambda s: f'"{s}"'
    return "".join(f"{tab}{q(k)}\n{tab}{{\n{dump(v, deep + 1)}{tab}}}\n" if isinstance(v, list) else f"{tab}{q(k)}\t\t{q(v)}\n" for k, v in tree)

def dig(tree, *path, make=False):
    for name in path:
        hit = next((v for k, v in tree if k.lower() == name.lower() and isinstance(v, list)), None)
        if hit is None:
            if not make: return []
            hit = []; tree.append([name, hit])
        tree = hit
    return tree

def value(tree, name, other=""):
    v = next((v for k, v in tree if k.lower() == name.lower() and isinstance(v, str)), other)
    return re.sub(r"\\(.)", lambda x: {"n": "\n", "t": "\t"}.get(x[1], x[1]), v, flags=re.S)

def put(tree, name, v):
    v = v.replace("\\", "\\\\").replace('"', '\\"').replace("\t", "\\t")
    for row in tree:
        if row[0].lower() == name.lower(): row[1] = v; return
    tree.append([name, v])

def cut(tree, name):
    tree[:] = [r for r in tree if r[0].lower() != name.lower()]
