#!/bin/bash
# First-time setup in a terminal: packages, the system package, the device helper.
# Root-owned files never come from this checkout, which the user can write to. They
# are built from the commit below, and bin/system-action.py checks the result again.
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/.." && pwd)
REPOSITORY=https://github.com/thomasbrugman/MarchyBar.git
# v1.2.0. Change both lines together, and only when packaging/ changes: see CONTRIBUTING.md.
SNAPSHOT=683e4c16cb2ddb88164a5da40f35dcaa44ac91c4
HELPER_SHA256=d5ef0d0bc9ba87bf4f58007835be6d32c1b0f4894133e16c9ff76896f92122b6
HELPER=/usr/lib/marchybar-system/setup-helper
MODEL_FILE=/sys/devices/virtual/dmi/id/product_name
PACKAGES=(git nodejs npm base-devel pkgconf cairo libdrm pango librsvg python-gobject acl brightnessctl playerctl wtype libpulse)

step() { printf '\n\033[1m%s\033[0m\n' "$*"; }
stop() { printf '\n%s\n' "$*" >&2; exit 1; }
matches() { [[ -f $1 ]] && [[ $(sha256sum < "$1") == "$HELPER_SHA256  -" ]]; }

build_system_package() (
  umask 022
  work=$(mktemp -d)
  trap 'rm -rf -- "$work"' EXIT
  cd -- "$work"
  git init -q .
  git fetch -q --depth 1 "$REPOSITORY" "$SNAPSHOT"
  [[ $(git rev-parse FETCH_HEAD) == "$SNAPSHOT" ]] || stop 'The download is not the expected MarchyBar version. Nothing was installed.'
  git -c core.hooksPath=/dev/null checkout -q --detach "$SNAPSHOT"
  [[ $(git rev-parse HEAD) == "$SNAPSHOT" ]] || stop 'The download is not the expected MarchyBar version. Nothing was installed.'
  matches packaging/setup-helper || stop 'The system package does not match this version of MarchyBar. Nothing was installed.'
  cd packaging
  # Builds as you, checks every file against PKGBUILD, then asks before it installs.
  makepkg --syncdeps --install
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

main() {
  (( $# == 0 )) || stop 'Usage: marchybar install'
  (( EUID != 0 )) || stop 'Run this as yourself, not as root. It asks for your password when needed.'

  step 'Checking the packages MarchyBar needs'
  omarchy pkg add "${PACKAGES[@]}"
  add_command

  local model=''
  [[ ! -r $MODEL_FILE ]] || model=$(< "$MODEL_FILE")
  case $model in
    MacBookPro15,[1234]|MacBookPro16,[1234]) ;;
    *) step 'This computer has no supported Touch Bar. You can use the editor to design layouts.'; return ;;
  esac
  [[ $(uname -r) =~ -t2(\.|-|_|$) ]] || stop 'Start the linux-t2 kernel first, then run setup again.'

  if matches "$HELPER"; then
    step 'The system package is installed'
  else
    step "Installing the system package from MarchyBar commit ${SNAPSHOT:0:12}"
    build_system_package
  fi

  step 'Giving MarchyBar access to the Touch Bar'
  /bin/bash "$ROOT/bin/marchybar" setup

  step 'Turning the Touch Bar on'
  # The first start also builds the renderer, which can take a few minutes.
  local waited=0
  until /bin/bash "$ROOT/bin/marchybar" status >/dev/null 2>&1; do
    (( waited < 300 )) || stop 'MarchyBar did not start. Open its editor to see why, then turn the Touch Bar on there.'
    sleep 2; waited=$((waited + 2))
  done
  /bin/bash "$ROOT/bin/marchybar" enable >/dev/null
  step 'Done. Your layouts are on the Touch Bar.'
}
main "$@"
