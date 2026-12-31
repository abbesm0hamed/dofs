import QtQuick
import "../services"

WidgetLayer {
    id: root
    key: "fingerprint"
    required property var commands
    CommandStatus { id: fingerprint; enabled: root.enabled; command: root.commands.script("fingerprint-status"); interval: 30000 }

    widget: WidgetButton {
        bar: root.bar
        visible: !!fingerprint.value.text
        width: visible ? implicitWidth : 0
        icon: fingerprint.plain(fingerprint.value.text)
        tooltip: fingerprint.plain(fingerprint.value.tooltip)
        foreground: root.bar.palette.yellow
        onClicked: root.commands.terminal(["bash", root.commands.configDir + "/quickshell/dofs/scripts/fingerprint-setup.sh", "setup"])
    }
}
