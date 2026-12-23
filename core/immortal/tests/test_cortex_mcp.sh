#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# tests/test_cortex_mcp.sh -- End-to-end live + negative-control test suite for Pure Seeded OM-2 astra-cortex-mcp.
# Strictly read-only on Astra's wsp-bind-64 and C5 frozen/A. Zero C, zero gcc, zero Python.
set -eu

REPO_ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$REPO_ROOT"

PIN_FILE="$REPO_ROOT/PIN"
OMC_PATH="$(sed -n 's/^OMC_PATH=//p' "$PIN_FILE")"
OMC_SHA_PIN="$(sed -n 's/^OMC_SHA256=//p' "$PIN_FILE")"
C5_PATH="$(sed -n 's/^C5_FROZEN_A_PATH=//p' "$PIN_FILE")"
C5_SHA_PIN="$(sed -n 's/^C5_FROZEN_A_SHA256=//p' "$PIN_FILE")"
ASTRA_ROOT="/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/wsp-bind-64"
INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
SRC="$REPO_ROOT/om/astra_cortex_mcp.om"
BIN="${ASTRA_CORTEX_BIN:-$HOME/.local/bin/astra-cortex-mcp}"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/astra_cortex_mcp.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

PASS=0
FAIL=0

pass() {
  PASS=$((PASS + 1))
  printf 'PASS: %s\n' "$1"
}

fail() {
  FAIL=$((FAIL + 1))
  printf 'FAIL: %s\n' "$1" >&2
}

call_nl() {
  printf '%s\n' "$1" | timeout 30s "$BIN"
}

echo "=== 1. Pin, Static Safety & Reproducible Pure-OM-2 Build ==="
OMC_SHA_ACT="$(sha256sum "$OMC_PATH" | awk '{print $1}')"
if [ "$OMC_SHA_ACT" = "$OMC_SHA_PIN" ]; then
  pass "pinned omc SHA-256 matches PIN ($OMC_SHA_ACT)"
else
  fail "omc SHA-256 mismatch: expected=$OMC_SHA_PIN actual=$OMC_SHA_ACT"
fi

SCAN_JSON="$(timeout 60s "$INSPECTOR" scan --strict "$SRC" --json)"
if printf '%s' "$SCAN_JSON" | jq -e '
  .rc == 0 and .verdict == "CLEAN"
  and .reg_over == 0 and .spill_regs == 0 and .param_over6 == 0
  and .decl_after_fn == 0 and .nested_new == 0 and .long_ident == 0
  and .eager_bounds == 0 and .unbounded_while == 0 and .witt_xor_guard == 0
  and .call_cycles == 0 and .zeon_retry_trap == 0
  and .err16_syntax == 0 and .err11_ambig == 0 and .err9_params == 0 and .err25_target == 0
' >/dev/null 2>&1; then
  pass "omega-inspector scan --strict CLEAN (0 hazards, 0 advisories)"
else
  fail "omega-inspector strict scan failed: $SCAN_JSON"
fi

# Verify zero write/mutate syscalls in source (only fopen ... int 0 int 0 allowed)
if grep -E 'unlink|renames|truncate|ftrunc|fchmod|chmod|makedir|rmdir|pwrite' "$SRC" >/dev/null 2>&1; then
  fail "mutating host word found in read-only MCP source"
else
  pass "source contains zero mutating filesystem words"
fi

BAD_FOPEN="$(grep 'fopen ' "$SRC" | grep -v 'int 0 int 0' || true)"
if [ -z "$BAD_FOPEN" ]; then
  pass "all fopen calls strictly O_RDONLY (flags=0 mode=0)"
else
  fail "non-O_RDONLY fopen found: $BAD_FOPEN"
fi

timeout 60s "$OMC_PATH" < "$SRC" > "$TMP_DIR/rebuilt"
chmod +x "$TMP_DIR/rebuilt"
REBUILT_SHA="$(sha256sum "$TMP_DIR/rebuilt" | awk '{print $1}')"
INST_SHA="$(sha256sum "$BIN" | awk '{print $1}')"
if [ "$REBUILT_SHA" = "$INST_SHA" ]; then
  pass "installed binary matches fresh pinned omc rebuild ($INST_SHA)"
else
  fail "installed binary ($INST_SHA) differs from fresh rebuild ($REBUILT_SHA)"
fi

echo "=== 2. Record Pre-Test Immutable Astra Snapshots ==="
C5_STAT_BEFORE="$(stat -c '%s %Y %a' "$C5_PATH")"
LIB_STAT_BEFORE="$(stat -c '%n %s %Y %a' "$ASTRA_ROOT/cell/library/"* | sort)"
LIB_TIP_LIVE="$(tr -d '\r\n' < "$ASTRA_ROOT/cell/library/tip")"
if (cd "$ASTRA_ROOT" && sha256sum -c cell/library.sha >/dev/null 2>&1); then
  pass "pre-test cell/library.sha verified via sha256sum -c"
else
  fail "pre-test cell/library.sha verification failed"
fi

echo "=== 3. Newline-Delimited JSON-RPC 2.0 Handshake & tools/list ==="
printf '%s\n%s\n%s\n%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"test-cortex-mcp","version":"1.0"}}}' \
  '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
  '{"jsonrpc":"2.0","id":2,"method":"ping"}' \
  '{"jsonrpc":"2.0","id":3,"method":"tools/list","params":{}}' \
  | timeout 15s "$BIN" > "$TMP_DIR/hs.jsonl"

HS_LINES="$(wc -l < "$TMP_DIR/hs.jsonl")"
if [ "$HS_LINES" -eq 3 ]; then
  pass "notifications/initialized suppressed response (3 responses for 4 messages)"
else
  fail "expected 3 response lines, got $HS_LINES"
fi

R_INIT="$(sed -n '1p' "$TMP_DIR/hs.jsonl")"
R_PING="$(sed -n '2p' "$TMP_DIR/hs.jsonl")"
R_LIST="$(sed -n '3p' "$TMP_DIR/hs.jsonl")"

if printf '%s' "$R_INIT" | jq -e '.jsonrpc == "2.0" and .id == 1 and .result.protocolVersion == "2024-11-05" and .result.serverInfo.name == "astra-cortex" and (.result.capabilities.tools | type == "object")' >/dev/null; then
  pass "initialize handshake valid (newline-delimited)"
else
  fail "initialize failed: $R_INIT"
fi

if printf '%s' "$R_PING" | jq -e '.jsonrpc == "2.0" and .id == 2 and .result == {}' >/dev/null; then
  pass "ping returns empty result object"
else
  fail "ping failed: $R_PING"
fi

if printf '%s' "$R_LIST" | jq -e '
  .jsonrpc == "2.0" and .id == 3 and (.result.tools | length == 5)
  and ([.result.tools[].name] == ["cortex_status","cortex_list_records","cortex_get_semantic","cortex_search","cortex_verify_manifest"])
' >/dev/null; then
  pass "tools/list advertises all 5 read-only tools with schemas"
else
  fail "tools/list failed: $R_LIST"
fi

echo "=== 4. Content-Length Framed JSON-RPC 2.0 Handshake & Tool Call ==="
CL_M1='{"jsonrpc":"2.0","id":"cl-init","method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"cl-test","version":"1"}}}'
CL_M2='{"jsonrpc":"2.0","id":"cl-status","method":"tools/call","params":{"name":"cortex_status","arguments":{}}}'
{
  printf 'Content-Length: %d\r\nContent-Type: application/vscode-jsonrpc; charset=utf-8\r\n\r\n%s' "${#CL_M1}" "$CL_M1"
  printf 'Content-Length: %d\r\n\r\n%s' "${#CL_M2}" "$CL_M2"
} | timeout 15s "$BIN" > "$TMP_DIR/cl_out.bin"

# Verify first framed response exact Content-Length
CL_HDR1="$(head -n 1 "$TMP_DIR/cl_out.bin" | tr -d '\r')"
CL_LEN1="$(printf '%s' "$CL_HDR1" | sed -n 's/^Content-Length: //p')"
if [ -n "$CL_LEN1" ] && [ "$CL_LEN1" -gt 50 ]; then
  HDR1_BYTES=$(( ${#CL_HDR1} + 4 ))
  CL_BODY1="$(dd if="$TMP_DIR/cl_out.bin" bs=1 skip="$HDR1_BYTES" count="$CL_LEN1" 2>/dev/null)"
  if printf '%s' "$CL_BODY1" | jq -e '.jsonrpc == "2.0" and .id == "cl-init" and .result.serverInfo.name == "astra-cortex"' >/dev/null; then
    pass "Content-Length framed initialize exact byte length ($CL_LEN1 B) and valid JSON"
  else
    fail "Content-Length framed initialize body invalid: $CL_BODY1"
  fi
  OFF2=$(( HDR1_BYTES + CL_LEN1 ))
  CL_HDR2="$(dd if="$TMP_DIR/cl_out.bin" bs=1 skip="$OFF2" 2>/dev/null | head -n 1 | tr -d '\r')"
  CL_LEN2="$(printf '%s' "$CL_HDR2" | sed -n 's/^Content-Length: //p')"
  if [ -n "$CL_LEN2" ] && [ "$CL_LEN2" -gt 50 ]; then
    BODY2_OFF=$(( OFF2 + ${#CL_HDR2} + 4 ))
    CL_BODY2="$(dd if="$TMP_DIR/cl_out.bin" bs=1 skip="$BODY2_OFF" count="$CL_LEN2" 2>/dev/null)"
    if printf '%s' "$CL_BODY2" | jq -e '.id == "cl-status" and .result.isError == false and ((.result.content[0].text | fromjson).mode == "read-only")' >/dev/null; then
      pass "Content-Length framed back-to-back cortex_status exact byte length ($CL_LEN2 B)"
    else
      fail "Content-Length framed second response invalid: $CL_BODY2"
    fi
  else
    fail "missing second Content-Length header"
  fi
else
  fail "missing Content-Length header on framed response"
fi

echo "=== 5. Tool 1: cortex_status (Live Astra + omega-immortal) ==="
OUT_STATUS="$(call_nl '{"jsonrpc":"2.0","id":10,"method":"tools/call","params":{"name":"cortex_status","arguments":{}}}')"
if printf '%s' "$OUT_STATUS" | jq -e --arg tip "$LIB_TIP_LIVE" --arg c5sha "$C5_SHA_PIN" '
  .result.isError == false
  and (.result.content[0].text | fromjson) as $d
  | $d.mode == "read-only"
  and $d.cell_library.tip == $tip
  and $d.cell_library.book_ids_lines >= 151
  and $d.cell_library.book_tsv_lines >= 151
  and $d.cell_library.witness_count >= 10
  and $d.cell_library.words_count >= 10
  and $d.cell_cxl.c5_cxl_count >= 5
  and $d.cell_cxl.c3_cxl_count >= 5
  and ($d.lattice_cortex.git_head | length) == 40
  and $d.manifest.entries >= 52
  and $d.manifest.c5_frozen_a_present == true
  and $d.manifest.c5_frozen_a_bytes == 1243815976
  and $d.manifest.c5_expected_sha256 == $c5sha
  and $d.omega_immortal.OMCR01.spec_present == true
  and $d.omega_immortal.OMUM01.spec_present == true
  and $d.omega_immortal.OMIA01.spec_present == true
' >/dev/null; then
  pass "cortex_status returns live tips, file counts, manifest metadata, and omega-immortal status"
else
  fail "cortex_status failed: $OUT_STATUS"
fi

echo "=== 6. Tool 2: cortex_list_records (Live Families, Proofs & CXNEUR01 Bindings) ==="
OUT_LIST="$(call_nl '{"jsonrpc":"2.0","id":11,"method":"tools/call","params":{"name":"cortex_list_records","arguments":{"kind":"CXNEUR01","limit":50}}}')"
if printf '%s' "$OUT_LIST" | jq -e --arg tip "$LIB_TIP_LIVE" '
  .result.isError == false
  and (.result.content[0].text | fromjson) as $d
  | $d.library_tip == $tip
  and $d.total_book_records >= 151
  and ($d.families | any(.semantic_id == "129c44d5e4e098faaa84d09dd7298b5e76030e345f17e55b3242b79bc1dd1769"))
  and ($d.lean_proofs | any(.record | contains("7c214fbb38309e9cbc7e9611a1af2f2b6eef8d6287ddfa0748b85afa9515970b")))
  and ($d.cxneur01_attachments | any(.name == "Z5P" and .checkpoint == "C5" and .neuron == 1229))
  and ($d.cxneur01_attachments | any(.name == "Z3P" and .checkpoint == "C3" and .neuron == 3612))
  and $d.returned_records >= 10
' >/dev/null; then
  pass "cortex_list_records exposes live mask-xor/v1, Lean proof, C5 N1229, and C3 N3612"
else
  fail "cortex_list_records failed: $OUT_LIST"
fi

echo "=== 7. Tool 3: cortex_get_semantic (Family, Semantic ID Prefix, Neuron, Proof Hash) ==="
OUT_FAM="$(call_nl '{"jsonrpc":"2.0","id":12,"method":"tools/call","params":{"name":"cortex_get_semantic","arguments":{"query":"mask-xor/v1","max_word_bindings":2}}}')"
if printf '%s' "$OUT_FAM" | jq -e '
  .result.isError == false
  and (.result.content[0].text | fromjson) as $d
  | $d.found == true
  and ($d.families | any(.record | contains("mask-xor/v1")))
  and ($d.distinguishing_witness | any(contains("At a=1, b=0, m=2")))
  and ($d.lean_proofs | any(.record | contains("Cortex.Continuity.split_is_mask")))
  and ($d.cxneur01_bindings | any(.neuron == 1229))
  and ($d.cxneur01_bindings | any(.neuron == 3612))
' >/dev/null; then
  pass "cortex_get_semantic(mask-xor/v1) returns meaning, distinguishing witness, Lean hash, and N1229+N3612 bindings"
else
  fail "cortex_get_semantic(mask-xor/v1) failed: $OUT_FAM"
fi

OUT_Z5P="$(call_nl '{"jsonrpc":"2.0","id":13,"method":"tools/call","params":{"name":"cortex_get_semantic","arguments":{"id":"906e6892","max_word_bindings":4}}}')"
if printf '%s' "$OUT_Z5P" | jq -e '
  .result.isError == false
  and (.result.content[0].text | fromjson) as $d
  | $d.found == true
  and $d.cxneur01_matches == 1
  and $d.cxneur01_bindings[0].name == "Z5P"
  and $d.cxneur01_bindings[0].checkpoint == "C5"
  and $d.cxneur01_bindings[0].neuron == 1229
  and $d.cxneur01_bindings[0].patch_sha256 == "d7e76f3e7cd3e9e25a3b7802eb7eccbb978da99339a766a2111248aa63b2f854"
  and $d.cxneur01_bindings[0].semantic_id == "906e6892c7c2afc8f1784394c7bfe9d4f8e22a858f5178e721df8fdebd96ca0a"
  and $d.cxneur01_bindings[0].word_bindings_total_rows == 2048
  and ($d.cxneur01_bindings[0].word_bindings_sample | length) == 4
' >/dev/null; then
  pass "cortex_get_semantic(906e6892) resolves Z5P C5 N1229 + 2048 live weight/bit rows"
else
  fail "cortex_get_semantic(906e6892) failed: $OUT_Z5P"
fi

OUT_N3612="$(call_nl '{"jsonrpc":"2.0","id":14,"method":"tools/call","params":{"name":"cortex_get_semantic","arguments":{"query":"N3612","max_word_bindings":2}}}')"
if printf '%s' "$OUT_N3612" | jq -e '
  .result.isError == false
  and (.result.content[0].text | fromjson) as $d
  | $d.found == true
  and $d.cxneur01_matches >= 5
  and ($d.cxneur01_bindings | any(.name == "Z3P" and .checkpoint == "C3" and .neuron == 3612 and .word_bindings_total_rows == 2048))
' >/dev/null; then
  pass "cortex_get_semantic(N3612) resolves all C3 N3612 patches including Z3P"
else
  fail "cortex_get_semantic(N3612) failed: $OUT_N3612"
fi

echo "=== 8. Tool 4: cortex_search (Live Library & Cortex Scopes) ==="
OUT_SR1="$(call_nl '{"jsonrpc":"2.0","id":15,"method":"tools/call","params":{"name":"cortex_search","arguments":{"query":"mask-xor/v1","scope":"library","limit":10}}}')"
if printf '%s' "$OUT_SR1" | jq -e '
  .result.isError == false
  and (.result.content[0].text | fromjson) as $d
  | $d.hit_count >= 1 and ($d.hits | any(.area == "cell/library" and .file == "book.tsv"))
' >/dev/null; then
  pass "cortex_search(mask-xor/v1, library) finds live book.tsv hit"
else
  fail "cortex_search library failed: $OUT_SR1"
fi

OUT_SR2="$(call_nl '{"jsonrpc":"2.0","id":16,"method":"tools/call","params":{"name":"cortex_search","arguments":{"query":"CXNEUR01","scope":"cortex","limit":5}}}')"
if printf '%s' "$OUT_SR2" | jq -e '
  .result.isError == false
  and (.result.content[0].text | fromjson) as $d
  | $d.hit_count >= 1 and ($d.hits | any(.area | startswith("lattice/cortex")))
' >/dev/null; then
  pass "cortex_search(CXNEUR01, cortex) finds live lattice/cortex hits"
else
  fail "cortex_search cortex failed: $OUT_SR2"
fi

echo "=== 9. Tool 5: cortex_verify_manifest (Full 52/52 library.sha + 1.2 GiB C5 frozen/A) ==="
OUT_VER="$(call_nl '{"jsonrpc":"2.0","id":17,"method":"tools/call","params":{"name":"cortex_verify_manifest","arguments":{}}}')"
if printf '%s' "$OUT_VER" | jq -e --arg c5sha "$C5_SHA_PIN" '
  .result.isError == false
  and (.result.content[0].text | fromjson) as $d
  | $d.verdict == "PASS"
  and $d.manifest_total >= 52
  and $d.manifest_passed == $d.manifest_total
  and $d.manifest_failed == 0
  and ($d.manifest_failures | length) == 0
  and $d.c5_frozen_a.verified == true
  and $d.c5_frozen_a.bytes == 1243815976
  and $d.c5_frozen_a.actual_sha256 == $c5sha
' >/dev/null; then
  pass "cortex_verify_manifest PASS (52/52 library.sha + 1.2 GiB C5 frozen/A bit-exact)"
else
  fail "cortex_verify_manifest failed: $OUT_VER"
fi

echo "=== 10. Negative Controls (Fail-Closed Hygiene) ==="
OUT_NEG_SR="$(call_nl '{"jsonrpc":"2.0","id":20,"method":"tools/call","params":{"name":"cortex_search","arguments":{"query":"zxqvplm_nonexistent_token_991827"}}}')"
if printf '%s' "$OUT_NEG_SR" | jq -e '
  .result.isError == false
  and (.result.content[0].text | fromjson) as $d
  | $d.hit_count == 0 and ($d.hits | length) == 0 and $d.files_scanned > 50
' >/dev/null; then
  pass "negative control: nonsense search returns 0 hits after scanning live files"
else
  fail "negative control nonsense search failed: $OUT_NEG_SR"
fi

OUT_NEG_ID="$(call_nl '{"jsonrpc":"2.0","id":21,"method":"tools/call","params":{"name":"cortex_get_semantic","arguments":{"query":"deadbeef00000000notfound"}}}')"
if printf '%s' "$OUT_NEG_ID" | jq -e '
  .result.isError == false
  and (.result.content[0].text | fromjson) as $d
  | $d.found == false and $d.matches == 0
' >/dev/null; then
  pass "negative control: unknown semantic ID returns clean found=false"
else
  fail "negative control unknown ID failed: $OUT_NEG_ID"
fi

OUT_NEG_TR1="$(call_nl '{"jsonrpc":"2.0","id":22,"method":"tools/call","params":{"name":"cortex_verify_manifest","arguments":{"manifest_path":"../../../etc/passwd"}}}')"
if printf '%s' "$OUT_NEG_TR1" | jq -e '.result.isError == true and ((.result.content[0].text | fromjson).error == "PATH_TRAVERSAL_REFUSED")' >/dev/null; then
  pass "negative control: ../ traversal in manifest_path refused"
else
  fail "negative control manifest ../ failed: $OUT_NEG_TR1"
fi

OUT_NEG_TR2="$(call_nl '{"jsonrpc":"2.0","id":23,"method":"tools/call","params":{"name":"cortex_verify_manifest","arguments":{"manifest_path":"/etc/passwd"}}}')"
if printf '%s' "$OUT_NEG_TR2" | jq -e '.result.isError == true and ((.result.content[0].text | fromjson).error == "PATH_TRAVERSAL_REFUSED")' >/dev/null; then
  pass "negative control: absolute out-of-root path /etc/passwd refused"
else
  fail "negative control absolute path failed: $OUT_NEG_TR2"
fi

OUT_NEG_TR3="$(call_nl '{"jsonrpc":"2.0","id":24,"method":"tools/call","params":{"name":"cortex_search","arguments":{"query":"../secret"}}}')"
if printf '%s' "$OUT_NEG_TR3" | jq -e '.result.isError == true and ((.result.content[0].text | fromjson).error == "PATH_TRAVERSAL_REFUSED")' >/dev/null; then
  pass "negative control: ../ in cortex_search refused"
else
  fail "negative control search ../ failed: $OUT_NEG_TR3"
fi

OUT_NEG_TR4="$(call_nl '{"jsonrpc":"2.0","id":25,"method":"tools/call","params":{"name":"cortex_get_semantic","arguments":{"query":"../secret"}}}')"
if printf '%s' "$OUT_NEG_TR4" | jq -e '.result.isError == true and ((.result.content[0].text | fromjson).error == "PATH_TRAVERSAL_REFUSED")' >/dev/null; then
  pass "negative control: ../ in cortex_get_semantic refused"
else
  fail "negative control get_semantic ../ failed: $OUT_NEG_TR4"
fi

OUT_NEG_JSON="$(call_nl '{malformed json without closing brace')"
if printf '%s' "$OUT_NEG_JSON" | jq -e '.jsonrpc == "2.0" and .id == null and .error.code == -32700' >/dev/null; then
  pass "negative control: malformed JSON returns clean JSON-RPC -32700 Parse error"
else
  fail "negative control malformed JSON failed: $OUT_NEG_JSON"
fi

OUT_NEG_CL="$(printf 'Content-Length: nope\r\n\r\n{}' | timeout 10s "$BIN")"
if printf '%s' "$OUT_NEG_CL" | grep -q '"code":-32700'; then
  pass "negative control: malformed Content-Length returns clean JSON-RPC -32700"
else
  fail "negative control malformed Content-Length failed: $OUT_NEG_CL"
fi

OUT_NEG_METH="$(call_nl '{"jsonrpc":"2.0","id":26,"method":"bogus/method","params":{}}')"
if printf '%s' "$OUT_NEG_METH" | jq -e '.id == 26 and .error.code == -32601' >/dev/null; then
  pass "negative control: unknown JSON-RPC method returns -32601"
else
  fail "negative control unknown method failed: $OUT_NEG_METH"
fi

OUT_NEG_TOOL="$(call_nl '{"jsonrpc":"2.0","id":27,"method":"tools/call","params":{"name":"nonexistent_tool","arguments":{}}}')"
if printf '%s' "$OUT_NEG_TOOL" | jq -e '.id == 27 and .error.code == -32602' >/dev/null; then
  pass "negative control: unknown tool name returns -32602"
else
  fail "negative control unknown tool failed: $OUT_NEG_TOOL"
fi

OUT_NEG_SC="$(call_nl '{"jsonrpc":"2.0","id":28,"method":"tools/call","params":{"name":"cortex_search","arguments":{"query":"mask","scope":"invalid_scope"}}}')"
if printf '%s' "$OUT_NEG_SC" | jq -e '.result.isError == true and ((.result.content[0].text | fromjson).error == "INVALID_SCOPE")' >/dev/null; then
  pass "negative control: invalid scope returns INVALID_SCOPE"
else
  fail "negative control invalid scope failed: $OUT_NEG_SC"
fi

echo "=== 11. Post-Test Immutable Verification (C5 & cell/library Untouched) ==="
C5_STAT_AFTER="$(stat -c '%s %Y %a' "$C5_PATH")"
LIB_STAT_AFTER="$(stat -c '%n %s %Y %a' "$ASTRA_ROOT/cell/library/"* | sort)"
if [ "$C5_STAT_BEFORE" = "$C5_STAT_AFTER" ]; then
  pass "C5 frozen/A stat (size/mtime/mode) completely untouched"
else
  fail "C5 frozen/A stat changed: before=[$C5_STAT_BEFORE] after=[$C5_STAT_AFTER]"
fi
if [ "$LIB_STAT_BEFORE" = "$LIB_STAT_AFTER" ]; then
  pass "cell/library/ files (size/mtime/mode) completely untouched"
else
  fail "cell/library/ stat changed during test"
fi
if (cd "$ASTRA_ROOT" && sha256sum -c cell/library.sha >/dev/null 2>&1); then
  pass "post-test cell/library.sha verified via sha256sum -c (all entries intact)"
else
  fail "post-test cell/library.sha verification failed"
fi

printf 'CORTEX_MCP_TESTS_SUMMARY pass=%d fail=%d\n' "$PASS" "$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
