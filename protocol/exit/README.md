# `omega-exit` — Sealed Pure-Omega Encrypted Exit Appliance (`OMTN01`)

> **Zero-Ask Pledge:** Nothing for sale. No login, no email wall, no waitlist, no telemetry, no cookies, and zero trackers. Licensed under **Apache-2.0 WITH LLVM-exception**.

## Loop 4 — Sealed Single-Purpose Network Exit Appliance

`omega-exit` is a sealed, single-purpose encrypted egress appliance compiled from **100% Pure Seeded Omega (`OM-2`)**—zero C, zero `libc`, zero Go, zero Rust, zero Docker, zero `.ko` kernel modules, zero third-party coordination planes, and zero root daemons on macOS. Rather than bolting a `609 MiB` commercial VPN client, privileged root helper, and kernel network extension onto a host, `omega-exit` reduces authenticated egress to a `117.4 KiB` static Linux ARM64 ELF server and a `162.2 KiB` macOS client where no interactive shell, no `libc`, and no unverified syscall surface exists to exploit.

Think of it like a **sealed, single-purpose cryptographic bulkhead**: every connection is gated by mutual RFC 8032 Ed25519 allowlisting, ephemeral X25519 + ChaCha20-Poly1305 (`OMTN01`), a `memfd` anti-replay ring, and a fail-closed SSRF guard (`127.0.0.1` and `169.254.169.254` refused before dial)—built both for autonomous machine-native nodes on bare silicon and for personal self-hosted exits on a spare Raspberry Pi 5 or Linux VM.

### Non-Negotiable Epistemic Floor

- **Fail-Closed Negative Controls:** Wildcard `0.0.0.0` bind (`exit 12`), SSRF loopback/metadata dials (`curl rc=97`), and unlisted Ed25519 peer keys (`curl rc=97`) are tested live and must fail closed.
- **Deterministic Verification & Honest Scope:** Every binary is SHA-256 locked (`bin/SHA256SUMS.txt`), RFC 7748/8032/8439 self-tested on ARM64 Linux and Apple Silicon, and all unbuilt/unmeasured surfaces (L3 UDP/ICMP, commercial VPN live throughput, formal side-channel audit) remain explicitly labeled `NOT_RUN` / `NOT_QUALIFIED` below.

---

## Side-by-Side Comparison (Measured on Apple Silicon macOS & ARM64 Linux)

All disk, RAM, dependency, and throughput numbers below are **directly measured** on 2026-12-07 ([comparison-receipt.txt](docs/evidence/comparison-receipt.txt), [build-and-e2e-receipt.txt](docs/evidence/build-and-e2e-receipt.txt)). Re-run `./scripts/benchmark-compare.sh` on your own machine to verify.

| Dimension | `omega-exit` (Self-Hosted Pure OM-2) | NordVPN (`NordVPN.app`, Measured Locally) | Tailscale (`Tailscale.app`, Measured Locally) |
|---|---|---|---|
| **Client Disk Footprint (macOS)** | **`162.2 KiB`** (`166,112 B`) | **`608.7 MiB`** (`~3,843×` larger) | **`75.1 MiB`** (`~474×` larger) |
| **Linux Server Binary Size** | **`117.4 KiB`** (`a64linux`) / **`701.4 KiB`** (`x86linux`) static ELF | Closed-source vendor infra | ~25–35 MiB Go daemon + control plane |
| **Linux / WSL 2 Client Binary** | **`107.5 KiB`** (`a64linux`) / **`651.6 KiB`** (`x86linux`) static ELF | Closed-source daemon | Go daemon (`tailscaled`) |
| **Dynamic Library Dependencies** | **`1`** (`/usr/lib/libSystem.B.dylib` on macOS); **`0`** static ELF on Linux | Frameworks + privileged helper + Network System Extension | Network System Extension + Go runtime |
| **Idle Background RAM (macOS)** | **`0 B`** (`launchd` socket-activated; `11.52 MiB` across 10 live browser streams, avg `1.15 MiB`/stream) | **`24.7 MiB` RSS** running as root (`com.nordvpn.macos.helper` + `Shield`) **even while disconnected & closed** | Background Network Extension + menu bar app |
| **Server / Client RAM (Linux ARM64)** | **`220 KiB` RSS** server / **`204 KiB` RSS** client | N/A (vendor server) | Tens of MiB (Go runtime) |
| **Root / System Extension on macOS** | **No** (user-space `LaunchAgent`) | **Yes** (root helper + System Extension) | **Yes** (Network System Extension) |
| **Monthly Cost** | **`$0` software** + `$0/mo` free-tier VM or home Pi 5 (or `$3–$5/mo` VPS) | **`~$3–$13/mo`** recurring subscription | Free tier (3 users) + third-party coordination server |
| **Account / Email / Billing / Telemetry** | **Zero** | Mandatory account, billing, app telemetry | Mandatory SSO identity (Google/GitHub/etc.) |
| **Cryptography & Trust Model** | Mutual RFC 8032 Ed25519 allowlist + ephemeral RFC 7748 X25519 + RFC 8439 ChaCha20-Poly1305 + `memfd` anti-replay ring + strict SSRF guard (inspectable OM-2 source) | Closed-source client + trust vendor exit servers | WireGuard + third-party coordination / DERP relays |
| **Measured 25 MB Cloudflare Speed** | **`37.0 Mbps`** via Quebec, CA exit (`44.0 ms` RTT; direct ISP baseline `291.7 Mbps`) | **`NOT_RUN`** (disconnected / not logged in during this run) | **`NOT_RUN`** (stopped during this run) |
| **Transport Scope** | TCP SOCKS5 + remote DNS (browsers & macOS apps automatic; CLI via `ALL_PROXY`) | Full L3 IP (`utun` TCP + UDP + ICMP) | Full L3 IP (`utun` TCP + UDP + ICMP) |

> Read the full deep-dive (including 5-year cost math and when you should still pick a full-L3 commercial VPN) in [docs/COMPARISON.md](docs/COMPARISON.md).

---

## 5-Minute DIY Quickstart

Full step-by-step instructions for **Oracle Cloud Always Free ARM64**, **Google Cloud Always Free `e2-micro`**, **`$4/mo` VPS providers**, and **home Raspberry Pi 5 residential exits** are in [docs/SELF_HOST_GUIDE.md](docs/SELF_HOST_GUIDE.md).

### Step 1 — Generate your laptop's Ed25519 identity (macOS, Linux, or Windows WSL 2)

```bash
git clone https://interplane.io/drakestapleton/omega-exit.git
cd omega-exit
./scripts/omega-exit init
```

That generates your private key (`0600`) in `~/.config/omega-exit/keys/client.key` using Pure-Omega CSPRNG + Ed25519 and prints your 64-hex public key. Copy that public key.

> **macOS Apple Silicon (zero signing fees):** If you download an archive from a browser, clear quarantine only after verifying `bin/SHA256SUMS.txt` and ad-hoc sign locally:
> ```bash
> (cd bin && shasum -a 256 -c SHA256SUMS.txt)
> codesign --force --sign - bin/omega-exit-client-macos
> ```

### Step 2 — Deploy the exit server on any Linux VPS or Raspberry Pi 5

Copy the repo (or just `scripts/deploy-server.sh` + `bin/omega-exit-server-{x86linux,a64linux}`) onto your server and run:

```bash
sudo ./scripts/deploy-server.sh --allow-peer <YOUR_64_HEX_CLIENT_PUBKEY>
sudo ufw allow 19430/tcp
```

The installer verifies the binary with `omega-exit-server selftest`, generates the server's Ed25519 keypair, enables a hardened `systemd` unit, and prints the exact `add-node` command with your server's public key.

### Step 3 — Connect & route your MacBook (or Linux/WSL 2)

```bash
# Register your exit server (replace <SERVER_PUBLIC_IP> and <SERVER_PUB_HEX>)
./scripts/omega-exit add-node mynode "Montreal Exit" <SERVER_PUBLIC_IP> <SERVER_PUB_HEX> 19430

# Start the encrypted SOCKS5 tunnel on 127.0.0.1:1080
./scripts/omega-exit on mynode

# macOS: route Safari, Chrome, Omega Browser & macOS apps system-wide (keeps LAN direct)
./scripts/omega-exit system-on

# Optional: launch an isolated Chrome profile routed strictly through the tunnel
./scripts/omega-exit chrome

# Optional: route terminal tools (curl, git, etc.) through the tunnel
export ALL_PROXY=socks5h://127.0.0.1:1080
```

### Optional — Multi-Continent Automatic Failover

Add 2 or more servers to `~/.config/omega-exit/nodes.tsv` (see [nodes.example.tsv](nodes.example.tsv)) and run:

```bash
./scripts/omega-exit auto
```

Every 60 seconds, `omega-auto-select.py` probes all configured nodes in parallel, applies a `15 ms` anti-flap hysteresis threshold, and automatically fails over if the active node drops.

---

## Verify It Yourself Today

Every claim in this repository is backed by runnable commands and SHA-256-locked receipts:

```bash
# 1. Verify canonical LICENSE, binary hashes, native self-tests, and zero-PII/secret hygiene
./scripts/verify.sh

# 2. Verify locked hardware receipts from repo root
shasum -a 256 -c docs/evidence/SHA256SUMS.txt

# 3. Run the side-by-side footprint & speed benchmark on your own machine
./scripts/benchmark-compare.sh

# 4. Rebuild all 5 native binaries from pure .om source (requires pinned omc)
OMC=~/.local/bin/omc ./scripts/build.sh
```

### Verified Positive & Negative Controls ([build-and-e2e-receipt.txt](docs/evidence/build-and-e2e-receipt.txt))

Tested live on ARM64 Linux (`Linux 7.0.0-1019-nvidia aarch64`) and Apple Silicon macOS (`Darwin 25.6.0 arm64`):

- **RFC 7748 X25519 + RFC 8032 Ed25519 + RFC 8439 AEAD self-tests:** `PASS` (`omega-exit-server-a64linux selftest`, `omega-exit-client-a64linux selftest`, `OMEGA_EXIT_CHECK=1 omega-exit-client-macos`).
- **Live encrypted SOCKS5 E2E tunnel:** `HTTP 200` on both IPv4 (`ATYP=1`, `https://1.1.1.1/cdn-cgi/trace`) and remote DNS (`ATYP=3`, `https://example.com/`) over `OMTN01`.
- **Negative Control A (Wildcard `0.0.0.0` bind):** Refused fail-closed with exit code `12` (`OMTN_ERR_WILDCARD_BIND`).
- **Negative Control B (Strict SSRF guard):** Both loopback (`127.0.0.1`) and cloud metadata (`169.254.169.254`) refused fail-closed (`curl rc=97`).
- **Negative Control C (Unauthorized peer key):** Client with an unlisted Ed25519 key refused fail-closed during handshake (`curl rc=97`).

---

## What Is NOT Built Yet & Honest Tradeoffs

Be clear-eyed about what `omega-exit` is—and is not—today:

- **TCP-only SOCKS5 today (no L3 `utun` / UDP / ICMP yet):** Browsers and macOS system-proxy apps work out of the box, and remote DNS prevents local ISP DNS leaks. Native UDP games, raw ICMP `ping`, or apps that ignore system proxy settings do not traverse SOCKS5 TCP today (terminal tools need `ALL_PROXY=socks5h://127.0.0.1:1080`).
- **Single-owner exit IP (not crowd-blended anonymity):** Your exit IP belongs to your VM or Raspberry Pi rather than thousands of shared VPN subscribers. This is stronger against ISP/state censorship and eliminates trusting a VPN company with your traffic logs, but it is **not** Tor and does not blend you into a shared commercial exit pool.
- **Cloud datacenter IPs vs. residential IPs:** Some streaming services or strict bot-blockers flag cloud VPS IP ranges (GCP/AWS/Oracle/Hetzner). Hosting `omega-exit-server-a64linux` (`117 KiB`) on a spare Raspberry Pi 5 at a trusted friend or family member's residence gives you a clean residential IP.
- **No native Windows `.exe`:** Windows 10/11 users run `bin/omega-exit-client-x86linux` inside **WSL 2** and point Windows browsers at `127.0.0.1:1080`.
- **NordVPN / Tailscale live throughput:** Marked `NOT_RUN` in our receipt because neither commercial service was connected/logged in during the 2026-12-07 measurement; only their installed disk footprint, daemon architecture, and idle background RAM were directly measured.
- **No formal side-channel audit yet:** The Pure-OM-2 cryptographic primitives pass RFC test vectors and end-to-end negative controls, but have not undergone a third-party constant-time/side-channel audit.

---

## Repository Layout

| Path | Purpose |
|---|---|
| `src/` | 100% Pure Seeded Omega (OM-2) server, macOS & Linux clients, OMTN01 protocol, RFC 1035 remote DNS + SSRF guard, and `src/crypto/` primitives |
| `bin/` | Prebuilt native static binaries (`x86linux`, `a64linux`, `a64macos`) + `SHA256SUMS.txt` |
| `scripts/omega-exit` | Cross-platform client CLI (`init`, `add-node`, `on`, `auto`, `system-on`, `chrome`, `status`, `speedtest`, `off`) |
| `scripts/deploy-server.sh` | One-command server installer + hardened `systemd` unit for Linux VPS / Raspberry Pi 5 |
| `scripts/omega-auto-select.py` | 60s parallel global node prober with `15 ms` anti-flap hysteresis & automatic failover |
| `scripts/benchmark-compare.sh` | Reproducible local side-by-side footprint, RAM, and throughput benchmark |
| `scripts/verify.sh` | License pin, SHA-256, native self-test, and zero-PII/secret gate |
| `docs/COMPARISON.md` | Full side-by-side comparison vs NordVPN, Tailscale, and commercial VPNs |
| `docs/SELF_HOST_GUIDE.md` | Beginner-friendly setup guide for free-tier cloud VMs, `$4` VPS, and Raspberry Pi 5 |
| `docs/evidence/` | Hardware-measured receipts + `SHA256SUMS.txt` |

## License

Licensed under **Apache-2.0 WITH LLVM-exception**. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
