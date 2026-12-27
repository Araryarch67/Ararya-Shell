import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.disks
import qs.modules.settings
import qs.modules.dialogs

// Databases, caches, search, programs of your own, groups and cron jobs
Item {
    id: hall
    readonly property var d: Web.data
    property string tab: "services"
    property string open: ""
    readonly property var icons: ({ valkey: "bolt", meilisearch: "search", typesense: "search", minio: "cloud", mail: "mail" })     // the ones without a logo
    function table(engine, db, name, sql) { view.engine = engine; view.db = db; view.table = name ?? ""; Web.ask(["look", engine, db, name ?? "", sql ?? ""], r => { view.fault = r.error ?? ""; if (!r.error) { view.tables = r.tables; view.columns = r.columns; view.rows = r.rows; if (!name && !sql && r.tables.length) hall.table(engine, db, r.tables[0]); } view.open = true; }); }
    Component.onCompleted: if (Web.peek) { const p = Web.peek; Web.peek = null; table(p.engine, p.db); }
    property var kept: []
    function saves() { Web.ask(["db", "kept"], r => { if (!r.error) hall.kept = r; }); }
    onOpenChanged: saves()
    Connections { target: Web; function onSaidChanged() { hall.saves(); } }
    FileDialog { id: bring; property string engine; property string name; title: "A file with SQL"; nameFilters: ["SQL (*.sql)"]; onAccepted: Web.run(["db", "import", name, decodeURIComponent(String(selectedFile)).replace("file://", ""), "--on", engine], engine) }
    readonly property var files: d.sites.filter(s => s.db === "sqlite")

    Column {
        id: top
        opacity: 1 - view.opacity
        width: parent.width; spacing: 10
        Ban { visible: Web.error !== ""; words: Web.error; IconButton { icon: "close"; onClicked: Web.error = "" } }
        Ban { visible: Web.said !== ""; icon: "check_circle"; tone: Theme.accent; words: "Kept: " + Web.said; IconButton { icon: "close"; onClicked: Web.said = "" } }
        Chips { width: parent.width; options: [{ name: "Services", value: "services" }, { name: "Groups", value: "groups" }, { name: "Cron", value: "cron" }]; value: hall.tab; onPicked: v => hall.tab = v }
    }
    Flickable {
        id: flick
        opacity: 1 - view.opacity
        anchors { top: top.bottom; topMargin: 12; bottom: parent.bottom; left: parent.left; right: parent.right }
        clip: true; contentHeight: col.implicitHeight; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: flick.width; spacing: 8
            Repeater {
                model: ScriptModel { values: hall.tab === "services" ? hall.d.services : []; objectProp: "id" }
                Rectangle {
                    id: one
                    required property var modelData
                    required property int index
                    readonly property var s: modelData
                    readonly property bool more: hall.open === s.id && s.on && s.sql
                    width: col.width; height: more ? 72 + dbs.implicitHeight + 10 : 72; radius: 22; clip: true; color: Theme.card
                    Behavior on height { Anim {} }
                    Enter { of: one; order: one.index; dy: 30 }
                    Rectangle { x: 16; y: 14; width: 44; height: 44; radius: one.s.on ? 22 : 14; color: Theme.surface; border { width: one.s.on ? 2 : 0; color: Theme.accent }
                        Behavior on radius { Anim {} }
                        Brand { anchors.centerIn: parent; of: one.s.own ? "" : one.s.id; other: hall.icons[one.s.id] ?? "deployed_code"; size: 24; opacity: one.s.on ? 1 : 0.6 } }
                    Column {
                        x: 76; y: 16; width: parent.width - 76 - acts.width - 28; spacing: 2
                        Label { width: parent.width; elide: Text.ElideRight; text: one.s.name; bold: true; font.pixelSize: Theme.px(15) }
                        Label { width: parent.width; elide: Text.ElideRight; font.pixelSize: Theme.px(12); color: one.s.on ? Theme.accent : Theme.dim
                            text: Web.busy && Web.doing === one.s.id ? "One moment" : one.s.on ? [one.s.port ? "127.0.0.1:" + one.s.port : "Running", one.s.sql ? `${one.s.dbs.length} databases` : ""].filter(x => x).join("  \u00b7  ") : !one.s.have && one.s.aur ? "Only in the AUR: " + one.s.aur : one.s.note || "Database" }
                    }
                    Row {
                        id: acts
                        anchors { right: parent.right; rightMargin: 14 } y: 17; spacing: 6
                        Btn { visible: one.s.on && one.s.page !== "" && (one.s.id !== "mariadb" || hall.d.on); implicitHeight: 38; radius: 19; icon: "open_in_new"; word: one.s.id === "mariadb" ? "phpMyAdmin" : "Open"; onClicked: Qt.openUrlExternally(one.s.page) }
                        Btn { visible: one.s.on && one.s.sql; implicitHeight: 38; radius: 19; icon: one.more ? "expand_less" : "database"; word: "Databases"; onClicked: hall.open = one.more ? "" : one.s.id }
                        HoldButton { visible: one.s.own && !one.s.on; implicitHeight: 38; icon: "delete"; word: "Hold to remove"; onHeld: { fill = 0; Web.run(["own", JSON.stringify({ name: one.s.id, remove: true })]); } }
                        Btn { visible: !one.s.have && one.s.aur === ""; implicitHeight: 38; radius: 19; icon: "download"; word: "Install"; onClicked: Web.setup(one.s.id) }
                        Btn { visible: one.s.have; implicitHeight: 38; radius: 19; main: !one.s.on; icon: one.s.on ? "stop_circle" : "play_arrow"; word: one.s.on ? "Stop" : "Start"; onClicked: Web.run(["service", one.s.on ? "stop" : "start", one.s.id], one.s.id) }
                    }
                    Column {
                        id: dbs
                        y: 72; width: parent.width; visible: one.more
                        SetRow { title: "New database"; note: one.s.id === "mariadb" ? "User root, no password. phpMyAdmin: dev / dev" : "User postgres, no password"; Field { id: fresh; width: 200; hint: "shop"; onSent: mk.clicked() } Btn { id: mk; icon: "add"; word: "Create"; onClicked: if (fresh.text.trim()) { Web.run(["db", "create", fresh.text.trim(), "--on", one.s.id], one.s.id); fresh.text = ""; } } }
                        Repeater {
                            model: one.s.dbs
                            SetRow {
                                id: base
                                required property var modelData
                                title: modelData.name; note: [modelData.size > 1048576 ? (modelData.size / 1048576).toFixed(1) + " MB" : Math.round(modelData.size / 1024) + " KB", modelData.used.length ? "used by " + modelData.used.join(", ") : ""].filter(x => x).join("  \u00b7  ")
                                Btn { icon: "table_rows"; word: "Look"; onClicked: hall.table(one.s.id, base.modelData.name) }
                                Btn { icon: "save"; word: "Backup"; onClicked: Web.run(["db", "backup", base.modelData.name, "--on", one.s.id], one.s.id) }
                                Btn { icon: "terminal"; word: "SQL"; onClicked: Web.term(["db", "shell", base.modelData.name, "--on", one.s.id]) }
                                HoldButton { implicitHeight: 34; icon: "delete"; word: "Hold to drop"; onHeld: { fill = 0; Web.run(["db", "drop", base.modelData.name, "--on", one.s.id], one.s.id); } }
                            }
                        }
                        SetRow { title: "Bring one in"; note: "From a .sql file, into a new database or on top of one that is there"; Field { id: into; width: 200; hint: "shop" } Btn { icon: "upload_file"; word: "Choose a file"; onClicked: if (into.text.trim()) { bring.engine = one.s.id; bring.name = into.text.trim(); bring.open(); } else into.take() } }
                        Repeater {
                            model: hall.kept.filter(k => k.on === one.s.id).slice(0, 8)
                            SetRow { id: old; required property var modelData; title: "Backup of " + modelData.name; note: Qt.formatDateTime(new Date(modelData.time * 1000), "d MMM yyyy, HH:mm") + "  \u00b7  " + (modelData.size > 1048576 ? (modelData.size / 1048576).toFixed(1) + " MB" : Math.max(1, Math.round(modelData.size / 1024)) + " KB")
                                HoldButton { implicitHeight: 34; icon: "history"; word: "Hold to put back"; onHeld: { fill = 0; Web.run(["db", "restore", old.modelData.file, "--on", one.s.id], one.s.id); } } }
                        }
                    }
                }
            }
            Group {
                visible: hall.tab === "services" && hall.files.length > 0; title: "SQLite"
                Repeater { model: hall.files; SetRow { required property var modelData; title: modelData.name; note: "database/database.sqlite"; Btn { icon: "table_rows"; word: "Look"; onClicked: hall.table("sqlite", modelData.dbname) } } }
            }
            Group {
                visible: hall.tab === "services"; title: "More"
                SetRow { title: "phpMyAdmin"; note: hall.d.pma ? "Opens from MariaDB while Ararya Dev is on" : "MariaDB in the browser"; Btn { visible: !hall.d.pma; icon: "download"; word: "Install"; onClicked: Web.setup("phpmyadmin") } Icon { visible: hall.d.pma; text: "check_circle"; filled: true; size: 22; color: Theme.accent } }
                SetRow { title: "Backup every day"; note: "Of every database that runs. The last seven are kept in ~/.local/share/ararya/dev/backups"; Toggle { on: hall.d.daily; onToggled: Web.run(["set", JSON.stringify({ daily: !on })]) } }
                SetRow { title: "A program of your own"; note: "Runs like the others, and starts with a group"; Field { id: on1; width: 130; hint: "Name" } Field { id: oc; width: 250; hint: "Command"; onSent: ob.clicked() } Btn { id: ob; icon: "add"; word: "Add"; onClicked: if (on1.text.trim() && oc.text.trim()) { Web.run(["own", JSON.stringify({ name: on1.text.trim(), cmd: oc.text.trim() })]); on1.text = ""; oc.text = ""; } } }
            }
            // groups
            Repeater {
                model: hall.tab === "groups" ? hall.d.groups : []
                Rectangle {
                    id: g
                    required property var modelData
                    readonly property bool on: modelData.services.every(k => hall.d.services.find(s => s.id === k)?.on) && modelData.sites.every(n => { const s = hall.d.sites.find(x => x.name === n); return s && !s.off && hall.d.on; })
                    width: col.width; height: 72; radius: 22; color: Theme.card
                    Column { x: 22; width: parent.width - ga.width - 60; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Label { width: parent.width; elide: Text.ElideRight; text: g.modelData.name; bold: true; font.pixelSize: Theme.px(15) }
                        Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(12); text: [...g.modelData.services, ...g.modelData.sites].join(", ") } }
                    Row { id: ga; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } spacing: 6
                        HoldButton { implicitHeight: 38; icon: "delete"; word: "Hold to remove"; onHeld: { fill = 0; Web.run(["group", JSON.stringify({ name: g.modelData.name, remove: true })]); } }
                        Btn { implicitHeight: 38; radius: 19; main: !g.on; icon: g.on ? "stop_circle" : "play_arrow"; word: g.on ? "Stop" : "Start"; onClicked: Web.run(["group", g.on ? "stop" : "start", g.modelData.name]) } }
                }
            }
            Group {
                id: ng
                visible: hall.tab === "groups"; title: "New group"
                property var picked: ({})
                SetRow { title: "Name"; note: "Everything in it starts and stops together, services first"; Field { id: gn; width: 240; hint: "Work" } }
                Item { width: parent.width; height: some.implicitHeight + 20
                    Flow { id: some; x: 18; y: 8; width: parent.width - 36; spacing: 8
                        Repeater { model: [...hall.d.services.filter(s => s.have).map(s => ({ id: s.id, name: s.name, kind: "services" })), ...hall.d.sites.map(s => ({ id: s.name, name: s.name, kind: "sites" }))]
                            Rectangle { id: pick; required property var modelData; readonly property string key: modelData.kind + ":" + modelData.id; readonly property bool on: !!ng.picked[key]; width: pw.implicitWidth + 24; height: 30; radius: 15; color: on ? Theme.accent : Theme.surface
                                Label { id: pw; anchors.centerIn: parent; text: pick.modelData.name; bold: pick.on; color: pick.on ? Theme.accentText : Theme.variant; font.pixelSize: Theme.px(12) }
                                StateLayer { onClicked: ng.picked = Object.assign({}, ng.picked, { [pick.key]: !pick.on }) } } } } }
                SetRow { title: ""; Btn { main: true; icon: "add"; word: "Create"; onClicked: { const of = k => Object.keys(ng.picked).filter(x => ng.picked[x] && x.startsWith(k + ":")).map(x => x.slice(k.length + 1)); if (gn.text.trim()) { Web.run(["group", JSON.stringify({ name: gn.text.trim(), services: of("services"), sites: of("sites") })]); gn.text = ""; ng.picked = {}; } } } }
            }
            // cron
            Group {
                visible: hall.tab === "cron" && hall.d.cron.length > 0; title: "Runs by itself"
                Repeater { model: hall.d.cron; SetRow { id: cj; required property var modelData; title: modelData.name; note: `Every ${modelData.every}: ${modelData.cmd}`; HoldButton { implicitHeight: 36; icon: "delete"; word: "Hold to remove"; onHeld: { fill = 0; Web.run(["cron", JSON.stringify({ name: cj.modelData.name, remove: true })]); } } } }
            }
            Group {
                id: nc
                visible: hall.tab === "cron"; title: "New job"
                property string every: "hour"
                SetRow { title: "Name"; Field { id: cn; width: 330; hint: "Clean cache" } }
                SetRow { title: "Command"; Field { id: cc; width: 330; hint: "php artisan cache:prune" } }
                SetRow { title: "In the folder of"; note: "It uses the PHP version of that site"; Chips { id: cs; width: 420; options: [{ name: "Home", value: "" }, ...hall.d.sites.filter(s => s.dir).slice(0, 8).map(s => ({ name: s.name, value: s.dir }))]; value: ""; onPicked: v => value = v } }
                SetRow { title: "Every"; Chips { options: ["minute", "5 minutes", "hour", "day", "week"].map(x => ({ name: x, value: x })); value: nc.every; onPicked: v => nc.every = v } }
                SetRow { title: ""; note: "Laravel's own schedule is a switch on its site"; Btn { main: true; icon: "add"; word: "Add"; onClicked: if (cn.text.trim() && cc.text.trim()) { Web.run(["cron", JSON.stringify({ name: cn.text.trim(), cmd: cc.text.trim(), dir: cs.value, every: nc.every })]); cn.text = ""; cc.text = ""; } } }
            }
        }
    }
    // a look into a database
    Rectangle {
        id: view
        property bool open: false
        property string engine
        property string db
        property string table
        property string fault
        property var tables: []
        property var columns: []
        property var rows: []
        anchors.fill: parent; radius: 26; color: Theme.card; visible: opacity > 0; opacity: open ? 1 : 0; scale: open ? 1 : 0.97
        Behavior on opacity { Anim { type: Anim.Effects } } Behavior on scale { Anim {} }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: w => w.accepted = true }
        Label { x: 22; y: 18; text: view.engine === "sqlite" ? "SQLite" : view.db; bold: true; font.pixelSize: Theme.px(16) }
        Field { id: ask; anchors { right: shut.left; rightMargin: 10 } y: 12; width: parent.width - 330; hint: "SQL, then Enter"; onSent: if (text.trim()) hall.table(view.engine, view.db, view.table, text.trim()) }
        IconButton { id: shut; anchors { right: parent.right; rightMargin: 14 } y: 12; icon: "close"; onClicked: view.open = false }
        ListView {
            x: 12; y: 60; width: 170; height: parent.height - 72; clip: true; model: view.tables; spacing: 2; boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle { id: tb; required property string modelData; readonly property bool on: view.table === modelData; width: 170; height: 34; radius: 17; color: on ? Theme.selected : "transparent"
                Label { x: 14; width: 144; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: tb.modelData; color: tb.on ? Theme.selectedText : Theme.variant } StateLayer { onClicked: { ask.text = ""; hall.table(view.engine, view.db, tb.modelData); } } }
        }
        Flickable {
            id: sheet
            x: 192; y: 60; width: parent.width - 204; height: parent.height - 72; clip: true; visible: view.fault === ""; boundsBehavior: Flickable.StopAtBounds
            contentWidth: Math.max(width, view.columns.length * 150); contentHeight: height
            Row { id: heads; Repeater { model: view.columns; Label { required property string modelData; width: 150; height: 30; elide: Text.ElideRight; text: modelData; bold: true; color: Theme.accent } } }
            ListView {
                y: 32; width: sheet.contentWidth; height: sheet.height - 32; clip: true; model: view.rows; boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle { id: line; required property var modelData; required property int index; width: sheet.contentWidth; height: 30; radius: 8; color: index % 2 ? "transparent" : Theme.surface
                    Row { Repeater { model: line.modelData; Label { required property string modelData; width: 150; height: 30; leftPadding: 4; rightPadding: 8; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: modelData.replace(/\s+/g, " "); font.pixelSize: Theme.px(12); color: modelData === "NULL" ? Theme.dim : Theme.text } } } }
            }
        }
        Label { visible: view.fault !== ""; x: 200; y: 70; width: parent.width - 230; wrapMode: Text.WordWrap; text: view.fault; color: Theme.critical }
        Label { visible: view.fault === "" && view.rows.length === 0; x: 200; y: 110; text: view.tables.length ? "No rows" : "No tables yet"; color: Theme.dim }
    }
}
