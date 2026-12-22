<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/substrate/m3_translation_val/`: Per-Binary Translation Validation, `HUSKBD1` Ed25519 Sealing & Live `execpure`

## What This Unlocks

Even when bootstrap seeds are clean across multiple ISAs, a compromised compiler backend or post-build patch could alter an individual workload binary while leaving the compiler hash unchanged. Milestone 3 closes that gap per binary: it seals every audited AArch64 ELF as an immutable **`0500 RX`** executable bound to a **320-byte `HUSKBD1` Ed25519 capsule** (`om-huskd` wire layout), confines execution inside **live Linux `execpure`** (Landlock ABI-3, 5-syscall seccomp-BPF, `RLIMIT_NPROC=0`), rejects dormant-trigger mutants by boundary semantic equivalence, and backs the four-gate admission rule with a **zero-axiom Evidentia `OMEV02` proof** (`axiom_mask=0`).

| Artifact | Role | Key Measurement | Scope |
| :--- | :--- | :--- | :--- |
| `tv_soundness.evp` / `.omev2` | Zero-axiom `OMEV02` proof over all 16 `(semMatch, sigValid, execpureOk, wxClean)` combinations | `decls=20`, `axiom_mask=0`, `root=579a67a7...b91b9` | `HOST_VERIFIED` (`a64macos` & `a64linux` byte-identical) |
| `tv_seal.om` | Pure-OM-2 `audit-elf`, `0500 RX` atomic sealer, `320 B` `HUSKBD1` Ed25519 binder (`--rwx` refused) | `44,472 B` static ELF, 2x identical | `HOST_VERIFIED` (`a64linux`) |
| `clamp_add.om` | Reference pure-arithmetic workload (`min(a+b, 255)`, syscalls `{63, 64, 93}`) | `564 B`, sealed `0500 RX` | `HOST_VERIFIED` (`a64linux` + live `execpure`) |
| `ep_run.om` | Minimal pure-OM-2 `execpure` confinement launcher | Fail-closed (`bad_open` blocked `rc=9`) | `HOST_VERIFIED` (`a64linux`) |
| `gate_m3_tv.om` | Master supervisor (2x builds, 6 checks, 6 NCs, `OMEV02`, `OM4D02`) | `checks=6 neg_controls=6`, `wrong` caught `rc=35` | `HOST_VERIFIED` (`a64linux`) |

## Reproduce

```sh
# 1. Static hazard scan (all CLEAN, rc=0)
~/.local/bin/omega-inspector scan --strict --json seed/substrate/m3_translation_val/tv_seal.om
~/.local/bin/omega-inspector scan --strict --json seed/substrate/m3_translation_val/clamp_add.om
~/.local/bin/omega-inspector scan --strict --json seed/substrate/m3_translation_val/ep_run.om
~/.local/bin/omega-inspector scan --strict --json seed/substrate/m3_translation_val/gate_m3_tv.om

# 2. Independent OMEV02 kernel v2 replay (zero axioms)
~/.local/bin/evidentia_kernel_v2 --verify-v2 seed/substrate/m3_translation_val/tv_soundness.omev2 \
  --no-axioms --require-root 579a67a7fe21c7ec343bf36ff08a2c64124448cc0d382c601bf66667e48b91b9

# 3. Master M3 gate on DGX Spark (live Linux AArch64 execpure + HUSKBD1 + OM4D02)
seed/out/omc < seed/substrate/m3_translation_val/gate_m3_tv.om > /tmp/gate_m3_tv
chmod +x /tmp/gate_m3_tv
/tmp/gate_m3_tv seed/out/omc . /tmp/m3_scr ~/.local/bin/evidentia_kernel_v2 ~/workspace/omega-mind4d/build/om4d
```

Public repository links:
- https://interplane.io/drakestapleton/omega-mv
- https://github.com/drakestapleton/omega-mv
