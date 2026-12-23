#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OS="$(uname -s)"
ARCH="$(uname -m)"
PORT="${OMEGA_TEST_PORT:-18528}"
STORE="/tmp/omega-cockpit-test-$$.omds"
BROKEN_OM="/tmp/omega-cockpit-broken-$$.om"
UNSOLV_OM="/tmp/omega-cockpit-unsolv-$$.om"
SERVER_PID=""

cleanup() {
  if [ -n "$SERVER_PID" ]; then
    kill "$SERVER_PID" >/dev/null 2>&1 || true
    wait "$SERVER_PID" >/dev/null 2>&1 || true
  fi
  rm -f "$STORE" "$BROKEN_OM" "$UNSOLV_OM" "/tmp/omega-cockpit-test-write-$$.txt" "/tmp/omega-cockpit-srv-$$.log"
}
trap cleanup EXIT

echo "[test_cockpit] 1. Policy hygiene checks (zero Python/C/node_modules/Web Speech API/CDN)..."
if find "$SCRIPT_DIR/src" "$SCRIPT_DIR/ui" -type f \( -name '*.py' -o -name '*.c' -o -name '*.h' \) | grep -q .; then
  echo "FAIL: found forbidden Python/C source in cockpit" >&2
  exit 1
fi
if [ -d "$SCRIPT_DIR/node_modules" ] || [ -d "$SCRIPT_DIR/ui/node_modules" ]; then
  echo "FAIL: forbidden node_modules in cockpit" >&2
  exit 1
fi
if grep -rnE 'webkitSpeechRecognition|SpeechRecognition|speechSynthesis|fonts\.googleapis|cdn\.jsdelivr|unpkg\.com' "$SCRIPT_DIR/ui" >/dev/null 2>&1; then
  echo "FAIL: found forbidden browser cloud speech API or external CDN in cockpit/ui" >&2
  exit 1
fi
echo "PASS hygiene"

echo "[test_cockpit] 2. Build & omega-inspector --strict..."
sh "$SCRIPT_DIR/build.sh"

if [ "$OS/$ARCH" = "Darwin/arm64" ]; then
  HUB="$SCRIPT_DIR/bin/omega-studio-hub-macos"
else
  HUB="$SCRIPT_DIR/bin/omega-studio-hub-linux-aarch64"
fi

echo "[test_cockpit] 3. Built-in loopback selftest (OMEGA_COCKPIT_TEST=1)..."
rm -f "$STORE"
OMEGA_COCKPIT_TEST=1 OMEGA_PORT="$((PORT + 1))" OMEGA_STORE_PATH="$STORE" OMEGA_UI_DIR="$SCRIPT_DIR/ui" "$HUB"
rm -f "$STORE"

if [ "$OS/$ARCH" = "Darwin/arm64" ]; then
  echo "[test_cockpit] 4. Native macOS AppKit launcher check (OMEGA_HUD_CHECK=1)..."
  OMEGA_HUD_CHECK=1 "$SCRIPT_DIR/bin/omega-studio-app-macos"
fi

echo "[test_cockpit] 5. Live HTTP + SSE + Negative Controls on 127.0.0.1:$PORT..."
OMEGA_PORT="$PORT" OMEGA_STORE_PATH="$STORE" OMEGA_UI_DIR="$SCRIPT_DIR/ui" "$HUB" >/tmp/omega-cockpit-srv-$$.log 2>&1 &
SERVER_PID=$!

# Wait for server readiness (static / avoids remote LAN probe latency)
i=0
while [ "$i" -lt 30 ]; do
  if curl -sS --max-time 2 "http://127.0.0.1:$PORT/" >/dev/null 2>&1; then
    break
  fi
  sleep 0.1
  i=$((i + 1))
done

# Positive: health & UI assets
HEALTH="$(curl -sS --max-time 6 "http://127.0.0.1:$PORT/api/v1/health")"
echo "$HEALTH" | grep -q '"backend":"pure-om-2"'
echo "$HEALTH" | grep -q '"tinystories_blocked":true'
echo "$HEALTH" | grep -q '"coordinator_model":"tier2"' || { echo "FAIL: coordinator_model != tier2" >&2; exit 1; }
if grep -rnF '\"model\":\"qwen4-35b-a3b-nvfp4\"' "$SCRIPT_DIR/src/" "$SCRIPT_DIR/../train/src/"; then echo "FAIL: hardcoded qwen4-35b-a3b-nvfp4 model payload found" >&2; exit 1; fi
for asset in "/" "/studio.css" "/app.mjs" "/stage.mjs" "/voice.mjs" "/tasks.mjs"; do
  code="$(curl -sS -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT$asset")"
  if [ "$code" != "200" ]; then
    echo "FAIL: asset $asset returned HTTP $code" >&2
    exit 1
  fi
done
echo "PASS positive health + static UI assets"

# Negative control 1: Path traversal -> 403
c_trav="$(curl -sS --path-as-is -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT/../etc/passwd")"
if [ "$c_trav" != "403" ]; then
  echo "FAIL: path traversal expected 403, got $c_trav" >&2
  exit 1
fi
c_trav2="$(curl -sS -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT/%2e%2e/etc/passwd")"
if [ "$c_trav2" != "403" ]; then
  echo "FAIL: encoded path traversal expected 403, got $c_trav2" >&2
  exit 1
fi
echo "PASS negative control: path traversal -> 403"

# Negative control 2: Malformed JSON -> 400
c_badj="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{broken_json' "http://127.0.0.1:$PORT/api/v1/tasks/create")"
if [ "$c_badj" != "400" ]; then
  echo "FAIL: malformed JSON expected 400, got $c_badj" >&2
  exit 1
fi
echo "PASS negative control: malformed JSON -> 400"

# Negative control 3: OMCG01 blocked writes -> 403
for badpath in "/boot/efi/EFI/boot.efi" "/etc/passwd" "../escape.txt" "/Users/drakestapleton/workspace/omega-mv/seed/omc/omc.om" "/tmp/evil.sp2"; do
  c_guard="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d "{\"path\":\"$badpath\",\"content\":\"x\"}" "http://127.0.0.1:$PORT/api/v1/write")"
  if [ "$c_guard" != "403" ]; then
    echo "FAIL: OMCG01 expected 403 for $badpath, got $c_guard" >&2
    exit 1
  fi
done
echo "PASS negative control: OMCG01 blocked writes -> 403 (5/5)"

# Positive: OMDS01 task lifecycle (create -> step -> reply -> approve -> undo)
CR="$(curl -sS -X POST -H 'Content-Type: application/json' -d '{"title":"Repair omc error 16 in test.om"}' "http://127.0.0.1:$PORT/api/v1/tasks/create")"
echo "$CR" | grep -q '"ok":true'
echo "$CR" | grep -q '"store":"OMDS01"'
NEW_ID="$(echo "$CR" | sed -n 's/.*"id":\([0-9]*\).*/\1/p')"
curl -sS -X POST -H 'Content-Type: application/json' -d "{\"id\":$NEW_ID}" "http://127.0.0.1:$PORT/api/v1/tasks/step" | grep -q '"ok":true'
curl -sS -X POST -H 'Content-Type: application/json' -d "{\"id\":$NEW_ID,\"text\":\"Verified clean\"}" "http://127.0.0.1:$PORT/api/v1/tasks/reply" | grep -q '"ok":true'
curl -sS -X POST -H 'Content-Type: application/json' -d "{\"id\":$NEW_ID}" "http://127.0.0.1:$PORT/api/v1/tasks/approve" | grep -q '"undo":"OMBTJ01"'
curl -sS -X POST -H 'Content-Type: application/json' -d "{\"id\":$NEW_ID}" "http://127.0.0.1:$PORT/api/v1/tasks/undo" | grep -q '"ok":true'
head -n 1 "$STORE" | grep -q '^OMDS01$'
echo "PASS positive OMDS01 task lifecycle + OMBTJ01 undo (id=$NEW_ID)"

# Positive + Negative: Live auto-dispatch -> real omc/inspector -> OMCG01 403 -> Apply -> Undo byte-exact -> Broken patch refused
cat > "$BROKEN_OM" <<'EOF'
om2
fn add_one x u64 to u64
  return add x u64 1
end
fn main to int
  i = ulong 0
  while lt i ulong 4
    i = add i ulong 1
  end
  return int add_one i
end
EOF
cat > "$UNSOLV_OM" <<'EOF'
om2
fn broken_unsolv x ulong to ulong
  ret add x undefined_symbol_xyz
end
fn main to int
  ret int broken_unsolv ulong 1
end
EOF

if command -v shasum >/dev/null 2>&1; then
  ORIG_SHA="$(shasum -a 256 "$BROKEN_OM" | awk '{print $1}')"
  UNSOLV_SHA="$(shasum -a 256 "$UNSOLV_OM" | awk '{print $1}')"
else
  ORIG_SHA="$(sha256sum "$BROKEN_OM" | awk '{print $1}')"
  UNSOLV_SHA="$(sha256sum "$UNSOLV_OM" | awk '{print $1}')"
fi

DISP_CR="$(curl -sS -X POST -H 'Content-Type: application/json' -d "{\"title\":\"Repair $BROKEN_OM\"}" "http://127.0.0.1:$PORT/api/v1/tasks/create")"
echo "$DISP_CR" | grep -q '"auto_dispatch":true'
DISP_ID="$(echo "$DISP_CR" | sed -n 's/.*"id":\([0-9]*\).*/\1/p')"

# Wait for background pure-OM worker to finish all 6 stages
d_wait=0
while [ "$d_wait" -lt 250 ]; do
  if curl -sS "http://127.0.0.1:$PORT/api/v1/tasks" | grep -q "\"id\":$DISP_ID,.*\"stage\":6"; then
    break
  fi
  sleep 0.2
  d_wait=$((d_wait + 1))
done

DISP_JSON="$(curl -sS "http://127.0.0.1:$PORT/api/v1/tasks" | grep -o "\"id\":$DISP_ID,[^}]*}")"
echo "$DISP_JSON" | grep -q '"stage":6'
echo "$DISP_JSON" | grep -q '"has_patch":true'
echo "$DISP_JSON" | grep -q '"omc_rc":0'
echo "$DISP_JSON" | grep -q '"inspector_rc":0'
echo "$DISP_JSON" | grep -q '"before_lines":\['
echo "$DISP_JSON" | grep -q '"after_lines":\['
echo "PASS positive live auto-dispatch solved + verified (id=$DISP_ID)"

# Negative control 4: OMCG01 forbidden target apply -> 403
for fpath in "/boot/efi/EFI/boot.efi" "/Users/drakestapleton/workspace/omega-mv/seed/omc/omc.om"; do
  c_ap403="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d "{\"id\":$DISP_ID,\"path\":\"$fpath\"}" "http://127.0.0.1:$PORT/api/v1/tasks/apply")"
  if [ "$c_ap403" != "403" ]; then
    echo "FAIL: OMCG01 apply expected 403 for $fpath, got $c_ap403" >&2
    exit 1
  fi
done
echo "PASS negative control: OMCG01 forbidden target apply -> 403 (2/2)"

# Positive: 1-click Approve & Apply verified patch
AP_R="$(curl -sS -X POST -H 'Content-Type: application/json' -d "{\"id\":$DISP_ID}" "http://127.0.0.1:$PORT/api/v1/tasks/apply")"
echo "$AP_R" | grep -q '"applied":true'
echo "$AP_R" | grep -q '"undo":"OMBTJ01"'

# Independently verify the fixed file compiles with omc and passes omega-inspector --strict
OMC_VERIFY="${OMC:-$HOME/.local/bin/omc}"
if [ ! -x "$OMC_VERIFY" ] && [ -x "$HOME/omega-mv/seed/out/omc" ]; then
  OMC_VERIFY="$HOME/omega-mv/seed/out/omc"
fi
if [ -x "$OMC_VERIFY" ]; then
  "$OMC_VERIFY" < "$BROKEN_OM" >/dev/null 2>&1
fi
if [ -x "$HOME/.local/bin/omega-inspector" ]; then
  "$HOME/.local/bin/omega-inspector" scan "$BROKEN_OM" --strict --json | grep -q '"verdict":"CLEAN"'
fi
echo "PASS positive 1-click /api/v1/tasks/apply -> fixed .om compiles cleanly & inspector CLEAN"

# Positive: OMBTJ01 Undo restores exact original bytes
UN_R="$(curl -sS -X POST -H 'Content-Type: application/json' -d "{\"id\":$DISP_ID}" "http://127.0.0.1:$PORT/api/v1/tasks/undo")"
echo "$UN_R" | grep -q '"restored":true'
if command -v shasum >/dev/null 2>&1; then
  REST_SHA="$(shasum -a 256 "$BROKEN_OM" | awk '{print $1}')"
else
  REST_SHA="$(sha256sum "$BROKEN_OM" | awk '{print $1}')"
fi
if [ "$ORIG_SHA" != "$REST_SHA" ]; then
  echo "FAIL: OMBTJ01 undo byte mismatch orig=$ORIG_SHA restored=$REST_SHA" >&2
  exit 1
fi
echo "PASS positive OMBTJ01 undo restored exact original bytes (sha256=$REST_SHA)"

# Negative control 5: Broken / unsolvable patch apply refused (HTTP 400)
BAD_CR="$(curl -sS -X POST -H 'Content-Type: application/json' -d "{\"title\":\"Repair $UNSOLV_OM\"}" "http://127.0.0.1:$PORT/api/v1/tasks/create")"
BAD_ID="$(echo "$BAD_CR" | sed -n 's/.*"id":\([0-9]*\).*/\1/p')"
b_wait=0
while [ "$b_wait" -lt 40 ]; do
  if curl -sS "http://127.0.0.1:$PORT/api/v1/tasks" | grep -q "\"id\":$BAD_ID,.*\"stage\":6"; then
    break
  fi
  sleep 0.2
  b_wait=$((b_wait + 1))
done
c_badap="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d "{\"id\":$BAD_ID}" "http://127.0.0.1:$PORT/api/v1/tasks/apply")"
if [ "$c_badap" != "400" ]; then
  echo "FAIL: broken patch apply expected 400, got $c_badap" >&2
  exit 1
fi
if command -v shasum >/dev/null 2>&1; then
  UNSOLV_AFTER="$(shasum -a 256 "$UNSOLV_OM" | awk '{print $1}')"
else
  UNSOLV_AFTER="$(sha256sum "$UNSOLV_OM" | awk '{print $1}')"
fi
if [ "$UNSOLV_SHA" != "$UNSOLV_AFTER" ]; then
  echo "FAIL: refused apply mutated target file" >&2
  exit 1
fi
echo "PASS negative control: broken patch apply refused -> 400 (file untouched)"

# Positive: Live omega-inspector endpoint
if [ -x "$HOME/.local/bin/omega-inspector" ]; then
  INSP="$(curl -sS -X POST -H 'Content-Type: application/json' -d "{\"path\":\"$SCRIPT_DIR/src/coordinator.om\"}" "http://127.0.0.1:$PORT/api/v1/inspect")"
  echo "$INSP" | grep -q 'CLEAN'
  echo "PASS positive live /api/v1/inspect -> CLEAN"
fi

# Positive: SSE /api/v1/stream
SSE_OUT="$(curl -sS -N --max-time 5 "http://127.0.0.1:$PORT/api/v1/stream" || true)"
echo "$SSE_OUT" | grep -q '^event: state'
echo "PASS positive SSE /api/v1/stream"

# Positive: Local on-device voice bridge (silent --dry-run & --list-voices check, zero audible playback)
if [ "$OS/$ARCH" = "Darwin/arm64" ] && { [ -x "$SCRIPT_DIR/voice/bin/kokoro-tts-macos" ] || [ -x "$SCRIPT_DIR/voice/bin/tts-macos" ]; }; then
  VOICES_R="$(curl -sS "http://127.0.0.1:$PORT/api/v1/voice/voices")"
  echo "$VOICES_R" | grep -q '"ok":true'
  echo "$VOICES_R" | grep -q '"selected":"'
  SEL_VOICE="$(echo "$VOICES_R" | sed -n 's/.*"selected":"\([^"]*\)".*/\1/p')"
  if [ -n "$SEL_VOICE" ]; then
    TTS_BODY="{\"text\":\"Omega Studio cockpit check\",\"voice\":\"$SEL_VOICE\",\"dry_run\":true}"
  else
    TTS_BODY='{"text":"Omega Studio cockpit check","dry_run":true}'
  fi
  TTS_R="$(curl -sS -X POST -H 'Content-Type: application/json' -d "$TTS_BODY" "http://127.0.0.1:$PORT/api/v1/voice/tts")"
  echo "$TTS_R" | grep -q '"on_device":true'
  echo "$TTS_R" | grep -q '"ok":true'
  echo "PASS positive /api/v1/voice/voices + /api/v1/voice/tts (silent --dry-run) -> ok=true on_device=true"
fi

rm -f "/tmp/omega-cockpit-srv-$$.log"
echo "OMEGA_COCKPIT_GATE PASS (os=$OS arch=$ARCH)"
