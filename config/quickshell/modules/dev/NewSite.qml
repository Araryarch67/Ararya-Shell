import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// What to make, how it is called, and where it gets to. The rest has good defaults.
Item {
    id: root
    signal done()
    readonly property var d: Web.data
    property string type: "laravel"            // laravel, wordpress, git, other
    property string look: ""                   // starter kit of Laravel
    property string made: "symfony"            // one of the others
    property string db: "sqlite"
    property bool git: true
    readonly property string kit: type === "laravel" ? look : type === "wordpress" ? "wordpress" : type === "other" ? made : ""
    readonly property string name: naming.text.trim()
    readonly property string slug: name.toLowerCase().replace(/[^a-z0-9-]+/g, "-").replace(/^-+|-+$/g, "")
    readonly property bool taken: d.sites.some(s => s.name === slug)
    readonly property string needs: type === "wordpress" ? "mariadb" : (type === "laravel" || type === "git") && db !== "sqlite" ? db : ""
    readonly property bool lacks: needs !== "" && !d.services.find(s => s.id === needs)?.have
    readonly property string engine: needs === "postgresql" ? "PostgreSQL" : "MariaDB"
    // why it cannot start yet
    readonly property string why: d.need.length ? "Set Ararya Dev up first" : type === "git" && !/^(https:\/\/|ssh:\/\/|git@)\S+$/.test(from.text.trim()) ? "Paste the Git address" : slug === "" ? "Give it a name" : taken ? "That name is taken" : lacks ? `Install ${engine} first` : ""
    readonly property var site: d.sites.find(s => s.name === Web.made) ?? null
    Component.onCompleted: if (flick.visible) naming.take()
    function go() { if (!why && !Web.making) Web.make(["make", JSON.stringify({ name: name, kit: kit, db: type === "wordpress" ? "mariadb" : db, git: type === "laravel" && git, clone: type === "git" ? from.text.trim() : "" })]); }

    Flickable {
        id: flick
        anchors.fill: parent
        visible: !Web.making && Web.made === "" && Web.trouble === ""
        clip: true; contentHeight: form.implicitHeight; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: form
            width: flick.width; spacing: 14
            Row {
                spacing: 10
                Repeater {
                    model: [{ id: "laravel", name: "Laravel", note: "A web app in PHP" }, { id: "wordpress", name: "WordPress", note: "A blog, shop or website" }, { id: "git", name: "From Git", note: "A project that is online" }, { id: "other", name: "Something else", note: "Symfony, Next.js, Astro ..." }]
                    Rectangle {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property bool on: root.type === modelData.id
                        width: (form.width - 30) / 4; height: 108; radius: on ? 32 : 20; color: on ? Theme.accent : Theme.card
                        Behavior on radius { Anim {} } Behavior on color { CAnim {} }
                        Enter { of: card; order: card.index }
                        Column {
                            anchors.centerIn: parent; spacing: 4
                            Brand { anchors.horizontalCenter: parent.horizontalCenter; of: card.modelData.id; other: "widgets"; size: 32; plain: card.on; tone: card.on ? Theme.accentText : Theme.variant }
                            Label { anchors.horizontalCenter: parent.horizontalCenter; text: card.modelData.name; bold: true; font.pixelSize: Theme.px(14); color: card.on ? Theme.accentText : Theme.text }
                            Label { anchors.horizontalCenter: parent.horizontalCenter; text: card.modelData.note; font.pixelSize: Theme.px(12); color: card.on ? Theme.accentText : Theme.dim }
                        }
                        StateLayer { onClicked: root.type = card.modelData.id }
                    }
                }
            }
            Group {
                SetRow { visible: root.type === "git"; title: "Git address"; note: "Only take projects you trust: setting one up runs its code"; Field { id: from; width: 330; hint: "https://github.com/you/project"; onTextChanged: if (!naming.input.activeFocus && text) naming.text = text.replace(/\.git$/, "").replace(/\/+$/, "").split(/[\/:]/).pop() } }
                SetRow { visible: root.type === "other"; title: "Framework"; height: Math.max(56, mk.implicitHeight + 24); Chips { id: mk; width: 520; options: root.d.kits.filter(k => k.id !== "wordpress").map(k => ({ name: k.name, value: k.id, brand: k.name })); value: root.made; onPicked: v => root.made = v } }
                SetRow { title: "Name"; note: root.taken ? "There is already a site with that name" : root.slug ? `Opens at ${root.slug}.localhost, files in ${root.d.parks[0]?.short ?? "~/Sites"}/${root.slug}` : "It becomes the address and the folder"; Field { id: naming; width: 330; hint: "My app"; wrong: root.taken; onSent: root.go() } }
                SetRow { visible: root.type === "laravel"; title: "Starts with"; note: root.look === "" ? "An empty app" : "Pages to sign up and log in, made with " + ({ react: "React", vue: "Vue", livewire: "Livewire", svelte: "Svelte" })[root.look]
                    Chips { value: root.look; onPicked: v => root.look = v; options: [{ name: "Nothing", value: "" }, ...["React", "Vue", "Livewire", "Svelte"].map(n => ({ name: n, value: n.toLowerCase(), brand: n }))] } }
                SetRow { visible: root.type === "laravel" || root.type === "git"; title: "Database"; note: root.db === "sqlite" ? "One file inside the project. Good to start with" : "Made for you and written into .env"
                    Chips { value: root.db; onPicked: v => root.db = v; options: [...["SQLite", "MariaDB", "PostgreSQL"].map(n => ({ name: n, value: n.toLowerCase(), brand: n }))] } }
                SetRow { visible: root.lacks; title: `${root.engine} is not installed yet`; note: "A terminal opens and asks for your password. Come back here after that"; Btn { main: true; icon: "download"; word: "Install"; onClicked: Web.setup(root.needs) } }
                SetRow { visible: root.type === "laravel"; title: "Track changes with Git"; note: "Starts a repository with a first commit"; Toggle { on: root.git; onToggled: root.git = !root.git } }
            }
            Item {
                width: parent.width; height: 46
                Btn { implicitHeight: 46; radius: 23; icon: "arrow_back"; word: "Back"; onClicked: root.done() }
                Row {
                    anchors.right: parent.right; spacing: 14
                    Label { anchors.verticalCenter: parent.verticalCenter; color: Theme.dim; text: root.why }
                    Btn { implicitHeight: 46; radius: 23; main: true; icon: "rocket_launch"; word: "Create"; enabled: root.why === ""; opacity: enabled ? 1 : 0.45; onClicked: root.go() }
                }
            }
        }
    }
    Column {
        anchors.fill: parent; spacing: 16
        visible: !flick.visible
        Row {
            spacing: 18
            Rara { size: 64; mood: Web.making ? "work" : Web.trouble ? "worry" : "happy" }
            Column {
                anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Label { text: Web.making ? "Making your site" : Web.trouble ? "That did not work" : `${Web.made} is ready`; bold: true; font.pixelSize: Theme.px(19) }
                Label { width: root.width - 100; wrapMode: Text.WordWrap; color: Web.trouble ? Theme.critical : Theme.dim; text: Web.making ? "The first one downloads a lot and can take minutes. You can close this window, it goes on" : Web.trouble || "It runs now. This is where everything is" }
            }
        }
        Item {
            width: parent.width; height: parent.height - 64 - 16 - 62
            // while it works: the steps on the left, what they say on the right
            Rectangle {
                anchors.fill: parent; radius: 22; color: Theme.card; visible: Web.making || Web.trouble !== ""
                Column {
                    id: stairs
                    x: 20; y: 18; width: 270; spacing: 12
                    Repeater { model: Web.phases
                        Row { id: ph; required property string modelData; required property int index; readonly property bool now: index === Web.phases.length - 1; spacing: 10
                            Icon { text: !ph.now ? "check_circle" : Web.making ? "pending" : "error"; filled: !ph.now; size: 20; color: ph.now && !Web.making ? Theme.critical : Theme.accent }
                            Label { width: 240; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: ph.modelData; bold: ph.now; color: ph.now ? Theme.text : Theme.dim } } }
                }
                ListView { anchors { fill: parent; leftMargin: 310; margins: 18 } clip: true; model: Web.steps; onCountChanged: positionViewAtEnd(); boundsBehavior: Flickable.StopAtBounds
                    delegate: Label { required property string modelData; width: ListView.view.width; elide: Text.ElideRight; text: modelData; color: Theme.dim; font.pixelSize: Theme.px(12) } }
            }
            Group {
                visible: !Web.making && Web.trouble === "" && Web.made !== ""
                SetRow { title: "In the browser"; note: Web.madeUrl; Btn { main: true; icon: "open_in_new"; word: "Open"; onClicked: Qt.openUrlExternally(Web.madeUrl) } }
                SetRow { visible: root.site !== null; title: "The code"; note: root.site?.short ?? ""
                    Btn { icon: "folder_open"; word: "Folder"; onClicked: Quickshell.execDetached(["xdg-open", root.site.dir]) }
                    Btn { icon: "edit"; word: "Code"; onClicked: Quickshell.execDetached({ command: DefaultApps.terminal(["sh", "-c", 'command -v nvim >/dev/null && exec nvim . || exec "${EDITOR:-vim}" .']), workingDirectory: root.site.dir }) } }
                SetRow { visible: (root.site?.db ?? "") !== ""; title: "Database"; note: root.site?.db === "sqlite" ? "SQLite, a file inside the project" : `${root.site?.dbname ?? ""}, on the Services page` }
                SetRow { visible: root.site?.kind === "Laravel"; title: "Mail"; note: "What the site sends lands on the Mail page here, never in a real mailbox" }
                SetRow { visible: root.site !== null; title: "Later"; note: "Start, stop, HTTPS and the PHP version are under Manage, next to its name in Sites" }
            }
        }
        Row {
            anchors.right: parent.right; spacing: 10
            Btn { visible: Web.making; implicitHeight: 42; radius: 21; icon: "close"; word: "Cancel"; onClicked: Web.unmake() }
            Btn { visible: Web.making; implicitHeight: 42; radius: 21; icon: "arrow_back"; word: "Back to sites"; onClicked: root.done() }
            Btn { visible: !Web.making && Web.trouble !== "" && Web.trouble !== "Stopped"; implicitHeight: 42; radius: 21; icon: "auto_awesome"; word: "Ask the AI"; onClicked: Shell.help("Making a new site in Ararya Dev did not work: " + Web.trouble + " Find out why, and help me to fix it.") }
            Btn { visible: !Web.making; implicitHeight: 42; radius: 21; icon: Web.trouble ? "arrow_back" : "add"; word: Web.trouble ? "Change something" : "Another one"; onClicked: { Web.made = ""; Web.trouble = ""; } }
            Btn { visible: !Web.making && Web.made !== ""; implicitHeight: 42; radius: 21; main: true; icon: "check"; word: "Done"; onClicked: { Web.made = ""; root.done(); } }
        }
    }
}
