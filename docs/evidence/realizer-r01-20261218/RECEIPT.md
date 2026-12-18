# Omega Realizer Rung 0.1 Hotfix Receipt (2026-12-18)

## What This Unlocks

Live Spark Cortex on `127.0.0.1:18080` is now stable against large JSON writes, chunked transfers, `Expect: 100-continue`, slow clients, and abrupt client disconnects. Search returns ranked multi-word matches (`cortex laminar` finds `Cortical Laminar Architecture`), preserves `aliases`, `confidence`, `revision`, `validFrom`, `validTo`, and real UTC timestamps, enforces single-writer `flock` locking (`exit 75`), and matches legacy Cortex's exact unique entity count (`17756`).

## Artifact Hashes and Environment

| Item | Value |
| --- | --- |
| Base commit | `53aa8922fc1eab38c7560805d5f5dcbc9132cab1` (`omega-mv` `main`) |
| Compiler binary (`seed/out/omc`) | `7d577b3d7749978acecc89abbe402cdb9087938088f58e6ecda99e008acc4e11` |
| Evidentia dependency | `61ed15d` (`spark:~/git/omega-evidentia.git`) |
| Previous live binary (Rung 0) | `6596174784f55202a6dacf147aaddd111f4802f78a35e38bb4585b5bc895589f` |
| New live binary (Rung 0.1, Spark `~/.local/bin/omega-realizer`) | `3c2cf3567ba847b08fcaac18a0fb8f16596d355b46ca4cf717fe347f19b912fc` |
| Canonical `LICENSE` SHA-256 | `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` |
| Live store (`cortex.rzl`) | `50,206` records (`17756` unique entities, `9918` claims, `17` spaces, `171` OMUM, `10` CXNEUR, `7` superseded, `crcBad=0`, `truncTail=0`) |

## Bugs Fixed in Rung 0.1

| Defect | Fix |
| --- | --- |
| `status=104` crash loop on >256 B JSON values | `ht_json_get` bound raised to `67108864`, top-level `jdepth == 1` matching |
| `SIGPIPE` exit on early client disconnect | `ht_write_all_hdr` and `ht_send` use `send ... 0` (`MSG_NOSIGNAL`) via a 16 KiB local slice buffer |
| Eager `and` bounds traps (`exit 103`) | Guarded array reads inside `cx_tok_query`, `cx_scan_meta_sup`, `ht_parse_f64_req`, and top-K insertion sort |
| `cx_ht_grow` self-shadowing (`14917` vs `14919`) | Moved `put cx_nrec 0 add idx 1` after `cx_ht_upsert`; added `cx_uniq_op` for exact `17756` unique entity parity |
| Missing write/read fields and upsert revisioning | Implemented `aliases`, `f64` `confidence`, `revision` increment by `id` or `(space, canonicalName)`, `validFrom`/`validTo` preservation, real UTC `realns` timestamps, `POST /api/cortex/traverse`, `GET /status`, `HEAD`, `OPTIONS`, chunked decode, `Expect: 100-continue`, `waitio` timeouts |
| Brain space guard missed `company-brain` | Substring guard returns `409` on any space slug containing `brain` |
| Concurrent writer corruption risk | Exclusive `flock` (`LOCK_EX | LOCK_NB`) on `<log>.lock`; CLI writers exit `75` while daemon holds lock |
| OS flag coupling | Split Linux/macOS constants into `rz_os_linux.om` and `rz_os_macos.om`; replaced hardcoded `fopen`/`pipefds`/`socknew`/`accept` constants |
| `omc` local/global collisions and `part` / `neg` | Renamed `cur -> hcur`, `nt -> ntok`, `neg -> is_neg`, `z -> ztk`; added `cx_ht_find_buf`; placed `REALIZER_TARGET` before `om2` in `realizer/build.sh` |

## Verification Summary

| Gate | Command / Target | Result |
| --- | --- | --- |
| Self-test (14 checks) | `omega-realizer self-test nat_add_comm_v4331.omev2 ev_neg.omev2` | `PASS checks=14` |
| Staging `:18099` matrix (11 checks) | Fresh copy `stage.rzl` (`PID 1846043` before == after) | `STAGE_18099_ALL_PASS` (`entities=17756`, `CLA=True`, `Cerebrum rev=2 aliases`, `company-brain=409`, `entity upsert rev=2 validFrom/validTo`, `claim=201`, `traverse=1`, `chunked 70KB + Expect 100=201`, slow client recovery `5.00s`, abrupt close `200`, `flock=75`) |
| Live `:18080` cutover | `systemctl --user restart cortex.service` (`PID 1917731`) | `PASS` (`/health`, `/status`, `entities=17756`, `LIVE_LAMINAR=12 CLA=True`, `LIVE_CEREBRUM rev=2`, `LIVE_AUTH_NEG=401`, `0` restarts / `0` `status=104`) |
| `a64macos` cross-compile | `REALIZER_TARGET="target a64macos" sh realizer/build.sh` | `NOT_RUN` / `FAIL` (`omc: line 7090: error 25` inside upstream `evidentia_kernel_v2.om` `LINUX_MAP` section; tracked for Rung 0.5) |

## Remaining Gaps (Tracked in Rung 0.5)

- `a64macos` cross-compile still fails in `evidentia_kernel_v2.om` line 7090 (`error 25`), and macOS BSD `sed` does not accept the GNU `\b` / `}` syntax in `realizer/build.sh`.
- Concurrent slow-client isolation: a single idle client holds the accept loop up to `5s` (`waitio` timeout) before timing out cleanly and serving the queued `/health` request.
- `POST /api/cortex/brain/{write,confirm,import}`, `rz_blobs.om`, `rz_boards.om`, `rz_embed.om`, and `rz_rollback.om` are scheduled in Rung 0.5.
