import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

// Ararya Shell lock screen. Runs on its own, so a problem in the bar cannot touch it.
// Started by ~/.config/hypr/scripts/lock.sh, which falls back to hyprlock if this one dies.
// ARARYA_LOCK_THEME may name the folder of a qylock theme; those are SDDM themes, so the
// objects SDDM gives a theme (sddm, config, userModel, sessionModel, keyboard) are made below.
ShellRoot {
    id: root
    property string password: ""
    readonly property string theme: Quickshell.env("ARARYA_LOCK_THEME") ?? ""
    property bool plain: theme === ""       // the built-in look, also when a theme fails
    signal failed(string message)
    Component.onCompleted: Quickshell.watchFiles = false      // never reload while locked

    function check(text) {
        if (pam.active) return;
        password = text;
        if (!pam.start()) { password = ""; fail("CANNOT CHECK PASSWORD"); }
    }
    function fail(message) { failed(message); sddm.loginFailed(); }
    function open() { lock.locked = false; Qt.quit(); }
    PamContext {
        id: pam
        config: Quickshell.env("ARARYA_LOCK_PAM") || "login"
        onResponseRequiredChanged: if (responseRequired) { respond(root.password); root.password = ""; }
        onCompleted: result => {
            root.password = "";
            if (result === PamResult.Success) {
                if (root.plain) { root.open(); return; }
                root.sddm.loginSucceeded();
                goodbye.start();
            } else root.fail(result === PamResult.MaxTries ? "TOO MANY TRIES" : result === PamResult.Error ? "CANNOT CHECK PASSWORD" : "ACCESS DENIED");
        }
    }
    // some themes play something after the password was right
    Timer { id: goodbye; interval: /bioshock/.test(root.theme) ? 900 : /clockwork/.test(root.theme) && root.config.enableWindup === "true" ? 500 : 100; onTriggered: root.open() }

    // ---- what SDDM would offer
    readonly property string user: Quickshell.env("USER") ?? ""
    readonly property var config: {
        const r = {};
        for (const line of settings.text().split("\n")) {
            const m = /^\s*([^#;\[=][^=]*?)\s*=\s*(.*?)\s*$/.exec(line);
            if (m) r[m[1]] = m[2].replace(/^"(.*)"$/, "$1");
        }
        return r;
    }
    FileView { id: settings; path: root.theme === "" ? "" : root.theme + "/theme.conf"; blockLoading: true; printErrors: false }
    readonly property QtObject keyboard: QtObject { property bool numLock: false; property bool capsLock: false }
    readonly property QtObject sddm: QtObject {
        property string hostName: Quickshell.env("HOSTNAME") ?? ""
        property bool canPowerOff: true
        property bool canReboot: true
        property bool canSuspend: true
        signal loginFailed()
        signal loginSucceeded()
        function login(user, password, session) { root.check(password); }
        function reboot() { Quickshell.execDetached(["systemctl", "reboot"]); }
        function suspend() { Quickshell.execDetached(["systemctl", "suspend"]); }
        function powerOff() { Quickshell.execDetached(["systemctl", "poweroff"]); }
    }
    readonly property ListModel userModel: ListModel {
        property string lastUser: root.user
        property int lastIndex: 0
        function index(row, column) { return row; }
        function rowCount() { return count; }
        function data(row, role) { return row >= 0 && row < count ? (role === Qt.UserRole + 2 ? get(row).realName : get(row).name) : ""; }
        Component.onCompleted: append({ name: root.user, realName: root.user, icon: "", homeDir: Quickshell.env("HOME") ?? "" })
    }
    readonly property ListModel sessionModel: ListModel {
        property int lastIndex: 0
        function index(row, column) { return row; }
        function rowCount() { return count; }
        function data(row, role) { return row >= 0 && row < count ? get(row).name : ""; }
        Component.onCompleted: append({ name: Quickshell.env("XDG_CURRENT_DESKTOP") || "Session", file: "" })
    }

    WlSessionLock {
        id: lock
        locked: true
        WlSessionLockSurface {
            id: surface
            color: "black"
            Loader {
                id: themed
                anchors.fill: parent
                active: !root.plain
                focus: active
                source: active ? "file://" + root.theme + "/Main.qml" : ""
                onLoaded: item.forceActiveFocus()
                onStatusChanged: if (status === Loader.Error) { console.warn("lock theme failed:", source); root.plain = true; }
            }
            // a way out if a theme shows no working password field
            Shortcut { sequence: "F12"; onActivated: root.plain = true }
            Loader {
                anchors.fill: parent
                active: root.plain
                focus: active
                sourceComponent: LockView {
                    id: view
                    busy: pam.active
                    Component.onCompleted: forceActiveFocus()
                    onSubmit: password => root.check(password)
                    onPower: action => Quickshell.execDetached(["systemctl", action])
                    Connections { target: root; function onFailed(message) { view.fail(message); } }
                }
            }
        }
    }
}
