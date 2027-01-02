#!/bin/bash
# Test MarchyBar on an Omarchy desktop in a container. Needs Docker, but no Mac and no Omarchy.
# Screenshots and logs end up in the folder you name, or artifacts/e2e.
# For other versions, set ARCH_SNAPSHOT (YYYY/MM/DD or latest) and OMARCHY_COMMIT.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.."
results=${1:-artifacts/e2e}
# The container runs as another user.
mkdir -p -- "$results" && chmod 777 -- "$results"
results=$(cd -- "$results" && pwd)

versions=()
for name in ARCH_SNAPSHOT OMARCHY_COMMIT; do
  [[ -z ${!name:-} ]] || versions+=(--build-arg "$name=${!name}")
done
docker build --tag marchybar-e2e "${versions[@]}" tests/e2e

run() { docker run --rm --init --volume "$PWD:/src:ro" --volume "$results:/results" --env E2E_RESULTS=/results --env PYTHONDONTWRITEBYTECODE=1 marchybar-e2e "$@"; }
status=0
echo 'The editor, with a stand-in for the backend'
run /src/tests/test-qml.sh > "$results/qml.log" 2>&1 || status=1
if (( status )); then tail -60 "$results/qml.log"; else grep RESULT "$results/qml.log"; fi
echo 'MarchyBar on an Omarchy desktop'
run python /src/tests/e2e/e2e_test.py || status=1
exit "$status"
