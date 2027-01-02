#!/bin/bash
# First-time setup in a terminal: packages, the system package, the device helper.
# Root-owned files never come from this checkout, which the user can write to. They come
# from a signed package, and bin/system-action.py checks the result again.
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/.." && pwd)
source "$ROOT/bin/release-file.sh"
# The system package is built from this commit, v1.2.0, and attached to every release.
# Change these lines together, and only when packaging/ changes: see CONTRIBUTING.md.
SNAPSHOT=683e4c16cb2ddb88164a5da40f35dcaa44ac91c4
PACKAGE=marchybar-system-1.2.0-1-any.pkg.tar.zst
PACKAGE_SHA256=de0e1db633184194e1af665f36f4d2f5411baa21e18914189ae891a0e102be62
HELPER_SHA256=d5ef0d0bc9ba87bf4f58007835be6d32c1b0f4894133e16c9ff76896f92122b6
HELPER=/usr/lib/marchybar-system/setup-helper
MODEL_FILE=/sys/devices/virtual/dmi/id/product_name
PACKAGES=(git nodejs github-cli cairo libdrm pango librsvg python-gobject acl brightnessctl playerctl wtype libpulse)
# Only for a computer that can't use the ready-made renderer.
BUILD_PACKAGES=(npm base-devel pkgconf)

step() { printf '\n\033[1m%s\033[0m\n' "$*"; }
stop() { printf '\n%s\n' "$*" >&2; exit 1; }
matches() { [[ -f $1 ]] && [[ $(sha256sum < "$1") == "$2  -" ]]; }

install_system_package() (
  umask 022
  work=$(mktemp -d)
  trap 'rm -rf -- "$work"' EXIT
  cd -- "$work"
  release_file "$ROOT" "$PACKAGE" "$PACKAGE_SHA256" || stop 'Nothing was installed. Run setup again to retry.'
  echo 'The signature is valid.'
  sudo pacman -U -- "$PACKAGE"
)

# So that `marchybar` works in a terminal. Leaves a file of your own alone.
add_command() {
  local link=$HOME/.local/bin/marchybar
  if [[ -L $link && $(readlink -- "$link") == */bin/marchybar || ! -e $link && ! -L $link ]]; then
    mkdir -p -- "${link%/*}"
    ln -sfn -- "$ROOT/bin/marchybar" "$link"
  else
    echo "$link is not from MarchyBar, so setup left it alone."
  fi
}

prepare_renderer() {
  local status=0
  /bin/bash "$ROOT/bin/marchybar" prepare || status=$?
  # 3: the ready-made renderer can't be used, and the tools to build one are not installed.
  (( status == 3 )) || return "$status"
  step 'Building the renderer on this computer instead, which can take a few minutes'
  omarchy pkg add "${BUILD_PACKAGES[@]}"
  /bin/bash "$ROOT/bin/marchybar" prepare
}

main() {
  (( $# == 0 )) || stop 'Usage: marchybar install'
  (( EUID != 0 )) || stop 'Run this as yourself, not as root. It asks for your password when needed.'

  step 'Checking the packages MarchyBar needs'
  omarchy pkg add "${PACKAGES[@]}"
  add_command

  step 'Getting the Touch Bar renderer'
  prepare_renderer || stop 'The renderer could not be prepared. Nothing else was changed. Run setup again to retry.'

  local model=''
  [[ ! -r $MODEL_FILE ]] || model=$(< "$MODEL_FILE")
  case $model in
    MacBookPro15,[1234]|MacBookPro16,[1234]) ;;
    *) step 'This computer has no supported Touch Bar. You can use the editor to design layouts.'; return ;;
  esac
  [[ $(uname -r) =~ -t2(\.|-|_|$) ]] || stop 'Start the linux-t2 kernel first, then run setup again.'

  if matches "$HELPER" "$HELPER_SHA256"; then
    step 'The system package is installed'
  else
    step 'Installing the signed system package'
    install_system_package
    matches "$HELPER" "$HELPER_SHA256" || stop 'The system package was not installed. Run setup again when you are ready.'
  fi

  step 'Giving MarchyBar access to the Touch Bar'
  /bin/bash "$ROOT/bin/marchybar" setup

  step 'Turning the Touch Bar on'
  local waited=0
  until /bin/bash "$ROOT/bin/marchybar" status >/dev/null 2>&1; do
    (( waited < 300 )) || stop 'MarchyBar did not start. Open its editor to see why, then turn the Touch Bar on there.'
    sleep 2; waited=$((waited + 2))
  done
  /bin/bash "$ROOT/bin/marchybar" enable >/dev/null
  step 'Done. Your layouts are on the Touch Bar.'
}
main "$@"
