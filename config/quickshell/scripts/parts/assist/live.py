"""What is going on now. Everything that changes while the window is open is here, so other parts write live.view, live.busy, ..."""
import threading

view, talk = [], []          # what the window shows, what Gemini has heard
model, models, key, stop, answer, busy = "", [], "", threading.Event(), None, False
engine, picks, sessions, lists, child = "gemini", {}, {}, {}, None          # who answers, its model, its conversation
accounts, using, infos, asking = {}, {}, {}, set()      # accounts you added {agent: [{id, name}]}, the one in use {agent: id}, what is known of them {"agent/id": ...}
chats, chat = [], ""          # earlier conversations [{id, title, time, pin, named}], the present one
style = {}                    # how it answers {length, note}
gone = []                     # what was just deleted, to take it back [(its line in the list, its file)]
signs = {}               # sign-ins that wait for the browser

spent, since = [0, 0], 0          # tokens in and out for this question
