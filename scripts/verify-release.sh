#!/bin/bash
# Decide whether a tag may become the release that everyone gets. Changes nothing.
# Needs the full history, with origin/main and, once it exists, origin/release.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
stop() { echo "Not releasing: $*" >&2; exit 1; }

tag=${1:-}
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || stop "'$tag' is not a release tag like v1.2.3."
version=${tag#v}
commit=$(git rev-parse --verify --quiet "refs/tags/$tag^{commit}") || stop "$tag does not exist."
[[ $(git rev-parse HEAD) == "$commit" ]] || stop "$tag is not the commit that is checked out."
git merge-base --is-ancestor "$commit" origin/main || stop "$tag is not on main."
[[ $(node scripts/version.mjs show) == "$version" ]] || stop "$tag does not match the version in package.json."
node scripts/version.mjs check
grep -q "^## $version — " CHANGELOG.md || stop "CHANGELOG.md has no section for $version."
if git rev-parse --verify --quiet origin/release >/dev/null; then
  git merge-base --is-ancestor origin/release "$commit" || stop "$tag is older than the current release, or on another line."
fi
# Setup builds the system package from this commit, so it has to stay reachable.
snapshot=$(sed -n 's/^SNAPSHOT=//p' bin/install.sh)
git merge-base --is-ancestor "$snapshot" "$commit" || stop "bin/install.sh is pinned to a commit outside this release."
echo "$tag can be released from $commit."
