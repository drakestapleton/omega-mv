<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Online Compiler (`om-playground`)

Pure seeded-Omega (`om2`) 4-worker HTTP server, Live Head-to-Head Arena, and IDE Workbench that compiles user-submitted `.om` programs with pinned `omc` (`aarch64` or `target x86linux`), disassembles and maps the resulting static ELF64 binary, and runs AArch64 binaries inside Omega's `execpure` kernel sandbox.

## Architecture

- **Bounded 4-worker pure-OM-2 server:** Binds `127.0.0.1:<port>` (`PG_WORKERS=4`, `SO_REUSEADDR`, `listen(128)`) with a `250 ms` `getppid` worker watchdog, `waitpid` master respawn, `PG_MAX_REQ=81920` (`32 KiB` source / `16 KiB` stdin), and `getpid`-namespaced `/tmp/omplay-<pid>-<seq>.{om,bin,in}` files. Standalone Pure Omega, `gcc`, Python, or Rust in first-party backend code.
- **Dual JS + No-JS Parity (`HP_PLAYGROUND` CSP):**
  - Served behind `omega-edge` (`HP_PLAYGROUND`) with `Content-Security-Policy: default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data:; connect-src 'self'; object-src 'none'; base-uri 'none'; form-action 'self'; frame-ancestors 'none'` and `65536 B` proxy body limit.
  - **1 tiny self-hosted vanilla script (`/omega/compile/play.js`, `<= 12,288 B`):** Zero external dependencies, CDNs, or inline scripts. Progressively enhances `<form method="POST">` with `fetch('/omega/compile/api')`, 1-click preset loading (`?preset=<slug>&format=json`), accessible Systems Inspector tabs (`button[role="tab"]`, `hidden="until-found"`, `beforematch`, arrow keys), `#s=<base64url>` client-side fragment URL sharing, Blob ELF downloads, and `--copy` clipboard buttons.
  - **Full No-JS `<form method="POST">` fallback:** Complete SSR compile, run, stdin, `aarch64`/`x86linux` target radio switcher, ELF download (`formaction="/omega/compile/download"`), CSS-only radio tabs in the Systems Inspector, and server-rendered canonical shareable links work with JavaScript disabled.
- **Systems Engine (Pure OM-2):**
  - **AArch64 & x86-64 Disassemblers:** Native instruction decoding for both default AArch64 static ELFs and `target x86linux` (`x86-64`, `e_machine=62`) static ELFs, with `text` data carveouts.
  - **ELF64 Parser & SHA-256:** Parses `Elf64_Ehdr` / `Elf64_Phdr` segments for the ELF64 byte map and computes FIPS 180-4 SHA-256 digests in pure OM-2.
  - **Decoded Diagnostics:** Maps `omc` compiler errors `1..30` and runtime traps `1..14` (`exit 101..114`) with cause and fix hints plus a full reference tab.
- **8 `'Prove It / Break It'` Presets:** `212b` (default `'standalone Pure Omega Static ELF'`, auto-executed on `GET /omega/compile/`), `bufovf`, `sigovf`, `infloop`, `om2guard`, `zerocopy`, `stdin` (`16 KiB` fd `0` input pipe), and `sandbox`.
- **Head-to-Head AArch64 Linux Baselines:** Collapsible `<details class="proof-drawer">` comparing live Omega (`om2`) metrics against pinned AArch64 Linux baselines for C (`gcc 13.3.0 -O2 -static` and dynamic `gcc -O2`), Rust (`rustc 1.98.1 -O` unstripped & stripped), Go (`go1.24.3 GOOS=linux GOARCH=arm64 -trimpath -ldflags="-s -w"` measured on Pi 5 `hub`), and Python (`3.14.4` Pi 5 / `3.12.3` Spark).
- **Compile & Run Sandboxes:** `omc` runs in a forked child with `RLIMIT_CPU=3s`, `RLIMIT_FSIZE=4 MiB`, `RLIMIT_AS=256 MiB`, and a 4-second wall-clock deadline. User AArch64 binaries execute under `execpure` (Landlock ABI-3 on the binary inode only, `PR_SET_NO_NEW_PRIVS`, seccomp-BPF allowlisting `read(0)`, `write(1)`, `write(2)`, `exit`, `exit_group`, `execveat`, 7 `prlimit64` ceilings, 2-second timeout, `16 KiB` stdout / `8 KiB` stderr caps).

## Endpoints

- `GET /omega/compile/` & `GET /omega/compile/?preset=<slug>`: SSR workbench with preset auto-compiled/executed on load
- `GET /omega/compile/?preset=<slug>&format=json`: Preset source/stdin JSON (`{"preset","code","stdin"}`) without running `omc`
- `POST /omega/compile/`: No-JS SSR compile/run (`code`, `stdin`, `target`, `mode`, `preset`)
- `POST /omega/compile/api`: JSON API (`application/x-www-form-urlencoded` or `application/json`)
- `POST /omega/compile/download`: Static ELF binary download (`application/octet-stream`)
- `GET /omega/compile/play.css`, `GET /omega/compile/play.js`, `GET /omega/compile/health`

## Build and Run (64-bit Arm Linux)

```sh
/usr/local/lib/omega/omc < apps/omega-playground/main.om > om-playground-pi
chmod +x om-playground-pi
./om-playground-pi /usr/local/lib/omega/omc 18490
```

`[omc_path]` defaults to `/home/drakestapleton/canon/omega-mv/seed/out/omc` and `[port]` defaults to `18490` (`1024..65535`).
