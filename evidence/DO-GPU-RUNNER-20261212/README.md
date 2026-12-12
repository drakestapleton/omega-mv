# Pure-Omega Ephemeral DigitalOcean GPU Runner Receipt (2026-12-12)

What this unlocks: Omega can now launch, monitor, retrieve results from, and deterministically destroy short-lived DigitalOcean GPU droplets directly from a single static pure seeded Omega (`OM-2`) executable over pure-Omega TLS 1.3 (`om/tls/`), enforcing a hard `$50.00` cumulative spend cap, `7200` second max burst TTL, and zero-leak bearer-token hygiene (`$0.00` spent in this Milestone 1 qualification).

## 1. Build, Pin, and Static ELF Evidence

- **Pinned compiler:** `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`)
- **Runner binary (`build/omega-do-gpu`):** reproducible double-build SHA-256 `52808f5642c5d22baeb563d7721b8a560aaf209f5b0b56d92b749ecf68004c8f`, `ldd` reports `not a dynamic executable`
- **Offline gate binary (`build/do-gpu-gate`):** SHA-256 `b6c712fce97df84fd5e1e70c33c2bda70647243fe62b22b51979c4e3317cb87b`
- **Source files (`tools/do-gpu/`):** `budget.om`, `api.om`, `runner.om`, `gate.om`, `build.sh`, `gate.sh`
- **Static hazard scan (`omega-inspector scan --strict`):** `CLEAN` (`rc=0`, `reg_over=0`, `param_over6=0`, `unbounded_while=0`, `nested_new=0`) across all 4 `.om` files (`api.om`, `budget.om`, `gate.om`, `runner.om`)

## 2. Verification & Negative Control Matrix (`sh tools/do-gpu/gate.sh`)

| Stage / Case | Mode / Scope | Expected | Observed | Verdict |
| :--- | :--- | :--- | :--- | :--- |
| Double-build + `ldd` | `sh tools/do-gpu/build.sh` | Identical SHA-256 + static ELF | `52808f56...` x2, `not a dynamic executable` | `PASS` |
| `omega-inspector scan --strict` | All 4 `.om` modules | `rc=0` `CLEAN` | `4/4 CLEAN` | `PASS` |
| Missing / short / `0644` token | `do-gpu-gate` (`tok_*_65`) | Exit `65` (`DO_ERR_TOKEN`) | `3/3 exit 65` | `PASS` |
| Over-budget (`4900+259 > 5000`) & cap `5001` | `do-gpu-gate` (`budget_*_66`) | Exit `66` (`DO_ERR_BUDGET`) | `2/2 exit 66` | `PASS` |
| Bad region (`nyc2` on MI300X) & unknown slug | `do-gpu-gate` (`region_bad_67`, `slug_bad_67`) | Exit `67` (`DO_ERR_REGION`) | `2/2 exit 67` | `PASS` |
| Bad TTL (`0`, `7201`) | `do-gpu-gate` (`ttl_zero_68`, `ttl_over_68`) | Exit `68` (`DO_ERR_TTL`) | `2/2 exit 68` | `PASS` |
| Valid budget checks (4 GPU slugs) | `do-gpu-gate` (`ok_*`) | Exit `0` | `4/4 exit 0` | `PASS` |
| Loopback TLS 1.3 happy path | `omega-do-gpu run` (`mock_ok.sh`) | Exit `0`, `DELETE` + `404` | `droplet=9001 remote_rc=0 destroyed=1` | `PASS` |
| Loopback TLS 1.3 failure still destroys | `omega-do-gpu run` (`mock_fail42.sh`) | Exit `42`, `DELETE` + `404` | `droplet=9002 remote_rc=42 destroyed=1` | `PASS` |
| Loopback TLS 1.3 TTL expiry destroys | `omega-do-gpu run --ttl 2` (`mock_sleep10.sh`) | Non-zero exit, `DELETE` + `404`, `count=0` | `droplet=9003 rc=124 remaining=0` | `PASS` |
| Token secrecy check | Grep across logs & spend ledger | `0` token occurrences | `0` matches (`zero_token_leak`) | `PASS` |
| Live DigitalOcean API `list` + `doctl` | `api.digitalocean.com:443` read-only `GET /v2/droplets` | Exit `0`, `DROPLETS count=0`, `0` droplets | `DROPLETS count=0`, `doctl=0` | `PASS` |

## 3. Spend & Hardware Scope Boundaries

- **Actual DigitalOcean spend:** `$0.00` (zero droplets created in live DigitalOcean during Milestone 1).
- **Scope note:** Live DigitalOcean HTTPS TLS 1.3 handshake, bearer authentication, and JSON parsing were exercised against `api.digitalocean.com:443` (`GET /v2/droplets`); droplet creation, SSH execution, and GPU kernel execution are intentionally deferred to Milestones 2 to 4 (`NOT_RUN` in Milestone 1).
- **Evidence files:** `gate.log`, `build_meta.log`, `SHA256SUMS.txt`.
