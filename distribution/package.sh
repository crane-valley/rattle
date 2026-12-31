#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
export LC_ALL=C
out=$1 source_commit=$2 compiler=$3
[[ $source_commit =~ ^[0-9a-f]{40}$ ]] || { echo 'Expected a full source commit' >&2; exit 1; }
archive=bootstrap-${source_commit:0:12}-linux-x86_64-1.tar.gz
cd build
echo "$compiler  rattle" | sha256sum -c -
for item in rattle notices/README.md notices/toolchain/COPYRIGHT-library.html \
  notices/rattle/bootstrap/LICENSE-MUSL notices/rattle/bootstrap/LICENSE-LIBUNWIND; do
  test -s "$item"
done
[[ -z $(find notices ! -type d ! -type f -print -quit) ]]
cp ../../LICENSE ../../NOTICE .
install -m755 ../bootstrap/check-host.sh check-host.sh
{
  echo "source=$source_commit"
  echo "platform=linux-x86_64-v3"
  echo "bootstrap=stage4-stage5-identical"
  echo "rustc=$(cd ../../antt && rustc --version)"
  echo "bazel=$(bazel --version)"
  sha256sum rattle check-host.sh
} > BUILD-INFO
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --mode=u=rwX,go=rX,a-st \
  --hard-dereference -cf - LICENSE NOTICE BUILD-INFO rattle check-host.sh notices |
  gzip -n > "$out/$archive"
cd "$out"
sha256sum "$archive"
