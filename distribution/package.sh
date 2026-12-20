#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
export LC_ALL=C
out=$1 source_commit=$2 compiler=$3
cd build
echo "$compiler  rattle" | sha256sum -c -
for item in rattle notices/README.md notices/toolchain/COPYRIGHT-library.html \
  notices/rattle/bootstrap/LICENSE-MUSL notices/rattle/bootstrap/LICENSE-LIBUNWIND; do
  test -s "$item"
done
[[ -z $(find notices ! -type d ! -type f -print -quit) ]]
cp ../../LICENSE ../../NOTICE .
{
  echo "source=$source_commit"
  echo "platform=linux-x86_64-avx2"
  echo "bootstrap=stage4-stage5-identical"
  echo "rustc=$(cd ../../antt && rustc --version)"
  echo "bazel=$(bazel --version)"
  sha256sum rattle
} > BUILD-INFO
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --mode=u=rwX,go=rX,a-st \
  --hard-dereference -cf - LICENSE NOTICE BUILD-INFO rattle notices |
  gzip -n > "$out/bootstrap-3237c1496bb7-linux-x86_64-1.tar.gz"
cd "$out"
sha256sum bootstrap-3237c1496bb7-linux-x86_64-1.tar.gz
