#!/usr/bin/env python3
"""Ararya Runner: opens Windows programs, Android apps and, as far as Darling gets, macOS apps with a double click.
  runner.py open [FILE]            what a double click does: starts a program it knows, or shows the window
  runner.py look FILE              what is in the file (JSON)
  runner.py list                   your programs and what is missing (JSON)
  runner.py run FILE [JSON]        starts a file. {layer: wine|proton, machine, api, accept}
  runner.py enable WAY [JSON]      turns on wine, proton, android or mac: each is off until you say yes. {accept: the terms of Google, api}. Answers {needs: packages} when those come first
  runner.py disable WAY            turns it off again; what was fetched stays
  runner.py direct on|off|get      DirectX through Vulkan (DXVK, VKD3D-Proton) for Wine
  runner.py start ID | stop ID | remove ID | set ID JSON | clear ID
  runner.py parts ID VERB          gets a part a Windows program lacks (winetricks), and starts it again
  runner.py quit                   closes every Windows program, also those that hang
  runner.py fresh wine|proton      a new Windows; the old one goes to the trash
  runner.py watch                  what runs right now, as JSON, whenever it changes
  runner.py picture FILE OUT       the icon in a file as PNG, for previews in Files
  runner.py default [on]           whether a double click comes here
Programs run by Wine share one Windows in ~/.local/share/ararya/runner/wine, those run by Proton another one. Android apps go to a machine of Ararya Emulator.
macOS apps are copied out of their .dmg to runner/apps and started by Darling, which has a small macOS in runner/mac."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parent))
from parts.runner.main import main

if __name__ == "__main__": main(__doc__)
