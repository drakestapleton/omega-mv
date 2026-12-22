#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# A7 Qualification Gate: Independent 4-Way Manufacturing (CAST opcode=8)
# Realization 1: Pure Seeded OM-2 Linux AArch64 ELF (seed/ng/om4/artisan_cast_om2.om)
# Realization 2: Zero-Gradient 2-Layer ReLU Neural Circuit (seed/ng/om4/artisan_cast_neural.om)
# Realization 3: Open Verilog RTL + Yosys SAT Formal Equivalence (rtl/artisan_weave_ab*.v)
# Realization 4: Live Apple Silicon ARM64 Mach-O Cross-Target (macbook SSH)
# Realization 5: Native Zero-Lean OMEV01 Proof (seed/ng/om2/artisan_cast_proof.om + unforked Evidentia)
# Pure POSIX sh (zero Python, zero C, zero Node, zero Lean). Fail-closed across all A7 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
EV_DIR="${EVIDENTIA_DIR:-$HOME/workspace/omega-evidentia}"
EV_FE="$EV_DIR/build/evidentia_frontend"
EV_K="$EV_DIR/build/evidentia_kernel"

OM2_SRC="$ROOT/seed/ng/om4/artisan_cast_om2.om"
NEUR_SRC="$ROOT/seed/ng/om4/artisan_cast_neural.om"
PROOF_SRC="$ROOT/seed/ng/om2/artisan_cast_proof.om"
CHK_SRC="$ROOT/seed/ng/om4/artisan_spec_check.om"
CAP_EXEC_SRC="$ROOT/seed/ng/om4/cap_exec.om"

RTL_DUT="$ROOT/rtl/artisan_weave_ab.v"
RTL_MITER="$ROOT/rtl/artisan_weave_ab_miter.v"
RTL_NEG="$ROOT/rtl/artisan_weave_ab_neg.v"

EV_A7="$ROOT/docs/evidence/artisan-a7"
ESPEC_POS="$EV_A7/artisan_a7_cast.espec"
OMEV_POS="$EV_A7/artisan_a7_cast.omev"
ESPEC_NEG="$EV_A7/neg_broken_cast.espec"
GRID_TSV="$EV_A7/cast_64_grid.tsv"
CAP_OMAR="$EV_A7/cast_weave_ab.omar"
CAP_OM4C="$EV_A7/cast_weave_ab.om4c"
MAC_LOG="$EV_A7/mac_arm64_repro.txt"
RTL_LOG="$EV_A7/rtl_yosys_sat.txt"
RECEIPT_MD="$EV_A7/A7_RECEIPT.md"
SUMS_FILE="$EV_A7/SHA256SUMS.txt"

TMPDIR_A7="$(mktemp -d "${TMPDIR:-/tmp}/omega_a7_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_A7"' EXIT INT TERM

fail() {
  printf 'A7_GATE_FAIL: %s\n' "$1" >&2
  exit 1
}

expect_rc() {
  exp="$1"
  shift
  set +e
  "$@" >/dev/null 2>&1
  got="$?"
  set -e
  if [ "$got" -ne "$exp" ]; then
    fail "expected rc=$exp got rc=$got for: $*"
  fi
}

# 1. Zero forbidden .c/.h/.py/.js files & pinned omc/LICENSE SHA-256 intact
FORBIDDEN="$(find "$ROOT/seed/ng/om2" "$ROOT/seed/ng/om4" "$ROOT/tests/artisan" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.js' \) 2>/dev/null || true)"
[ -z "$FORBIDDEN" ] || fail "forbidden C/Python/JS files found: $FORBIDDEN"
ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
[ "$ACTUAL_OMC_SHA" = "$PINNED_OMC_SHA" ] || fail "seed/out/omc SHA-256 mismatch"
ACTUAL_LIC_SHA="$(shasum -a 256 "$ROOT/LICENSE" | awk '{print $1}')"
[ "$ACTUAL_LIC_SHA" = "$PINNED_LICENSE_SHA" ] || fail "LICENSE SHA-256 mismatch"
printf '[1/10] PASS: zero forbidden C/Py/JS files and pinned omc/LICENSE intact\n'

# 2. omega-inspector strict scan CLEAN on all 3 new A7 .om files
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
for src in "$OM2_SRC" "$NEUR_SRC" "$PROOF_SRC"; do
  SCAN_JSON="$("$INSPECTOR" scan --strict --json "$src")" || fail "omega-inspector failed on $src"
  for pat in \
    '"rc":0' \
    '"verdict":"CLEAN"' \
    '"reg_over":0' \
    '"spill_regs":0' \
    '"param_over6":0' \
    '"decl_after_fn":0' \
    '"nested_new":0' \
    '"long_ident":0' \
    '"eager_bounds":0' \
    '"unbounded_while":0' \
    '"witt_xor_guard":0' \
    '"call_cycles":0' \
    '"zeon_retry_trap":0' \
    '"err16_syntax":0' \
    '"err11_ambig":0' \
    '"err9_params":0' \
    '"err25_target":0'
  do
    case "$SCAN_JSON" in
      *"$pat"*) ;;
      *) fail "omega-inspector check failed ($pat) on $src: $SCAN_JSON" ;;
    esac
  done
done
printf '[2/10] PASS: omega-inspector --strict CLEAN on artisan_cast_om2.om, artisan_cast_neural.om, and artisan_cast_proof.om\n'

# 3. Compile Realization 1 (OM-2 ELF), Realization 2 (Neural ReLU), Proof Generator, and Validators via pinned omc
OM2_BIN="$TMPDIR_A7/artisan_cast_om2"
NEUR_BIN="$TMPDIR_A7/artisan_cast_neural"
PROOF_BIN="$TMPDIR_A7/artisan_cast_proof"
CHK_BIN="$TMPDIR_A7/artisan_spec_check"
CAPX_BIN="$TMPDIR_A7/cap_exec"
timeout --kill-after=10s 60s "$OMC" < "$OM2_SRC" > "$OM2_BIN" || fail "omc failed on $OM2_SRC"
timeout --kill-after=10s 60s "$OMC" < "$NEUR_SRC" > "$NEUR_BIN" || fail "omc failed on $NEUR_SRC"
timeout --kill-after=10s 60s "$OMC" < "$PROOF_SRC" > "$PROOF_BIN" || fail "omc failed on $PROOF_SRC"
timeout --kill-after=10s 60s "$OMC" < "$CHK_SRC" > "$CHK_BIN" || fail "omc failed on $CHK_SRC"
timeout --kill-after=10s 60s "$OMC" < "$CAP_EXEC_SRC" > "$CAPX_BIN" || fail "omc failed on $CAP_EXEC_SRC"
chmod +x "$OM2_BIN" "$NEUR_BIN" "$PROOF_BIN" "$CHK_BIN" "$CAPX_BIN"
LINUX_OM2_SHA="$(shasum -a 256 "$OM2_BIN" | awk '{print $1}')"
LINUX_NEUR_SHA="$(shasum -a 256 "$NEUR_BIN" | awk '{print $1}')"
printf '[3/10] PASS: compiled A7 realizations and validators via pinned seed/out/omc\n'

# 4. Run Realization 1 (Linux ELF) & Realization 2 (Zero-Gradient ReLU Neural Circuit), verify bit-exact capsules & negative controls
OM2_OUT="$("$OM2_BIN" --selftest)" || fail "artisan_cast_om2 --selftest failed"
NEUR_OUT="$("$NEUR_BIN" --selftest)" || fail "artisan_cast_neural --selftest failed"
case "$OM2_OUT" in
  *'ARTISAN_A7_CAST_OM2_PASS states=64 idemp=64/64 wit44=(-1,0) wit24=(-2,0) grid_fnv64=0xc77a46a045dc5317 om4c_fnv64=0xfbc70e4072c8cc29 omar_fnv64=0x519f866997ebab77'*) ;;
  *) fail "unexpected artisan_cast_om2 output: $OM2_OUT" ;;
esac
case "$NEUR_OUT" in
  *'ARTISAN_A7_CAST_NEURAL_PASS states=64 parity=64/64 idemp=64/64 wit44=(-1,0) wit24=(-2,0) grid_fnv64=0xc77a46a045dc5317 om4c_fnv64=0xfbc70e4072c8cc29 omar_fnv64=0x519f866997ebab77'*) ;;
  *) fail "unexpected artisan_cast_neural output: $NEUR_OUT" ;;
esac

OUT_OM2="$TMPDIR_A7/om2_out"
mkdir -p "$OUT_OM2"
"$OM2_BIN" --emit "$OUT_OM2" >/dev/null || fail "artisan_cast_om2 --emit failed"
"$NEUR_BIN" --emit-caps "$TMPDIR_A7/neur.omar" "$TMPDIR_A7/neur.om4c" >/dev/null || fail "artisan_cast_neural --emit-caps failed"

[ "$(wc -c < "$OUT_OM2/cast_weave_ab.omar" | tr -d ' ')" = "128" ] || fail "OMAR01 size != 128"
[ "$(wc -c < "$OUT_OM2/cast_weave_ab.om4c" | tr -d ' ')" = "128" ] || fail "OM4C01 size != 128"
[ "$(wc -l < "$OUT_OM2/cast_64_grid.tsv" | tr -d ' ')" = "65" ] || fail "cast_64_grid.tsv lines != 65"

cmp -s "$OUT_OM2/cast_weave_ab.omar" "$TMPDIR_A7/neur.omar" || fail "OMAR01 mismatch between Linux OM-2 and Neural ReLU"
cmp -s "$OUT_OM2/cast_weave_ab.om4c" "$TMPDIR_A7/neur.om4c" || fail "OM4C01 mismatch between Linux OM-2 and Neural ReLU"
cmp -s "$OUT_OM2/cast_weave_ab.omar" "$CAP_OMAR" || fail "OMAR01 differs from committed $CAP_OMAR"
cmp -s "$OUT_OM2/cast_weave_ab.om4c" "$CAP_OM4C" || fail "OM4C01 differs from committed $CAP_OM4C"
cmp -s "$OUT_OM2/cast_64_grid.tsv" "$GRID_TSV" || fail "cast_64_grid.tsv differs from committed $GRID_TSV"

V_OMAR="$("$CHK_BIN" --verify-omar "$OUT_OM2/cast_weave_ab.omar")" || fail "artisan_spec_check --verify-omar failed"
case "$V_OMAR" in
  *'OMAR01_VERIFY_OK bytes=128 op=8 obs=183 wit=47 ret=15'*) ;;
  *) fail "unexpected --verify-omar output: $V_OMAR" ;;
esac
V_OM4C="$("$CAPX_BIN" --verify-om4c "$OUT_OM2/cast_weave_ab.om4c")" || fail "cap_exec --verify-om4c failed"
case "$V_OM4C" in
  *'OM4C01_VERIFY_OK bytes=128 obs=183 evidence=2 claim=2'*) ;;
  *) fail "unexpected --verify-om4c output: $V_OM4C" ;;
esac

# Negative controls: --neg-neural-mutate (rc=75), 1-byte tampered OMAR01 (rc=73), 1-byte tampered OM4C01 (rc=61)
expect_rc 75 "$NEUR_BIN" --neg-neural-mutate
cp "$OUT_OM2/cast_weave_ab.omar" "$TMPDIR_A7/bad.omar"
printf '\377' | dd of="$TMPDIR_A7/bad.omar" bs=1 seek=52 count=1 conv=notrunc 2>/dev/null
expect_rc 73 "$CHK_BIN" --verify-omar "$TMPDIR_A7/bad.omar"
cp "$OUT_OM2/cast_weave_ab.om4c" "$TMPDIR_A7/bad.om4c"
printf '\377' | dd of="$TMPDIR_A7/bad.om4c" bs=1 seek=44 count=1 conv=notrunc 2>/dev/null
expect_rc 61 "$CAPX_BIN" --verify-om4c "$TMPDIR_A7/bad.om4c"
printf '[4/10] PASS: Linux ELF & Neural ReLU bit-exact OMAR01(op=8)+OM4C01 verified + neg controls (rc=75/73/61)\n'

# 5. Realization 3: Open Verilog RTL (verilator, iverilog, yosys synth + formal SAT PASS + 1-gate mutated SAT FAIL)
[ -f "$RTL_DUT" ] || fail "missing $RTL_DUT"
[ -f "$RTL_MITER" ] || fail "missing $RTL_MITER"
[ -f "$RTL_NEG" ] || fail "missing $RTL_NEG"
VER_ERR="$(timeout --kill-after=10s 60s verilator --lint-only -Wall "$RTL_DUT" 2>&1)"
[ -z "$VER_ERR" ] || fail "verilator emitted warnings/errors: $VER_ERR"
IV_ERR="$(timeout --kill-after=10s 60s iverilog -g2005 -Wall -o "$TMPDIR_A7/a7_rtl.vvp" "$RTL_DUT" "$RTL_MITER" 2>&1)"
[ -z "$IV_ERR" ] || fail "iverilog emitted warnings/errors: $IV_ERR"

timeout --kill-after=10s 60s yosys -p "read_verilog $RTL_DUT; synth -top artisan_weave_ab; stat" > "$TMPDIR_A7/yosys_synth.log" 2>&1 \
  || fail "yosys synth failed on $RTL_DUT"
CELLS="$(awk '/Number of cells:/ {v=$4} END {print v}' "$TMPDIR_A7/yosys_synth.log")"
[ -n "$CELLS" ] && [ "$CELLS" -gt 0 ] || fail "invalid yosys cell count: '$CELLS'"

timeout --kill-after=10s 60s yosys -p "read_verilog $RTL_DUT $RTL_MITER; hierarchy -check -top artisan_weave_ab_miter; proc; opt; flatten; sat -prove equiv 1 -verify" > "$TMPDIR_A7/yosys_pos.log" 2>&1 \
  || fail "yosys SAT positive proof failed"
grep -q 'SAT proof finished - no model found: SUCCESS!' "$TMPDIR_A7/yosys_pos.log" \
  || fail "missing Yosys SAT SUCCESS marker"

set +e
timeout --kill-after=10s 60s yosys -p "read_verilog $RTL_DUT $RTL_NEG; hierarchy -check -top artisan_weave_ab_neg_miter; proc; opt; flatten; sat -prove equiv 1 -verify" > "$TMPDIR_A7/yosys_neg.log" 2>&1
NEG_SAT_RC="$?"
set -e
[ "$NEG_SAT_RC" -ne 0 ] || fail "yosys SAT failed to catch 1-gate mutation in $RTL_NEG"
grep -q 'proof did fail' "$TMPDIR_A7/yosys_neg.log" || fail "expected Yosys SAT proof-did-fail message on $RTL_NEG"
printf '[5/10] PASS: Realization 3 Open RTL verified (verilator=0w, iverilog=0w, yosys=%s cells, SAT=SUCCESS, neg_mut=FAIL rc=%s)\n' "$CELLS" "$NEG_SAT_RC"

# 6. Realization 4: Live Apple Silicon ARM64 Mach-O cross-compile, execute & bit-exact capsule parity
MAC_TMP="/tmp/artisan-a7-gate-$$"
timeout --kill-after=10s 60s ssh -o BatchMode=yes -o ConnectTimeout=5 macbook "rm -rf '$MAC_TMP' && mkdir -p '$MAC_TMP'" \
  || fail "live SSH to macbook failed"
(printf 'target a64macos\n'; cat "$OM2_SRC") | timeout --kill-after=10s 60s ssh -o BatchMode=yes -o ConnectTimeout=5 macbook \
  "~/.local/bin/omc > '$MAC_TMP/artisan_cast_om2_mac' && chmod +x '$MAC_TMP/artisan_cast_om2_mac' && codesign --force --sign - '$MAC_TMP/artisan_cast_om2_mac'" \
  || fail "Mac Mach-O compile/codesign failed for artisan_cast_om2.om"
(printf 'target a64macos\n'; cat "$NEUR_SRC") | timeout --kill-after=10s 60s ssh -o BatchMode=yes -o ConnectTimeout=5 macbook \
  "~/.local/bin/omc > '$MAC_TMP/artisan_cast_neural_mac' && chmod +x '$MAC_TMP/artisan_cast_neural_mac' && codesign --force --sign - '$MAC_TMP/artisan_cast_neural_mac'" \
  || fail "Mac Mach-O compile/codesign failed for artisan_cast_neural.om"

MAC_RUN="$(timeout --kill-after=10s 60s ssh -o BatchMode=yes -o ConnectTimeout=5 macbook "
set -eu
echo \"UNAME_M=\$(uname -m)\"
echo \"MAC_OM2_SHA=\$(LC_ALL=C shasum -a 256 '$MAC_TMP/artisan_cast_om2_mac' | awk '{print \$1}')\"
echo \"MAC_NEUR_SHA=\$(LC_ALL=C shasum -a 256 '$MAC_TMP/artisan_cast_neural_mac' | awk '{print \$1}')\"
'$MAC_TMP/artisan_cast_om2_mac' --emit-caps '$MAC_TMP/mac_om2.omar' '$MAC_TMP/mac_om2.om4c'
'$MAC_TMP/artisan_cast_neural_mac' --emit-caps '$MAC_TMP/mac_neur.omar' '$MAC_TMP/mac_neur.om4c'
set +e
'$MAC_TMP/artisan_cast_neural_mac' --neg-neural-mutate >/dev/null 2>&1
echo \"MAC_NEG_RC=\$?\"
set -e
")" || fail "live Mac ARM64 execution failed"

timeout --kill-after=10s 60s scp -q -o BatchMode=yes -o ConnectTimeout=5 "macbook:$MAC_TMP/mac_om2.omar" "$TMPDIR_A7/mac_om2.omar" || fail "scp mac_om2.omar failed"
timeout --kill-after=10s 60s scp -q -o BatchMode=yes -o ConnectTimeout=5 "macbook:$MAC_TMP/mac_om2.om4c" "$TMPDIR_A7/mac_om2.om4c" || fail "scp mac_om2.om4c failed"
timeout --kill-after=10s 60s scp -q -o BatchMode=yes -o ConnectTimeout=5 "macbook:$MAC_TMP/mac_neur.omar" "$TMPDIR_A7/mac_neur.omar" || fail "scp mac_neur.omar failed"
timeout --kill-after=10s 60s scp -q -o BatchMode=yes -o ConnectTimeout=5 "macbook:$MAC_TMP/mac_neur.om4c" "$TMPDIR_A7/mac_neur.om4c" || fail "scp mac_neur.om4c failed"
timeout --kill-after=10s 60s ssh -o BatchMode=yes -o ConnectTimeout=5 macbook "rm -rf '$MAC_TMP'" >/dev/null 2>&1 || true

MAC_ARCH="$(printf '%s\n' "$MAC_RUN" | sed -n 's/^UNAME_M=//p')"
MAC_OM2_SHA="$(printf '%s\n' "$MAC_RUN" | sed -n 's/^MAC_OM2_SHA=//p')"
MAC_NEUR_SHA="$(printf '%s\n' "$MAC_RUN" | sed -n 's/^MAC_NEUR_SHA=//p')"
MAC_NEG_RC="$(printf '%s\n' "$MAC_RUN" | sed -n 's/^MAC_NEG_RC=//p')"
[ "$MAC_ARCH" = "arm64" ] || fail "expected Mac arm64 arch, got '$MAC_ARCH'"
[ -n "$MAC_OM2_SHA" ] && [ "$MAC_OM2_SHA" != "$LINUX_OM2_SHA" ] || fail "Mac Mach-O SHA must differ from Linux ELF SHA"
[ -n "$MAC_NEUR_SHA" ] && [ "$MAC_NEUR_SHA" != "$LINUX_NEUR_SHA" ] || fail "Mac Neural Mach-O SHA must differ from Linux Neural ELF SHA"
[ "$MAC_NEG_RC" = "75" ] || fail "Mac --neg-neural-mutate expected rc=75, got '$MAC_NEG_RC'"

cmp -s "$OUT_OM2/cast_weave_ab.omar" "$TMPDIR_A7/mac_om2.omar" || fail "OMAR01 mismatch Linux ELF vs Mac Mach-O OM2"
cmp -s "$OUT_OM2/cast_weave_ab.om4c" "$TMPDIR_A7/mac_om2.om4c" || fail "OM4C01 mismatch Linux ELF vs Mac Mach-O OM2"
cmp -s "$OUT_OM2/cast_weave_ab.omar" "$TMPDIR_A7/mac_neur.omar" || fail "OMAR01 mismatch Linux ELF vs Mac Mach-O Neural"
cmp -s "$OUT_OM2/cast_weave_ab.om4c" "$TMPDIR_A7/mac_neur.om4c" || fail "OM4C01 mismatch Linux ELF vs Mac Mach-O Neural"
printf '[6/10] PASS: Realization 4 live Apple Silicon ARM64 Mach-O verified (distinct binaries, bit-exact OMAR01+OM4C01, neg rc=75)\n'

# 7. Native Zero-Lean OMEV01 proof emission & verification via unforked Evidentia
[ -x "$EV_FE" ] || fail "missing unforked evidentia_frontend at $EV_FE"
[ -x "$EV_K" ] || fail "missing unforked evidentia_kernel at $EV_K"

P_ST="$("$PROOF_BIN" --selftest)" || fail "artisan_cast_proof --selftest failed"
case "$P_ST" in
  *'ARTISAN_A7_PROOF_PASS checks=6/6 states=64 spec_eq_neur=64/64 idemp=64/64 i8_bounds=64/64 defs=13 thms=64'*) ;;
  *) fail "unexpected artisan_cast_proof --selftest output: $P_ST" ;;
esac

GEN_ESPEC="$TMPDIR_A7/artisan_a7_cast.espec"
GEN_OMEV="$TMPDIR_A7/artisan_a7_cast.omev"
GEN_LEAN="$TMPDIR_A7/artisan_a7_cast_unused.lean"
"$PROOF_BIN" --emit "$GEN_ESPEC" >/dev/null || fail "artisan_cast_proof --emit failed"
cmp -s "$GEN_ESPEC" "$ESPEC_POS" || fail "re-emitted artisan_a7_cast.espec differs from committed $ESPEC_POS"

FE_OUT="$(timeout --kill-after=10s 60s "$EV_FE" emit "$GEN_ESPEC" "$GEN_OMEV" "$GEN_LEAN")" || fail "evidentia_frontend emit failed"
case "$FE_OUT" in
  *'EVIDENTIA_FRONTEND_EMIT: PASS defs=13 thms=64'*) ;;
  *) fail "unexpected evidentia_frontend emit output: $FE_OUT" ;;
esac
cmp -s "$GEN_OMEV" "$OMEV_POS" || fail "re-emitted artisan_a7_cast.omev differs from committed $OMEV_POS"

K_OUT="$(timeout --kill-after=10s 60s "$EV_K" --verify "$GEN_OMEV")" || fail "evidentia_kernel --verify failed"
case "$K_OUT" in
  *'EVIDENTIA_KERNEL_VERIFY: PASS thms=64'*'used_axioms=NONE'*) ;;
  *) fail "unexpected evidentia_kernel --verify output: $K_OUT" ;;
esac

DUAL_OUT="$(timeout --kill-after=10s 60s "$EV_FE" verify-dual "$GEN_ESPEC" "$GEN_OMEV" "$GEN_LEAN" --no-lean --kernel "$EV_K")" || fail "verify-dual --no-lean failed"
case "$DUAL_OUT" in
  *'EVIDENTIA_VERIFIED_ONLY defs=13 thms=64 kernel_rc=0 lean_checked=0'*) ;;
  *) fail "unexpected verify-dual --no-lean output: $DUAL_OUT" ;;
esac
printf '[7/10] PASS: unforked evidentia_kernel verified 64/64 A7 CAST theorems (used_axioms=NONE, lean_checked=0)\n'

# 8. Native OMEV01 broken-model negative control (rc=76) + 1-bit tamper (rc=74)
GEN_NEG="$TMPDIR_A7/neg_broken_cast.espec"
"$PROOF_BIN" --neg-broken-cast "$GEN_NEG" >/dev/null || fail "--neg-broken-cast emit failed"
cmp -s "$GEN_NEG" "$ESPEC_NEG" || fail "re-emitted neg_broken_cast.espec differs from committed $ESPEC_NEG"
timeout --kill-after=10s 60s "$EV_FE" emit "$GEN_NEG" "$TMPDIR_A7/neg.omev" "$TMPDIR_A7/neg.lean" >/dev/null || fail "neg emit failed"
expect_rc 76 "$EV_K" --verify "$TMPDIR_A7/neg.omev"

cp "$GEN_OMEV" "$TMPDIR_A7/tampered.omev"
printf '\377' | dd of="$TMPDIR_A7/tampered.omev" bs=1 seek=64 count=1 conv=notrunc 2>/dev/null
expect_rc 74 "$EV_K" --verify "$TMPDIR_A7/tampered.omev"
printf '[8/10] PASS: OMEV01 negative controls refused (neg_broken_cast rc=76, 1-bit tamper rc=74)\n'

# 9. Zero em/en dashes in A7 docs & RTL, and SHA256SUMS.txt 100% verified from repo root
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
[ -f "$MAC_LOG" ] || fail "missing $MAC_LOG"
[ -f "$RTL_LOG" ] || fail "missing $RTL_LOG"
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
for f in "$OM2_SRC" "$NEUR_SRC" "$PROOF_SRC" "$RTL_DUT" "$RTL_MITER" "$RTL_NEG" "$RECEIPT_MD" "$MAC_LOG" "$RTL_LOG"; do
  if LC_ALL=C grep -q "$EN_DASH" "$f" || LC_ALL=C grep -q "$EM_DASH" "$f"; then
    fail "em/en dash detected in $f"
  fi
done
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a7/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a7/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt verification failed"; }
printf '[9/10] PASS: zero em/en dashes and SHA256SUMS.txt 100%% verified from repo root\n'

# 10. Zero-regression re-run of Milestone A0, A1, A2, and A6 gates
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a0.sh" >/dev/null || fail "gate_a0.sh regression detected"
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a1.sh" >/dev/null || fail "gate_a1.sh regression detected"
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a2.sh" >/dev/null || fail "gate_a2.sh regression detected"
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a6.sh" >/dev/null || fail "gate_a6.sh regression detected"
printf '[10/10] PASS: tests/artisan/gate_a0.sh, gate_a1.sh, gate_a2.sh, and gate_a6.sh zero-regression PASS\n'

printf 'A7_GATE_PASS checks=10/10 realizations=4/4 yosys_cells=%s\n' "$CELLS"
