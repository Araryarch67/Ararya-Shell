pragma Singleton
import QtQuick
import Quickshell

// What a wallpaper can be made of. The order is the one in style.frag
Singleton {
    readonly property var list: [
        { id: "characters", name: "Characters", note: "ASCII art, edges included" }, { id: "arcade", name: "Arcade", note: "Pac-Man, ghosts and pills" },
        { id: "dots", name: "Dots", note: "Like a printed newspaper" }, { id: "pixels", name: "Pixels", note: "An old game" },
        { id: "bricks", name: "Bricks", note: "Built, not painted" }, { id: "dither", name: "Dither", note: "Few colors, many points" },
        { id: "lines", name: "Lines", note: "Thick where it is light" }, { id: "diamonds", name: "Diamonds", note: "Cut and set" }
    ]
    readonly property var ids: list.map(s => s.id)
    // how it moves, in the order of style.frag
    readonly property var motions: ["none", "twinkle", "rain", "wave"]
    // columns and rows for a surface; characters are twice as high as wide
    function grid(kind, unit, w, h) {
        const u = Math.max(4, unit) * (kind === "arcade" ? 1.35 : kind === "bricks" ? 1.25 : 1);
        return Qt.vector2d(Math.max(1, Math.round(w / (kind === "characters" ? u / 2 : u))), Math.max(1, Math.round(h / u)));
    }
    function layerSize(kind, unit, w, h) { const g = grid(kind, unit, w, h); return Qt.size(g.x * 4, g.y * 4); }
}
