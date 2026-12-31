import Quickshell

Scope {
    id: root
    required property SheetController controller
    readonly property bool opened: controller.active === root
    readonly property var targetScreen: opened ? controller.targetScreen : null
    readonly property bool surfaceReady: !!targetScreen
    readonly property var palette: controller.palette
    readonly property int barHeight: controller.barHeight
    signal preparing(var section)

    function open(section) {
        preparing(section);
        controller.show(root);
    }
    function close() { controller.dismiss(root); }
    function toggle() { if (opened) close(); else open(); }
}
