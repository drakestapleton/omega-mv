# `omega-droid-net` — Trustless Distributed Compute Mesh & Deterministic Verification Fabric

![Omega Droid Network — 5-Continent K6 Encrypted Mesh](docs/omega-droid-net-release.png)

> **Zero-Ask Pledge:** Nothing for sale. No login, no email wall, no waitlist, no telemetry, no cookies, and zero trackers. Licensed under **Apache-2.0 WITH LLVM-exception**.

## Loop 2 — Trustless Distributed Compute via Deterministic Verification

`omega-droid-net` is the distributed transport, ledger, and deterministic verification layer for an AlphaZero-style self-play habitat on bare silicon. Instead of waiting on institutional compute allocations, commercial clouds, or trusted SaaS coordinators, any external GPU, CPU, Raspberry Pi 5, or DGX Spark node can pull self-contained work units and return cryptographically verified compute—covering 4D $SU(3)$ Yang-Mills lattice runs, $L>12$ peeling, combinatorial colliders, and kernel schedule search—checked offline by `.omp` witnesses, SHA-256 chains, Lean 4 proofs, and an Ed25519 receipt ledger.

Think of it like a **proof-checked clearinghouse for bare-metal compute**: untrusted remote nodes do the heavy math, and every returned result must clear deterministic hash, proof, and tamper gates before it is credited or merged. The entire node stack ships as **4 standalone static Linux ELF binaries** compiled from **100% Pure Seeded Omega (`OM-2`)** (`zero C`, `zero libc`, `zero Go`, `zero Docker`, `zero Python`) that turn any `aarch64` or `x86_64` host into a verified compute and mirror peer in **30 seconds**:

1. **Read-Only Git & Strand Mirror (`omega-forge-mirror`, `29 KiB` ARM64 / `165 KiB` x86_64):** Serves plain `git clone` mirrors, work-unit inputs, and `OLLMSP01` strand packs on `:8080` with zero nginx or Apache (`GET`/`HEAD` only, refuses `..` traversal with `403`, refuses `0.0.0.0` wildcard bind).
2. **Zero-Account Encrypted Peer Mesh (`omega-droid-node`, `118 KiB` ARM64 / `731 KiB` x86_64):** Connects distributed compute nodes into an authenticated `OMTN01` mesh (`:19431`, mutual RFC 8032 Ed25519 + ephemeral X25519 + `AEAD_CHACHA20_POLY1305` + `memfd` anti-replay ring) in `~636 KB` RAM—zero third-party control planes.
3. **Offline Ed25519 Compute & Integrity Ledger (`omega-credit-ledger`, `45 KiB` ARM64 / `275 KiB` x86_64):** Independently verifies peer probes and work-unit completions across continents, emits Ed25519-signed `OMDN01` receipts, and checks them offline fail-closed (1-bit tamper refused with `exit 1`).
4. **Planetary Wormhole Executable-Gene Relay (`omega-wormhole-relay`, `24 KiB` ARM64 / `145 KiB` x86_64):** Runs as persistent `omega-wormhole.service` (`:19140`, `20–100 KiB` live RSS) validating `OMGW01` MTU-1500 executable-gene datagrams (`<= 1,440 B`), enforcing fail-closed HMAC (`401`), epoch basis (`426`), replay (`409`), forged-`3xx` stop demotion (`emitted_stops=0`), proof-carrying `OMBS01` epoch promotion (refusing `7/7` colluding-quorum bloat `occ=2` with `rc=74`), and Byzantine peer quarantine (`bad>=3`).

### Non-Negotiable Epistemic Floor

- **Fail-Closed Verification:** Every accepted work unit and receipt requires deterministic `.omp`/SHA-256 parity across ISAs, upstream formal proof gates (`0 sorry`, `0 native_decide`, `-DwarningAsError=true`, `axioms: [propext, Classical.choice, Quot.sound]`, and `broken-model negative controls refuted`), and executed load-bearing negative controls & mutation kills (1-bit signature/ciphertext/proof flips refused fail-closed).
- **Honest Boundaries:** `omega-droid-net` itself is pure seeded `OM-2` transport, mirror, relay, and Ed25519 ledger code (formal proofs live in the upstream work-unit repositories); unbuilt automation and unexecuted hardware paths stay explicitly marked `OPEN`, `NOT_RUN`, or `NOT_QUALIFIED` below until an immutable receipt lands.

---

## Try It in 30 Seconds (Raspberry Pi 5 or `$4` Linux VPS)

```bash
git clone https://github.com/drakestapleton/omega-droid-net.git
cd omega-droid-net
sudo ./scripts/join.sh <your-region-code>   # e.g. nyc, lon, tok, home-pi5
```

`join.sh` detects `x86_64` vs `aarch64`, verifies `bin/SHA256SUMS.txt` (`8/8 OK`), runs `omega-droid-node selftest` and `OMGW_SELFTEST=1 omega-wormhole-relay`, generates a local Ed25519 identity (`/etc/omega-droid/droid.{key,pub}`), starts `omega-droid.service` (`:19431`), `omega-forge-mirror.service` (`:8080`), and `omega-wormhole.service` (`:19140`), and emits your first signed `OMDN01` receipt.

### Verify It Yourself Offline

```bash
cd bin && shasum -a 256 -c SHA256SUMS.txt
./omega-droid-node-a64linux selftest          # on ARM64 / Pi 5 (or -x86linux on x86_64)
./omega-credit-ledger-a64linux verify receipts.log
```

---

## Measured Live Reference Mesh (5 Continents, 2026-11-30)

- **6 global nodes (`or`, `ca`, `eu`, `br`, `jp`, `au`):** `30/30` directed `K_6` `OMTN01` encrypted handshakes PASS; rogue Ed25519 key refused fail-closed (`code=21`).
- **Simultaneous global stress test:** `60/60` concurrent inter-continental sessions PASS, `632–636 KB` live RSS per node, `0` service restarts.
- **Global Git mirror check:** `24/24` live `git ls-remote` across 6 continents (`4` flagship repos) + `6/6` `403 Forbidden` on `/../etc/passwd`.
- **Pi 5 ARM64 offline credit ledger check:** `6/6` real 5-continent Ed25519 receipts verified (`verified=6 rejected=0`); 1-bit signature flip refused (`exit=1`).
- **Rung 10 Planetary Wormhole Gene Federation (`2026-12-02`, [Evidence Receipt](docs/evidence/gcp_omnet_r10_wormhole_world.md), [Live Zenodo Paper #137 `10.5281/zenodo.24753486`](https://zenodo.org/records/24753486)):** `7/7` native `x86_64` `OMGW_SELFTEST=1` PASS; all `2,800` real unseen held-out genes (`38` `OMGW01` datagrams) teleported across 5 continents to `7/7` bit-identical `exec_digest=0xdb8e60de94fbb2de` & `world_gene_root=0xc2775d794eebf461` (`0` errors, `poison_exec=0`); live cross-continent `OMBS01` epoch `1->2` (`0` drops, `7/7` colluding-quorum bloat refused `rc=74`); cascading `JP+BR` 2-continent partition + Byzantine quarantine (`mask=128`) + `OMAE03` heal (`0x2170f0a31b297e9b`); 3-platform offline Ed25519 `OMDN01` verification (`7/7 rc=0`, 1-bit tamper `rc=1` on MacBook, Spark, Pi 5); persistent `omega-wormhole.service` enabled on all `6/6` exits (`omega-droid,omega-exit,omega-forge-mirror,omega-wormhole = active,active,active,active`, `20–100 KiB` RSS).
- **Rung 11 Cross-ISA `W^X` `x86_64` & `OMSK01` Skill DAG Federation (`2026-12-02`, [Evidence Receipt](docs/evidence/gcp_omnet_r11_cross_isa_dag.md), [Live Zenodo Paper #138 `10.5281/zenodo.24755314`](https://zenodo.org/records/24755314)):** `7/7` live GCP `x86_64` regions compiled all `2,800` real unseen genes natively into `W^X` silicon (`9.65×–10.13×` speedup, `max 305 B <= 512 B`, `maps_rwx_count=0`, `strace -f` `openat=unlinkat=execve=fork=clone=0`) with bit-exact `exec_digest=0xdb8e60de94fbb2de` matching Apple Silicon, Spark, and Pi 5; `4` canonical `OMSK01` composable skill DAGs achieved cross-ISA bit-exact `dag_exec_digest=0xe4036fac4f25eb7c` (`world_dag_root=0x5cc7169adb6eabc9`, `rc=84/85/86/89` `100%` refused, 3-platform Ed25519 tamper `rc=1`, `REMAINING_TMP=0`, all `6/6` persistent exits `active,active,active,active`, `bin/SHA256SUMS.txt` `8/8 OK` untouched).
- **Rung 12 Zero-Trust `OMZK-GENE` & Split-Continent Blind `OMFHE-GENE` Federation (`2026-12-02`, [Evidence Receipt](docs/evidence/gcp_omnet_r12_zk_fhe.md), [Live Zenodo Paper #147 `10.5281/zenodo.24757313`](https://zenodo.org/records/24757313)):** MacBook client kept `client_secret.sk` strictly local (`sk_in_req=0`, `STRACE_SK_ACCESS_HITS=0`) while all `7/7` live GCP `x86_64` regions across 5 continents ran HES v1.1 128-bit Depth-2 RLWE/BFV (`ring_degree=4096`, `log2_q=108 <= 109`, `depth=2`) + Goldilocks $\mathbb{F}_{p^2}$ FRI ZK-STARKs (`279,360 B` `OMZG01`, `field_bits=64`, `extension_degree=2`, `blowup=16`, `fri_queries=44`, `pow_grinding_bits=16`, `conjectured_soundness_bits=128`, `proven_johnson_bits=104`) blindly, returning byte-identical `410,432 B` responses matching Pi 5 LAN (`planetary_root=0xd34282ceaed85e74`, `0/4,096` mismatches, `7/7` 1-bit tampers refused `rc=61` BEFORE decryption, `forged_credit=0`, 4-ISA parity exact, 3-platform Ed25519 tamper `rc=1`, `REMAINING_TMP=0`, all `6/6` persistent exits `active,active,active,active`, `bin/SHA256SUMS.txt` `8/8 OK` untouched).

## What Is NOT Built Yet (Honest Scope)

- **Automatic public TLS/DNS provisioning for community joiners:** `omega-forge-mirror` serves plain HTTP on `:8080` today; putting TLS 1.3 (`omega-edge` `:443`) + public DNS in front of new community nodes is manual today.
- **Automated multi-tenant credit exchange & automatic repo push-gossip:** `omega-credit-ledger` verifies signed uptime receipts offline today; automated credit redemption and peer-to-peer Git push replication without operator scripts are not built yet.
- **Android / iOS native mobile VPN app:** Linux `x86_64`, Linux `aarch64`, and macOS Apple Silicon work today; a native mobile `VpnService` wrapper is not built yet.

## Rebuild From Pure `.om` Source

```bash
sh scripts/build.sh
```

## License & Trade Names

Licensed under **Apache-2.0 WITH LLVM-exception** (see [LICENSE](LICENSE) and [NOTICE](NOTICE)).
