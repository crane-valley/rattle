#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

if [[ $(uname -sm) != 'Linux x86_64' ]]; then
  echo 'Rattle requires x86-64 Linux.' >&2
  exit 1
fi

if ! command -v gcc >/dev/null; then
  echo 'Rattle needs GCC 12 or newer to check this host.' >&2
  exit 1
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# Run the probe itself at the baseline ISA, including on an unsupported host.
if ! gcc -m64 -march=x86-64 -x c -o "$work/probe" - <<'EOF'
int main(void) {
    return __builtin_cpu_supports("x86-64-v3") ? 0 : 1;
}
EOF
then
  echo 'Cannot build the Rattle host probe. Check the compiler output, 64-bit Linux support and the x86-64-v3 builtin (GCC 12 or newer).' >&2
  exit 1
fi

status=0
"$work/probe" || status=$?
if ((status == 1)); then
  echo 'Rattle requires x86-64-v3 CPU and OS support. Check the host and VM features.' >&2
  exit 1
elif ((status)); then
  echo "Cannot run the Rattle CPU probe (status $status). Check the runtime and executable temporary directory." >&2
  exit 1
fi
