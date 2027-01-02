# Validation and support coverage

Snapshot: 29 December 2026. This is a working first implementation, not a claim that eight physical machines were tested.

## End-to-end tests — 2 January 2027

- **Runs on every pull request.** `tests/e2e/run.sh` installs MarchyBar with `omarchy plugin add` in the Omarchy 4.6.3 shell (Quickshell 0.3.2, Qt 6.12.1, Arch packages of 1 January 2027) and uses it from setup to removal, with the real backend and renderer. It also runs `tests/test-qml.sh`.
- **Catches breakage.** It was tried with four faults: the Qt 6.12 color mistake, a renamed backend request, a missing entry point in the manifest and a typing mistake on the **Touch Bar** page. Each made it fail.
- **Stand-ins.** Sway runs instead of Hyprland, and the tests answer for `hyprctl`. **Set up** only has to start the right command in a terminal; the packages are then simply there. The renderer is built, not downloaded.
- **Not tested.** A physical Touch Bar, the device helper on a T2 Mac, Hyprland itself and a real run of setup.

## First-time setup — 1 January 2027

- **Run in the Omarchy 4.6.3 shell**, headless, with `hyprctl` stubbed and a pretend T2 Mac. With packages missing, the setup page opened by itself, the bar icon stayed on "Needs setup", clicking it opened setup, and **Set up** started the terminal. Once the packages were there, the renderer built and the message went away. Choosing Firefox on the Apps page moved it above **Web browsers**.
- **Not tested.** A physical Touch Bar, and a complete run of setup on a real Omarchy computer. `tests/install_test.py` covers the `marchybar` command with stand-ins.

## Ready-made renderer — 1 January 2027

- **Reproducible build.** Two runs of `scripts/build-renderer.sh` gave the same file. Checks build it again on every change.
- **Newer systems.** Built on Ubuntu 24.04, it passed the hardware-free tests that use it on Ubuntu 26.04 (glibc 2.43) with Node 22.22.2, 24.24.0 and 26.15.1. Checks run the same tests on current Arch.
- **Choosing and falling back.** `tests/renderer_test.py` covers a failed download, other content, a bad signature, a file that doesn't load, another processor, changed sources and a missing compiler. The download and the signature check are stand-ins there.
- **Not tested.** The real download and signature, which first exist with the next release, and a physical Touch Bar.

## Signed system package — 1 January 2027

- **Reproducible build.** `scripts/build-system-package.sh` gave the same file in repeated runs, also with one CPU and another umask. Checks build it again on every change.
- **Real package manager.** `pacman -U` installed the package in an Arch container without network, with dependency checks off. `pacman -Qkk` found no altered files, and the installed helper passed its own integrity check, then refused the container because it is not a T2 Mac.
- **Signature check.** The `gh attestation verify` options that setup uses were run, logged out, on a package that another project's workflow had signed the same way. They accepted it, and refused it for another repository, workflow or tag, and after a change to the file.
- **Not tested.** Signing MarchyBar's own package, which first happens on the next release, and downloading and installing it on a real Omarchy computer. If signing or the check fails in the release workflow, `release` does not move.

## Editor rebuild — 1 January 2027

- **Run in the Omarchy 4.6.3 shell.** The plugin was loaded by Omarchy's own shell (Quickshell 0.3.2, Qt 6.12.1, software rendering) in a headless Sway session, with `hyprctl` stubbed. The editor, bar panel, menus, dialogs, drag to reorder, key recording, saving and trying were used with a virtual mouse and keyboard, in a dark and a light theme, with square and round corners, and at 980×680. "Touch Bar on" and the setup steps were shown by faking the hardware report.
- **Color fix.** On this setup the 1.2.0 editor lost its theme colors, and `tests/test-qml.sh` failed with "Unable to assign [undefined] to QColor". Qt 6.12's `Color` type shadows the palette; qualified imports fix it.
- **Automated run.** `npm test` 144 passed; `tests/broker_test.py` 46, `tests/setup_test.py` and `tests/system_action_test.py` 9, `tests/install_test.py` 9 and `tests/release_test.py` 7 passed; `tests/test-qml.sh` passed, with 66 regressions; `tests/qml/clipboard.py` passed.
- **Not tested.** A physical Touch Bar, a Hyprland session, and a complete run of setup on Arch. Setup was tested with stand-ins for the commands that change the system. The pinned commit was fetched from GitHub, and its files match the checksums in its PKGBUILD. The release workflow itself has not run yet: its decision script is tested, and it runs for the first time on the next tag.

## Omarchy 4.6.0–4.6.3 review — 29 December 2026

No T2 Mac was available for this review. Findings come from reading the Omarchy v4.6.3 source and from running the hardware-free test suites.

- **Workspace state file moved (4.6.0) — fixed.** [Omarchy 4.6's `default/hypr/monitor-workspaces.lua`](https://github.com/basecamp/omarchy/blob/v4.6.3/default/hypr/monitor-workspaces.lua) writes `$XDG_STATE_HOME/omarchy/monitors/workspaces` instead of the Omarchy 4.5 `$XDG_STATE_HOME/omarchy/monitor-workspaces` path. MarchyBar's `backend/workspaces.mjs` now reads the 4.6 location first and falls back to the 4.5 file, so the Touch Bar workspace widget keeps showing the focused monitor's block on both versions. Covered by `tests/workspaces.test.mjs`.
- **Plugin API and manifest unchanged.** [`shell/Commons/Color.qml`](https://github.com/basecamp/omarchy/blob/v4.6.3/shell/Commons/Color.qml) and [`Style.qml`](https://github.com/basecamp/omarchy/blob/v4.6.3/shell/Commons/Style.qml) still expose the `background`, `foreground`, `accent`, `muted`, `urgent`, font and corner-radius properties MarchyBar uses. `shell/Ui` still provides `Button`, `Dropdown`, `TextField`, `ToggleSwitch`, `BarWidget` and `WidgetButton` with the same properties, and [`PluginShellApi.qml`](https://github.com/basecamp/omarchy/blob/v4.6.3/shell/services/PluginShellApi.qml) still provides `serviceFor`, `summon` and `hide`. `omarchy plugin validate` accepts a clean `git archive` of this repository.
- **Lock and shell CLI unchanged.** `omarchy-shell lock isLocked` still returns `"true"`/`"false"` in [`shell/plugins/lock/Service.qml`](https://github.com/basecamp/omarchy/blob/v4.6.3/shell/plugins/lock/Service.qml). `omarchy-shell shell summon` still exists in `bin/omarchy-shell`, as do `omarchy plugin add --enable`, `plugin update`, `plugin enable`, `plugin remove --yes`, `plugin validate`, `omarchy restart shell` and `omarchy update`.
- **Audio, brightness, media, launch and Hyprland calls unchanged.** `omarchy audio output sink` (`bin/omarchy-audio-output-sink`), `omarchy brightness display --no-osd N%` (`bin/omarchy-brightness-display`), `omarchy launch terminal` (`bin/omarchy-launch-terminal`), the `uwsm-app -- xdg-terminal-exec --app-id=org.omarchy.terminal` launch pattern, `omarchy-shell lock isLocked`, and the Lua dispatchers `hl.dsp.focus`, `hl.dsp.window.float`, `hl.dsp.window.resize` and `hl.dsp.window.move` are all still present in v4.6.3.
- **T2 kernel and Node.** [`install/hardware/apple/fix-t2.sh`](https://github.com/basecamp/omarchy/blob/v4.6.3/install/hardware/apple/fix-t2.sh) still installs `linux-t2` and `linux-t2-headers`. The T2 changes in v4.6.x are fan-curve tuning, early `apple-gmux`/`i915` on MacBookPro16,1, optional `t2bce_vhci` in the initramfs, and Broadcom Wi-Fi unload before hibernation on MacBookPro12,1; none change the `linux-t2` requirement or `appletbdrm`. `nodejs` is now in [`install/omarchy-base.packages`](https://github.com/basecamp/omarchy/blob/v4.6.3/install/omarchy-base.packages), so Node no longer depends on lazy mise shims, and the documented Arch package installation remains an option.
- **Local automated run:** native addon build; `npm test` 136 passed; `python tests/broker_test.py` 46 passed; `python tests/system_action_test.py` 3 passed; `npm run version:check` passed; `npm audit` 0 vulnerabilities. QML was run against Omarchy v4.6.3's `shell/Ui` and `shell/Commons` with Quickshell 0.3.2 on Ubuntu 26.04 (Qt 6.10.2, offscreen): the editor harness passed 6/6, the service integration passed, and the regression suite passed 76/76. While testing on Qt 6.10.2, `test_issue21_escapeSetting` failed because the `FloatingWindow` Escape `Shortcut` fired before `KeyboardField`'s `ShortcutOverride`; the shortcut now stands down while a `SettingNumber` is being edited, so Escape cancels the edit on both Qt 6.10 and Omarchy's Qt 6.11/6.12. Not verified on a running Omarchy 4.6.3 session or a physical Touch Bar.

## Omarchy 4.5.0 stable review

- [The T2 installer](https://github.com/basecamp/omarchy/blob/v4.5.0/install/hardware/apple/fix-t2.sh) still installs `linux-t2` and its headers on detected T2 Macs. This does not verify that a given machine boots the kernel, exposes the DRM and input devices, or can lease them.
- [The UWSM session environment](https://github.com/basecamp/omarchy/blob/v4.5.0/default/uwsm/env.d/10-omarchy) activates the mise shims, and [Omarchy's default tool declarations](https://github.com/basecamp/omarchy/blob/v4.5.0/etc/mise/conf.d/omarchy-tools.toml) include lazy Node. MarchyBar's documented Arch package installation remains an option. A clean UWSM session's first invocation of Node/npm has not been tested.
- [The 4.5.0 palette](https://github.com/basecamp/omarchy/blob/v4.5.0/shell/Commons/Color.qml) still exposes `background`, `foreground`, `accent`, `muted` and `urgent`; [the style singleton](https://github.com/basecamp/omarchy/blob/v4.5.0/shell/Commons/Style.qml) still has the font and radius properties MarchyBar uses. This was checked in source, not in a running Quickshell session.
- [Omarchy's workspace widget](https://github.com/basecamp/omarchy/blob/v4.5.0/shell/plugins/bar/widgets/Workspaces.qml) takes the monitor's assigned block from the connector mapping, not from the active workspace when it is a guest from an unplugged display. MarchyBar now reads that mapping too; the regression exercises the live-data code with a real state-file fixture and mocked Hyprland replies.

On a macOS 26.6.2 Apple Silicon VM, platform-independent Node tests and the workspace fixture can run. The native addon requires Linux DRM, evdev and udev; the preview also needs the addon and Linux `/proc/self/fd` socket binding. No native build, running UI, or physical Touch Bar verification was possible on that VM. AppKit and Xcode simulator checks would not exercise MarchyBar's Linux device or renderer path. Retest on Omarchy 4.5.0 on an Intel T2 Mac: launch and inspect the editor, test workspace selection on multiple monitors including a guest workspace, verify panel output and touch/Fn input, and check that disable and lock restore the device.

## Omarchy 4.0.5, 4.0.6 and 4.5.0-rc1 review — 22 October 2026

No T2 Mac was available for this review. Everything below comes from reading release notes and source, not from running MarchyBar.

- **4.0.5 (18 October) and 4.0.6 (19 October):** Qt 6.12, fixes for third-party shell plugins under Qt 6.12, and migration fixes. MarchyBar only uses public plugin APIs (`Quickshell`, `qs.Commons` colors, the public `omarchy-shell lock isLocked` endpoint, a manifest without private source metadata), so no code change was found necessary. CI already runs the QML clipboard test on PySide6 6.12.0. Not tested on a running 4.0.5 or 4.0.6 system.
- **4.5.0-rc1 (20 October, pre-release):** each monitor now owns its own block of ten workspaces. The Touch Bar workspace widget is adjusted for this in a separate change. `omarchy audio output sink`, `omarchy brightness display --no-osd N%` and the update terminal launch (`uwsm-app -- xdg-terminal-exec --app-id=org.omarchy.terminal`) still exist in the RC1 source. `omarchy brightness display` now acts on the focused display. Still unchecked: whether `node` stays on `PATH` after 4.5 installs Node lazily, and the `qs.Commons` color names on 4.5.

## Omarchy 4.0.4 compatibility — 19 September 2026

Omarchy 4.0.4 ships the bespoke `linux-omarchy` kernel for most machines but explicitly keeps T2 Macs on `linux-t2`, guarantees matching `linux-t2-headers`, and orders Limine `BOOT_ORDER` with `linux-t2` first. No plugin API changes ship in v4.0.3…v4.0.4, so the 4.0.3 service-startup and public lock-IPC fixes carry over unchanged.

MarchyBar now treats a non-T2 kernel on a supported model as a distinct `wrong-kernel` state instead of a generic setup issue: diagnostics report `t2Kernel`, `expectedKernel`, and an actionable `kernelNote` (boot `linux-t2`, check `BOOT_ORDER`, ensure `linux-t2-headers` is installed), hardware enablement refuses until the T2 kernel runs, and the editor shows the note in the Device tab with a "Wrong kernel" status label.

Validated without T2 hardware via `npm test` (including the new `tests/kernel-compatibility.test.mjs`: T2-kernel availability, `linux-omarchy`/generic-kernel refusal with recovery hints, unsupported-model preview-only behavior, and `hardware.enable` rejection on the wrong kernel). No physical Touch Bar test, desktop lock/unlock cycle, or clean-install migration run was performed for this change.

## Omarchy 4.0.3 compatibility — 9 September 2026

Omarchy 4.0.3 removes private source metadata from plugin manifests and no longer exposes the lock authentication service to third-party plugins. MarchyBar now resolves its own directory from its QML URL and reads the public `omarchy-shell lock isLocked` endpoint. Lock state is checked every 250 ms; failed or malformed responses fail closed, as does a sample older than 1.5 seconds. This is polling, so it does not provide synchronous lock-event delivery.

Validated locally with Omarchy 4.0.3-1 and Quickshell 0.3.1-1: native build, 108 Node tests, 39 Python broker/setup/security tests, existing editor/QML regressions, and a new isolated test loading the actual Service with a public manifest and stub backend. The new test checks startup from a directory containing spaces, percent and Unicode characters, lock/unlock responses, query failures, invalid output, and stale-query protection. The live public lock endpoint also returned the expected unlocked state. No plugin reinstall, physical Touch Bar test, or desktop lock/unlock cycle was performed for this change.

## Verified environment

- MacBookPro15,1 (Intel T2, on-screen Escape)
- Omarchy 4.0.2-1; Quickshell 0.3.1-1; Hyprland 0.56.2-1
- linux-t2 7.1.8.arch1-3, with current `t2bce_*` modules
- Node 26.7.0; Cairo 1.18.4; libdrm 2.4.134; Qt 6.11.2

## Completed checks

| Area | Evidence |
| --- | --- |
| Native build | C++ DRM/Cairo/input addon compiled successfully against local system libraries |
| Preset geometry | Every supplied page validated and laid out at both 2008×60 and 2170×60, with target bounds checked |
| Preset persistence | Creation, editing, duplication, deletion, restoring bundled overrides, import/export, stale edits, malformed files, and linked-preset replacement tested |
| Gestures | Slider capture retained across scene changes, values clamped outside bounds, final release delivered, cancelled/locked custom actions suppressed |
| Real protocol | A running daemon and Unix socket exercised for CRUD, rendering PNGs, app selection, pinning, trials, rollback, lock privacy, rejected oversized layouts, import/export, and shutdown |
| Native QML | Quickshell loaded the actual Editor and Omarchy controls; draft isolation, undo/redo, widget creation/reorder, unsaved-change guard, save, and dropdown binding tested |
| Device helper | Active-local-user authorization, device identity refusal, brightness validation, idempotent restoration, and crash-journal recovery tested with isolated fixtures |
| Suspend coordination | Actual logind delay inhibitor acquired successfully; service unit validated |
| Physical display | Real DRM lease acquired; renderer reported 2170×60; framebuffer captured |
| Physical input | User confirmed correct display orientation, touch positions, working volume slider, and Fn alternate page |
| Hardware restoration | Disable returned USB configuration 1 and original keyboard ACL; re-enable returned configuration 2 |
| Lock lifecycle | An isolated session backend using the real device restored firmware on a lock heartbeat, reacquired on unlock, and restored again on disable |
| Concurrent enable | Simultaneous requests shared one hardware-acquisition operation successfully |
| Omarchy integration | Installed and enabled through the real `omarchy plugin add` command; native editor opened from shell summon; theme tokens and real live data displayed |

The lock-lifecycle check exercised actual hardware release/reacquisition without locking the user's desktop. It is distinct from an end-to-end lock/PAM test.

## Coverage still requiring additional hardware or a dedicated session

- Physical MacBookPro15,2, 15,3, 15,4, 16,1, 16,2, 16,3, and 16,4. Their identifiers are supported, and both geometries are tested; physical certification of these models is not claimed.
- A full system suspend/resume, hibernate, logout/login, and lid-close cycle. Do these in a dedicated testing session rather than interrupting active work.
- Long-duration power consumption, burn-in behavior, and repeated USB disconnect stress.
- Distribution testing with every supported Node LTS and a clean latest-stable T2 Omarchy installation.
- A running Omarchy 4.6.3 session on a T2 Mac: editor layout, live preview, workspace blocks from `~/.local/state/omarchy/monitors/workspaces`, and the refreshed Touch Bar styling on the physical panel.

## Reproduce automated checks

```sh
npm ci --ignore-scripts
npm run build
npm test
python tests/broker_test.py
tests/test-qml.sh
systemd-analyze verify packaging/marchybar-device.service
```

`tests/test-qml.sh` starts an isolated Quickshell configuration using the installed Omarchy controls. Its service integration test loads the real QML service with a stub backend, isolated runtime socket, and simulated lock responses. It does not lease hardware or write user presets. The standard `qmltestrunner` cannot load Quickshell's statically linked plugin, so the harness runs in Quickshell itself. A known unrelated portal registration warning may appear.

For linting, map `qs/Commons` and `qs/Ui` to the installed Omarchy source in a temporary import directory, then pass it to `/usr/lib/qt6/bin/qmllint -I`. Qt's static type information does not describe some Omarchy dynamic theme properties or `QProcess::ExitStatus`; native runtime tests cover those bindings. No syntax/property-override errors are accepted.
