<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Milestone 2-PAR: 6-Core Parallel Hutter Turing RSI & Co-Evolving Dictionary Accelerator

This milestone upgrades [m2_codec.om](m2_codec.om), [hutter_rsi_eval.om](rsi/hutter_rsi_eval.om), and [hutter_rsi_run.sh](rsi/hutter_rsi_run.sh) in 100% Pure Seeded OM-2 (zero GCC, C, Rust, or Python in production code) after the overnight `omega-hutter-rsi` run landed **16 verified promotions across 518 rounds and 250 cooperative GB10 SM121 bursts (`xid_delta=0`)**.

## What this unlocks

1. **Folded overnight champion:** `m10` (first 10 MB of `enwik9`) drops from `1,940,571 B` to **`1,931,470 B`** (**-9,101 B** vs M2, **-34,687 B** vs `m1d`, **-60,935 B** vs `semantic.om`, zero embedded 512 B header overhead).
2. **3.42x faster screening without disturbing `omega-mp3-rsi`:** `hutter_rsi_run.sh` now evaluates all 6 `fit/later` and 4 unseen `separate` slices in parallel pinned to Grace cores `0-5` (`taskset -c 0-5 nice -n 10`), cutting 6-slice fit screening from **`30.36 s` (`5.06 s` x 6 est)** down to **`8.88 s`** while leaving cores `6-19` free for `omega-mp3-rsi` and the other fleet loops.
3. **Co-evolving dictionary knobs:** `pol_buf[361]` (`dict_minf`, `[6..64]`) and `pol_buf[362]` (`dict_max_k`, `[10..60]` -> `1,000..5,980` words) now evolve directly inside `do_outer_mutate` alongside context recipes, FSM shifts, match thresholds, learning rate, APM decay, and group scales.

## Folded overnight champion defaults (`champion.pol`, 518 rounds / 16 promotions)

| Field | Old M2 default | New folded default |
|---|---:|---:|
| `lr_code` (`lr_div`) | `120` (`1024`) | `120` (`1024`) |
| `ap0_blend` / `ap1_blend` / `ap_decay` | `6` / `2` / `6` | `4` / `2` / `6` |
| `group_scale[0..5]` | `[64,64,64,64,64,64]` | `[60,66,69,50,58,62]` |
| `init_bias` | `128` (`0`) | `126` (`-2`) |
| `pol_ctx[25]` | `25` | `18` |
| `fsm_rsh` / `fsm_dmin` | `2` / `4` | `1` / `6` |
| `match_min` / `match_sc` | `4` / `64` | `7` / `127` |
| `dict_minf` / `dict_max_k` | hardcoded `16` / `5980` | `16` / `60` (mutable outer genome) |

## Verification

- **Spark ARM64 `m10` (10 MB `enwik9`, `omgc`):** `1,931,470 B` (`1.545176 bpb`), SHA-256 `87cac91444540d13e9915661c74ee015709d2718e0161307380df9a0e31e0eb2`, `enc=53.02s`, `dec=46.83s`, `rss=2,360,480 KiB`, `RT=PASS`.
- **3-way `m1` bit-exact parity (`212,426 B`, SHA-256 `e47556e10a5d38f7c14d2c872cae748e17ac9ad85f5fe15bb82b5d355cfb0f34`):**
  - Apple Silicon M2 (`a64macos`, `omc-macos` + `codesign`)
  - DGX Spark Grace ARM64 (`a64linux`, `omgc`)
  - x86-64 AVX2 Linux (`x86linux` via `qemu-x86_64 -cpu Haswell`, `enc=50.74s`; `objdump` verified `90 vmovdqu`, `9 vpaddw`, `3 vpmaddwd`, `1 vzeroupper`)
- **Parallel screening benchmark (Spark cores `0-5`, `nice -n 10`):** 1-core `fit_0 = 5,060 ms` (`~30,360 ms` x6 est) vs 6-core parallel **`8,875 ms`** (**`3.42x` speedup**).
- **Adversarial & malformed (Mac M2):** `8/8` adversarial PASS (`empty` 26 B, `one` 28 B, `all256` 211 B, `reserved` 84 B, `nonmono` 92 B, `partial_xml` 54 B, `case_edge` 86 B, `rand100k` 102,504 B) and `5/5` malformed rejections (`trunc rc=5`, `badcrc rc=18`, `badmag rc=15`, `trail rc=13`, `badflag rc=15`, all `0 B` stdout).
- **Rule 24 mutation self-check (`3/3` exercised in isolated `/tmp/hutter-m2par-gates/mut/`):**
  1. `ignore_dict_minf` (`dminf = ulong 999999`): proved `pol_dict_minf` controls dictionary encoding end-to-end; on `m100k` it shifted size from `25,364 B` to **`25,145 B` (-219 B)**, confirming why co-evolving `dict_minf`/`dict_max` matters!
  2. `ac_corrupt_mid`: killed on decode (`rc=29`).
  3. `skip_crc_check`: accepted `badcrc.arc` (`rc=0` vs expected `rc=18`).
- **`omega-inspector`:** `CLEAN` (`rc=0`) on both `m2_codec.om` (`functions=89`, `err16_syntax=0`, `err11_ambig=0`) and `hutter_rsi_eval.om` (`functions=46`, `err16_syntax=0`, `err11_ambig=0`).
