import importlib.util
import json
import os
import re
import selectors
import shutil
import socket
import subprocess
import tempfile
import threading
import time
import tomllib
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SHELL = ROOT / "home/dot_config/quickshell/dofs"
WRAPPER = ROOT / "home/dot_config/niri/scripts/executable_quickshell-launcher.sh"


class IdleTests(unittest.TestCase):
    def setUp(self):
        spec = importlib.util.spec_from_file_location(
            "session_lock", SHELL / "services/session-lock.py"
        )
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        self.readers = []
        self.locked = False
        self.locks = 0
        self.events = []

        def acquire():
            read, write = os.pipe()
            os.set_blocking(read, False)
            self.readers.append(read)
            return write

        def lock():
            self.locks += 1

        self.guard = module.SleepGuard(
            acquire, lambda: self.locked, lock, self.events.append
        )
        self.guard.acquire()

    def tearDown(self):
        self.guard.release()
        for read in self.readers:
            os.close(read)

    def test_sleep_waits_for_compositor_lock_confirmation(self):
        self.guard.prepare_sleep(True)
        self.assertEqual(self.locks, 1)
        self.guard.locked_changed(False)
        with self.assertRaises(BlockingIOError):
            os.read(self.readers[0], 1)
        self.guard.locked_changed(True)
        self.assertEqual(os.read(self.readers[0], 1), b"")
        self.assertIsNone(self.guard.fd)

    def test_already_locked_session_can_sleep_immediately(self):
        self.locked = True
        self.guard.prepare_sleep(True)
        self.assertEqual(self.locks, 0)
        self.assertIsNone(self.guard.fd)

    def test_resume_reacquires_sleep_guard(self):
        self.guard.prepare_sleep(True)
        self.guard.locked_changed(True)
        self.guard.prepare_sleep(False)
        self.assertEqual(len(self.readers), 2)
        self.assertEqual(self.events, [{"type": "resume"}])
        self.guard.locked_changed(
            True
        )  # Ordinary locking must not drop the next sleep's guard.
        self.assertIsNotNone(self.guard.fd)

    def test_idle_is_native_and_not_tied_to_button_presence(self):
        service = (SHELL / "services/IdleService.qml").read_text()
        self.assertEqual(service.count("IdleMonitor {"), 2)
        self.assertIn("respectInhibitors: true", service)
        self.assertIn("IdleInhibitor {", (SHELL / "bar/Bar.qml").read_text())
        self.assertIn(
            "IdleService { id: idlePolicy; active: !ui.testing }",
            (SHELL / "shell.qml").read_text(),
        )
        self.assertNotIn("pgrep", service)
        self.assertNotIn("CommandStatus", service)
        self.assertIn('key: "idle"', (SHELL / "bar/IdleLayer.qml").read_text())


class BarTests(unittest.TestCase):
    def test_tray_context_menus_have_widget_application_support(self):
        entrypoint = (SHELL / "shell.qml").read_text()
        self.assertIn(
            "//@ pragma UseQApplication",
            entrypoint.split("import Quickshell", 1)[0],
        )
        tray = (SHELL / "bar/Tray.qml").read_text()
        self.assertIn("mouseButton === Qt.RightButton || modelData.onlyMenu", tray)
        self.assertIn("modelData.display(root.panel, point.x, point.y)", tray)

    def test_sampler(self):
        spec = importlib.util.spec_from_file_location(
            "stats", SHELL / "services/system-stats.py"
        )
        stats = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(stats)
        first, previous = stats.snapshot()
        self.assertIsNone(first["cpu"])
        for key in ("storage", "memory"):
            self.assertGreaterEqual(first[key], 0)
            self.assertLessEqual(first[key], 100)
        second, _ = stats.snapshot((previous[0] - 100, previous[1] - 25))
        self.assertGreaterEqual(second["cpu"], 0)
        self.assertLessEqual(second["cpu"], 100)

    def test_workspace_action_uses_id_and_reads_reply(self):
        with tempfile.TemporaryDirectory() as directory:
            address = str(Path(directory) / "niri.sock")
            requests = []
            with socket.socket(socket.AF_UNIX) as server:
                server.bind(address)
                server.listen(1)

                def serve():
                    client, _ = server.accept()
                    with client, client.makefile("rb") as stream:
                        requests.append(json.loads(stream.readline()))
                        client.sendall(b'{"Ok":"Handled"}\n')

                thread = threading.Thread(target=serve, daemon=True)
                thread.start()
                result = subprocess.run(
                    ["python3", "-B", str(SHELL / "services/niri-action.py"), "42"],
                    env=dict(os.environ, NIRI_SOCKET=address),
                    capture_output=True,
                    timeout=5,
                )
                thread.join(timeout=5)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(
                    requests,
                    [{"Action": {"FocusWorkspace": {"reference": {"Id": 42}}}}],
                )

    def test_package_cutover(self):
        packages = (ROOT / "ansible/roles/packages/vars/main.yml").read_text()
        installed = packages.split("dnf_packages:", 1)[1].split(
            "dnf_absent_packages:", 1
        )[0]
        self.assertNotIn("  - waybar\n", installed)
        self.assertIn("  - quickshell\n", installed)
        self.assertTrue((ROOT / "home/dot_config/waybar/config.jsonc").is_file())
        self.assertNotIn(
            "run_once waybar",
            (ROOT / "home/dot_config/niri/scripts/executable_autostart.sh").read_text(),
        )

    def test_window_rules_drop_retired_desktop_helpers(self):
        rules = (ROOT / "home/dot_config/niri/rules.kdl").read_text()
        for retired in [
            "pavucontrol",
            "blueman-manager",
            "org.gnome.PowerStats",
            "system-config-printer",
        ]:
            self.assertNotIn(retired, rules)
        for retained in [
            "nm-connection-editor",
            "com.gabm.satty",
            "org.gnome.Nautilus",
        ]:
            self.assertIn(retained, rules)

    def test_power_menu_provider_uses_native_session_actions(self):
        with tempfile.TemporaryDirectory() as directory:
            home = Path(directory)
            config = home / ".config"
            scripts = config / "niri/scripts"
            scripts.mkdir(parents=True)
            shutil.copy2(
                ROOT / "home/dot_config/niri/scripts/executable_menu-lib.sh",
                scripts / "menu-lib.sh",
            )
            binaries = home / ".local/bin"
            binaries.mkdir(parents=True)
            actions = home / "unexpected-actions"
            for name in ("bash", "niri", "systemctl", "qs"):
                binary = binaries / name
                binary.write_text(
                    '#!/bin/sh\nprintf "%s\\n" "$0 $*" >> "$ACTIONS"\nexit 99\n'
                )
                binary.chmod(0o700)
            # Run only the provider. Generating menu entries must never execute
            # a power action, start a locker, or terminate the desktop session.
            result = subprocess.run(
                ["/usr/bin/bash", str(SHELL / "scripts/executable_power-menu.sh")],
                env=dict(
                    os.environ,
                    HOME=str(home),
                    XDG_CONFIG_HOME=str(config),
                    ACTIONS=str(actions),
                ),
                capture_output=True,
                text=True,
                timeout=5,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse(
                actions.exists(), "opening the menu must not execute an action"
            )
            entries = [json.loads(line) for line in result.stdout.splitlines()]
            self.assertEqual(
                [(entry["name"], entry["command"]) for entry in entries],
                [
                    (
                        "Lock screen",
                        [
                            "bash",
                            str(config / "quickshell/dofs/scripts/lock-screen.sh"),
                        ],
                    ),
                    ("Log out", ["niri", "msg", "action", "quit"]),
                    ("Suspend", ["systemctl", "suspend"]),
                    ("Reboot", ["systemctl", "reboot"]),
                    ("Shut down", ["systemctl", "poweroff"]),
                ],
            )
            binds = (ROOT / "home/dot_config/niri/binds.kdl").read_text()
            self.assertIn(
                'Alt+L { spawn "sh" "-c" "~/.config/niri/scripts/quickshell-launcher.sh power"; }',
                binds,
            )
            self.assertIn(
                'key: "power"', (SHELL / "power/PowerLayer.qml").read_text(),
            )

    def test_active_shell_has_no_legacy_bar_dependencies(self):
        files = [p for p in SHELL.rglob("*") if p.is_file() and "__pycache__" not in p.parts]
        files += [
            ROOT / p
            for p in (
                "home/dot_config/niri/scripts/executable_set-theme.sh",
                "home/dot_config/niri/scripts/executable_system-controls.sh",
                "home/dot_config/niri/scripts/executable_screencast.sh",
                "home/dot_config/matugen/config.toml",
                "scripts/maintenance/doctor.sh",
                "ansible/roles/verify/tasks/main.yml",
                "dofs",
            )
        ]
        for file in files:
            with self.subTest(file=file):
                self.assertNotRegex(
                    file.read_text(), re.compile("waybar", re.IGNORECASE)
                )

    def test_theme_palettes_and_generation(self):
        mapping = {
            "background": "bar_bg",
            "surface": "surface0",
            "text": "text",
            "muted": "ws_fg",
            "accent": "blue",
            "border": "bar_border",
            "red": "red",
            "yellow": "yellow",
            "green": "green",
        }
        themes = ROOT / "home/dot_config/themes"
        for palette in themes.glob("*/quickshell-theme.json"):
            colors = json.loads(palette.read_text())
            self.assertEqual(set(colors) - {"selectedBorder", "hoverTint"}, set(mapping))
            legacy = dict(
                re.findall(
                    r"@define-color\s+(\w+)\s+(#[0-9a-fA-F]{6});",
                    (palette.parent / "waybar-theme.css").read_text(),
                )
            )
            for key, legacy_key in mapping.items():
                self.assertEqual(colors[key], legacy[legacy_key], (palette, key))
            if "selectedBorder" in colors:
                self.assertEqual(colors["selectedBorder"], legacy["ws_focused_border"])
            if "hoverTint" in colors:
                self.assertRegex(colors["hoverTint"], r"^#[0-9a-fA-F]{6}$")
        matugen = tomllib.loads(
            (ROOT / "home/dot_config/matugen/config.toml").read_text()
        )
        self.assertIn("quickshell", matugen["templates"])
        self.assertNotIn("waybar", matugen["templates"])
        self.assertEqual(
            matugen["templates"]["quickshell"]["output_path"],
            "~/.config/quickshell/dofs/bar/theme.json",
        )
        # Run the real theme script against isolated fixtures: no GTK, wallpaper
        # or real notification changes, and preserve the archived CSS sentinel.
        with tempfile.TemporaryDirectory() as directory:
            home = Path(directory)
            config = home / ".config"
            (config / "waybar").mkdir(parents=True)
            old_palette = config / "waybar/theme.css"
            old_palette.write_text("archived palette")
            bin_dir = home / "bin"
            bin_dir.mkdir()
            env = dict(
                os.environ,
                HOME=str(home),
                XDG_CONFIG_HOME=str(config),
                XDG_STATE_HOME=str(home / ".state"),
                PATH=str(bin_dir) + ":" + os.environ["PATH"],
            )
            for palette in themes.glob("*/quickshell-theme.json"):
                destination = config / "themes" / palette.parent.name
                destination.mkdir(parents=True)
                shutil.copy2(palette, destination / palette.name)
                result = subprocess.run(
                    [
                        "bash",
                        str(
                            ROOT
                            / "home/dot_config/niri/scripts/executable_set-theme.sh"
                        ),
                        palette.parent.name,
                        "--skip-wallpaper",
                        "--silent",
                    ],
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=5,
                )
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(
                    json.loads((config / "quickshell/dofs/bar/theme.json").read_text()),
                    json.loads(palette.read_text()),
                )
                self.assertEqual(old_palette.read_text(), "archived palette")

    def test_wrapper_start_toggle_and_ipc_error(self):
        with tempfile.TemporaryDirectory() as directory:
            directory = Path(directory)
            binary = directory / "qs"
            binary.write_text("""#!/usr/bin/env python3
import json, os, sys
with open(os.environ['CALLS'], 'a') as log: log.write(json.dumps(sys.argv[1:]) + '\\n')
if os.environ.get('STALE_IPC') == '1' and sys.argv[-2:] == ['layers', 'ping']: print('Target not found.')
elif sys.argv[-1] == 'ping': print('ready')
elif os.environ.get('FAIL_IPC') == '1': print('error: handler unavailable')
""")
            binary.chmod(0o700)
            # Avoid desktop notifications during deliberate error cases.
            notify = directory / "notify-send"
            notify.write_text("#!/bin/sh\nexit 0\n")
            notify.chmod(0o700)
            log = directory / "calls"
            env = dict(
                os.environ,
                PATH=str(directory) + ":" + os.environ["PATH"],
                CALLS=str(log),
                XDG_RUNTIME_DIR=str(directory),
            )
            start = subprocess.run(
                ["bash", str(WRAPPER), "--start"],
                env=env,
                capture_output=True,
                timeout=10,
            )
            self.assertEqual(start.returncode, 0, start.stderr)
            self.assertEqual([json.loads(line)[-2:] for line in log.read_text().splitlines()],
                             [["layers", "ping"]])
            toggle = subprocess.run(
                ["bash", str(WRAPPER), "--bar-toggle"],
                env=env,
                capture_output=True,
                timeout=10,
            )
            self.assertEqual(toggle.returncode, 0, toggle.stderr)
            self.assertEqual(
                json.loads(log.read_text().splitlines()[-1])[-2:], ["bar", "toggle"]
            )
            notifications = subprocess.run(
                ["bash", str(WRAPPER), "notifications"],
                env=env,
                capture_output=True,
                timeout=10,
            )
            self.assertEqual(notifications.returncode, 0, notifications.stderr)
            self.assertEqual(
                json.loads(log.read_text().splitlines()[-1])[-3:],
                ["layers", "activate", "notifications"],
            )
            failed = subprocess.run(
                ["bash", str(WRAPPER), "--bar-toggle"],
                env=dict(env, FAIL_IPC="1"),
                capture_output=True,
                timeout=10,
            )
            self.assertNotEqual(
                failed.returncode, 0, "IPC error text must fail even if qs exits zero"
            )
            stale = subprocess.run(
                ["bash", str(WRAPPER), "--start"],
                env=dict(env, STALE_IPC="1"),
                capture_output=True,
                timeout=10,
            )
            self.assertNotEqual(stale.returncode, 0)
            self.assertIn(b"already running", stale.stderr)
            self.assertIn(b"Restart", stale.stderr)
            self.assertFalse(
                any(
                    "--daemonize" in json.loads(line)
                    for line in log.read_text().splitlines()
                ),
                "an outdated running instance needs a restart, not another daemon launch",
            )

    def test_wrapper_restart_waits_for_exit_before_starting_new_instance(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            binary = directory / "qs"
            binary.write_text("""#!/usr/bin/env python3
import json, os, pathlib, sys
args = sys.argv[1:]
state = pathlib.Path(os.environ['STATE'])
with open(os.environ['CALLS'], 'a') as log: log.write(json.dumps(args) + '\\n')
if args[-1] == 'kill':
    state.write_text('2')
elif args[-2:] == ['list', '--json']:
    remaining = int(state.read_text())
    if not remaining and os.environ.get('EMPTY_LIST_TEXT') == '1':
        print('No running instances for "/config/dofs/shell.qml"\\nUse --all to list all instances.')
    else:
        print(json.dumps([{'pid': 123}] if remaining else []))
    state.write_text(str(remaining - 1) if remaining else 'stopped')
elif '--daemonize' in args:
    if state.read_text() != 'stopped': sys.exit('Started before the old instance exited')
    state.write_text('running')
elif args[-1] == 'ping':
    if state.read_text() != 'running': sys.exit(1)
    print('ready')
""")
            binary.chmod(0o700)
            calls = directory / "calls"
            state = directory / "state"
            for empty_list_text in ["0", "1"]:
                with self.subTest(empty_list_text=empty_list_text):
                    calls.write_text("")
                    result = subprocess.run(
                        ["bash", str(WRAPPER), "--restart"],
                        capture_output=True,
                        text=True,
                        timeout=10,
                        env=dict(
                            os.environ,
                            PATH=str(directory) + ":" + os.environ["PATH"],
                            STATE=str(state),
                            CALLS=str(calls),
                            XDG_RUNTIME_DIR=temporary,
                            EMPTY_LIST_TEXT=empty_list_text,
                        ),
                    )
                    self.assertEqual(
                        result.returncode, 0, result.stdout + result.stderr
                    )
                    commands = [
                        json.loads(line) for line in calls.read_text().splitlines()
                    ]
                    self.assertEqual(commands[0], ["-c", "dofs", "kill"])
                    self.assertEqual(
                        sum(command[-2:] == ["list", "--json"] for command in commands),
                        3,
                    )
                    self.assertEqual(
                        sum("--daemonize" in command for command in commands), 1
                    )
                    self.assertEqual(state.read_text(), "running")
                    self.assertIn(
                        ["-c", "dofs", "ipc", "call", "layers", "ping"], commands
                    )
                    self.assertNotIn("dofs-lock", str(commands))


@unittest.skipUnless(
    os.environ.get("DOFS_QML_TEST") == "1", "requires a live Wayland session and qs"
)
class LiveBarTests(unittest.TestCase):
    def test_native_idle_policy_with_hidden_panel_and_mock_actions(self):
        with tempfile.TemporaryDirectory() as directory:
            directory = Path(directory)
            shutil.copytree(SHELL / "services", directory / "services")
            binary_dir = directory / "bin"
            binary_dir.mkdir()
            calls = directory / "calls"
            for name in ("niri",):
                binary = binary_dir / name
                binary.write_text(
                    '#!/bin/sh\nprintf "%s\\n" "${0##*/} $*" >> "$IDLE_CALLS"\n'
                )
                binary.chmod(0o700)
            lock_script = directory / "config/quickshell/dofs/scripts/lock-screen.sh"
            lock_script.parent.mkdir(parents=True)
            lock_script.write_text(
                '#!/bin/sh\nprintf "lock-screen\\n" >> "$IDLE_CALLS"\n'
            )
            (directory / "shell.qml").write_text("""import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "services"
ShellRoot {
    IdleService { id: idle; sleepIntegration: false; screenTimeout: 3600; lockTimeout: 3600 }
    PanelWindow {
        id: panel
        visible: false
        IdleInhibitor { id: inhibitor; window: panel; enabled: idle.inhibited }
    }
    IpcHandler {
        target: "idleTest"
        function state(): string {
            return JSON.stringify({enabled: idle.timersEnabled, inhibited: idle.inhibited,
                advertised: inhibitor.enabled, visible: panel.visible, error: idle.error});
        }
        function exercise(): string {
            idle.screenIdleChanged(true);
            var poweredOff = idle.monitorsOff;
            idle.inhibited = true;
            var restored = !idle.monitorsOff;
            idle.screenIdleChanged(true);
            return JSON.stringify({poweredOff: poweredOff, restored: restored,
                stayedAwake: !idle.monitorsOff, enabled: idle.timersEnabled});
        }
        function lock(): void { idle.lock(); }
        function enable(): void { idle.inhibited = false; }
    }
}""")
            env = dict(
                os.environ,
                QT_QPA_PLATFORM="wayland",
                IDLE_CALLS=str(calls),
                XDG_CONFIG_HOME=str(directory / "config"),
                PATH=str(binary_dir) + ":" + os.environ["PATH"],
            )
            log = directory / "idle.log"
            with log.open("w") as stream:
                process = subprocess.Popen(
                    ["qs", "-p", str(directory), "--no-color"],
                    env=env,
                    stdout=stream,
                    stderr=subprocess.STDOUT,
                )
            try:

                def ipc(method):
                    result = subprocess.run(
                        ["qs", "-p", str(directory), "ipc", "call", "idleTest", method],
                        env=env,
                        capture_output=True,
                        text=True,
                        timeout=4,
                    )
                    return result.stdout.strip()

                deadline = time.monotonic() + 10
                while time.monotonic() < deadline:
                    reply = ipc("state")
                    if reply.startswith("{"):
                        break
                    if process.poll() is not None:
                        self.fail(log.read_text())
                else:
                    self.fail(log.read_text())
                initial = json.loads(reply)
                self.assertTrue(initial["enabled"])
                self.assertFalse(initial["visible"])
                self.assertEqual(initial["error"], "")
                self.assertEqual(
                    json.loads(ipc("exercise")),
                    dict(
                        poweredOff=True, restored=True, stayedAwake=True, enabled=False
                    ),
                )
                inhibited = json.loads(ipc("state"))
                self.assertTrue(inhibited["inhibited"])
                self.assertTrue(inhibited["advertised"])
                self.assertFalse(inhibited["visible"])
                ipc(
                    "lock"
                )  # Explicit/sleep locks remain possible while keep-awake is on.
                deadline = time.monotonic() + 5
                while time.monotonic() < deadline:
                    lines = calls.read_text().splitlines() if calls.exists() else []
                    if len(lines) == 3:
                        break
                else:
                    self.fail("Missing mocked idle actions: " + str(lines))
                self.assertCountEqual(
                    lines,
                    [
                        "niri msg action power-off-monitors",
                        "niri msg action power-on-monitors",
                        "lock-screen",
                    ],
                )
                ipc("enable")
                restored = json.loads(ipc("state"))
                self.assertTrue(restored["enabled"])
                self.assertFalse(restored["inhibited"])
            finally:
                process.terminate()
                process.wait(timeout=8)
            logs = log.read_text()
            self.assertNotIn("WARN scene:", logs, logs)
            self.assertNotIn("ERROR:", logs, logs)

    def test_command_output_and_hard_timeout(self):
        with tempfile.TemporaryDirectory() as directory:
            directory = Path(directory)
            shutil.copytree(SHELL / "services", directory / "services")
            (directory / "shell.qml").write_text("""import Quickshell
import Quickshell.Io
import "services"
ShellRoot {
    CommandStatus {
        id: healthy
        command: ["printf", "{\\"text\\":\\"<span>ready</span>\\"}"]
        interval: 0
    }
    CommandStatus {
        id: hung
        command: ["python3", "-c", "import signal,time; signal.signal(signal.SIGTERM, signal.SIG_IGN); time.sleep(30)"]
        timeout: 200
        interval: 0
    }
    IpcHandler {
        target: "test"
        function status(): string { return JSON.stringify({text: healthy.plain(healthy.value.text), healthyError: healthy.error, hungError: hung.error}); }
    }
}""")
            process = subprocess.Popen(
                ["qs", "-p", str(directory), "--no-color"],
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
            )
            logs = []
            selector = selectors.DefaultSelector()
            selector.register(process.stdout, selectors.EVENT_READ)
            try:
                deadline = time.monotonic() + 10
                while time.monotonic() < deadline:
                    if not selector.select(timeout=1):
                        continue
                    line = os.read(process.stdout.fileno(), 65536).decode(
                        errors="replace"
                    )
                    logs.append(line)
                    if "Configuration Loaded" in line:
                        break
                    if process.poll() is not None:
                        self.fail("Quickshell exited: " + "".join(logs))
                else:
                    self.fail("No QML readiness: " + "".join(logs))
                while time.monotonic() < deadline:
                    result = subprocess.run(
                        ["qs", "-p", str(directory), "ipc", "call", "test", "status"],
                        capture_output=True,
                        text=True,
                        timeout=3,
                    )
                    status = json.loads(result.stdout)
                    if status["hungError"]:
                        break
                else:
                    self.fail("Command was not bounded by its hard timeout")
                self.assertEqual(status["text"], "ready")
                self.assertEqual(status["healthyError"], "")
                self.assertEqual(status["hungError"], "Command timed out")
            finally:
                process.terminate()
                remaining, _ = process.communicate(timeout=8)
                logs.append(remaining.decode(errors="replace"))
                selector.close()
            self.assertNotIn("WARN scene:", "".join(logs), "".join(logs))

    def test_sheet_switching_and_output_removal(self):
        # No layer surfaces: control the timing of focus replies and hotplug.
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)
            (path / "components").symlink_to(SHELL / "components")
            (path / "shell.qml").write_text("""import QtQuick
import Quickshell
import "components"
ShellRoot {
    QtObject {
        id: query
        property bool pending: false
        signal focusedOutput(string name)
        function requestFocusedOutput() { pending = true; }
        function reply(name) { pending = false; focusedOutput(name); }
    }
    SheetController {
        id: sheets
        palette: ({})
        barHeight: 24
        niri: query
        screens: [{name: "left"}, {name: "right"}]
    }
    SheetHost { id: themes; controller: sheets }
    SheetHost { id: power; controller: sheets }
    Timer {
        running: true
        interval: 1
        onTriggered: {
            try {
                themes.open();
                query.reply("left");
                if (themes.targetScreen.name !== "left") throw Error("wrong output");
                power.toggle();
                themes.close();
                if (themes.opened || !power.opened || power.surfaceReady) throw Error("ownership");
                query.reply("right");
                if (power.targetScreen.name !== "right") throw Error("stale output");
                sheets.screens = [sheets.screens[0]];
                if (power.opened || power.surfaceReady) throw Error("removed output");
                themes.open();
                power.open();
                query.reply("left");
                if (power.surfaceReady || !query.pending) throw Error("reused stale reply");
                query.reply("");
                if (power.targetScreen.name !== "left") throw Error("fallback output");
                power.toggle();
                themes.open();
                themes.close();
                query.reply("left");
                if (sheets.active || sheets.targetScreen) throw Error("late reply reopened sheet");
                console.warn("SHEETS_PASS");
            } catch (error) { console.error(error); }
            Qt.quit();
        }
    }
}
""")
            result = subprocess.run(
                ["qs", "-p", directory], capture_output=True, text=True, timeout=6,
                env=dict(os.environ, QT_QPA_PLATFORM="offscreen"),
            )
            self.assertIn("SHEETS_PASS", result.stdout + result.stderr)

    def test_hidden_shell_ipc_and_event_reconnect(self):
        # Copy the config to give this test its own Quickshell instance identity.
        # Never deploy files, show surfaces, run legacy scripts, or change focus.
        with tempfile.TemporaryDirectory() as directory:
            config = Path(directory) / "dofs-test"
            shutil.copytree(SHELL, config)
            entrypoint = config / "shell.qml"
            entrypoint.write_text(
                "import QtQuick\n" + entrypoint.read_text().rsplit("}", 1)[0] + """
    Item {
        Repeater {
            id: iconSamples
            readonly property var glyphs: ["", "󰏤", "󰐊", "󰚰", "󰡨", "󰋊", "", "", "", "", "󰃠", "󰖁", "", "󰂯", "󰂲", "󰤨", "󰛳", "󰤭", "󰂄", "󰁹", "", "", "", "󰂛", "󰂞", "󰾪", "󰅶", ""]
            readonly property var sizes: [9, 13, 20]
            model: glyphs.length * sizes.length
            BarIcon {
                required property int index
                glyph: iconSamples.glyphs[index % iconSamples.glyphs.length]
                size: iconSamples.sizes[Math.floor(index / iconSamples.glyphs.length)]
                height: 23
            }
        }
    }
    Item {
        id: monitoringFixture
        width: 800
        height: 23
        Row {
            id: monitoringLayout
            anchors.right: parent.right
            height: parent.height
            Item { id: beforeMetrics; width: 20; height: parent.height }
            Loader {
                id: monitoringSample
                sourceComponent: bar.catalog.monitoring
            }
            Item { id: afterMetrics; width: 20; height: parent.height }
        }
    }
    IpcHandler {
        target: "monitoringTest"
        function state(): string {
            var group = monitoringSample.item;
            var drawer = group.children[0];
            var toggle = group.children[1];
            // Hidden fixtures have no rendered frame to polish Row layouts.
            drawer.children[0].forceLayout();
            group.forceLayout();
            monitoringLayout.forceLayout();
            return JSON.stringify({expanded: group.expanded, width: drawer.width,
                fullWidth: drawer.children[0].width, enabled: drawer.enabled,
                visible: drawer.visible, icon: toggle.icon,
                beforeX: beforeMetrics.mapToItem(monitoringFixture, 0, 0).x,
                afterX: afterMetrics.mapToItem(monitoringFixture, 0, 0).x});
        }
        function click(button: string): void {
            monitoringSample.item.children[1].clicked(button === "right" ? Qt.RightButton : Qt.LeftButton);
        }
    }
    IpcHandler {
        target: "iconTest"
        function metrics(): string {
            var result = [];
            for (var i = 0; i < iconSamples.count; i++) {
                var icon = iconSamples.itemAt(i);
                var glyph = icon.children[0];
                result.push({width: icon.inkBounds.width * icon.glyphScale,
                    height: icon.inkBounds.height * icon.glyphScale,
                    target: icon.size,
                    centerX: glyph.x + (icon.inkBounds.x + icon.inkBounds.width / 2) * glyph.scale,
                    centerY: glyph.y + (glyph.baselineOffset + icon.inkBounds.y + icon.inkBounds.height / 2) * glyph.scale,
                    boxWidth: icon.width, boxHeight: icon.height});
            }
            return JSON.stringify(result);
        }
    }
}"""
            )
            env = dict(
                os.environ,
                DOFS_BAR_TEST="1",
                QT_QPA_PLATFORM="wayland",
                PYTHONDONTWRITEBYTECODE="1",
            )
            process = subprocess.Popen(
                ["qs", "-p", str(config), "--no-color"],
                env=env,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
            )
            logs = []
            selector = selectors.DefaultSelector()
            selector.register(process.stdout, selectors.EVENT_READ)

            def ipc(*args):
                result = subprocess.run(
                    ["qs", "-p", str(config), "ipc", "call", *args],
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=4,
                )
                self.assertEqual(result.returncode, 0, result.stderr)
                return result.stdout.strip()

            def wait_status(predicate):
                deadline = time.monotonic() + 12
                while time.monotonic() < deadline:
                    reply = ipc("bar", "status")
                    if reply.startswith("{"):
                        status = json.loads(reply)
                        if predicate(status):
                            return status
                self.fail("Bar state did not converge")

            try:
                deadline = time.monotonic() + 15
                while time.monotonic() < deadline:
                    if not selector.select(timeout=1):
                        continue
                    line = os.read(process.stdout.fileno(), 65536).decode(
                        errors="replace"
                    )
                    logs.append(line)
                    if "Configuration Loaded" in line:
                        break
                    if process.poll() is not None:
                        self.fail("Quickshell exited: " + "".join(logs))
                else:
                    self.fail("No QML readiness: " + "".join(logs))
                for target in ("layers", "launcher", "audio", "connectivity", "bar",
                               "wallpaper", "dock", "notifications", "tailscale", "idle"):
                    self.assertEqual(ipc(target, "ping"), "ready", target)
                layers = json.loads(ipc("layers", "status"))
                self.assertEqual(layers["error"], "")
                self.assertEqual(layers["active"], "")
                self.assertEqual(set(layers["widgets"]), set(json.loads(
                    (config / "bar/config.json").read_text())["modules"]))
                self.assertTrue({"themes", "power", "wallpapers", "wifi", "network",
                                 "bluetooth", "hotspot", "audio", "notifications"} <= set(layers["routes"]))
                self.assertEqual(set(layers["actions"]), {"themes", "power", "wallpapers", "network",
                                 "bluetooth", "hotspot", "audio", "notifications"})
                self.assertFalse(json.loads(ipc("audio", "status"))["opened"])
                first = wait_status(
                    lambda s: s["niri"]
                    and s["workspaces"]
                    and s["stats"].get("cpu") is not None
                )
                samples = json.loads(ipc("iconTest", "metrics"))
                self.assertEqual(len(samples), 28 * 3)
                self.assertEqual({sample["target"] for sample in samples}, {9, 13, 20})
                for sample in samples:
                    self.assertGreater(sample["width"], 0)
                    self.assertGreater(sample["height"], 0)
                    self.assertAlmostEqual(
                        max(sample["width"], sample["height"]),
                        sample["target"],
                        places=5,
                    )
                    self.assertAlmostEqual(
                        sample["centerX"], sample["boxWidth"] / 2, places=5
                    )
                    self.assertAlmostEqual(
                        sample["centerY"], sample["boxHeight"] / 2, places=5
                    )
                collapsed = json.loads(ipc("monitoringTest", "state"))
                self.assertFalse(collapsed["expanded"])
                self.assertFalse(collapsed["visible"])
                self.assertFalse(collapsed["enabled"])
                self.assertEqual(collapsed["width"], 0)
                self.assertEqual(collapsed["icon"], "")

                def wait_drawer(expanded):
                    deadline = time.monotonic() + 5
                    while time.monotonic() < deadline:
                        state = json.loads(ipc("monitoringTest", "state"))
                        target = state["fullWidth"] if expanded else 0
                        if (
                            state["expanded"] == expanded
                            and abs(state["width"] - target) < 0.01
                        ):
                            return state
                    self.fail("Metrics drawer did not settle")

                ipc("monitoringTest", "click", "left")
                expanded = wait_drawer(True)
                self.assertTrue(expanded["visible"])
                self.assertTrue(expanded["enabled"])
                self.assertGreater(expanded["width"], 0)
                self.assertEqual(expanded["icon"], "")
                self.assertAlmostEqual(
                    collapsed["beforeX"] - expanded["beforeX"],
                    expanded["width"],
                    msg=str((collapsed, expanded)),
                )
                self.assertAlmostEqual(collapsed["afterX"], expanded["afterX"])
                ipc("monitoringTest", "click", "right")
                self.assertTrue(json.loads(ipc("monitoringTest", "state"))["expanded"])
                ipc("monitoringTest", "click", "left")
                restored_drawer = wait_drawer(False)
                self.assertFalse(restored_drawer["visible"])
                self.assertFalse(restored_drawer["enabled"])
                self.assertEqual(restored_drawer["icon"], "")
                self.assertAlmostEqual(restored_drawer["beforeX"], collapsed["beforeX"])
                ipc("bar", "hide")
                self.assertFalse(json.loads(ipc("bar", "status"))["shown"])
                ipc("bar", "toggle")
                self.assertTrue(json.loads(ipc("bar", "status"))["shown"])
                self.assertEqual(
                    ipc("launcher", "ping"),
                    "ready",
                    "hiding bar must not stop launcher",
                )
                # Exercise live JSON reads and last-known-good recovery. Only
                # change the copied test config, never the user's config.
                options_path = config / "bar/config.json"
                options = json.loads(options_path.read_text())
                options_path.write_text(json.dumps(dict(options, modules=["unknown-module"])))
                invalid = wait_status(lambda s: bool(s["configError"]))
                self.assertEqual(invalid["options"]["modules"], options["modules"])
                options["height"] = 28
                options["modules"] = ["clock", "audio"]
                options_path.write_text(json.dumps(options))
                wait_status(
                    lambda s: s["options"]["height"] == 28
                    and s["options"]["modules"] == ["clock", "audio"]
                )
                options_path.write_text("{ invalid json")
                invalid = wait_status(lambda s: bool(s["configError"]))
                self.assertEqual(invalid["options"]["height"], 28)
                options_path.write_text(json.dumps(options))
                wait_status(lambda s: not s["configError"])
                theme_path = config / "bar/theme.json"
                theme = json.loads(theme_path.read_text())
                theme["background"] = "#123456"
                theme["selectedBorder"] = "#596579"
                theme["hoverTint"] = "#7c8594"
                theme_path.write_text(json.dumps(theme))
                wait_status(lambda s: s["theme"].get("background") == "#123456")
                theme_path.write_text(json.dumps(dict(theme, selectedBorder="invalid")))
                invalid_border = wait_status(lambda s: bool(s["configError"]))
                self.assertEqual(invalid_border["theme"]["selectedBorder"], theme["selectedBorder"])
                theme_path.write_text(json.dumps(theme))
                wait_status(lambda s: not s["configError"])
                theme_path.write_text("{ invalid palette")
                invalid_theme = wait_status(lambda s: bool(s["configError"]))
                self.assertEqual(invalid_theme["theme"]["background"], "#123456")
                theme_path.write_text(json.dumps(theme))
                wait_status(lambda s: not s["configError"])
                # Kill only this test shell's event-stream child, never Niri itself.
                children = (
                    Path(f"/proc/{process.pid}/task/{process.pid}/children")
                    .read_text()
                    .split()
                )
                event_pid = next(
                    int(pid)
                    for pid in children
                    if b"event-stream" in Path(f"/proc/{pid}/cmdline").read_bytes()
                )
                os.kill(event_pid, 15)
                wait_status(lambda s: not s["niri"])
                restored = wait_status(lambda s: s["niri"] and bool(s["workspaces"]))
                self.assertEqual(
                    {w["id"] for w in first["workspaces"]},
                    {w["id"] for w in restored["workspaces"]},
                )
            finally:
                process.terminate()
                remaining, _ = process.communicate(timeout=8)
                logs.append(remaining.decode(errors="replace"))
                selector.close()
            output = "".join(logs)
            self.assertNotIn("ERROR:", output, output)
            self.assertNotIn("WARN scene:", output, output)


if __name__ == "__main__":
    unittest.main()
