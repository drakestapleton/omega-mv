# Omega stack for agents and authors

Use this guide when starting work, passing it to another agent, or preparing a paper. Read [Core Beliefs](../rules/CORE_BELIEFS.md) and the owning repository's gates at the revision you will use. The [standing rules](../rules/rules.txt) carry the same decisions into generated agent files. An old template, example, installed tool or prior deposit cannot set the current workflow.

| Work | Start here | Evidence to keep |
| --- | --- | --- |
| Review terms, handle uploads or design a product that stores personal data | [We the Users](../skills/we-the-users/SKILL.md) | Applicable policy links, consent scope and export or deletion checks using synthetic data. Keep personal records out of receipts. |
| Implement or calculate | Seeded Omega, [writing-omega](../skills/writing-omega/SKILL.md), [omega-encoding](../skills/omega-encoding/SKILL.md), [native math](../skills/omega-native-math/SKILL.md) | Assembled source, compiler verified against live canonical `omega-mv` `main:si/release/CURRENT.tsv`, target, inputs, units, precision, strict Inspector scan, output, exit status and a failing control |
| Prove a claim | `omega-evidentia`, `src/evidentia_kernel_v2.om` | Exact OMEV02 bytes, theorem and dependencies, assumptions and actual axiom use, independent replay and rejected controls |
| Build a GPU kernel | `omega-mv/gpu/tile/`, [GPU guide](../skills/omega-gpu-om/SKILL.md) | Recipe, target, emitted bytes, certificate checks, oracle comparison and separate hardware receipt |
| Change a capability | Omega Immortal (`omega-immortal`) | Frozen parent, candidate, protected cases, refusal or promotion record and verified rollback |
| Physical optimization or self-optimization | `omega-mv/core/physis/`, [omega-physis](../skills/omega-physis/SKILL.md) | 7-base/affine units, orthogonal `(W4_passive, W4_active)` Witness, 32B `SEMANTIC_ID` + `OMEV02` root, `N_breakeven` / `DO_NOT_OPTIMIZE`, out-of-process `OMPS01` breaker verdict, `hw_writes=0` |
| Prepare a paper | [Principia](../skills/omega-principia-collider/SKILL.md) | Claim-to-proof mapping, native replay package, witness, controls, reviewed article and release authority |

For signups or transfers, review terms and minimize disclosure before acting. Offer a portable copy and confirm its destination. A publication approval does not cover other people's private data.

## Active compiler

The Harness is **compiler-version-independent** (Drake standing rule, 2026-12-24). Never freeze a compiler version, commit SHA, or keyword table inside the Harness as an authority, and never copy a compiler hash from a guide into a configuration. Always resolve the latest live PIN directly from canonical `omega-mv` `main`:

1. Read live canonical release metadata from `omega-mv` `main`:
   - Local Spark: `git --git-dir="$HOME/git/omega-mv.git" show main:si/release/CURRENT.tsv` and `main:seed/out/omc.sha256`.
   - Remote/other hosts: `si/release/CURRENT.tsv` on `https://interplane.io/drakestapleton/omega-mv` (`main`).
2. Compare your active `omc` binary (`seed/out/omc` or `~/.local/bin/omc`) and `omega` MCP `compiler_sha256` against the live `CURRENT.tsv` digest (`omc_a64_sha256`, `omc_macos_sha256`, or `omc_x86_sha256`).
   - If `PREFIX/current/omega-mcp` or `~/.local/bin/omc` lags behind `CURRENT.tsv`, do not use a stale compiler or block on a frozen harness `PIN`: invoke the verified canonical `seed/out/omc` from `omega-mv` `main` directly and report the MCP/CLI lag once.
3. Read live language additions, error codes, and drop-in prompts directly from canonical `omega-mv` `main` (`docs/one_layer/OMEGESE.md`, `si/harness/prompts/OMEGA-SYSTEM-PROMPT.md`, `docs/releases/<release_tag>.md`, `seed/omc/omc.om`).
4. Retain the exact `CURRENT.tsv` `release_version`, `omega-mv` commit, compiler SHA-256, target, command, source/artifact hashes, inputs, outputs, and statuses in the receipt. Record the Mac-native and x86-64 compilers separately. Keep old releases only for replaying their original historical receipts.

## Evidentia is the proof checker

Write new proofs for native replay using **OM-3** (`seed/ng/om3/om3c.om`, `OM3C01`), **OM-4** (`seed/ng/om4/cap_check.om`, `cap_exec.om`, `.om4cap`, `128 B` `OM4C01`, and a fail-closed pure-`OM-2` SHA-256 binder), and **Evidentia OMEV02** (`evidentia_kernel_v2 --no-axioms`). Do not create a new Lean kernel, generate a parallel Lean proof, or attach Lean to a new release. This includes external-facing papers. Retain old source, receipts and mandatory replay checks. Label imported evidence with its origin. An imported theorem that replays successfully establishes only the statement and assumptions actually checked.

Start in `omega-evidentia`. Read `docs/NATIVE.md` and match the compiler against the recorded pin. Write the statement and proof in a native `.evp` file. These commands exercise the included example on Linux AArch64 with a verified compiler at the indicated path.

```sh
make prove OMC="$HOME/.local/bin/omc" SOURCE=specs/native/core.evp
make check-native OMC="$HOME/.local/bin/omc"
```

On Apple Silicon the corresponding targets are `prove-macos` and `check-native-macos`. For your own claim, replace the example path with your source. Keep the source and the printed `proof.omev2` artifact together. Start without `BASE` for a fresh graph and zero axiom permissions. For a required base, record its digest, dependency closure and explicit axiom policy. The store can emit `OMEV02_ENCODED_UNCHECKED` for an invalid term. Only the kernel can admit it.

1. Write down the claim and its connection to the executable. Identify the input domain, assumptions, root declaration and dependency closure. Reject missing dependencies, unexpected axioms and mismatched digests.
2. For an axiom-free claim with the verified checker on PATH run `evidentia_kernel_v2 --verify-v2 claim.omev2 --no-axioms`. Keep the checker and file hashes, command, output and status. Independently replay the same bytes. The [native math pilot](../skills/omega-native-math/SKILL.md#native-replay) checks installation.
3. Require rejection of a tampered copy. Also test a false statement or weakened premise. A corrupt file tests integrity alone. Compile and exercise the real program separately.
4. If the native path lacks an operation or cannot encode the theorem, name the gap and leave the claim open. Preserve all required gates. Extend the native path before claiming coverage. Report unexecuted checks as `NOT_RUN`.

## Tile owns GPU kernel generation

Start with `gpu/tile/README.md` and `tilec.om` in `omega-mv`. Check the recipe in `ir.om`, scheduling in `synth.om`, and resource limits in `budget.om`. Select the actual backend. For example, GB10 uses `emit_sm121.om`. Compare against `oracle.om`, run the applicable `gate.om` controls and retain certificate failures. Extend a missing recipe in Tile before creating another generator.

Separate host emission, physical microkernel execution and full-workload results. Join the shared queue and follow [GB10 admission](../skills/nvidia-gb10/SKILL.md) before opening the device. Record the exact hardware, driver, inputs, kernel hashes and fault telemetry. Never transfer a result between chips or promote a host check to a silicon measurement.

## Omega Immortal owns capability history

Read the `omega-immortal` README and the applicable stage receipt. Identify the capability contract (`OMUM01`), interference record (`OMIA01`), pattern evidence (`OMPT01`) and promotion chain (`OMGN01`) as applicable. Preserve the immutable parent and original checkpoints. Work on a separate candidate. Compare against the same protected cases, retain sealed results and refusals, and demonstrate rollback. A lost protected case blocks promotion even when the aggregate improves. Immortal's frozen kernel and lineage checks have their own scope. They cannot certify a paper or a GPU run.

## Omega Physis owns physical optimization and self-optimization

Route physical modeling, dimensional unit algebra, orthogonal `(W4_passive, W4_active)` Witness accounting, bidirectional/counterfactual control, observer-directed physical dead-work elimination, and governed solver self-optimization through `omega-mv/core/physis/` (`core/physis/self/` for M13--M16) and the [omega-physis](../skills/omega-physis/SKILL.md) skill. Keep device and plant constants strictly in domain adapters (never in `core/physis/`), preserve frozen `watt_cbf.om` and `phys_solver.om`, require full 32-byte `SEMANTIC_ID` + `OMEV02` proof roots, refuse unprofitable specialization below `N_breakeven` (`DO_NOT_OPTIMIZE`), and enforce out-of-process `OMPS01` breaker verification (`hw_writes=0` on host CPU gates).

## Before a discovery enters a queue

Check for an existing discovery, DOI, version or interrupted upload, and run an external literature novelty check before framing any identity as new mathematics. Preserve the claim, repository revision, reproduction command and evidence locally. Check what consumes a `NEW` row before posting it. Recording a discovery and approving a live deposit are separate decisions.

**Discovery and publishing.** Keep previews and incomplete requests off the board. [Discovery fulfillment](../om/discovery/discovery_fulfill.om) requires a claim-specific source and its independently reviewed root. Include `evp=/absolute/path/Claim.evp proof_root=<64 lowercase hex digits>` in the payload. Use the replay's `slab_merkle_root`. A dry run, a missing pair of fields or a legacy proof key stops before artifact generation. Gate 6 encodes the supplied source and replays it with `--no-axioms --require-root`. A matching root identifies the certificate. Review the claim and code correspondence separately.

For an offline bundle check in Principia, place the matching `.omev2` beside the source and run `sh publish_bundle.sh --dry-run --zenodo-only <stem> proofs/Claim.evp`. It rebuilds the certificate in temporary storage, compares bytes, replays independently and includes both files in the manifest. Hold incompatible jobs. Never substitute a placeholder or requeue to bypass a hold.

For an authorized native release, verify the claim-specific proofs, run all project checks and inspect the rendered article. A valid OMSC01 capsule establishes witness integrity. It cannot prove an unrelated scientific conclusion. Verify the downloaded proof and replication archive, DOI and library links separately. Record what actually shipped.

## Check a fresh session

Compare the installed guidance with the landed Harness revision. Check the active overrides and skill links as well as the generated files. A fresh agent should route a paper to Evidentia, a GB10 operation to Tile and a capability revision to Immortal. Challenge it with a Lean-only publisher and a protected-case regression. Both must stop the affected action and preserve evidence.
