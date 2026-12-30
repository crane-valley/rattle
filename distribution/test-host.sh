#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
probe=$(realpath "$(dirname "$0")/../rattle/bootstrap/check-host.sh")
bash "$probe"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export REAL_GCC
REAL_GCC=$(command -v gcc)
mkdir "$work/tmp" "$work/empty"
ln -s "$(command -v uname)" "$work/empty/uname"
if PATH="$work/empty" "$BASH" "$probe" > "$work/log" 2>&1; then exit 1; fi
grep -F 'needs GCC 12 or newer' "$work/log"
export PATH="$work:$PATH" TMPDIR="$work/tmp"
cat > "$work/gcc" <<'EOF'
#!/usr/bin/env bash
set -eu
[[ "$1 $2" == '-m64 -march=x86-64' ]]
exec "$REAL_GCC" '-D__builtin_cpu_supports(feature)=0' "$@"
EOF
chmod +x "$work/gcc"
if bash "$probe" > "$work/log" 2>&1; then exit 1; fi
grep -F 'requires x86-64-v3 CPU and OS support' "$work/log"
cat > "$work/gcc" <<'EOF'
#!/usr/bin/env bash
set -eu
"$REAL_GCC" "$@"
chmod a-x "$6"
EOF
if bash "$probe" > "$work/log" 2>&1; then exit 1; fi
grep -F 'Cannot run the Rattle CPU probe (status 126)' "$work/log"
printf '#!/bin/sh\nexit 1\n' > "$work/gcc"
if bash "$probe" > "$work/log" 2>&1; then exit 1; fi
grep -F 'Cannot build the Rattle host probe' "$work/log"
printf '#!/bin/sh\necho Linux aarch64\n' > "$work/uname"
chmod +x "$work/uname"
if bash "$probe" > "$work/log" 2>&1; then exit 1; fi
grep -F 'requires x86-64 Linux' "$work/log"
test -z "$(ls -A "$TMPDIR")"
