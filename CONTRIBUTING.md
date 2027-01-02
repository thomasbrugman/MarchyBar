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

The release workflow then checks that the tag is on `main`, matches the version files and the changelog, and comes after the current release. It builds MarchyBar, runs the tests, including the end-to-end tests, and runs Omarchy's own plugin validator. It then builds `marchybar-system` and the renderer, signs them, checks the signatures and attaches the files to the GitHub release. Only if all of that passes does it move `release` to the tagged commit and mark the GitHub release as the latest one. If something fails, `release` stays where it is and the GitHub release stays a pre-release: fix it on `main` and tag a new version.

### Marketplace verification

The Omarchy marketplace verifies one exact commit, which has to be the current head of the default branch. Any later commit there shows as unverified. That is why `release` only moves with a release.

After a release, copy the full commit from the workflow's summary and open the marketplace's [verification form](https://github.com/omacom/omarchy-plugin-marketplace/issues/new?template=verify-plugin.yml) with **Verify and publish a newer upstream commit**. While MarchyBar is not listed under its current plugin ID, edit its open [submission](https://github.com/omacom/omarchy-plugin-marketplace/issues/16013) instead, which starts the checks again. Don't release again until the marketplace is done, because a new commit makes the request out of date.

The marketplace will ask for a manual review: setup installs packages, downloads the renderer and the system package, and asks for a password. Both are built from this repository. `bin/marchybar` and `bin/install.sh` pin their sources and checksums.

### The ready-made renderer

`bin/marchybar` names the checksum of the ready-made renderer and a hash of the sources it is built from. When you change `native/src`, `binding.gyp`, the npm packages or `scripts/build-renderer.sh`, run `scripts/build-renderer.sh FOLDER` with Docker, and copy the two values it prints into `bin/marchybar`. Checks fail until they agree. Until you do, MarchyBar compiles changed sources itself.

### The signature

There is no signing key to keep or renew. The release workflow signs with its own GitHub identity ([artifact attestations](https://docs.github.com/en/actions/concepts/security/artifact-attestations)), and setup accepts only files signed by `.github/workflows/release.yml` in this repository, for the tag it is installing. Renaming that file or the repository therefore breaks setup until `bin/install.sh` is changed too.

## Local checks

Install the dependencies in the README, then run:

```sh
npm ci --ignore-scripts
npm run build
npm test
python tests/broker_test.py
tests/test-qml.sh
```

`tests/test-qml.sh` requires Omarchy and Quickshell. Backend tests and the device-helper fixtures run without Touch Bar hardware.

With Docker, you can run everything that needs Omarchy on any Linux computer:

```sh
tests/e2e/run.sh
```

This starts Omarchy's own shell in a container, without a screen. It runs `tests/test-qml.sh` there, and then uses MarchyBar the way a person does, with a mouse and a keyboard: install it, set it up, edit layouts, switch with apps, restart, update, lock and remove. Screenshots and logs are in `artifacts/e2e`. Hyprland and the setup terminal are stand-ins, and there is no Touch Bar; see [validation](docs/VALIDATION.md).

CI runs all of this on every pull request, and before a release. Pull requests use a fixed Omarchy version and a fixed day of Arch packages, both in `tests/e2e/Dockerfile`, so they only fail because of their own changes. Every Monday the released version is tested with the newest Omarchy and Arch instead. If that run fails, something outside this repository changed: update the versions in the Dockerfile together with the fix.

Validate a clean package, excluding local dependencies and build symlinks:

```sh
package_dir=$(mktemp -d)
git archive HEAD | tar -x -C "$package_dir"
omarchy plugin validate "$package_dir"
```

Never run the renderer as root. Test layout and protocol changes in preview mode before enabling hardware. Keep user presets separate from bundled files. Document any change to the device helper and its required setup procedure.

`bin/install.sh` names the commit the system package is built from, and the checksum the package must have. Every release attaches the same package until those lines change. Leave them alone unless files in `packaging/` change, apart from the version in `PKGBUILD`. When they do, commit that change first. In a second commit, point `SNAPSHOT` at it, set `PACKAGE` to the new file name, and update `HELPER_SHA256` and `PACKAGE_SHA256`. `scripts/build-system-package.sh FOLDER` needs Docker, and prints the checksum the package has now. The same is true when you change the container image in that script. Checks fail until everything agrees. Merge such a pull request without squashing: a release is refused when the pinned commit is not in its history.
