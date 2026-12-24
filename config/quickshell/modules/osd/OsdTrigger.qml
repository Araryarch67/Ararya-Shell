import QtQuick
import qs.services

// Menyala sebentar setiap volume atau kecerahan berubah
Item {
    property bool active: false
    property bool ready: false
    property bool hold: false      // tetap terbuka selama disorot
    onHoldChanged: if (!hold) hide.restart()
    readonly property string state_: [Sys.volume, Sys.muted, Sys.light].join()
    onState_Changed: if (ready) { active = true; hide.restart(); }
    Timer { interval: 2500; running: true; onTriggered: parent.ready = true }
    Timer { id: hide; interval: 1600; onTriggered: if (!parent.hold) parent.active = false }
}
