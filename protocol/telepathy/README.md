# Omega Telepathy (`omega-telepathy`)

> **Public Lighthouse & Zero-Ask Pledge:** Nothing is for sale here. Zero login, zero telemetry, zero C, zero `libc`, zero Linux RDMA (`rdma_rxe` / `libibverbs`), and zero `sudo` on macOS. Every node in the fabric is 100% pure seeded Omega (`.om`).

**What this unlocks:** Instead of renting cloud clusters or fighting Linux InfiniBand/RoCE kernel modules, **Omega Telepathy** turns every Ethernet machine you already own — **DGX Spark**, **Raspberry Pi 5**, and **Apple Silicon MacBook** — into **one single unified shared-memory fabric** (a 4 MiB Holographic Law Blackboard + 64 KiB 2:4 Sparse NVFP4 Basis Matrix) secured by **128-bit Goldilocks Poseidon2 capability MACs** and **Lean 4 kernel-verified isolation proofs**.

**The everyday analogy:** Normal distributed systems mail JSON envelopes through a post office (TCP/HTTP/JSON/cloud APIs) just to agree on one number. Omega Telepathy bolts a shared whiteboard directly onto the Ethernet wire: every 96-byte frame encodes the verb, type sort, and slot straight into the address (`raddr`), signs it with an unforgeable per-aperture Poseidon2 capability key, and only lets strictly shorter verified derivations win the 64-bit Lattice CAS.

---

## 1. Unified 3-Node Architecture (`Spark` + `Pi 5` + `MacBook`)

All three physical machines speak the **exact same 96-byte zero-header Telepathy payload** (`raddr`, `seq`, `peer_rkey_mask|flags`, `arg0`, `arg1`, 128-bit Goldilocks Poseidon2-`E2M1` capability MAC, 40-byte payload) onto **one single 4 MiB Holographic Law Blackboard (`16,384 × 256 B`) + 64 KiB 2:4 Sparse NVFP4 Basis Matrix**:

| Node | Hardware / OS | Source & Binary | Wire Transport | Privilege |
|---|---|---|---|---|
| **Spark (`enP7s7`)** | NVIDIA Grace Cortex-X925 AArch64 | [`src/telepathy_l2.om`](src/telepathy_l2.om) (`36 KB` static ELF) | Dual-ingress `pollfds`: Raw Layer-2 `0x88B5` + LAN-only UDP `:8850` | `CAP_NET_RAW` for L2 `0x88B5` |
| **Pi 5 (`eth0`)** | Raspberry Pi 5 Cortex-A76 AArch64 | [`src/telepathy_l2.om`](src/telepathy_l2.om) (`36 KB` static ELF) | Dual-ingress `pollfds`: Raw Layer-2 `0x88B5` + LAN-only UDP `:8850` | `CAP_NET_RAW` for L2 `0x88B5` |
| **MacBook (`en6`)** | Apple Silicon ARM64 Mach-O (`AX88179B` GbE) | [`src/telepathy_mac.om`](src/telepathy_mac.om) (`51 KB` native Mach-O) | Kernel-pinned `en6` (`IP_BOUND_IF=21`) UDP `:8850` | **Zero `sudo`** |

- **Bit-exact cross-architecture parity:** All three machines emit the identical Poseidon2 capability tag (`raddr=0x000000100096c800 cap_tag0=0xa7b70302509be275`).
- **Bare-metal Aienux wire compatibility:** The 110-byte Layer-2 `0x88B5` frame (`14 B` Eth header + `96 B` Telepathy payload) is byte-identical to what bare-metal Aienux (`SPARK.EFI`) writes to the Realtek 8127 10GbE MMIO ring.

---

## 2. Live 3-Node Physical Wire Soak (`216,000` Wire Frames, `0` Drops)

Full receipt: [`receipts/THREE_NODE_UNIFIED_FABRIC_20261129.md`](receipts/THREE_NODE_UNIFIED_FABRIC_20261129.md)

| Fabric Edge | Transport | Wire Ops (`×2` Frames) | Avg RTT | Ops/sec | Negative Controls Rejected | Drops |
|---|---|---:|---:|---:|---:|---:|
| **Spark → Pi 5** | Raw L2 `0x88B5` | `60,000` (`120,000`) | `528 µs` | `1,890` | `40,000 / 40,000` | **`0`** |
| **Pi 5 → Spark** | Raw L2 `0x88B5` | `12,000` (`24,000`) | `503 µs` | `1,987` | `8,000 / 8,000` | **`0`** |
| **3-Node Concurrent: Pi 5 → Spark** | Raw L2 `0x88B5` | `12,000` (`24,000`) | `502 µs` | `1,988` | `8,000 / 8,000` | **`0`** |
| **3-Node Concurrent: MacBook → Spark** *(simultaneous on same Spark blackboard)* | `en6` `IP_BOUND_IF=21` `:8850` | `12,000` (`24,000`) | **`436 µs`** | **`2,293`** | `8,000 / 8,000` | **`0`** |
| **Direct MacBook → Pi 5** | `en6` `IP_BOUND_IF=21` `:8850` | `12,000` (`24,000`) | **`478 µs`** | **`2,089`** | `8,000 / 8,000` | **`0`** |
| **Combined 3-Node Total** | **Unified `0x88B5` + `en6`** | **`108,000` (`216,000` frames)** | **`436–528 µs`** | **`1,890–2,293`** | **`72,000 / 72,000` (`100%`)** | **`0`** |

Every round tests **6 live wire operations**: positive descending-cost 64-bit Lattice CAS, regressing-cost CAS reject, unverified `vmask=0` CAS reject, `RKEY_DENY` (`ASK/OFFER` `mask=0x3` peer attempting `VERB_BASIS` graft), `CAP_TAG_DENY` (1-bit flipped 128-bit Poseidon2 capability MAC), and positive `VERB_BASIS` 2:4 sparse NVFP4 row graft.

---

## 3. OMEGA-FIELD v1.0 (`OMFD` — Sovereign `5,745 MHz` Wireless Layer)

[`specs/OMEGA_FIELD_V1.md`](specs/OMEGA_FIELD_V1.md) + [`src/omega_field.om`](src/omega_field.om) (100% pure seeded `OM-2`, zero C / zero `libc` / zero `wpa_supplicant` / zero IP) extends the fabric over raw `5,745 MHz` Channel 149 with Goldilocks $\mathbb{F}_p$ Vandermonde RLNC and bounded Two-Tier `FIF_FCSFAIL` damaged-wave healing:
- **Live `5,745 MHz` Over-the-Air Proof (Pi 5 `CYW43455` → Spark `MT7925`, [`receipts/OMEGA_FIELD_V1_SELFTEST_20261129.md`](receipts/OMEGA_FIELD_V1_SELFTEST_20261129.md)):** Pi 5 transmitted 10 unassociated `5,745 MHz` `0xDD` `4F:4D:47` `"OMFD"` waves via pure-OM-2 `nl80211` (`fam=37`); Spark `MT7925` (`wlP9s9` `FIF_FCSFAIL` monitor) decoded **`clean_ok=2`**, **resurrected `healed_fcsfail=3` physical `RADIOTAP_F_BADFCS` damaged waves live** under ambient Channel 149 interference (`-24/-25 dBm`), and dropped **`gate90_wifi_noise_drop=67`** non-Omega Wi-Fi frames (`0` false accepts).
- **Deterministic Selftest:** `100/100` Tier-2 1-bit payload heals, `100/100` Tier-1 multi-byte limb splices, `K=8, R=4` (`33%` erasure, `0` ACKs) bit-exact 448-byte RLNC recovery (`root0=0xe6f700a0cf79ffc0`), plus `Gate 90` & `Gate 85` negative controls.
- **Lean 4.36.0 (`proofs/OmegaFieldProofs.lean`):** `10/10` theorems proved (`sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]`, `negative_controls: PASS` — `2/2` broken-model negative controls).

### 3b. OMEGA-FIELD v1.1 Hardened Keyed-MAC & Anti-Replay Companion ([`src/omega_field_v1_1.om`](src/omega_field_v1_1.om))

To harden wireless framing against active attackers (not only random `5,745 MHz` RF noise) while preserving the SHA-256-pinned `v1.0` air-proof binary untouched, [`src/omega_field_v1_1.om`](src/omega_field_v1_1.om) adds:
- **256-bit Pre-Shared `K_fleet` `"OMFD_MAC"` Sponge MAC (`GATE_AUTH_DROP = 86`, `Bellare, Canetti & Krawczyk 1996`):** Domain-separated (`0x4f4d46445f4d4143`) key whitening on both sponge init and tag output (`frame_seal[0..3]`), rejecting unkeyed or wrong-key forgeries cleanly.
- **64-Epoch Sliding Anti-Replay Bitmap (`GATE_REPLAY_DROP = 87`):** Rejects stale (`>= 64` behind high-water) and duplicate replays on both clean ingress and post-heal commit.
- **Verified DGX Spark AArch64 Receipt ([`receipts/OMEGA_FIELD_V1_1_KEYED_20261129.md`](receipts/OMEGA_FIELD_V1_1_KEYED_20261129.md)):** `46,156 B` static ELF (`NEEDED=0, PT_INTERP=0`), unfiltered `aarch64` `strace -f` (`openat=0, unlinkat=0, child_execve=0`), `OMEGA_FIELD_V1_1: PASS clean=9 healed=196 dropped=10` (`7/7` negative controls) + `OMEGA_FIELD_TX_BURST keyed_mac=1 sent_frames=4 port=18851`.

---

## 4. Lean 4 Kernel-Verified Base ([`proofs/OmkBaseProofs.lean`](proofs/OmkBaseProofs.lean) & [`proofs/OmegaFieldProofs.lean`](proofs/OmegaFieldProofs.lean))

Kernel-verified with **`leanprover/lean4:v4.36.0`** (`sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]`, `negative_controls: PASS` — `8/8` broken-model negative controls refuted):
- **Zero-header `raddr` round-trip & injectivity:** `raddr_verb_roundtrip`, `raddr_sort_roundtrip`, `raddr_slot_roundtrip`, `raddr_injective`
- **Per-aperture `rkey` isolation:** `ask_offer_peer_cannot_graft_basis`, `ask_offer_peer_cannot_write_kv`
- **64-bit Lattice CAS & `ATOMG.E.MIN.U64` semilattice:** `bb_cas_never_admits_unverified`, `bb_cas_monotone_cost`, `atomg_min_comm`, `atomg_min_assoc`

---

## 5. Quickstart & Honest Scope

```sh
# 1. Verify LICENSE SHA-256, zero C/binary checkpoints, and SHA256SUMS.txt
sh verify.sh

# 2. Build & run Spark/Pi 5 unified dual-ingress node (AArch64 Linux, pure omc)
omc < src/telepathy_l2.om > telepathy_l2 && chmod +x telepathy_l2
./telepathy_l2                                         # local selftest
sudo ./telepathy_l2 fabric 2 c0a801e3 8850 24000       # unified L2 0x88B5 + UDP :8850 server

# 3. Build & run MacBook Apple Silicon node (zero sudo, offline Omega NG Mach-O)
{ printf '@ng front-ir\n'; cat src/telepathy_mac.om; } | ng-macos > /tmp/tm.ir
{ printf '@ng opt\n'; cat /tmp/tm.ir; } | ng-macos > /tmp/tm.opt.ir
{ printf '@ng a64 macho\n'; cat /tmp/tm.opt.ir; } | ng-macos > telepathy_mac
chmod +x telepathy_mac && codesign --force --sign - telepathy_mac
TELEPATHY_PEER=spark ./telepathy_mac                   # soak Spark over en6 Ethernet
```

| Verified Today | Honest `NOT_RUN` / `BLOCKED_HARDWARE` Boundary |
|---|---|
| Full 3-node physical Ethernet triangle (`Spark` + `Pi 5` + `MacBook`, `216,000` wire frames, `0` drops), **2026-12-11 Physical Fabric & RDMA Hardware Audit** ([`receipts/PHYSICAL_RDMA_FABRIC_AUDIT_20261211.md`](receipts/PHYSICAL_RDMA_FABRIC_AUDIT_20261211.md): `120,000` fresh `Spark` ↔ `Pi 5` frames across L2 `0x88B5` + new unprivileged [`src/telepathy_udp.om`](src/telepathy_udp.om) `:8850` down to `143 µs` min / `302 µs` avg RTT, `5,510 ops/sec` concurrent dual-ingress, `40,000/40,000` negative controls rejected, `omega-inspector scan --strict CLEAN`), **live `5,745 MHz` over-the-air Pi 5 `CYW43455` → Spark `MT7925` (`clean_ok=2`, `healed_fcsfail=3`, `gate90_wifi_noise_drop=67`)**, and `48/48` Lean 4.36.0 proofs (`0 sorry`, `0 native_decide`). | **2-host hardware ConnectX-7 RoCEv2 / RDMA NIC-bypass soak (and ConnectX-7 QSFP loopback): `BLOCKED_HARDWARE` (`NOT_RUN`)** — Spark (`spark-b87b`) is the sole owned ConnectX-7 (`15b3:1021`) host, both QSFP112 cages report `Cable unplugged` (`cx7-pcie-hotplug` hot-removed all 4 PFs; `ibv_devices` empty), and no second RDMA peer or QSFP loopback cable is attached. **2017 Retina iMac `BCM43602` (`BOOTX64.EFI`) `5,745 MHz` air run** and **bare-metal Aienux `SPARK.EFI` Realtek 8127 MMIO ring soak**: `NOT_RUN`. |

---

## License & Notice

Licensed under **`Apache-2.0 WITH LLVM-exception`** (see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE)).
Companion repos: [`omega-droids`](https://github.com/drakestapleton/omega-droids) · [`omega-helix`](https://github.com/drakestapleton/omega-helix) · Forge: [interplane.io/forge](https://interplane.io/forge/)
