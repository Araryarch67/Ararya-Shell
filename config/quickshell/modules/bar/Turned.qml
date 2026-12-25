import QtQuick
import qs.config

// Something drawn from top to bottom, laid on its side when the bar lies. What has to stand in it turns back by Theme.upright
Item {
    id: root
    property Item inner: children[0] ?? null
    implicitWidth: Theme.flat ? inner?.height ?? 0 : inner?.width ?? 0
    implicitHeight: Theme.flat ? inner?.width ?? 0 : inner?.height ?? 0
    width: implicitWidth; height: implicitHeight
    Binding { target: root.inner; property: "rotation"; value: -Theme.upright }
    Binding { target: root.inner; property: "x"; value: (root.width - (root.inner?.width ?? 0)) / 2 }
    Binding { target: root.inner; property: "y"; value: (root.height - (root.inner?.height ?? 0)) / 2 }
}
