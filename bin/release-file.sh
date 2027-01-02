# shellcheck shell=bash
# Sourced by bin/install.sh and bin/marchybar.
# release_file ROOT NAME SHA256: download NAME from the GitHub release of this version into the
# current folder. Succeeds only if it has that checksum and is signed by this repository's
# release workflow for this release. Needs github-cli, but no GitHub account.
release_file() {
  local root=$1 name=$2 sha256=$3 repository=thomasbrugman/MarchyBar version file
  version=$(sed -n 's/^  "version": "\([0-9.]*\)",$/\1/p' "$root/manifest.json")
  [[ -n $version ]] || { echo 'This copy of MarchyBar is not a release, so there is nothing to download for it.' >&2; return 1; }
  for file in "$name" "$name.sigstore.json"; do
    curl -fsSL --proto '=https' --connect-timeout 20 --retry 3 -o "$file" "https://github.com/$repository/releases/download/v$version/$file" 2>/dev/null || {
      echo "Could not download $file for MarchyBar $version. Check your internet connection." >&2; return 1;
    }
  done
  [[ $(sha256sum < "$name") == "$sha256  -" ]] || {
    echo "The downloaded $name is not the file this version of MarchyBar expects." >&2; return 1;
  }
  gh attestation verify "$name" --bundle "$name.sigstore.json" --hostname github.com \
    --repo "$repository" --signer-workflow "$repository/.github/workflows/release.yml" \
    --source-ref "refs/tags/v$version" --deny-self-hosted-runners >/dev/null 2>&1 || {
    echo "The signature of $name could not be checked." >&2; return 1;
  }
}
