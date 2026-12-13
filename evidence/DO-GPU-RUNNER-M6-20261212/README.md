# Pure-Omega DigitalOcean GPU Runner M6 Hardening Receipt (2026-12-13)

What this unlocks: `build/omega-do-gpu` now survives hourly DigitalOcean `doctl` OAuth2 access-token expirations automatically (refreshing via Pure Seeded OM-2 TLS 1.3 `POST /v1/oauth/token` with atomic `0600` YAML persistence of rotated tokens before retrying `list`, `get`, `create`, or `DELETE`), transfers bundles and results over banner-safe `ssh -T` binary streams with sentinel stripping so noisy marketplace GPU images (`vLLM`, `SGLang`) never corrupt tarballs, and registers `gpu-b300x1-288gb-spot` (`ric1`, `$6.17/hr`) under the same `$50.00` hard spend cap (`$0.00` spent in Milestone 6).

## 1. Build, Pin, and Static ELF Evidence

- **Pinned compiler:** `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`)
- **Runner binary (`build/omega-do-gpu`):** reproducible double-build SHA-256 `451731eb0ab27698a411198334602fa44a4476b81ce2a2b5d7e7ba74a6ed1e04`, `ldd` reports `not a dynamic executable`
- **Offline gate binary (`build/do-gpu-gate`):** SHA-256 `69b9f3fccd54fbeb160debeeb534a58204137d4bb2a3b9e1d3536c10ca5d3d72`
- **Source files (`tools/do-gpu/`):** `budget.om`, `api.om`, `runner.om`, `gate.om`, `gate.sh`, `build.sh`
- **Static hazard scan (`omega-inspector scan --strict`):** `4/4 CLEAN` (`rc=0`, `reg_over=0`, `spill_regs=0`, `param_over6=0`, `unbounded_while=0`, `nested_new=0`)

## 2. Verification & Negative Control Matrix (`sh tools/do-gpu/gate.sh`)

| Stage / Case | Mode / Scope | Expected | Observed | Verdict |
| :--- | :--- | :--- | :--- | :--- |
| Double-build + `ldd` | `sh tools/do-gpu/build.sh` | Identical SHA-256 + static ELF | `451731eb...` x2, `not a dynamic executable` | `PASS` |
| `omega-inspector scan --strict` | All 4 `.om` modules | `rc=0` `CLEAN` | `4/4 CLEAN` (`reg_over=0`, `param_over6=0`) | `PASS` |
| Offline budget/token/SKU controls | `do-gpu-gate` (`15` cases / `10` controls) | Exit `0`, includes `ok_b300_ric1` and `region_bad_b300_67` | `DO_GPU_GATE_OFFLINE PASS cases=15 controls=10` | `PASS` |
| Loopback TLS 1.3 happy / fail42 / TTL2 | `omega-do-gpu run` (`9001..9003`) | Unconditional `DELETE` + `404` | `destroyed=1` x3, `remaining=0` | `PASS` |
| OAuth2 401 -> refresh -> retry (`list`) | Expired `access-token` + valid `refresh-token` | `POST /v1/oauth/token`, retry `200`, persist `0600` | `PASS oauth2_refresh_on_401_list persisted=0600` | `PASS` |
| OAuth2 401 mid-run before `DELETE` | Token invalidated after droplet create | Refresh on `401`, retry `DELETE`, `404` confirmed | `PASS oauth2_refresh_on_401_delete droplet=9004 destroyed=1` | `PASS` |
| Noisy-banner marketplace SSH round-trip | `--ssh-bin fake_noisy_ssh.sh` emitting MOTD banner + decoy | Exact `cmp` on 80+ KiB binary `.tar.gz` | `PASS noisy_banner_ssh_roundtrip droplet=9005 cmp=EXACT` | `PASS` |
| Missing-results negative control | Remote exits `0` without `/tmp/omega-results.tar.gz` | Fail closed non-zero + destroy droplet | `PASS noisy_banner_missing_results_neg droplet=9006 rc=1 destroyed=1` | `PASS` |
| Zero token / refresh-token leak | Grep across stdout, stderr, request log, ledger | `0` matches for access or refresh tokens | `PASS zero_token_leak` | `PASS` |
| Live DigitalOcean read-only check | `omega-do-gpu list` + `doctl compute droplet list` | `DROPLETS count=0`, `doctl=0` | `PASS live_do_readonly_list count=0 doctl=0` | `PASS` |

## 3. Spend & Scope Boundaries

- **Actual DigitalOcean spend in Milestone 6:** `$0.00` (zero droplets created).
- **Scope note:** Live OAuth2 refresh against `cloud.digitalocean.com:443` and live GPU droplet bursts on `gpu-b300x1-288gb-spot` / marketplace `vLLM` images are exercised in Milestones 7 through 11 (`NOT_RUN` on live droplets in Milestone 6).
- **Evidence files:** `gate.log`, `build_meta.log`, `README.md`, `SHA256SUMS.txt`.
