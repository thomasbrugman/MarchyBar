# Contributing to MarchyBar

Open an issue for bugs or proposed changes, or send a pull request. Contributions are licensed under GPL-3.0-or-later.

## Versioning and releases

MarchyBar follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). `package.json` is the single source of truth for the release version, and it is mirrored into `manifest.json` and `packaging/PKGBUILD`:

```sh
npm run version:show
npm run version:bump -- minor   # major | minor | patch | premajor | preminor | prepatch | prerelease
npm run version:check           # CI fails when the version files disagree
```

Pick the bump from the user-visible impact:

- **Major** — incompatible changes to presets, settings, actions, or the control protocol that require migration or manual action.
- **Minor** — backward-compatible features such as new widgets, presets, settings, or actions.
- **Patch** — backward-compatible bug fixes, documentation, and internal changes.

The preset `schemaVersion` and control `protocolVersion` are independent integers. Bump them only when their own contracts change; a release bump does not imply either.

### Branches

- `main` is where work happens. Open pull requests against it.
- `release` is what people get: `omarchy plugin add` and `omarchy plugin update` follow the repository's default branch, so `release` has to be the default branch. Nobody pushes to it. Only the release workflow moves it, and only forward.

### Publishing a release

1. On `main`, give the changes in `CHANGELOG.md` a section for the new version, bump the version and commit.
2. On GitHub, [draft a new release](https://github.com/thomasbrugman/MarchyBar/releases/new?target=main&prerelease=1). Create the tag `vX.Y.Z`, keep `main` as the target and **Set as a pre-release** ticked, and publish it. GitHub suggests `release` as the target if you start from another page, and the workflow refuses that.

Pushing the tag `vX.Y.Z` from a terminal works too. The workflow then creates the GitHub release itself.

The release workflow then checks that the tag is on `main`, matches the version files and the changelog, and comes after the current release. It builds MarchyBar, runs the tests and runs Omarchy's own plugin validator. Only if all of that passes does it move `release` to the tagged commit and mark the GitHub release as the latest one. If something fails, `release` stays where it is and the GitHub release stays a pre-release: fix it on `main` and tag a new version.

### Marketplace verification

The Omarchy marketplace verifies one exact commit, which has to be the current head of the default branch. Any later commit there shows as unverified. That is why `release` only moves with a release.

After a release, copy the full commit from the workflow's summary and open the marketplace's [verification form](https://github.com/omacom/omarchy-plugin-marketplace/issues/new?template=verify-plugin.yml) with **Verify and publish a newer upstream commit**. While MarchyBar is not listed under its current plugin ID, edit its open [submission](https://github.com/omacom/omarchy-plugin-marketplace/issues/16013) instead, which starts the checks again. Don't release again until the marketplace is done, because a new commit makes the request out of date.

The marketplace will ask for a manual review: setup installs packages, builds the system package and asks for a password. Its rules allow that if the source is pinned to a full commit, as in `bin/install.sh`.

## Local checks

Install the dependencies in the README, then run:

```sh
npm ci --ignore-scripts
npm run build
npm test
python tests/broker_test.py
tests/test-qml.sh
```

The QML checks require Omarchy and Quickshell. Backend tests and the device-helper fixtures run without Touch Bar hardware. CI builds the native addon and runs those hardware-free tests on Node 22 and 24. QML and physical-device checks remain separate; see [validation](docs/VALIDATION.md).

Validate a clean package, excluding local dependencies and build symlinks:

```sh
package_dir=$(mktemp -d)
git archive HEAD | tar -x -C "$package_dir"
omarchy plugin validate "$package_dir"
```

Never run the renderer as root. Test layout and protocol changes in preview mode before enabling hardware. Keep user presets separate from bundled files. Document any change to the device helper and its required setup procedure.

`bin/install.sh` builds the system package from a fixed commit. Leave that pin alone unless files in `packaging/` change. When they do, commit that change first, then point `SNAPSHOT` at that commit and update `HELPER_SHA256` in a second commit. `tests/install_test.py` fails until the two agree. Merge such a pull request without squashing: a release is refused when the pinned commit is not in its history.
