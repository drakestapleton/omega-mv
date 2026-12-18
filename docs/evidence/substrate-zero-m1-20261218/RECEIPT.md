# Milestone 1 Receipt: Seed Authorship Erasure (`seed/substrate/m1_authorship/`)

- **Date:** `2026-12-18`
- **Repository:** `omega-mv` (base commit `27b2f27b517d80b0c8c585dcebbaed5d46c02579`)
- **Milestone Scope:** `Effect: 16.7% (1 of 6)` across the Six-Shield Substrate-Zero roadmap (`M1` complete; `M2` through `M6` pending).
- **Execution Verdict:**
  - `HOST_VERIFIED` on DGX Spark Grace Linux AArch64 (`seed/out/omc` `sha256=409f58b7b6b4c7b4958996f0293cca60c40a22735b518b4646c8b9e1a3323e77`)
  - `HOST_VERIFIED` on Apple M2 macOS ARM64 (`seed/out/omc-macos`)
  - `EMULATED` on `x86-64` Linux ELF (`target x86linux` under `/usr/bin/qemu-x86_64`)
  - Physical bare-metal non-Arm (`x86-64`, `RV64I`, FPGA): `BLOCKED_HARDWARE` (`UNTESTED` `z=0` in `OM4D02`)
  - GPU hardware touches: `NOT_RUN` (`hw_writes=0`)

## 1. Zero-Axiom Evidentia `OMEV02` Formal Proof Verification

- **Source:** `seed/substrate/m1_authorship/seed0_equiv.evp`
- **Binary Proof Slab:** `seed/substrate/m1_authorship/seed0_equiv.omev2`
- **Cross-Host Slab SHA-256 (identical on Spark Linux AArch64 & MacBook ARM64):** `752b73fe79e4136461088e25204c2bfa022a2ffc4991a5e931cd0bbd52e2849b`
- **Reviewed Merkle Root:** `5d08d81390b130d74dfc7ba8ad61a299f11d77b06a1d833cd20f15c815c46a46`
- **Payload SHA-256:** `c1b33e313bca2c700f4fba4a062a409153573330f5cd94cb09c3698e6bc68a2c`
- **Kernel Verdict (`evidentia_kernel_v2 --verify-v2 ... --no-axioms --require-root ...`):**
  `OMEV02_KERNEL_V2_PASS profile=1 decls=83 slab_merkle_root=5d08d81390b130d74dfc7ba8ad61a299f11d77b06a1d833cd20f15c815c46a46 axiom_mask=0 declared_axioms=NONE`

Proved goal digests (`evidentia_store goals`):
- `Seed0.stepEquiv`: `fd349fb80dc3102e1e64fce4ff11ebf2d0791ab8f83b90ac0020b0d468bee948`
- `Seed0.commentShield`: `12b1c77f5c1c1702a8e0376990bcae8654ecc464f024b9d8c9c44b783fb75376`
- `Seed0.hexCaseInsensitive`: `c039db6d1ab2ee2c48422015d0aab3825ce7d45831c5cec94294c93e4999d068`
- `Seed0.eofEquiv`: `3e2e5b4641ff1f7c0ce5b90493b1ca4deef4cb0ca602155360e8f8c4ee6957d7`
- `Seed0.quadDoubleEqMul16`: `91dd4bfe5cb57766e90626fcb8851c9ef2328b5c850e169fdca14b32040a40f6`

## 2. Static Hazard Audit (`omega-inspector scan --strict --json`)

- `seed/substrate/m1_authorship/seed0_formal_verify.om`: `rc=0`, `verdict=CLEAN`, `functions=51`, `max_regs=15`, `reg_over=0`, `param_over6=0`, `decl_after_fn=0`, `nested_new=0`, `long_ident=0`, `eager_bounds=0`, `unbounded_while=0`, `call_cycles=0`, `zeon_retry_trap=0`.
- `seed/substrate/m1_authorship/gate_m1_authorship.om`: `rc=0`, `verdict=CLEAN`, `functions=27`, `max_regs=14`, `reg_over=0`, `param_over6=0`, `decl_after_fn=0`, `nested_new=0`, `long_ident=0`, `eager_bounds=0`, `unbounded_while=0`, `call_cycles=0`, `zeon_retry_trap=0`.

## 3. Clean-Room Table-DFA `seedE0` & `8,212`-Transition Bisimulation Results

- `seed/rung0/seed0.bin` (`408` bytes, `72` instructions): `sha256=aca00cf3677236809f0f223437398c6bb429e4c65f13d58762bcf96d13799474`, `4,106 / 4,106` transitions `PASS`.
- `seed/substrate/m1_authorship/seedE0.bin` (`608` bytes, `58` instructions, `W^X` `p_flags=5`, `256`-byte direct token LUT + `UBFM`): `sha256=b1d8289ffe095c92fad3f2a522dc7ab0f6a798bb551bc7fe59b6d0764cfae066`, `4,106 / 4,106` transitions `PASS`, register-erased 3-gram overlap vs `seed0.bin` = `33% <= 35%`.
- Live physical DGX Spark cold bootstrap from `seedE0.bin`:
  - `seedE0.bin < seedE0.hex` -> `b1d8289ffe095c92fad3f2a522dc7ab0f6a798bb551bc7fe59b6d0764cfae066` (`608` bytes, exact self-reproduction)
  - `seedE0.bin < seed/rung1/hex1.hex` -> `920e1756aec399c7c74f5cedd1676abb91b844ea75448e14aa50dcb0bbc7ba5d` (`776` bytes, exact `hex1.bin`)
  - `e0_hex1.bin < seed/rung2/asm2.hex1` -> `6988abe072fac3cdef2240d5ad13a3ecd8fb576fa09112d344b9e7c2315969c4` (`2,464` bytes, exact `asm2.bin`)
  - `e0_asm2.bin < (table.s2 + table3.s2 + table4.s2 + om4.s)` -> exact byte-for-byte match with `seed/rung4/om4.bin`
- Master Gate Output (DGX Spark):
  `GATE_M1_AUTHORSHIP PASS checks=5 neg_controls=6 omev2_axioms=0 om4d_verified=1 x86_verified=1`

## 4. Adversarial Negative Controls (All Refuted Fail-Closed)

| Control | Perturbation | Observed Failure / Exit |
| :--- | :--- | :--- |
| `NC1` | Mutate `seed0` word `[33]` (`cmp w1, #6` -> `#7`, secret `'G'=16` hex Trojan) | Caught by 4,106-transition bisimulation (`code=51`) |
| `NC2` | Mutate `seed0` word `[18]` (`cmp w0, #10` -> `#127` covert comment trigger) | Caught by `commentShield` bisimulation (`code=52`) |
| `NC3` | Register-renamed (`x9 -> x10`) + ELF-padded clone of `seed0.bin` | Refused by register-erased 3-gram anti-clone gate (`code=41`) |
| `NC4` | 1-bit flip at offset `160` of `seed0_equiv.omev2` | Rejected by `evidentia_kernel_v2 --no-axioms` (`rc=74`) |
| `NC5` | False theorem `.evp` (`EofOut.exit0 == EofOut.exit1`) | Rejected fail-closed before admission (`rc != 0`) |
| `NC6` | Mind4D `OM4D02` shard promoting `INFERRED` node to `z_evid=3` | Rejected by `om4d ingest2` epistemic non-promotion gate (`rc=73`) |
| `CLI wrong` | Invert `NC1`/`NC4` expectations via `wrong` argument | Fails closed (`rc=15` on `seed0_formal_verify`, `rc=25` on `gate_m1_authorship`) |

## 5. Mind4D `OM4D02` Shard Audit (`seed/substrate/shards/substrate_m1_m6.tsv`)

- `STATS nodes=8 edges=6 hyperedges=1 version=2 str_bytes=2821 lightcone_c=8192 causal_edges=4 tension_edges=2 nz_c2=0 nz_c3=0 nz_c4=0 hdr_crc=b4a2eec2 pay_crc=97b6cf02 parity_fnv=f9f611b64ff20354`
- `EPISTEMIC FORMALLY_PROVED=1 MEASURED=4 INFERRED=0 HYPOTHESIZED=0 CONTRADICTED=2 UNTESTED=1`
