import QtQuick
import Quickshell.Services.UPower

WidgetLayer {
    id: root
    key: "profile"
    function cycleProfile() {
        if (PowerProfiles.profile === PowerProfile.PowerSaver) PowerProfiles.profile = PowerProfile.Balanced;
        else if (PowerProfiles.profile === PowerProfile.Balanced && PowerProfiles.hasPerformanceProfile) PowerProfiles.profile = PowerProfile.Performance;
        else PowerProfiles.profile = PowerProfile.PowerSaver;
    }

    widget: WidgetButton {
        bar: root.bar
        icon: PowerProfiles.profile === PowerProfile.PowerSaver ? "" : PowerProfiles.profile === PowerProfile.Performance ? "" : "󱎕"
        foreground: PowerProfiles.profile === PowerProfile.PowerSaver ? root.bar.palette.green : PowerProfiles.profile === PowerProfile.Performance ? root.bar.palette.yellow : root.bar.palette.red
        tooltip: "Power profile: " + (PowerProfiles.profile === PowerProfile.PowerSaver ? "power saver" : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced") + "\nClick to cycle"
        onClicked: root.cycleProfile()
    }
}
