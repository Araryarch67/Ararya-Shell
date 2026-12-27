"""The mail that was caught."""
import asyncio, json, shutil, subprocess
from .. import mailbox
from ..base import RUN
from . import word


@word("mail")
def mail(w, a, x):
    return print(json.dumps(mailbox.mails()))

@word("read")
def read_(w, a, x):
    return print(json.dumps(mailbox.read(x[0])))

@word("show")
def show_(w, a, x):
    subprocess.Popen(["xdg-open", str(mailbox.show(x[0]))], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    return True

@word("empty")
def empty(w, a, x):
    for f in [*mailbox.BOX.glob("*.eml"), *mailbox.BOX.glob("*.json")]: f.unlink(missing_ok=True)
    shutil.rmtree(RUN / "mail", ignore_errors=True)
    return True

@word("postbox")
def postbox_(w, a, x):
    return asyncio.run(mailbox.postbox(int(x[0])))
