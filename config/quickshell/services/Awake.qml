pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Keeps the computer awake: no lock, no dark screen, no sleep from doing nothing. hypridle and logind listen to this.
Singleton {
    id: root
    property bool on: false
    function toggle() { on = !on; }
    Process {
        running: root.on
        command: ["setpriv", "--pdeathsig", "TERM", "systemd-inhibit", "--what=idle", "--who=Ararya Shell", "--why=Keep awake is on", "sleep", "infinity"]
        onExited: root.on = false
    }
}
