#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
shopt -s nullglob
here=$(realpath "$(dirname "$0")")
source_commit=$(sed -n 's/^source_commit=//p' "$here/build.sh")
[[ $source_commit =~ ^[0-9a-f]{40}$ ]]
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work"/{antt,rattle/bootstrap,rattle/build/notices/{toolchain,rattle/bootstrap},out,unpacked}
cp "$here"/../{LICENSE,NOTICE} "$work"
cd "$work/rattle"
for file in README.md toolchain/COPYRIGHT-library.html rattle/bootstrap/LICENSE-{MUSL,LIBUNWIND}; do
  echo fixture > "build/notices/$file"
done
bazel() { echo 'bazel fixture'; }
rustc() { echo 'rustc fixture'; }
export -f bazel rustc

echo fixture > build/rattle
compiler=$(sha256sum build/rattle | cut -d' ' -f1)
pack() { bash "$here/package.sh" "$work/out" "$source_commit" "$compiler"; }
echo corrupt > build/rattle
if pack > test.log 2>&1; then exit 1; fi
grep -F 'rattle: FAILED' test.log
[[ -z $(ls -A "$work/out") ]]

echo fixture > build/rattle
if pack > test.log 2>&1; then exit 1; fi
grep -F 'check-host.sh' test.log
[[ -z $(ls -A "$work/out") ]]
cp "$here/../rattle/bootstrap/check-host.sh" bootstrap/
pack
archives=("$work/out/bootstrap-${source_commit:0:12}-linux-x86_64-"*.tar.gz)
((${#archives[@]} == 1))
tar -xzf "${archives[0]}" -C "$work/unpacked"
cd "$work/unpacked"
grep -Fx "source=$source_commit" BUILD-INFO
grep -Fx 'platform=linux-x86_64-v3' BUILD-INFO
cmp rattle ../rattle/build/rattle
cmp check-host.sh ../rattle/bootstrap/check-host.sh
test -x check-host.sh
for file in rattle check-host.sh; do
  grep -Fx "$(sha256sum "$file")" BUILD-INFO
done
