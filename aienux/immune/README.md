<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `omega-immune` — The Omega Living Immune Labyrinth

> **Plain-English Summary (CEO / Security-Lead Overview):**
> Modern automated scanners and exploit bots hit internet services thousands of times per second at near-zero cost to the attacker, while traditional honeypots and WAFs burn gigabytes of RAM, run Python/Node/C parsers with memory-safety bugs, and can be melted by thermal or disk-flood DoS attacks. **`omega-immune`** is a **100% legal, strictly inbound defensive deception engine** written from scratch in pure seeded **Omega (`om2`)** — compiling to a **`62.55 KiB` (`64,048 B`) static Linux AArch64 executable** in standalone Pure Omega, zero heap allocation, and zero external dependencies. Legitimate visitors hit `/`, `/health`, and `/receipts` at **33,811 requests/sec (`29.6 µs`)** with zero friction. Automated attackers probing scanner decoys (`/wp-admin`, `/.env`, `/.git`, etc.) or sending exploits (SQLi, XSS, path traversal, Log4Shell JNDI, HTTP smuggling) are silently routed into a **bounded synthetic labyrinth** guarded by escalating SHA-256 Proof-of-Work challenges (`12 → 16 → 20` leading zero bits): the attacker burns **2,344× (depth 0) to 261,191× (depth 2) more CPU time** solving challenges than our `62.6 KiB` defender spends verifying them (`1.65–3.30 µs`), while responses stay strictly **smaller than the attacker's request (`0.313×` aggregate amplification, `<= 512 B`)** so it can never be abused as a DDoS reflector. Novel attack patterns are classified inside Linux's **`execpure` kernel jail** (Landlock ABI-3 + 5-syscall seccomp-BPF + `RLIMIT_NPROC=0`), compiled live by `omc` in **`0.52 ms`** into a `1,000 B` static antibody, and vetted across a **4-strand Byzantine Fault-Tolerant (BFT) anti-poisoning gate** before hot-reloading. Built-in **"Unmeltable Spark" hardware protection** reads `/sys/class/hwmon/hwmon0/temp1_input` directly in pure `.om` (`GREEN < 72 °C` / `AMBER 72–82.9 °C` shed / `RED >= 83 °C` fail-closed until `< 68 °C` hysteresis + **`47.9 µs` deterministic Safety Reset**), while a **1,024-slot (`<= 256 KiB`) bounded SHA-256 forensic ring ledger** makes SSD exhaustion impossible while catching any 1-bit tamper.

- **Evidence Class:** `MEASURED_DGX_SPARK_GRACE_A64` (pinned Cortex-X925 `CPU 7`, `3.9 GHz`; clients on Cortex-A725 `CPUs 10–14`, loopback `127.0.0.1:18740` ONLY)
- **Pinned Seeded Compiler:** `seed/out/omc` (`sha256: 28fca13d44054e26f78c33d1753fd5c005d08e9144d95985c90bd75b60885072`)
- **Hardware Performance & 500-Bot Receipt:** [`docs/evidence/RECEIPT.md`](docs/evidence/RECEIPT.md)
- **37-Vector MITRE CWE / CVE / CISA KEV Security Receipt:** [`docs/evidence/CWE-CVE-SECURITY-RECEIPT.md`](docs/evidence/CWE-CVE-SECURITY-RECEIPT.md)
- **Raw Machine-Readable Evidence:** [`docs/evidence/results.json`](docs/evidence/results.json)
- **Verified Checksums (`shasum -a 256 -c`):** [`docs/evidence/SHA256SUMS.txt`](docs/evidence/SHA256SUMS.txt)

---

## Legal, Network & Ethical Boundaries (Strict Guardrails)

`omega-immune` is **100% passive, inbound defensive deception**:
- **NEVER hacks back.** Zero outbound network connections (`connect` is never called by the server; `socknew` binds loopback `127.0.0.1` ONLY).
- **NEVER serves exploit payloads, malware, or active scripts back to clients.** Labyrinth pages are inert, deterministic plain-text canary markers (`<= 512 B`).
- **NEVER amplifies traffic.** Every decoy/labyrinth response is dynamically clamped strictly below the attacker's inbound byte count (`bytes_out / bytes_in < 1.0`, aggregate measured ratio `0.313×`), preventing DDoS reflection.
- **Privilege-separated by construction.** The network-facing `62.55 KiB` server (`bin/omega-immune`) never imports or invokes `fork` or `execprog`; live antibody compilation (`bin/immune-vaccine`, `53.96 KiB`) and forensic chain verification (`bin/forensic-ledger`, `18.55 KiB`) run as separate binaries.

---

## Five Core Capabilities (Measured on DGX Spark CPU `7`)

### 1. 1,000-to-1+ Asymmetric Legal Proof-of-Work Labyrinth (`om/omega_immune.om`)
- **Fast-Path Real Traffic:** `/`, `/health`, and `/receipts` bypass all challenges (`33,811 RPS` keep-alive, `29.58 µs` avg; `0.103 ms` p50 during 64× Slowloris; `0.146 ms` p50 while 500 bots are simultaneously connected).
- **Escalating SHA-256 PoW (`12 → 16 → 20` leading zero bits):** Single-use server-issued 64-bit seeds backed by `getrandom` CSPRNG and a fixed 2,048-slot anti-replay ring (`60 s` TTL).
- **Measured Asymmetric Compute-Drain (Hardware-SHA2 OpenSSL Attacker vs Scalar-OM-2 Defender):**
  - **100-Bot Cohort (Depth 0 `12`-bit):** Attacker burned `450,318` hashes (`386.19 ms`) vs defender **`164.77 µs` total (`1.648 µs/verify`)** → **`4,503 : 1` hash work / `2,344 : 1` real CPU-time ratio**.
  - **Depth 1 (`16`-bit):** `52,582` hashes (`36.64 ms`) vs **`2.77 µs`** → **`13,237 : 1` real CPU-time ratio**.
  - **Depth 2 (`20`-bit):** **`1,240,246` hashes (`860.89 ms`)** vs **`3.30 µs`** → **`261,191 : 1` real CPU-time ratio**.

### 2. Live Self-Vaccinating Antibody Compiler (`om/immune_vaccine.om` + `om/immune_classify.om`)
1. **Disposable `execpure` Classification:** Untrusted payload bytes are piped to `bin/immune-classify` (`2,584 B` static ELF) inside Linux **`execpure`** (Landlock ABI-3 + 5-syscall seccomp-BPF + `RLIMIT_NPROC=0`).
2. **Polyglot-Immune Codegen + Sub-Millisecond `omc` Compilation:** Signature bytes emit strictly as decimal integer literals (`0..255`, `CWE-78`/`CWE-94` impossible) and compile live via `omc` in **`522 µs` (`0.522 ms`)** to a **`1,000 B` static ELF**.
3. **4-Strand BFT Anti-Poisoning Gate (`11.56 ms` across 4 `execpure` strands):** Attack recall (`100%`), 12 golden legitimate routes (`0%` false positives), boundary/zero-trap checks (`0 B`, `1 B`, `4,096 B`), and specificity quorum (`len >= 6`, unanimous `4/4`).
4. **Negative Control (`V31`):** All **6/6** attacker-crafted poison payloads (`/health`, `/`, `/receipts`, `HTTP/1.1`, `Host: 127.0.0.1`, `/ab`) were refused (`VACCINE_POISON_REJECTED`).

### 3. Hardware Thermal Circuit Breaker & Sub-2 ms Safety Reset ("Unmeltable Spark")
- Pure-OM-2 sysfs reader (`--thermal-path`, default `/sys/class/hwmon/hwmon0/temp1_input`, live Spark read `52,100 m°C` = `52.1 °C`):
  - **`GREEN` (`< 72,000 m°C`):** Full normal operation.
  - **`AMBER` (`72,000..82,999 m°C`):** Sheds labyrinth/PoW (`HTTP 503 thermal_shed`) and refuses `bin/immune-vaccine` live compiles (`exit 75`, `VACCINE_THERMAL_SHED`), keeping `/`, `/health`, `/receipts` live `200 OK`.
  - **`RED` (`>= 83,000 m°C`, latched until `< 68,000 m°C` hysteresis):** Fails closed on external intake (`HTTP 503 thermal_trip`) while keeping `/health` (`ok thermal=RED`) and `/receipts` live.
  - **Deterministic Sub-2 ms Safety Reset (`V34`):** Cooling `< 68 °C` executes `safety_reset` in **`47.89 µs` live (`18.37 µs` via `--safety-reset-check`, `>40×` faster than `2 ms`)**, clearing PoW/attack state back to `GREEN` with `0` crashes, `0` leaked FDs, and an intact forensic chain.

### 4. Bounded Disk-Flood Ring-Buffer SHA-256 Forensic Attribution Ledger (`om/forensic_ledger.om`)
- Append-only `CWE-117`-immune FIPS 180-4 SHA-256 hash chain capped at **`FL_MAX_RING_SLOTS = 1,024` entries (`<= 256 KiB` hard SSD ceiling)**.
- Under a 1,250-probe disk flood (`V35`), the ring cleanly rotated (`ring_wraps = 1`, `49.56 KiB <= 256 KiB`), anchored `seq=1` (`RING_EPOCH_WRAP`) to the prior window's head digest, passed `bin/forensic-ledger verify-chain` (`CHAIN_VERIFIED`), and still caught a 1-bit tamper (`CHAIN_TAMPER_CAUGHT`).

### 5. Head-to-Head Comparison on DGX Spark CPU `7` (500 Simultaneous Bots)

| Metric (Single Core: Cortex-X925 `CPU 7`) | **Pure-OM-2 `omega-immune`** | **Python 3.12 (`TCP_NODELAY`)** | **Node.js v24 (`node:http`)** |
|---|---:|---:|---:|
| **Server Binary Size** | **`62.55 KiB`** (`64,048 B` static) | `7.48 MiB` (`122.5×` larger) | `117.2 MiB` (`1,918.8×` larger) |
| **Cold Start to Ready Port** | **`1.00 ms`** | `25.43 ms` (`25.4×` slower) | `35.96 ms` (`36.0×` slower) |
| **RAM at 500 Simultaneous Open Bots (`VmHWM`)** | **`548 KB`** (`0.54 MiB`) | `21,500 KB` (`39.2×` more) | `73,428 KB` (`134.0×` more) |
| **Peak `VmHWM` Under 500-Bot + 100-PoW Storm** | **`2,728 KB`** (`2.66 MiB`) | `33,260 KB` (`12.19×` more) | `86,364 KB` (`31.66×` more) |
| **500-Bot Simultaneous Trap Wave Time** | **`31.96 ms`** (`500/500`) | `103.27 ms` (`3.23×` slower) | `98.83 ms` (`3.09×` slower) |
| **Fast-Path `/health` Keep-Alive (`C=1`)** | **`33,811 RPS`** (`29.58 µs`) | `23,028 RPS` (`43.43 µs`) | `23,736 RPS` (`42.13 µs`) |
| **PoW Verify Latency (avg, 100× 12-bit)** | **`1.648 µs`** (`2,344:1` drain) | `2.675 µs` (`1.62×` slower) | `8.702 µs` (`5.28×` slower) |
| **Strict `CWE-444` HTTP Smuggling (4/4 classic)** | **`4/4` `400` REJECTED** (`9/9` ext.) | **`0/4`** (`[200,200,200,200]` FAIL) | `4/4` `400` REJECTED |
| **Hardware Thermal Breaker + Bounded Disk Ring** | **YES** (`47.9 µs` reset, `<=256 KiB`) | No | No |
| **Post-Attack Open FDs / Crashes** | **`5 -> 5` (`0` leak, `0` crash)** | `4` | `22` |

---

## Quick Build & Verify (Linux AArch64 with Seeded `omc`)

```sh
# 1. Verify pinned omc SHA-256 & build all pure-OM-2 static ELFs (< 64 KiB enforced)
sh scripts/build.sh

# 2. Verify deterministic sub-2 ms Safety Reset CLI check
./bin/omega-immune --safety-reset-check

# 3. Run pure-OM-2 8-gate functional & adversarial verification on CPU 7
taskset -c 7 ./bin/omega-immune 18740 /tmp/imm.ledger /tmp/imm.rules &
SPID=$!
taskset -c 10 ./bin/immune-gate 18740 ~/canon/omega-mv/seed/out/omc "$PWD/bin/immune-classify"
./bin/forensic-ledger verify-chain /tmp/imm.ledger
kill "$SPID" && wait "$SPID" 2>/dev/null || true

# 4. Run full 37-vector red-team battery + thermal/ring-cap + 500-bot 3-way benchmark
taskset -c 10-14 python3 scripts/break_immune.py

# 5. Verify cryptographic checksums of all tracked sources & receipts
shasum -a 256 -c docs/evidence/SHA256SUMS.txt
```

---

## Honest Scope & Limits

1. **Loopback Plain HTTP/1.1 Only:** `omega-immune` binds strictly to `127.0.0.1` over plain HTTP/1.1 (no built-in TLS 1.3 or HTTP/2). Any public edge deployment requires a TLS terminator and L4 SYN-cookie/rate-limiting (`nftables`) in front of it.
2. **1,023-Socket `pollfds` Ceiling:** `omc`'s `pollfds` slice caps at `8,192 B` (`1,024` descriptors = `1` listener + `1,023` concurrent clients). Filling all `1,023` slots with Slowloris sockets blocks new accepts for up to `HDR_TMO_NS = 2.0 s` until the reaper evicts them (`408`).
3. **Scalar OM-2 SHA-256 vs Hardware ARMv8 SHA2:** `om/sha256.om` is pure scalar OM-2 (no ARMv8 SHA2 crypto instructions), whereas the Python/OpenSSL attacker uses hardware SHA2 acceleration; even with that ~30× per-hash handicap, `omega-immune` still achieves `2,344 : 1` (depth 0 cohort) to `261,191 : 1` (depth 2) real CPU-time drain.
4. **Active-Window Ring Rotation:** Bounding the disk ledger to `1,024` entries (`<= 256 KiB`) guarantees SSD safety under infinite flood, which means entries older than the active 1,024-entry window are rotated out (with the previous window's head digest preserved in `seq=1` `RING_EPOCH_WRAP`); operators wanting long-term archival should ship rotated windows off-box.
