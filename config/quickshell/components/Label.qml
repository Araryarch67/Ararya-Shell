import QtQuick
import qs.config

Text {
    property bool caps: false
    property bool bold: false
    color: Theme.text
    textFormat: Text.PlainText
    font {
        family: Theme.textFont
        pixelSize: Theme.px(13)
        weight: bold ? Font.Bold : Font.Medium
        variableAxes: ({ wght: bold ? 700 : 500 })   // untuk font variabel seperti Space Grotesk
        capitalization: caps ? Font.AllUppercase : Font.MixedCase
        letterSpacing: caps ? 0.8 : 0
    }
    Behavior on color { CAnim {} }
}
