import QtQuick
import qs.config
import qs.components

// One-line text box; Enter or leaving it accepts, Esc goes back
Rectangle {
    id: root
    property string value
    property string hint
    property bool wrong: false
    property alias text: input.text
    property alias echoMode: input.echoMode
    signal accepted(string text)
    readonly property bool navStop: true
    property alias input: input
    signal sent()                       // Enter
    function take() { input.forceActiveFocus(Qt.TabFocusReason); }
    implicitWidth: 200; implicitHeight: 34
    radius: 17
    color: Theme.surface
    border { width: input.activeFocus || wrong ? 1.5 : 0; color: wrong ? Theme.critical : Theme.accent }
    onValueChanged: if (!input.activeFocus) input.text = value
    Component.onCompleted: input.text = value
    Label { x: 14; width: parent.width - 28; anchors.verticalCenter: parent.verticalCenter; visible: input.text === ""; text: root.hint; color: Theme.dim; elide: Text.ElideRight }
    TextInput {
        id: input
        x: 14; width: parent.width - 28
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        selectByMouse: true
        color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
        font { family: Theme.textFont; pixelSize: Theme.px(13); weight: Font.Medium; variableAxes: ({ wght: 500 }) }
        onEditingFinished: if (text !== root.value) root.accepted(text)
        onAccepted: root.sent()
        Keys.onEscapePressed: { text = root.value; focus = false; }
        onActiveFocusChanged: if (activeFocus) selectAll(); else cursorPosition = 0
    }
}
