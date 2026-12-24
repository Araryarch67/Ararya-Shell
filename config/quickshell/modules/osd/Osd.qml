import QtQuick
import qs.config
import qs.components
import qs.services

Column {
    spacing: 12
    FilledSlider {
        icon: Sys.volumeIcon
        value: Sys.volume / 100
        onMoved: v => Sys.setVolume(v)
        onScrolled: s => Sys.changeVolume(s)
    }
    FilledSlider {
        visible: Sys.lightMax > 0
        icon: Sys.lightIcon
        value: Sys.light / 100
        onMoved: v => Sys.setLight(v)
        onScrolled: s => Sys.setLight(Sys.light / 100 + s * 0.05)
    }
}
