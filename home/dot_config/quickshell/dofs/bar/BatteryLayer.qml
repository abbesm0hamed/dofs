import QtQuick
import Quickshell.Services.UPower
import "Format.js" as Format

WidgetLayer {
    id: root
    key: "battery"
    signal openControls()

    widget: WidgetButton {
        bar: root.bar
        readonly property var device: UPower.displayDevice
        visible: device.ready && device.isLaptopBattery && device.isPresent
        width: visible ? implicitWidth : 0
        readonly property bool charging: device.state === UPowerDeviceState.Charging
        icon: charging ? "󰂄" : "󰁹"
        text: Format.percent(device.percentage * 100)
        foreground: charging ? root.bar.palette.green : device.percentage < 0.15 ? root.bar.palette.red : device.percentage < 0.30 ? root.bar.palette.yellow : root.bar.palette.text
        tooltip: "Battery: " + Format.percent(device.percentage * 100) + "\nPower: " + Math.abs(device.changeRate).toFixed(1) + " W\n" + (charging ? "Full in " : "Remaining ") + Math.round((charging ? device.timeToFull : device.timeToEmpty) / 60) + " min"
        onClicked: root.openControls()
    }
}
