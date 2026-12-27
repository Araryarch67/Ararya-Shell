import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.disks
import qs.modules.settings
import qs.modules.dialogs

// Every folder in ~/Sites at its own address
Item {
    id: hall
    signal form(bool on)                // the form for a new site
    signal tables()                     // Services shows Web.peek
    property bool making: false
    property string part: "daily"
    readonly property bool first: Web.ready && d.sites.length === 0
    property string open: ""
    readonly property var d: Web.data
    readonly property var names: ({ app: "App", vite: "Vite", queue: "Queue", schedule: "Schedule", reverb: "Reverb", dumps: "Dumps", share: "Share" })
    readonly property var notes: ({ vite: "The page follows while you change CSS and JavaScript", queue: "Works off the jobs your app puts in the queue", schedule: "Runs the timed tasks of your app", reverb: "Live updates over websockets", dumps: "Collects what dump() shows, away from the page" })
    function code(dir) { Web.code(dir); }
    function log(name) { read.title = "Log of " + name; read.ask = `Read the log of my site ${name} in Ararya Dev. What is the newest error, what causes it, and how do I fix it?`; read.empty = "The log is empty"; read.last = () => log(name); Web.ask(["log", name], r => { read.rows = (r.error ? [] : r).map(e => ({ head: `${e.level.toUpperCase()}   ${e.time}`, tone: /error|critical|alert|emergency/.test(e.level) ? Theme.critical : Theme.accent, text: e.text, more: e.more })); read.open = true; }); }
    function output(name, what) { read.title = `${names[what]} of ${name}`; read.ask = what === "app" ? `Read the output of my site ${name} in Ararya Dev. Is something wrong, and how do I fix it?` : ""; read.empty = "It has not said anything yet"; read.last = () => output(name, what); Web.ask(["said", name, what], r => { read.rows = (r.error ? [] : r).filter(l => l.trim()).reverse().map(l => ({ text: l.replace(/\x1b\[[0-9;]*m/g, "") })); read.open = true; }); }
    FolderDialog { id: folder; title: "The folder of a project"; onAccepted: { const p = decodeURIComponent(String(selectedFolder)).replace("file://", ""); Web.run(["link", p.split("/").pop(), p]); } }

    Item {
        id: desk
        anchors.fill: parent
        visible: opacity > 0; opacity: hall.making ? 0 : 1
        Behavior on opacity { Anim { type: Anim.Effects } }
    Column {
        id: top
        opacity: 1 - read.opacity
        width: parent.width; spacing: 10
        Ban { visible: Web.error !== ""; words: Web.error; Btn { icon: "auto_awesome"; word: "Ask the AI"; onClicked: Shell.help("Ararya Dev says: " + Web.error + " Find out why, and help me to fix it.") } IconButton { icon: "close"; onClicked: Web.error = "" } }
        Ban { visible: Web.making || Web.made !== ""; icon: Web.making ? "construction" : "check_circle"; tone: Theme.accent; words: Web.making ? "Making a new site: " + Web.step : `${Web.made} is ready`
            Btn { visible: !Web.making; main: true; icon: "open_in_new"; word: "Open"; onClicked: { Qt.openUrlExternally(Web.madeUrl); Web.made = ""; } }
            Btn { visible: Web.making; icon: "visibility"; word: "Show"; onClicked: hall.form(true) }
            IconButton { visible: !Web.making; icon: "close"; onClicked: Web.made = "" } }
        Ban { visible: Web.ready && !hall.first && hall.d.need.length > 0; icon: "download"; tone: Theme.accent; words: "Your sites need " + hall.d.need.join(", ") + "."
            Btn { main: true; icon: "download"; word: "Set it up"; onClicked: Web.setup() } }
        Ban { visible: Web.ready && hall.d.need.length === 0 && !hall.d.plain; icon: "tag"; tone: Theme.accent; words: "Addresses end in :8480 for now. Finish the setup to lose that."
            Btn { icon: "check"; word: "Finish setup"; onClicked: Web.setup() } }
        Row {
            visible: Web.ready && !hall.first
            width: parent.width; spacing: 10
            Rectangle { id: power; width: pw.implicitWidth + 28; height: 40; radius: 20; color: Theme.card; opacity: hall.d.need.length ? 0.5 : 1
                Row { id: pw; anchors.centerIn: parent; spacing: 10
                    Label { anchors.verticalCenter: parent.verticalCenter; text: hall.d.on ? "All on" : "All off"; bold: true }
                    Toggle { anchors.verticalCenter: parent.verticalCenter; enabled: hall.d.need.length === 0 && !Web.busy; on: hall.d.on; onToggled: Web.run([hall.d.on ? "stop" : "start"]) } } }
            Field { id: find; width: parent.width - power.width - add.width - link.width - 30; implicitHeight: 40; radius: 20; hint: "Search sites" }
            Btn { id: link; implicitHeight: 40; radius: 20; icon: "folder_open"; word: "Add a folder"; onClicked: folder.open() }
            Btn { id: add; implicitHeight: 40; radius: 20; main: true; icon: "add"; word: "New site"; onClicked: hall.form(true) }
        }
    }
    ListView {
        id: list
        opacity: 1 - read.opacity
        anchors { top: top.bottom; topMargin: 12; bottom: parent.bottom; left: parent.left; right: parent.right }
        clip: true; spacing: 8; boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: hall.d.sites.filter(s => (s.name + s.kind).toLowerCase().includes(find.text.trim().toLowerCase())); objectProp: "name" }
        displaced: Transition { Anim { property: "y" } }
        delegate: Rectangle {
            id: one
            required property var modelData
            required property int index
            readonly property var s: modelData
            readonly property bool more: hall.open === s.name
            readonly property bool acting: Web.busy && Web.doing === s.name
            // an app that brings its own server is up when it runs, a PHP site when the web server is
            readonly property bool up: hall.d.on && !s.off && (!s.app || s.running.includes("app"))
            function run(args) { Web.run(args, s.name); }
            width: list.width; height: more ? 76 + opts.implicitHeight + 14 : 76; radius: 22; clip: true; color: Theme.card
            Behavior on height { Anim {} }
            Enter { of: one; order: one.index; dy: 30 }
            Rectangle { x: 16; y: 16; width: 44; height: 44; radius: one.up ? 22 : 14; color: Theme.surface; border { width: one.up ? 2 : 0; color: Theme.accent }
                Behavior on radius { Anim {} }
                Brand { anchors.centerIn: parent; of: one.s.kind; other: one.s.kind === "Proxy" ? "conversion_path" : "language"; size: 24; opacity: one.up ? 1 : 0.6 } }
            Column {
                x: 76; y: 18; width: parent.width - 76 - acts.width - 28; spacing: 2
                Label { width: parent.width; elide: Text.ElideRight; text: one.s.name; bold: true; font.pixelSize: Theme.px(15) }
                Label { width: parent.width; elide: Text.ElideRight; font.pixelSize: Theme.px(12); color: one.up ? Theme.accent : Theme.dim
                    text: one.acting ? "One moment" : !hall.d.on && !one.s.off ? "Everything is off  \u00b7  " + one.s.short : one.up ? [one.s.url.replace(/^http:\/\//, ""), ...one.s.running.filter(r => r !== "app").map(r => hall.names[r])].join("  \u00b7  ") : [one.s.off ? "Stopped" : one.s.app ? "Not running" : "", [one.s.kind, one.s.version].filter(x => x).join(" "), one.s.short].filter(x => x).join("  \u00b7  ") }
            }
            Row {
                id: acts
                anchors { right: parent.right; rightMargin: 14 } y: 19; spacing: 6
                Btn { implicitHeight: 38; radius: 19; icon: one.more ? "expand_less" : "tune"; word: one.more ? "Close" : "Manage"; onClicked: { hall.part = "daily"; hall.open = one.more ? "" : one.s.name; } }
                Btn { visible: one.s.dir !== ""; implicitHeight: 38; radius: 19; icon: "edit"; word: "Code"; onClicked: hall.code(one.s.dir) }
                Btn { visible: one.up; implicitHeight: 38; radius: 19; icon: "stop_circle"; word: "Stop"; onClicked: one.run(one.s.app && !one.s.off ? ["halt", one.s.name, "app"] : ["stop", one.s.name]) }
                Btn { visible: one.up; implicitHeight: 38; radius: 19; main: true; icon: "open_in_new"; word: "Open"; onClicked: Qt.openUrlExternally(one.s.url) }
                Btn { visible: !one.up; opacity: hall.d.need.length ? 0.5 : 1; enabled: hall.d.need.length === 0; implicitHeight: 38; radius: 19; main: true; icon: one.acting ? "hourglass_top" : "play_arrow"; word: "Start"
                    onClicked: { one.run(["start", one.s.name]); if (one.s.app && !one.s.wants.includes("app")) one.run(["run", one.s.name, "app"]); } }
            }
            Loader {
                id: opts
                y: 76; width: parent.width; active: one.more || opacity > 0; opacity: one.more ? 1 : 0
                Behavior on opacity { Anim { type: Anim.Effects } }
                sourceComponent: Column {
                    width: opts.width
                    SetRow { visible: !one.s.ready; title: "Its packages are missing"; note: "This project came without the PHP packages it needs. Composer gets them"; Btn { main: true; icon: "download"; word: "Get them"; onClicked: Web.plain("Packages of " + one.s.name, ["exec", one.s.name, "composer", "install", "--no-interaction"]) } }
                    Item { width: parent.width; height: 44; Chips { x: 18; y: 2; width: parent.width - 36; value: hall.part; onPicked: v => hall.part = v
                        options: [{ name: "Everyday", value: "daily" }, { name: "Settings", value: "set" }, { name: "Copy or remove", value: "end" }] } }
                    Column {
                        width: parent.width; visible: hall.part === "daily"
                        Repeater { model: one.s.can.filter(c => c !== "app" && c !== "share")
                            SetRow { id: aid; required property string modelData; readonly property bool on: one.s.running.includes(modelData); title: hall.names[modelData]; note: hall.notes[modelData] ?? ""
                                Btn { visible: aid.on; icon: "notes"; word: "Output"; onClicked: hall.output(one.s.name, aid.modelData) }
                                Toggle { anchors.verticalCenter: parent.verticalCenter; on: aid.on; onToggled: one.run([aid.on ? "halt" : "run", one.s.name, aid.modelData]) } } }
                        SetRow { visible: one.s.running.includes("app"); title: "The app"; note: "What it prints while it runs"; Btn { icon: "notes"; word: "Output"; onClicked: hall.output(one.s.name, "app") } }
                        SetRow { visible: one.s.kind === "Laravel"; title: "Laravel " + one.s.version; note: "Errors, PHP inside your app, and new tables"
                            Btn { icon: "notes"; word: "Log"; onClicked: hall.log(one.s.name) }
                            Btn { icon: "code"; word: "Tinker"; onClicked: Web.term(["exec", one.s.name, "php", "artisan", "tinker"]) }
                            Btn { icon: "table_rows"; word: "Migrate"; onClicked: Web.plain("Migrating " + one.s.name, ["exec", one.s.name, "php", "artisan", "migrate", "--no-interaction"]) } }
                        SetRow { visible: ["sqlite", "mariadb", "postgresql"].includes(one.s.db) && one.s.dbname !== ""; title: "Database"; note: one.s.db === "sqlite" ? "SQLite, a file inside the project" : `${one.s.dbname}, in ${one.s.db === "mariadb" ? "MariaDB" : "PostgreSQL"}`
                            Btn { icon: "table_rows"; word: "See tables"; onClicked: { Web.peek = { engine: one.s.db, db: one.s.dbname }; hall.tables(); } } }
                        SetRow { visible: one.s.dir !== ""; title: "Files"; note: one.s.short
                            Btn { icon: "terminal"; word: "Terminal"; onClicked: Web.term(["shell", one.s.name]) }
                            Btn { icon: "folder_open"; word: "Folder"; onClicked: Quickshell.execDetached(["xdg-open", one.s.dir]) }
                            Btn { visible: one.s.kind === "Laravel"; icon: "key"; word: ".env"; onClicked: Quickshell.execDetached({ command: DefaultApps.terminal(["sh", "-c", 'exec "$(command -v nvim || echo "${EDITOR:-vim}")" .env']), workingDirectory: one.s.dir }) } }
                        SetRow { id: pub; readonly property bool on: one.s.running.includes("share"); visible: one.s.dir !== ""; title: "Share"; note: on ? (one.s.shared || "Getting a link") : hall.d.tunnel ? "A public link, through Cloudflare. Anyone who has it can open the site until you turn this off. It closes by itself after 12 hours" : "A public link for others. Needs cloudflared"
                            Btn { visible: one.s.shared !== ""; icon: "content_copy"; word: "Copy"; onClicked: Quickshell.clipboardText = one.s.shared }
                            Btn { visible: !hall.d.tunnel; icon: "download"; word: "Install"; onClicked: Web.setup("share") }
                            Toggle { anchors.verticalCenter: parent.verticalCenter; visible: hall.d.tunnel; on: pub.on; onToggled: one.run([pub.on ? "halt" : "run", one.s.name, "share"]) } }
                        SetRow { visible: pub.visible && one.s.debug === "true"; title: "Debug mode is on"; note: pub.on ? "People with the link can see your passwords and keys on an error page. Turn it off now" : "Turn it off before you share: an error page then shows your passwords and keys"
                            Btn { main: pub.on; icon: "bug_report"; word: "Turn it off"; onClicked: one.run(["env", one.s.name, "APP_DEBUG", "false"]) } }
                    }
                    Column {
                        width: parent.width; visible: hall.part === "set"
                    SetRow { visible: one.s.app; title: "Starts with"; note: "{port} becomes its port, " + (one.s.port || "chosen at the first start")
                        Field { width: 320; value: one.s.start; onAccepted: t => one.run(["command", one.s.name, t]) } }
                    SetRow { title: "HTTPS"; note: !one.s.secure ? "https:// with a certificate of its own" : hall.d.trusted ? "Your browser trusts it" : "The browser warns until you trust the certificate"; Btn { visible: one.s.secure && !hall.d.trusted; icon: "verified_user"; word: "Trust it"; onClicked: Web.trust(true) } Toggle { anchors.verticalCenter: parent.verticalCenter; on: one.s.secure; onToggled: one.run([on ? "unsecure" : "secure", one.s.name]) } }
                    SetRow { visible: one.s.dir !== "" && !one.s.app && one.s.kind !== "Static"; title: "PHP version"; note: one.s.own ? "Only for this site" : "The one all sites use"
                        Chips { options: [...hall.d.phps.map(p => ({ name: p.id, value: p.id })), ...(one.s.own ? [{ name: "Same as all", value: "default" }] : [])]; value: one.s.php; onPicked: v => one.run(["php", v, one.s.name]) } }
                    SetRow { visible: one.s.dir !== "" && !one.s.app; title: "Web server"; note: "Apache reads .htaccess files"
                        Chips { options: ["Caddy", "Apache", "Nginx"].map(n => ({ name: n, value: n.toLowerCase(), brand: n === "Caddy" ? "" : n })); value: one.s.server; onPicked: v => { if (v !== "caddy" && !hall.d[v]) Web.setup(v); else one.run(["server", one.s.name, v]); } } }
                    SetRow { visible: one.s.dir !== ""; title: "Versions for this site"; note: Object.keys(one.s.tools).length ? Object.keys(one.s.tools).map(k => `${k} ${one.s.tools[k]}`).join(", ") : hall.d.mise ? "Node, Python, Go, Ruby, Java, Bun and more. For example node@22, then Enter" : "Another Node, Python, Go, Ruby or Java than the system has"
                        Field { visible: hall.d.mise; width: 180; hint: "node@22"; onSent: if (text.trim()) { Web.plain(text.trim() + " for " + one.s.name, ["tool", one.s.name, text.trim()]); text = ""; } }
                        Btn { visible: !hall.d.mise; icon: "download"; word: "Get mise"; onClicked: Web.setup("mise") } }
                    SetRow { visible: !one.s.app && one.s.dir !== ""; title: "Own rules"; note: "Extra lines for the web server of this site"; Btn { icon: "rule"; word: "Edit"; onClicked: Web.ask(["conf", one.s.server === "nginx" ? "nginx" : "caddy", one.s.name], r => { if (r.file) Quickshell.execDetached(DefaultApps.terminal(["sh", "-c", 'exec "$(command -v nvim || echo "${EDITOR:-vim}")" "$1"', "sh", r.file])); }) } }
                    }
                    Column {
                        width: parent.width; visible: hall.part === "end"
                    SetRow { visible: one.s.branch !== ""; title: "Second copy on another branch"; note: "Next to this one, with its own address and database. On " + one.s.branch + " now"
                        Field { width: 180; hint: "new-look"; onSent: if (text.trim() && !Web.making) { Web.make(["workspace", one.s.name, text.trim()]); text = ""; hall.form(true); } } }
                    SetRow { title: one.s.linked ? "Take it off the list" : "Remove this site"; note: one.s.linked ? "The folder stays where it is" : "The folder goes to the Trash. Its database stays"
                        HoldButton { implicitHeight: 38; icon: one.s.linked ? "link_off" : "delete"; word: one.s.linked ? "Hold to take off" : "Hold to remove"; onHeld: { fill = 0; hall.open = ""; one.run(["remove", one.s.name]); } } }
                    }
                }
            }
        }
    }
    Start { visible: hall.first && !Web.making; anchors { top: top.bottom; topMargin: Web.error || Web.made ? 14 : 0 } onMake: hall.form(true); onAdd: folder.open() }
    }
    Reader { id: read; property var last; onAgain: last?.() }
    Loader {
        id: sheet
        anchors.fill: parent; active: hall.making || opacity > 0; visible: opacity > 0; opacity: hall.making ? 1 : 0
        Behavior on opacity { Anim { type: Anim.Effects } }
        sourceComponent: NewSite { onDone: hall.form(false) }
    }
}
