import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../bar"
import "../bar/Format.js" as Format
import "../components"

WidgetLayer {
    id: root
    key: "audio"
    actions: [{name: "Sound settings", description: "Devices, application volume and audio routing",
        icon: "audio-volume-high", keywords: "speaker microphone mixer sound"}]
    required property SheetController controller
    sheet: Host { id: mixer; controller: root.controller }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: root.enabled ? [root.sink, root.source].filter(n => n !== null) : [] }
    function audio(microphone) {
        const node = microphone ? source : sink;
        return node && node.ready ? node.audio : null;
    }
    widget: WidgetButton {
        bar: root.bar
        readonly property var output: root.audio(false)
        readonly property var microphone: root.audio(true)
        highlighted: true
        icon: !output || output.muted ? "󰖁" : ""
        text: !output ? "—" : output.muted ? "" : Format.percent(output.volume * 100)
        tooltip: output ? (root.sink.description || "Audio") + "\nLeft: mixer · right: mute · middle: mute microphone\nMicrophone: "
            + (microphone ? (microphone.muted ? "muted" : "on") : "unavailable") : "Audio device unavailable"
        onClicked: button => {
            if (button === Qt.LeftButton) mixer.toggle();
            else {
                const channel = root.audio(button === Qt.MiddleButton);
                if (channel) channel.muted = !channel.muted;
            }
        }
        onScrolled: delta => {
            if (output) output.volume = Math.max(0, Math.min(1, output.volume + (delta > 0 ? 0.05 : -0.05)));
        }
    }
    IpcHandler {
        target: root.key
        function ping(): string { return "ready"; }
        function open(section: string): void { mixer.open(section); }
        function close(): void { mixer.close(); }
        function toggle(): void { mixer.toggle(); }
        function status(): string {
            const s = mixer.service;
            return JSON.stringify({opened: mixer.opened, tab: mixer.tab, ready: s.ready,
                loaded: s.loaded, busy: s.busy, error: s.error});
        }
    }
}
