# `OM_WAIST_V1.1`: Omega Halo Globally Aligned Immortal Hourglass Waist Specification

**Status:** Normative for Omega Halo Milestones 2 through 7 (Complete Immortal Compute Waist; pure Seeded Omega `OM-2`, zero C/gcc, zero Python/shell hot-path scaffolding; declarative manifest header remains `# OM_WAIST_V1` for wire/CLI backwards compatibility).  
**License:** Apache-2.0 WITH LLVM-exception (see [LICENSE](../LICENSE) and [NOTICE](../NOTICE)).  
**Canonical Policy IRs:**
- [src/halo_enroll_policy.om](../src/halo_enroll_policy.om) -> `artifacts/halo_enroll_policy.oir` (`SHA-256 0c6db1cdbfdcae793e179e3d745f597ebc807447406ce615e15f921f9394ef68`)
- [src/halo_crdt_policy.om](../src/halo_crdt_policy.om) -> `artifacts/halo_crdt_policy.oir` (`SHA-256 3914bb4b840510dcb0d9e52b52e482c8332dd3f033234470cce857d9b40348b5`)
- [src/halo_crypto_policy.om](../src/halo_crypto_policy.om) -> `artifacts/halo_crypto_policy.oir` (`SHA-256 44e8207b313c20bd92a4e8c53ef0bcc1d826125b7c75e144940cae55bcced627`)
- [src/halo_carrier_policy.om](../src/halo_carrier_policy.om) -> `artifacts/halo_carrier_policy.oir` (`SHA-256 3812880dcac0d92fff0f73aa6a57ea4da728d0d7bd29e81dccba5017df5266fe`)
- [src/halo_compute_policy.om](../src/halo_compute_policy.om) -> `artifacts/halo_compute_policy.oir` (`SHA-256 ccadf1cc20008c7cc1d1a7e804e27d4c3dc7d50607ff4be52cc0090a00a5f9a1`)
- [src/halo_immortal_policy.om](../src/halo_immortal_policy.om) -> `artifacts/halo_immortal_policy.oir` (`SHA-256 73f3f9f31e5afccd7b78e47e6c9e884732d35d33e109400e0c5e789d4417a07b`)

## What This Unlocks

`OM_WAIST_V1.1` aligns Omega Halo's 4-contract hourglass waist directly with the global 4-layer architecture locked in `ADR 0047` (`aien-architecture-mv` `ad839a6` + Amendments `2026-12-12b` and `2026-12-12c`), the global `MAGIC_REGISTRY.tsv` uniqueness gate (`b01638d`, `57` rows including `OMEV02` + `omega-conductor` and `OMHC01`/`OMST01`/`OMWH01`/`OMWQ01`/`OMUP01`/`OMDT01` with zero collisions), the canonical Intelligence Compiler contracts in `omega-immortal` (`584595b`), the zero-axiom deductive proof kernels in `omega-evidentia` (`3c5f77a`: patched `OMEV01` `0e664d3d...` + `OMEV02` `d5211fa1...`), the fail-closed `OSC1IR v2` (`version=10`) lifter in `omega-inspector` (`904ef25`), the 6-droid Science Council in `omega-droids` (`752d817`), and cross-vendor Pure-OM-2 silicon (`GB10`, `H100 sm_90`, `MI300X`/`MI325X`):

1. **Compute & Mechanism Unit (`COMPUTE_IR` / `MECHANISM_SLOT`):** Canonical portable `OSC1IR` / `OSC1IR v2` (`version=10`) + proof capsules (`OMEV01`, `OMEV02`, `OMPC01`, `OMRC01`, `OMSC01`) bound directly to `omega-immortal`'s canonical weight-free mechanism contracts (`OMUM01`, `OMPT01`, `OMIA01`, `OMCR01` + `om-kernel`, `OMGN01`), retiring the earlier M2 placeholder `OMMX01`.
2. **Confluent Memory (`CONFLUENT_MEM`):** Layer 2 `bazinga` (`495a3e5`) convergent `OMZA01` proof lattice + join-semilattice CRDT engine (`halo_crdt_policy.om`, `OMHLV1`, `OMQT01`, `OMWQ01`) with commutative/associative/idempotent merge and monotonic 1-strike fraud dominance projected atomically into live seed allowlists and leases with zero restarts.
3. **Cell Wall & Energy (`CELL_WALL`):** Layer 1 `open-humanity` constitutional root (`CONSTITUTION.md`, Personal Data Firewall) + Layer 4 `omega-halo` cryptographic `OMPR01` (192 B) personal isolation, Personal Blind-Relay Wormholes (`OMWH01`), Two-Tier Admission (`OMBN01` useful-work Base VPN onboarding vs strict `OMRC01` `T > 0` Express/GPU/`oh-infer` compute), metered `OMHC01` (176 B) exit consumption receipts, monotonic `OMQT01` (176 B) quarantine, Turing-bonded bridges (`>= 5` Turings + `>= 3` witnesses), and strict non-escalation boundaries.
4. **Agile Envelope (`AGILE_ENVELOPE`):** Explicit algorithm-agile prefix (`hash_alg_u16`, `crypto_suite_u16`, `carrier_id_u16`) on every directory, admission, striping, wormhole, and quorum frame (`OMSD01`, `OMEN01`, `OMTN01`, `OMST01`, `OMWH01`, `OMWQ01`), plus zero-IP `om://` naming replacing raw IPs in protocol laws.

---

## 0. Global Four-Layer Hierarchy (`ADR 0047`), Two-Tier Admission & Non-Escalation

### 0.1 ADR 0047 Four-Layer Stack

Every repository stays modular in its canonical Interplane home and composes strictly across these four layers:

| Layer | Canonical Repositories & Pins | Role in the Global Fabric |
|---|---|---|
| **Layer 1: Constitutional Root** | `open-humanity`, `aien-architecture-mv` (`ADR 0047` + Amendments `2026-12-12b`/`c`, `MAGIC_REGISTRY.tsv`) | Thin constitutional governance root: `CONSTITUTION.md`, Personal Data Firewall, Pure `OM-2` `oh-share` & `oh-infer` capability bounds, global Two-Tier Admission policy, and zero-collision magic registry. |
| **Layer 2: Confluent Proof Lattice** | `bazinga` (`495a3e5`) | Convergent `OMZA01` state ledger enforcing Ed25519-verified `OMQT01` quarantine/revocation trailers in Bridge & Funnel parsers and `OMIN01` `max_cycles` budgets in `admit-atom`. |
| **Layer 3: Encrypted Mesh & Relay** | `omega-droid-net`, `omega-fleet`, `omega-telepathy`, `omega-zeroip` | Multi-continent `OMTN01` mesh & Bazinga tunnel, fleet dispatch, sub-ms LAN personal-cell fabric (`omega-telepathy`), and L2 raw Ethernet / `om://` / DTN queue (`omega-zeroip`). |
| **Layer 4: Access Perimeter & Proof Spine** | `omega-halo`, `omega-exit`, `p2126` (`omega-inspector` `904ef25`, `synapse-claims` `e3732ff`, `interplane-native`) | `OMPR01` (192 B), `OMHLV1` (192 B), `OMQT01` (176 B), `OMHC01` (176 B exit consumption receipt), `OMSD01`, `OMEN01`, `OMST01` (`K-of-N` GF(256) stripes), `OMWH01` (blind-relay wormhole), `OMWQ01` (256 B 3-witness quorum); multi-VPS routers (`omega-exit`); fail-closed `OSC1IR v2` (`version=10`) lifting & `672 B` `OMSC01` (`omega-inspector`); pinned `OMFB01` with 8,192-frame rotation (`synapse-claims`); pinned `OMRC01 + OMIN01` landing (`ipl-v2`). |

### 0.2 Clarified Two-Tier Admission Policy (Reconciling ADR 0047 & `omega-halo`)

Zero free rides exist anywhere (`quota = 0` for unverified peers). Admission separates low-risk Base VPN onboarding from scarce Express and GPU compute quotas:

| Tier | Entry Proof Required | Granted Resource & Hard Ceilings |
|---|---|---|
| **Unverified / Quarantined** | None, invalid witness, or `>= 3` strikes (`OMQT01`) or 1-strike fraud | **`quota = 0`** across all VPN exits, Express lanes, bridges, and compute queues. Read-only `OMBN01` pull and proof submission stay permissionless. |
| **Tier 1: Base VPN Onboarding (`lane = 1`)** | Nonce-bound ~10s verified `OMBN01` useful scientific/mirroring work (LABS / Covering Array via `src/halo_science_shard.om`; server-verified, zero client self-declaration) | Bounded `5 GiB/day` (`5120 MiB/day`) Base VPN egress on public seeds, hard-capped by the per-VM `100 GiB/month` GCP base breaker, `max_base = 100` active base leases, and volatile RAM-only `/24` anti-Sybil bucket (`max_prefix = 2`). |
| **Tier 2: Express Lane, Contributor Reserve & All Compute (`lane = 2`)** | Server-verified **`OMRC01`-proven positive Turing breakthrough ($\Delta\mathcal{T} > 0$, `>= 1,000,000 ub`)** or verified Sovereign Seed operation | Unlocks Express Lane (`+256 MiB/day` per verified Turing), isolated Contributor Reserve (immune to Base breaker saturation), and **all GPU / `oh-infer` / `OMSW01` compute quotas** (strictly `quota = 0` until first `OMRC01`-proven `T > 0`). |

### 0.3 Separate Evidence for Issued Leases vs Verified Route/Consumption

Protocol receipts and operational audits MUST never conflate admission issuance with actual routed consumption:

- **Issued Lease Evidence (`OMHLV1`, 192 B, `OMHLV1-LEASE-V1`):** Proves only that `HOT_ROOT` admitted `droid_pub` to `lane` (`1` or `2`) with a daily `quota_mib` ceiling and non-quarantined status during `[issued_u64, expires_u64]`. Holding an `OMHLV1` lease is **not** evidence that any exit node routed traffic or metered bytes.
- **Verified Route & Consumption Evidence (`OMHC01`, 176 B, `OMHC01-RCPT-V1`):** Exit nodes running `omega-halo-exit` enforce strict signed `OMHLV1` verification (`--issuer-pub` + `--lease-dir`, fail-closed without issuer), meter bidirectional bytes atomically under a single `flock` across mux and non-mux reconnects (`bytes_in + bytes_out == total_peer_bytes <= quota_bytes`), and emit Ed25519-signed `176 B` `OMHC01` consumption receipts verified offline via `omega-halo receipt-verify`. (`OMHC01` / `OMHC01-RCPT-V1` resolves the earlier `OMCR01` collision with `omega-immortal`.)

### 0.4 Strict Non-Escalation Boundary & Private-Pilot Separation

- **Zero Privilege Escalation:** A valid Halo `OMPR01` certificate, `OMHLV1` lease, `OMSD01` directory, `OMWQ01` quorum receipt, or `OMHC01` exit receipt grants **zero** vault, account, signing, governance, or payment authority outside bounded Halo exit egress and Personal Realm cell isolation.
- **Strict Separation from `omega-mandate`:** `omega-mandate` remains strictly private and completely separate from `omega-halo`; no `omega-mandate` vault, credential, or payment boundary is shared with or reachable from any Halo wire frame or lease.

---

## 1. Agile Envelope Prefix & Encoding Rules

Every `OM_WAIST_V1.1` directory (`OMSD01`), admission frame (`OMEN01`), striped cell (`OMST01`), wormhole envelope (`OMWH01`), and quorum receipt (`OMWQ01`) carries explicit 16-bit algorithm and carrier identifiers.

### 1.1 Endianness & Signature Domain Separation

- **Integer byte order:** All multi-byte integers (`u16`, `u32`, `u64`) are unsigned **little-endian (LE)**, with the sole exception of `ipv4_be_u32` (4-byte network byte order / big-endian) inside `OMSD01` entries.
- **Ed25519 signature pre-image:** Matching `hc_prep_msg` in `src/halo_ctl.om`, every Ed25519 signature signs the exact NUL-delimited byte string:
  ```text
  preimage = ASCII_DOMAIN_TAG || 0x00 || SIGNED_PAYLOAD_BYTES
  ```
- **Registered Halo Wire Domain Tags (Zero Collisions in `MAGIC_REGISTRY.tsv`):**
  | Magic | Domain Tag (`ASCII_DOMAIN_TAG`) | Size | Signed / Covered Bytes |
  |---|---|---:|---|
  | `OMPR01` | `OMPR01-REALM-V1` | `192 B` | `cert[0..128)` |
  | `OMHLV1` | `OMHLV1-LEASE-V1` | `192 B` | `lease[0..128)` |
  | `OMQT01` | `OMQT01-QUAR-V1` | `176 B` | `quar[0..112)` |
  | `OMHC01` | `OMHC01-RCPT-V1` | `176 B` | `rcpt[0..112)` |
  | `OMSD01` | `OMSD01-DIR-V1` | `64 + 128*N + 64 B` | `hdr[0..64) || entries[0..128*N)` |
  | `OMEN01` (`CHALLENGE_RESP`) | `OMEN01-CHAL-V1` | `102 B` | `droid_pub[0..32) || chal_payload[0..38)` |
  | `OMEN01` (`SUBMIT_REQ`) | `OMEN01-SUB-V1` | `130 + wit_len B` | `sub_payload[0..66+wit_len)` |
  | `OMST01` | `OMST01-STRIPE-V1` | `64 + shard_len B` | `orig_sha256` binds reconstructed payload |
  | `OMWH01` | `OMWH01-WORMHOLE-V1` | variable | Mutual X25519+Ed25519+`OMPR01` handshake + AEAD |
  | `OMWQ01` | `OMWQ01-QUORUM-V1` | `256 B` | `quorum[0..192)` |
  | `OMDH01` | `OMDH01-HASHBRIDGE-V1` | `192 B` | `bridge[0..128)` |
  | `OMZK01` | `OMZK01-BLIND-V1` | variable | `F_{p^2}` FRI + SHA3-256 Merkle + blinded epoch nullifier (`OMZK01-NULL-V1`) |
  | `OMIR01` | `OMIR01-CACHE-V1` | `112 + ir_len B` | `hdr[0..48)` binding `ir_sha256` |
  | `OML301` | `OML301-TUN-V1` | `40 + pkt_len B` | ChaCha20-Poly1305 AEAD over framed L3 packet |
  | `OMP2P1` | `OMP2P1-PUNCH-V1` | `192 B` | `punch[0..128)` + mutual `OMPR01` cert |
  | `OMSW01` | `OMSW01-GRID-V1` | `160 + payload B` | `hdr[0..96)` binding `payload_sha256` |
  | `OMIF01` | `OMIF01-INFER-V1` | `256 B` | `body[0..192)` binding stride-K `logit_merkle_root` |
  | `OMUP01` | `OMUP01-UPGRADE-V1` | `384 B` | `body[0..320)` (veto cert uses `flags_u16 & 0x8000` + `OMUP01-VETO-V1`; seed seal uses `OMUP01-SEED-V1`) |
  | `OMDT01` | `OMDT01-DTN-V1` | `92 + pay_len B` | ChaCha20-Poly1305 AEAD encrypted DTN bundle (`0600`, zero plaintext on disk) |

  *(External mechanism & proof contracts such as `omega-immortal`'s `OMUM01`/`OMPT01`/`OMIA01`/`OMCR01`+`om-kernel`/`OMGN01` and `omega-evidentia`'s `OMEV01` retain their own canonical binary layouts and domain tags in their owning repositories; see Section 5.)*

### 1.2 Agile Algorithm & Carrier Registry

| Field | Value | Meaning | Status in M5 |
|---|---:|---|---|
| `hash_alg_u16` | `1` | `SHA-256` (FIPS 180-4) | **ACTIVE** |
| `hash_alg_u16` | `2` | `SHA3-256` (FIPS 202, dual-hash bridge via `OMDH01`) | **ACTIVE (M4)** |
| `crypto_suite_u16` | `1` | `X25519 + Ed25519 + ChaCha20-Poly1305` (RFC 7748/8032/8439) | **ACTIVE** |
| `crypto_suite_u16` | `2` | Hybrid PQ `ML-KEM-1024+X25519` + `ML-DSA-65+Ed25519` (FIPS 203/204) | **ACTIVE (M4)** |
| `crypto_suite_u16` | `3` | Hybrid PQ + `F_{p^2}` `OMZK01` ZK-STARK blind nullifier | **ACTIVE (M4)** |
| `carrier_id_u16` | `1` | `TCP / OMTN01` framed transport | **ACTIVE** |
| `carrier_id_u16` | `2` | `UDP / QUIC / OML301` Layer-3 carrier | **ACTIVE (M5)** |
| `carrier_id_u16` | `3` | `K-of-N` GF(256) `OMST01` striped carrier | **ACTIVE (M3)** |
| `carrier_id_u16` | `4` | Direct P2P UDP / LAN `OMP2P1` + `omega-telepathy` | **ACTIVE (M5)** |
| `carrier_id_u16` | `5` | `omega-zeroip` L2 Raw Ethernet (`0x88B5`) / `OMDT01` DTN | **ACTIVE (M5)** |
| `carrier_id_u16` | `6` | Bare-Metal `aienux` `SPARK.EFI` / Pi 5 Zero-Copy NIC | **ACTIVE (M5)** |

**Fail-Closed & Anti-Downgrade Gates:** For `OMSD01`, `OMEN01`, `OMWQ01`, and `halo.waist.tsv`, `hep_envelope_ok(hash_alg, crypto_suite, carrier_id)` returns `1` iff `(1, 1, 1)` (else `HEP_RC_REFUSE_ENV = 2` / exit `64`). For `OMST01` striped cells, the wire header strictly requires `(1, 1, 3)` (else exit `64`). For M4 agile transitions, `hkp_hash_alg_ok` admits `hash_alg in {1, 2}`, `hkp_suite_ok` admits `suite in {1, 2, 3}`, and `hkp_suite_upgrade_ok(old_suite, new_suite)` enforces strict non-downgrade (`new_suite >= old_suite`). For M5 universal carriers, `hcp5_carrier_ok(carrier_id)` admits `1..6` and refuses `0` or `>= 7`.

---

## 2. `OMSD01`: Signed Binary Seed Directory

`OMSD01` distributes authenticated Sovereign Seed descriptors (public keys, regions, roles, Turing stakes, and carrier endpoints) so clients never hardcode raw IP addresses in source code or public prose.

**Total Size:** `64 + (count_u16 * 128) + 64` bytes.

### 2.1 Header Layout (64 Bytes)

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OMSD01"` |
| `6` | `2` | `hash_alg_u16` | `u16 LE` (`1` = SHA-256) |
| `8` | `2` | `crypto_suite_u16` | `u16 LE` (`1` = Classic V1) |
| `10` | `2` | `carrier_id_u16` | `u16 LE` (`1` = TCP/OMTN01) |
| `12` | `2` | `count_u16` | `u16 LE` (number of 128 B seed entries) |
| `14` | `2` | `rsv_u16` | `u16 LE` (MUST be `0`) |
| `16` | `8` | `issued_u64` | `u64 LE` (Unix epoch seconds) |
| `24` | `8` | `expires_u64` | `u64 LE` (Unix epoch seconds; valid while `issued_u64 <= now_s <= expires_u64`) |
| `32` | `32` | `issuer_pub` | 32-byte Ed25519 `HOT_ROOT` public key |

### 2.2 Seed Entry Layout (128 Bytes Each, Repeated `count_u16` Times)

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `32` | `seed_pub` | 32-byte Sovereign Seed Ed25519 public key |
| `32` | `8` | `region` | 8-byte ASCII region tag, NUL-padded (e.g. `"us-c\0\0\0\0"`) |
| `40` | `8` | `roles_mask_u64` | `u64 LE` capability bitmask (see table below) |
| `48` | `8` | `turing_stake_ub_u64` | `u64 LE` staked Turings in micro-bits (`1 T = 1,000,000 ub`) |
| `56` | `8` | `rep_q32_u64` | `u64 LE` Q32.32 reputation score |
| `64` | `4` | `ipv4_be_u32` | `u32 BE` IPv4 address (`0` when non-IPv4 carrier in M5+) |
| `68` | `2` | `exit_port_u16` | `u16 LE` `omega-halo-exit` port (default `19430`) |
| `70` | `2` | `enroll_port_u16` | `u16 LE` `omega-halo-enroll` port (default `19432`, `0` if not an enroll seed) |
| `72` | `2` | `droid_port_u16` | `u16 LE` `omega-droid-node` port (default `19431`) |
| `74` | `2` | `forge_port_u16` | `u16 LE` `omega-forge-mirror` port (default `8080`) |
| `76` | `32` | `exit_server_pub` | 32-byte exit server identity public key |
| `108` | `20` | `rsv` | 20 reserved bytes (MUST be `0`) |

**`roles_mask_u64` Bit Assignment:**
- Bit `0` (`0x01`): `ROLE_EXIT` (`omega-halo-exit` OMTN01-MUX Turing-bonded legacy HTTPS bridge)
- Bit `1` (`0x02`): `ROLE_ENROLL` (`omega-halo-enroll` OMEN01 Admission Droid)
- Bit `2` (`0x04`): `ROLE_DROID` (`omega-droid-node` OMTN01 / Bazinga sync)
- Bit `3` (`0x08`): `ROLE_FORGE` (`omega-forge-mirror` Interplane Git mirror)
- Bit `4` (`0x10`): `ROLE_WITNESS` (M3 Peer Witness Quorum `OMWQ01` signer)
- Bit `5` (`0x20`): `ROLE_COMPUTE` (M6 Verifiable Compute `OMSW01` / `OMIF01` / `OMUM01`+`OMPT01` blind replication & `oh-infer` cross-vendor GPU nodes)
- Bit `6` (`0x40`): `ROLE_SOVEREIGN_STRIPE` (M3 Day-1 community host blind `K-of-N` `OMST01` striping + `OMWH01` blind relay)
- Bits `7..63`: Reserved (`0`).

### 2.3 Signature Trailer (64 Bytes) & Verification Codes

- Trailer at byte offset `64 + count_u16 * 128`: 64-byte Ed25519 signature by `issuer_pub` over `"OMSD01-DIR-V1" || 0x00 || hdr[0..64) || entries[0..count_u16*128)`.
- **Verifier exit codes (fail-closed, enforced against wall-clock `now_s` on `join`/`earn`/`status`/`route`):**
  - `0`: Valid directory; CLI prints seed count, Sovereign Seed IDs, regions, and role masks (NEVER prints raw IPs).
  - `61`: Magic mismatch, size mismatch, non-zero reserved bytes, issuer mismatch, or Ed25519 signature failure.
  - `62`: Directory expired (`now_s > expires_u64`) or not yet valid (`now_s < issued_u64`).
  - `64`: Unsupported agile prefix (`hep_envelope_ok != 1`).

---

## 3. `OMEN01`: Framed TCP `:19432` Enrollment Wire Protocol

`OMEN01` runs over TCP on the Admission Droid port (`:19432`) and enforces nonce-bound science challenges, Dual-Tier Turing admission, volatile RAM-only anti-Sybil rate limits, durable nonce replay journaling, and zero-PII aggregate status queries.

### 3.1 Common Frame Header (16 Bytes)

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OMEN01"` |
| `6` | `2` | `hash_alg_u16` | `u16 LE` (`1`) |
| `8` | `2` | `crypto_suite_u16` | `u16 LE` (`1`) |
| `10` | `2` | `carrier_id_u16` | `u16 LE` (`1`) |
| `12` | `2` | `msg_type_u16` | `u16 LE` (`1..6`) |
| `14` | `2` | `payload_len_u16` | `u16 LE` (exact payload byte length) |
| `16` | `payload_len` | `payload` | Message body |

### 3.2 Message Payloads (`msg_type_u16 = 1..6`)

1. **`1 = CHALLENGE_REQ` (32 B):**
   - `[0..32)` `droid_pub` (32-byte Ed25519 public key of the enrolling Droid).

2. **`2 = CHALLENGE_RESP` (102 B):**
   - `[0..16)` `nonce` (16-byte CSPRNG challenge nonce)
   - `[16..18)` `kind` (`u16 LE`: `1` = LABS merit factor, `2` = Covering Array `CA(rows; 2, k, 2)`)
   - `[18..20)` `param_a` (`u16 LE`: LABS length `N` or CA column count `k`)
   - `[20..22)` `param_b` (`u16 LE`: LABS minimum `merit_x100` floor or CA row count)
   - `[22..30)` `issued_u64` (`u64 LE`)
   - `[30..38)` `expires_u64` (`u64 LE`)
   - `[38..102)` `sig` (64-byte Ed25519 signature by Admission `HOT_ROOT` over `"OMEN01-CHAL-V1" || 0x00 || droid_pub[0..32) || payload[0..38)`).

3. **`3 = SUBMIT_REQ` (`130 + wit_len` B, `wit_len <= 2048`):**
   - `[0..32)` `droid_pub` (32 B)
   - `[32..48)` `nonce` (16 B, echoed from `CHALLENGE_RESP`)
   - `[48..50)` `kind` (`u16 LE`)
   - `[50..52)` `param_a` (`u16 LE`)
   - `[52..54)` `param_b` (`u16 LE`)
   - `[54..62)` `delta_ub` (`u64 LE`: requested Turing credit in micro-bits; server-verified, client self-declared escalation without server-verified proof is refused fail-closed)
   - `[62..64)` `omrc_flag` (`u16 LE`: `0` baseline shard, `1` Express submission verified server-side)
   - `[64..66)` `wit_len` (`u16 LE`, `<= 2048`)
   - `[66..66+wit_len)` `wit` (nonce-bound witness bytes `nonce[16] || witness_body` verified by `hs_verify_shard`)
   - `[66+wit_len..130+wit_len)` `droid_sig` (64-byte Ed25519 signature by `droid_pub` over `"OMEN01-SUB-V1" || 0x00 || payload[0..66+wit_len)`).

4. **`4 = SUBMIT_RESP` (`24 B` + optional signed capsule):**
   - `[0..2)` `status` (`u16 LE`):
     - `0 = OK_BASE` (Base lane `1`, `5120 MiB/day`, followed by 192 B `OMHLV1`)
     - `1 = OK_EXPRESS` (Express lane `2`, `>= 5376 MiB/day`, followed by 192 B `OMHLV1`)
     - `2 = REFUSE_ENV` (bad agile envelope prefix; 0 B trailer)
     - `3 = REFUSE_CHAL` (replayed, unknown, or expired nonce; 0 B trailer)
     - `4 = REFUSE_RATE` (`/24` prefix limit `>= 2` or active base cap `>= 100`; 0 B trailer)
     - `5 = REFUSE_WIT_STRIKE` (invalid science witness, strike incremented `< 3`, 0 Turings; 0 B trailer)
     - `6 = QUARANTINE_OMQT01` (3 strikes reached or peer already quarantined; followed by 176 B signed `OMQT01`)
     - `7 = REFUSE_SIG` (outer TCP `droid_sig` or framing verification failed before policy evaluation; 0 B trailer)
   - `[2..4)` `strikes` (`u16 LE`)
   - `[4..6)` `lane` (`u16 LE`: `0` = Denied, `1` = Base, `2` = Express)
   - `[6..8)` `rsv` (`u16 LE`, `0`)
   - `[8..16)` `quota_mib` (`u64 LE`)
   - `[16..24)` `turing_ub` (`u64 LE`)
   - `[24..216)` 192-byte signed `OMHLV1` lease (present iff `status` in `{0, 1}`), OR `[24..200)` 176-byte signed `OMQT01` quarantine atom (present iff `status == 6`).

5. **`5 = STATUS_REQ` (0 B):** Empty payload requesting aggregate zero-PII health counters.

6. **`6 = STATUS_RESP` (64 B, Zero-PII Aggregate Counters, 8x `u64 LE`):**
   - `[0..8)` `active_base`
   - `[8..16)` `active_express`
   - `[16..24)` `shards_ok`
   - `[24..32)` `turings_ub`
   - `[32..40)` `quarantined`
   - `[40..48)` `base_cap_max` (default `100`)
   - `[48..56)` `sync_push_ok`
   - `[56..64)` `uptime_s`
   - **Zero-PII Law (`hep_status_zero_pii_ok`):** Public status wire responses and JSON exports MUST carry zero IP addresses and zero secret key material (`has_ip_field == 0 && has_key_field == 0`).

### 3.3 Layered Zero-Log Abuse Shield

- **Volatile RAM-Only `/24` Rate Bucket:** Source `/24` prefix counters live strictly in process RAM with a 24-hour rolling window (`max_prefix = 2` base joins per `/24`) and are NEVER written to disk, logs, state TSVs, or status JSON.
- **Active Base Cap & Peer Table Bound:** New base enrollments are bounded by `max_base = 100` (`hep_rate_ok`), isolating GCP egress costs while preserving the Owner and Express Contributor Reserve; peer table capacity fails closed at `EN_PEER_CAP`.
- **Durable 1-Time Nonce Replay Journal:** Issued challenge nonces are single-use and persisted in `<state>.nonces` (131 KiB) across daemon restarts; any replay (`nonce_seen != 0`) or out-of-window timestamp (`now_s < issued_s || now_s > expires_s`) is refused fail-closed (`HEP_RC_REFUSE_CHAL = 3`).

---

## 4. Identity, Metering, Quorum, Striping & Wormhole Wire Primitives

All Halo identity and receipt atoms align `droid_pub` at `[8..40)` and `issuer_pub` / `root_pub` / `exit_pub` at `[40..72)` with 8-byte-aligned 64-byte Ed25519 signatures at the tail.

### 4.1 `OMPR01` Personal Realm Certificate (192 Bytes, Shipped M1 / Track A `d187a5b`)

| Offset | Size | Field |
|---:|---:|---|
| `0` | `6` | `magic = "OMPR01"` |
| `6` | `2` | `version_u8 = 1`, `flags_u8 = 0` |
| `8` | `32` | `droid_pub` |
| `40` | `32` | `root_pub` |
| `72` | `32` | `strand_sha256` |
| `104` | `24` | `rsv` (MUST be `0`) |
| `128` | `64` | `ed25519_sig` over `"OMPR01-REALM-V1" || 0x00 || cert[0..128)` |

### 4.2 `OMHLV1` Turing-Rewarded Halo Lease (192 Bytes, Shipped M1 / Track A `d187a5b`)

| Offset | Size | Field |
|---:|---:|---|
| `0` | `6` | `magic = "OMHLV1"` |
| `6` | `2` | `version_u8 = 1`, `flags_u8 = 0` |
| `8` | `32` | `droid_pub` |
| `40` | `32` | `issuer_pub` |
| `72` | `8` | `issued_u64` (`u64 LE`) |
| `80` | `8` | `expires_u64` (`u64 LE`) |
| `88` | `8` | `turing_ub_u64` (`u64 LE`) |
| `96` | `8` | `quota_mib_u64` (`u64 LE`, MUST equal `5120 + 256 * min(turing_ub/1e6, 1e6)` when active) |
| `104` | `8` | `lane_u64` (`u64 LE`: `1` = Base, `2` = Express) |
| `112` | `8` | `strikes_or_waste_u64` (`u64 LE`) |
| `120` | `8` | `quarantined_u64` (`u64 LE`: `0` or `1`) |
| `128` | `64` | `ed25519_sig` over `"OMHLV1-LEASE-V1" || 0x00 || lease[0..128)` |

### 4.3 `OMQT01` Monotonic Quarantine Atom (176 Bytes, Shipped M2)

| Offset | Size | Field |
|---:|---:|---|
| `0` | `6` | `magic = "OMQT01"` |
| `6` | `1` | `version_u8 = 1` |
| `7` | `1` | `reason_u8` (`1` = 3-strike bad witness, `2` = cryptographic fraud 1-strike slash M3+) |
| `8` | `32` | `droid_pub` |
| `40` | `32` | `issuer_pub` |
| `72` | `8` | `issued_u64` (`u64 LE`) |
| `80` | `32` | `evidence_sha256` (32-byte SHA-256 of offending transcript/witness; zero-filled if N/A) |
| `112` | `64` | `ed25519_sig` over `"OMQT01-QUAR-V1" || 0x00 || quar[0..112)` |

### 4.4 `OMHC01` Signed Halo Exit Consumption Receipt (176 Bytes, Active M3 / Collision Resolved)

Renamed from the earlier colliding `OMCR01` magic to `OMHC01` (`OMHC01-RCPT-V1`, `ACTIVE` in `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv`), leaving `OMCR01` exclusively to `omega-immortal`.

| Offset | Size | Field |
|---:|---:|---|
| `0` | `6` | `magic = "OMHC01"` |
| `6` | `2` | `version_u8 = 1`, `flags_u8 = 0` |
| `8` | `32` | `droid_pub` |
| `40` | `32` | `exit_pub` |
| `72` | `8` | `bytes_in` (`u64 LE`, client -> upstream bytes metered) |
| `80` | `8` | `bytes_out` (`u64 LE`, upstream -> client bytes metered) |
| `88` | `8` | `total_peer_bytes` (`u64 LE`, MUST equal `bytes_in + bytes_out` and `<= quota_bytes`) |
| `96` | `8` | `quota_bytes` (`u64 LE`, effective peer byte ceiling) |
| `104` | `8` | `ts` (`u64 LE`, Unix epoch seconds) |
| `112` | `64` | `ed25519_sig` over `"OMHC01-RCPT-V1" || 0x00 || rcpt[0..112)` |

Verified offline via `omega-halo receipt-verify <exit.pub|hex> <receipt.omhc> [droid.pub|hex]` (exit `0` pass, `61` tamper/invariant failure).

### 4.5 `OMST01`: Systematic `K-of-N` GF(256) Reed-Solomon Striped Cell (Variable = `64 B` Header + Shard, Active M3)

Used by `omega-halo-stripe` (`src/halo_rs_stripe.om`) for systematic `K-of-N` erasure striping over GF(256) with primitive polynomial `0x11d` (`1 <= k <= n <= 16`, supporting `2-of-3` RPC and `4-of-6` bulk striping; recovers exact original payload from ANY `K` of `N` shards).

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OMST01"` |
| `6` | `2` | `hash_alg_u16` | `u16 LE` (`1` = SHA-256) |
| `8` | `2` | `crypto_suite_u16` | `u16 LE` (`1` = Classic V1) |
| `10` | `2` | `carrier_id_u16` | `u16 LE` (`3` = `K-of-N` GF(256) `OMST01` striped carrier) |
| `12` | `1` | `k_u8` | Data shard threshold (`1 <= k <= n <= 16`) |
| `13` | `1` | `n_u8` | Total shard count (`k <= n <= 16`) |
| `14` | `1` | `shard_idx_u8` | Shard index (`0 <= shard_idx < n`; `0..k-1` systematic, `k..n-1` parity) |
| `15` | `1` | `flags_u8` | Flags (`0`) |
| `16` | `8` | `burst_id_u64_le` | `u64 LE` burst/stripe identifier |
| `24` | `4` | `orig_len_u32_le` | `u32 LE` original unpadded payload length in bytes |
| `28` | `4` | `shard_len_u32_le` | `u32 LE` shard payload length in bytes |
| `32` | `32` | `orig_sha256` | 32-byte SHA-256 digest of original payload (`orig_len` bytes) |
| `64` | `shard_len` | `shard_bytes` | Systematic or Cauchy/Vandermonde GF(256) shard payload |

**Domain Tag:** `OMST01-STRIPE-V1`. **Exit Codes:** `0` bit-exact reconstruction + SHA-256 match; `61` magic/length/SHA-256 tamper failure; `62` fewer than `K` shards or invalid `(k, n)` (`hcp_rs_params_ok != 1`); `64` unsupported agile tags.

### 4.6 `OMWH01`: Personal `OMPR01` Blind-Relay Wormhole Envelope (Variable, Active M3)

Used by `omega-halo-wormhole` (`src/halo_wormhole.om`) to connect personal services across NATs without SSH or open home firewall ports (e.g., `om://spark.drake` exposing Spark's `127.0.0.1:18090` `omega-router` to MacBook):

- **Relay Registration & Pairing (`relay`):** Blind relay pairs an outbound `expose` registration keyed by 32-byte `target_pub` with an incoming `dial` session for `target_pub` and forwards ONLY opaque encrypted `OMWH01` frames (zero visibility into plaintext or `OMPR01` private keys).
- **LAN Direct Auto-Probe (`dial --direct`):** Client probes an optional direct LAN endpoint first; if unreachable, seamlessly falls back to the blind relay with identical end-to-end cryptographic verification.
- **Mutual `OMPR01` Isolation (`hcp_wormhole_admit`):** Both endpoints execute X25519 ephemeral ECDH + Ed25519 authentication + 192-byte `OMPR01` certificate verification bound to `OMWH01-WORMHOLE-V1`. Admission requires `same_root == 1 && cert_sig_ok == 1 && quarantined == 0 && replay == 0`; any foreign-root droid is refused fail-closed with `rc=61` and `0` bytes forwarded to the local target. Post-handshake traffic is encrypted bidirectionally with ChaCha20-Poly1305.

### 4.7 `OMWQ01`: 3-Witness Peer Witness Quorum Receipt (256 Bytes, Active M3)

Used by `omega-halo-crdt` (`src/halo_crdt_lattice.om`) to certify that a Turing-bonded Legacy HTTPS Bridge candidate (`stake_ub >= 5,000,000 ub` = `5` Turings) passed independent canary probes from 3 distinct witness pubkeys (`wit1_pub != wit2_pub != wit3_pub != target_pub`):

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OMWQ01"` |
| `6` | `2` | `hash_alg_u16` | `u16 LE` (`1` = SHA-256) |
| `8` | `2` | `crypto_suite_u16` | `u16 LE` (`1` = Classic V1) |
| `10` | `2` | `carrier_id_u16` | `u16 LE` (`1` = TCP/OMTN01) |
| `12` | `4` | `rsv` | 4 reserved bytes (MUST be `0`) |
| `16` | `32` | `target_pub` | 32-byte candidate seed Ed25519 public key |
| `48` | `8` | `epoch_u64` | `u64 LE` quorum attestation epoch |
| `56` | `32` | `canary_sha256` | 32-byte SHA-256 of verified canary transcript |
| `88` | `32` | `wit1_pub` | 32-byte Ed25519 public key of Witness 1 (quorum signer) |
| `120` | `32` | `wit2_pub` | 32-byte Ed25519 public key of Witness 2 (distinct) |
| `152` | `32` | `wit3_pub` | 32-byte Ed25519 public key of Witness 3 (distinct) |
| `184` | `8` | `rsv2` | 8 reserved bytes (MUST be `0`, 8-byte aligns signature at offset `192`) |
| `192` | `64` | `ed25519_sig` | 64-byte Ed25519 signature over `"OMWQ01-QUORUM-V1" || 0x00 || quorum[0..192)` |

### 4.8 Confluent CRDT Join-Semilattice, 1-Strike Fraud Dominance & Sync Projection

Every seed/peer state `(turing_ub, fraud, epoch, stake_ub)` merges across partitions via `src/halo_crdt_policy.om` (`hcp_join_state`) and replicates through Layer 2 `bazinga` (`495a3e5`) `OMZA01`:

- **Algebraic Join-Semilattice (`hcp_join_state`):**
  - **Commutative:** `join(A, B) == join(B, A)` for all states.
  - **Associative:** `join(join(A, B), C) == join(A, join(B, C))` for all states.
  - **Idempotent:** `join(A, A) == A` on normalized states (`fraud in {0, 1}`, balances `<= 10^12 ub`, `fraud == 1 -> turing == 0 && stake == 0`).
  - **Monotonic 1-Strike Fraud Dominance:** Whenever `fraud_a != 0 || fraud_b != 0` (or `hcp_apply_fraud(1, 1)` applies a signed cryptographic mismatch proof), the merged state immediately and permanently locks `fraud = 1`, `turing_ub = 0`, `stake_ub = 0`, `bridge_ok = 0`, `epoch = max(ea, eb)` across all subsequent merges.
  - **Day-1 Sovereign Striping vs Turing-Bonded Bridges:** Any unslashed host (`fraud == 0`) is eligible on day 1 for blind `K-of-N` `OMST01` striping (`hcp_sovereign_stripe_eligible == 1`); Legacy HTTPS Bridge eligibility (`hcp_bridge_eligible == 1`) requires `fraud == 0 && stake_ub >= 5,000,000 && witness_count >= 3 && quorum_ok == 1`.
- **Sync Projection Law (`hep_sync_project_admit`):**
  - `is_owner == 1` -> ALWAYS admitted (`1`), unconditionally preserving Owner access.
  - `is_owner != 1 && quarantined != 0` -> ALWAYS refused (`0`), regardless of `expires_s` or `lane`.
  - Otherwise admitted (`1`) iff `now_s <= expires_s && (lane == 1 || lane == 2)`.

### 4.9 `OMDH01`: Dual-Hash Lineage Bridge (`SHA-256 -> SHA3-256`, 192 Bytes, Active M4)

Used by `omega-halo-pq` (`src/halo_pq_crypto.om`) to bind historical `SHA-256` (`old_alg = 1`) content/lineage roots forward onto FIPS 202 `SHA3-256` (`new_alg = 2`) without breaking historical verification (`hkp_dual_hash_bridge_ok`):

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OMDH01"` |
| `6` | `2` | `old_alg_u16` | `u16 LE` (`1` = SHA-256) |
| `8` | `2` | `new_alg_u16` | `u16 LE` (`2` = SHA3-256) |
| `10` | `2` | `crypto_suite_u16` | `u16 LE` (`1..3`, non-downgrade) |
| `12` | `4` | `rsv` | 4 reserved bytes (MUST be `0`) |
| `16` | `32` | `prev_sha256` | 32-byte historical SHA-256 digest |
| `48` | `32` | `new_sha3` | 32-byte FIPS 202 SHA3-256 digest of the same bridged payload |
| `80` | `8` | `epoch_u64` | `u64 LE` transition epoch |
| `88` | `32` | `issuer_pub` | 32-byte Ed25519 issuer public key |
| `120` | `8` | `rsv2` | 8 reserved bytes (MUST be `0`, 8-byte aligns signature at offset `128`) |
| `128` | `64` | `ed25519_sig` | 64-byte Ed25519 signature over `"OMDH01-HASHBRIDGE-V1" || 0x00 || bridge[0..128)` |

**Hybrid PQ Primitives (`crypto_suite_u16 = 2`):**
- **Hybrid KEM (`ML-KEM-1024 + X25519`):** FIPS 203 `ML-KEM-1024` (`k=4, q=3329, eta1=2, eta2=2, du=11, dv=5, ek=1568 B, dk=3168 B, ct=1568 B, ss=32 B`, constant-time implicit rejection) combined via `SHA3-256("OMPQ02-KEM-V1" || ss_mlkem || ss_x25519 || pk_x25519 || sha3(ct))`.
- **Hybrid Signature (`ML-DSA-65 + Ed25519`):** FIPS 204 `ML-DSA-65` (`q=8380417, k=6, l=5`, exact NTT + Barrett/Refinery modular arithmetic) paired with RFC 8032 Ed25519.

### 4.10 `OMZK01`: Decentralized `F_{p^2}` ZK-STARK Blind Turing Epoch Credential (Variable, Active M4)

Used by `omega-halo-zk` (`src/halo_zk_blind.om`) under `crypto_suite_u16 = 3` so a Droid proves non-slashed Turing membership (`fraud == 0 && turing_ub >= min_turing_ub`) under public Merkle root `R` with **zero session linkability** and **zero `droid_pub` or `droid_seed` bytes anywhere in the proof**:

- **Field & Extension:** Goldilocks prime $p = 2^{64} - 2^{32} + 1$ (`0xffffffff00000001`), quadratic extension $\mathbb{F}_{p^2} = \mathbb{F}_p[u]/(u^2 - 7)$ (128-bit challenge elements). Prime-field proofs (`ext_deg = 1`) are refused fail-closed (`rc=64`).
- **Mandatory Soundness Floor (`hkp_zk_soundness_ok`):** `ext_deg = 2`, `field_bits = 64` (challenge field = `128 bits`), `blowup = 8` (`blowup_log2 = 3`, rate `rho = 1/8`), `queries = 68` (`queries * blowup_log2 = 204 >= 200`, zero grinding):
  - `conjectured_soundness_bits: 128` (`min(128, 68 * 3) = 128 >= 100`)
  - `proven_johnson_bits: 102` (`min(128, 68 * 1.5) = 102 >= 100`)
- **Blind Epoch Nullifier & Admission (`hkp_blind_nullifier_admit`):** `N = SHA3-256("OMZK01-NULL-V1" || droid_seed || epoch)`. Verified nullifiers are persisted atomically; replay / double-spend is refused (`rc=66`), slashed leaves (`fraud = 1`) are refused (`rc=63`), 1-bit FRI/Merkle tamper or root mismatch is refused (`rc=61`), and weak soundness parameters are refused (`rc=64`).

### 4.11 `OMIR01`: Portable `OSC1IR` Capsule & Local ISA Cache (`112 B` Header + IR, Active M5)

Used by `omega-halo-ircache` (`src/halo_ir_cache.om`) so verified `OSC1IR` logic travels across any CPU/OS substrate while native platform binaries act as disposable content-addressed caches (`hcp5_ir_cache_admit`):

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OMIR01"` |
| `6` | `2` | `hash_alg_u16` | `u16 LE` (`1` = SHA-256, `2` = SHA3-256) |
| `8` | `2` | `crypto_suite_u16` | `u16 LE` (`1..3`) |
| `10` | `2` | `carrier_id_u16` | `u16 LE` (`1..6`) |
| `12` | `4` | `ir_len_u32` | `u32 LE` byte length of attached `osc1ir_bytes` |
| `16` | `32` | `ir_sha256` | 32-byte SHA-256 digest of `osc1ir_bytes` |
| `48` | `64` | `ed25519_sig` | 64-byte Ed25519 signature over `"OMIR01-CACHE-V1" || 0x00 || hdr[0..48)` |
| `112` | `ir_len` | `osc1ir_bytes` | Canonical `OSC1IR` binary payload (`ngcheck ACCEPT`) |

- **Deterministic Local ISA Cache Key:** `SHA256("OMIR01-ISA-V1" || ir_sha256 || isa_name)`, producing bit-exact cache keys across `a64linux`, `x86linux`, and `a64macos`. Tamper or signature mismatch exits `61`; bad agile tags exit `64`.

### 4.12 `OML301`: Dual-Mode Layer-3 Framed Carrier (`40 B` Frame Header + Ciphertext, Active M5)

Used by `omega-halo-l3` (`src/halo_l3_tun.om`) for zero-root UDP-over-UDP packet tunneling (default) and optional Linux privileged `/dev/net/tun` (`TUNSETIFF 0x400454ca`, graceful `rc=77` when unprivileged):

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OML301"` |
| `6` | `2` | `hash_alg_u16` | `u16 LE` (`1..2`) |
| `8` | `2` | `crypto_suite_u16` | `u16 LE` (`1..3`) |
| `10` | `2` | `carrier_id_u16` | `u16 LE` (`2` = UDP/QUIC/OML301) |
| `12` | `2` | `flags_u16` | `u16 LE` frame flags |
| `14` | `2` | `pkt_len_u16` | `u16 LE` inner L3 packet length (`<= 1420` MTU) |
| `16` | `8` | `seq_u64` | `u64 LE` monotonic AEAD nonce sequence number |
| `24` | `16` | `tag_poly1305` | 16-byte ChaCha20-Poly1305 AEAD tag covering header + ciphertext |
| `40` | `pkt_len` | `encrypted_l3_pkt` | ChaCha20-encrypted IPv4/IPv6 packet |

- **Fail-Closed Packet Filter (`hcp5_l3_frame_admit`):** Admits only `MTU <= 1420`, `ip_ver in {4, 6}`, non-SSRF (`127.0.0.0/8`, `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `169.254.169.254` refused `rc=61`), and non-SMTP TCP/UDP ports (`25/465/587` refused `rc=61`).

### 4.13 `OMP2P1`: Mutual-`OMPR01` Direct P2P Probe, `K-of-N` Fallback & L2 Raw Ethernet (`192 B`, Active M5)

Used by `omega-halo-p2p` (`src/halo_p2p_carrier.om`) for UDP NAT hole-punching with automatic `K-of-N` fallback (`hcp5_p2p_select`) plus L2 Raw Ethernet framing (EtherType `0x88B5`, adapting `omega-zeroip/om/net/l2_raw.om`):

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OMP2P1"` |
| `6` | `2` | `hash_alg_u16` | `u16 LE` (`1..2`) |
| `8` | `2` | `crypto_suite_u16` | `u16 LE` (`1..3`) |
| `10` | `2` | `carrier_id_u16` | `u16 LE` (`4` = Direct P2P/LAN, `5` = L2 `0x88B5`) |
| `12` | `2` | `role_u16` | `u16 LE` (`1` = PUNCH_REQ, `2` = PUNCH_RESP) |
| `14` | `2` | `rsv` | 2 reserved bytes (MUST be `0`) |
| `16` | `16` | `nonce` | 16-byte CSPRNG probe nonce |
| `32` | `32` | `droid_pub` | 32-byte probing Droid Ed25519 public key |
| `64` | `32` | `root_pub` | 32-byte `OMPR01` Owner Root Ed25519 public key |
| `96` | `8` | `epoch_u64` | `u64 LE` timestamp/epoch |
| `104` | `8` | `rtt_us_u64` | `u64 LE` measured round-trip microseconds |
| `112` | `16` | `rsv2` | 16 reserved bytes (MUST be `0`, 8-byte aligns sig at offset `128`) |
| `128` | `64` | `ed25519_sig` | 64-byte Ed25519 signature over `"OMP2P1-PUNCH-V1" || 0x00 || punch[0..128)` |

- **Selection Law (`hcp5_p2p_select`):** Foreign root or bad `OMPR01` cert -> `0` (`REFUSE_FOREIGN`, `rc=61`); verified same-root direct pong with `direct_rtt_ms <= relay_rtt_ms` -> `2` (`DIRECT_P2P`); blocked/unreachable or slower direct path -> `1` (`K_OF_N_FALLBACK`, instant zero-drop failover).
- **L2 Raw Ethernet (`carrier_id = 5`, EtherType `0x88B5`):** Carries `OMP2P1` / `OML301` frames directly over IEEE 802.3 local experimental EtherType `0x88B5` with zero IP headers; 1-bit tamper refused `rc=61`.

### 4.14 Strict `$0`-Signing-Fee Cross-Substrate Emitters (`hcp5_target_signing_fee_ok`, Active M5)

`omega-halo-targets` (`src/halo_targets_pack.om`) enforces `signing_fee_usd == 0` (`rc=64` on any paid signing fee) across all supported substrates:
- **Linux (`a64linux` / `x86linux`):** Static Pure-OM-2 ELFs (`$0`).
- **macOS Apple Silicon (`a64macos`):** Pure-OM-2 Mach-O binaries + self-contained `Omega Halo.app` with ad-hoc `codesign --sign -` (`$0`, `<= 1` dylib).
- **Windows `x86_64` PE32+ (`emit-win-pe`):** Valid minimal `PE32+ executable (x86-64)` (`MZ` + `PE\0\0` + `0x8664` + `0x20b` + `.text`, `$0` signing fee).
- **Android Sideload (`emit-android-bundle`):** Open sideload `VpnService` ABI (`AndroidManifest.xml` + `libhalo_core_abi.tsv`) binding `OML301` to the Pure-OM-2 AArch64 core (`$0`).
- **Bare-Metal `aienux` `SPARK.EFI` / Pi 5 Zero-Copy NIC (`emit-aienux-efi`):** Carrier `carrier_id = 6` read-only manifest output (`$0`, zero UEFI NVRAM/SPI writes).
- **iOS Local Gateway (`omega-halo-ctl ios-gateway-info`):** Zero-App-Store-fee access via local Halo LAN / Pi 5 Wi-Fi gateway (`$0`).

### 4.15 `OMSW01`: Verifiable Turing-Settled Compute Grid Envelope (`160 B` Header + Payload, Active M6)

Used by `omega-halo-grid` (`src/halo_compute_grid.om`) to dispatch verifiable portable IR compute jobs, Cortex-disconnected blind mechanism replication shards, `OMLOOM01` certification tasks, and deterministic `oh-infer` jobs under ADR 0047's strict `OMRC01` `T > 0` admission gate (`hcp6_adr47_compute_admit`) and Personal-Default privacy gate (`hcp6_privacy_route_admit`):

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OMSW01"` |
| `6` | `2` | `hash_alg_u16` | `u16 LE` (`1..2`) |
| `8` | `2` | `crypto_suite_u16` | `u16 LE` (`1..3`) |
| `10` | `2` | `carrier_id_u16` | `u16 LE` (`1..6`) |
| `12` | `2` | `job_kind_u16` | `u16 LE`: `1=OSC1IR_SCIENCE`, `2=OMUM01_BLIND_REPL`, `3=OMLOOM01_CERT`, `4=OH_INFER_DET` |
| `14` | `2` | `scope_u16` | `u16 LE`: `0=PERSONAL_OMPR01` (same-root only), `1=PUBLIC_OPTIN` (requires `opt_in==1 && fw_clean==1`) |
| `16` | `8` | `cost_ub_u64` | `u64 LE` job escrow (`>= 1,000,000 ub` = `1` Turing) |
| `24` | `8` | `epoch_u64` | `u64 LE` dispatch epoch |
| `32` | `32` | `req_pub` | 32-byte requester Ed25519 public key |
| `64` | `32` | `payload_sha256` | 32-byte SHA-256 digest of attached job payload |
| `96` | `64` | `ed25519_sig` | 64-byte Ed25519 signature over `"OMSW01-GRID-V1" || 0x00 || hdr[0..96)` |

- **Settlement & Conservation (`hcp6_settle_spot_audit`):**
  - Valid `OMSW01` + `OMIF01` with `spot_match == 1`: exact Turing conservation (`req_out = req_ub - cost_ub`, `wrk_out = wrk_ub + cost_ub`, `req_out + wrk_out == req_ub + wrk_ub`, `settled = 1`).
  - Spot-audit mismatch (`spot_match == 0`): 1-strike cryptographic slash (`stake_out = 0`, `slashed = 1`, `settled = 0`, full requester refund `req_out = req_ub`, emits signed `176 B` `OMQT01` fed into `omega-halo-crdt slash`, exit `63`).

### 4.16 `OMIF01`: Deterministic Inference Logit/Token Checkpoint Receipt (`256 B`, Active M6)

Used by `omega-halo-infer` (`src/halo_infer_audit.om`) so consenting inference workers commit cryptographically to deterministic outputs and stride-K token/logit checkpoints (`SHA256("OMIF01-CHK-V1" || chunk_idx || chunk_bytes)` folded into `logit_merkle_root`) enabling parallel spot-audits with zero normal-path slowdown:

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OMIF01"` |
| `6` | `2` | `hash_alg_u16` | `u16 LE` (`1..2`) |
| `8` | `2` | `crypto_suite_u16` | `u16 LE` (`1..3`) |
| `10` | `2` | `carrier_id_u16` | `u16 LE` (`1..6`) |
| `12` | `2` | `stride_u16` | `u16 LE` checkpoint stride `K` |
| `14` | `2` | `token_cnt_u16` | `u16 LE` emitted token/chunk count |
| `16` | `2` | `backend_id_u16` | `u16 LE`: `1=omega-router/q36-35b`, `2=omega-serve-nv (H100/GB10)`, `3=omega-serve-amd (MI300X/MI325X)`, `4=Apple Silicon/CPU ollm` |
| `18` | `6` | `rsv` | 6 reserved bytes (MUST be `0`) |
| `24` | `32` | `model_sha256` | 32-byte model identifier/checkpoint digest |
| `56` | `32` | `prompt_sha256` | 32-byte deterministic prompt digest |
| `88` | `32` | `output_sha256` | 32-byte deterministic output digest |
| `120` | `32` | `logit_merkle_root` | 32-byte stride-K checkpoint Merkle root |
| `152` | `32` | `worker_pub` | 32-byte worker Ed25519 public key |
| `184` | `8` | `epoch_u64` | `u64 LE` inference epoch |
| `192` | `64` | `ed25519_sig` | 64-byte Ed25519 signature over `"OMIF01-INFER-V1" || 0x00 || body[0..192)` |

### 4.17 Compute Ecosystem Integration & Cortex-Disconnected Blind Replication (`hcp6_cortex_isolation_ok`)

- **Constitutional `oh-infer` Delegation (`open-humanity`):** Public inference dispatch (`scope_u16 = 1`, `job_kind_u16 = 4`) delegates through `open-humanity`'s Personal Data Firewall (`fw_clean == 1`) and explicit user opt-in (`opt_in == 1`), enforcing ADR 0047's `has_omrc_turing == 1` (`quota = 0` for zero-Turing peers). Personal prompts (`scope_u16 = 0`) stay strictly inside `OMPR01` (`same_root == 1`).
- **Cortex-Disconnected Blind Replication (`omega-halo-repl`, `omega-immortal` `OMUM01`/`OMPT01`/`OMGN01`):** `hcp6_cortex_isolation_ok(uses_raw_weights, touches_private_cell, blind_panel_ok)` enforces `uses_raw_weights == 0 && touches_private_cell == 0 && blind_panel_ok == 1`. `omega-halo-repl verify-ompt01` verifies `OMPT01` capsules strictly read-only against trailing FIPS 180-4 SHA-256 seals without ever touching raw weights or Astra 6.3 private workspaces.
- **Science Producers & Cross-Vendor Serving Backends:** Integrates `omega-loom` (`OMLOOM01`, `job_kind = 3`), the `omega-droids` 6-droid Science Council (`job_kind = 1`), and cross-vendor Pure-OM-2 serving backends (`q36-35b`, `omega-serve-nv` H100/GB10, `omega-serve-amd` MI300X/MI325X, CPU `ollm`).

### 4.18 Optimal Specialist Scheduling, Shared-Foundation Trunk Math & 5-Rung Research Boundary

To eliminate redundant weight reloads and prevent inflated compute billing across `OMSW01` specialist batches, `src/halo_compute_policy.om` enforces two exact combinatorial bounds:

- **Optimal Alternating-Direction Specialist Lower Bound (`hcp6_min_specialist_loads`):** Serving `S` specialists over `P` prompts with concurrent prompt group capacity `C` requires `groups = ceil(P / C)` passes. By alternating traversal direction across passes (`G0: 0..S-1`, `G1: S-1..0`, ...), the terminal specialist of pass `g` stays resident as the initial specialist of pass `g+1`, achieving the exact lower bound:
  ```text
  L_min(S, P, C) = 1 + (S - 1) * ceil(P / C)  <=  S * ceil(P / C)  <=  S * P
  ```
  For example, `L_min(17, 8, 3) = 49` loads (`< 51` grouped, `< 136` independent) covering all `136` `(prompt, specialist)` pairs with zero wasted reloads. `hcp6_schedule_budget_ok(claimed_loads, S, P, C)` requires `claimed_loads == L_min` (refusing both impossible `< L_min` claims and wasteful `> L_min` billing).
- **Shared-Foundation Trunk Layer Work (`hcp6_shared_trunk_layers`):** Evaluating `N` specialists sharing `F` foundation trunk layers and `K` specialist-specific layers executes `W_shared(N, F, K) = F + N * K <= N * (F + K)` layer evaluations (e.g. `W_shared(17, 8, 2) = 42` vs `170` independent).
- **Honest 5-Rung Research Boundary:**
  - *Rung 1 (Demonstrated):* Optimal alternating-direction specialist scheduling (`L_min = 1 + (S - 1) * ceil(P / C)`) formally verified in Lean 4 + `OMEV01` and simulated exact in `omega-halo-grid plan-schedule`.
  - *Rung 2 (Demonstrated):* CPU shared-foundation trunk layer factoring (`W_shared = F + N * K`) with bit-exact parity.
  - *Rungs 3-5 (Explicitly Open Research):* Dynamic multi-specialist routing, interference-free cross-mechanism composition, and general zero-gradient Intelligence Compiler scaling remain open scientific hypotheses strictly guarded by `OMIA01` (7D interference atlas), `OMLOOM01` certification, and Cortex-disconnected blind evaluation (`hcp6_cortex_isolation_ok`).

### 4.19 `OMUP01`: Proof-Carrying Timelocked Self-Upgrade Capsule & Veto Cert (`384 B`, Active M7)

Used by `omega-halo-upgrade` (`src/halo_upgrade.om`) to govern self-reproducing upgrades with strict-priority safety (`hcp7_upgrade_eval`): unconditional `COLD_GUARDIAN` / counter-proof veto dominance (`rc=63`), unconditional local `OMPR01` pin sovereignty (`rc=65`), dual math+quorum gates (`OMSC01` + `OMEV01` No-Lean + `omega-inspector` + mutant kill floor + `>= 3` distinct witnesses with `>= 15,000,000 ub` stake), and `>= 86400 s` timelock maturity before atomic `0755` `rename` hot-swap:

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OMUP01"` |
| `6` | `2` | `hash_alg_u16` | `u16 LE` (`1..2`) |
| `8` | `2` | `crypto_suite_u16` | `u16 LE` (`1..3`) |
| `10` | `2` | `carrier_id_u16` | `u16 LE` (`1..6`) |
| `12` | `2` | `wit_cnt_u16` | `u16 LE` (`>= 3` distinct witnesses) |
| `14` | `2` | `flags_u16` | `u16 LE`: `0` = upgrade capsule; `0x8000` = counter-proof veto cert; `0x8001` = `COLD_GUARDIAN` veto cert |
| `16` | `8` | `proposed_s_u64` | `u64 LE` proposal timestamp (Unix seconds) |
| `24` | `8` | `timelock_s_u64` | `u64 LE` timelock duration (`>= 86400 s`) |
| `32` | `8` | `quorum_stake_ub_u64` | `u64 LE` staked witness Turings (`>= 15,000,000 ub`) |
| `40` | `32` | `bin_sha256` | 32-byte SHA-256 of candidate binary |
| `72` | `32` | `omsc_sha256` | 32-byte SHA-256 of `OMSC01` reproducible build capsule |
| `104` | `32` | `omev_sha256` | 32-byte SHA-256 of No-Lean `OMEV01` proof bundle |
| `136` | `32` | `ir_sha256` | 32-byte SHA-256 of canonical `OSC1IR` policy artifact |
| `168` | `32` | `wit1_pub` | 32-byte Ed25519 public key of Witness 1 (quorum signer) |
| `200` | `32` | `wit2_pub` | 32-byte Ed25519 public key of Witness 2 (distinct) |
| `232` | `32` | `wit3_pub` | 32-byte Ed25519 public key of Witness 3 (distinct) |
| `264` | `32` | `cold_pub` | 32-byte offline `COLD_GUARDIAN` Ed25519 public key |
| `296` | `24` | `rsv` | 24 reserved bytes (MUST be `0`, 8-byte aligns sig at offset `320`) |
| `320` | `64` | `ed25519_sig` | 64-byte Ed25519 sig over `"OMUP01-UPGRADE-V1" \|\| 0x00 \|\| body[0..320)` (or `"OMUP01-VETO-V1"` when `flags_u16 & 0x8000 != 0`) |

- **Veto Dominance (`flags_u16 = 0x8000 | is_cold`):** Reuses the registered `OMUP01` magic (zero unregistered `OM*` magics) with domain `"OMUP01-VETO-V1"` binding `bin_sha256`; a valid `COLD_GUARDIAN` veto (matching `cold_pub`) OR any validly signed counter-proof veto halts `apply` with `rc=63` leaving `<target_bin>` completely untouched.

### 4.20 `OMDT01`: Encrypted Store-and-Forward DTN Bundle (`92 B` Header + Ciphertext, Active M7)

Used by `omega-halo-dtn` (`src/halo_dtn_sync.om`) for opportunistic air-gapped CRDT/lattice sync with `0600` file permissions and **zero plaintext bytes on disk** (`hcp7_dtn_bundle_admit`):

| Offset | Size | Field | Type / Value |
|---:|---:|---|---|
| `0` | `6` | `magic` | ASCII `"OMDT01"` |
| `6` | `2` | `hash_alg_u16` | `u16 LE` (`1..2`) |
| `8` | `2` | `crypto_suite_u16` | `u16 LE` (`1..3`) |
| `10` | `2` | `carrier_id_u16` | `u16 LE` (`5` = DTN/L2 or `1..6`) |
| `12` | `2` | `hop_u16` | `u16 LE` current hop count (`<= max_hops`) |
| `14` | `2` | `max_hops_u16` | `u16 LE` maximum hop ceiling (`1..16`) |
| `16` | `8` | `expires_s_u64` | `u64 LE` bundle expiration timestamp |
| `24` | `4` | `pay_len_u32` | `u32 LE` ciphertext payload length |
| `28` | `4` | `rsv` | 4 reserved bytes (MUST be `0`) |
| `32` | `32` | `bundle_id_sha256` | 32-byte deterministic bundle digest |
| `64` | `12` | `nonce12` | 12-byte ChaCha20-Poly1305 AEAD nonce |
| `76` | `16` | `tag16` | 16-byte Poly1305 AEAD authentication tag |
| `92` | `pay_len` | `ciphertext` | ChaCha20-encrypted lattice/CRDT payload |

- **Fail-Closed Drain Codes:** `0` bit-exact decrypt + admit; `61` AEAD/1-bit tamper failure; `62` expired TTL (`now_s > expires_s`); `64` invalid hop count (`max_hops == 0 || max_hops > 16 || hop > max_hops`).

### 4.21 Air-Gapped Zero-Lean (`LEAN_SEVERANCE`) Immortal Seed Manifest (`hcp7_no_lean_bootstrap_ok`, Active M7)

Used by `omega-halo-seed` (`src/halo_seed_boot.om`) to seal and verify a complete self-reproducing seed directory (`immortal_seed.tsv` with `<role>\t<sha256_hex>\t<rel_path>`, roles `omc`, `omev_kernel`, `ompt01`, `source`, `espec`, Ed25519-signed over `"OMUP01-SEED-V1"`):

- **Zero External Dependencies (`net_deps == 0`):** Refuses any `http://`, `https://`, `..`, or absolute path with `rc=64`; verifies every declared file SHA-256 (`rc=61` on any 1-bit tamper); proves full fresh compilation from `.om` source via `omc` + `OMEV01` zero-axiom verification via `evidentia_kernel` + `OMPT01` blind verification under strict `env -i PATH=/usr/bin:/bin` (`command -v lean` ABSENT, `0%` dependence on GCP, GitHub, ICANN DNS, or external Lean).

---

## 5. Canonical Intelligence, Deductive Proof, Science Council & Cross-Vendor Silicon Bindings

`OM_WAIST_V1.1` retires the earlier M2 placeholder `OMMX01` completely and binds directly to the canonical, shipped Pure-OM-2 contracts across the global ecosystem.

### 5.1 `omega-immortal` (`584595b`) & Read-Only `astra-cortex` MCP

| Canonical Contract | Owning Repo / Pin | Role Bound to `OM_WAIST_V1.1` | Status in Halo |
|---|---|---|---|
| **`OMUM01` + `CXNEUR01`** | `omega-immortal` (`584595b`) | Weight-free Universal Mechanism IR: behavioral-equivalence semantic IDs, near-neighbor `distinguishing_witness` counterexamples, 3-arm Meaning-vs-Operator-vs-Syntax factorial probes, and `CXNEUR01` neuron bindings. | Referenced via `MECHANISM_SLOT` (`RESERVED`, wired M3/M6-M7) |
| **`OMPT01`** | `omega-immortal` (`584595b`) | Periodic Table Pattern Capsule covering classes `1..8` (`Recognition`, `Association`, `Binding`, `Memory`, `Reasoning`, `Abstraction`, `Composition`, `Verification`). | Referenced via `MECHANISM_SLOT` (`RESERVED`, wired M3/M6-M7) |
| **`OMIA01`** | `omega-immortal` (`584595b`) | 7-dimension cumulative interference atlas recording successes, partials, nulls, and failures to prevent collateral regression. | Upstream reference (wired M6-M7) |
| **`OMCR01` + `om-kernel`** | `omega-immortal` (`584595b`) | Tiny frozen `< 1,500 LOC` static-arena logical kernel verifying `.omb` proof certificates and `SOUNDNESS_CERT` crumb-ledger bindings (zero collision with Halo's `OMHC01` exit receipt in Section 4.4). | Upstream reference (wired M6-M7) |
| **`OMGN01`** | `omega-immortal` (`584595b`) | Tamper-evident zero-regression promotion ratchet for non-destructive `Omega 1..6` checkpoints. | Upstream reference (wired M6-M7) |
| **`astra-cortex` MCP** | `~/.local/bin/astra-cortex-mcp` (`b9c8673`) | Strictly read-only Pure Seeded `OM-2` query interface over Cortex semantic IDs, distinguishing witnesses, Lean proof hashes, `CXNEUR01` neuron bindings, and manifest integrity. | Read-only custody bridge |

**Strict Custody & Scientific Honesty Boundary:** Raw model weights, private task panels, and live Astra 6.3 workspaces stay strictly private and untouched inside the owner's `OMPR01` Personal Cell. Only explicitly promoted weight-free `OMUM01` / `OMPT01` mechanisms and blinded replication shards enter the global lattice. Cross-architecture synthesis scaling to complex reasoning remains explicitly labeled an open scientific hypothesis until demonstrated by independent Cortex-disconnected replication on unseen problems.

### 5.2 Zero-Axiom Deductive Proofs, `OSC1IR v2`, Science Council & Cross-Vendor GPUs

- **Zero-Lean Deductive Proof Path (`omega-evidentia` `3c5f77a`):** Pure-OM-2 `OMEV01` zero-axiom deductive kernel (`evidentia_kernel`, patched `EVID-SOUNDNESS-002` `0e664d3d...`, strict positivity, large-elimination guards, zero dataset/network I/O) + `OMEV02` zero-Lean kernel v2 (`evidentia_kernel_v2`, `d5211fa1...`) + 3-axis empirical certificate engine (`evidentia_cert`) + `LEAN_SEVERANCE`. Halo dual-verifies M3-M7 policy and lattice invariants with `OMEV01` (No-Lean `PATH=/usr/bin:/bin`) + Lean 4.36.0 (`128/128` theorems) and verified air-gapped zero-Lean self-verification in M7.
- **Fail-Closed `OSC1IR v2` (`omega-inspector` `904ef25`):** Targets `OSC1IR v2` (`version=10`) with 28-byte contract lifting, fail-closed `PR_ERR_IR = 4` refusal on unhandled opcodes, `@pure` Lean proofs, and `672 B` `OMSC01` capsules (`32 + 10 * 64`).
- **6-Droid Science Council (`omega-droids` `752d817`):** Autonomous Pure-OM-2 science council (`sci_bio`, `sci_evidentia`, `sci_adversary`, and sibling droids) emitting verifiable `OMBN01` / `OMSW01` work shards in M2+/M6.
- **Cross-Vendor Pure-OM-2 GPU Fabric (`omega-mv` `fc2ce4982`, `18bb4b14f`):** M3 personal `OMPR01` inference wormholes (`om://spark.drake`) and M6 `OMRC01`-gated `oh-infer` / `OMSW01` compute dispatch target Zero-CUDA Pure-OM-2 silicon across **NVIDIA Blackwell GB10** (`q36-35b`), **NVIDIA Hopper H100 `sm_90`** (`Qwen3.8-27B-FP8`, `omega-serve-nv`), **AMD Instinct MI300X / MI325X** (`omega-serve-amd`), Apple Silicon, and `Omega 1..6` checkpoints (direct GPU kernel execution inside `omega-halo`: `verdict: NOT_RUN`, `XID_DELTA=0`; M3 wormholes proxy encrypted traffic to an already-running `omega-router` endpoint without claiming the GPU).

---

## 6. `halo.waist.tsv`: Declarative Organ Manifest Format

Any Omega or AIEN repository attaches to `OM_WAIST_V1` / `OM_WAIST_V1.1` without rewriting its internals by placing a declarative `halo.waist.tsv` manifest at its repository root.

### 6.1 Exact Grammar & Validation Contract (`omega-halo waist-check`)

1. **Line 1 Magic Header:** MUST equal `# OM_WAIST_V1` (retained for deterministic `omega-halo waist-check` compatibility).
2. **Comments & Blank Lines:** Additional lines beginning with `#` or empty lines are skipped.
3. **Column Header Row:** The first non-comment, non-blank line MUST be the exact 9 tab-separated columns:
   ```text
   organ_id	contract_kind	role	hash_alg	crypto_suite	carrier_id	source_path	ir_or_bin_path	status
   ```
4. **Data Rows (at least 1 required, including at least 1 `MECHANISM_SLOT` row):** Every subsequent non-comment, non-blank line MUST contain exactly 9 non-empty tab-separated fields:
   - `organ_id`: unique dotted organ identifier (e.g. `halo.enroll_policy`, `halo.crdt_policy`, `halo.mechanism_omum01`, `halo.mechanism_ompt01`).
   - `contract_kind`: one of `COMPUTE_IR`, `CONFLUENT_MEM`, `CELL_WALL`, `AGILE_ENVELOPE`, `MECHANISM_SLOT`.
   - `role`: lowercase role slug.
   - `hash_alg`, `crypto_suite`, `carrier_id`: decimal `u16` values satisfying `hep_envelope_ok(hash_alg, crypto_suite, carrier_id) == 1` (`1`, `1`, `1` in `halo.waist.tsv`; wire `OMST01` frames carry `carrier_id_u16 = 3`).
   - `source_path`: repo-relative source or spec path.
   - `ir_or_bin_path`: repo-relative canonical `.oir` artifact, compiled binary path, external canonical contract reference (e.g. `omega-immortal:OMUM01`), or `RESERVED`.
   - `status`: `ACTIVE` or `RESERVED`.
5. **Zero-PII / Zero-IP Hygiene:** `halo.waist.tsv` MUST NOT contain raw IPv4 quads or private key material.

---

## 7. Canonical Policy Cores, OSC1IR Binding & Formal Audit Floor

### 7.1 M2 Enrollment Policy Core (`src/halo_enroll_policy.om`)

Implements M2 admission, anti-Sybil, Dual-Tier Turing promotion, monotonic quarantine projection, and zero-PII gates (`<= 6` params/fn, `0` `omega-inspector --strict` hazards, `max_regs = 9`, `reg_warn = 0`):

- **Globals:** `global hep_peer ulong 2` (`[0]=cur_strikes, [1]=cur_ub`), `global hep_out ulong 5` (`[0]=next_strikes, [1]=next_ub, [2]=lane, [3]=quota_mib, [4]=quarantined`).
- **Functions (`fn 0..10`):** `hep_peer_set`, `hep_write_out`, `hep_turing_add_cap`, `hep_daily_quota_mib`, `hep_envelope_ok`, `hep_challenge_ok`, `hep_rate_ok`, `hep_eval_witness`, `hep_eval_submit`, `hep_sync_project_admit`, `hep_status_zero_pii_ok`.
- **Canonical `OSC1IR` (`ngcheck ACCEPT`):**
  - `artifacts/halo_enroll_policy.oir`: `SHA-256 0c6db1cdbfdcae793e179e3d745f597ebc807447406ce615e15f921f9394ef68` (`fns=12 blocks=96 ops=279`)
  - `artifacts/halo_enroll_oracle.oir`: `SHA-256 e618b54c7bf7b20255c3c4f49a477c78a6a06698228d1011c4c0caa9bc0c9b03` (`fns=20 blocks=398 ops=1427`, `156/160` mutants killed; `156/156` non-equivalent killed).

### 7.2 M3 Sovereign CRDT, Bridge, RS & Wormhole Policy Core (`src/halo_crdt_policy.om`)

Implements M3 Confluent CRDT join-semilattice, monotonic 1-strike fraud slashing, Turing-bonded bridge eligibility, day-1 sovereign striping eligibility, `K-of-N` GF(256) RS bounds, and Personal `OMPR01` blind-relay wormhole isolation (`<= 6` params/fn, `0` `omega-inspector --strict` hazards, `max_regs = 5`, `reg_warn = 0`):

- **Globals:** `global hcp_a ulong 4`, `global hcp_b ulong 4` (`[0]=turing_ub, [1]=fraud, [2]=epoch, [3]=stake_ub`), `global hcp_out ulong 5` (`[0]=turing_ub, [1]=fraud, [2]=epoch, [3]=stake_ub, [4]=bridge_ok`).
- **Constants:** `HCP_MAX_TURING_UB=1000000000000`, `HCP_BRIDGE_MIN_STAKE_UB=5000000`, `HCP_BRIDGE_MIN_WITNESS=3`, `HCP_RS_MAX_N=16`.
- **Functions (`fn 0..10`):**
  - `fn 0`: `hcp_max_u64(a: ulong, b: ulong) -> ulong`
  - `fn 1`: `hcp_clamp_ub(v: ulong) -> ulong`
  - `fn 2`: `hcp_set_a(turing_ub: ulong, fraud: ulong, epoch: ulong, stake_ub: ulong) -> void`
  - `fn 3`: `hcp_set_b(turing_ub: ulong, fraud: ulong, epoch: ulong, stake_ub: ulong) -> void`
  - `fn 4`: `hcp_write_out(turing_ub: ulong, fraud: ulong, epoch: ulong, stake_ub: ulong, bridge_ok: ulong) -> void`
  - `fn 5`: `hcp_join_state() -> void`
  - `fn 6`: `hcp_apply_fraud(fraud_sig_ok: ulong, mismatch_proven: ulong) -> ulong`
  - `fn 7`: `hcp_bridge_eligible(fraud: ulong, stake_ub: ulong, witness_count: ulong, quorum_ok: ulong) -> ulong`
  - `fn 8`: `hcp_sovereign_stripe_eligible(fraud: ulong) -> ulong`
  - `fn 9`: `hcp_rs_params_ok(k: ulong, n: ulong, received: ulong) -> ulong`
  - `fn 10`: `hcp_wormhole_admit(same_root: ulong, cert_sig_ok: ulong, quarantined: ulong, replay: ulong) -> ulong`
- **Canonical `OSC1IR` (`ngcheck ACCEPT`):**
  - `artifacts/halo_crdt_policy.oir`: `SHA-256 3914bb4b840510dcb0d9e52b52e482c8332dd3f033234470cce857d9b40348b5` (`fns=12 blocks=66 ops=269`)
  - `artifacts/halo_crdt_oracle.oir`: `SHA-256 338dc6513ba5b9d6d51ef1b061a585ba77799244c85641932742ded20e7f9085` (`fns=18 blocks=276 ops=1172`, `102/104` mutants killed; `102/102` non-equivalent killed).

### 7.3 M4 Algorithm-Agile Crypto & Blind `F_{p^2}` ZK-STARK Policy Core (`src/halo_crypto_policy.om`)

Implements M4 agile hash/suite registries, strict anti-downgrade transitions, `OMDH01` dual-hash bridge checks, `OMZK01` `F_{p^2}` soundness floors, and blind nullifier double-spend/slash refusal (`<= 5` params/fn, `0` `omega-inspector --strict` hazards, `max_regs = 5`, `reg_warn = 0`):

- **Constants:** `HKP_HASH_SHA256=1`, `HKP_HASH_SHA3_256=2`, `HKP_SUITE_CLASSIC_V1=1`, `HKP_SUITE_PQ_HYBRID=2`, `HKP_SUITE_PQ_ZK=3`, `HKP_ZK_MIN_EXT_DEG=2`, `HKP_ZK_MIN_FIELD_B=64`, `HKP_ZK_MIN_BLOWUP_L2=3`, `HKP_ZK_MAX_BLOWUP_L2=8`, `HKP_ZK_MAX_QUERIES=1024`, `HKP_ZK_MIN_RAW_BITS=200`.
- **Functions (`fn 0..5`):**
  - `fn 0`: `hkp_hash_alg_ok(hash_alg: ulong) -> ulong`
  - `fn 1`: `hkp_suite_ok(suite: ulong) -> ulong`
  - `fn 2`: `hkp_suite_upgrade_ok(old_suite: ulong, new_suite: ulong) -> ulong`
  - `fn 3`: `hkp_dual_hash_bridge_ok(old_alg: ulong, new_alg: ulong, prev_match: ulong, sig_ok: ulong) -> ulong`
  - `fn 4`: `hkp_zk_soundness_ok(ext_deg: ulong, field_bits: ulong, blowup_log2: ulong, queries: ulong) -> ulong` (requires `queries * blowup_log2 >= 200` so `conjectured = 128b` and `proven_johnson >= 100b`)
  - `fn 5`: `hkp_blind_nullifier_admit(stark_ok: ulong, root_match: ulong, not_slashed: ulong, nullifier_seen: ulong, epoch_ok: ulong) -> ulong`
- **Canonical `OSC1IR` (`ngcheck ACCEPT`):**
  - `artifacts/halo_crypto_policy.oir`: `SHA-256 44e8207b313c20bd92a4e8c53ef0bcc1d826125b7c75e144940cae55bcced627` (`fns=7 blocks=73 ops=156`)
  - `artifacts/halo_crypto_oracle.oir`: `SHA-256 0bd44a7f0cc2cdd65d23fac42c42e3954c19fdb02187c6ac22057d1ec9034223` (`fns=10 blocks=250 ops=748`, `100/100` = `100.0%` binary IR mutants killed, `0` survivors).

### 7.4 M5 Substrate-Independent & Universal Carrier Policy Core (`src/halo_carrier_policy.om`)

Implements M5 universal carrier agility (`1..6`), `OMIR01` portable IR cache admission, `OML301` Layer-3 SSRF/SMTP/MTU filtering, `OMP2P1` mutual-`OMPR01` P2P vs `K-of-N` fallback selection, and `$0`-signing-fee enforcement (`<= 5` params/fn, `0` `omega-inspector --strict` hazards, `max_regs = 5`, `reg_warn = 0`):

- **Constants:** `HCP5_CARRIER_MIN=1`, `HCP5_CARRIER_MAX=6`, `HCP5_IP_V4=4`, `HCP5_IP_V6=6`, `HCP5_P2P_REFUSE=0`, `HCP5_P2P_FALLBACK=1`, `HCP5_P2P_DIRECT=2`.
- **Functions (`fn 0..4`):**
  - `fn 0`: `hcp5_carrier_ok(carrier_id: ulong) -> ulong`
  - `fn 1`: `hcp5_ir_cache_admit(ir_hash_ok: ulong, ngcheck_ok: ulong, inspector_ok: ulong, cache_isa_ok: ulong) -> ulong`
  - `fn 2`: `hcp5_l3_frame_admit(mtu_ok: ulong, ip_ver: ulong, not_ssrf: ulong, not_smtp: ulong) -> ulong`
  - `fn 3`: `hcp5_p2p_select(same_root: ulong, cert_ok: ulong, direct_ok: ulong, direct_rtt_ms: ulong, relay_rtt_ms: ulong) -> ulong`
  - `fn 4`: `hcp5_target_signing_fee_ok(signing_fee_usd: ulong) -> ulong`
- **Canonical `OSC1IR` (`ngcheck ACCEPT`):**
  - `artifacts/halo_carrier_policy.oir`: `SHA-256 3812880dcac0d92fff0f73aa6a57ea4da728d0d7bd29e81dccba5017df5266fe` (`fns=6 blocks=51 ops=113`)
  - `artifacts/halo_carrier_oracle.oir`: `SHA-256 1ada1362404be7e6169db3541b1e32e2d2f5e8df253995522b12083047bb5ba3` (`fns=9 blocks=183 ops=554`, `67/67` = `100.0%` binary IR mutants killed, `0` survivors).

### 7.5 M6 Verifiable Compute Grid & Blind Replication Policy Core (`src/halo_compute_policy.om`)

Implements M6 `OMSW01` job kinds, personal-default privacy routing, ADR 0047 `OMRC01` `T > 0` compute gating, exact Turing conservation settlement with 1-strike `OMIF01` spot-audit slashing, and Cortex-disconnected blind replication isolation (`<= 5` params/fn, `0` `omega-inspector --strict` hazards, `max_regs = 8`, `reg_warn = 0`):

- **Globals:** `global hcp6_esc ulong 4` (`[0]=req_ub, [1]=wrk_ub, [2]=wrk_stake, [3]=cost_ub`), `global hcp6_out ulong 5` (`[0]=req_out, [1]=wrk_out, [2]=stake_out, [3]=slashed, [4]=settled`).
- **Constants:** `HCP6_JOB_MIN=1`, `HCP6_JOB_MAX=4`, `HCP6_MIN_COST_UB=1000000`, `HCP6_MIN_STAKE_UB=5000000`, `HCP6_MAX_BAL_UB=1000000000000`, `HCP6_SCHED_MAX=65535`, `HCP6_SETTLE_REF=0`, `HCP6_SETTLE_OK=1`, `HCP6_SETTLE_SLASH=2`.
- **Functions (`fn 0..9`):**
  - `fn 0`: `hcp6_set_balances(req_ub: ulong, wrk_ub: ulong, wrk_stake: ulong, cost_ub: ulong) -> void`
  - `fn 1`: `hcp6_write_out(req_out: ulong, wrk_out: ulong, stake_out: ulong, slashed: ulong, settled: ulong) -> void`
  - `fn 2`: `hcp6_job_kind_ok(job_kind: ulong) -> ulong`
  - `fn 3`: `hcp6_privacy_route_admit(is_public: ulong, opt_in: ulong, fw_clean: ulong, same_root: ulong) -> ulong`
  - `fn 4`: `hcp6_adr47_compute_admit(has_omrc_turing: ulong, req_ub: ulong, cost_ub: ulong, wrk_fraud: ulong, wrk_stake_ub: ulong) -> ulong`
  - `fn 5`: `hcp6_settle_spot_audit(admit_ok: ulong, rcpt_sig_ok: ulong, spot_match: ulong) -> ulong`
  - `fn 6`: `hcp6_cortex_isolation_ok(uses_raw_weights: ulong, touches_private_cell: ulong, blind_panel_ok: ulong) -> ulong`
  - `fn 7`: `hcp6_min_specialist_loads(s: ulong, p: ulong, c: ulong) -> ulong`
  - `fn 8`: `hcp6_shared_trunk_layers(n: ulong, f_shared: ulong, k_spec: ulong) -> ulong`
  - `fn 9`: `hcp6_schedule_budget_ok(claimed_loads: ulong, s: ulong, p: ulong, c: ulong) -> ulong`
- **Canonical `OSC1IR` (`ngcheck ACCEPT`):**
  - `artifacts/halo_compute_policy.oir`: `SHA-256 ccadf1cc20008c7cc1d1a7e804e27d4c3dc7d50607ff4be52cc0090a00a5f9a1` (`fns=11 blocks=98 ops=304`)
  - `artifacts/halo_compute_oracle.oir`: `SHA-256 0de77d01d1f2241f5d26a04e6d63897537616e24c15510ba1d8547628844409a` (`fns=16 blocks=370 ops=1291`, `171/171` = `100.0%` binary IR mutants killed, `0` survivors).

### 7.6 M7 Self-Reproducing Zero-Lean Immortality Policy Core (`src/halo_immortal_policy.om`)

Implements M7 proof-carrying upgrade dual-gates (`OMUP01`), unconditional `COLD_GUARDIAN`/counter-proof veto dominance, unconditional local `OMPR01` pin sovereignty, encrypted `OMDT01` DTN hop/TTL bounds, and air-gapped zero-Lean zero-cloud seed bootstrap (`<= 6` params/fn, `0` `omega-inspector --strict` hazards, `max_regs = 6`, `reg_warn = 0`):

- **Globals:** `global hcp7_up ulong 6` (`[0]=omsc_ok, [1]=omev_nolean_ok, [2]=insp_ok, [3]=mutant_ok, [4]=wit_cnt, [5]=wit_stake_ub`); `global hcp7_veto ulong 5` (`[0]=now_s, [1]=prop_s, [2]=tlock_s, [3]=cold_veto, [4]=cproof_veto`).
- **Constants:** `HCP7_MIN_WIT=3`, `HCP7_MIN_STAKE_UB=15000000`, `HCP7_MIN_TLOCK_S=86400`, `HCP7_DTN_MAX_HOPS=16`, `HCP7_RC_ADMIT=0`, `HCP7_RC_REFUSE_MATH=1`, `HCP7_RC_REFUSE_QUORUM=2`, `HCP7_RC_REFUSE_TLOCK=3`, `HCP7_RC_VETOED=4`, `HCP7_RC_PINNED=5`.
- **Functions (`fn 0..7`):**
  - `fn 0`: `hcp7_set_gates(omsc_ok: ulong, omev_nolean_ok: ulong, insp_ok: ulong, mutant_ok: ulong, wit_cnt: ulong, wit_stake_ub: ulong) -> void`
  - `fn 1`: `hcp7_set_veto(now_s: ulong, prop_s: ulong, tlock_s: ulong, cold_veto: ulong, cproof_veto: ulong) -> void`
  - `fn 2`: `hcp7_math_floor_ok(omsc_ok: ulong, omev_nolean_ok: ulong, insp_ok: ulong, mutant_ok: ulong) -> ulong`
  - `fn 3`: `hcp7_quorum_ok(wit_cnt: ulong, wit_stake_ub: ulong) -> ulong`
  - `fn 4`: `hcp7_timelock_mature(now_s: ulong, prop_s: ulong, tlock_s: ulong) -> ulong`
  - `fn 5`: `hcp7_upgrade_eval(local_pin: ulong, local_owner_ok: ulong) -> ulong`
  - `fn 6`: `hcp7_dtn_bundle_admit(aead_ok: ulong, hop_cnt: ulong, max_hops: ulong, now_s: ulong, expires_s: ulong) -> ulong`
  - `fn 7`: `hcp7_no_lean_bootstrap_ok(omc_hash_ok: ulong, omev_ok: ulong, ompt_ok: ulong, net_deps: ulong) -> ulong`
- **Canonical `OSC1IR` (`ngcheck ACCEPT`):**
  - `artifacts/halo_immortal_policy.oir`: `SHA-256 73f3f9f31e5afccd7b78e47e6c9e884732d35d33e109400e0c5e789d4417a07b` (`fns=9 blocks=81 ops=271`)
  - `artifacts/halo_immortal_oracle.oir`: `SHA-256 2b91e179bb1edca9aca1e6b9ebcb8bf3d0c5acf7f5e2b2f49da21b6bb1fdab82` (`fns=12 blocks=243 ops=928`, `119/120` killed = `100.0%` non-equivalent killed; sole survivor `fn 4 m_5_c0.oir` is mathematically equivalent `lt`/`le` unsigned-underflow guard).

### 7.7 Mandatory Formal Proof, ZK-STARK & Hardware Audit Floor

- **Lean 4.36.0 + `OMEV01` Dual-Verification (`HaloPolicyLaw.lean`, `HaloEnrollmentLaw.lean`, `HaloSovereignM3Law.lean`, `HaloCryptoM4Law.lean`, `HaloCarrierM5Law.lean`, `HaloComputeM6Law.lean`, `HaloImmortalM7Law.lean`, `halo_m3..m7.espec`):**
  - Every `OM_WAIST_V1.1` policy core MUST pass `lean -DwarningAsError=true` with `sorry_count: 0`, `native_decide_count: 0`, `#print axioms`: `axioms: [propext, Classical.choice, Quot.sound]` (or `[]`), and explicit `broken_model_controls` refuted across all 7 milestones (including M7 veto override, pin override, immature timelock, skipped `OMEV01` proof, plaintext/expired DTN, and cloud-dependent bootstrap controls), plus strict zero-Lean `OMEV01` verification under `env -i PATH=/usr/bin:/bin`.
- **`OMZK01` `F_{p^2}` ZK-STARK Audit Floor:** `conjectured_soundness_bits: 128` (`>= 100`, capped at 128-bit `F_{p^2}` challenge field), `proven_johnson_bits: 102` (`>= 100`), Goldilocks `F_{p^2}` (`ext_deg=2`, `blowup=8`, `queries=68`, zero grinding); static constant-time branchless secret arithmetic audited via `omega-inspector --strict` (physical EM/power side-channel lab remains `NOT_RUN`).
- **GPU Execution Scope:** Direct GPU kernel execution inside `omega-halo` is `verdict: NOT_RUN`, `XID_DELTA=0` (M6 live spot-audit runs deterministically on Spark loopback `omega-router` CPU `omega-llm-15.8m-om2` without disturbing active GPU daemons; remote cross-vendor H100/MI300X/GB10-35B GPU slots are `NOT_RUN` inside Halo).
