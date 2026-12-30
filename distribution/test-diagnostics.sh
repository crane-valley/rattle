#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

# Run in the external consumer after replay.sh, or use off with a local build.
mode=${1:-take}
[[ $mode == take || $mode == off ]]
mkdir diagnostics
cleanup() {
  if (($?)); then
    for log in diagnostics/*.log; do
      [[ ! -f $log ]] || tail -n 30 "$log" >&2
    done
  fi
  rm -rf diagnostics
}
trap cleanup EXIT
mkdir diagnostics/{src,proofs}
cat > diagnostics/BUILD.bazel <<'EOF'
load("@rattle//bazel:rules.bzl", "rattle_binary")
rattle_binary(name = "broken", deps = ["@rattle//library/std"])
EOF
cat > diagnostics/src/main.rt <<'EOF'
#![targets("x86_64-linux")]

#[total]
fn main() -> u8 // "quoted" \ λ
    ensures first { result ≡ 1 }
    ensures second { result ≡ 2 }
{
    0
}
EOF
cat > diagnostics/proofs/Lib.antt <<'EOF'
from RattleGenerated.Prelude use ThisTarget
mod proofs ⦃this_target : ThisTarget⦄ where

pub from Rattle.core.specs.Lemmas.Auto use auto as default_tactic
EOF

mkdir -p diagnostics/project/{src,proofs}
cat > diagnostics/project/BUILD.bazel <<'EOF'
load("@rattle//bazel:rules.bzl", "rattle_library")
rattle_library(name = "project", deps = ["@rattle//library/std"])
EOF
sed 's/fn main/pub fn value/' diagnostics/src/main.rt > diagnostics/project/src/lib.rt
cp diagnostics/proofs/Lib.antt diagnostics/project/proofs/

build() {
  bazel --ignore_all_rc_files build --jobs=1 --disk_cache= --remote_cache= --define=checked="$mode" \
    --@rattle//bazel:rattle=@rattle//:bootstrapped "$@"
}

reject() {
  local log=diagnostics/$1 status=0
  shift
  build "$@" > "$log" 2>&1 || status=$?
  [[ $status == 1 ]] || { cat "$log" >&2; exit 1; }
}

if ../rattle/build/rattle interface --proof-json --crate-name broken --output diagnostics/interface \
  diagnostics/src/main.rt > diagnostics/option.out 2> diagnostics/option.log; then exit 1; fi
test ! -s diagnostics/option.out
grep -F 'only contracts and theorem take `--proof-json`' diagnostics/option.log
test ! -e diagnostics/interface
reject invalid.log --define=proof_diagnostics=unknown //diagnostics:broken
grep -F 'proof_diagnostics has to be text or json' diagnostics/invalid.log
reject text.log //diagnostics:broken
grep -F 'error: `main` has goals' diagnostics/text.log
reject goals.log --define=proof_diagnostics=json //diagnostics:broken
reject library.log --define=proof_diagnostics=json //diagnostics/project
sed -i '/default_tactic/d' diagnostics/proofs/Lib.antt
reject unanswered.log --define=proof_diagnostics=json //diagnostics:broken
cat >> diagnostics/proofs/Lib.antt <<'EOF'
pub missing_proof : ThisTarget → ThisTarget
missing_proof = λ _. no_such_name
EOF
reject antt.log --define=proof_diagnostics=json //diagnostics:broken

python3 -I - <<'PY'
import json
from pathlib import Path


def records(filename):
    lines = (Path("diagnostics") / filename).read_text(encoding="utf-8").split("\n")
    errors = [json.loads(line) for line in lines if line.startswith('{"schema":')]
    if not errors:
        raise ValueError(f"No diagnostics in {filename}")
    for error in errors:
        assert error["schema"] == "rattle.proof.v1"
        assert error["total"] >= len(errors)
        source = error["source"]
        data = Path(source["path"]).read_bytes()
        start = source["byte_start"]
        end = start + source["byte_length"]
        assert 0 <= start <= end <= len(data)
        data[start:end].decode("utf-8")
        prefix = data[:start].decode("utf-8")
        assert source["line"] == 1 + prefix.count("\n")
        assert source["column"] == 1 + len(prefix.split("\n")[-1])
        assert f'--> {source["path"]}:{source["line"]}:{source["column"]}' in error["rendered"]
    return errors


goal, = records("goals.log")
assert goal["code"] == "tactic_failed" and goal["function"] == "main"
assert goal["source"]["path"] == "diagnostics/src/main.rt"
assert goal["source"]["line"] == 4 and goal["source"]["byte_length"] == 0
assert {(g["name"], g["clause"]) for g in goal["goals"]} == {
    ("returns-clause-first", "first"), ("returns-clause-second", "second")
}
assert goal["rendered"].strip() in Path("diagnostics/text.log").read_text(encoding="utf-8")
assert '"quoted" \\ λ' in goal["rendered"]
library, = records("library.log")
assert library["code"] == "tactic_failed" and library["function"] == "value"
assert library["source"]["path"] == "diagnostics/project/src/lib.rt"
assert library["goals"] == goal["goals"]
assert any(error["code"] == "unanswered" and error["function"] == "main"
           and error["goals"] == goal["goals"] for error in records("unanswered.log"))
assert any(error["code"] == "antt_rejected"
           and error["source"]["path"] == "diagnostics/proofs/Lib.antt"
           and error["source"]["line"] == 5
           and error["source"]["column"] == len("missing_proof = λ _. ") + 1
           and error["source"]["byte_length"] == len("no_such_name")
           and error["function"] is None and error["goals"] == []
           for error in records("antt.log"))
PY

cp diagnostics/project/proofs/Lib.antt diagnostics/proofs/
sed -i 's/result ≡ [12]/result ≡ 0/' diagnostics/src/main.rt
build --define=proof_diagnostics=json //diagnostics:broken
cmp bazel-bin/diagnostics/broken bazel-bin/diagnostics/broken.verdict
bazel-bin/diagnostics/broken
