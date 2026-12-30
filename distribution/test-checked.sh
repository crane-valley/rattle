#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
root=$(cd "$(dirname "$0")/../rattle" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
mkdir -p build bootstrap library/core bazel-bin/{bazel,library/core}
cp "$root/bootstrap/pack-checked.sh" bootstrap/
touch library/core/BUILD.bazel
echo compiler > compiler
echo source > source
echo source > inputs

# Supply actual checked.sh records and stand in for the two Bazel calls.
bazel() { [[ $1 == clean ]]; }
export -f bazel
export BAZEL_TEST=true
record() {
  local result=bazel-bin/$1
  echo "$result" > outputs
  bash "$root/bazel/checked.sh" record bazel-bin '' compiler inputs outputs \
    'case $1 in */bazel/*) mkdir "$1"; echo data > "$1/file";; *) echo data > "$1";; esac' \
    "$result.record" "$result"
}
reject() {
  if bash bootstrap/pack-checked.sh > log 2>&1; then
    echo "accepted invalid records, expected $1" >&2
    exit 1
  fi
  grep -F "$1" log || { cat log >&2; exit 1; }
  test ! -e build/checked.tar.gz
}

results=(bazel/checked_logic bazel/checked_linux_logic library/core/core.{contracts,theorem,typing,tests.theorem})
for result in "${results[@]}"; do record "$result"; done
bash bootstrap/pack-checked.sh
tar -xzf build/checked.tar.gz
entries=(checked/*.tar)
((${#entries[@]} == ${#results[@]}))
for result in "${results[@]}"; do
  dest=consumer/external/rattle+/$result
  mkdir -p "$(dirname "$dest")"
  echo "$dest" > outputs
  bash "$root/bazel/checked.sh" take consumer rattle+ compiler inputs outputs false checked "$dest"
  diff -r "bazel-bin/$result" "$dest"
  if bash "$root/bazel/checked.sh" take consumer rattle+ compiler inputs outputs true absent "$dest" 2> log; then
    echo "accepted a cache miss for $result" >&2
    exit 1
  fi
  grep -Fq "has no $result " log
  mv "bazel-bin/$result.record" omitted
  reject "missing bazel-bin/$result.record"
  mv omitted "bazel-bin/$result.record"
done

core=bazel-bin/library/core/core
mv library/core/BUILD.bazel unused
reject 'no library crates'
mv unused library/core/BUILD.bazel
mkdir bazel-bin/.extra.record
reject 'unexpected proof records'
rmdir bazel-bin/.extra.record
mv "$core.theorem.record" saved
mkdir "$core.theorem.record"
reject 'expected one entry'
touch "$core.theorem.record/.hidden"
reject 'invalid entry'
mv "$core.theorem.record/.hidden" hidden
ln -s "$PWD"/saved/*.tar "$core.theorem.record/"
reject 'invalid entry'
mv "$core.theorem.record" linked
mkdir "$core.theorem.record"
cp "$core.contracts.record/"*.tar "$core.theorem.record/"
reject 'duplicate key'
cp saved/*.tar "$core.theorem.record/"
reject 'expected one entry'
mv "$core.theorem.record" extra
mv saved "$core.theorem.record"
cp "$core.theorem.record/"*.tar original
cp "$core.typing.record/"*.tar "$core.theorem.record/"*.tar
reject 'missing library/core/core.theorem'
mv "$core.theorem.record" wrong
mkdir "$core.theorem.record"
mv original "$core.theorem.record/$(printf '%064d' 0).tar"
reject 'wrong key'
