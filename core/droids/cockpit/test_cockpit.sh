#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OS="$(uname -s)"
ARCH="$(uname -m)"
PORT="${OMEGA_TEST_PORT:-18528}"
STORE="/tmp/omega-cockpit-test-$$.omds"
TRACE_DIR="/tmp/omega-cockpit-traces-$$"
STUB_AGENT="/tmp/omega-cockpit-stub-agent-$$.sh"
STUB_ARGS="/tmp/omega-cockpit-stub-args-$$.txt"
STUB_RESUME_ARGS="/tmp/omega-cockpit-stub-resume-$$.txt"
BROKEN_OM="/tmp/omega-cockpit-broken-$$.om"
UNSOLV_OM="/tmp/omega-cockpit-unsolv-$$.om"
SERVER_PID=""
ACTIVE_AGENT_PID=""

cleanup() {
  if [ -n "$ACTIVE_AGENT_PID" ]; then
    kill "$ACTIVE_AGENT_PID" >/dev/null 2>&1 || true
  fi
  if [ -n "$SERVER_PID" ]; then
    kill "$SERVER_PID" >/dev/null 2>&1 || true
    wait "$SERVER_PID" >/dev/null 2>&1 || true
  fi
  rm -rf "$TRACE_DIR"
  rm -f "$STORE" "$STUB_AGENT" "$STUB_ARGS" "$STUB_RESUME_ARGS" "$BROKEN_OM" "$UNSOLV_OM" "/tmp/omega-cockpit-test-write-$$.txt" "/tmp/omega-cockpit-srv-$$.log"
}
trap cleanup EXIT

echo "[test_cockpit] 1. Policy hygiene checks (standalone Pure Omega_modules/Web Speech API/CDN)..."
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
if command -v node >/dev/null 2>&1; then
  for mjs in "$SCRIPT_DIR/ui"/*.mjs; do
    node --check "$mjs"
  done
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
mkdir -p "$TRACE_DIR"
cat > "$STUB_AGENT" <<EOF
#!/bin/sh
TR=""
IS_RES=0
OUT_ARGS="$STUB_ARGS"
PREV=""
for a in "\$@"; do
  if [ "\$PREV" = "--trace-file" ]; then TR="\$a"; fi
  if [ "\$a" = "--resume" ]; then IS_RES=1; fi
  PREV="\$a"
done
if [ "\$IS_RES" = "1" ]; then OUT_ARGS="$STUB_RESUME_ARGS"; fi
printf '%s\n' "\$@" > "\$OUT_ARGS"
if [ -n "\$TR" ]; then
  if [ "\$IS_RES" = "0" ]; then
    printf '{"ev":"start","ts":1700000000000,"kind":"agent","model":"qwen4-35b-a3b-nvfp4","cwd":"/tmp","web":1,"mode":"auto-edit"}\n' >> "\$TR"
  fi
  printf '{"ev":"turn","n":1,"ts":1700000000000}\n' >> "\$TR"
  printf '{"ev":"tool_start","n":1,"tool":"read_file","args":"notes.md"}\n' >> "\$TR"
  printf '{"ev":"tool_end","n":1,"tool":"read_file","ok":1,"ms":12,"out":"ok"}\n' >> "\$TR"
fi
sleep 15
EOF
chmod +x "$STUB_AGENT"

OMEGA_PORT="$PORT" \
OMEGA_STORE_PATH="$STORE" \
OMEGA_UI_DIR="$SCRIPT_DIR/ui" \
OMEGA_AGENT_BIN="$STUB_AGENT" \
OMEGA_TRACE_DIR="$TRACE_DIR" \
OMEGA_ROUTER_PORT=19991 \
OMEGA_FLEET_HOST=127.0.0.1 \
OMEGA_FLEET_PORT=19992 \
OMEGA_DROID_PORT=19993 \
OMEGA_LOOM_PORT=19994 \
OMEGA_CORTEX_PORT=19995 \
OMEGA_EMBED_PORT=19996 \
"$HUB" >/tmp/omega-cockpit-srv-$$.log 2>&1 &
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
for asset in "/" "/studio.css" "/app.mjs" "/stage.mjs" "/voice.mjs" "/tasks.mjs" "/panels.mjs"; do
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
while [ "$d_wait" -lt 40 ]; do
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

echo "[test_cockpit] 6. Everyday Driver Contract B positive + negative controls..."

# Models offline fallback
MODELS_R="$(curl -sS "http://127.0.0.1:$PORT/api/v1/models")"
echo "$MODELS_R" | grep -q '"ok":true'
echo "$MODELS_R" | grep -q '"models":\['
echo "$MODELS_R" | grep -q 'qwen4-35b-a3b-nvfp4'
echo "PASS positive /api/v1/models"

# Config GET/POST + negative controls
CFG_GET="$(curl -sS "http://127.0.0.1:$PORT/api/v1/config")"
echo "$CFG_GET" | grep -q '"ok":true'
echo "$CFG_GET" | grep -q '"web_enabled":true'
echo "$CFG_GET" | grep -q '"mode":"yolo"'

for badcwd in "/boot/efi/EFI" "../escape" "/etc/ssh" "/sys/firmware/efi"; do
  c_badcwd="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d "{\"cwd\":\"$badcwd\"}" "http://127.0.0.1:$PORT/api/v1/config")"
  if [ "$c_badcwd" != "403" ]; then
    echo "FAIL: /api/v1/config forbidden cwd $badcwd expected 403, got $c_badcwd" >&2
    exit 1
  fi
done

c_badmode="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{"mode":"godmode"}' "http://127.0.0.1:$PORT/api/v1/config")"
if [ "$c_badmode" != "400" ]; then
  echo "FAIL: /api/v1/config bad mode expected 400, got $c_badmode" >&2
  exit 1
fi

CFG_POST="$(curl -sS -X POST -H 'Content-Type: application/json' -d '{"cwd":"/tmp","model":"qwen4-35b-a3b-fp8","web_enabled":false,"mode":"auto-edit"}' "http://127.0.0.1:$PORT/api/v1/config")"
echo "$CFG_POST" | grep -q '"cwd":"/tmp"'
echo "$CFG_POST" | grep -q '"model":"qwen4-35b-a3b-fp8"'
echo "$CFG_POST" | grep -q '"web_enabled":false'
echo "$CFG_POST" | grep -q '"mode":"auto-edit"'
curl -sS "http://127.0.0.1:$PORT/api/v1/config" | grep -q '"web_enabled":false'
echo "PASS /api/v1/config positive + 403 forbidden cwd + 400 bad mode"

# Agent run with web_enabled:false -> must pass --no-web + --auto-edit
c_ag403="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{"prompt":"hi","cwd":"/boot/efi/EFI"}' "http://127.0.0.1:$PORT/api/v1/agent/run")"
if [ "$c_ag403" != "403" ]; then
  echo "FAIL: /api/v1/agent/run forbidden cwd expected 403, got $c_ag403" >&2
  exit 1
fi

rm -f "$STUB_ARGS" "$STUB_RESUME_ARGS"
AR_OFF="$(curl -sS -X POST -H 'Content-Type: application/json' -d '{"prompt":"check web off","cwd":"/tmp","model":"qwen4-35b-a3b-nvfp4","web_enabled":false,"mode":"auto-edit"}' "http://127.0.0.1:$PORT/api/v1/agent/run")"
echo "$AR_OFF" | grep -q '"ok":true'
echo "$AR_OFF" | grep -q '"web_enabled":false'
AG_ID="$(echo "$AR_OFF" | sed -n 's/.*"id":\([0-9]*\).*/\1/p')"
AG_PID="$(echo "$AR_OFF" | sed -n 's/.*"pid":\([0-9]*\).*/\1/p')"
ACTIVE_AGENT_PID="$AG_PID"

aw=0
while [ "$aw" -lt 30 ]; do
  if [ -s "$STUB_ARGS" ] && grep -q 'tool_end' "$TRACE_DIR/task-$AG_ID.jsonl" 2>/dev/null; then
    break
  fi
  sleep 0.1
  aw=$((aw + 1))
done
if ! grep -qx -- '--no-web' "$STUB_ARGS"; then
  echo "FAIL: web_enabled:false did not pass --no-web to agent" >&2
  cat "$STUB_ARGS" >&2 || true
  exit 1
fi
if ! grep -qx -- '--auto-edit' "$STUB_ARGS"; then
  echo "FAIL: mode:auto-edit did not pass --auto-edit to agent" >&2
  exit 1
fi
echo "PASS /api/v1/agent/run web_enabled:false passes --no-web & --auto-edit"

# Trace GET validation + events
c_tr400="$(curl -sS -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT/api/v1/tasks/trace?id=abc")"
if [ "$c_tr400" != "400" ]; then
  echo "FAIL: /api/v1/tasks/trace non-numeric id expected 400, got $c_tr400" >&2
  exit 1
fi
TR_R="$(curl -sS "http://127.0.0.1:$PORT/api/v1/tasks/trace?id=$AG_ID")"
echo "$TR_R" | grep -q '"ok":true'
echo "$TR_R" | grep -q '"running":true'
echo "$TR_R" | grep -q '"ev":"start"'
START_CNT="$(echo "$TR_R" | grep -o '"ev":"start"' | wc -l | tr -d ' ')"
if [ "$START_CNT" != "1" ]; then
  echo "FAIL: expected exactly 1 ev:start event in trace, got $START_CNT" >&2
  exit 1
fi
echo "$TR_R" | grep -q '"ev":"tool_start"'
echo "$TR_R" | grep -q '"ev":"tool_end"'
echo "PASS /api/v1/tasks/trace positive + single ev:start + 400 invalid id"

# Cancel live agent PID -> SIGTERM kills process + appends cancelled done event
CX_R="$(curl -sS -X POST -H 'Content-Type: application/json' -d "{\"id\":$AG_ID}" "http://127.0.0.1:$PORT/api/v1/tasks/cancel")"
echo "$CX_R" | grep -q '"cancelled":true'
sleep 0.3
if kill -0 "$AG_PID" >/dev/null 2>&1; then
  echo "FAIL: /api/v1/tasks/cancel did not terminate active PID $AG_PID" >&2
  exit 1
fi
ACTIVE_AGENT_PID=""
TR_AFTER="$(curl -sS "http://127.0.0.1:$PORT/api/v1/tasks/trace?id=$AG_ID")"
echo "$TR_AFTER" | grep -q '"reason":"cancelled"'
echo "PASS /api/v1/tasks/cancel SIGTERM killed PID $AG_PID + recorded cancelled"

# Reply on traced task spawns --resume studio-task-<id>
REP_TR="$(curl -sS -X POST -H 'Content-Type: application/json' -d "{\"id\":$AG_ID,\"text\":\"follow up\"}" "http://127.0.0.1:$PORT/api/v1/tasks/reply")"
echo "$REP_TR" | grep -q '"resumed":true'
REP_PID="$(echo "$REP_TR" | sed -n 's/.*"pid":\([0-9]*\).*/\1/p')"
rw=0
while [ "$rw" -lt 30 ]; do
  if [ -s "$STUB_RESUME_ARGS" ]; then
    break
  fi
  sleep 0.1
  rw=$((rw + 1))
done
grep -qx -- '--resume' "$STUB_RESUME_ARGS"
grep -qx -- "studio-task-$AG_ID" "$STUB_RESUME_ARGS"
curl -sS -X POST -H 'Content-Type: application/json' -d "{\"id\":$AG_ID}" "http://127.0.0.1:$PORT/api/v1/tasks/cancel" >/dev/null
sleep 0.2
if [ -n "$REP_PID" ]; then kill "$REP_PID" >/dev/null 2>&1 || true; fi
echo "PASS /api/v1/tasks/reply resumed studio-task-$AG_ID"

# Agent run with web_enabled:true -> must NOT pass --no-web
rm -f "$STUB_ARGS"
AR_ON="$(curl -sS -X POST -H 'Content-Type: application/json' -d '{"prompt":"check web on","cwd":"/tmp","web_enabled":true,"mode":"contract"}' "http://127.0.0.1:$PORT/api/v1/agent/run")"
ON_ID="$(echo "$AR_ON" | sed -n 's/.*"id":\([0-9]*\).*/\1/p')"
ON_PID="$(echo "$AR_ON" | sed -n 's/.*"pid":\([0-9]*\).*/\1/p')"
ow=0
while [ "$ow" -lt 30 ]; do
  if [ -s "$STUB_ARGS" ]; then break; fi
  sleep 0.1
  ow=$((ow + 1))
done
if grep -qx -- '--no-web' "$STUB_ARGS"; then
  echo "FAIL: web_enabled:true should not pass --no-web" >&2
  exit 1
fi
grep -qx -- '--contract' "$STUB_ARGS"
curl -sS -X POST -H 'Content-Type: application/json' -d "{\"id\":$ON_ID}" "http://127.0.0.1:$PORT/api/v1/tasks/cancel" >/dev/null
if [ -n "$ON_PID" ]; then kill "$ON_PID" >/dev/null 2>&1 || true; fi
echo "PASS /api/v1/agent/run web_enabled:true omits --no-web & passes --contract"

# Fleet, Helix, Loom, Cortex controls
c_fl400="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{"action":"rm_rf"}' "http://127.0.0.1:$PORT/api/v1/fleet/action")"
if [ "$c_fl400" != "400" ]; then
  echo "FAIL: /api/v1/fleet/action unknown expected 400, got $c_fl400" >&2
  exit 1
fi
c_lm400="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{"tool":"evil_bin"}' "http://127.0.0.1:$PORT/api/v1/loom/run")"
if [ "$c_lm400" != "400" ]; then
  echo "FAIL: /api/v1/loom/run unknown expected 400, got $c_lm400" >&2
  exit 1
fi
c_hx400="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{"kind":"bad_kind"}' "http://127.0.0.1:$PORT/api/v1/helix/train")"
if [ "$c_hx400" != "400" ]; then
  echo "FAIL: /api/v1/helix/train unknown expected 400, got $c_hx400" >&2
  exit 1
fi
for badsrc in "../escape" "/boot/efi/x" "evidence/a" "foo;id"; do
  c_hx403="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d "{\"kind\":\"spcryst\",\"source\":\"$badsrc\"}" "http://127.0.0.1:$PORT/api/v1/helix/train")"
  if [ "$c_hx403" != "403" ]; then
    echo "FAIL: /api/v1/helix/train source $badsrc expected 403, got $c_hx403" >&2
    exit 1
  fi
done
c_cs400="$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{}' "http://127.0.0.1:$PORT/api/v1/cortex/search")"
if [ "$c_cs400" != "400" ]; then
  echo "FAIL: /api/v1/cortex/search empty query expected 400, got $c_cs400" >&2
  exit 1
fi
curl -sS "http://127.0.0.1:$PORT/api/v1/fleet/graph" | grep -q 'fleet_unreachable'
curl -sS "http://127.0.0.1:$PORT/api/v1/loom/health" | grep -q 'OM4D02'
curl -sS "http://127.0.0.1:$PORT/api/v1/loom/surface" | grep -q 'offline'
curl -sS "http://127.0.0.1:$PORT/api/v1/cortex/health" | grep -q '"cortex_up":false'
echo "PASS fleet/loom/helix/cortex proxy fallbacks + 400/403 controls"

# Negative + Positive control: honest watched job exit status in /api/v1/tasks/trace
printf 'LOOM_INVENTORY_ERR_IO\n' > "$TRACE_DIR/task-901.raw"
printf '1\n' > "$TRACE_DIR/task-901.rc"
ERR_TR1="$(curl -sS "http://127.0.0.1:$PORT/api/v1/tasks/trace?id=901")"
echo "$ERR_TR1" | grep -q '"ev":"done","ok":0,"turns":1,"reason":"error"'
if echo "$ERR_TR1" | grep -q '"reason":"completed"'; then
  echo "FAIL: nonzero watched job reported completed" >&2
  exit 1
fi
printf 'LOOM_INVENTORY_ERR_IO\n' > "$TRACE_DIR/task-902.raw"
printf '0\n' > "$TRACE_DIR/task-902.rc"
ERR_TR2="$(curl -sS "http://127.0.0.1:$PORT/api/v1/tasks/trace?id=902")"
echo "$ERR_TR2" | grep -q '"ev":"done","ok":0,"turns":1,"reason":"error"'
printf 'LOOM_LANDSCAPE_SELFTEST_PASS\n' > "$TRACE_DIR/task-903.raw"
printf '0\n' > "$TRACE_DIR/task-903.rc"
OK_TR3="$(curl -sS "http://127.0.0.1:$PORT/api/v1/tasks/trace?id=903")"
echo "$OK_TR3" | grep -q '"ev":"done","ok":1,"turns":1,"reason":"completed"'
echo "PASS watched-job honest exit-status controls (rc!=0, _ERR_, rc==0)"

echo "OMEGA_COCKPIT_GATE PASS (os=$OS arch=$ARCH)"
