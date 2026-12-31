import QtQuick
import "../services"
import "Format.js" as Format

WidgetLayer {
    id: root
    key: "monitoring"
    required property var commands
    CommandStatus { id: docker; enabled: root.enabled; command: root.commands.script("docker-event-status"); interval: 30000 }
    required property var sampler
    readonly property var stats: sampler.stats

    widget: Row {
        id: monitoringGroup
        property bool expanded: false
        height: root.bar.settings.height
        Item {
            id: metricsDrawer
            objectName: "monitoringMetrics"
            width: monitoringGroup.expanded ? metrics.width : 0
            height: parent.height
            clip: true
            visible: width > 0
            enabled: monitoringGroup.expanded
            Behavior on width {
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }
            Row {
                id: metrics
                anchors.right: parent.right
                height: parent.height
                WidgetButton {
                    bar: root.bar
                    visible: !!docker.value.text
                    width: visible ? implicitWidth : 0
                    icon: "󰡨"
                    text: Format.statusLabel(docker)
                    tooltip: docker.plain(docker.value.tooltip)
                    onClicked: root.commands.terminal(["lazydocker"])
                }
                WidgetButton { bar: root.bar; icon: "󰋊"; text: Format.percent(root.stats.storage); tooltip: "Home filesystem usage"; onClicked: root.commands.terminal(["btop"]) }
                WidgetButton { bar: root.bar; icon: ""; text: Format.percent(root.stats.memory); tooltip: "Memory: " + (root.stats.memoryUsedGiB || "—") + " / " + (root.stats.memoryTotalGiB || "—") + " GiB"; onClicked: root.commands.terminal(["btop"]) }
                WidgetButton { bar: root.bar; icon: ""; text: Format.percent(root.stats.cpu); tooltip: root.sampler.statsConnected ? "CPU usage" : "System sampler unavailable; retrying"; onClicked: root.commands.terminal(["btop"]) }
            }
        }
        WidgetButton {
            bar: root.bar
            objectName: "monitoringToggle"
            icon: monitoringGroup.expanded ? "" : ""
            tooltip: monitoringGroup.expanded ? "Hide performance metrics" : "Show performance metrics"
            onClicked: button => {
                if (button === Qt.LeftButton)
                    monitoringGroup.expanded = !monitoringGroup.expanded;
            }
        }
    }
}
