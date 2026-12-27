import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.disks
import qs.modules.settings
import qs.modules.dialogs

// PHP versions and limits, the folders with sites, the certificate
Flickable {
    id: root
    readonly property var d: Web.data
    clip: true; contentHeight: col.implicitHeight; boundsBehavior: Flickable.StopAtBounds
    FolderDialog { id: folder; title: "A folder with projects"; onAccepted: Web.run(["park", decodeURIComponent(String(selectedFolder)).replace("file://", "")]) }
    Column {
        id: col
        width: root.width; spacing: 14
        Ban { visible: Web.error !== ""; words: Web.error; IconButton { icon: "close"; onClicked: Web.error = "" } }
        Ban { visible: Web.ready && root.d.need.length > 0; icon: "download"; tone: Theme.accent; words: "Not set up yet"; Btn { main: true; icon: "download"; word: "Set it up"; onClicked: Web.setup() } }
        Group {
            title: "PHP"
            SetRow { title: "Version for all sites"; note: "A site can have its own. Versions from the AUR such as php83 show up here too"
                Chips { options: root.d.phps.map(p => ({ name: p.version, value: p.id })); value: root.d.php; onPicked: v => Web.run(["php", v]) }
                Btn { visible: root.d.legacy; icon: "download"; word: "Get 8.3"; onClicked: Web.setup("legacy") } }
            SetRow { title: "Memory for one page"; Chips { options: ["128M", "256M", "512M", "1G", "2G"].map(x => ({ name: x, value: x })); value: root.d.limits.memory_limit; onPicked: v => Web.run(["set", JSON.stringify({ limits: { memory_limit: v } })]) } }
            SetRow { title: "Biggest upload"; Chips { options: ["8M", "32M", "128M", "512M", "2G"].map(x => ({ name: x, value: x })); value: root.d.limits.upload_max_filesize; onPicked: v => Web.run(["set", JSON.stringify({ limits: { upload_max_filesize: v } })]) } }
            SetRow { title: "Longest page, in seconds"; Chips { options: ["30", "60", "300", "3600"].map(x => ({ name: x, value: x })); value: root.d.limits.max_execution_time; onPicked: v => Web.run(["set", JSON.stringify({ limits: { max_execution_time: v } })]) } }
            SetRow { id: xd; readonly property bool have: root.d.phps.some(p => p.xdebug); title: "Xdebug"; note: "Starts when the browser or your editor asks for it, on port 9003"; Btn { visible: !xd.have; icon: "download"; word: "Install"; onClicked: Web.setup("xdebug") } Toggle { visible: xd.have; on: root.d.xdebug; onToggled: Web.run(["set", JSON.stringify({ xdebug: !on })]) } }
            SetRow { title: "Own settings"; note: "An extra php.ini, for all versions. It counts after a restart"
                Btn { icon: "edit"; word: "Edit"; onClicked: Web.ask(["conf", "php"], r => { if (r.file) Quickshell.execDetached(DefaultApps.terminal(["sh", "-c", 'exec "$(command -v nvim || echo "${EDITOR:-vim}")" "$1"', "sh", r.file])); }) }
                Btn { visible: root.d.on; icon: "restart_alt"; word: "Restart"; onClicked: Web.run(["restart"]) } }
        }
        Group {
            title: "Folders with sites"
            Repeater { model: root.d.parks; SetRow { id: pk; required property var modelData; title: modelData.short; note: modelData.there ? "Every project in it is a site" : "Made with your first site"; Btn { icon: "folder_open"; word: "Open"; visible: pk.modelData.there; onClicked: Quickshell.execDetached(["xdg-open", pk.modelData.dir]) } Btn { visible: root.d.parks.length > 1; icon: "remove"; word: "Take off"; onClicked: Web.run(["unpark", pk.modelData.dir]) } } }
            SetRow { title: "Another folder"; Btn { icon: "add"; word: "Choose"; onClicked: folder.open() } }
        }
        Group {
            id: px
            title: "A name for a server that runs already"
            SetRow { title: "Name and address"; note: pn.text.trim() ? pn.text.trim() + ".localhost" : "For Docker, or anything with a port"; Field { id: pn; width: 130; hint: "api" } Field { id: pa; width: 220; hint: "http://localhost:3000"; onSent: pb.clicked() } Btn { id: pb; icon: "add"; word: "Add"; onClicked: if (pn.text.trim() && pa.text.trim()) { Web.run(["proxy", pn.text.trim(), pa.text.trim()]); pn.text = ""; pa.text = ""; } } }
        }
        Group {
            title: "This computer"
            SetRow { visible: Web.has.length > 1; title: "Editor"; note: "What the button Code opens"
                Chips { options: Web.editors.filter(e => Web.has.includes(e.cmd)).map(e => ({ name: e.name, value: e.cmd })); value: Config.s.devEditor || "nvim"; onPicked: v => Config.s.devEditor = v } }
            SetRow { title: "Start when you log in"; note: "The web server, and the services that were on"; Toggle { on: root.d.auto; onToggled: Web.run(["set", JSON.stringify({ auto: !on })]) } }
            SetRow { title: "Trust the certificate"; note: root.d.trusted ? "Browsers accept HTTPS on your sites" : "For HTTPS without a warning. It can only vouch for names that end in .localhost"; Btn { icon: root.d.trusted ? "undo" : "verified_user"; word: root.d.trusted ? "Stop trusting" : "Trust"; onClicked: Web.trust(!root.d.trusted) } }
            SetRow { title: "Share sites"; note: root.d.tunnel ? "Through a Cloudflare tunnel, with a switch on each site" : "Needs cloudflared. A site gets a public link while its switch is on"; Btn { visible: !root.d.tunnel; icon: "download"; word: "Install"; onClicked: Web.setup("share") } Icon { visible: root.d.tunnel; text: "check_circle"; filled: true; size: 22; color: Theme.accent } }
            SetRow { visible: root.d.plain; title: "Take it all back"; note: "Closes ports 80 and 443 and stops everything. Sites and databases stay"; Btn { icon: "power_settings_new"; word: "Undo setup"; onClicked: Web.job("Undoing the setup", ["off"]) } }
        }
        Group {
            title: "For an AI"
            SetRow { title: "Ararya Assistant"; note: "Ask at the top of this window. It looks by itself, and does something only after you press its button"; Btn { icon: "auto_awesome"; word: "Open"; onClicked: Shell.assist = true } }
            SetRow { title: "Claude Code and other agents"; note: "They get the same tools over MCP, for all Ararya apps. You are asked with a notification before one of them does something"
                Btn { id: cp; property bool did: false; icon: did ? "check" : "content_copy"; word: did ? "Copied" : "Copy the command"; onClicked: { Quickshell.clipboardText = "claude mcp add --scope user ararya -- " + Quickshell.env("HOME") + "/.local/bin/ararya mcp"; did = true; } } }
        }
        Label { width: parent.width; wrapMode: Text.WordWrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: "The same from a terminal: ararya dev help" }
    }
}
