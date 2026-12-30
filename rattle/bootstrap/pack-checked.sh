#!/bin/bash
# Copyright 2026 Anthropic PBC
# SPDX-License-Identifier: Apache-2.0
# Modified by Crane Valley to check the full release inventory before packing.

# Checks the logic and the library with build/rattle, and packs the results as build/checked.tar.gz.
# BAZEL_TEST replaces the command "bazel test".

set -euo pipefail
shopt -s nullglob dotglob
cd "$(dirname "$0")/.."

# Every step runs again, and nothing from an earlier build gets in.
rm -f build/checked.tar.gz
bazel clean

crates=(library/*/BUILD.bazel)
((${#crates[@]})) || { echo "error: no library crates" >&2; exit 1; }
crates=("${crates[@]%/*}")
${BAZEL_TEST:-bazel test --//bazel:rattle=//:bootstrapped} --disk_cache= --remote_cache= --define checked=record \
  "${crates[@]/#///}" //tests/programs/cat:cat_test

export LC_ALL=C
work=$(mktemp -d build/pack.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
mkdir "$work/checked"

fail() { echo "error: $1" >&2; exit 1; }

# checked.bzl records only the theorem of each library's test crate.
expected=(bazel/checked_logic bazel/checked_linux_logic)
for crate in "${crates[@]}"; do
  for step in contracts theorem typing tests.theorem; do
    expected+=("$crate/${crate#*/}.$step")
  done
done
for result in "${expected[@]}"; do
  record=bazel-bin/$result.record
  [[ -d $record && ! -L $record ]] || fail "missing $record"
  entries=("$record"/*)
  ((${#entries[@]} == 1)) || fail "expected one entry in $record"
  entry=${entries[0]}
  name=${entry##*/}
  [[ -f $entry && ! -L $entry && $name =~ ^[a-f0-9]{64}\.tar$ ]] || fail "invalid entry in $record"
  [[ ! -e $work/checked/$name ]] || fail "duplicate key in $record"
  tar -tf "$entry" > "$work/members"
  grep -Fxq -e "$result" -e "$result/" "$work/members" || fail "missing $result in $name"
  tar -xOf "$entry" key | cmp -s - <(printf '%s\n' "${name%.tar}") || fail "wrong key in $record"
  cp "$entry" "$work/checked/"
done
find -H bazel-bin -name '*.record' -print0 > "$work/records"
mapfile -d '' -t records < "$work/records"
((${#records[@]} == ${#expected[@]})) || fail "unexpected proof records"

tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --mode=u=rwX,go=rX,a-st -cf - -C "$work" checked |
  gzip -n > "$work/checked.tar.gz"
mv "$work/checked.tar.gz" build/checked.tar.gz
sha256sum build/checked.tar.gz
