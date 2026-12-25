import QtQuick
import qs.config

// Things in a row along the bar: below each other at the sides, beside each other at the top and the bottom
Grid {
    readonly property bool flat: Theme.flat
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter
    // one is let go before the other is set, or the grid has room for a single thing in between
    function lay() { if (flat) { columns = -1; rows = 1; } else { rows = -1; columns = 1; } }
    onFlatChanged: lay()
    Component.onCompleted: lay()
}
