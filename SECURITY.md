# Security policy

## Reporting a vulnerability

Report privately. Do not open a public issue, pull request or discussion about it.

Use GitHub private vulnerability reporting. Open this repository's Security tab and choose
"Report a vulnerability":

https://github.com/aien-dev/omega-mv/security/advisories/new

That creates a private advisory that only the maintainers can see.

Include the commit or release you tested, the component (path), steps to reproduce, and what an
attacker gains. A reproducer (a source file, a byte string, a recorded TLS flight) is the most
useful thing you can send. If the report involves a secret, say where it was exposed and do not
include the secret itself. Do not post proof-of-concept payloads publicly.

## Handling

This project has one maintainer and publishes no response-time commitment. Reports are handled
privately and disclosed in coordination with the reporter, with credit unless you ask otherwise,
once the fix is on the default branch.

## Scope

This repository holds the Omega language, its seeded compiler and the Omega GPU engine the AIEN
engine pins in aien-dev/aien-sovereign-core-mv `omega.lock`.

In scope:

- The seed chain and the seeded compiler: `seed/rung0` to `seed/rung4`, `seed/omc/omc.om`,
  the committed `seed/out/omc` and its sha256, and miscompilation that breaks a guarantee the
  language documents (bounds checks, contracts, loop termination).
- Seeded libraries that parse untrusted input (`seed/json`, `seed/net`, `seed/wasm`), and the
  TLS 1.3 client in `om/tls/` with `seed/net/https.om`: memory safety, certificate validation
  bypass, handshake state confusion, key or plaintext disclosure, crashes or hangs on network
  input.
- Pure seeded `.om` runtime, core, GPU, and Sovereign Intelligence modules (`src/`, `gpu/`, `om/`, `core/`, `protocol/`, `aienux/`).
- `om/` units and the generated `src/omega_om_units.*` binding.
- Receipt integrity: content addressing, dirty-tree refusal, and the `evidence/` additions-only
  rule.
- `.github/workflows/`, `tests/gates/run.sh` and `.aien/` (trust anchor `.aien/verify.pub`).

Out of scope: the NVIDIA driver; the Spark test judge (`aien-test`, report to
aien-dev/aien-sovereign-core-mv); the pinned sibling repositories named in `physics.lock`,
`argus.lock` and `aienos.lock`; findings that require editing existing files under `evidence/`,
which are historical records.

## Supported versions

Only the default branch `main`. There is no release, and an Alpha plan or an open pull request is
not a qualified release (README). Fixes land on the default branch only.

## Status

Active production systems language and multi-platform compute toolchain in pure seeded `.om` (native compilers verified across AArch64 Linux, Apple Silicon macOS, and x86-64 Linux; legacy first-party C and archived Rust prototypes retired). The TLS 1.3 client has been tested against public test vectors and live edge deployments; it has not had a third-party audit and is not NIST-validated. There is no third-party certification and no bug bounty.
