import QtQuick
import qs.config
import qs.components

SetRow {
    id: root
    property string key
    Toggle { on: Config.s[root.key]; onToggled: Config.s[root.key] = !Config.s[root.key] }
}
