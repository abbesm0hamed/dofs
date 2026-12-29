import QtQuick

// Tailscale's 3x3 dot logo. The connected grid matches Tailscale's systray
// icon; loading uses the same frame sequence as Tailscale's systray.
Item {
    id: root
    property int size: 11
    property bool loading: false
    property color activeColor: "#a6e3a1"
    property color inactiveColor: "#879099"
    readonly property var connectedPattern: [0, 0, 0, 1, 1, 1, 0, 1, 0]
    readonly property var loadingPatterns: [
        [0, 1, 1, 1, 0, 1, 0, 0, 1],
        [0, 1, 1, 0, 0, 1, 0, 1, 0],
        [0, 1, 1, 0, 0, 0, 0, 0, 1],
        [0, 0, 1, 0, 1, 0, 0, 0, 0],
        [0, 1, 0, 0, 0, 0, 0, 0, 0],
        [0, 0, 0, 0, 0, 1, 0, 0, 0],
        [0, 0, 0, 0, 0, 0, 0, 0, 0],
        [0, 0, 1, 0, 0, 0, 0, 0, 0],
        [0, 0, 0, 0, 0, 0, 1, 0, 0],
        [0, 0, 0, 0, 0, 0, 1, 1, 0],
        [0, 0, 0, 1, 0, 0, 1, 1, 0],
        [0, 0, 0, 1, 1, 0, 0, 1, 0],
        [0, 0, 0, 1, 1, 0, 0, 1, 1],
        [0, 0, 0, 1, 1, 1, 0, 0, 1],
        [0, 1, 0, 0, 1, 1, 1, 0, 1]
    ]
    property int frame: 0
    readonly property var currentPattern: loading
        ? loadingPatterns[frame % loadingPatterns.length]
        : connectedPattern
    readonly property real dot: size / 4
    readonly property real step: size * 3 / 8
    implicitWidth: size
    implicitHeight: size
    width: size
    height: size
    onLoadingChanged: if (!loading) frame = 0
    Timer {
        interval: 500
        repeat: true
        running: root.loading
        onTriggered: root.frame = (root.frame + 1) % root.loadingPatterns.length
    }
    Repeater {
        model: 9
        delegate: Rectangle {
            required property int index
            readonly property int column: index % 3
            readonly property int row: Math.floor(index / 3)
            readonly property bool active: root.currentPattern[index] !== 0
            x: column * root.step
            y: row * root.step
            width: root.dot
            height: root.dot
            radius: width / 2
            color: active ? root.activeColor : root.inactiveColor
            opacity: active ? 1 : 0.55
        }
    }
}
