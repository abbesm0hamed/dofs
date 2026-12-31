import QtQuick
import Quickshell

QtObject {
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    function script(name) { return ["bash", configDir + "/quickshell/dofs/scripts/" + name + ".sh"]; }
    function run(args) { Quickshell.execDetached(args); }
    function terminal(args) { run(["ghostty", "-e"].concat(args)); }
}
