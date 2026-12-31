import QtQuick
import Quickshell
import "../services"
import "Format.js" as Format

WidgetLayer {
    id: root
    key: "updates"
    required property var commands
    CommandStatus { id: updates; enabled: root.enabled; command: root.commands.script("check-updates"); interval: 3600000; timeout: 120000 }
    function refresh() { updates.refresh(); }

    widget: WidgetButton {
        bar: root.bar
        visible: !!updates.value.text
        width: visible ? implicitWidth : 0
        icon: "󰚰"
        text: Format.statusLabel(updates)
        tooltip: updates.plain(updates.value.tooltip)
        onClicked: root.commands.terminal(["bash", Quickshell.env("HOME") + "/dofs/dofs", "update"])
    }
}
