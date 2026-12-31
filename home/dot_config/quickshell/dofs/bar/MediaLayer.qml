import QtQuick
import Quickshell.Services.Mpris

WidgetLayer {
    id: root
    key: "media"
    readonly property var players: Mpris.players.values
    readonly property var player: players.find(p => p.isPlaying) || players[0] || null

    widget: WidgetButton {
        bar: root.bar
        visible: !!root.player
        width: visible ? implicitWidth : 0
        icon: root.player && root.player.isPlaying ? "󰏤" : "󰐊"
        tooltip: root.player ? [root.player.identity, root.player.trackTitle, root.player.trackArtist].filter(Boolean).join("\n") : ""
        onClicked: button => {
            var p = root.player;
            if (!p) return;
            if (button === Qt.RightButton && p.canGoNext) p.next();
            else if (button === Qt.MiddleButton && p.canGoPrevious) p.previous();
            else if (button === Qt.LeftButton && p.canTogglePlaying) p.togglePlaying();
        }
        onScrolled: delta => { var p = root.player; if (p && p.canControl && p.volumeSupported) p.volume = Math.max(0, Math.min(1, p.volume + (delta > 0 ? 0.05 : -0.05))); }
    }
}
