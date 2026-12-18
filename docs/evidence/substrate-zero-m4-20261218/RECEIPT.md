# Substrate-Zero Milestone 4 (M4) Receipt — Moving-Target Diversification & Multi-ISA `OLS1` Lockstep

- **Date:** 2026-12-18
- **Status:** `PASS` (`Effect: 66.7%`, 4 of 6 milestones complete)
- **Hardware Scope:** `HOST_VERIFIED` (DGX Spark Grace AArch64 Linux native `execpure`, `CPU_ONLY`, `hw_writes=0`); `EMULATED` (`qemu-x86_64` cross-ISA `OLS1` lockstep).
- **Compiler Pin:** `seed/out/omc` (`409f58b7b6b4c7b4958996f0293cca60c40a22735b518b4646c8b9e1a3323e77`)
- **Zero Scaffolding:** 100% Pure Seeded Omega (`.om`) (zero C, zero `gcc`, zero Python/shell in gate).

## Verification Summary

| Check | Exact Result | Scope |
| :--- | :--- | :--- |
| `omega-inspector scan --strict --json` | `mtd_lockstep.om` `CLEAN rc=0 max_regs=11 reg_warn=0 eager_bounds=0`; `gate_m4_mtd.om` `CLEAN rc=0 max_regs=14` | `HOST_VERIFIED` |
| `gate_m4_mtd` 2x build + positive run | `GATE_M4_2X_IDENTICAL=1` (`b4a4eb8b775f4bbb3332e0985d5b58f17313b8cd16cc8d672afb838d0ad1ad30`), `GATE_M4_MTD PASS checks=6 variants=3 neg_controls=5 execpure=1 x86_lockstep=1 om4d_verified=1` | `HOST_VERIFIED` + `EMULATED` (`x86-64`) |
| `gate_m4_mtd` negative control (`wrong`) | `WRONG_RC=44` (`GATE_M4_MTD FAIL step=4 code=2`) | `HOST_VERIFIED` |
| Pairwise-distinct MTD variant ELFs (`NC4`) | `V0`: `e350e89108f689e6fbe81aa1efb99eda7fc08763a950429e9be0394677a1cd70`; `V1`: `0e5a7bb43478ebf81849c9f191e25ea9593bcb45fe9fd6f1d564041706b7659d`; `V2`: `303f14f0315b1aa95fc77b978973263b4a8e6ece91e62be3224aa731c7cba498` | `HOST_VERIFIED` (`execpure`) |
| Cross-ISA `x86linux` binary | `ml_a64_1`: `13ff7c6877144187fc42147de8ff6a3c79949f7185b72021e711ed9a48b68e2c`; `ml_x86`: `6b3e1ee717d9698eddf9dac8140c0ac692b7eba8d355edb164c8637d8f11003b` | `HOST_VERIFIED` + `EMULATED` (`qemu-x86_64`) |
| 4-way byte-identical `88 B` `OLS1` packets | `v0.ols1`, `v1.ols1`, `v2.ols1`, `x86.ols1` all `f675089d04b40d45101fe7f9dda161c4b5a7e5c5719cb1f4a008810eaeab2e69` | `HOST_VERIFIED` + `EMULATED` |
| Mind4D `OM4D02` cumulative M1..M4 | `VERIFY OK nodes=20 edges=17 hyperedges=3 str_bytes=7538 version=2 hdr_crc=b998e0ad pay_crc=66c425b0`, `tension_edges=6 nz_c2=0 nz_c3=0 nz_c4=0` | `HOST_VERIFIED` |

## Negative Controls Verified (5 of 5)

1. **NC1 (Tick-17 carry drift / speedhack):** `drift.ols1` rejected with `rc=81` (state root divergence).
2. **NC2 (1-bit `state_root` tamper):** flipped byte `[30]` in `OLS1` rejected with `rc=82` (`chain_mac` invalid).
3. **NC3 (Epoch key replay/mismatch):** wrong epoch key `20261219` vs `20261218` rejected with `rc=83`.
4. **NC4 (Variant collapse guard):** gate enforces pairwise SHA-256 inequality across all 3 compiled MTD binaries (`V0 != V1 != V2`).
5. **NC5 (Cross-ISA `x86.ols1` tamper):** flipped `x86.ols1` rejected against AArch64 `v0.ols1`/`v1.ols1` with `rc=82`.

Note: the `g4_m5` log line in `gate_m4_mtd.om` prints `NC5 x86=81`; the exact verified exit code for the flipped `x86.ols1` MAC tamper is `rc=82` (and `rc=81` is returned for valid-MAC state divergence as in `NC1`).

## Public URLs

- https://interplane.io/drakestapleton/omega-mv
- https://github.com/drakestapleton/omega-mv
