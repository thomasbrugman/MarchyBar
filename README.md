# MarchyBar

Your Touch Bar, at home in Omarchy.

MarchyBar is a native Omarchy shell plugin for Intel T2 MacBook Pro computers. It combines an editable Touch Bar with live controls, automatic app layouts, and an Omarchy-themed editor.

**Compatibility target:** Omarchy 4.6.3 on Linux, with the T2 kernel (`linux-t2`) and `appletbdrm`. MarchyBar refuses hardware enablement with a recovery hint when a supported model boots any other kernel. Targets MacBookPro15,1–15,4 and MacBookPro16,1–16,4. Both 2170×60 and 2008×60 logical panels are supported; the renderer discovers actual DRM geometry and input ranges.

The editor and bar panel have been run in the Omarchy 4.6.3 shell without a T2 Mac; this update has not been run on a physical Touch Bar. MarchyBar is not a macOS app: its renderer, preview backend and hardware integration rely on Linux APIs rather than AppKit or the macOS Touch Bar simulator. See [validation](docs/VALIDATION.md) for the test and hardware coverage.

![MarchyBar layout editor](preview.png)

## What you get

- Six layouts to start from: Everyday, Focus, Media, Developer, Browser, and Classic.
- An editor where you work on the Touch Bar itself: click a widget to change it, drag to move or resize it. The strip is drawn by the same renderer as the real one.
- A quick panel in the Omarchy bar to switch layouts, set the brightness and turn the Touch Bar on or off.
- Layouts that change with the app you are using.
- Live media transport and seeking, workspaces, battery, clock, CPU, memory, and focused-app information.
- Continuous volume, display brightness, keyboard brightness, and Touch Bar brightness sliders.
- Buttons with icons that press keys, open apps or run commands.
- Pages, a held-Fn page, undo and redo, import and export, and a 20-second try-out with automatic rollback.
- Your Omarchy theme's colors, font and corners, in the editor and on the Touch Bar.
- Temporary device access, original firmware controls while locked/disabled, and suspend coordination without unloading the T2 bridge.

## Install

Start with a working T2 Linux installation of Omarchy. MarchyBar does not replace your kernel or install Apple firmware.

1. Add the plugin:

   ```sh
   omarchy plugin add https://github.com/thomasbrugman/MarchyBar --enable
   ```

2. The MarchyBar window opens by itself. Choose **Set up**. If you closed it, click the MarchyBar icon (three sliders) in the Omarchy bar.

Setup opens a terminal, does the rest and turns the Touch Bar on. It asks for your password to install packages, and once more to give MarchyBar access to the Touch Bar. You can run the same setup with `marchybar install`, and it is safe to run again.

On a computer without a supported Touch Bar, setup only installs the packages the editor needs. An existing `tiny-dfr` or `touchbard` process must be stopped before MarchyBar can use the Touch Bar.

You get the latest release, not work in progress: Omarchy installs from the `release` branch, which only moves when a tagged version has passed every check. See [releases](https://github.com/thomasbrugman/MarchyBar/releases) for changes.

### What setup does

1. Installs missing packages from the Arch repositories: `git nodejs github-cli cairo libdrm pango librsvg python-gobject acl brightnessctl playerctl wtype libpulse`. MarchyBar needs Node 22.22.2, 24.15.0, or 26 and later.
2. Downloads the signed renderer, the part that draws the Touch Bar, into `~/.cache/marchybar`. It runs as you.
3. Downloads and installs the signed `marchybar-system` package, which holds the only part of MarchyBar that runs as root.
4. Installs the device helper from that package and starts it.
5. Turns the Touch Bar on.

The system package does not come from the plugin folder, because programs running as you can change that folder. It is attached to each [release](https://github.com/thomasbrugman/MarchyBar/releases), built by GitHub from one fixed commit named in [`bin/install.sh`](bin/install.sh). Setup stops if the download's checksum differs from what this version expects, or if it was not signed by this repository's release workflow for this release. `pacman` then asks before it installs.

Both downloads are checked with `github-cli`, which doesn't need a GitHub account for this. If the ready-made renderer can't be downloaded, checked or loaded, setup installs `npm base-devel pkgconf` and builds it from the source in the plugin folder, which can take a few minutes. After an update that changes the renderer, MarchyBar downloads the new one when it starts.

The signature is a [GitHub artifact attestation](https://docs.github.com/en/actions/concepts/security/artifact-attestations). To check a system package you downloaded yourself, run this in the folder with both files from the release:

```sh
gh attestation verify marchybar-system-*.pkg.tar.zst --bundle marchybar-system-*.sigstore.json \
  --repo thomasbrugman/MarchyBar --signer-workflow thomasbrugman/MarchyBar/.github/workflows/release.yml
```

This protects against a changed download, not against a program that already controls your account: such a program could also change the setup script. If that matters to you, or someone else administers the computer, check the package yourself as above, or review `packaging/` at that commit and build it with `makepkg` from your own copy. Install it with `pacman -U`. Setup then finds the package and skips that step.

### The protected system helper

The package installs root-owned files under `/usr/lib/marchybar-system/` and a dedicated policy at `/usr/share/polkit-1/actions/org.marchybar.system.policy`. Package installation does not start the service. Setup accepts only `setup` or `remove`, checks the helper's canonical path, ownership, mode and SHA-256 before calling `/usr/bin/pkexec`, and requires fresh administrator authentication for an active session. The protected helper verifies its fixed payload hashes and never reads code from the plugin checkout. Python runs in isolated mode and the privileged shell receives a fixed environment.

The plugin's standard Omarchy installation never executes a privileged hook. The separate setup deploys exactly:

- `/usr/local/lib/marchybar/device-broker.py`
- `/etc/systemd/system/marchybar-device.service`
- `/etc/udev/rules.d/90-marchybar.rules`

The renderer and all user actions run as your desktop user. The helper authenticates the active local session and leases the identified Touch Bar display, touch input, and built-in keyboard for Fn/wake detection. It does not grant membership in `input` or `video`, execute commands from presets, or unload `t2bce`.

## Use

**In the bar.** Click the MarchyBar icon to switch layouts, change the Touch Bar's brightness or turn it off. Right-click it to open the editor. The Touch Bar's rightmost menu button opens the editor too. Esc remains at the left on models without a physical Escape key.

**Layouts.** Pick a layout at the top and the Touch Bar below it is the one you are editing. Each tile under the strip is a widget:

- Click a tile to change it in the panel below. Drag it to move it, or drag its right edge to resize it. The arrow buttons and the width slider do the same from the keyboard.
- **Add to this page** puts a new widget after the selected one. A page that is full says so; put more controls on another page.
- **+** beside the page names adds a page. The **Page** menu renames or removes it, makes it the one shown first, or shows it while Fn is held.
- **Save** (`Ctrl+S`) keeps your changes. Until then they are a draft, with undo and redo. **Try it** shows the draft on the real Touch Bar for 20 seconds without saving, then goes back by itself.
- **Use this layout** shows the saved layout in every app. Turn **Switch with apps** back on to follow the app you are in.
- The **⋯** menu duplicates, exports or deletes a layout. A layout that came with MarchyBar has **Restore original…** instead of delete. **New → Import from file…** loads a `.json` layout. An imported layout can contain buttons that run commands, so only import files you trust.

**Apps.** Choose an app and the layout it should show. Groups such as web browsers are built in, and installed apps are listed by name. If several rows match, the top one wins, so an app you choose moves above a group that already includes it. The search button on a row narrows it to windows with a certain title, and **Custom pattern…** accepts the `*`, `?` and `|` syntax. **Every other app** sets the layout for the rest.

**Touch Bar.** Turn it on or off, set the brightness and choose when it dims and turns off. 0% turns the light off. On a Mac that isn't set up yet, this page shows what is missing and has the **Set up** button.

### What a button can do

A button can press a key combination, open an app, control music, go to a workspace, show another page, switch layout, or run a command. It can do something else when held. To set a key combination, click the field and press the keys.

Commands execute directly without a shell, so quotes group words but `|`, `>` and `$VAR` have no special meaning. To use a shell, run `bash -lc "your command"`. For commands that open an app, choose **Stays open**: MarchyBar then starts the process without waiting for it. Other commands stop after 30 seconds. Imported actions only run when activated.

The Developer layout's Find and Save buttons send `Ctrl+F` and `Ctrl+S` to the focused application. These are editor shortcuts, not terminal commands. At a Bash prompt, `Ctrl+S` may pause output; `Ctrl+Q` resumes it.

## Command line

Setup adds the `marchybar` command to `~/.local/bin`, as a link to `~/.config/omarchy/plugins/io.github.thomasbrugman.marchybar/bin/marchybar`. If a terminal says `command not found`, for example because you set MarchyBar up with an older version, run that file with `install` once. Don't put symlinks inside the plugin directory.

```sh
marchybar open
marchybar install
marchybar list
marchybar apply media
marchybar auto
marchybar disable
marchybar enable
marchybar export everyday ~/everyday.json
marchybar import ~/everyday.json
marchybar diagnostics
marchybar update
marchybar update --with-omarchy
```

## Files and updates

User presets and settings live separately from plugin updates:

```text
~/.config/marchybar/presets/*.json
~/.config/marchybar/settings.json
~/.config/marchybar/rules.json
~/.local/state/marchybar/last-good.json
~/.cache/marchybar/native/<source-hash>/
$XDG_RUNTIME_DIR/marchybar/control.sock
```

Bundled presets are immutable package files; editing one creates a user override. Restoring removes that override. Preset files are written atomically. Invalid files remain on disk and are reported rather than silently overwritten. Changes made externally take effect when the backend restarts.

Use **Touch Bar → Update** or `marchybar update` for repository updates. `marchybar update --with-omarchy` updates and reloads MarchyBar, then runs the standard Omarchy system updater. This order finishes the plugin update before Omarchy can offer a reboot. Both use Omarchy's existing update commands and confirmations. The editor launches an independent terminal so shell restarts do not interrupt the workflow. Save any drafts before updating. The editor closes when you start; wait for updates to finish before editing again.

When the plugin revision changes, MarchyBar restarts the shell to load the new code. An enabled Touch Bar returns after the session unlocks; an intentionally disabled bar stays disabled. If the shell cannot restart, the updater reports the pending restart and the command to run after unlocking. A failed plugin update or restart stops the combined workflow. Omarchy may restart the shell again or offer a reboot. Updates run directly through `omarchy plugin update` still need a shell restart to replace MarchyBar's retained service.

If a release changes the device helper, run `marchybar install` again. Mismatched helper hashes fail closed. Updates never install privileged helper files automatically. The source, preset, and control protocol versions are explicit.

## Upgrading from a version that used the old plugin ID

The plugin ID changed from `marchybar.touchbar` to `io.github.thomasbrugman.marchybar` after 1.0.2. Omarchy names the plugin folder and the shell's enabled list after the ID, so an existing install needs one extra step. Your presets in `~/.config/marchybar` are not affected, and neither is the device helper.

The clean way is to reinstall.

```sh
omarchy plugin remove marchybar.touchbar --yes
omarchy plugin add https://github.com/thomasbrugman/MarchyBar --enable
```

If you ran `marchybar update` or `omarchy plugin update marchybar.touchbar` instead, the old folder keeps its name and `marchybar update` still finds it. Enable the plugin under its new ID with `omarchy plugin enable io.github.thomasbrugman.marchybar`. The migration notes come from reading the Omarchy 4.0.6 plugin scripts and the shell's plugin registry. They have not been tested on a real install.

## Disable or uninstall

Disabling the Touch Bar closes the renderer and restores the previous USB mode and brightness. To remove the helper and plugin while preserving presets:

```sh
marchybar disable
marchybar uninstall-system
rm -f ~/.local/bin/marchybar
omarchy plugin remove io.github.thomasbrugman.marchybar --yes
```

After `uninstall-system` succeeds, remove the system package with `sudo pacman -R marchybar-system`. Keep it installed until then.

These stay behind, and you can delete them yourself:

- `~/.config/marchybar`: your layouts, app rules and settings.
- `~/.local/state/marchybar`: a backup of the last working configuration, and a note that the setup page was shown.
- `~/.cache/marchybar`: the built renderer.
- The packages that setup installed, because other programs may use them.

## Development

```sh
npm ci --ignore-scripts
npm run build
npm test
python tests/broker_test.py
python tests/system_action_test.py
python tests/install_test.py
tests/test-qml.sh
# Standalone clipboard regressions (requires PySide6==6.12.0):
python tests/qml/clipboard.py
```

Run a separate, hardware-free preview backend:

```sh
bin/marchybar preview --socket /tmp/marchybar-dev/control.sock \
  --config /tmp/marchybar-dev/config --state /tmp/marchybar-dev/state
MARCHYBAR_SOCKET=/tmp/marchybar-dev/control.sock bin/marchybar status
```

The normal daemon deliberately refuses simulation. Preview mode never leases devices or executes OS actions. Do not run the renderer as root. Omarchy rejects symlinks inside plugin packages, so `node_modules` and build output are excluded from Git and installed builds use an external cache.

Read [architecture and protocol](docs/ARCHITECTURE.md), [validation](docs/VALIDATION.md), and the [research brief](research/MarchyBar-Research-Brief.md).

The editor currently accepts direct keyboard input only. Clipboard paste (including middle-click) and input-method composition are disabled to avoid unsolicited clipboard reads in the shared shell on Qt 6.12. Preset JSON import/export remains available for longer edits.

## Contributing and support

Bug reports and contributions are welcome through [GitHub issues](https://github.com/thomasbrugman/MarchyBar/issues) and pull requests. Include your Mac model, Omarchy and kernel versions, reproduction steps, and relevant diagnostics. Review diagnostics before sharing them. See [CONTRIBUTING.md](CONTRIBUTING.md) for the development checks.

## License

GPL-3.0-or-later. The native rendering/input core is derived from `react-drm-for-touchbar`; see [THIRD_PARTY.md](THIRD_PARTY.md) for provenance and the pinned source revision. MarchyBar does not depend on its React application or settings UI.
