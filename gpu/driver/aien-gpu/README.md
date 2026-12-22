# `gpu/driver/aien-gpu/`: Pure-Omega GB20B GPU Driver Decision Units

This directory gives `omega-mv` one self-contained home for the Blackwell GB20B driver decision logic imported from `https://github.com/drakestapleton/aien-gpu` (`e2dce03ad44c9`), with zero C, zero Python, and zero kernel-module glue inside `omega-mv`.

Every check that decides chip identity, ioctl ABI bounds, GSP boot sequencing, GPU page tables, RPC framing, and kernel-safety instruction allowlisting runs as pure seeded OM-2 compiled with `seed/out/omc` and verified by seven standalone `@run` host suites.

**Qualification scope:** `HOST_VERIFIED`, `PHYSICAL_SILICON=NOT_RUN`. Host simulations and compiled binaries are never hardware qualification.

## Quarantine Boundary (`RCCA-SPARK-DMA-UAF-20261126`)

The upstream C Linux kernel module (`kmod/`) is **permanently excluded** from `omega-mv` and quarantined upstream after a physical DGX Spark DMA use-after-free crash (`RCCA-SPARK-DMA-UAF-20261126`). Active memory-safe GB20B DMA lifecycle enforcement lives in [`../om3/gb20b_om3_dma.om`](../om3/gb20b_om3_dma.om). Hive Shield Strands 6 and 7 enforce that no `.ko` artifact enters or loads on Spark.

## Layout and Provenance

History from `aien-gpu` `e2dce03ad44c9` (13 commits covering the 15 decision units and `kcheck.om`) is preserved via `git merge --allow-unrelated-histories` with import records in [`../../import/aien-gpu/`](../../import/aien-gpu/README.md). Non-Omega upstream files are classified in `gpu/EXTRA-NOT-YET-OMEGA.tsv` and indexed in `si/STACK.tsv`.

| Path | License | Role |
|---|---|---|
| `units/*.om` (16 files) | `MIT OR GPL-2.0-only` | GB20B function-mode decision units (`abi`, `boot`, `gb20b_policy`, `gmmu`, `ident`, `memchk`, `mqget`, `mqput`, `rm`, `rmarg`, `rmchan`, `rmchk`, `rmctl`, `rpdes`, `seal`, `seq`) |
| `kcheck.om` | `MIT OR GPL-2.0-only` | Fail-closed AArch64 instruction allowlist checker (hardened for `>1 MiB` input -> exit 3) |
| `gpu_selftest.om` | `MIT OR GPL-2.0-only` | Policy self-test for `ident`, `gmmu`, and `gb20b_policy` |
| `aien_m16.om` | `LicenseRef-SRCL-1.3` | Standalone pure-Omega M16 hardware gate (compile-only in host gates) |
| `tests/*.om` (6 files) | `MIT OR GPL-2.0-only` | Pure-OM-2 replacements for all upstream C host tests, `kcheck` controls, and GB20B boot package planner |

Four units retained `omega-mv` multi-unit / bounds improvements during the history merge: `mqput.om` (`txrd32`), `rmchan.om` (`ch_*`), `rmctl.om` (`ctl_*`), and `kcheck.om` (`>1 MiB` rejection). The other 12 imported units are byte-identical to upstream `e2dce03ad44c9`.

Consumers `helix_efi` and `l554_*` continue to compose these units through `aienux/units.tsv`.

## `@run` Verification Suites

| Unit in `aienux/units.tsv` | Replaces Upstream | Coverage |
|---|---|---|
| `agpu_selftest` | policy probe | `ident`, `gmmu`, `gb20b_policy` (14 checks, 6 negative controls) |
| `agpu_abi_ident_test` | `tests/host/unit_test.c` | `agpu_ident` (16 cases) + `agpu_abi_check` req 1 & 2 (37 cases) |
| `agpu_boot_seq_test` | `parity_boot.c`, `parity_seq.c` | 12-step GB20B boot machine simulator + `agpu_seq_check` opcodes 0..8 and refusals `1000001..1000009` |
| `agpu_gmmu_mem_test` | `parity_gmmu.c` | `agpu_gmmu` ops 1..11, `agpu_memchk` ops 1..9, `agpu_rpdes` coherent/non-coherent & refusals |
| `agpu_mq_rm_test` | `parity_mq.c`, `parity_rm.c` | `seal`, `mqput`, `mqget` round-trip/wrap/checksum, `rmarg`, `rm`, `rmchan`, `rmctl`, `rmchk` |
| `agpu_kcheck_test` | `tests/host/kcheck_controls.sh` | 16/16 units `KCHECK PASS`, 36 AArch64 instruction controls (4 positive, 32 negative), `>1 MiB` exit 3 |
| `agpu_boot_plan_test` | `gb20b_gsp_boot.c`, `test_gb20b_builder.c`, `aien-gpu-boot --plan-only` | `gpu/driver/gsp/arena.om` GB20B profile 2 (`COT v2`, zero FRTS, `CrashCat` 4 KiB) handed to `agpu_abi_check` v2 + 7 negative controls |

## Reproduce on AArch64 Host (Spark)

```sh
{ printf "om2\n"; cat seed/ng/sha256.om aienux/units-gate.om; } | seed/out/omc > /tmp/aienux-units-gate
chmod +x /tmp/aienux-units-gate
/tmp/aienux-units-gate seed/out/omc /tmp/aienux-units-scratch

{ printf "om2\n"; cat seed/ng/sha256.om gpu/extra-units-gate.om; } | seed/out/omc > /tmp/gpu-extra-gate
chmod +x /tmp/gpu-extra-gate
/tmp/gpu-extra-gate seed/out/omc /tmp/gpu-extra-scratch

make -f gpu/tile/omgc.mk OUT_DIR=/tmp/l554-check check-l554
```
