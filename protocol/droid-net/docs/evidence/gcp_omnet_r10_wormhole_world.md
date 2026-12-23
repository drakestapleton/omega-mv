# Rung 10 Pillar 3: Live 7-Region, 5-Continent Planetary Wormhole Gene Federation & Persistent 6-Exit Upgrade Receipt (`GCP_OMNET_R10_WORMHOLE_WORLD`)

- **4th `omega-droid-net` Binary (`omega-wormhole-relay`):**
  - Source: `/Users/drakestapleton/workspace/omega-droid-net/src/wormhole_gene_relay.om` (`omega-inspector scan --strict --json` -> `rc=0 CLEAN`, `functions=33`, `max_regs=13`, `reg_over=0`, `eager_bounds=0`, `unbounded_while=0`)
  - Static ELFs (100% pure seeded `OM-2`, zero C, zero `libc`, zero Wolfram, zero `iptables` edits):
    - `bin/omega-wormhole-relay-a64linux` (`24,260 B`, sha256 `ed28d4fbe0d457e1e5f243eeb71e72078d53b82af4d2783eb77030c525548441`)
    - `bin/omega-wormhole-relay-x86linux` (`144,958 B`, sha256 `4e6d87735f6c61be9f9975fac145def79354843b5a0a4813610b0417289e71e9`)
  - **Existing 6 `omega-droid-net/bin/` Binaries:** 100% byte-for-byte untouched and verified `8/8 OK` via `bin/SHA256SUMS.txt`.
- **Planetary Wormhole Gene Mesh Daemon:**
  - Source: `/Users/drakestapleton/workspace/omega-million/om/wormhole_world_mesh_r10.om` (`omega-inspector scan --strict --json` -> `rc=0 CLEAN`, `functions=83`, `max_regs=13`, `reg_over=0`, `eager_bounds=0`, `unbounded_while=0`)
  - Orchestrator: `/Users/drakestapleton/workspace/omega-million/scripts/run_gcp_wormhole_r10.sh`
- **Staged Real Unseen Data (Verified):**
  - `coevolved_256.sp2pack` (`937,984 B`), `basis_16.omb` (`80 B`, `ver_hash=0x51ac6f654dd4603a`, `epoch_basis_tag=0x603a`), `heldout_genes.omz` (`52,204 B`, `2,800` real unseen Wormhole Seed genes packed into `38` `OMGW01` datagrams `<= 1,440 B <= 1,472 B` MTU-1500).

## 1. 7/7 Live GCP `x86_64` `OMGW_SELFTEST=1` Verification — **PASS**

All 7 GCP OMNET nodes (`privacyvpn`, `headscale-exit-or`, `omega-exit-ca`, `omega-exit-eu`, `omega-exit-jp`, `omega-exit-au`, `omega-exit-br`) passed native `x86_64` `OMGW_SELFTEST=1`:
- `OMGW01_RELAY_SELFTEST PASS: mtu_fit=1440<=1472 valid=200 forged_3xx_401=1 wrong_basis_426=1 replay_3xx_409=1 bloat_7of7_rc=74 ombs01_1to2=ok dual_epoch_0drop=ok emerg_demoted=2 emitted_stops=0 byz_quar_mask=32 quar_drops=1` (`7/7` PASS).

## 2. 5-Continent Teleportation of 2,800 Real Unseen Genes (`38` `OMGW01` Datagrams) + Negative Controls — **PASS**

Split all `38` `OMGW01` datagrams (`2,800` real unseen genes) across 5 active continents through local `omega-wormhole-relay` (`19140 -> 19135`) + planetary mesh gossip (`19230`) + `OMAE03` anti-entropy heal to all 7 regions:
- North America (`privacyvpn`, `us-central1-c`): `8` chunks, `626` genes (`171.0 ms`), negative controls `401/426/409/89` = `100%` refused
- Europe (`omega-exit-eu`, `europe-west4-a`): `8` chunks, `614` genes (`168.0 ms`), negative controls `401/426/409/89` = `100%` refused
- Asia (`omega-exit-jp`, `asia-northeast1-a`): `8` chunks, `625` genes (`177.8 ms`), negative controls `401/426/409/89` = `100%` refused
- Oceania (`omega-exit-au`, `australia-southeast1-a`): `7` chunks, `528` genes (`148.1 ms`), negative controls `401/426/409/89` = `100%` refused
- South America (`omega-exit-br`, `southamerica-east1-a`): `7` chunks, `407` genes (`159.6 ms`), negative controls `401/426/409/89` = `100%` refused
- **7/7 Global Convergence:** `batches=38`, `genes=2800`, `0` errors, **`exec_digest=0xdb8e60de94fbb2de`** (`7/7` bit-identical), Goldilocks **`world_gene_root=0xc2775d794eebf461`** (`7/7` bit-identical), **`poison_exec=0`** (`7/7`), `5/5` continents `100%` refused forged HMAC (`401`), wrong `epoch_basis_tag` (`426`), replay (`409`), and 1-bit `OMH08` poison (`rc=89`).

## 3. Live Cross-Continent `OMBS01` Epoch Promotion (`1 -> 2`) + Colluding `7/7` Bloat Refusal (`rc=74`) — **PASS**

- Colluding `7/7` quorum bloat witness (`occ=2, quorum=7, drift=0`): refused **`rc=74`** on BOTH `omega-wormhole-relay` (`:19140`) and `wormhole-world-mesh-r10` (`:19135`).
- Valid `OMBS01` epoch witness (`occ=64, quorum=5, drift=0, new_tag=0x603b`): promoted `epoch 1 -> 2` across `7/7` regions.
- Interleaved `E=1` (`slot=0, tag=0x603a`) and `E=2` (`slot=1, tag=0x603b`) packets through relay (`19140 -> 19135`) + mesh gossip: **`0` drops** (`dual_e1_ok=39`, `dual_e2_ok=1` on all `7/7` regions), `exec_digest=0xdb8e60de94fbb2de`, `world_gene_root=0x19a584124e1af0f9` (`7/7` bit-identical).

## 4. Cascading 2-Continent `JP+BR` In-Protocol Partition + Byzantine Quarantine + `OMAE03` Heal — **PASS**

- Partitioned `omega-exit-jp` (`rid=4`) and `omega-exit-br` (`rid=6`) in-protocol via `POST /partition?drop=1` (zero `iptables` edits); confirmed `JP+BR` lagged at `batches=40, world_gene_root=0x19a584124e1af0f9` while `NA` advanced to `batches=42, world_gene_root=0x2170f0a31b297e9b`.
- Byzantine quarantine: injected `5` forged gossip packets from synthetic `origin=7` into `privacyvpn:19230` -> `bad_deltas=3`, **`quarantined_mask=128`** (`1<<7`), **`quar_drops=2`**, `poison_exec=0`.
- Unpartitioned `JP+BR` (`POST /partition?drop=0`) + `OMAE03` anti-entropy heal (`POST /heal`): **`7/7` bit-identical convergence** at `batches=42`, `genes=2804`, `epoch=2`, **`exec_digest=0xdb8e60de94fbb2de`**, **`world_gene_root=0x2170f0a31b297e9b`**.

## 5. 3-Platform Offline RFC 8032 Ed25519 Receipt Verification + 1-Bit Tamper Control — **PASS**

Minted `7` live RFC 8032 Ed25519-signed `OMDN01` receipts (one per GCP region, `trit=1`, `epoch=2`, `batches=42`, `genes=2804`, `exec_digest=0xdb8e60de94fbb2de`, `world_gene_root=0x2170f0a31b297e9b`) and created a 1-bit signature-tampered copy:
- **MacBook (Apple Silicon `a64macos`, `omega-credit-ledger-macos`):** clean `LEDGER_SUMMARY verified=7 rejected=0` (`rc=0`); 1-bit tampered `LEDGER_SUMMARY verified=6 rejected=1` (**`MACBOOK_TAMPER_RC=1`**).
- **DGX Spark (`a64linux`, `omega-credit-ledger-a64linux`):** clean `LEDGER_SUMMARY verified=7 rejected=0` (`rc=0`); 1-bit tampered `LEDGER_SUMMARY verified=6 rejected=1` (**`SPARK_TAMPER_RC=1`**).
- **Raspberry Pi 5 `hub` (`a64linux`, `omega-credit-ledger-a64linux`):** clean `LEDGER_SUMMARY verified=7 rejected=0` (`rc=0`); 1-bit tampered `LEDGER_SUMMARY verified=6 rejected=1` (**`PI5_TAMPER_RC=1`**).

## 6. Persistent 6-Exit `omega-wormhole.service` Upgrade & Clean 7/7 Teardown — **PASS**

Installed `/usr/local/bin/omega-wormhole-relay` (`OMGW_SELFTEST=1` PASS) and enabled persistent `omega-wormhole.service` (`${PRIV_IP}:19140 -> 127.0.0.1:19135`, zero `iptables` edits) on all 6 GCP exits, and tore down all `/tmp/om-r10-mesh` temporary files and processes:
- `privacyvpn` (`us-central1-c`): `REMAINING_TMP=0`, `avail_mib=477`.
- `headscale-exit-or` (`us-west1-b`): `REMAINING_TMP=0`, `nf_conntrack_max=7680`, `somaxconn=4096`, `VmRSS=100 KiB` (`< 1 MiB`), `omega-droid,omega-exit,omega-forge-mirror,omega-wormhole` = **`active,active,active,active`**.
- `omega-exit-ca` (`northamerica-northeast1-a`): `REMAINING_TMP=0`, `nf_conntrack_max=7680`, `somaxconn=4096`, `VmRSS=96 KiB` (`< 1 MiB`), `svcs` = **`active,active,active,active`**.
- `omega-exit-eu` (`europe-west4-a`): `REMAINING_TMP=0`, `nf_conntrack_max=7680`, `somaxconn=4096`, `VmRSS=96 KiB` (`< 1 MiB`), `svcs` = **`active,active,active,active`**.
- `omega-exit-jp` (`asia-northeast1-a`): `REMAINING_TMP=0`, `nf_conntrack_max=7680`, `somaxconn=4096`, `VmRSS=100 KiB` (`< 1 MiB`), `svcs` = **`active,active,active,active`**.
- `omega-exit-au` (`australia-southeast1-a`): `REMAINING_TMP=0`, `nf_conntrack_max=7680`, `somaxconn=4096`, `VmRSS=96 KiB` (`< 1 MiB`), `svcs` = **`active,active,active,active`**.
- `omega-exit-br` (`southamerica-east1-a`): `REMAINING_TMP=0`, `nf_conntrack_max=7680`, `somaxconn=4096`, `VmRSS=20 KiB` (`< 1 MiB`), `svcs` = **`active,active,active,active`**.
