#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
export LC_ALL=C
umask 022
source_commit=75d8fe92eedc398af420475882a6702f9f5031f2
compiler=09a8abc95feeb27c2e850b606b390977b4a844a89d64cecd6ce4608b830dbe30
recipe=$(git rev-parse --verify HEAD)
out=$(realpath "${1:?Pass an empty output directory}")
[[ -d $out && -z $(ls -A "$out") ]] || { echo 'Expected an empty output directory' >&2; exit 1; }
git merge-base --is-ancestor "$source_commit" "$recipe"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git show "$source_commit:rattle/bootstrap/check-host.sh" > "$work/check-host.sh"
bash "$work/check-host.sh"
git archive "$source_commit" | tar -xf - -C "$work"
git archive "$recipe" distribution rattle/bootstrap/notices.sh | tar -xf - -C "$work"
unset GIT_DIR GIT_WORK_TREE
cd "$work/rattle"
[[ $(bazel --version) == 'bazel 9.3.1' ]]
(cd ../antt && rustc --version | grep -F 'd453bdd8f')
if [[ $# == 1 ]]; then
  awk '/MemTotal/ {exit ($2 < 31000000)}' /proc/meminfo || { echo 'Bootstrap needs about 32 GiB' >&2; exit 1; }
  CARGO_BUILD_JOBS=8 ./bootstrap.sh
  stages=$PWD/build
else
  stages=$2
  [[ $stages == /* ]]
  install -Dm755 "$stages/stage5/rattle" build/rattle
fi
cmp "$stages/stage4/rattle" build/rattle
cmp "$stages/stage5/rattle" build/rattle
echo "$compiler  build/rattle" | sha256sum -c -
bash bootstrap/notices.sh
bash ../distribution/package.sh "$out" "$source_commit" "$compiler"
