#!/bin/sh
# SPDX-License-Identifier: MIT
# Assemble and compile a stand-in qwen4 server binary that executes the REAL
# q4Pfx*/q4B8PrefillSeq/q4B8CopyFromB1 from qwen4_nvrm_unified.om and the REAL
# HTTP/B8/chat serving loop from qwen4_nvrm_cli.om against mock_qwen4_core.om.
set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
OUT="${1:-${TMPDIR:-/tmp}/qserve/mock_qwen4_serve}"
UNI="$ROOT/om/gpu/engine/qwen4_nvrm_unified.om"
CLI="$ROOT/om/gpu/engine/qwen4_nvrm_cli.om"
MOCK="$ROOT/tests/qwen4_nvrm/mock_qwen4_core.om"

SRC_TMP="${OUT}.om"
{
  # Mock declarations (globals/consts/texts) before first fn
  sed -n '1,/^fn engPrint /{ /^fn engPrint /d; p; }' "$MOCK"
  # Extract real KV + prefix cache globals/constants from qwen4_nvrm_unified.om
  sed -n '/^const Q4_PFX_SLOTS /,/^text q4MsgPfxNl /{ p; }' "$UNI"
  # Extract real globals & texts from qwen4_nvrm_cli.om (lines 2..before fn ecPrintInspect)
  sed -n '2,/^fn ecPrintInspect /{ /^fn ecPrintInspect /d; p; }' "$CLI"
  # Mock functions
  sed -n '/^fn engPrint /,$p' "$MOCK"
  # Extract real q4Kv* + q4Pfx* + q4B8CopyFromB1 + q4PfxRunRange + q4B8PrefillSeq from qwen4_nvrm_unified.om
  sed -n '/^fn q4KvInitLayout /,/^fn ggKeyEq /{ /^fn ggKeyEq /d; p; }' "$UNI"
  # Extract real HTTP/SSE/SHA/tokenizer helpers (ecAppStr..ecIsStop)
  sed -n '/^fn ecAppStr /,/^fn ecMtpDraft3 /{ /^fn ecMtpDraft3 /d; p; }' "$CLI"
  # Extract real ecRunChat, HTTP parser, JSON builder, SSE sender (q4ThinkCheckRep..before visEnsurePng)
  sed -n '/^fn q4ThinkCheckRep /,/^fn visEnsurePng /{ /^fn visEnsurePng /d; p; }' "$CLI"
  # Extract real ecHandleHttp, ecListen, ecParseU (ecHandleHttp..before q4ProfPrint)
  sed -n '/^fn ecHandleHttp /,/^fn q4ProfPrint /{ /^fn q4ProfPrint /d; p; }' "$CLI"
  # Extract real B8 HTTP server (including disconnect/interleaving helpers if present)
  if grep -q '^fn ecSendProbeStep ' "$CLI"; then
    sed -n '/^fn ecSendProbeStep /,/^fn ecFlagEq /{ /^fn ecFlagEq /d; p; }' "$CLI"
  else
    sed -n '/^fn ecB8EnsureSseHdr /,/^fn ecFlagEq /{ /^fn ecFlagEq /d; p; }' "$CLI"
  fi
  # Append minimal mock main()
  cat << 'EOF'
fn simParseArgU idx ulong to ulong
ret ecParseU idx
end

fn main to int
rr = enlarge ecRespBuf mul 4 len ecGenText
if lt rr 0
ret 41
end
rr = enlarge ecB8Txt mul Q4_B8 len ecGenText
if lt rr 0
ret 42
end
if not simInitMock
ret 43
end
put engUsePrefixCache 0 1
put engUseDrafts 0 0
put ecListenFd 0 int -1
put ecCurFd 0 int -1
put ecActSlot 0 long -1
put ecPort 0 18191
put simChunkUs 0 2000
put simStepUs 0 2000
put simFaQuadNs 0 0
if ge argcnt 2
put ecPort 0 simParseArgU 1
end
if ge argcnt 3
put simChunkUs 0 simParseArgU 2
end
if ge argcnt 4
put simStepUs 0 simParseArgU 3
end
if ge argcnt 5
put simFaQuadNs 0 simParseArgU 4
end
if ge argcnt 6
maxPcs = simParseArgU 5
if gt maxPcs 0
put q4KvAvailOverrideSet 0 1
put q4KvReserveBytes 0 0
put q4KvAvailOverride 0 mul maxPcs q4KvPieceAllFaBytes
end
end
lfd = ecListen get ecPort 0
if lt lfd 0
ret 40
end
engPrint ecListenA
engPrintU get ecPort 0
engPrint ecListenB
ecServeB8 int lfd
c1 = fclose int lfd
ret 0
end
EOF
} > "$SRC_TMP"

"$OMC" < "$SRC_TMP" > "${OUT}.tmp"
chmod 755 "${OUT}.tmp"
mv -f "${OUT}.tmp" "$OUT"
echo "PASS built mock_qwen4_serve -> $OUT"
