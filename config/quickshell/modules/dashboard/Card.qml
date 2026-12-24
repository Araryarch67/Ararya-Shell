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
    Enter { of: card; order: card.order; tilt: -38; dy: 44; when: Shell.tab === card.page }
    Behavior on color { CAnim {} }
}
