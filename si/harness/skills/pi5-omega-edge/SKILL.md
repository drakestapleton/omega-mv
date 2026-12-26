---
name: pi5-omega-edge
description: "Operate, benchmark, and harden the pure OM-2 web, TLS 1.3, and SNI edge proxy stack on Raspberry Pi 5 hub. Use before touching Pi 5 edge services."
---

# Raspberry Pi 5 100% Pure-Omega Standalone Edge (`pi5-omega-edge`)

Standalone Pure-Omega edge (independent of Spark at runtime) for serving `www.aienos.com`, `aienos.com`, `interplane.io`, `hopbot.org`, and raw TLS passthrough for `hs.aienos.com` Headscale on `hub` (`192.168.1.192`, `4× ARM Cortex-A76 @ 2.4 GHz`, `7.7 GiB` RAM, Ubuntu `7.0.0-1023-raspi` `aarch64`).

## 1. Live Production Pi 5 Topology (`omega-edge.target`)

All **12 pure seeded-OM-2 systemd units** (`~26.8 MiB` total baseline RSS; `nginx.service` stopped & disabled; `headscale.service` `:4443` untouched) run under `omega-edge.target` (staging sources and unit templates live in `hub:~/work/pi-standalone/`):

| Role | Systemd Unit | Listen Addr | Notes |
|---|---|---|---|
| HTTP `:80` ACME + Redirect | `omega-http80` | `:80` | `O_NOFOLLOW` `/.well-known/acme-challenge/*` (`200`), allowlisted `301 -> https://`, `421` unknown Host |
| L4 TLS 1.3 SNI Router | `omega-sni` | `:443` | 4 `SO_REUSEPORT` workers, PROXY v1 to `:4446..4449`, raw TCP passthrough `hs.aienos.com -> 127.0.0.1:4443` |
| `www.aienos.com` Edge | `omega-edge-aienos` | `127.0.0.1:4446` | 4 workers, static `/var/www/aienos.com/current`, SSE proxy `/aien/` & `/now/`, `/agora/` |
| `aienos.com` Apex Edge | `omega-edge-apex` | `127.0.0.1:4447` | 2 workers, `301 -> https://www.aienos.com/` |
| `interplane.io` Edge | `omega-edge-interplane` | `127.0.0.1:4448` | 4 workers, static `/var/www/interplane.io`, in-process pure-OM-2 Git Dumb-HTTP, Forge anti-bot shield |
| `hopbot.org` Edge | `omega-edge-hopbot` | `127.0.0.1:4449` | 2 workers, static `/var/www/hopbot.org` |
| `/aien/` Chat + Arena | `omega-aien-chat` | `127.0.0.1:18110` | `aien-chat` (`68 KiB`), standalone grounded mode when Spark GPU router is offline |
| Agora Identity | `omega-agora` | `127.0.0.1:18132` | Pure-OM-2 `agora` (`190 KiB`), `/var/lib/aien-agora` |
| `/now/` Status SSE | `omega-now` | `127.0.0.1:4748` | Pure-OM-2 `omega-now` (`13 KiB`), replaces legacy Python `aien-floor` |
| Interplane Forge | `omega-forged` | `127.0.0.1:18480` | `forged-pi-prod` (`1.1 MiB`), backed by `/var/lib/interplane-forge` (`bind` from SD) |
| Online Compiler | `omega-playground` | `127.0.0.1:18490` | `om-playground-pi` (`50 KiB`) + pinned Pi `omc` + native `execpure` (Landlock ABI-3 + seccomp-BPF) |
| Strand Exchange | `omega-strand-hub` | `127.0.0.1:18491` | Pure-OM-2 `om-strand-hub` (`202 KiB`), `OLLMSP01` packs + `.spclip` in `/mnt/omega-sd/om-strand-hub` |

### Storage Layout (`/dev/sda2` + `/mnt/omega-sd`)
- **Root (`/dev/sda2`, `28 GiB`):** Keep `>= 25%` free (`>= 7.1 GiB`). Safely reclaim space when needed by pruning old `/var/www/aienos.com/releases/*` snapshots (strictly keeping `current`, `previous-release`, and the 3 newest) plus `sudo journalctl --vacuum-size=100M`. Never delete `~/spark-backup` or `headscale`/`vault` data unprompted.
- **MicroSD (`/dev/mmcblk0p1`, label `OMEGA_SD`, `117 GiB`, UUID `7201fe5b-1120-4a16-8c38-5e53bc0be503`):** Mounted persistently at `/mnt/omega-sd` (`defaults,noatime,nofail 0 2`) in `/etc/fstab` with **persistent bind mounts** (`none bind,nofail 0 0`: **never symlinks** under `O_NOFOLLOW` docroots!):
  - `/mnt/omega-sd/interplane-git` -> `/var/www/interplane-git` (auto-mirrored from Spark on every push via `spark:~/.local/lib/bazinga-git/sync.sh` -> `flock`-serialized `nice/ionice` `sync-to-hub.sh`, which also pushes signed `cat=GIT` events to `omega-fleet-watch`)
  - `/mnt/omega-sd/interplane-forge` -> `/var/lib/interplane-forge` (`interplane-store-owner` + `forge-data`)
  - `/mnt/omega-sd/om-strand-hub` (direct path in `omega-strand-hub.service`)
  - `/mnt/omega-sd/omega-fleet-watch` (`0700`, private keys + 7d/90d/1y binary rings + SHA-256 hash-chained `events.log` for `omega-fleet-watch.service` on `:18620`, UFW-restricted to `tailscale0` + `192.168.1.0/24` only, zero writes to `/dev/sda2`, bounded auto-pruner at `>= 75%` preserving `current`, `previous-release`, and 3 newest)
- **`/dev/sda2` I/O isolation:** Never write periodic telemetry or logs to `/dev/sda2` (`28 GiB` USB root, already exposed to D-state I/O spikes from `hive-receive` and `readings-window`). Put persistent data on `/mnt/omega-sd` and ephemeral state files on `/tmp` tmpfs.

### TLS Cert Renewals & Instant Rollback
- All 4 ECDSA P-256 certs live in `/etc/nginx/certs/<domain>/{fullchain.pem,key.pem}` and renew locally on Pi 5 via root cron `acme.sh` DNS-01 (`dns_gandi_livedns`) with `Le_ReloadCmd=/usr/local/sbin/acme-reload-omega.sh`.
- **1-command emergency rollback:**
  ```sh
  ssh hub "sudo systemctl stop omega-edge.target && sudo systemctl disable omega-edge.target && sudo systemctl enable --now nginx.service"
  ```

## 2. ARMv8.2 Pi 5 Portability & Process Gotchas

- **No `FEAT_DIT` on Cortex-A76 (`ARMv8.2-A`):** DGX Spark binaries (`ARMv9.2-A`) executing unconditional `MRS/MSR DIT` trap **`SIGILL` (exit 132)** on Pi 5. Guard with startup `/proc/cpuinfo` `Features` detection (`ts_detect_dit`: enable `dit 1` only when supported; retain constant-time `_core` crypto + key `scrub` everywhere).
- **15-character Linux `comm` truncation:** `pkill -x omega-edge-v3-opt` fails silently because `/proc/<pid>/comm` truncates names to 15 chars (`omega-edge-v3-o`). Never use `pkill -f` over SSH either; control via `systemctl` or saved master `$PID` (paired with a `getppid` watchdog inside workers so workers exit within `<= 250 ms` of master exit).
- **UFW port `80/tcp`:** Ensure `ufw` allows `80/tcp` from `Anywhere` (not only `192.168.1.0/24`) alongside `443/tcp` so HTTP→HTTPS redirects and ACME checks work externally.
- **Standalone offline notes:** `galaxy-live` and `research-agent` pause live Spark GPU telemetry while Spark boots bare-metal AienOS; static pages continue serving HTTP `200` on Pi 5, and `omega-aien-chat` serves grounded standalone chat + flying-balls SSE cleanly.
- **Direct LAN SSH fallback:** If Tailscale SSH alias `hub` (`100.64.0.3`) times out, connect over physical Ethernet (`drake@192.168.1.192`).
- **`verify_security.sh` on Pi 5 Cortex-A76:** `om/ecdsa_sign_test.om` issues unconditional `dit 1` (`SIGILL` exit `132` on ARMv8.2); run `ECDSA_TEST=/nonexistent scripts/verify_security.sh` on Pi 5 (`28/28 PASS`).

## 3. Edge Security & Live-Fire Anti-Bot Guardrails

1. **Component-wise `O_NOFOLLOW` root containment:** Leaf-only `O_NOFOLLOW` fails on intermediate directory symlinks (e.g., `/symdir/hostname` leaks). Always open docroot with `O_RDONLY|O_DIRECTORY|O_CLOEXEC`, then walk every intermediate path component with `O_NOFOLLOW` + `fstat(S_IFDIR)` + `fchdir` and open the final leaf with `O_NOFOLLOW`, mapping every `-ELOOP` (`-40`) to `403`. Use bind mounts (not symlinks) for `/var/www/interplane-git`.
2. **Trap-4 (`exit 104`) input bounds:** Guard every untrusted URI segment count, segment length, header count, and header length loop with explicit checks that return HTTP `400` or `403` cleanly instead of tripping Omega array/loop traps.
3. **Pre-fork Forge bot & 40-hex lane isolation:** Never bypass rate-limiting in async proxy mode on `forged` routes! Live internet crawlers targeting `/(blob|tree|raw|commits?)/<40-hex>`, `/blame/`, and `.patch` saturate `forged`'s `listen(64)` queue and trigger `fork()` OOM storms (`MemoryMax=96M`) if admitted unconstrained:
   - Detect heavy Forge paths + crawler UAs (`bot`, `crawl`, `spider`, `slurp`, `googleother`, `bytespider`, `claudebot`, `gptbot`, `meta-external`, `semrush`, `ahrefs`, `yandex`, `baidu`, etc.) inside `omega-edge-v3-pi` **before** `fork()` and **before** connecting to `127.0.0.1:18480`.
   - Cap the bot/40-hex lane to max `1` global in-flight slot (yielding to human requests) and reject excess immediately in-worker with `HTTP/1.1 429 Too Many Requests` + `Retry-After: 10`, while preserving an isolated human Forge lane (`10 r/s` per IP, burst `20`).
4. **Never pass `--filter=blob:none` to `interplane.io` dumb-HTTP Git:** `omega-edge-v3-pi` serves bare Git via dumb HTTP (`info/refs`, static packs), not smart `git-upload-pack` protocol v2. Partial-clone `--filter=blob:none` triggers recursive promisor `git-remote-http` retries on TLS drops and can wedge the client host; always resolve `refs/heads/main` with `git ls-remote` and use plain `git fetch` (or Spark's local `$HOME/git/<repo>.git` when on Spark).

## 4. Pure-OM-2 High-Concurrency TLS 1.3 Perf (`Rung 0 → Rung 3`)

- **Core concurrency architecture (`Rung 1`):** `4× SO_REUSEPORT` `pollfds` workers (`cpuset`-pinned, auto `prlimit` `RLIMIT_NOFILE=65536`, `getppid` watchdog), true HTTP/1.1 Keep-Alive + pipelining, coalesced 1-send Server Flight, `16,384 B` in-place TLS records, and `O_NOFOLLOW`+`S_IFREG`-gated hot static slab cache.
- **Compiler/silicon micro-optimizations (`Rung 3`):**
  - Pin the hottest 9 global buffers first (`X18..X26` hardware registers: zero `MOVZ/MOVK` reloads).
  - Use `layout Blk4K`/`Rec0` (`4096 B`) for single-instruction 64-bit `LDR X` / `STR X` without bounds-check branches, fused directly with ChaCha20 (`14` regs) + Poly1305 (`g_sc_slab64` pre-formatted HTTP `200` + body).
  - Use `send(..., MSG_MORE=32768)` per `4 KiB` chunk inside each TLS record and flush (`flags=0`) at record end so client decrypt overlaps server encrypt (`EAGAIN`/`g_c_tx` spill safe).
  - Eliminate handshake hotspots (`4.41 ms → 1.33 ms` server CPU on Pi 5): precomputed `26×16` P-256 `G` comb + Comba Solinas (`1,736 → 288 µs`), precomputed `32×8` Twisted Edwards `X25519(sk, 9)` Niels table (`921 → 163 µs`), global cached `SHA-256/512` `K`-tables, and in-place TLS flight encryption (closing cold `C=1` within `+360 µs` of OpenSSL ARMv8 ASM while beating Pi 5 `nginx` on `KA C=1/32/64/256/512` and `Cold C=64`).
  - Note: Neither `omc` (`28fca13d...`) nor `@ng a64` currently exposes user-facing `UMULH`, `SHA256H`, or `AESE/AESMC/PMULL` intrinsics; exposing those in `@ng a64` closes the remaining cold-HS / AEAD CPU gap.

## 5. Pure-OM-2 Physical LAN Tunnel (`omega-tunnel` `OMTN01`)

When DGX Spark runs Linux alongside Pi 5, replace Tailscale (`100.64.*`) and SSH reverse tunnels with `omega-tunnel` (`~/work/omega-tunnel/`, `135.6 KiB` static ELF, `228-320 kB` RAM) directly over physical Ethernet LAN (`192.168.1.192` ↔ `192.168.1.108:19430`, `~0.64 ms` RTT, `~391 Mbps` peak): mutual Ed25519 auth + ephemeral X25519 + monotonic-nonce `AEAD_CHACHA20_POLY1305` + `memfd`+`flock` anti-replay + strict peer & port allowlists.

## 6. Adversarial Hardening, Upstream Resilience & Safe Multi-Host Soak

### Pure-OM-2 Edge & Reverse-Proxy Invariants (`omega-edge/om/*.om`)
- **Coalesced TLS preread across `wk_handoff_proxy`:** Preserve buffered bytes from `g_c_rx[bid]` in `g_ts_prebuf` and drain via `ts_drain_preread` before calling `recv()` in the forked proxy child.
- **Rate-limiter FD ownership (`g_ev_rl_fd`):** In non-`--bench` mode, close the parent worker's `g_ev_rl_fd` copy after `fork()` (`wk_close_parent_rl`) and set `g_ev_rl_done` so RL is not queried twice and no FD leaks per proxy request (verify 10× non-`--bench` proxied requests keep `/proc/<worker>/fd` `before == after`).
- **Partial TLS 1.3 record & empty AppData slowloris:** Arm `g_c_phase_t0` on the first read in `WK_ST_HTTP_RD` (`wk_handle_read`), not only after a complete AppData record, so trickled partial TLS records or empty AppData frames still evict at `WK_HDR_TMO_NS` (`5 s`).
- **Trap-4 (`exit 104`) & RFC 8446 bounds:** Keep every untrusted parser/sender loop strictly below its `while ... bound N` limit (SNI/ALPN/key_share/extension lists, `ev_px_send_body` `it < 65000`), reject oversized forwarded request headers (`> 2048 B` single / `> 8192 B` combined) and upstream response headers (`> 8192 B`) cleanly with HTTP `400`/`502`, and enforce `> 16384 B` inner plaintext `record_overflow` in `ts_decrypt_rec`. Split complex checks into small helper words when `omc` hits its 16-register ceiling (Error 12).
- **Upstream proxy resilience (`"upstream connect error or disconnect/reset before headers"`):**
  - Use `pollfds`-based `ev_px_connect_wait` (`POLLERR|POLLHUP|POLLNVAL` + `EALREADY` `-114`) + `ev_px_probe_tcp` instead of bare `waitio(fd, 4, ctmo)`.
  - Retry up to 3 attempts (`50 ms`/`150 ms` backoff) on idempotent bodyless `GET`/`HEAD` connect/send/pre-header reset, and on `POST` **only** on pre-send connect failure (`591`).
  - Parse upstream `Content-Length` in buffered mode (`ev_rsp_parse_cl`) and reject mid-body truncation (`tot - uhend < up_cl`) with HTTP `502`.
  - Cap concurrent proxy children (`WK_MAX_PROXY_ACT = 32`) with a 2-fail worker circuit breaker + `250 ms` active TCP probe (`uh_sweep_probes`) for fast `503` shedding while dead and automatic `<= 250 ms` recovery to `200` on upstream restart.

### Safe Isolated Multi-Host Soak Procedure
1. **Never touch live `omega-edge.target`** (`:80`, `:443`, `:4446..4449`, `/usr/local/bin/omega-edge-v3-pi`) during hardening runs. Stage binaries in `hub:~/work/omega-edge-hardening/` on isolated ports (`18643`, `18448`, `18648`, `18680`, `18681`) with `--bind-any --max-conns/--max-sess --forge-port --forge-rtmo` and a temporary LAN-only UFW rule (`192.168.1.0/24` -> `18640:18655/tcp`).
2. **Drive multi-host traffic + telemetry:** Run `omega-edge/scripts/edge_adversarial_suite.py` (Lane 1 grammar/saturation, Lane 2 resilience + `SIGKILL` chaos, 300 s soak) from MacBook + Spark while capturing 1 s `/proc` telemetry via `omega-edge/scripts/pi5_soak_monitor.py` (verify `crashes == 0`, `vm_data_delta_kb == 0`, `fd_delta_end == 0`).
3. **Mandatory teardown:** Stop staging PIDs, delete staging `/tmp` artifacts and the temporary UFW rule (`ufw status` confirms removal), and verify live `https://interplane.io/` still returns HTTP `200`.

### Browser-Facing Pure-OM-2 HTTP & Ring Invariants (`omega-fleet-watch`, internal dashboards)
- **Never write `400 Bad Request` on 0-byte idle preconnect sockets (RFC 9112 §9.8):** Real browsers open spare speculative TCP sockets while the user reads a page. A sequential `accept()` loop that times out and writes `400 Bad Request` onto a 0-byte socket poisons the browser's pool so the next link click renders `bad request`. Always use a multi-slot `pollfds` waiting pool (silently `fclose` 0-byte EOF/idle sockets with zero response; send `400` only on malformed non-empty bytes), allow `>= 8 KiB` single header lines (sibling services on the same IP share `Cookie:` headers across ports), answer `/favicon.ico` with `204 No Content`, pass `MSG_NOSIGNAL` (`16384`) to `send`, and verify with a real 3s-idle preconnect + headless Chrome click test (not `curl` alone).
- **Ceiling division for downsampling & streaming hash-chain reloads:** Use ceiling division (`div add n (K-1) K`, never floor `div n K`) when striding series into fixed `bound` loops so `n = K+1..2K-1` does not yield `step=1` and crash with Trap 4 (`exit 104`). Stream append-only hash-chained logs in chunks on reload (never a single `read(65536)` that slices a record mid-line) and write a `prev=0000...` `prior_head=` epoch-anchor record on ring wrap while keeping `seq` monotonic.
