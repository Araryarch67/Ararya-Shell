import QtQuick
import qs.config
import qs.components
import qs.modules.settings

// Extra questions an app may add. Without options it is a switch.
Column {
    id: root
    property var list: []
    property var values: ({})
    readonly property var answer: list.map(c => [c.id, values[c.id] ?? c.value])
    spacing: 8
    Repeater {
        model: root.list
        Item {
            id: row
            required property var modelData
            readonly property string value: root.values[modelData.id] ?? modelData.value
            function set(v) { root.values = Object.assign({}, root.values, { [modelData.id]: v }); }
            width: root.width; height: 32
            Label { anchors { left: parent.left; right: side.left; rightMargin: 12; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; text: row.modelData.name }
            Row {
                id: side
                anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 6
                Toggle { visible: row.modelData.options.length === 0; on: row.value === "true"; onToggled: row.set(on ? "false" : "true") }
                Repeater {
                    model: row.modelData.options
                    Btn { required property var modelData; word: modelData[1]; main: row.value === modelData[0]; implicitHeight: 30; radius: 15; onClicked: row.set(modelData[0]) }
                }
            }
        }
    }
}
