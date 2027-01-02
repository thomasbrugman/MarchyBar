# Changelog

All notable changes to MarchyBar are documented here. This project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## Unreleased

- Show **Needs setup** and a **Set up** button everywhere while packages are missing. Before, the bar icon and the **Touch Bar** page said "Starting" and stayed there.
- Open the setup page by itself the first time. Until setup is done, clicking the bar icon opens that page too.
- Setup adds the `marchybar` command to `~/.local/bin`, so the commands in the README work in a terminal.
- Choosing an app on the **Apps** page moves its row above a group that already matches it, such as **Web browsers**. Before, the group won and the new row did nothing.
- Setup installs a ready-made, signed `marchybar-system` package instead of building it on your Mac. It refuses a package with another checksum, or one that this repository's release workflow did not sign for this release. Setup now also installs `github-cli`, which checks the signature without an account.
- The Touch Bar renderer is ready-made and signed too, so the first start no longer compiles it and setup no longer installs a compiler. MarchyBar still builds it if the ready-made one doesn't work on your computer.
- Stop the backend when the Omarchy shell crashes or is killed. Before, it kept running and the next shell used it, even after an update.

## 1.3.0 — 2027-01-01

- Rebuild the editor. You now edit the Touch Bar itself: click a widget to change it, drag it to move it, drag its edge to resize it. Three pages, **Layouts**, **Apps** and **Touch Bar**, replace the old tabs and the action bar. Key combinations are recorded by pressing them, apps and icons are picked from a list, and commands are typed as a command line instead of JSON.
- Fix the editor's colors on Omarchy 4.6.3. Qt 6.12 has its own `Color` type that hid Omarchy's palette, so the editor turned black and white and lost its labels.
- Clicking the bar icon now opens a quick panel to switch layouts, set the brightness and turn the Touch Bar on or off. Right-click opens the editor. Before, a click opened the editor and a right-click resumed automatic switching, which is now **Switch with apps** in the panel.
- Set up everything with one **Set up** button, or `marchybar install`. It installs the packages, builds `marchybar-system`, installs the device helper and turns the Touch Bar on. Before, these were separate manual steps. The system package is built from a fixed commit, the v1.2.0 release, and refused if it differs. The **Touch Bar** page shows which steps are done.
- Offer **Set up** when packages are missing, instead of only pointing at the README.
- Redraw the Touch Bar: larger text and icons, filled keys, plain readouts for the clock and battery, and the active workspace in the accent color. Widget sizes and touch targets are unchanged.
- Give the Browser and Developer layouts icons, and shorten two Browser labels.
- Saving a layout while trying it ends the trial.
- Install and update from a `release` branch that only moves to a tagged version after every check has passed, including Omarchy's own plugin validator. Before, updates followed every commit on `main`.

## 1.2.0 — 2026-12-30

- Refresh the editor: a brand header with a plain-language subtitle and connection status pill, segmented tabs, card surfaces, a framed live Touch Bar preview, and one bottom action bar for Reload, Undo, Redo, Restore/Delete, Try on Touch Bar, Save and Always use. All existing keyboard shortcuts, focus handling and editor behaviour are preserved.
- Make the editor readable for new users: **Import preset…**/**Export preset…** name what they act on; the page row is labelled **Page**, **Default page**, **When holding Fn** and **Preview size (preview only)**, with a one-line explanation of pages; preview size is persisted in settings; the widget add row says **Add** and lists friendly widget names; **On tap** actions have readable names and the `logo` modifier is shown as **Super**.
- Replace the App rules app text field with a picker: a new `apps.list` protocol method scans installed `.desktop` applications from the XDG application directories and folds in currently running Hyprland windows, showing friendly app names; **Custom pattern…** keeps the `*`, `?` and `|` syntax available. New rules start with **Any app** (`*`) instead of the last focused app, empty rule state is explained, arrow buttons disable at the ends, and disabled rules dim.
- Clarify destructive actions: the action bar shows **Restore original** for bundled presets and **Delete preset** for custom ones, **Try on Touch Bar**/**Stop trial** replace **Try 20s**/**Revert**, and **Always use** replaces **Apply**; dialogs use action-specific confirm labels (for example **Discard changes**). Disabling the Touch Bar asks for confirmation.
- Make the header status specific (**Touch Bar connected**, **Touch Bar not set up**, **Preview mode**, …), show friendly MacBook model names on the Device tab, and hide the Diagnostics card until diagnostics are refreshed.
- Clean up the editor: removed redundant captions, helper paragraphs and the always-empty Diagnostics card; App rules now labels each field, explains the rule order in one line, shows an empty state, and starts a new rule with `*` instead of guessing the last focused app.
- Remove the **Update with Omarchy** button from Device settings and keep **Update MarchyBar**; `marchybar update --with-omarchy` remains available on the command line.
- Rewrite the off/dim timeout validation error in plain language and fix the missing-build-libraries message in `bin/marchybar` to point at README → Install.
- Refresh the Touch Bar rendering: hairline borders around widgets, pill slider tracks with a haloed knob and bold percentage, rounded meter bars (urgent below 20% battery), rounded media transport buttons with a track progress bar, an accent-bordered active workspace, and a bold clock and app widget. Bundled presets are unchanged.
- Update `preview.png` to the refreshed editor.
- Fix per-monitor workspace blocks on Omarchy 4.6: read `~/.local/state/omarchy/monitors/workspaces` first and fall back to the Omarchy 4.5 `~/.local/state/omarchy/monitor-workspaces` file.
- Keep Escape from closing the editor while a numeric device setting is being edited, on Qt versions where the window shortcut fires before the field's `ShortcutOverride`; Escape now cancels the edit consistently.
- Document the Omarchy 4.6.0–4.6.3 compatibility review (source review only, no hardware): plugin APIs, lock IPC, CLI commands, Hyprland dispatchers and the T2 kernel interfaces MarchyBar uses remain in v4.6.3; the workspace state path was the only break found. `nodejs` is now an Omarchy base package.
- Update the `semver` (7.8.6) and `tar` (8.2.3) dev dependencies via `npm audit fix` to clear GHSA-rfgr-cjwv-66j6, GHSA-4fq2-59rh-c7cw and GHSA-q375-c72j-q2hj.

## 1.1.0 — 2026-11-26

- Fix the battery percentage on worn T2 MacBook batteries by computing it from `charge_full`/`energy_full` instead of the kernel's design-capacity-relative value. The value is rounded to a whole number and is null when there is no battery. Contributed by @xteen16 (#60).
- Respect Omarchy 4.5 workspace ownership for guest workspaces from unplugged displays, so the host monitor's workspaces are no longer mislabeled or sorted behind the guest (#59).
- Rename the plugin ID from `marchybar.touchbar` to `io.github.thomasbrugman.marchybar`, the namespaced form the Omarchy plugin marketplace asks for. `marchybar update` finds installs under either folder name. Existing installs need to re-enable the plugin or reinstall; see the README. Not tested on a running Omarchy install or hardware.
- Support Omarchy 4.5 per-monitor workspaces: when Omarchy's `monitor-workspaces` state file exists, the Touch Bar workspace widget shows only the focused monitor's workspaces, labelled 1-10 like the Omarchy bar, and taps still focus the global workspace id. Omarchy 4.0.x behavior is unchanged. Verified from the Omarchy v4.5.0-rc1 source and unit tests only, not on hardware.
- Update the repository owner in plugin metadata, install instructions, and CODEOWNERS to `thomasbrugman` after the GitHub username change.
- Document the compatibility review for Omarchy 4.0.5, 4.0.6 and 4.5.0-rc1 (source review only, no hardware).
- Add Dependabot updates for npm and GitHub Actions.
- Keep every editor text field permanently read-only at the Qt level and handle keyboard edits without clipboard reads, preventing unsolicited Wayland clipboard offers from blocking the shared shell or exhausting memory. Clipboard paste and input-method composition are temporarily unavailable; typing, selection, navigation and numeric validation remain supported.
- Raise the minimum Node version to 22.22.2 (or 24.15.0, or 26 and later) to match node-gyp 13, which builds the native renderer on first launch. Older Node 22 releases are no longer supported. CI already runs the latest Node 22 and 24.

## 1.0.2 — 2026-10-07

Security release for the privileged device broker. Administrators must install the matching reviewed `marchybar-system-1.0.2-1` package and run **Set up Touch Bar** again to update the installed helper.

- Authenticate Unix peer credentials and require an active local logind session before the first blocking request read, closing unauthorized idle connections immediately.
- Limit concurrent handlers to eight before thread creation, including authorization checks, and bound the accept backlog to eight to prevent unbounded privileged thread allocation. Return slots after disconnects, handler errors, and failed thread creation.
- Preserve per-operation session checks, inactive-owner release, and disconnect cleanup; add regressions covering peer authorization, real Unix-socket idle exhaustion, slot reuse, and inactive-owner cleanup.
- Refresh broker/helper/launcher integrity hashes for the hardened broker. Synchronize the plugin and system package versions at 1.0.2 and reset the package release to 1.

## 1.0.1 — 2026-09-19

- Correct the plugin author metadata to the repository owner (`Githubguy132010`) so the marketplace listing attributes MarchyBar correctly.

## 1.0.0 — 2026-09-19

First stable release. The release version now follows Semantic Versioning, with `package.json` as the single source of truth mirrored into the plugin manifest and the system package.

- Support Omarchy 4.0.4: T2 Macs stay on `linux-t2` while other machines move to `linux-omarchy`. Hardware diagnostics now detect a non-T2 kernel on supported models, report a `wrong-kernel` status with a boot/`linux-t2-headers` recovery hint, and refuse hardware enablement until the T2 kernel is running. The editor surfaces the note in the Device tab.
- Restore backend startup and setup/update paths on Omarchy 4.0.3 by resolving the plugin directory relative to its QML file.
- Read lock state through public IPC, preserving fail-closed behavior when the shell is unavailable, instead of accessing its now-private authentication service.
- Add `npm run version:bump`/`npm run version:check` tooling, enforce version consistency in CI, and publish GitHub releases from `vX.Y.Z` tags.

## 0.1.0 — 2026-09-05

First public release of MarchyBar for Omarchy on Intel T2 MacBook Pro computers.

- Native preset editor with six bundled layouts, pages, Fn alternate pages, draft editing, undo/redo, import/export, and automatic app rules.
- Live widgets and sliders, Omarchy theme integration, and a rendered preview with a 20-second trial and rollback.
- User-session renderer and a separately installed device helper with active-session checks, temporary device access, and firmware restoration.
- Touch Bar brightness in percent, including 0%, with edits preserved during live updates.

Physically tested on MacBookPro15,1. Other supported model identifiers and both display geometries are handled in code; additional physical models and full suspend/resume cycles still need testing. See [validation](docs/VALIDATION.md).
