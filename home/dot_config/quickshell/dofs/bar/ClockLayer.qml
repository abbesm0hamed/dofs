import QtQuick
import Quickshell

WidgetLayer {
    id: root
    key: "clock"
    // Both monitors read one timer, released when the module is disabled.
    Loader {
        id: clock
        active: root.enabled
        sourceComponent: SystemClock { precision: SystemClock.Minutes }
    }

    widget: WidgetButton {
        bar: root.bar
        highlighted: true
        highlightColor: Qt.darker(root.bar.palette.surface, 1.5)
        text: clock.item ? Qt.formatDateTime(clock.item.date, "dd, HH:mm") : ""
        tooltip: clock.item ? Qt.formatDateTime(clock.item.date, "dddd, d MMMM yyyy") : ""
    }
}
