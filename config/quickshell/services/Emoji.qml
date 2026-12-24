pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import qs.services

// Names and search words come from Unicode CLDR through emojibase (MIT). [character, name, words]
Singleton {
    id: root
    property var all: []
    function load() { if (!all.length) file.path = Quickshell.shellPath("assets/emoji.json"); }
    FileView {
        id: file
        printErrors: false
        onLoaded: { try { root.all = JSON.parse(text()); } catch (e) { console.warn("emoji:", e); } }
    }
    function search(q) {
        const mine = Config.s.emoji;
        if (q === "") {
            const first = mine.map(c => all.find(e => e[0] === c)).filter(e => e);
            return first.concat(all.filter(e => !mine.includes(e[0])));
        }
        const words = q.split(/\s+/);
        const rank = (e, w) => { const n = e[1].split(/[\s:\-]+/); return n.includes(w) ? 4 : n.some(x => x.startsWith(w)) ? 3 : (" " + e[2]).includes(" " + w) ? 2 : e[1].includes(w) ? 1 : 0; };
        return all.map((e, i) => { const r = words.map(w => rank(e, w)); return { e, i, s: Math.min(...r) === 0 ? 0 : r.reduce((a, b) => a + b, 0) * 10 + (e[1] === q ? 30 : 0) + (mine.includes(e[0]) ? 8 : 0) }; })
            .filter(x => x.s > 0).sort((a, b) => b.s - a.s || a.i - b.i).map(x => x.e);
    }
    // The clipboard carries it, then the window you came from is told to paste. Kept out of the clipboard history.
    function use(c, paste) {
        const typed = paste && Hyprland.activeToplevel !== null;
        Shell.close();
        Config.s.emoji = [c, ...Config.s.emoji.filter(x => x !== c)].slice(0, 22);
        Quickshell.execDetached(["wl-copy", "--sensitive", "--", c]);
        if (typed) put.restart();
    }
    Timer {
        id: put
        interval: 180      // the keyboard goes back to the window first
        onTriggered: Quickshell.execDetached(["sh", "-c", `
            class=$(hyprctl activewindow -j | sed -n 's/^ *"class": "\\(.*\\)",$/\\1/p')
            [ -n "$class" ] || exit 0
            case $(printf %s "$class" | tr A-Z a-z) in
                *kitty*|*foot*|*alacritty*|*ghostty*|*wezterm*|*konsole*|*terminal*|*console*|*ptyxis*|*tilix*|*xterm*) mods="CTRL SHIFT" ;;
                *) mods=CTRL ;;
            esac
            hyprctl dispatch "hl.dsp.send_shortcut({ mods = \\"$mods\\", key = \\"V\\", window = \\"activewindow\\" })"`])
    }
}
