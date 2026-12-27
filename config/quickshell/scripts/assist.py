#!/usr/bin/env python3
"""Ararya Assistant: an AI looks for what is wrong on this computer: a coding agent you have (harness.py), or Gemini with a key. JSON lines in and out, for modules/assist/AssistWindow.qml
  assist.py                  talks to the window until its input ends
  assist.py run ID COMMAND   runs a command you clicked on, in the terminal, and keeps what it printed
  assist.py login AGENT ID   signs in to an account of a coding agent, in the terminal
  assist.py mcp              the same tools for any agent that speaks MCP, on stdin and stdout
  assist.py show             everything the AI could ask for, as it would be sent

The AI cannot run or change anything by itself. It can ask for the things in TOOLS, which only read, and it can propose a repair or a command: those become
buttons. Names, addresses, Wi-Fi names and passwords are taken out before anything is sent (hide)."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parent))
from parts.assist.main import start

if __name__ == "__main__": start(__doc__)
