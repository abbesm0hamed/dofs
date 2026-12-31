import QtQuick
import "Format.js" as Format

WidgetLayer {
    id: root
    key: "brightness"
    required property var sampler
    readonly property var stats: sampler.stats

    widget: WidgetButton {
        bar: root.bar
        visible: root.stats.brightness !== undefined && root.stats.brightness !== null
        width: visible ? implicitWidth : 0
        highlighted: true
        icon: "󰃠"
        text: Format.percent(root.stats.brightness)
        tooltip: "Brightness · scroll to adjust"
        onScrolled: delta => root.sampler.brightness(delta)
    }
}
