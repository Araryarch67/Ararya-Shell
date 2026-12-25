import QtQuick
import qs.config
import qs.components
import qs.services

Rectangle {
    id: card
    color: Theme.card
    radius: 28
    property int order: 0
    property int page: 0          // dashboard tab it belongs to
    // only when the dashboard opens: between tabs the page moves as a whole
    Enter { id: enter; of: card; order: card.order; tilt: -38; dy: 44; when: false }
    Component.onCompleted: if (Shell.tab === page) enter.go()
    Behavior on color { CAnim {} }
}
