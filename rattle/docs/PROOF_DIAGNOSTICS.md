# Proof diagnostics

Pass `--proof-json` to `rattle contracts` or `rattle theorem`, or
`--define=proof_diagnostics=json` to Bazel. The Bazel setting applies to
project proofs and leaves the recorded standard library actions unchanged.
The default and `--define=proof_diagnostics=text` use the usual text format.

Each reported prover error produces one UTF-8 JSON object on its own line
on stderr. Failure still gives a nonzero exit status. Argument, I/O and
front-end errors, as well as Bazel messages, can still be plain text.
Consumers should check the exit status and match fields of a single
record with the expected schema. Missing, malformed or truncated output
cannot establish the cause of a failed build.

| Field | Meaning |
| --- | --- |
| `schema` | `rattle.proof.v1` |
| `code` | Error category. These include `tactic_failed`, `unanswered`, `antt_rejected`, `antt_undefined` and `antt_error`. |
| `source` | Object with the input `path`, one-based `line` and character `column`, zero-based `byte_start` and `byte_length` in UTF-8. A length of zero marks a point, for example the start of a function after its attributes. Expansions point to the enclosing source. Null if unavailable. |
| `function` | The function with unanswered or failed goals, or null. |
| `goals` | Open goals, each with its generated `name` and the suffix after the last `-clause-` as `clause`, or null for a goal without that suffix. For `tactic_failed` these are the goals whose answers AnTT refused, including answers that the generator supplied. An empty array means no individual goals are available. |
| `total` | Prover errors in this invocation, including those over the print limit. |
| `rendered` | Human-readable diagnostic with source context. Its wording can change. |

New codes and fields may be added. Use the full goal name when a generator
disambiguates repeated goals. An AnTT rejection can have several source
locations in separate records. Match the location that explains the failure.
