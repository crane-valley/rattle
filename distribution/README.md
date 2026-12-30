# Crane Valley Linux toolchain

This fork packages the unmodified compiler, logic and libraries from
`3237c1496bb7566637d2bacf51c67d8c984d4e56`. The release build extracts that exact
source revision on Linux. The packaging scripts, proof archive checks,
consumer test and notice collector come from the reviewed fork commit.
The collector keeps the AnTT lockfile
so a yanked dependency retains its exact version. Windows path changes in
the fork do not change the sources used by the pinned compiler or its proofs.

## Build on a trusted Linux host

Use the [upstream prerequisites](../rattle/README.md#building-from-source)
with x86-64-v3, about 32 GiB RAM, the pinned Rust nightly and musl target,
Bazel 9.3.1, and a fresh Linux filesystem. Use a clean clone at the reviewed
protected main commit. Never run contributor code on the release host.
The bootstrap runs outside hosted CI. No runner is registered on the host.
Run `bash rattle/bootstrap/check-host.sh` on every new host before using
the compiler or a checked executable. The script compiles a baseline probe
with [GCC 12 or newer](https://gcc.gnu.org/onlinedocs/gcc-12.1.0/gcc/x86-Built-in-Functions.html).
The probe needs 64-bit Linux compiler support and an executable temporary
directory. If necessary, point `TMPDIR` at an executable filesystem.
It checks OS and CPU support for x86-64-v3. The other
[model assumptions](../rattle/docs/THREAT_MODEL.md) still apply.
Run `bash distribution/test-host.sh` to exercise the probe and its failure paths.

```bash
out=$(mktemp -d)
bash distribution/build.sh "$out"
```

For the same compiler revision, an optional absolute second argument naming
the bootstrap build directory reuses the two final stages. Both must match
the pinned executable. A compiler upgrade requires a new clean bootstrap,
review of the input commits, binary digest, licenses and release names.

The offline step packages only the compiler and notices. Inspect the contents
and compare its digest to the workflow pin before publishing the immutable
bootstrap prerelease at the reviewed commit. Retain all notices in both assets.

Dispatch Distribution on protected main. The default dry run builds the same
bundle without publishing. The packer requires both logic records and the
contracts, theorem, typing and test theorem of every library. Each record
must contain its named output and its own key. An external Bazel module
then unpacks the archive, builds all libraries and the stream-copy example with `checked=take`,
compares the executable with its verdict and checks binary input and output.
Run `bash distribution/test-checked.sh` on Linux to test the inventory
checks with small synthetic records, without a compiler or Bazel.

For a compiler built from the fork with JSON diagnostics, run
`bash /path/to/distribution/test-diagnostics.sh` from the replay workspace
afterwards. It uses Python 3 to compare the default text and the structured
errors of a deliberately failing consumer. The older 3237c1496bb7 release
predates this feature.

With publication selected, a separate job releases
only the artifact made in that run, after verifying its digest and the main
commit. No pull request or build job receives release write access. Every new
distribution needs a distinct tag and reviewed pins.

## Trust boundary

The bootstrap checks repeated compilation for equality. It does not prove
the compiler. The release attestation binds the tag, commit and asset digest.
It does not attest to local build execution. Consumers must pin the release
and its digests, and trust its producer when using `--define checked=take`.
This mode trusts the recorded logic and library steps. Check program proofs
and verdicts afresh, and rebuild without these records for independent audits.
See the [upstream threat model](../rattle/docs/THREAT_MODEL.md).
