#!/bin/bash
# Build the Touch Bar renderer that bin/marchybar expects, byte for byte. Needs Docker.
# The image, the package snapshot, Node and the npm packages are all fixed. Ubuntu 24.04 is
# older than any Arch install, so the result also runs with Arch's newer system libraries.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
# ubuntu:24.04. Changing any of these can give another RENDERER_SHA256.
IMAGE=docker.io/library/ubuntu@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09
APT_SNAPSHOT=20270101T000000Z
NODE_VERSION=v22.22.2
NODE_SHA256=88fd1ce767091fd8d4a99fdb2356e98c819f93f3b1f8663853a2dee9b438068a
NODE=node-$NODE_VERSION-linux-x64

(( $# == 1 )) || { echo 'Usage: scripts/build-renderer.sh FOLDER' >&2; exit 1; }
mkdir -p -- "$1"
out=$(cd -- "$1" && pwd)
pin() { sed -n "s/^$1=//p" bin/marchybar; }
renderer=$(pin RENDERER) expected=$(pin RENDERER_SHA256) expected_source=$(pin RENDERER_SOURCE)

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
curl -fsSL --proto '=https' --retry 3 -o "$work/node.tar.xz" "https://nodejs.org/dist/$NODE_VERSION/$NODE.tar.xz"
echo "$NODE_SHA256  $work/node.tar.xz" | sha256sum --check --quiet
tar -cf "$work/source.tar" package.json package-lock.json binding.gyp native

# The image has no certificates yet, so it borrows this computer's.
docker run --rm -v "$work:/in:ro" -v "${SSL_CERT_FILE:-/etc/ssl/certs/ca-certificates.crt}:/ca.crt:ro" \
  -e APT_SNAPSHOT="$APT_SNAPSHOT" -e NODE="$NODE" -e NODE_EXTRA_CA_CERTS=/ca.crt \
  -e DEBIAN_FRONTEND=noninteractive -e LC_ALL=C -e TZ=UTC "$IMAGE" /bin/bash -euc '
    exec 3>&1 >&2
    umask 022
    rm -rf /etc/apt/sources.list.d/*
    for suite in noble noble-updates noble-security; do
      echo "deb [signed-by=/usr/share/keyrings/ubuntu-archive-keyring.gpg check-valid-until=no] https://snapshot.ubuntu.com/ubuntu/$APT_SNAPSHOT $suite main universe"
    done > /etc/apt/sources.list
    echo "Acquire::https::CaInfo \"/ca.crt\";" > /etc/apt/apt.conf.d/99ca
    apt-get -qq update
    apt-get -qq install -y --no-install-recommends g++ make pkg-config python3 xz-utils \
      libcairo2-dev libdrm-dev libpango1.0-dev librsvg2-dev libudev-dev >/dev/null
    tar -xJf /in/node.tar.xz -C /opt
    export PATH="/opt/$NODE/bin:$PATH"
    mkdir /build
    cd /build
    tar -xf /in/source.tar --no-same-owner
    npm ci --ignore-scripts --include=dev --no-audit --no-fund
    npm run build -- --nodedir="/opt/$NODE"
    strip --strip-unneeded build/Release/drm_backend.node
    cat build/Release/drm_backend.node >&3' > "$out/$renderer"

source_hash=$(LC_ALL=C; cat native/src/* binding.gyp | sha256sum)
source_hash=${source_hash%% *}
actual=$(sha256sum < "$out/$renderer")
actual=${actual%% *}
[[ $source_hash == "$expected_source" && $actual == "$expected" ]] || {
  printf '%s\n' "bin/marchybar does not match this build. It should have:" \
    "RENDERER_SHA256=$actual" "RENDERER_SOURCE=$source_hash" >&2
  exit 1
}
echo "$out/$renderer"
