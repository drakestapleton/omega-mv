# Realizer Rung 1 Receipt: Grounded Neural `PROPOSE -> ADMIT -> SEAL` Harness (CPU-Only)

- **Date:** 2026-12-18
- **Base Commit (`omega-mv`):** `aa3b64132198e4476a2da3ee028197fc126e16e1`
- **External Read-Only Reference (`omega-helix`):** `56e12aac8f1151f12aaa121cae812658039e75d2`
- **Hardware Scope:** `CPU_ONLY` (DGX Spark Grace AArch64 host; GPU untouched, live `:18080` untouched, `BOARD.md` untouched)
- **Language / License:** 100% pure seeded Omega (`.om`), zero Python, zero C, zero `gcc`; `Apache-2.0 WITH LLVM-exception`
- **Isolated Build Path:** `/tmp/r1_build` (cleaned after verification: `R1_SPARK_TMP_CLEANED=1`)

## What This Unlocks

Before any neural strand can train or be promoted into Sovereign Intelligence, `realizer/rung1/r1_pipeline.om` enforces four mechanical pure-Omega gates: pinned base-checkpoint verification (`OLLMCK03` magic + streaming SHA-256), zero held-out SHA/path data leakage, strict `ADMIT` filtering of candidate fixes into positive targets (keeping failures as `COUNTEREX`), and cryptographic 1-bit tamper (`rc=61`) plus monotonic promotion enforcement (`cand > parent` and `regressions == 0`).

## Exact Artifact Identities (DGX Spark CPU)

| Artifact | Size (bytes) | SHA-256 |
| :--- | ---: | :--- |
| `r1_pipeline` (built in `/tmp/r1_build/out/r1_pipeline` via `seed/out/omc`) | `62368` | `f878ac865145f42d12fe9fd55ef4089a6d6f01c176aaaea3d635b1d6549b5eda` |
| `~/omega-mv/seed/out/omc` | `1320848` | `2c13a7631353cddd95a52185333657c8fd03156db0cca6d4e834ce55c4ec9186` |
| `~/.local/opt/omega-helix/bin/ollm` (supports `spcryst`/`spweval`/`spwsamp`/`bpeenc`) | `871976` | `8191f94462e25382aa10db3737a73119480bed909a506b68a1111fa43a4bf024` |
| `~/work/ollm-apu-phase2-20261124/ckpt/champ_r17_p21_h2315347.ck` (`OLLMCK03`) | `380003472` | `9cf78df04100da06ce8a30a0ac4740d60aca51d67960a200a1af5cd2c178ea8d` |
| `~/work/ollm-loop-20261121/data/omega4096.bin` | `15384` | `889fe7f7a44c737ef2b475ac08abb9a7e735c3534d48eb54ef8a7f712c85e7a5` |
| `cand.sp2` (W4 `OLLMSP02`, ephemeral in `/tmp/r1_build/out/`, not committed) | `5072` | `b510cb8ad6050550b129811bf2072637521992ecb11e995b2b1fbc1b51e412b4` |

Note: `~/.local/bin/ollm` on Spark points to an older binary (`~/work/ollm-helix-rlvr-20261121/bin/ollm`, `450488` bytes) that does not implement `spcryst`/`spweval`/`spwsamp`. All live crystallization/eval/sampling runs used `~/.local/opt/omega-helix/bin/ollm`.

## Live CPU Verification Results

| Gate / Control | Command / Input | Output | RC | Verdict |
| :--- | :--- | :--- | ---: | :--- |
| SHA-256 parity | `r1_pipeline sha256 omega4096.bin` vs `sha256sum` | Exact match `889fe7f7...e7a5` | `0` | `PASS` |
| Base checkpoint pin (pos) | `r1_pipeline verify-ck champ_r17_p21_h2315347.ck 9cf78df0...ea8d` | `CK_OK magic=OLLMCK03 bytes=380003472` (`1094 ms`) | `0` | `PASS` |
| Base checkpoint pin (neg: SHA) | `r1_pipeline verify-ck champ_r17_p21_h2315347.ck 0cf78df0...ea8d` | `CK_FAIL sha256_mismatch` | `62` | `PASS` |
| Base checkpoint pin (neg: magic) | `r1_pipeline verify-ck omega4096.bin 9cf78df0...ea8d` | `CK_FAIL bad_magic` | `62` | `PASS` |
| Leakage audit (pos) | `r1_pipeline leak-check heldout_shas.txt heldout_split.tsv train_split.tsv` | `LEAK_PASS checked_shas=1543 checked_paths=1543 heldout_shas=435 heldout_paths=435 overlaps=0` | `0` | `PASS` |
| Leakage audit (neg: Repair-500) | `r1_pipeline leak-check heldout_shas.txt heldout_split.tsv repair_500_manifest.tsv` | `LEAK_FAIL overlaps=500 first=2d2abf8edca21425cccd4967455f46781ed02bb935ecf523af36d15f3d2047d0` | `63` | `PASS` |
| Leakage audit (neg: 1 SHA) | Planted line 1 of `heldout_shas.txt` | `LEAK_FAIL overlaps=1` | `63` | `PASS` |
| Leakage audit (neg: 1 path) | Planted line 1 path of `heldout_split.tsv` | `LEAK_FAIL overlaps=1 first=/home/drakestapleton/omega-mv/tests/test_omega_gpu_platform.om` | `63` | `PASS` |
| Live CPU `spcryst` (clean 6-file slice) | `ollm spcryst champ_r17_p21_h2315347.ck train6.tok cand.sp2 8 1000 512 1 4` | `SPCRYST 8 384 8 1 4 512 2130107 2006941 4992 10541` (`10591 ms`, train loss `2.130107 -> 2.006941`) | `0` | `PASS` |
| `OLLMSP02` verify (pos) | `r1_pipeline sp2-verify cand.sp2` | `SP2_OK sha256=b510cb8a...12b4 d=384 f_exp=8 qbits=4 sid=1 pbytes=4992 base_h=1418063850150510039` | `0` | `PASS` |
| 1-bit tamper header byte 20 (`r1_pipeline`) | `tamper-bit cand.sp2 tamper_hdr.sp2 20` then `sp2-verify` | `SP2_FAIL rc=61 hdr_fnv_tamper` | `61` | `PASS` |
| 1-bit tamper payload byte 100 (`r1_pipeline`) | `tamper-bit cand.sp2 tamper_pay.sp2 100` then `sp2-verify` | `SP2_FAIL rc=61 payload_fnv_tamper` | `61` | `PASS` |
| 1-bit tamper header byte 20 (`ollm`) | `ollm spweval champ_r17_p21_h2315347.ck train6.tok 1 1 tamper_hdr.sp2` | Refused | `61` | `PASS` |
| 1-bit tamper payload byte 100 (`ollm`) | `ollm spweval champ_r17_p21_h2315347.ck train6.tok 1 1 tamper_pay.sp2` | Refused | `61` | `PASS` |
| Truncated `.sp2` (64 bytes) | `r1_pipeline sp2-verify trunc.sp2` | `SP2_FAIL rc=60 bad_format_or_trunc` | `60` | `PASS` |
| Live read-only `spweval` (Repair-500 6-class slice, `W=2`) | `ollm spweval ck eval_ho.tok 1 2 cand.sp2` | `SPWEVAL 1 1 2 1916572 1923526 2775062` (`10710 ms`, base `1.916572` vs cand `1.923526`, NOT promoted) | `0` | `PASS` |
| Live read-only `spweval` (Synth-300 10-prompt slice, `W=1`) | `ollm spweval ck eval_s300.tok 1 1 cand.sp2` | `SPWEVAL 1 1 1 3199778 3257649 4699794` (`6076 ms`, base `3.199778` vs cand `3.257649`, NOT promoted) | `0` | `PASS` |
| Live CPU `spwsamp` proposal smoke (`r001.prompt.om`) | `ollm spwsamp ck r001_prompt.tok 16 1 0 cand.sp2` | `105 339 95 1339 46 2346 34 10 329 269 95 112 95 104 99 95` (`2013 ms`) | `0` | `PASS` |
| `admit-filter` 12-task stratified Repair-500 + hazard ctrl | `r1_pipeline admit-filter omc admit_manifest.tsv` | `ADMIT_SUMMARY tasks=13 admitted=1 counterex=12` (`r257.fixed.om` admitted; `neg_haz` blocked with `hazard=3`) | `0` | `PASS` |
| `promote-gate` (pos: `0 -> 1`, 0 regressions) | `r1_pipeline promote-gate parent_smoke.tsv cand_smoke.tsv` | `PROMOTE_ALLOW parent=0 cand=1 regressions=0 gains=1 tasks=12` | `0` | `PASS` |
| `promote-gate` (neg: equal `1 -> 1`) | `r1_pipeline promote-gate cand_smoke.tsv cand_smoke.tsv` | `PROMOTE_REFUSE_NO_GAIN parent=1 cand=1 regressions=0 gains=0 tasks=12` | `65` | `PASS` |
| `promote-gate` (neg: higher total with regression `t1: 1->0`) | `r1_pipeline promote-gate p_hi.tsv c_hi_reg.tsv` | `PROMOTE_REFUSE_REGRESSION parent=1 cand=2 regressions=1 gains=2 tasks=3` | `64` | `PASS` |
| `promote-gate` (neg: task mismatch `12` vs `5`) | `r1_pipeline promote-gate parent_smoke.tsv cand_short.tsv` | `PROMOTE_REFUSE_MISMATCH` | `66` | `PASS` |

## Honest `NOT_RUN` & Known Gaps

- **Full `Repair-500` (500 tasks) and full `Synth-300` (300 tasks) neural Best-of-K generation + end-to-end eval:** `NOT_RUN` within the 120s CPU budget. On CPU, 16 tokens from `spwsamp` took `2013 ms` and one `512`-token `spcryst` run took `10591 ms`; a full 500+300 multi-candidate CPU sweep exceeds 120s.
- **Full-corpus multi-epoch `spcryst` promotion run:** `NOT_RUN`. The smoke `cand.sp2` (`MAX_TOKS=512`, `F_EXP=8`, 6 files) improved in-domain training loss (`2.130107 -> 2.006941`) but regressed held-out loss on both the Repair-500 6-class slice (`1.916572 -> 1.923526`) and Synth-300 10-prompt slice (`3.199778 -> 3.257649`), so it is strictly NOT promoted.
- **Repair-500 snippet splicing:** 11 of 12 stratified `Repair-500` `fixed.om` files (`r001`, `r002`, `r085`, `r086`, `r169`, `r170`, `r172`, `r173`, `r256`, `r340`, `r341`) are partial extracted snippets missing file-level declarations, so standalone `omc` only admitted `r257.fixed.om`. Full Repair-500 qualification requires splicing each candidate snippet back into its base file before calling `ADMIT`.
- **`bpedec` decoding of `spwsamp` output into `.om` text:** `NOT_RUN` in this smoke harness (`spwsamp` raw token IDs were recorded directly).
- **Direct in-process wiring into `realizer/src/` (`omega-realizer`):** `NOT_RUN` (assignment boundary prohibited editing `realizer/src/`).
- **Note on `promote-gate` test script:** The first `cand_reg.tsv` shell `sed` command did not alter line 1 (which was already `0`), so that sub-case verified `1 -> 1` (`rc=65`); the dedicated `p_hi.tsv`/`c_hi_reg.tsv` case directly verified higher-total regression refusal (`parent=1 cand=2 regressions=1 gains=2`, `rc=64`).
- **macOS `a64macos` compile of `r1_pipeline.om`:** `NOT_RUN` (Linux-only `execprog`/`fork`/`waitpid` constants in `admit-filter`).
