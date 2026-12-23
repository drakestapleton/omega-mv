# Rung 9 Live 7-Region, 5-Continent `omega-droid-net` `OMTN01`+`OMBG01` Encrypted Federation & 3-Platform Offline Ed25519 Ledger Receipt (`GCP_OMNET_R9_FEDERATION`)

- **Relay Engine:** `/Users/drakestapleton/workspace/omega-droid-net/src/droid_relay_ombg01.om` (`127,760 B` `target x86linux`, `20,892 B` `a64linux`; pure seeded `OM-2`, zero C, zero `libc`, zero Wolfram, zero `iptables` touches; `6/6` existing `omega-droid-net/bin/SHA256SUMS.txt` binaries verified `OK` & untouched).
- **Ed25519 Receipt Signer & Offline Verifier:**
  - `/tmp/om-r9-stage/omdn01_sign.om` (`omega-inspector scan --strict --json` -> `rc=0 CLEAN`, `max_regs=13`, `reg_over=0`, `eager_bounds=0`)
  - `/tmp/om-r9-stage/plat_macos.om` (`omega-inspector scan --strict --json` -> `rc=0 CLEAN`, `max_regs=5`, `reg_over=0`)
  - `omega-droid-net/src/credit_ledger.om` (`omega-credit-ledger-macos` on Apple Silicon; `omega-credit-ledger-a64linux` on DGX Spark & Raspberry Pi 5 `hub`)
- **Orchestrator:** `/tmp/om-r9-stage/run_gcp_r9_federation.sh`.

## 1. 7/7 Live GCP `x86_64` `OMBG_SELFTEST=1` Verification — **PASS**

All 7 GCP OMNET nodes (`privacyvpn`, `headscale-exit-or`, `omega-exit-ca`, `omega-exit-eu`, `omega-exit-jp`, `omega-exit-au`, `omega-exit-br`) executed `OMBG_SELFTEST=1` natively on live x86_64 silicon:
- `OMBG01_RELAY_SELFTEST PASS: mtu_fit=1440<=1472 valid_88=ok forged_3xx_401=1 replay_3xx_409=1 emerg_demoted=2 byz_quar_mask=32 quar_drops=1 stops_forwarded=0` (`7/7` PASS).

## 2. Live 5-Continent `OMTN01`+`OMBG01` Encrypted Federation (`96,800` Frames) — **PASS**

- Live `omega-droid` (`OMTN01`/`OMDN01` port `19431`), `omega-exit`, and `omega-forge-mirror` systemd services remained `active,active,active` across all 6 exit regions throughout the entire run.
- Paired `droid-relay-ombg01` (`UDP 19130 -> 19120`) with `omega-droid-r8` (`UDP 19120` + 5-continent `OMBG01`/`OMAE02` mesh `19220`):
  - **5-Continent Benchmark (`200` direct + `20` relayed `OMBG01` batches/continent = `1,100` batches = `96,800` authenticated `OMDW01` frames, `0` errors):**
    - North America (`privacyvpn`): `17,600` direct + `1,760` relayed OK, `0` err, `255,072` frames/s, `p50=220us`, `p95=270us`, `50/50` `401`, `25/25` `409`
    - Europe (`omega-exit-eu`): `17,600` direct + `1,760` relayed OK, `0` err, `189,247` frames/s, `p50=270us`, `p95=400us`, `50/50` `401`, `25/25` `409`
    - Asia (`omega-exit-jp`): `17,600` direct + `1,760` relayed OK, `0` err, `176,000` frames/s, `p50=280us`, `p95=440us`, `50/50` `401`, `25/25` `409`
    - Oceania (`omega-exit-au`): `17,600` direct + `1,760` relayed OK, `0` err, `197,752` frames/s, `p50=240us`, `p95=400us`, `50/50` `401`, `25/25` `409`
    - South America (`omega-exit-br`): `17,600` direct + `1,760` relayed OK, `0` err, `164,485` frames/s, `p50=270us`, `p95=420us`, `50/50` `401`, `25/25` `409`
  - **Aggregate:** **`982,556` frames/s**, **`250/250` forged `3xx` stops `401`**, **`125/125` replay `3xx` stops `409`**, **`stops_accepted=0`**, **7/7 bit-identical Goldilocks `fabric_root = 0x2b4895f754b14c55`** (`batches = 1,100`, `frames = 96,800`).

## 3. 3-Platform Offline RFC 8032 Ed25519 Credit Ledger Verification + 1-Bit Tamper Control — **PASS**

- Minted 7 live RFC 8032 Ed25519-signed `OMDN01` receipts directly on the 7 GCP OMNET nodes (`/tmp/om-r9-stage/receipts/omdn01_r9_7region.log`, one per region, `trit=1`, `fabric_root=0x2b4895f754b14c55`).
- Created 1-bit-tampered copy (`/tmp/om-r9-stage/receipts/omdn01_r9_7region_tampered.log`, flipped 1 bit in signature of line 1).
- **MacBook (Apple Silicon `a64macos`, `omega-credit-ledger-macos`):**
  - Clean log: `LEDGER_SUMMARY verified=7 rejected=0` (`rc=0`)
  - 1-bit tampered log: `CREDIT_REJECTED reason=bad_sig_or_format`, `LEDGER_SUMMARY verified=6 rejected=1` (**`MACBOOK_TAMPER_RC=1`**)
- **DGX Spark (`a64linux`, `omega-credit-ledger-a64linux`):**
  - Clean log: `LEDGER_SUMMARY verified=7 rejected=0` (`rc=0`)
  - 1-bit tampered log: `CREDIT_REJECTED reason=bad_sig_or_format`, `LEDGER_SUMMARY verified=6 rejected=1` (**`SPARK_TAMPER_RC=1`**)
- **Raspberry Pi 5 `hub` (`a64linux`, `omega-credit-ledger-a64linux`):**
  - Clean log: `LEDGER_SUMMARY verified=7 rejected=0` (`rc=0`)
  - 1-bit tampered log: `CREDIT_REJECTED reason=bad_sig_or_format`, `LEDGER_SUMMARY verified=6 rejected=1` (**`PI5_TAMPER_RC=1`**)

## 4. Mandatory Full 7/7 Teardown & Health Verification — **PASS**

- `privacyvpn` (`us-central1-c`): `REMAINING=0`, `/tmp/om-r9-mesh` deleted, `avail_mib=488`.
- `headscale-exit-or` (`us-west1-b`): `REMAINING=0`, `net.netfilter.nf_conntrack_max=7680`, `net.core.somaxconn=4096`, `avail_mib=608`, `omega-droid,omega-exit,omega-forge-mirror` = `active,active,active`.
- `omega-exit-ca` (`northamerica-northeast1-a`): `REMAINING=0`, `net.netfilter.nf_conntrack_max=7680`, `net.core.somaxconn=4096`, `avail_mib=603`, `svcs=active,active,active`.
- `omega-exit-eu` (`europe-west4-a`): `REMAINING=0`, `net.netfilter.nf_conntrack_max=7680`, `net.core.somaxconn=4096`, `avail_mib=608`, `svcs=active,active,active`.
- `omega-exit-jp` (`asia-northeast1-a`): `REMAINING=0`, `net.netfilter.nf_conntrack_max=7680`, `net.core.somaxconn=4096`, `avail_mib=615`, `svcs=active,active,active`.
- `omega-exit-au` (`australia-southeast1-a`): `REMAINING=0`, `net.netfilter.nf_conntrack_max=7680`, `net.core.somaxconn=4096`, `avail_mib=607`, `svcs=active,active,active`.
- `omega-exit-br` (`southamerica-east1-a`): `REMAINING=0`, `net.netfilter.nf_conntrack_max=7680`, `net.core.somaxconn=4096`, `avail_mib=616`, `svcs=active,active,active`.
