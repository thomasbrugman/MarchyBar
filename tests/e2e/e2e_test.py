"""MarchyBar on a real Omarchy desktop, used the way a person uses it.

Each test continues where the one before it stopped, from installing MarchyBar to removing it.
Run this with tests/e2e/run.sh.
"""
import base64
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time
import unittest

from desktop import Desktop, RIGHT, wait

ROOT = Path(__file__).resolve().parents[2]
RESULTS = Path(os.environ.get("E2E_RESULTS", "/tmp/e2e-results"))
ID = "io.github.thomasbrugman.marchybar"
# What QML says when something in MarchyBar is broken but the shell carries on.
BROKEN = re.compile(r"TypeError|ReferenceError|SyntaxError|Unable to assign|is not a type|is not installed|Cannot assign|Binding loop|"
                    r"non-existent property|is not a function|unavailable|Error loading|Cannot anchor|Required property")


class MarchyBar(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.directory = tempfile.TemporaryDirectory(prefix="e2e-")
        cls.addClassCleanup(cls.directory.cleanup)
        directory = Path(cls.directory.name)
        cls.source = cls.make_source(directory / "source")
        cls.desktop = Desktop(directory, RESULTS)
        cls.addClassCleanup(cls.desktop.stop)
        cls.plugin = cls.desktop.home / ".config/omarchy/plugins" / ID
        cls.saved = cls.desktop.home / ".config/marchybar"
        (cls.desktop.state / "packages-missing").touch()
        applications = cls.desktop.home / ".local/share/applications"
        applications.mkdir(parents=True)
        for name in ["Gimp", "Obsidian"]:
            (applications / f"{name.lower()}.desktop").write_text(f"[Desktop Entry]\nType=Application\nName={name}\nExec=true\n")
        cls.desktop.start()

    @staticmethod
    def make_source(source):
        """A git repository with this version of MarchyBar, and a probe that says where things are."""
        # Like the checkout: what git tracks or would track, without builds.
        files = subprocess.run(["git", "-c", f"safe.directory={ROOT}", "-C", ROOT, "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
                               check=True, capture_output=True, text=True).stdout.split("\0")
        for name in filter(None, files):
            if (ROOT / name).is_file():
                (source / name).parent.mkdir(parents=True, exist_ok=True)
                shutil.copy(ROOT / name, source / name)
        shutil.copy(ROOT / "tests/e2e/Probe.qml", source / "editor/E2eProbe.qml")
        for file, probe in {"Editor.qml": 'E2eProbe { name: "editor"; content: root.view }',
                            "BarWidget.qml": 'E2eProbe { name: "panel"; content: panel.loadedContent }'}.items():
            text = (source / file).read_text().rstrip()
            assert text.endswith("}")
            (source / file).write_text(f"{text[:-1]}  {probe}\n}}\n")
        for command in [["init", "-q", "-b", "release"], ["add", "-A"], ["commit", "-qm", "This version"]]:
            MarchyBar.git(source, *command)
        return source

    @staticmethod
    def git(folder, *words):
        subprocess.run(["git", "-c", "user.name=e2e", "-c", "user.email=e2e@localhost", "-C", folder, *words], check=True)

    def run(self, result=None):
        # Later tests continue from this one, so they would only repeat its failure.
        if result and (result.failures or result.errors):
            result.addSkip(self, "an earlier step failed")
            return result
        before = len(result.failures) + len(result.errors) if result else 0
        super().run(result)
        if result and len(result.failures) + len(result.errors) > before:
            try:
                self.desktop.screenshot("FAILED-" + self._testMethodName)
            except Exception as error:
                print("No screenshot:", error)
        return result

    # ── What a person can see and do ────────────────────────────────────────
    def marchybar(self, *words):
        return self.desktop.run("/bin/bash", str(self.plugin / "bin/marchybar"), *words)

    def state(self):
        return json.loads(self.marchybar("request", "get"))

    def service(self):
        return json.loads(self.desktop.ipc("marchybar", "status"))

    def find(self, key, where="editor"):
        return json.loads(self.desktop.run("omarchy-shell", f"e2e.{where}", "find", key, check=False) or "[]")

    def see(self, key, where="editor", seconds=10):
        """Wait until something enabled with this name or text is there and stands still."""
        last = None

        def still():
            nonlocal last
            found = [item for item in self.find(key, where) if item["enabled"] and item["width"] > 0]
            same, last = found and found == last, found
            return same and found
        return wait(still, f"{key!r} in the {where}", seconds)

    def gone(self, key, where="editor"):
        wait(lambda: not self.find(key, where), f"{key!r} to go away")

    def window(self):
        def walk(node):
            yield node
            for child in node["nodes"] + node["floating_nodes"]:
                yield from walk(child)
        tree = json.loads(self.desktop.run("swaymsg", "-t", "get_tree"))
        return next((node["rect"] for node in walk(tree) if node.get("name") == "MarchyBar" and node.get("visible")), None)

    def place(self, item, across=0.5):
        window = wait(self.window, "the editor window")
        return window["x"] + item["x"] + item["width"] * across, window["y"] + item["y"] + item["height"] / 2

    def click(self, key):
        self.desktop.mouse.click(*self.place(self.see(key)[0]))

    def click_bar_icon(self, **button):
        slots = json.loads(self.desktop.ipc("shell", "debugBarGeometry"))
        slot = next(slot for slot in slots if slot["id"] == ID and slot["visible"])
        self.desktop.mouse.click(slot["x"] + slot["width"] / 2, slot["y"] + slot["height"] / 2, **button)

    def preset_on_disk(self, name):
        for file in (self.saved / "presets").glob("*.json"):
            preset = json.loads(file.read_text())
            if preset["name"] == name:
                return preset

    # ── The story ───────────────────────────────────────────────────────────
    def test_01_install(self):
        """`omarchy plugin add` accepts MarchyBar, and its icon appears in the bar."""
        self.desktop.run("omarchy", "plugin", "add", str(self.source), "--enable", "--yes")
        wait(lambda: any(slot["id"] == ID and slot["visible"] for slot in json.loads(self.desktop.ipc("shell", "debugBarGeometry"))), "the bar icon")

    def test_02_first_start_asks_for_setup(self):
        """Without its packages, MarchyBar opens the setup page by itself and says what is needed."""
        wait(self.window, "the setup page to open by itself")
        self.see("Needs setup")
        self.see("setUp")
        self.desktop.screenshot("needs-setup")

    def test_03_setup(self):
        """Set up starts the installer in a terminal. Once the packages are there, MarchyBar starts."""
        self.click("setUp")
        started = self.desktop.state / "started"
        wait(started.exists, "the terminal")
        self.assertIn(f"{self.plugin}/bin/marchybar install", started.read_text())
        # This builds the renderer, because there is no download for a version that is not released.
        wait(lambda: self.service()["connected"], "the backend", 120)
        self.gone("setUp")
        self.assertEqual(self.service()["error"], "")
        state = self.state()
        self.assertEqual(state["status"], "preview-only")
        self.assertEqual(state["version"], json.loads((ROOT / "package.json").read_text())["version"])
        wait(lambda: not self.state()["locked"], "MarchyBar to see that the screen is not locked")

    def test_04_theme(self):
        """The Touch Bar gets the colors of the Omarchy theme, also after a change."""
        def colors(theme):
            text = (self.desktop.omarchy / "themes" / theme / "colors.toml").read_text()
            return dict(re.findall(r'^(background|foreground|accent)\s*=\s*"(#\w+)"', text, re.M))

        def shown():
            return {key: self.state()["theme"][key].lower() for key in ["background", "foreground", "accent"]}
        for theme in ["tokyo-night", "gruvbox"]:
            if theme != "tokyo-night":
                self.desktop.run("omarchy-shell", "shell", "applyTheme", *(self.theme_file(theme, name) for name in ["colors.toml", "shell.toml"]))
            wait(lambda: shown() == {key: value.lower() for key, value in colors(theme).items()}, f"the colors of {theme}")
        self.click("tab-layouts")
        self.desktop.screenshot("gruvbox")

    def theme_file(self, theme, name):
        path = self.desktop.omarchy / "themes" / theme / name
        return base64.b64encode(path.read_bytes() if path.exists() else b"").decode()

    def test_05_edit_a_layout(self):
        """Add a widget, drag it to the front, rename the layout and save. It is on disk after that."""
        self.click("layout-everyday")
        tiles = len(self.see("tile"))
        self.click("add-cpu")
        wait(lambda: len(self.find("tile")) == tiles + 1, "the new widget")
        found = sorted(self.see("tile"), key=lambda tile: tile["x"])
        # It was added after the selected widget, the first one.
        self.desktop.mouse.drag(self.place(found[1], 0.3), self.place(found[0], 0.2))
        self.click("layoutName")
        self.desktop.key("a", "ctrl")
        self.desktop.type("Every day")
        self.desktop.screenshot("edited")
        self.desktop.key("s", "ctrl")
        preset = wait(lambda: self.preset_on_disk("Every day"), "the saved layout")
        widgets = preset["pages"][0]["widgets"]
        self.assertEqual(len(widgets), tiles + 1)
        self.assertEqual(widgets[0]["type"], "cpu")
        self.gone("saveLayout")

    def test_06_undo(self):
        """Undo takes back an unsaved change."""
        self.click("add-clock")
        self.see("saveLayout")
        self.click("undo")
        self.gone("saveLayout")

    def test_07_new_layout(self):
        """Make a layout from the menu, type its name and use it."""
        self.click("newLayout")
        self.click("New empty layout")
        self.see("promptField")
        self.desktop.key("a", "ctrl")
        self.desktop.type("Photos")
        self.desktop.key("Return")
        preset = wait(lambda: self.preset_on_disk("Photos"), "the new layout")
        self.click("useLayout")
        wait(lambda: self.state()["activePreset"] == preset["id"], "the new layout to show")
        self.click("followApps")
        wait(lambda: self.state()["activePreset"] == "everyday", "the layout for any app")

    def test_08_switch_with_apps(self):
        """Choose a layout for an app. The Touch Bar follows when that app gets the focus."""
        photos = self.preset_on_disk("Photos")["id"]
        self.click("tab-apps")
        before = len(self.see("rule"))
        self.click("addRule")
        wait(lambda: len(self.find("rule")) == before + 1, "the new row")
        self.desktop.mouse.click(*self.place(self.see("ruleApp")[-1]))
        self.desktop.type("gimp")
        self.desktop.key("Return")
        self.see("Gimp")
        self.desktop.mouse.click(*self.place(self.see("rulePreset")[-1]))
        self.click("Photos")
        self.desktop.screenshot("apps")
        self.click("saveRules")
        self.gone("saveRules")
        self.desktop.key("Escape")
        wait(lambda: not self.window(), "the editor to close")
        for app, preset in [("gimp", photos), ("something-else", "everyday"), ("gimp", photos)]:
            self.desktop.hyprland.focus(app)
            wait(lambda: self.state()["activePreset"] == preset, f"the layout for {app}")

    def test_09_bar_panel(self):
        """The bar icon opens the quick panel, where a click pins a layout."""
        self.click_bar_icon()
        self.see("quick-media", "panel")
        self.desktop.screenshot("panel")
        self.desktop.key("Down")
        self.desktop.key("Down")
        self.desktop.key("Return")
        wait(lambda: self.state()["settings"]["pinnedPreset"], "the chosen layout")
        self.desktop.key("Escape")
        self.gone("quick-media", "panel")
        self.click_bar_icon(button=RIGHT)
        wait(self.window, "the editor")
        self.marchybar("auto")

    def test_10_picture(self):
        """The renderer draws the Touch Bar, in the size of the panel and not empty."""
        path = self.state()["previewPath"]
        shutil.copy(path, RESULTS / "touchbar.png")
        size, colors = self.desktop.run("magick", "identify", "-format", "%wx%h %k", path).split()
        self.assertEqual(size, "2170x60")
        self.assertGreater(int(colors), 20)

    def test_11_restart(self):
        """`omarchy restart shell` restarts MarchyBar too, with the same layouts and rules."""
        before, backend = self.state(), self.backends()
        self.desktop.run("omarchy", "restart", "shell")
        wait(lambda: self.service()["connected"] and not self.state()["locked"], "the backend after a restart", 30)
        self.assertEqual(len(self.backends()), 1)
        self.assertNotEqual(self.backends(), backend)
        after = self.state()
        for key in ["presets", "rules", "settings", "activePreset"]:
            self.assertEqual(after[key], before[key])

    def test_12_killed_shell(self):
        """When the shell is killed, its backend stops too, and the next shell starts a new one."""
        backend = self.backends()
        self.desktop.shell.kill()
        self.desktop.shell.wait(10)
        wait(lambda: not self.backends(), "the old backend to stop", 5)
        self.desktop.start_shell()
        wait(lambda: self.desktop.run("omarchy-shell", "marchybar", "status", check=False), "Omarchy's shell", 40)
        wait(lambda: self.service()["connected"] and not self.state()["locked"], "the new backend", 30)
        self.assertEqual(len(self.backends()), 1)
        self.assertNotEqual(self.backends(), backend)

    def test_13_update(self):
        """An update gets the next version, and both the editor and the backend are the new one."""
        for name in ["manifest.json", "package.json"]:
            file = self.source / name
            file.write_text(re.sub(r'"version": "[^"]+"', '"version": "99.0.0"', file.read_text(), count=1))
        self.git(self.source, "commit", "-qam", "Next version")
        rules = self.state()["rules"]
        # Omarchy asks before it updates, and this has no terminal to answer in.
        self.desktop.run("omarchy", "plugin", "update", ID, "--yes")
        self.desktop.run("omarchy", "restart", "shell")
        # This builds the renderer again.
        wait(lambda: self.service()["connected"] and not self.state()["locked"], "the backend after an update", 120)
        state = self.state()
        self.assertEqual(state["version"], "99.0.0")
        self.assertEqual(state["rules"], rules)
        self.desktop.ipc("shell", "summon", ID, '{"page":"device"}')
        self.see("99.0.0")
        self.desktop.key("Escape")
        wait(lambda: not self.window(), "the editor to close")

    def test_14_lock(self):
        """When Omarchy locks the screen, MarchyBar locks too and hides which app is open."""
        self.assertFalse(self.state()["locked"])
        self.assertEqual(self.desktop.ipc("lock", "lock"), "ok")
        state = wait(lambda: (s := self.state())["locked"] and s, "MarchyBar to lock")
        self.assertEqual(state["activePreset"], "classic")
        self.assertEqual(state["data"]["app"], "")

    def test_15_remove(self):
        """`omarchy plugin remove` stops MarchyBar and keeps the layouts."""
        self.desktop.run("omarchy", "plugin", "remove", ID, "--yes")
        wait(lambda: not self.backends(), "the backend to stop")
        self.assertFalse(self.plugin.exists())
        self.assertTrue(self.preset_on_disk("Photos"))

    @staticmethod
    def backends():
        found = []
        for command in Path("/proc").glob("[0-9]*/cmdline"):
            try:
                found += [command] if b"backend/server.mjs" in command.read_bytes() else []
            except OSError:
                pass
        return found

    def test_16_no_hidden_errors(self):
        """Nothing above made QML complain about a MarchyBar file."""
        log = (RESULTS / "shell.log").read_text(errors="replace").splitlines()
        self.assertEqual([line for line in log if ID in line and BROKEN.search(line)], [])


if __name__ == "__main__":
    unittest.main(verbosity=2)
