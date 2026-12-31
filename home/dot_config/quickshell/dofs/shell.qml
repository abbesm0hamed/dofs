//@ pragma UseQApplication
//@ pragma IconTheme Yaru
import Quickshell
import Quickshell.Io
import "layers"
import "services"
import "components"
import "bar"
import "dock"
import "launcher"
import "audio" as Audio
import "connectivity" as Connectivity
import "notifications" as Notifications
import "power" as Power
import "theme" as Themes
import "wallpaper" as Wallpaper

ShellRoot {
    // Session lifetime: exactly one provider, even with no bar outputs.
    Commands { id: exec }
    NiriService { id: compositor; watchEvents: true }
    IdleService { id: idlePolicy; active: !ui.testing }
    SystemStats { id: stats; commands: exec }
    TailscaleService { id: vpn; enabled: tailscale.enabled }
    BarPalette { id: colors }
    Settings { id: options; knownModules: Object.keys(features.widgets) }
    BarContext { id: ui; palette: colors; settings: options.config; initialized: options.initialized }
    SheetController {
        id: sheets
        palette: colors
        niri: compositor
        barHeight: bar.shown ? bar.options.height : 0
    }

    // Compose dependencies by reference. Only widget instances are per output.
    LayerSet {
        id: features
        Audio.VisualizerLayer { bar: ui; commands: exec; mixer: sound.sheet }
        MediaLayer { bar: ui }
        FingerprintLayer { bar: ui; commands: exec }
        UpdatesLayer { id: updates; bar: ui; commands: exec }
        WidgetLayer {
            key: "tray"
            bar: ui
            widget: Tray { palette: colors; panel: parent.panel; iconSize: ui.settings.iconSize }
        }
        MonitoringLayer { bar: ui; sampler: stats; commands: exec }
        BrightnessLayer { bar: ui; sampler: stats }
        Audio.AudioLayer { id: sound; bar: ui; controller: sheets }
        Connectivity.ConnectivityLayer { bar: ui; controller: sheets }
        TailscaleLayer { id: tailscale; bar: ui; service: vpn; commands: exec }
        BatteryLayer { bar: ui; onOpenControls: launcher.openEntry("controls") }
        ProfileLayer { bar: ui }
        Notifications.NotificationLayer { id: notificationHost; bar: ui; controller: sheets }
        IdleLayer { bar: ui; service: idlePolicy }
        Power.PowerLayer { bar: ui; controller: sheets }
        ClockLayer { bar: ui }
        PrayerLayer { bar: ui; commands: exec }
        Themes.ThemeLayer { controller: sheets }
        Wallpaper.WallpaperLayer { controller: sheets }
    }

    DockHost { palette: colors }
    Launcher { id: launcher; controller: sheets; features: features }
    BarHost {
        id: bar
        niri: compositor
        idle: idlePolicy
        sampler: stats
        palette: colors
        settings: options
        catalog: features.widgets
        onRefresh: updates.refresh()
        onOpenEntry: entry => {
            if (!entry) launcher.toggle();
            else if (!features.dispatch(entry, true)) launcher.openEntry(entry);
        }
    }
    IpcHandler {
        target: "layers"
        function ping(): string { return features.error || "ready"; }
        function status(): string { return features.status(); }
        function activate(key: string): void {
            if (!features.shortcut(key)) launcher.openEntry(key);
        }
    }
}
