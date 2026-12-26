import QtQuick
import qs.config

// Ikon Material Symbols Rounded lewat namanya, misalnya "volume_up".
// Karakter lain (logo distro) digambar dengan Nerd Font.
Text {
    property int size: 18     // the drawing comes in three finenesses, since each one is a font of its own in memory
    property bool filled: false
    readonly property bool symbol: /^[a-z][a-z0-9_]+$/.test(text)
    color: Theme.text
    textFormat: Text.PlainText
    renderType: symbol && filled ? Text.CurveRendering : Text.NativeRendering   // the native renderer breaks small filled icons
    font {
        family: symbol ? Theme.symbolFont : Theme.iconFont
        pixelSize: symbol ? Math.round(size * 1.12) : size
        variableAxes: symbol ? { FILL: filled ? 1 : 0, wght: 350, GRAD: 0, opsz: size <= 22 ? 20 : size <= 34 ? 28 : 48 } : {}
    }
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    Behavior on color { CAnim {} }
}
