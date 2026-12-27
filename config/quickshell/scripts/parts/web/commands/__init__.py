"""The words after `ararya dev`: one file for each subject, one function for each word.

A function gets (w, a, x): the word itself, everything that was typed, and the four things after the word ("" when missing).
It returns True when "Done" is the whole answer, and nothing when it has said something itself."""
WORDS = {}


def word(*names):
    def add(f): WORDS.update(dict.fromkeys(names, f)); return f
    return add
def flag(a, name):
    """What comes after --name."""
    if name not in a: return ""
    i = a.index(name); return a[i + 1] if i + 1 < len(a) else ""
