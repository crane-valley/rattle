#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
export LC_ALL=C
umask 022
source_commit=3237c1496bb7566637d2bacf51c67d8c984d4e56
compiler=f33002fbf311d44a0c1d4df229dbcbed5bdb06e401a992fb12f615fdc35747e0
recipe=$(git rev-parse --verify HEAD)
out=$(realpath "${1:?Pass an empty output directory}")
[[ -d $out && -z $(ls -A "$out") ]] || { echo 'Expected an empty output directory' >&2; exit 1; }
git merge-base --is-ancestor "$source_commit" "$recipe"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git show "$recipe:rattle/bootstrap/check-host.sh" > "$work/check-host.sh"
bash "$work/check-host.sh"
git archive "$source_commit" | tar -xf - -C "$work"
git archive "$recipe" distribution rattle/bootstrap/{check-host,notices}.sh | tar -xf - -C "$work"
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
