pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Reference rates of the European Central Bank, per euro. Asked for only when you type an amount of money, twice a day at most.
Singleton {
    id: root
    property var list: null
    property string day: ""
    property bool failed: false
    property real tried: 0
    readonly property string file: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/ararya/rates.json"
    function want() {
        if (get.running || Date.now() - tried < (failed ? 20000 : 12 * 3600000)) return;
        tried = Date.now();
        Qt.callLater(() => get.running = true);
    }
    function take(xml) {
        const r = {}, day = /time=['"]([\d-]+)['"]/.exec(xml);
        const each = /currency=['"]([A-Z]{3})['"]\s+rate=['"]([\d.]+)['"]/g;
        for (let m; (m = each.exec(xml));) if (Number(m[2]) > 0) r[m[1].toLowerCase()] = Number(m[2]);
        if (!day || !r.usd) return false;
        root.day = day[1]; root.list = r;
        return true;
    }
    FileView {
        id: kept
        path: root.file
        blockLoading: true
        printErrors: false
        onLoaded: { try { const k = JSON.parse(text()); if (k.list.usd > 0) { root.day = k.day; root.list = k.list; root.tried = k.asked; } } catch (e) {} }
    }
    Process {
        id: get
        command: ["setpriv", "--pdeathsig", "TERM", "curl", "-fsS", "--max-time", "8", "--max-filesize", "200000", "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml"]
        stdout: StdioCollector { id: said }
        onExited: code => {
            root.failed = code !== 0 || !root.take(said.text);
            if (!root.failed) kept.setText(JSON.stringify({ day: root.day, list: root.list, asked: root.tried }));
        }
    }
}
