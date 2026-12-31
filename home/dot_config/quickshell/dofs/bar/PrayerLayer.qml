import QtQuick
import "../services"

WidgetLayer {
    id: root
    key: "prayer"
    required property var commands
    CommandStatus { id: prayer; enabled: root.enabled; command: root.commands.script("next-prayer"); interval: 60000; timeout: 45000; json: false }

    widget: WidgetButton {
        bar: root.bar
        highlighted: true
        text: prayer.value.text || "Prayer —"
        tooltip: prayer.error || "Next prayer: " + text
        maximumWidth: 180
    }
}
