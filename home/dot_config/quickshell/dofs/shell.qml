//@ pragma UseQApplication
//@ pragma IconTheme Yaru
import Quickshell
import Quickshell.Io
import "launcher"
import "bar"
import "dock"
import "connectivity" as Connectivity
import "audio" as Audio
import "notifications" as Notifications
import "wallpaper" as Wallpaper
import "theme" as Themes
import "power" as Power
import "components"

ShellRoot {
    id: shell
    BarPalette { id: colors }
    DockHost { id: dock; palette: colors }
    SheetController {
        id: sheets
        palette: colors
        niri: bar.service.niri
        barHeight: bar.shown ? bar.options.height : 0
    }
    Launcher { id: launcher; controller: sheets }
    Connectivity.Host { id: connectivity; controller: sheets }
    Audio.Host { id: audio; controller: sheets }
    Notifications.Host { id: notificationHost; controller: sheets }
    Wallpaper.Host { id: wallpaper; controller: sheets }
    Themes.Picker { id: themes; controller: sheets }
    Power.Panel { id: power; controller: sheets }

    readonly property var entries: ({
        notifications: notificationHost, audio: audio, wallpapers: wallpaper,
        themes: themes, power: power
    })
    function route(entry, toggle) {
        if (entry === "network" || entry === "wifi") connectivity.open("wifi");
        else if (entry === "bluetooth" || entry === "hotspot") connectivity.open(entry);
        else if (Object.prototype.hasOwnProperty.call(entries, entry)) {
            if (toggle) entries[entry].toggle();
            else entries[entry].open();
        } else if (entry) launcher.openEntry(entry);
        else launcher.toggle();
    }
    BarHost {
        id: bar
        palette: colors
        notifications: notificationHost.service
        onOpenEntry: entry => shell.route(entry, true)
    }

    IpcHandler {
        target: "bar"
        function ping(): string { return "ready"; }
        function toggle(): void { bar.shown = !bar.shown; }
        function show(): void { bar.shown = true; }
        function hide(): void { bar.shown = false; }
        function refresh(): void { bar.service.updates.refresh(); }
        function status(): string {
            return JSON.stringify({shown: bar.shown, niri: bar.service.niri.connected,
                workspaces: bar.service.niri.state.workspaces, stats: bar.service.stats,
                options: bar.options, theme: bar.paletteColors, configError: bar.configError});
        }
    }

    IpcHandler {
        target: "launcher"
        function ping(): string { return "ready"; }
        function open(): void { launcher.open(); }
        function toggle(): void { launcher.toggle(); }
        function close(): void { launcher.close(); }
        function openEntry(id: string): void { shell.route(id, false); }
    }

    IpcHandler {
        target: "power"
        function open(): void { power.open(); }
        function close(): void { power.close(); }
        function toggle(): void { power.toggle(); }
    }
    IpcHandler {
        target: "themes"
        function open(): void { themes.open(); }
        function close(): void { themes.close(); }
        function toggle(): void { themes.toggle(); }
    }
    IpcHandler {
        target: "dock"
        function ping(): string { return "ready"; }
        function toggle(): void { dock.shown = !dock.shown; }
        function show(): void { dock.shown = true; }
        function hide(): void { dock.shown = false; }
        function status(): string {
            return JSON.stringify({shown: dock.shown, error: dock.configError,
                options: dock.options, palette: dock.paletteColors});
        }
    }

    IpcHandler {
        target: "connectivity"
        function ping(): string { return "ready"; }
        function open(section: string): void { connectivity.open(section); }
        function close(): void { connectivity.close(); }
        function status(): string {
            return JSON.stringify({opened: connectivity.opened, tab: connectivity.tab,
                ready: connectivity.service.ready, busy: connectivity.service.busy,
                error: connectivity.service.error});
        }
    }

    IpcHandler {
        target: "audio"
        function ping(): string { return "ready"; }
        function open(section: string): void { audio.open(section); }
        function close(): void { audio.close(); }
        function toggle(): void { audio.toggle(); }
        function status(): string {
            return JSON.stringify({opened: audio.opened, tab: audio.tab, ready: audio.service.ready,
                loaded: audio.service.loaded, busy: audio.service.busy, error: audio.service.error});
        }
    }

    IpcHandler {
        target: "idle"
        function ping(): string { return "ready"; }
        function toggle(): void { bar.service.idle.toggle(); }
        function inhibited(): bool { return bar.service.idle.inhibited; }
        function status(): string {
            return JSON.stringify({inhibited: bar.service.idle.inhibited,
                enabled: bar.service.idle.timersEnabled, error: bar.service.idle.error});
        }
    }

    IpcHandler {
        target: "tailscale"
        function ping(): string { return "ready"; }
        function toggle(): void { bar.service.tailscale.toggle(); }
        function up(): void { bar.service.tailscale.up(); }
        function down(): void { bar.service.tailscale.down(); }
        function copy(): void { bar.service.tailscale.copyIp(); }
        function refresh(): void { bar.service.tailscale.refresh(); }
        function status(): string {
            var service = bar.service.tailscale;
            return JSON.stringify({value: service.value, busy: service.busy, error: service.error});
        }
    }

    IpcHandler {
        target: "wallpaper"
        function ping(): string { return "ready"; }
        function open(): void { wallpaper.open(); }
        function close(): void { wallpaper.close(); }
        function toggle(): void { wallpaper.toggle(); }
        function restore(): void { wallpaper.service.apply(["--restore"]); }
        function status(): string {
            return JSON.stringify({opened: wallpaper.opened, busy: wallpaper.service.busy,
                error: wallpaper.service.error || wallpaper.service.renderError,
                state: wallpaper.service.state, surfaces: wallpaper.service.surfaces});
        }
    }

    IpcHandler {
        target: "notifications"
        function ping(): string { return "ready"; }
        function open(): void { notificationHost.open(); }
        function close(): void { notificationHost.close(); }
        function toggle(): void { notificationHost.toggle(); }
        function toggleDnd(): void { notificationHost.service.toggleDnd(); }
        function dnd(): bool { return notificationHost.service.dnd; }
        function dismissPopups(): void { notificationHost.service.dismissPopups(); }
        function markRead(): void { notificationHost.service.markRead(); }
        function clear(): void { notificationHost.service.clear(); }
        function status(): string {
            var service = notificationHost.service;
            return JSON.stringify({opened: notificationHost.opened, dnd: service.dnd,
                unread: service.unreadCount, count: service.entries.length,
                loaded: service.loaded, error: service.error});
        }
    }
}
