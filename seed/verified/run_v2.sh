#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/verified/run_v2.sh: Fail-closed pure-Omega build & verification runner for omc_v2.
# Compiles omc_v2 (2x bit-exact), test_v2 (2x bit-exact), unmodified seed/rv64/rv64_sim.om,
# unmodified seed/ng/ngcheck.om, and a build-local ref runner around unmodified ngcheck_core.om.
# Runs omega-inspector strict scans, ngcheck_core parity + real ngcheck_core.oir round-trip,
# full test_v2 suite cross-checked against unmodified ngcheck & rv64_sim, CLI BCE & W^X checks,
# and 5 deliberate mutation self-checks (bounds, wrap-around, alias, linear tok, origin-0 fact).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$ROOT"

ARCH=$(uname -m)
case "$ARCH" in
  x86_64|amd64)
    OMC="${OMC:-$ROOT/seed/out/omc-x86_64}"
    TARGET_PREFIX="target x86linux"
    HOST_DESC="x86_64 (target x86linux)"
    ;;
  aarch64|arm64)
    OMC="${OMC:-$ROOT/seed/out/omc}"
    TARGET_PREFIX=""
    HOST_DESC="aarch64 (native a64linux)"
    ;;
  *)
    printf 'run_v2.sh: unsupported host architecture: %s\n' "$ARCH" >&2
    exit 3
    ;;
esac

if [ ! -x "$OMC" ]; then
  printf 'run_v2.sh: native seeded compiler not found: %s\n' "$OMC" >&2
  exit 3
fi

INSPECTOR="${OMEGA_INSPECTOR:-/home/drakestapleton/.local/bin/omega-inspector}"
OUT="$ROOT/build/verified/v2"
CASES="$OUT/cases"
CLI="$OUT/cli"
MUT="$OUT/mut"
rm -rf "$CASES" "$CLI" "$MUT"
mkdir -p "$OUT" "$CASES" "$CLI" "$MUT"

sha_of() {
  sha256sum "$1" | awk '{print $1}'
}

compile_om() {
  src_file="$1"
  out_bin="$2"
  err_file="${out_bin}.err"
  if [ -n "$TARGET_PREFIX" ]; then
    { printf '%s\n' "$TARGET_PREFIX"; cat "$src_file"; } | timeout --kill-after=10s 120s "$OMC" > "$out_bin" 2> "$err_file"
  else
    timeout --kill-after=10s 120s "$OMC" < "$src_file" > "$out_bin" 2> "$err_file"
  fi
  chmod 755 "$out_bin"
  rm -f "$err_file"
}

compile_test_v2() {
  src_v2="$1"
  out_bin="$2"
  err_file="${out_bin}.err"
  if [ -n "$TARGET_PREFIX" ]; then
    {
      printf '%s\n' "$TARGET_PREFIX"
      sed '/^note === CLI_MAIN_BEGIN ===/,$d' "$src_v2"
      sed '/^om2$/d' "$ROOT/seed/verified/test_v2.om"
    } | timeout --kill-after=10s 120s "$OMC" > "$out_bin" 2> "$err_file"
  else
    {
      sed '/^note === CLI_MAIN_BEGIN ===/,$d' "$src_v2"
      sed '/^om2$/d' "$ROOT/seed/verified/test_v2.om"
    } | timeout --kill-after=10s 120s "$OMC" > "$out_bin" 2> "$err_file"
  fi
  chmod 755 "$out_bin"
  rm -f "$err_file"
}

printf '=== seed/verified/run_v2.sh (%s) ===\n' "$HOST_DESC"
printf 'compiler: %s (sha256=%s)\n' "$OMC" "$(sha_of "$OMC")"

# 1. Policy check: standalone Pure Omega/Lean files under seed/verified/
BAD_FILES=$(find "$ROOT/seed/verified" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.rs' -o -name '*.lean' \) | wc -l)
if [ "$BAD_FILES" -ne 0 ]; then
  printf 'FAIL: forbidden source files found under seed/verified/\n' >&2
  exit 1
fi
printf '1. policy check (0 C/Python/Rust/Lean in seed/verified/): PASS\n'

# 2. 2x bit-exact reproducibility for omc_v2 and test_v2
compile_om "$ROOT/seed/verified/omc_v2.om" "$OUT/omc_v2_a"
compile_om "$ROOT/seed/verified/omc_v2.om" "$OUT/omc_v2_b"
SHA_A=$(sha_of "$OUT/omc_v2_a")
SHA_B=$(sha_of "$OUT/omc_v2_b")
if [ "$SHA_A" != "$SHA_B" ]; then
  printf 'FAIL: omc_v2 non-reproducible (%s vs %s)\n' "$SHA_A" "$SHA_B" >&2
  exit 1
fi
mv -f "$OUT/omc_v2_a" "$OUT/omc_v2"
rm -f "$OUT/omc_v2_b"

compile_test_v2 "$ROOT/seed/verified/omc_v2.om" "$OUT/test_v2_a"
compile_test_v2 "$ROOT/seed/verified/omc_v2.om" "$OUT/test_v2_b"
TSHA_A=$(sha_of "$OUT/test_v2_a")
TSHA_B=$(sha_of "$OUT/test_v2_b")
if [ "$TSHA_A" != "$TSHA_B" ]; then
  printf 'FAIL: test_v2 non-reproducible (%s vs %s)\n' "$TSHA_A" "$TSHA_B" >&2
  exit 1
fi
mv -f "$OUT/test_v2_a" "$OUT/test_v2"
rm -f "$OUT/test_v2_b"
printf '2. 2x bit-exact build: omc_v2=%s test_v2=%s PASS\n' "$SHA_A" "$TSHA_A"

# 3. Compile unmodified rv64_sim.om, unmodified ngcheck.om, and ngcheck_core ref runner
compile_om "$ROOT/seed/rv64/rv64_sim.om" "$OUT/rv64_sim"
{
  if [ -n "$TARGET_PREFIX" ]; then printf '%s\n' "$TARGET_PREFIX"; fi
  cat "$ROOT/seed/ng/sha256.om" "$ROOT/seed/ng/ngcheck.om" "$ROOT/seed/ng/ngcheck_core.om"
} | timeout --kill-after=10s 120s "$OMC" > "$OUT/ngcheck" 2> "$OUT/ngcheck.err"
chmod 755 "$OUT/ngcheck"
rm -f "$OUT/ngcheck.err"

{
  if [ -n "$TARGET_PREFIX" ]; then printf '%s\n' "$TARGET_PREFIX"; fi
  printf 'om2\n'
  cat "$ROOT/seed/ng/ngcheck_core.om"
  cat <<'OMEOF'
fn main to int
  if ne ngc_pow2_nz 0 0
    ret 1
  end
  if ne ngc_pow2_nz 1 1
    ret 2
  end
  if ne ngc_pow2_nz 64 1
    ret 3
  end
  if ne ngc_pow2_nz 63 0
    ret 4
  end
  if ne ngc_vec_size_ok 4 8 1
    ret 5
  end
  if ne ngc_vec_size_ok 5 13 0
    ret 6
  end
  if ne ngc_ref_ac_sp 2 0 13
    ret 7
  end
  if ne ngc_ref_ac_sp 1 3 16
    ret 8
  end
  if ne ngc_frg_dims 3 8 8 8 13
    ret 9
  end
  if ne ngc_frg_dims 0 257 8 8 16
    ret 10
  end
  if ne ngc_dom_ok 1 10 2 5 1
    ret 11
  end
  if ne ngc_dom_ok 2 5 1 10 0
    ret 12
  end
  if ne ngc_ccode 74 2
    ret 13
  end
  if ne ngc_ccode 77 7
    ret 14
  end
  if ne ngc_ccode 78 5
    ret 15
  end
  if ne ngc_ccode 79 3
    ret 16
  end
  if ne ngc_ccode 80 3
    ret 17
  end
  if ne ngc_ccode 81 4
    ret 18
  end
  if ne ngc_fuel_bounds 3 10 5 4
    ret 19
  end
  if ne ngc_fuel_bounds 0 10 0 0
    ret 20
  end
  ret 0
end
OMEOF
} | timeout --kill-after=10s 120s "$OMC" > "$OUT/ngc_ref" 2> "$OUT/ngc_ref.err"
chmod 755 "$OUT/ngc_ref"
rm -f "$OUT/ngc_ref.err"
timeout --kill-after=10s 60s "$OUT/ngc_ref"
printf '3. unmodified helpers built: rv64_sim=%s ngcheck=%s ngc_ref=PASS\n' "$(sha_of "$OUT/rv64_sim")" "$(sha_of "$OUT/ngcheck")"

# 4. omega-inspector strict scan on omc_v2.om and test_v2.om
if [ -x "$INSPECTOR" ]; then
  INSP_V2=$("$INSPECTOR" scan --strict --json "$ROOT/seed/verified/omc_v2.om")
  INSP_T2=$("$INSPECTOR" scan --strict --json "$ROOT/seed/verified/test_v2.om")
  printf '4a. inspector omc_v2.om: %s\n' "$INSP_V2"
  printf '4b. inspector test_v2.om: %s\n' "$INSP_T2"
  for J in "$INSP_V2" "$INSP_T2"; do
    case "$J" in
      *'"rc":0'*'"decl_after_fn":0'*'"unbounded_while":0'*'"err16_syntax":0'*'"err11_ambig":0'*'"err9_params":0'*'"err25_target":0'*) ;;
      *)
        printf 'FAIL: omega-inspector strict check failed: %s\n' "$J" >&2
        exit 1
        ;;
    esac
  done
else
  printf '4. inspector: NOT_RUN (binary not found)\n'
fi

# 5. omc_v2 selftest & ngcheck_core parity + real ngcheck_core.oir round-trip
timeout --kill-after=10s 60s "$OUT/omc_v2" selftest
timeout --kill-after=10s 60s "$OUT/omc_v2" ngc-check
NGC_OIR="$ROOT/seed/ng/artifacts/ngcheck_core.oir"
NGC_REF_OUT=$(timeout --kill-after=10s 60s "$OUT/ngcheck" < "$NGC_OIR")
NGC_V2_OUT=$(timeout --kill-after=10s 60s "$OUT/omc_v2" check-ir "$NGC_OIR")
if [ "$NGC_REF_OUT" != "$NGC_V2_OUT" ]; then
  printf 'FAIL: ngcheck_core.oir ACCEPT mismatch: ref=[%s] v2=[%s]\n' "$NGC_REF_OUT" "$NGC_V2_OUT" >&2
  exit 1
fi
timeout --kill-after=10s 60s "$OUT/omc_v2" roundtrip-ir "$NGC_OIR" "$OUT/ngcheck_core_rt.oir"
NGC_ORIG_SHA=$(sha_of "$NGC_OIR")
NGC_RT_SHA=$(sha_of "$OUT/ngcheck_core_rt.oir")
if [ "$NGC_ORIG_SHA" != "$NGC_RT_SHA" ]; then
  printf 'FAIL: ngcheck_core.oir round-trip SHA mismatch (%s vs %s)\n' "$NGC_ORIG_SHA" "$NGC_RT_SHA" >&2
  exit 1
fi
printf '5. ngcheck_core.oir parity + bit-exact round-trip: %s PASS\n' "$NGC_RT_SHA"

# 6. Run test_v2 suite
timeout --kill-after=10s 120s "$OUT/test_v2" "$CASES"

# 7. Cross-check every exported .oir against unmodified ngcheck & every .elf on unmodified rv64_sim
OIR_OK=0
OIR_REF=0
ELF_OK=0
while IFS="$(printf '\t')" read -r name kind val; do
  oir="$CASES/${name}.oir"
  elf="$CASES/${name}.elf"
  if [ "$kind" = "OK" ]; then
    set +e
    ref_out=$(timeout --kill-after=10s 60s "$OUT/ngcheck" < "$oir" 2>&1)
    ref_rc=$?
    v2_out=$(timeout --kill-after=10s 60s "$OUT/omc_v2" check-ir "$oir" 2>&1)
    v2_rc=$?
    set -e
    if [ "$ref_rc" -ne 0 ] || [ "$v2_rc" -ne 0 ] || [ "$ref_out" != "$v2_out" ]; then
      printf 'FAIL: OK IR parity mismatch on %s: ref(rc=%d)=[%s] v2(rc=%d)=[%s]\n' "$name" "$ref_rc" "$ref_out" "$v2_rc" "$v2_out" >&2
      exit 1
    fi
    OIR_OK=$((OIR_OK + 1))
    if [ -f "$elf" ]; then
      set +e
      timeout --kill-after=10s 60s "$OUT/rv64_sim" "$elf"
      sim_rc=$?
      set -e
      if [ "$sim_rc" -ne "$val" ]; then
        printf 'FAIL: rv64_sim exit mismatch on %s: got=%d want=%d\n' "$name" "$sim_rc" "$val" >&2
        exit 1
      fi
      ELF_OK=$((ELF_OK + 1))
    fi
  elif [ "$kind" = "REF" ]; then
    set +e
    timeout --kill-after=10s 60s "$OUT/ngcheck" < "$oir" >/dev/null 2>&1
    ref_rc=$?
    timeout --kill-after=10s 60s "$OUT/omc_v2" check-ir "$oir" >/dev/null 2>&1
    v2_rc=$?
    set -e
    if [ "$v2_rc" -ne "$val" ]; then
      printf 'FAIL: REF code mismatch (omc_v2) on %s: got=%d want=%d\n' "$name" "$v2_rc" "$val" >&2
      exit 1
    fi
    if [ "$ref_rc" -ne "$val" ]; then
      printf 'FAIL: REF code mismatch (ngcheck) on %s: got=%d want=%d\n' "$name" "$ref_rc" "$val" >&2
      exit 1
    fi
    OIR_REF=$((OIR_REF + 1))
  else
    printf 'FAIL: unknown manifest kind %s on %s\n' "$kind" "$name" >&2
    exit 1
  fi
done < "$CASES/manifest.tsv"
printf '7. unmodified ngcheck + rv64_sim parity: IR_OK=%d IR_REF=%d ELF_OK=%d PASS\n' "$OIR_OK" "$OIR_REF" "$ELF_OK"

# 8. CLI end-to-end compile / emit-ir / compile-ir / compile-bce / W^X p_flags=7 refusal
cat <<'OMEOF' > "$CLI/bce_src.om2"
om2
fn f i u64 to int
  a = new u64 4 11
  put a 2 33
  if lt i 4
    ret int get a i
  end
  ret 99
end
fn main to int
  ret f 2
end
OMEOF
timeout --kill-after=10s 60s "$OUT/omc_v2" emit-ir "$CLI/bce_src.om2" "$CLI/bce_src.oir"
timeout --kill-after=10s 60s "$OUT/omc_v2" compile-ir "$CLI/bce_src.oir" "$CLI/bce_src.elf1"
timeout --kill-after=10s 60s "$OUT/omc_v2" compile "$CLI/bce_src.om2" "$CLI/bce_src.elf2"
if [ "$(sha_of "$CLI/bce_src.elf1")" != "$(sha_of "$CLI/bce_src.elf2")" ]; then
  printf 'FAIL: compile != emit-ir + compile-ir\n' >&2
  exit 1
fi
BCE_MSG=$(timeout --kill-after=10s 60s "$OUT/omc_v2" compile-bce "$CLI/bce_src.om2" "$CLI/bce_opt.oir" "$CLI/bce_opt.elf")
timeout --kill-after=10s 60s "$OUT/ngcheck" < "$CLI/bce_opt.oir" >/dev/null
set +e
timeout --kill-after=10s 60s "$OUT/rv64_sim" "$CLI/bce_src.elf2"
rc1=$?
timeout --kill-after=10s 60s "$OUT/rv64_sim" "$CLI/bce_opt.elf"
rc2=$?
set -e
if [ "$rc1" -ne 33 ] || [ "$rc2" -ne 33 ]; then
  printf 'FAIL: CLI bce execution mismatch (%d, %d)\n' "$rc1" "$rc2" >&2
  exit 1
fi
# W^X negative control: patch ELF offset 68 (p_flags) from 5 to 7 (PF_R|PF_W|PF_X)
cp "$CLI/bce_opt.elf" "$CLI/bad_wx.elf"
printf '\007' | dd of="$CLI/bad_wx.elf" bs=1 seek=68 count=1 conv=notrunc 2>/dev/null
set +e
timeout --kill-after=10s 60s "$OUT/rv64_sim" "$CLI/bad_wx.elf" >/dev/null 2>&1
wx_rc=$?
set -e
if [ "$wx_rc" -ne 91 ]; then
  printf 'FAIL: W^X p_flags=7 was not rejected with 91 (got %d)\n' "$wx_rc" >&2
  exit 1
fi
printf '8. CLI pipeline (%s, emit==compile, exit=33, W^X p_flags=7 rc=91): PASS\n' "$BCE_MSG"

# 8b. Fresh-CLI regressions for red-team findings (#32: bugs #1..#6)
rt_src_ok() {
  nm="$1"; src="$2"; want="$3"
  printf '%s' "$src" > "$CLI/${nm}.om2"
  timeout --kill-after=10s 60s "$OUT/omc_v2" emit-ir "$CLI/${nm}.om2" "$CLI/${nm}.oir"
  timeout --kill-after=10s 60s "$OUT/ngcheck" < "$CLI/${nm}.oir" >/dev/null
  timeout --kill-after=10s 60s "$OUT/omc_v2" compile "$CLI/${nm}.om2" "$CLI/${nm}.elf"
  set +e
  timeout --kill-after=10s 60s "$OUT/rv64_sim" "$CLI/${nm}.elf"
  got=$?
  set -e
  if [ "$got" -ne "$want" ]; then
    printf 'FAIL: redteam %s exit=%d want=%d\n' "$nm" "$got" "$want" >&2
    exit 1
  fi
}
rt_src_ref() {
  nm="$1"; src="$2"; want="$3"
  printf '%s' "$src" > "$CLI/${nm}.om2"
  set +e
  timeout --kill-after=10s 60s "$OUT/omc_v2" emit-ir "$CLI/${nm}.om2" "$CLI/${nm}.oir" >/dev/null 2>&1
  got=$?
  set -e
  if [ "$got" -ne "$want" ]; then
    printf 'FAIL: redteam %s rc=%d want=%d\n' "$nm" "$got" "$want" >&2
    exit 1
  fi
}
# Bug #1: fresh-CLI text rodata convergence
rt_src_ok "rt_text_abc" "$(printf 'om2\ntext msg "ABC"\nfn main to int\n  ret int add add u64 get msg 0 u64 get msg 1 u64 get msg 2\nend\n')" 198
rt_src_ok "rt_text_view" "$(printf 'om2\ntext msg "ABCD"\nfn first a view u8 4 to int\n  ret int get a 0\nend\nfn main to int\n  ret first view msg\nend\n')" 65
rt_src_ok "rt_text_helper" "$(printf 'om2\ntext msg "HELLO"\nfn h to int\n  ret int get msg 0\nend\nfn main to int\n  ret h\nend\n')" 72
# Bug #2: aliasing checks on slots 4 & 5
rt_src_ref "rt_alias45_ee" "$(printf 'om2\nfn f a edit u64 4 b edit u64 4 c edit u64 4 d edit u64 4 e edit u64 4 g edit u64 4 to void\n  put e 0 11\n  put g 0 22\nend\nfn main to int\n  x0 = new u64 4 0\n  x1 = new u64 4 0\n  x2 = new u64 4 0\n  x3 = new u64 4 0\n  x4 = new u64 4 0\n  f edit x0 edit x1 edit x2 edit x3 edit x4 edit x4\n  ret 0\nend\n')" 19
rt_src_ref "rt_alias45_ve" "$(printf 'om2\nfn f a edit u64 4 b edit u64 4 c edit u64 4 d edit u64 4 e view u64 4 g edit u64 4 to void\n  put g 0 99\nend\nfn main to int\n  x0 = new u64 4 0\n  x1 = new u64 4 0\n  x2 = new u64 4 0\n  x3 = new u64 4 0\n  x4 = new u64 4 0\n  f edit x0 edit x1 edit x2 edit x3 view x4 edit x4\n  ret 0\nend\n')" 19
rt_src_ref "rt_alias45_le" "$(printf 'om2\nlayout P 8\n  field a u64 at 0 little\nend\nfn f x0 edit u64 4 x1 edit u64 4 x2 edit u64 4 x3 edit u64 4 p edit P q edit P to void\n  put p a 33\nend\nfn main to int\n  a0 = new u64 4 0\n  a1 = new u64 4 0\n  a2 = new u64 4 0\n  a3 = new u64 4 0\n  p0 = new P\n  f edit a0 edit a1 edit a2 edit a3 edit p0 edit p0\n  ret 0\nend\n')" 19
rt_src_ref "rt_alias45_expr" "$(printf 'om2\nfn f a edit u64 4 b edit u64 4 c edit u64 4 d edit u64 4 e edit u64 4 g edit u64 4 to int\n  put g 0 44\n  ret int get e 0\nend\nfn main to int\n  x0 = new u64 4 0\n  x1 = new u64 4 0\n  x2 = new u64 4 0\n  x3 = new u64 4 0\n  x4 = new u64 4 0\n  ret f edit x0 edit x1 edit x2 edit x3 edit x4 edit x4\nend\n')" 19
rt_src_ref "rt_alias45_tv" "$(printf 'om2\ntext msg "ABCD"\nfn f a edit u64 4 b edit u64 4 c edit u64 4 d edit u64 4 e view u8 4 g view u8 4 to int\n  ret int add u64 get e 0 u64 get g 0\nend\nfn main to int\n  x0 = new u64 4 0\n  x1 = new u64 4 0\n  x2 = new u64 4 0\n  x3 = new u64 4 0\n  ret f edit x0 edit x1 edit x2 edit x3 view msg view msg\nend\n')" 19
# Bug #3: new <layout> -> view <layout> (scalar + array field reads + RO refusal)
rt_src_ok "rt_view_lay_scalar" "$(printf 'om2\nlayout Pkt 16\n  field a u32 at 0 little\nend\nfn rd p view Pkt to int\n  ret int get p a\nend\nfn main to int\n  p = new Pkt\n  put p a 42\n  ret rd view p\nend\n')" 42
rt_src_ok "rt_view_lay_arr" "$(printf 'om2\nlayout Pkt 16\n  field c u16 2 at 8 little\nend\nfn rd p view Pkt to int\n  ret int get p c 1\nend\nfn main to int\n  p = new Pkt\n  put p c 1 30\n  ret rd view p\nend\n')" 30
rt_src_ref "rt_view_lay_wr" "$(printf 'om2\nlayout Pkt 16\n  field a u32 at 0 little\nend\nfn bad p view Pkt to void\n  put p a 7\nend\nfn main to int\n  p = new Pkt\n  bad view p\n  ret 0\nend\n')" 20
rt_src_ref "rt_view_lay_arrwr" "$(printf 'om2\nlayout Pkt 16\n  field c u16 2 at 8 little\nend\nfn bad p view Pkt to void\n  put p c 0 7\nend\nfn main to int\n  p = new Pkt\n  bad view p\n  ret 0\nend\n')" 20
# Bug #4: explicit view x rejected for edit param
rt_src_ref "rt_view_to_edit" "$(printf 'om2\nfn f a edit u64 4 to void\n  put a 0 55\nend\nfn main to int\n  x = new u64 4 0\n  f view x\n  ret int get x 0\nend\n')" 20
# Bug #5: shadowing local with new refused
rt_src_ref "rt_shadow_new" "$(printf 'om2\nfn main to int\n  x = int 7\n  x = new u64 4 9\n  ret x\nend\n')" 9
# Bug #6: duplicate layout field name & zero-length edit array refused early
rt_src_ref "rt_dup_lfield" "$(printf 'om2\nlayout D 8\n  field a u32 at 0 little\n  field a u32 at 4 little\nend\nfn main to int\n  ret 0\nend\n')" 8
rt_src_ref "rt_zero_edit" "$(printf 'om2\nfn f a edit u64 0 to void\nend\nfn main to int\n  ret 0\nend\n')" 8
printf '8b. red-team regressions (bugs #1..#6, 16 fresh-CLI cases): PASS\n'

# 9. Deliberate mutation self-checks (must be caught by our tests!)
MUT_CAUGHT=0

# Mutant 1: Drop coverage check in v2_chk_op_mem
sed 's/if not v2_is_covered false u_b u_pos u_tok u_r u_idx 0 u_min_e/if false/' "$ROOT/seed/verified/omc_v2.om" > "$MUT/m1.om"
compile_om "$MUT/m1.om" "$MUT/m1"
set +e
timeout --kill-after=10s 60s "$MUT/m1" check-ir "$CASES/ir_unchecked_load_ref.oir" >/dev/null 2>&1
m1_rc=$?
set -e
if [ "$m1_rc" -ne 25 ]; then
  MUT_CAUGHT=$((MUT_CAUGHT + 1))
  printf '  MUTANT CAUGHT m1_drop_bounds_chk (got rc=%d instead of 25)\n' "$m1_rc"
else
  printf 'FAIL: mutant m1 survived!\n' >&2
  exit 1
fi

# Mutant 2: Drop wrap-around high-index check in RV64 chk.bounds (simulates naive i+e <= len!)
sed 's/v2_rv_btrap 7 V2_RV_X_T1 V2_RV_X_T0 3/v2_rv_btrap 1 0 0 3/' "$ROOT/seed/verified/omc_v2.om" > "$MUT/m2.om"
compile_om "$MUT/m2.om" "$MUT/m2"
timeout --kill-after=10s 60s "$MUT/m2" compile-ir "$CASES/ir_bounds_wrap_i_ovf.oir" "$MUT/m2.elf"
set +e
timeout --kill-after=10s 60s "$OUT/rv64_sim" "$MUT/m2.elf" >/dev/null 2>&1
m2_rc=$?
set -e
if [ "$m2_rc" -ne 103 ]; then
  MUT_CAUGHT=$((MUT_CAUGHT + 1))
  printf '  MUTANT CAUGHT m2_drop_rv_wrap_bounds_chk (got exit=%d instead of 103)\n' "$m2_rc"
else
  printf 'FAIL: mutant m2 survived!\n' >&2
  exit 1
fi

# Mutant 3: Drop duplicate-arg non-aliasing check in v2_fe_chk_ref_arg
sed 's/if eq ulong get v2_es_seen add mul u_sp 6 u_si u_lh/if false/' "$ROOT/seed/verified/omc_v2.om" > "$MUT/m3.om"
compile_om "$MUT/m3.om" "$MUT/m3"
cat <<'OMEOF' > "$MUT/al.om2"
om2
fn f a edit u64 4 b edit u64 4 to void
  put a 0 1
  put b 0 2
end
fn main to int
  x = new u64 4 0
  f edit x edit x
  ret 0
end
OMEOF
set +e
timeout --kill-after=10s 60s "$MUT/m3" emit-ir "$MUT/al.om2" "$MUT/al.oir" >/dev/null 2>&1
m3_rc=$?
set -e
if [ "$m3_rc" -ne 19 ]; then
  MUT_CAUGHT=$((MUT_CAUGHT + 1))
  printf '  MUTANT CAUGHT m3_drop_alias_chk (got rc=%d instead of 19)\n' "$m3_rc"
else
  printf 'FAIL: mutant m3 survived!\n' >&2
  exit 1
fi

# Mutant 4: Drop linear tok check in v2_chk_fn_body
sed 's/if ne u_vh u_cur_tok/if false/' "$ROOT/seed/verified/omc_v2.om" > "$MUT/m4.om"
compile_om "$MUT/m4.om" "$MUT/m4"
set +e
timeout --kill-after=10s 60s "$MUT/m4" check-ir "$CASES/ir_tok_dup_ref.oir" >/dev/null 2>&1
m4_rc=$?
set -e
if [ "$m4_rc" -ne 28 ]; then
  MUT_CAUGHT=$((MUT_CAUGHT + 1))
  printf '  MUTANT CAUGHT m4_drop_tok_linearity (got rc=%d instead of 28)\n' "$m4_rc"
else
  printf 'FAIL: mutant m4 survived!\n' >&2
  exit 1
fi

# Mutant 5: Drop origin-0 fact.inbounds provenance check
sed 's/if and eq u_imm 0 not v2_has_dom_chk u_ck_need u_bi u_pos u_rr u_a1 u_a2/if false/' "$ROOT/seed/verified/omc_v2.om" > "$MUT/m5.om"
compile_om "$MUT/m5.om" "$MUT/m5"
set +e
timeout --kill-after=10s 60s "$MUT/m5" check-ir "$CASES/ir_fact_origin0_ref.oir" >/dev/null 2>&1
m5_rc=$?
set -e
if [ "$m5_rc" -ne 29 ]; then
  MUT_CAUGHT=$((MUT_CAUGHT + 1))
  printf '  MUTANT CAUGHT m5_drop_fact_chk (got rc=%d instead of 29)\n' "$m5_rc"
else
  printf 'FAIL: mutant m5 survived!\n' >&2
  exit 1
fi

# Mutant 6: Drop v2_rv_rodata_off offset in rodata gaddr (reproduces bug #1)
sed 's/u_raddr = add add V2_RV_BASE get v2_rv_rodata_off 0 get v2_groff u_gh/u_raddr = add V2_RV_BASE get v2_groff u_gh/' "$ROOT/seed/verified/omc_v2.om" > "$MUT/m6.om"
compile_om "$MUT/m6.om" "$MUT/m6"
timeout --kill-after=10s 60s "$MUT/m6" compile "$CLI/rt_text_abc.om2" "$MUT/m6.elf"
set +e
timeout --kill-after=10s 60s "$OUT/rv64_sim" "$MUT/m6.elf" >/dev/null 2>&1
m6_rc=$?
set -e
if [ "$m6_rc" -ne 198 ]; then
  MUT_CAUGHT=$((MUT_CAUGHT + 1))
  printf '  MUTANT CAUGHT m6_stale_rodata_off (got exit=%d instead of 198)\n' "$m6_rc"
else
  printf 'FAIL: mutant m6 survived!\n' >&2
  exit 1
fi

# Mutant 7: Cap aliasing seen list at 4 slots (reproduces bug #2)
sed 's/if lt u_sn 6/if lt u_sn 4/' "$ROOT/seed/verified/omc_v2.om" > "$MUT/m7.om"
compile_om "$MUT/m7.om" "$MUT/m7"
set +e
timeout --kill-after=10s 60s "$MUT/m7" emit-ir "$CLI/rt_alias45_ee.om2" "$MUT/m7.oir" >/dev/null 2>&1
m7_rc=$?
set -e
if [ "$m7_rc" -ne 19 ]; then
  MUT_CAUGHT=$((MUT_CAUGHT + 1))
  printf '  MUTANT CAUGHT m7_alias_cap_4 (got rc=%d instead of 19)\n' "$m7_rc"
else
  printf 'FAIL: mutant m7 survived!\n' >&2
  exit 1
fi

# Mutant 8: Drop explicit view->edit rejection (reproduces bug #4)
sed 's/if and eq u_mode 1 u_want_edit/if false/' "$ROOT/seed/verified/omc_v2.om" > "$MUT/m8.om"
compile_om "$MUT/m8.om" "$MUT/m8"
set +e
timeout --kill-after=10s 60s "$MUT/m8" emit-ir "$CLI/rt_view_to_edit.om2" "$MUT/m8.oir" >/dev/null 2>&1
m8_rc=$?
set -e
if [ "$m8_rc" -ne 20 ]; then
  MUT_CAUGHT=$((MUT_CAUGHT + 1))
  printf '  MUTANT CAUGHT m8_view_as_edit (got rc=%d instead of 20)\n' "$m8_rc"
else
  printf 'FAIL: mutant m8 survived!\n' >&2
  exit 1
fi

printf '9. mutation self-check: %d/8 CAUGHT\n' "$MUT_CAUGHT"
printf 'omc_v2 VERDICT: PASS\n'
