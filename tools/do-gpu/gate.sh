#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Full Milestone 1 verification gate for tools/do-gpu/:
#   1. Reproducible double-build & static ELF check (build.sh)
#   2. Strict omega-inspector hazard scan across all tools/do-gpu/*.om
#   3. Pure-OM offline negative controls (build/do-gpu-gate, 13 cases / 9 controls)
#   4. Loopback TLS 1.3 mock DO API tests (happy path, remote-fail destroys, TTL destroys, 0 token leak)
#   5. Live read-only DigitalOcean API check (build/omega-do-gpu list == count=0, doctl == 0 droplets)
set -eu

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/../.." && pwd)
cd "$ROOT"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/do-gpu-gate.XXXXXX")
SRV_PID=""
cleanup() {
  if [ -n "$SRV_PID" ]; then
    kill "$SRV_PID" 2>/dev/null || true
    wait "$SRV_PID" 2>/dev/null || true
  fi
  rm -rf "$TMP"
}
trap cleanup EXIT INT TERM

echo "=== Stage 1: Reproducible build & static ELF check ==="
timeout 120s sh "$HERE/build.sh"

echo "=== Stage 2: omega-inspector --strict scan ==="
for f in "$HERE"/*.om; do
  timeout 30s "$HOME/.local/bin/omega-inspector" scan --strict "$f"
done

echo "=== Stage 3: Pure-OM offline negative controls ==="
mkdir -p "$TMP/offline"
timeout 60s "$ROOT/build/do-gpu-gate" "$ROOT/build/omega-do-gpu" "$TMP/offline"

echo "=== Stage 4: Loopback TLS 1.3 mock DO API integration ==="
mkdir -p "$TMP/tls" "$TMP/work"
# Generate ephemeral ECDSA P-256 CA + leaf cert (DNS:mock-do.local) strictly for loopback test oracle
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 1 \
  -keyout "$TMP/tls/ca.key" -out "$TMP/tls/ca.crt" \
  -subj "/CN=omega-mock-ca" \
  -addext "basicConstraints=critical,CA:TRUE" \
  -addext "keyUsage=critical,keyCertSign,cRLSign" >/dev/null 2>&1

openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
  -keyout "$TMP/tls/srv.key" -out "$TMP/tls/srv.csr" \
  -subj "/CN=mock-do.local" >/dev/null 2>&1

cat > "$TMP/tls/ext.cnf" <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=serverAuth
subjectAltName=DNS:mock-do.local
EOF

openssl x509 -req -in "$TMP/tls/srv.csr" -CA "$TMP/tls/ca.crt" -CAkey "$TMP/tls/ca.key" \
  -CAcreateserial -out "$TMP/tls/srv.crt" -days 1 -extfile "$TMP/tls/ext.cnf" >/dev/null 2>&1

TEST_TOK="dop_v1_test_synthetic_secret_0000000000000000"
printf 'access-token: %s\n' "$TEST_TOK" > "$TMP/tok600.yaml"
chmod 600 "$TMP/tok600.yaml"

: > "$TMP/dummy_bundle.tar.gz"
cat > "$TMP/mock_ok.sh" <<'EOF'
#!/bin/sh
exit 0
EOF
cat > "$TMP/mock_fail42.sh" <<'EOF'
#!/bin/sh
exit 42
EOF
cat > "$TMP/mock_sleep10.sh" <<'EOF'
#!/bin/sh
sleep 10
exit 0
EOF
chmod +x "$TMP/mock_ok.sh" "$TMP/mock_fail42.sh" "$TMP/mock_sleep10.sh"

# Ephemeral loopback TLS 1.3 mock DO API server (test oracle only)
cat > "$TMP/mock_do_srv.py" <<'EOF'
import json, ssl, sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs

CERT, KEY, PORT_FILE, REQ_LOG, EXP_TOK = sys.argv[1:6]
STATE = {
    "next_id": 9000,
    "droplets": {},
    "valid_toks": {EXP_TOK},
    "oauth_rtok": "dor_v1_test_refresh_00000000000000000001",
    "oauth_cid": "cid_test_00000000000000000000000000000001",
    "oauth_gen": 0,
    "expire_on_delete_did": None,
}

class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, fmt, *args):
        pass
    def _auth_ok(self):
        auth = self.headers.get("Authorization", "")
        if not auth.startswith("Bearer "):
            return False
        return auth[7:] in STATE["valid_toks"]
    def _send(self, code, obj=None):
        body = b"" if obj is None else json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Connection", "close")
        self.end_headers()
        if body:
            self.wfile.write(body)
    def do_GET(self):
        with open(REQ_LOG, "a") as f:
            f.write(f"GET {self.path}\n")
        if not self._auth_ok():
            return self._send(401, {"id": "unauthorized"})
        if self.path.startswith("/v2/droplets/"):
            did = self.path.split("/")[-1].split("?")[0]
            if did not in STATE["droplets"]:
                return self._send(404, {"id": "not_found"})
            return self._send(200, {"droplet": STATE["droplets"][did]})
        if self.path.startswith("/v2/droplets"):
            return self._send(200, {"droplets": list(STATE["droplets"].values())})
        self._send(404, {"id": "not_found"})
    def do_POST(self):
        n = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(n) if n > 0 else b""
        with open(REQ_LOG, "a") as f:
            f.write(f"POST {self.path}\n")
        if self.path == "/v1/oauth/token":
            qs = parse_qs(raw.decode("utf-8", "replace"))
            if (
                qs.get("grant_type") == ["refresh_token"]
                and qs.get("refresh_token") == [STATE["oauth_rtok"]]
                and qs.get("client_id") == [STATE["oauth_cid"]]
            ):
                STATE["oauth_gen"] += 1
                g = STATE["oauth_gen"]
                new_at = f"dop_v1_test_refreshed_{g:02d}_0000000000000000"
                new_rt = f"dor_v1_test_refresh_{g:02d}_000000000000000001"
                STATE["valid_toks"].add(new_at)
                STATE["oauth_rtok"] = new_rt
                return self._send(200, {"access_token": new_at, "refresh_token": new_rt, "token_type": "bearer"})
            return self._send(400, {"error": "invalid_grant"})
        if not self._auth_ok():
            return self._send(401, {"id": "unauthorized"})
        if self.path == "/v2/droplets":
            data = json.loads(raw.decode())
            STATE["next_id"] += 1
            did = str(STATE["next_id"])
            STATE["droplets"][did] = {
                "id": int(did),
                "name": data.get("name", "omega"),
                "status": "active",
                "tags": data.get("tags", []),
                "networks": {"v4": [{"ip_address": "127.0.0.1", "type": "public"}]},
            }
            if data.get("image") == "expire-before-delete":
                STATE["expire_on_delete_did"] = did
            return self._send(202, {"droplet": STATE["droplets"][did]})
        self._send(404, {"id": "not_found"})
    def do_DELETE(self):
        with open(REQ_LOG, "a") as f:
            f.write(f"DELETE {self.path}\n")
        if self.path.startswith("/v2/droplets/"):
            did = self.path.split("/")[-1].split("?")[0]
            if STATE["expire_on_delete_did"] == did:
                STATE["expire_on_delete_did"] = None
                auth = self.headers.get("Authorization", "")
                if auth.startswith("Bearer "):
                    STATE["valid_toks"].discard(auth[7:])
                return self._send(401, {"id": "unauthorized"})
        if not self._auth_ok():
            return self._send(401, {"id": "unauthorized"})
        if self.path.startswith("/v2/droplets/"):
            did = self.path.split("/")[-1].split("?")[0]
            if did in STATE["droplets"]:
                del STATE["droplets"][did]
                return self._send(204, None)
            return self._send(404, {"id": "not_found"})
        self._send(404, {"id": "not_found"})

srv = HTTPServer(("127.0.0.1", 0), Handler)
ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
ctx.minimum_version = ssl.TLSVersion.TLSv1_3
ctx.maximum_version = ssl.TLSVersion.TLSv1_3
ctx.set_alpn_protocols(["http/1.1"])
ctx.load_cert_chain(certfile=CERT, keyfile=KEY)
srv.socket = ctx.wrap_socket(srv.socket, server_side=True)
with open(PORT_FILE, "w") as f:
    f.write(str(srv.server_port))
srv.serve_forever()
EOF

REQ_LOG="$TMP/mock_reqs.log"
: > "$REQ_LOG"
python3 "$TMP/mock_do_srv.py" "$TMP/tls/srv.crt" "$TMP/tls/srv.key" "$TMP/srv.port" "$REQ_LOG" "$TEST_TOK" &
SRV_PID=$!

for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
  if [ -s "$TMP/srv.port" ]; then break; fi
  sleep 0.1
done
PORT=$(cat "$TMP/srv.port")

LEDGER="$TMP/spend.tsv"
: > "$LEDGER"

# Case A: Happy path
timeout 30s "$ROOT/build/omega-do-gpu" run \
  --host mock-do.local --connect 127.0.0.1 --port "$PORT" --ca "$TMP/tls/ca.crt" \
  --token-file "$TMP/tok600.yaml" --ledger "$LEDGER" \
  --slug gpu-mi300x1-192gb --region atl1 --image gpu-amd-base --ssh-key 61515889 \
  --ttl 30 --max-cents 5000 --bundle "$TMP/dummy_bundle.tar.gz" \
  --remote-cmd ok --out "$TMP/resA.tar.gz" --mock-exec "$TMP/mock_ok.sh" \
  > "$TMP/caseA.stdout" 2> "$TMP/caseA.stderr"
grep -q "RUN_DONE droplet=9001 remote_rc=0 destroyed=1" "$TMP/caseA.stdout"
grep -q "DELETE /v2/droplets/9001" "$REQ_LOG"
echo "PASS loopback_happy_path droplet=9001"

# Case B: Failure-still-destroys negative control (remote exits 42)
set +e
timeout 30s "$ROOT/build/omega-do-gpu" run \
  --host mock-do.local --connect 127.0.0.1 --port "$PORT" --ca "$TMP/tls/ca.crt" \
  --token-file "$TMP/tok600.yaml" --ledger "$LEDGER" \
  --slug gpu-mi300x1-192gb --region atl1 --image gpu-amd-base --ssh-key 61515889 \
  --ttl 30 --max-cents 5000 --bundle "$TMP/dummy_bundle.tar.gz" \
  --remote-cmd fail --out "$TMP/resB.tar.gz" --mock-exec "$TMP/mock_fail42.sh" \
  > "$TMP/caseB.stdout" 2> "$TMP/caseB.stderr"
rcB=$?
set -e
[ "$rcB" -eq 42 ]
grep -q "RUN_DONE droplet=9002 remote_rc=42 destroyed=1" "$TMP/caseB.stdout"
grep -q "DELETE /v2/droplets/9002" "$REQ_LOG"
echo "PASS loopback_fail42_destroys droplet=9002 rc=42"

# Case C: TTL-expiry-destroys negative control (ttl=2s vs sleep 10s)
set +e
timeout 30s "$ROOT/build/omega-do-gpu" run \
  --host mock-do.local --connect 127.0.0.1 --port "$PORT" --ca "$TMP/tls/ca.crt" \
  --token-file "$TMP/tok600.yaml" --ledger "$LEDGER" \
  --slug gpu-mi300x1-192gb --region atl1 --image gpu-amd-base --ssh-key 61515889 \
  --ttl 2 --max-cents 5000 --bundle "$TMP/dummy_bundle.tar.gz" \
  --remote-cmd sleep --out "$TMP/resC.tar.gz" --mock-exec "$TMP/mock_sleep10.sh" \
  > "$TMP/caseC.stdout" 2> "$TMP/caseC.stderr"
rcC=$?
set -e
[ "$rcC" -ne 0 ]
grep -q "DELETE /v2/droplets/9003" "$REQ_LOG"
# Verify 0 active droplets remain on the mock server
timeout 15s "$ROOT/build/omega-do-gpu" list \
  --host mock-do.local --connect 127.0.0.1 --port "$PORT" --ca "$TMP/tls/ca.crt" \
  --token-file "$TMP/tok600.yaml" > "$TMP/mock_list.stdout"
grep -q "^DROPLETS count=0$" "$TMP/mock_list.stdout"
echo "PASS loopback_ttl2_destroys droplet=9003 rc=$rcC remaining=0"

# Case D: OAuth2 expired-token 401 -> refresh -> retry + atomic 0600 persist
OLD_AT="dop_v1_test_expired_0000000000000000000"
OLD_RT="dor_v1_test_refresh_00000000000000000001"
CID="cid_test_00000000000000000000000000000001"
cat > "$TMP/tok_oauth.yaml" <<EOF
access-token: $OLD_AT
context: default
oauth-tokens:
  default:
    client-id: $CID
    refresh-token: $OLD_RT
EOF
chmod 600 "$TMP/tok_oauth.yaml"

timeout 30s "$ROOT/build/omega-do-gpu" list \
  --host mock-do.local --connect 127.0.0.1 --port "$PORT" --ca "$TMP/tls/ca.crt" \
  --token-file "$TMP/tok_oauth.yaml" > "$TMP/caseD_list.stdout" 2> "$TMP/caseD_list.stderr"
grep -q "^DROPLETS count=0$" "$TMP/caseD_list.stdout"
grep -q "POST /v1/oauth/token" "$REQ_LOG"
grep -q "access-token: dop_v1_test_refreshed_01_0000000000000000" "$TMP/tok_oauth.yaml"
grep -q "    refresh-token: dor_v1_test_refresh_01_000000000000000001" "$TMP/tok_oauth.yaml"
[ "$(stat -c '%a' "$TMP/tok_oauth.yaml")" = "600" ]
echo "PASS oauth2_refresh_on_401_list persisted=0600"

# Case E: Mid-run token expiration right before DELETE still refreshes and destroys droplet
timeout 30s "$ROOT/build/omega-do-gpu" run \
  --host mock-do.local --connect 127.0.0.1 --port "$PORT" --ca "$TMP/tls/ca.crt" \
  --token-file "$TMP/tok_oauth.yaml" --ledger "$LEDGER" \
  --slug gpu-mi300x1-192gb --region atl1 --image expire-before-delete --ssh-key 61515889 \
  --ttl 30 --max-cents 5000 --bundle "$TMP/dummy_bundle.tar.gz" \
  --remote-cmd ok --out "$TMP/resE.tar.gz" --mock-exec "$TMP/mock_ok.sh" \
  > "$TMP/caseE.stdout" 2> "$TMP/caseE.stderr"
grep -q "RUN_DONE droplet=9004 remote_rc=0 destroyed=1" "$TMP/caseE.stdout"
grep -q "access-token: dop_v1_test_refreshed_02_0000000000000000" "$TMP/tok_oauth.yaml"
grep -q "    refresh-token: dor_v1_test_refresh_02_000000000000000001" "$TMP/tok_oauth.yaml"
[ "$(stat -c '%a' "$TMP/tok_oauth.yaml")" = "600" ]
echo "PASS oauth2_refresh_on_401_delete droplet=9004 destroyed=1"

# Case F: Banner-safe SSH streaming upload/run/download + missing-results negative control
mkdir -p "$TMP/remroot" "$TMP/bsrc"
cat > "$TMP/bsrc/run.sh" <<'EOF'
#!/bin/sh
set -eu
mkdir -p out_payload
printf 'omega-banner-safe-verified-payload\n' > out_payload/ok.txt
dd if=/dev/zero bs=1024 count=80 status=none >> out_payload/ok.txt
tar -czf ../omega-results.tar.gz out_payload
EOF
chmod +x "$TMP/bsrc/run.sh"
tar -czf "$TMP/real_bundle.tar.gz" -C "$TMP/bsrc" run.sh

cat > "$TMP/fake_noisy_ssh.sh" <<EOF
#!/bin/sh
set -eu
# Emit noisy marketplace MOTD banner on stdout before executing the remote command
printf '=== WELCOME TO NOISY MARKETPLACE GPU IMAGE ===\n'
printf 'ROCm / vLLM / MOTD banner line 2\n'
printf 'Line 3 with __OMEGA_RES_FAKE__ decoy\n'
cmd=""
for a do cmd="\$a"; done
rewritten=\$(printf '%s' "\$cmd" | sed \
  -e "s|/tmp/omega-bundle.tar.gz|$TMP/remroot/omega-bundle.tar.gz|g" \
  -e "s|/tmp/omega-results.tar.gz|$TMP/remroot/omega-results.tar.gz|g" \
  -e "s|/tmp/omega-run|$TMP/remroot/omega-run|g")
exec /bin/sh -c "\$rewritten"
EOF
chmod +x "$TMP/fake_noisy_ssh.sh"

timeout 30s "$ROOT/build/omega-do-gpu" run \
  --host mock-do.local --connect 127.0.0.1 --port "$PORT" --ca "$TMP/tls/ca.crt" \
  --token-file "$TMP/tok600.yaml" --ledger "$LEDGER" \
  --slug gpu-b300x1-288gb-spot --region ric1 --image gpu-h100x1-base --ssh-key 61515889 \
  --ttl 30 --max-cents 5000 --bundle "$TMP/real_bundle.tar.gz" \
  --remote-cmd "sh run.sh" --out "$TMP/resF.tar.gz" --ssh-bin "$TMP/fake_noisy_ssh.sh" \
  > "$TMP/caseF.stdout" 2> "$TMP/caseF.stderr"
grep -q "RUN_DONE droplet=9005 remote_rc=0 destroyed=1" "$TMP/caseF.stdout"
cmp "$TMP/remroot/omega-results.tar.gz" "$TMP/resF.tar.gz"
echo "PASS noisy_banner_ssh_roundtrip droplet=9005 cmp=EXACT"

# Case G: Negative control - remote exits 0 without producing /tmp/omega-results.tar.gz
rm -f "$TMP/remroot/omega-results.tar.gz"
set +e
timeout 30s "$ROOT/build/omega-do-gpu" run \
  --host mock-do.local --connect 127.0.0.1 --port "$PORT" --ca "$TMP/tls/ca.crt" \
  --token-file "$TMP/tok600.yaml" --ledger "$LEDGER" \
  --slug gpu-b300x1-288gb-spot --region ric1 --image gpu-h100x1-base --ssh-key 61515889 \
  --ttl 30 --max-cents 5000 --bundle "$TMP/real_bundle.tar.gz" \
  --remote-cmd "true" --out "$TMP/resG.tar.gz" --ssh-bin "$TMP/fake_noisy_ssh.sh" \
  > "$TMP/caseG.stdout" 2> "$TMP/caseG.stderr"
rcG=$?
set -e
[ "$rcG" -ne 0 ]
grep -q "RUN_DONE droplet=9006 remote_rc=1 destroyed=1" "$TMP/caseG.stdout"
echo "PASS noisy_banner_missing_results_neg droplet=9006 rc=$rcG destroyed=1"

# Case H: Broker selection must flow through the same create and confirmed delete.
timeout 30s "$ROOT/build/omega-do-gpu" burst portable 140 450 60 300 "$(date +%s)" \
  --host mock-do.local --connect 127.0.0.1 --port "$PORT" --ca "$TMP/tls/ca.crt" \
  --token-file "$TMP/tok600.yaml" --ledger "$TMP/burst.tsv" \
  --image gpu-amd-base --ssh-key 61515889 --max-cents 45 \
  --bundle "$TMP/dummy_bundle.tar.gz" --remote-cmd ok --out "$TMP/resH.tar.gz" \
  --mock-exec "$TMP/mock_ok.sh" < "$HERE/tests/catalog.json" > "$TMP/caseH.stdout" 2> "$TMP/caseH.stderr"
grep -q 'RUN_DONE droplet=9007 remote_rc=0 destroyed=1 actual_cents=7' "$TMP/caseH.stdout"
grep -q 'DELETE /v2/droplets/9007' "$REQ_LOG"
grep -q 'RESERVE.*gpu-mi325x1-256gb.*nyc2.*300.*45' "$TMP/burst.tsv"
grep -q 'DESTROYED.*gpu-mi325x1-256gb.*nyc2.*300.*7.*9007' "$TMP/burst.tsv"
echo "PASS burst_selected_mi325x reserved=45 billed=7 destroyed=1"

# Case I: Zero token / refresh-token leak across stdout, stderr, request log, and spend ledger
if grep -qE "$TEST_TOK|$OLD_AT|$OLD_RT|dop_v1_test_refreshed_|dor_v1_test_refresh_" \
    "$TMP"/case*.stdout "$TMP"/case*.stderr "$TMP/mock_list.stdout" "$REQ_LOG" "$LEDGER" "$TMP/burst.tsv"; then
  echo "FAIL token or refresh-token leaked into logs or ledger!" >&2
  exit 1
fi
echo "PASS zero_token_leak"

echo "=== Stage 5: Live read-only DigitalOcean API check ==="
LIVE_LIST=$(timeout 30s "$ROOT/build/omega-do-gpu" list)
printf '%s\n' "$LIVE_LIST"
printf '%s\n' "$LIVE_LIST" | grep -q "^DROPLETS count=0$"
DOCTL_LIVE=$(timeout 30s doctl compute droplet list --no-header)
[ -z "$DOCTL_LIVE" ]
echo "PASS live_do_readonly_list count=0 doctl=0"
echo "DO_GPU_GATE PASS all_stages=5 spend_usd=0.00"
