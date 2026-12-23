# Self-Hosting Guide: Build Your Own Sovereign VPN in 5 Minutes

This guide walks you step by step from zero to your own encrypted, multi-region personal VPN using `omega-exit`.

---

## Step 1: Pick Where Your Exit Server Will Live

You only need **one Linux machine** with a public IPv4 address (or a home router that forwards one TCP port). Because `omega-exit-server` is a `117 KiB` (ARM64) or `701 KiB` (x86_64) static binary that uses **`~220 KiB` of RAM**, literally the smallest VM or single-board computer works:

| Option | Monthly Cost | Bandwidth | IP Type | Best For |
|---|---|---|---|---|
| **Oracle Cloud Always Free ARM64 (`VM.Standard.A1.Flex`)** | **`$0/mo`** | **10 TB/mo** outbound | Datacenter | Best free high-bandwidth choice (`omega-exit-server-a64linux`) |
| **Hetzner / Vultr / DigitalOcean / Linode** | **`$3.50–$5/mo`** | **1–20 TB/mo** | Datacenter | Fastest setup, EU/US/CA/JP/AU locations (`x86linux` or `a64linux`) |
| **Google Cloud Always Free `e2-micro`** (`us-west1`, `us-central1`, `us-east1`) | **`$0/mo`** base | 1 GB/mo free egress (metered above) | Datacenter | Light browsing & low-latency testing; watch egress billing |
| **Raspberry Pi 5 (or Pi 4) at a trusted friend/family home** | **`$0/mo`** | Home broadband | **Residential** | Zero datacenter-IP blocks on streaming or strict sites (`a64linux`) |

> **Tip on picking a region:** Pick a city/country close to you (for `30–60 ms` latency) that does not impose your local ISP or state-level censorship rules.

---

## Step 2: Generate Your Laptop's Keypair

On your **MacBook (Apple Silicon)**, **Linux laptop**, or **Windows 10/11 (WSL 2)**:

```bash
git clone https://interplane.io/drakestapleton/omega-exit.git
cd omega-exit

# Verify binary integrity before running anything
./scripts/verify.sh

# Generate your local Ed25519 keypair in ~/.config/omega-exit/keys/
./scripts/omega-exit init
```

You will see a 64-character hex public key printed at the end, e.g.:
```
a1b2c3... (64 hex chars)
```
Your **private key** (`~/.config/omega-exit/keys/client.key`, permissions `0600`) **never leaves your laptop**. You only ever copy the **public key** to your exit server.

---

## Step 3: Install `omega-exit-server` on Your Linux Server

Copy the repo (or just `scripts/deploy-server.sh` and the matching `bin/omega-exit-server-*` binary) onto your Linux server:

```bash
# Example from your laptop:
scp -r scripts/deploy-server.sh bin/omega-exit-server-x86linux bin/omega-exit-server-a64linux user@YOUR_SERVER_IP:/tmp/omega-exit-install/
```

Then SSH into your server and run the turnkey installer:

```bash
ssh user@YOUR_SERVER_IP
cd /tmp/omega-exit-install
sudo ./deploy-server.sh --allow-peer <YOUR_64_HEX_CLIENT_PUBKEY> --port 19430
```

What `deploy-server.sh` does automatically:
1. Installs the right static ELF (`x86_64` or `aarch64`) to `/usr/local/bin/omega-exit-server`.
2. Runs `/usr/local/bin/omega-exit-server selftest` (RFC 7748 X25519 + strict SSRF private-IP blocklist).
3. Generates `/etc/omega-exit/server.key` (`0600`) and `/etc/omega-exit/server.pub`.
4. Adds your client's public key to `/etc/omega-exit/peers.pub` (default-deny allowlist—nobody else can connect).
5. Binds explicitly to the server's interface IP (never `0.0.0.0`) under a hardened `systemd` service (`NoNewPrivileges=true`, `ProtectSystem=strict`, `ProtectHome=true`, `PrivateTmp=true`).
6. Prints the server's 64-hex public key and exact `add-node` command for your laptop.

### Open One Firewall Port (TCP `19430`)
- **Ubuntu/Debian (`ufw`):** `sudo ufw allow 19430/tcp`
- **Cloud firewall (Oracle / GCP / AWS / Hetzner):** Allow inbound **TCP port `19430`** from `0.0.0.0/0` (or restrict to your IP range if static).
- **Home Raspberry Pi 5:** Forward external TCP `19430` on your router to the Pi's LAN IP port `19430`.

---

## Step 4: Connect Your Laptop

Back on your laptop:

```bash
# 1. Register your server (using the public IP & server pubkey printed in Step 3)
./scripts/omega-exit add-node ca "Montreal Exit" <SERVER_PUBLIC_IP> <SERVER_PUB_HEX> 19430

# 2. Start the encrypted SOCKS5 tunnel on 127.0.0.1:1080
./scripts/omega-exit on ca
```

You should see your exit city/region/country printed via `ipinfo.io`!

### Route Everything on macOS (System-Wide)

```bash
# Turn ON macOS Wi-Fi system SOCKS5 proxy (keeps local LAN 192.168.1.0/24 direct)
./scripts/omega-exit system-on

# Turn OFF macOS Wi-Fi system SOCKS5 proxy anytime
./scripts/omega-exit system-off
```

- Safari, Chrome, Omega Browser, Arc, and standard macOS apps now automatically exit through your server—with **remote DNS** (zero local ISP DNS leak).
- On macOS, `omega-exit` uses `launchd` `inetdCompatibility` socket activation, so it consumes **`0 B` of RAM when idle** and requires **zero root privileges**.
- Want an isolated browser profile without touching system settings? Run `./scripts/omega-exit chrome`.

### Route on Linux & Windows (WSL 2)

1. Run `./scripts/omega-exit on ca` inside Linux or WSL 2 (listens on `127.0.0.1:1080`).
2. **Terminal tools:** `export ALL_PROXY=socks5h://127.0.0.1:1080`
3. **Firefox:** Settings → Network Settings → Manual proxy configuration → SOCKS Host `127.0.0.1`, Port `1080`, select **SOCKS v5**, check **"Proxy DNS when using SOCKS v5"**.
4. **Chrome / Edge (Linux or Windows pointing at WSL 2 `localhost:1080`):**
   ```bash
   google-chrome --proxy-server="socks5://127.0.0.1:1080" \
     --host-resolver-rules="MAP * ~NOTFOUND , EXCLUDE 127.0.0.1" \
     --disable-quic
   ```

---

## Step 5 (Optional): Multi-Region Automatic Failover

If you deploy exit servers in 2 or more regions (for example Canada + Netherlands + Oregon):

```bash
./scripts/omega-exit add-node ca "Montreal, Canada"     <CA_IP> <CA_PUB> 19430
./scripts/omega-exit add-node eu "Amsterdam, Europe"    <EU_IP> <EU_PUB> 19430
./scripts/omega-exit add-node or "Oregon, USA"          <OR_IP> <OR_PUB> 19430

# Benchmark all nodes side-by-side
./scripts/omega-exit probe

# Enable 60-second auto-router (15 ms hysteresis + automatic failover)
./scripts/omega-exit auto
```

To pin a specific country manually at any time (for example Netherlands):
```bash
./scripts/omega-exit on eu
```

---

## Step 6: Adding a Second Device or Rotating Keys

- **Add a second laptop:** Run `./scripts/omega-exit init` on the second laptop, append its 64-hex `.pub` key on a new line in `/etc/omega-exit/peers.pub` on the server (up to 32 allowed peers), and restart `sudo systemctl restart omega-exit-server`.
- **Revoke a lost device:** Delete its line from `/etc/omega-exit/peers.pub` and run `sudo systemctl restart omega-exit-server`. It is immediately rejected at the Ed25519 handshake.
- **Stop everything on your laptop:** `./scripts/omega-exit off` stops the tunnel, disables the auto-router, and switches off the macOS Wi-Fi system proxy.
