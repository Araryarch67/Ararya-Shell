"""What the window says, one JSON object for each line: {"ask": "..."}, {"new": true}, ... One function for each word.

on("ask") puts a function in HEARS. It gets the whole object."""
HEARS = {}


def on(*words):
    def add(f): HEARS.update(dict.fromkeys(words, f)); return f
    return add
