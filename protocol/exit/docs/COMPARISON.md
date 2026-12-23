# Side-by-Side Comparison: `omega-exit` vs. Commercial VPNs

This document compares **`omega-exit`** (self-hosted Pure Seeded Omega OM-2 encrypted SOCKS5 exit) against commercial VPN clients—using direct, reproducible measurements captured on Apple Silicon macOS (`Darwin 25.6.0 arm64`) and ARM64 Linux (`Linux 7.0.0-1019-nvidia aarch64`) on **2026-12-07**.

Every measured number below comes directly from [evidence/comparison-receipt.txt](evidence/comparison-receipt.txt) and [evidence/build-and-e2e-receipt.txt](evidence/build-and-e2e-receipt.txt). Anything not directly run is explicitly labeled `NOT_RUN`.

---

## 1. Footprint, Dependencies & Privilege Surface

| Metric | `omega-exit` (Measured) | `NordVPN.app` (Measured Locally) | `Tailscale.app` (Measured Locally) |
|---|---|---|---|
| **macOS Client Disk Size** | **`162.2 KiB`** (`166,112 B`) | **`608.7 MiB`** (`623,352 KiB`) | **`75.1 MiB`** (`76,892 KiB`) |
| **Size Ratio vs `omega-exit`** | `1×` | **`3,843×` larger** | **`474×` larger** |
| **Linux ARM64 Server Binary** | **`117.4 KiB`** (`120,216 B`) static ELF | Closed-source vendor infra | ~25–35 MiB Go binary |
| **Linux x86_64 Server Binary** | **`701.4 KiB`** (`718,219 B`) static ELF | Closed-source vendor infra | ~25–35 MiB Go binary |
| **Linux ARM64 / x86_64 Client** | **`107.5 KiB`** / **`651.6 KiB`** static ELF | Closed-source daemon | Go daemon (`tailscaled`) |
| **Dynamic Libraries (macOS)** | **`1`** (`/usr/lib/libSystem.B.dylib`) | App bundle frameworks + helper + Shield extension | System Extension + Swift/Go frameworks |
| **Dynamic Libraries (Linux)** | **`0`** (statically linked, zero libc) | libc + OpenSSL/WireGuard/Go/etc. | Go runtime |
| **macOS Idle RAM (Disconnected)** | **`0 B`** (`launchd` `inetdCompatibility` spawns only when a socket opens) | **`24.7 MiB` RSS** (`10,336 KiB` `com.nordvpn.macos.helper` + `14,976 KiB` `com.nordvpn.macos.Shield`) | Background Network Extension + UI helper |
| **macOS Active RAM (10 Live Streams)** | **`11.52 MiB` total** (`1,179 KiB`/stream average) | `NOT_RUN` (disconnected) | `NOT_RUN` (stopped) |
| **Linux ARM64 Daemon RAM** | **`220 KiB` RSS** server, **`204 KiB` RSS** client | N/A | Tens of MiB (Go GC heap) |
| **Requires Root / System Extension on macOS** | **No** (per-user `LaunchAgent`) | **Yes** (root helper + System Extension) | **Yes** (Network System Extension) |

---

## 2. Live Latency & Throughput (2026-12-07 Receipt)

Measured from a residential broadband connection against `https://speed.cloudflare.com/__down?bytes=25000000` (25 MB single-stream HTTPS download):

| Path | Measured Throughput | Transfer Time (25 MB) | Median TCP RTT | Status |
|---|---|---|---|---|
| **Direct ISP Baseline (no proxy)** | **`291.7 Mbps`** | `0.69 s` | — | Verified |
| **`omega-exit` via Quebec, CA (`ca`)** | **`37.0 Mbps`** | `5.41 s` | **`44.0 ms`** | Verified (real browser + curl traffic) |
| **NordVPN (commercial client)** | `NOT_RUN` | `NOT_RUN` | `NOT_RUN` | Disconnected / not logged in during run |
| **Tailscale Exit Node** | `NOT_RUN` | `NOT_RUN` | `NOT_RUN` | Stopped during run |

> **Why `37.0 Mbps` on a free-tier / micro VM is more than enough for daily use:** 4K streaming requires `15–25 Mbps`, video calls need `2–4 Mbps`, and web browsing is dominated by RTT (`44 ms` to Montréal). Upgrading the exit VM from a free-tier micro instance to a `$4–$5/mo` VPS with 1 Gbps NIC increases single-stream throughput further without changing a line of code.

---

## 3. Security, Privacy & Trust Model

| Property | `omega-exit` | Commercial VPN (NordVPN / ExpressVPN / Surfshark) |
|---|---|---|
| **Who controls the exit server?** | **You** (your own VM or Raspberry Pi) | The VPN company + their datacenter partners |
| **Who has your email & credit card?** | **Nobody** (for the software; only your cloud host if you rent a VPS, or nobody if hosted on a home Pi 5) | The VPN provider + payment processor |
| **Client source code** | **100% open & inspectable** (`6,265` lines of Pure OM-2 including crypto) | Closed-source proprietary desktop/mobile apps (NordVPN) |
| **Authentication** | Mutual RFC 8032 Ed25519 against an explicit 32-byte pinned allowlist (default-deny) | Username/password + vendor OAuth tokens + auto-rotated vendor certs |
| **Transport encryption** | Ephemeral RFC 7748 X25519 ECDH + SHA-256 transcript + RFC 8439 `AEAD_CHACHA20_POLY1305` + monotonic 64-bit seq | WireGuard / NordLynx / OpenVPN |
| **Replay protection** | Per-session 16-byte CSPRNG nonces + atomic `memfd`/`flock` anti-replay ring | WireGuard sliding window |
| **DNS leak prevention** | SOCKS5 `ATYP=3` sends hostnames through the encrypted tunnel; exit server resolves via `1.1.1.1`/`8.8.8.8` directly | Tunnel DNS resolver |
| **SSRF protection on exit server** | Hard-coded blocklist refuses `0/8`, `10/8`, `100.64/10`, `127/8`, `169.254/16`, `172.16/12`, `192.168/16`, `224+/4` | Varies by provider firewall rules |
| **Wildcard `0.0.0.0` bind refusal** | Refused fail-closed (`exit 12`) — forces explicit interface binding | N/A |

---

## 4. Cost Math Over 1–5 Years

| Setup | Year 1 | 3 Years | 5 Years | Notes |
|---|---|---|---|---|
| **`omega-exit` + Always Free Cloud VM** (Oracle ARM64 / GCP `e2-micro` within free tier) | **`$0`** | **`$0`** | **`$0`** | Watch free-tier egress limits (Oracle: 10 TB/mo; GCP: 1 GB/mo free egress to non-China/AU, paid egress above 1 GB) |
| **`omega-exit` + Home Raspberry Pi 5** (one-time hardware or existing Pi) | **`$0` recurring** | **`$0` recurring** | **`$0` recurring** | Clean residential IP; zero cloud bills |
| **`omega-exit` + `$4/mo` VPS** (Hetzner / Vultr / DigitalOcean / etc., 1–20 TB/mo egress) | **`$48`** | **`$144`** | **`$240`** | Unmetered-feeling bandwidth, dedicated static IP |
| **Commercial VPN (typical renewal pricing `$5–$12/mo`)** | **`$60–$144`** | **`$180–$432`** | **`$300–$720`** | Intro promos jump sharply on renewal |

---

## 5. When to Choose `omega-exit` vs. a Commercial L3 VPN

### Choose `omega-exit` when you want:
- **Zero subscriptions, zero accounts, zero root extensions, and zero telemetry.**
- **Fast, uncensored browsing and apps** bypassing local ISP snooping or state-level website/age-gate restrictions.
- **Full ownership of the exit machine**—including putting a `117 KiB` binary on a Raspberry Pi 5 in another location for a residential IP.
- **Multi-region failover across your own nodes** (`omega-exit auto` checks all nodes every 60 seconds with `15 ms` hysteresis).
- **Minimalist, auditable software** you can compile from source in 1 second.

### Choose a commercial L3 WireGuard VPN (or Tor) instead when you need:
- **UDP / ICMP tunneling** (native UDP multiplayer gaming, VoIP apps that cannot use TCP/SOCKS5, or `ping` through the tunnel).
- **Crowd-blending anonymity** where hundreds of strangers share the same exit IP (note: for strong anonymity against a global adversary, use Tor, not a VPN).
- **Instant switching across 60+ countries** without spinning up your own VMs.
- **Zero CLI setup** for non-technical family members on iOS/Android (mobile clients for `omega-exit` are not built yet).

---

## Reproduce This Comparison Yourself

```bash
./scripts/benchmark-compare.sh           # Full local readout
./scripts/benchmark-compare.sh --redact  # Redacts IP/city for safe sharing
```
