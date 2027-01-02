"""An Omarchy desktop without a screen: Sway, Omarchy's own shell, a mouse and a keyboard."""
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import threading
import time

sys.path.insert(0, "/opt")
from pywayland.client import Display
from wlr.wlr_virtual_pointer_unstable_v1 import ZwlrVirtualPointerManagerV1

HERE = Path(__file__).resolve().parent
WIDTH, HEIGHT = 1600, 1000
LEFT, RIGHT = 0x110, 0x111


def wait(check, what, seconds=15):
    """Wait until check() gives something true, and return that."""
    end = time.monotonic() + seconds
    while True:
        result = check()
        if result:
            return result
        if time.monotonic() > end:
            raise AssertionError(f"Waited {seconds} seconds for {what}. Last seen: {result!r}")
        time.sleep(0.1)


class Hyprland:
    """Answers what Omarchy and MarchyBar ask Hyprland, and says when the window changes."""

    def __init__(self, directory, start_shell):
        directory.mkdir(parents=True)
        self.start_shell = start_shell
        self.window = {}
        self.listeners = []
        for name, serve in {".socket.sock": self.answer, ".socket2.sock": self.listeners.append}.items():
            server = socket.socket(socket.AF_UNIX)
            server.bind(str(directory / name))
            server.listen(64)
            threading.Thread(target=self.accept, args=(server, serve), daemon=True).start()

    @staticmethod
    def accept(server, serve):
        while True:
            serve(server.accept()[0])

    def answer(self, client):
        with client:
            client.settimeout(2)
            try:
                request = client.recv(65536).decode().split("/", 1)[-1].strip()
                client.sendall(self.reply(request).encode())
            except OSError:
                pass

    def reply(self, request):
        workspace = {"id": 1, "name": "1", "monitor": "HEADLESS-1", "monitorID": 0, "windows": 1}
        monitor = {"id": 0, "name": "HEADLESS-1", "description": "", "focused": True, "x": 0, "y": 0, "width": WIDTH,
                   "height": HEIGHT, "scale": 1, "activeWorkspace": workspace, "specialWorkspace": {"id": 0, "name": ""}}
        if request.startswith("dispatch"):
            # How `omarchy restart shell` starts the new one.
            if "omarchy-launch-shell" in request:
                self.start_shell()
            return "ok"
        return json.dumps({"activewindow": self.window, "clients": [self.window] if self.window else [], "workspaces": [workspace],
                           "activeworkspace": workspace, "monitors": [monitor]}.get(request, []))

    def focus(self, app, title=""):
        self.window = {"address": "0x1", "class": app, "title": title, "monitor": 0, "workspace": {"id": 1, "name": "1"}}
        for listener in self.listeners[:]:
            try:
                listener.sendall(f"activewindow>>{app},{title}\n".encode())
            except OSError:
                self.listeners.remove(listener)


class Mouse:
    """One virtual mouse for the whole run. Qt ignores clicks from a mouse that disappears."""

    def __init__(self, display):
        self.display = Display(display)
        self.display.connect()
        self.manager = None
        registry = self.display.get_registry()
        registry.dispatcher["global"] = self.found
        self.display.roundtrip()
        self.pointer = self.manager.create_virtual_pointer(None)
        self.display.roundtrip()

    def found(self, registry, number, interface, version):
        if interface == "zwlr_virtual_pointer_manager_v1":
            self.manager = registry.bind(number, ZwlrVirtualPointerManagerV1, 1)

    def frame(self):
        self.pointer.frame()
        self.display.roundtrip()
        time.sleep(0.04)

    def move(self, x, y):
        self.pointer.motion_absolute(now(), int(x), int(y), WIDTH, HEIGHT)
        self.frame()

    def button(self, button, down):
        self.pointer.button(now(), button, int(down))
        self.frame()

    def click(self, x, y, button=LEFT):
        self.move(x - 1, y)
        self.move(x, y)
        self.button(button, True)
        self.button(button, False)

    def drag(self, start, end):
        self.move(*start)
        self.button(LEFT, True)
        for step in range(1, 11):
            self.move(*(a + (b - a) * step / 10 for a, b in zip(start, end)))
        self.button(LEFT, False)


def now():
    return int(time.monotonic() * 1000) & 0xFFFFFFFF


class Desktop:
    def __init__(self, directory, results):
        self.results = results
        self.home = directory / "home"
        self.runtime = directory / "runtime"
        self.state = directory / "state"
        for folder in [self.home, self.runtime, self.state, results]:
            folder.mkdir(mode=0o700, parents=True, exist_ok=True)
        self.omarchy = Path(os.environ["OMARCHY_PATH"])
        self.env = {
            "HOME": str(self.home), "USER": "user", "LANG": "C.UTF-8", "XDG_RUNTIME_DIR": str(self.runtime), "XDG_CURRENT_DESKTOP": "Hyprland",
            "PATH": f"{HERE / 'stubs'}:{self.omarchy / 'bin'}:/usr/bin", "OMARCHY_PATH": str(self.omarchy), "E2E_STATE": str(self.state),
            "HYPRLAND_INSTANCE_SIGNATURE": "e2e", "WLR_BACKENDS": "headless", "WLR_RENDERER": "pixman", "WLR_LIBINPUT_NO_DEVICES": "1",
            "QT_QUICK_BACKEND": "software", "QT_QPA_PLATFORM": "wayland", "QS_DISABLE_FILE_WATCHER": "1", "QS_NO_RELOAD_POPUP": "1",
            # Only needed behind a proxy. npm downloads the tools that build the renderer.
            **{key: value for key, value in os.environ.items() if key.lower() in ("https_proxy", "node_extra_ca_certs", "npm_config_cafile")},
        }
        self.processes = []
        self.hyprland = Hyprland(self.runtime / "hypr/e2e", self.start_shell)
        self.shots = 0

    def spawn(self, name, *command):
        with open(self.results / f"{name}.log", "ab") as log:
            process = subprocess.Popen(command, env=self.env, stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
        self.processes.append(process)
        return process

    def run(self, *command, check=True, timeout=60):
        result = subprocess.run(command, env=self.env, text=True, capture_output=True, timeout=timeout)
        if check and result.returncode:
            raise AssertionError(f"{' '.join(command)} failed:\n{result.stdout}{result.stderr}")
        return result.stdout.strip()

    def start(self):
        config = self.state / "sway.conf"
        config.write_text(f"output HEADLESS-1 resolution {WIDTH}x{HEIGHT}\nxwayland disable\ndefault_border none\n"
                          "focus_follows_mouse no\nfor_window [title=\"^MarchyBar$\"] floating enable, move position center\n")
        session = self.spawn("sway", "dbus-run-session", "--", "sway", "--config", str(config))
        display = wait(lambda: session.poll() is None and next((p for p in self.runtime.glob("wayland-*") if p.suffix != ".lock"), None), "Sway")
        self.env["WAYLAND_DISPLAY"] = display.name
        self.env["SWAYSOCK"] = str(wait(lambda: next(self.runtime.glob("sway-ipc.*"), None), "Sway's control socket"))
        self.env["DBUS_SESSION_BUS_ADDRESS"] = self.bus()
        os.environ["XDG_RUNTIME_DIR"] = str(self.runtime)
        self.mouse = Mouse(display.name)
        # The same for the keyboard: this keeps one connected.
        self.spawn("wtype", "wtype", "-s", "7200000")
        shutil.copytree(self.omarchy / "config/omarchy", self.home / ".config/omarchy")
        self.set_theme_files("tokyo-night")
        self.start_shell()
        wait(lambda: self.run("omarchy-shell", "shell", "ping", check=False), "Omarchy's shell", 40)

    def bus(self):
        for process in Path("/proc").glob("[0-9]*"):
            try:
                if (process / "comm").read_text().strip() == "sway":
                    values = dict(v.split("=", 1) for v in (process / "environ").read_text().split("\0") if "=" in v)
                    return values["DBUS_SESSION_BUS_ADDRESS"]
            except OSError:
                pass
        raise AssertionError("Sway has no session bus")

    def start_shell(self):
        self.shell = self.spawn("shell", "quickshell", "--no-color", "-n", "-p", str(self.omarchy / "shell"))

    def set_theme_files(self, name):
        theme = self.home / ".local/state/omarchy/current/theme"
        shutil.rmtree(theme, ignore_errors=True)
        shutil.copytree(self.omarchy / "themes" / name, theme)

    def stop(self):
        for process in reversed(self.processes):
            if process.poll() is None:
                try:
                    os.killpg(process.pid, 15)
                    process.wait(5)
                except (ProcessLookupError, subprocess.TimeoutExpired):
                    process.kill()

    def ipc(self, *words):
        return self.run("omarchy-shell", *words)

    def screenshot(self, name):
        self.shots += 1
        path = self.results / f"{self.shots:02}-{name}.png"
        self.run("grim", str(path))
        return path

    def type(self, text):
        self.run("wtype", "-d", "15", text)

    def key(self, key, *modifiers):
        held = [word for modifier in modifiers for word in ("-M", modifier)]
        released = [word for modifier in modifiers for word in ("-m", modifier)]
        self.run("wtype", *held, "-k", key, *released)
