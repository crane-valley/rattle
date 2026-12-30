#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
shopt -s nullglob

# Run in a fresh consumer workspace, with the release source at ../rattle.
mkdir ../rattle/build/checked
tar -xzf ../rattle/build/checked.tar.gz -C ../rattle/build
cp ../rattle/.bazelversion .
cat > MODULE.bazel <<'EOF'
module(name = "release_consumer")
bazel_dep(name = "rattle")
local_path_override(module_name = "rattle", path = "../rattle")
EOF
libraries=(../rattle/library/*/BUILD.bazel)
libraries=("${libraries[@]%/*}")
((${#libraries[@]}))
bazel --ignore_all_rc_files build --jobs=1 --disk_cache= --remote_cache= --define=checked=take \
  --@rattle//bazel:rattle=@rattle//:bootstrapped \
  "${libraries[@]/#..\/rattle\//@rattle//}" @rattle//tests/programs/cat:cat
programs=(bazel-bin/external/*/tests/programs/cat/cat)
((${#programs[@]} == 1))
program=${programs[0]}
cmp "$program" "$program.verdict"
printf 'Rattle release\0test\n' > input
"$program" < input > output
cmp input output
