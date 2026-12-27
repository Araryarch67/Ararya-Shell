#!/usr/bin/env python3
"""Games for Ararya Game: state | save JSON [restart] | look ID on|off | play ID | mind ID | boost ID|all on|off | add FILE [NAME] | forget ID [all] | stop ID | set ID JSON | take ID NAME | skip ID NAME | run ID | folder PATH | unfolder PATH | catalog [fresh] | get SOURCE TAG | drop NAME | hoyoplay | update ID | anime ID on|off | frames screen|none|N | perf | mangohud JSON | gamemode JSON

Steam keeps its settings in memory and writes them when it closes, so they are only changed while it is closed.
Ids: a number is Steam, own:x a Windows program you added (run by umu), ps:x a PlayStation game (run by its emulator), heroic:store:x and lutris:x come from those apps.
"""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parent))
from parts.game.main import main
# what Ararya Runner uses of it
from parts.game.base import Bad, read, write
from parts.game.builds import installed
from parts.game.library import scale
from parts.game.shelf import table
from parts.game.wine import dress, looks

if __name__ == "__main__": main()
