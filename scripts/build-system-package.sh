#!/bin/bash
# Build the marchybar-system package that bin/install.sh expects, byte for byte.
# Needs Docker and the full history. Everything that could change the result is fixed: the
# source commit, the container image, the clock and the absence of a network.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
# archlinux:base-devel, 2026-12-28. Another image gives another PACKAGE_SHA256.
IMAGE=docker.io/library/archlinux@sha256:5156130a76cb30d6ac51cf4eddc9973337d5f8cf07eb40cea830850fac016f69

(( $# == 1 )) || { echo 'Usage: scripts/build-system-package.sh FOLDER' >&2; exit 1; }
mkdir -p -- "$1"
out=$(cd -- "$1" && pwd)
pin() { sed -n "s/^$1=//p" bin/install.sh; }
snapshot=$(pin SNAPSHOT) package=$(pin PACKAGE) expected=$(pin PACKAGE_SHA256)

# -d: the dependencies are only needed to run the helper, not to put its files in a package.
git archive "$snapshot" packaging | docker run --rm -i --network none \
  -e SOURCE_DATE_EPOCH="$(git show -s --format=%ct "$snapshot")" \
  -e PACKAGER='MarchyBar <https://github.com/thomasbrugman/MarchyBar>' \
  -e PKGEXT=.pkg.tar.zst -e LC_ALL=C -e TZ=UTC "$IMAGE" /bin/bash -euc '
    umask 022
    install -d -o nobody /build
    cd /build
    setpriv --reuid nobody --regid nobody --clear-groups env HOME=/build /bin/bash -euc "
      tar -x --no-same-owner
      cd packaging
      makepkg -d >&2
    "
    cat packaging/*.pkg.tar.zst' > "$out/$package"

actual=$(sha256sum < "$out/$package")
actual=${actual%% *}
[[ $actual == "$expected" ]] || {
  echo "$package has SHA-256 $actual, but bin/install.sh expects ${expected:-nothing}." >&2; exit 1;
}
echo "$out/$package"
