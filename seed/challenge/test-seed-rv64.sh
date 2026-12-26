#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
#
# seed/challenge/test-seed-rv64.sh: Standalone Pure-POSIX RV64 Seed Ladder Verification Suite.
# Verifies Omega 2.0 Seed 4 (RV64) across Rungs 0 to 2 (PARTIAL_LADDER: seed0_rv64i -> hex1_rv64 -> asm2_rv64):
#   1. Expected-table schema, honest scope tokens, and SHA-256 + byte-size verification of every input.
#   2. Cold-birth Rung 0 -> Rung 1 -> Rung 2 ladder, self-hosting fixpoints, AArch64 cross-builds,
#      and Rung-2 -> Rung-0 triangle under BOTH qemu-riscv64 and unmodified rv64_sim --replay,
#      plus strict ELF64 EM_RISCV W^X header checks.
#   3. Rung-0 edge-case matrix (27 cases) under qemu-riscv64.
#   4. Pure-Omega gates: seed_m2_verify.om (4,106-step bisim + 4 NCs), gate_m2_multi_isa.om
#      (9-edge cross-ISA cycle using in-repo om4d + isolated scratch mirror), and gate_rv64_ladder.om (29 NCs).
#   5. Open-Verilog RTL simulation (iverilog -g2012 + vvp) on rv64_om_core.v + tb_seed_rv64i.v
#      (supports RV64_CORE_V env var; reports RTL_SIM_IVERILOG or honest NOT_RUN if external RTL is absent).
#   6. seed/out/omc --target rv64 bounded-subset parity (qemu-riscv64 vs rv64_sim) and honest gap confirmation.
#   7. Mandatory negative controls (a) tampered seed0 hex, (b) illegal RV64 opcode, (c) tampered expected table
#      via real --check-expected path, (d) cross-arch and W^X refusal, (e) tampered hex1/asm2 inputs.
#   8. omega-inspector scan --strict on all owned RV64 .om files (when on PATH).
#
# Usage:
#   sh seed/challenge/test-seed-rv64.sh [--check-expected FILE] [--repo-root DIR] [--expected-only]
# Env:
#   EXPECTED_FILE   Override expected table path (default: seed/challenge/expected-rv64-v2.0.0.txt)
#   RV64_CORE_V     Path to rv64_om_core.v (default: rtl/rv64_om_core.v or ~/workspace/omega-immortal/rtl/rv64_om_core.v)
set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH='' cd -- "$SCRIPT_DIR/../.." && pwd)
EXPECTED_FILE="${EXPECTED_FILE:-}"
EXPECTED_ONLY=0
RV64_CORE_V_EXPLICIT=0
if [ -n "${RV64_CORE_V:-}" ]; then
  RV64_CORE_V_EXPLICIT=1
fi

usage() {
  cat <<'EOF'
usage: sh seed/challenge/test-seed-rv64.sh [--check-expected FILE] [--repo-root DIR] [--expected-only]
  --check-expected FILE   Verify against FILE instead of seed/challenge/expected-rv64-v2.0.0.txt
  --expect FILE           Alias for --check-expected FILE
  --repo-root DIR         Repository root directory
  --expected-only         Run expected-table schema, inputs, and Rung 0..2 cold-birth checksum checks only
  -h, --help              Show this help
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --check-expected|--expect)
      [ $# -ge 2 ] || { echo "SEED_RV64_TEST FAIL missing argument to $1" >&2; exit 2; }
      EXPECTED_FILE="$2"
      shift 2
      ;;
    --repo-root)
      [ $# -ge 2 ] || { echo "SEED_RV64_TEST FAIL missing argument to $1" >&2; exit 2; }
      REPO_ROOT="$2"
      shift 2
      ;;
    --expected-only)
      EXPECTED_ONLY=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "SEED_RV64_TEST FAIL unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

REPO_ROOT=$(CDPATH='' cd -- "$REPO_ROOT" && pwd)
if [ -z "$EXPECTED_FILE" ]; then
  EXPECTED_FILE="$REPO_ROOT/seed/challenge/expected-rv64-v2.0.0.txt"
else
  case "$EXPECTED_FILE" in
    /*) ;;
    *) EXPECTED_FILE="$PWD/$EXPECTED_FILE" ;;
  esac
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/test-seed-rv64.XXXXXX")
cleanup() {
  chmod -R u+rwx "$WORK" 2>/dev/null || true
  rm -rf "$WORK"
}
trap cleanup EXIT INT TERM

fail() {
  printf 'SEED_RV64_TEST FAIL %s\n' "$*" >&2
  exit 1
}

pass() {
  printf 'PASS %s\n' "$*"
}

note_not_run() {
  printf 'NOT_RUN %s\n' "$*"
}

run_to() {
  timeout --kill-after=10s 120s "$@"
}

sha_of() {
  sha256sum "$1" | awk '{print $1}'
}

size_of() {
  wc -c < "$1" | tr -d ' \t\r\n'
}

# Require POSIX shell utilities, seed/out/omc, and qemu-riscv64.
for req_cmd in sh awk sed tr od cmp wc dd sha256sum timeout qemu-riscv64; do
  command -v "$req_cmd" >/dev/null 2>&1 || fail "missing required tool: $req_cmd"
done
QEMU_RV64=$(command -v qemu-riscv64)
OMC="$REPO_ROOT/seed/out/omc"
[ -x "$OMC" ] || fail "missing executable compiler: $OMC"
[ -r "$EXPECTED_FILE" ] || fail "missing expected file: $EXPECTED_FILE"

# Strict pure-POSIX ELF64 LE ET_EXEC EM_RISCV=243 W^X validator (uses only head + od + awk + wc).
check_elf64_riscv_wx() {
  _elf="$1"
  [ -f "$_elf" ] || return 1
  _fsz=$(size_of "$_elf")
  [ "$_fsz" -ge 120 ] || return 1
  head -c 4096 "$_elf" | od -An -tu1 -v | awk -v fsz="$_fsz" '
    function u16(o) { return b[o] + b[o+1]*256 }
    function u32(o) { return b[o] + b[o+1]*256 + b[o+2]*65536 + b[o+3]*16777216 }
    function u64(o) {
      # High 32 bits must fit safely in IEEE-754 double (< 2^20) for static user ELF addresses.
      if (b[o+6] != 0 || b[o+7] != 0 || b[o+5] >= 16) return -1
      return u32(o) + u32(o+4) * 4294967296
    }
    BEGIN { n = 0 }
    {
      for (i = 1; i <= NF; i++) {
        b[n++] = $i + 0
      }
    }
    END {
      if (n < 120) exit 1
      # ELF magic, ELFCLASS64(2), ELFDATA2LSB(1), EV_CURRENT(1)
      if (b[0] != 127 || b[1] != 69 || b[2] != 76 || b[3] != 70) exit 1
      if (b[4] != 2 || b[5] != 1 || b[6] != 1) exit 1
      # e_type == ET_EXEC(2), e_machine == EM_RISCV(243), e_version == 1
      if (u16(16) != 2 || u16(18) != 243 || u32(20) != 1) exit 1
      e_entry = u64(24)
      e_phoff = u64(32)
      if (e_entry < 0 || e_phoff < 0) exit 1
      if ((e_entry % 4) != 0) exit 1
      if (u16(52) != 64 || u16(54) != 56) exit 1
      e_phnum = u16(56)
      if (e_phnum < 1 || e_phnum > 64) exit 1
      if (e_phoff + e_phnum * 56 > n || e_phoff + e_phnum * 56 > fsz) exit 1
      entry_rx = 0
      for (pi = 0; pi < e_phnum; pi++) {
        p = e_phoff + pi * 56
        pt = u32(p)
        if (pt == 1) {
          pf = u32(p + 4)
          # Strict W^X: reject any PT_LOAD with both PF_X (bit 0) and PF_W (bit 1) set.
          has_x = int(pf) % 2
          has_w = int(pf / 2) % 2
          if (has_x == 1 && has_w == 1) exit 1
          poff = u64(p + 8)
          pv = u64(p + 16)
          pfsz = u64(p + 32)
          pmsz = u64(p + 40)
          if (poff < 0 || pv < 0 || pfsz < 0 || pmsz < 0) exit 1
          if (poff + pfsz > fsz || pfsz > pmsz) exit 1
          if (e_entry >= pv && e_entry < pv + pfsz) {
            if (pf != 5) exit 1
            entry_rx = 1
          }
        }
      }
      if (entry_rx != 1) exit 1
      exit 0
    }
  '
}

# ===========================================================================
# Stage 1: Validate expected-rv64-v2.0.0.txt schema, honest scope & inputs
# ===========================================================================
awk '
  /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
  {
    k = $1
    if (k == "arch") {
      arch_n++
      if (NF != 2 || $2 != "riscv64") { print "bad arch line: " $0; exit 1 }
    } else if (k == "pin") {
      pin_n++
      if (NF != 2 || $2 !~ /^[0-9a-f]{40}$/) { print "bad pin line: " $0; exit 1 }
    } else if (k == "ladder_scope") {
      ls_n++
      if (NF < 2) { print "empty ladder_scope"; exit 1 }
      has_partial = 0; has_r0 = 0; has_r1 = 0; has_r2 = 0; has_emu = 0; has_sim = 0
      for (i = 2; i <= NF; i++) {
        t = $i
        if (t == "PARTIAL_LADDER") has_partial = 1
        else if (t == "RUNG0_VERIFIED") has_r0 = 1
        else if (t == "RUNG1_VERIFIED") has_r1 = 1
        else if (t == "RUNG2_VERIFIED") has_r2 = 1
        else if (t == "EMULATOR_VERIFIED") has_emu = 1
        else if (t == "SIMULATOR_VERIFIED") has_sim = 1
        else if (t == "RTL_SIM_IVERILOG") { }
        else if (t == "FULL_LADDER" || t == "RUNG3_VERIFIED" || t == "RUNG4_VERIFIED" || t == "RUNG5_VERIFIED" || t == "OM4_VERIFIED" || t == "OMC_SELF_HOSTED") {
          print "dishonest ladder_scope token: " t; exit 1
        } else {
          print "unknown ladder_scope token: " t; exit 1
        }
      }
      if (!(has_partial && has_r0 && has_r1 && has_r2 && has_emu && has_sim)) {
        print "incomplete ladder_scope line: " $0; exit 1
      }
    } else if (k == "omc_target_rv64_scope") {
      ts_n++
      if (NF < 2) { print "empty omc_target_rv64_scope"; exit 1 }
      has_b = 0; has_no4 = 0; has_no_omc = 0
      for (i = 2; i <= NF; i++) {
        t = $i
        if (t == "BOUNDED_SUBSET_OSC1IR_32K") has_b = 1
        else if (t == "NO_OM4_RV64") has_no4 = 1
        else if (t == "NO_OMC_RV64_SELF_HOST") has_no_omc = 1
        else { print "unexpected omc_target_rv64_scope token: " t; exit 1 }
      }
      if (!(has_b && has_no4 && has_no_omc)) {
        print "incomplete omc_target_rv64_scope line: " $0; exit 1
      }
    } else if (k == "input" || k == "rung" || k == "cross") {
      if (NF != 4 || $3 !~ /^[0-9a-f]{64}$/ || $4 !~ /^[1-9][0-9]*$/) {
        print "malformed " k " line: " $0; exit 1
      }
      key = k ":" $2
      if (seen[key]) { print "duplicate entry: " key; exit 1 }
      seen[key] = 1
    } else {
      print "unknown keyword: " k; exit 1
    }
  }
  END {
    if (arch_n != 1 || pin_n != 1 || ls_n != 1 || ts_n != 1) {
      print "missing or duplicate header fields (arch/pin/ladder_scope/omc_target_rv64_scope)"
      exit 1
    }
    req[1] = "input:seed/rung0/load0.sh"
    req[2] = "input:seed/substrate/m2_multi_isa/seed0_rv64i.hex"
    req[3] = "input:seed/substrate/m2_multi_isa/tb_seed_rv64i.v"
    req[4] = "input:seed/substrate/m2_multi_isa/seed_m2_verify.om"
    req[5] = "input:seed/substrate/m2_multi_isa/gate_m2_multi_isa.om"
    req[6] = "input:seed/rv64/rv64_lib.om"
    req[7] = "input:seed/rv64/rv64_sim.om"
    req[8] = "input:seed/rv64/hex1_rv64.hex"
    req[9] = "input:seed/rv64/hex1_rv64.hex1"
    req[10] = "input:seed/rv64/table_rv64.s2"
    req[11] = "input:seed/rv64/asm2_rv64.hex1"
    req[12] = "input:seed/rv64/asm2_rv64.s"
    req[13] = "input:seed/rv64/seed0_rv64i.s"
    req[14] = "input:seed/rv64/gate_rv64_ladder.om"
    req[15] = "input:seed/rung1/hex1.hex1"
    req[16] = "input:seed/rung2/asm2.hex1"
    req[17] = "rung:seed0"
    req[18] = "rung:hex1"
    req[19] = "rung:asm2"
    req[20] = "cross:a64_hex1"
    req[21] = "cross:a64_asm2"
    for (i = 1; i <= 21; i++) {
      if (!seen[req[i]]) { print "missing required table entry: " req[i]; exit 1 }
    }
  }
' "$EXPECTED_FILE" > "$WORK/schema.err" || fail "expected table schema invalid ($EXPECTED_FILE): $(cat "$WORK/schema.err")"
pass "stage1 expected-table schema and honest scope tokens validated ($EXPECTED_FILE)"

check_table_entry() {
  _kind="$1"
  _name="$2"
  _path="$3"
  [ -f "$_path" ] || fail "$_kind $_name missing file: $_path"
  _want=$(awk -v k="$_kind" -v n="$_name" '$1==k && $2==n {print $3 " " $4}' "$EXPECTED_FILE")
  [ -n "$_want" ] || fail "$_kind $_name absent from $EXPECTED_FILE"
  _got="$(sha_of "$_path") $(size_of "$_path")"
  if [ "$_got" != "$_want" ]; then
    fail "$_kind $_name mismatch: got=$_got want=$_want"
  fi
}

# Verify every input listed in EXPECTED_FILE against repo files.
INPUT_COUNT=0
awk '$1=="input" {print $2}' "$EXPECTED_FILE" > "$WORK/inputs.list"
while IFS= read -r rel_in; do
  [ -n "$rel_in" ] || continue
  check_table_entry input "$rel_in" "$REPO_ROOT/$rel_in"
  INPUT_COUNT=$((INPUT_COUNT + 1))
done < "$WORK/inputs.list"
pass "stage1 all $INPUT_COUNT expected inputs verified (SHA-256 + byte size)"

# ===========================================================================
# Stage 2: Build unmodified rv64_sim and cold-birth Rungs 0 -> 1 -> 2
# ===========================================================================
run_to "$OMC" --out "$WORK/rv64_sim" < "$REPO_ROOT/seed/rv64/rv64_sim.om" \
  > "$WORK/rv64_sim.build.log" 2>&1 || fail "failed to compile seed/rv64/rv64_sim.om"
chmod 755 "$WORK/rv64_sim"

# Rung 0: seed0_rv64i.hex -> seed0_rv64i.bin via POSIX load0.sh
run_to sh "$REPO_ROOT/seed/rung0/load0.sh" \
  "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_rv64i.hex" "$WORK/seed0_rv64i.bin" \
  || fail "load0.sh failed on seed0_rv64i.hex"
chmod 755 "$WORK/seed0_rv64i.bin"
check_elf64_riscv_wx "$WORK/seed0_rv64i.bin" || fail "seed0_rv64i.bin failed ELF64 EM_RISCV W^X check"
check_table_entry rung seed0 "$WORK/seed0_rv64i.bin"
cmp -s "$WORK/seed0_rv64i.bin" "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_rv64i.bin" \
  || fail "rebuilt seed0_rv64i.bin differs from committed seed/substrate/m2_multi_isa/seed0_rv64i.bin"

run_to "$QEMU_RV64" "$WORK/seed0_rv64i.bin" \
  < "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_rv64i.hex" > "$WORK/seed0_self_q.bin" \
  || fail "qemu-riscv64 seed0_rv64i self-rebuild failed"
cmp -s "$WORK/seed0_rv64i.bin" "$WORK/seed0_self_q.bin" \
  || fail "qemu-riscv64 seed0_rv64i self-rebuild byte mismatch"

run_to "$WORK/rv64_sim" "$WORK/seed0_rv64i.bin" --replay \
  < "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_rv64i.hex" > "$WORK/seed0_self_s.bin" \
  || fail "rv64_sim --replay seed0_rv64i self-rebuild failed"
cmp -s "$WORK/seed0_rv64i.bin" "$WORK/seed0_self_s.bin" \
  || fail "rv64_sim --replay seed0_rv64i self-rebuild byte mismatch"
pass "stage2 rung0 seed0_rv64i (372 B W^X EM_RISCV) load0 + qemu-riscv64 + rv64_sim self-rebuild bit-exact"

# Rung 1: cold-birth hex1_rv64.bin from seed0_rv64i.bin (qemu + rv64_sim)
run_to "$QEMU_RV64" "$WORK/seed0_rv64i.bin" \
  < "$REPO_ROOT/seed/rv64/hex1_rv64.hex" > "$WORK/hex1_rv64.bin" \
  || fail "qemu-riscv64 cold-birth R0->R1 hex1_rv64 failed"
chmod 755 "$WORK/hex1_rv64.bin"
run_to "$WORK/rv64_sim" "$WORK/seed0_rv64i.bin" --replay \
  < "$REPO_ROOT/seed/rv64/hex1_rv64.hex" > "$WORK/hex1_rv64_sim.bin" \
  || fail "rv64_sim cold-birth R0->R1 hex1_rv64 failed"
cmp -s "$WORK/hex1_rv64.bin" "$WORK/hex1_rv64_sim.bin" \
  || fail "R0->R1 hex1_rv64 parity mismatch between qemu-riscv64 and rv64_sim"
check_elf64_riscv_wx "$WORK/hex1_rv64.bin" || fail "hex1_rv64.bin failed ELF64 EM_RISCV W^X check"
check_table_entry rung hex1 "$WORK/hex1_rv64.bin"
cmp -s "$WORK/hex1_rv64.bin" "$REPO_ROOT/seed/rv64/hex1_rv64.bin" \
  || fail "rebuilt hex1_rv64.bin differs from committed seed/rv64/hex1_rv64.bin"

# Rung 1 self-hosting fixpoints (.hex and .hex1) under qemu + rv64_sim
run_to "$QEMU_RV64" "$WORK/hex1_rv64.bin" \
  < "$REPO_ROOT/seed/rv64/hex1_rv64.hex1" > "$WORK/hex1_self_q.bin" \
  || fail "qemu-riscv64 hex1_rv64 symbolic self-host failed"
run_to "$WORK/rv64_sim" "$WORK/hex1_rv64.bin" --replay \
  < "$REPO_ROOT/seed/rv64/hex1_rv64.hex1" > "$WORK/hex1_self_s.bin" \
  || fail "rv64_sim hex1_rv64 symbolic self-host failed"
cmp -s "$WORK/hex1_rv64.bin" "$WORK/hex1_self_q.bin" || fail "hex1_rv64 qemu self-host mismatch"
cmp -s "$WORK/hex1_rv64.bin" "$WORK/hex1_self_s.bin" || fail "hex1_rv64 rv64_sim self-host mismatch"

# Rung 1 cross-builds: seed0_rv64i.hex + AArch64 hex1.hex1 + AArch64 asm2.hex1
run_to "$QEMU_RV64" "$WORK/hex1_rv64.bin" \
  < "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_rv64i.hex" > "$WORK/h1_s0.bin" \
  || fail "hex1_rv64 cross-build of seed0_rv64i.hex failed"
cmp -s "$WORK/h1_s0.bin" "$WORK/seed0_rv64i.bin" || fail "hex1_rv64 -> seed0_rv64i mismatch"

run_to "$QEMU_RV64" "$WORK/hex1_rv64.bin" \
  < "$REPO_ROOT/seed/rung1/hex1.hex1" > "$WORK/cross_a64_hex1_q.bin" \
  || fail "qemu-riscv64 hex1_rv64 cross-build of AArch64 hex1.hex1 failed"
run_to "$WORK/rv64_sim" "$WORK/hex1_rv64.bin" --replay \
  < "$REPO_ROOT/seed/rung1/hex1.hex1" > "$WORK/cross_a64_hex1_s.bin" \
  || fail "rv64_sim hex1_rv64 cross-build of AArch64 hex1.hex1 failed"
cmp -s "$WORK/cross_a64_hex1_q.bin" "$WORK/cross_a64_hex1_s.bin" || fail "cross a64_hex1 qemu/sim mismatch"
check_table_entry cross a64_hex1 "$WORK/cross_a64_hex1_q.bin"

run_to "$QEMU_RV64" "$WORK/hex1_rv64.bin" \
  < "$REPO_ROOT/seed/rung2/asm2.hex1" > "$WORK/cross_a64_asm2_q.bin" \
  || fail "qemu-riscv64 hex1_rv64 cross-build of AArch64 asm2.hex1 failed"
run_to "$WORK/rv64_sim" "$WORK/hex1_rv64.bin" --replay \
  < "$REPO_ROOT/seed/rung2/asm2.hex1" > "$WORK/cross_a64_asm2_s.bin" \
  || fail "rv64_sim hex1_rv64 cross-build of AArch64 asm2.hex1 failed"
cmp -s "$WORK/cross_a64_asm2_q.bin" "$WORK/cross_a64_asm2_s.bin" || fail "cross a64_asm2 qemu/sim mismatch"
check_table_entry cross a64_asm2 "$WORK/cross_a64_asm2_q.bin"
pass "stage2 rung1 hex1_rv64 (1,108 B W^X) cold-birth, symbolic fixpoint, and AArch64 cross-builds bit-exact"

# Rung 2: cold-birth asm2_rv64.bin from hex1_rv64.bin (qemu + rv64_sim)
run_to "$QEMU_RV64" "$WORK/hex1_rv64.bin" \
  < "$REPO_ROOT/seed/rv64/asm2_rv64.hex1" > "$WORK/asm2_rv64.bin" \
  || fail "qemu-riscv64 cold-birth R1->R2 asm2_rv64 failed"
chmod 755 "$WORK/asm2_rv64.bin"
run_to "$WORK/rv64_sim" "$WORK/hex1_rv64.bin" --replay \
  < "$REPO_ROOT/seed/rv64/asm2_rv64.hex1" > "$WORK/asm2_rv64_sim.bin" \
  || fail "rv64_sim cold-birth R1->R2 asm2_rv64 failed"
cmp -s "$WORK/asm2_rv64.bin" "$WORK/asm2_rv64_sim.bin" \
  || fail "R1->R2 asm2_rv64 parity mismatch between qemu-riscv64 and rv64_sim"
check_elf64_riscv_wx "$WORK/asm2_rv64.bin" || fail "asm2_rv64.bin failed ELF64 EM_RISCV W^X check"
check_table_entry rung asm2 "$WORK/asm2_rv64.bin"
cmp -s "$WORK/asm2_rv64.bin" "$REPO_ROOT/seed/rv64/asm2_rv64.bin" \
  || fail "rebuilt asm2_rv64.bin differs from committed seed/rv64/asm2_rv64.bin"

# Rung 2 self-hosting fixpoint + Rung 2 -> Rung 0 symbolic triangle
cat "$REPO_ROOT/seed/rv64/table_rv64.s2" "$REPO_ROOT/seed/rv64/asm2_rv64.s" > "$WORK/asm2_self.in"
run_to "$QEMU_RV64" "$WORK/asm2_rv64.bin" < "$WORK/asm2_self.in" > "$WORK/asm2_self_q.bin" \
  || fail "qemu-riscv64 asm2_rv64 self-host failed"
run_to "$WORK/rv64_sim" "$WORK/asm2_rv64.bin" --replay < "$WORK/asm2_self.in" > "$WORK/asm2_self_s.bin" \
  || fail "rv64_sim asm2_rv64 self-host failed"
cmp -s "$WORK/asm2_rv64.bin" "$WORK/asm2_self_q.bin" || fail "asm2_rv64 qemu self-host mismatch"
cmp -s "$WORK/asm2_rv64.bin" "$WORK/asm2_self_s.bin" || fail "asm2_rv64 rv64_sim self-host mismatch"

cat "$REPO_ROOT/seed/rv64/table_rv64.s2" "$REPO_ROOT/seed/rv64/seed0_rv64i.s" > "$WORK/r2_to_r0.in"
run_to "$QEMU_RV64" "$WORK/asm2_rv64.bin" < "$WORK/r2_to_r0.in" > "$WORK/r2_to_r0_q.bin" \
  || fail "qemu-riscv64 R2->R0 triangle failed"
run_to "$WORK/rv64_sim" "$WORK/asm2_rv64.bin" --replay < "$WORK/r2_to_r0.in" > "$WORK/r2_to_r0_s.bin" \
  || fail "rv64_sim R2->R0 triangle failed"
cmp -s "$WORK/seed0_rv64i.bin" "$WORK/r2_to_r0_q.bin" || fail "R2->R0 qemu mismatch"
cmp -s "$WORK/seed0_rv64i.bin" "$WORK/r2_to_r0_s.bin" || fail "R2->R0 rv64_sim mismatch"
pass "stage2 rung2 asm2_rv64 (2,824 B W^X) cold-birth, self-host fixpoint, and R2->R0 triangle bit-exact"

if [ "$EXPECTED_ONLY" -eq 1 ]; then
  printf 'SEED_RV64_TEST PASS mode=expected-only expected=%s\n' "$EXPECTED_FILE"
  exit 0
fi

# ===========================================================================
# Stage 3: Rung-0 Edge-Case Matrix (27 cases under qemu-riscv64)
# ===========================================================================
EDGE_PASS=0

edge_ok() {
  _ename="$1"
  _in="$2"
  _exp="$3"
  _rc=0
  run_to "$QEMU_RV64" "$WORK/seed0_rv64i.bin" < "$_in" > "$WORK/edge.out" 2>"$WORK/edge.err" || _rc=$?
  [ "$_rc" -eq 0 ] || fail "edge $_ename expected rc=0 got rc=$_rc"
  cmp -s "$WORK/edge.out" "$_exp" || fail "edge $_ename output bytes mismatch"
  EDGE_PASS=$((EDGE_PASS + 1))
}

edge_rc() {
  _ename="$1"
  _in="$2"
  _want_rc="$3"
  _rc=0
  run_to "$QEMU_RV64" "$WORK/seed0_rv64i.bin" < "$_in" > "$WORK/edge.out" 2>"$WORK/edge.err" || _rc=$?
  [ "$_rc" -eq "$_want_rc" ] || fail "edge $_ename expected rc=$_want_rc got rc=$_rc"
  EDGE_PASS=$((EDGE_PASS + 1))
}

: > "$WORK/e_empty.in"; : > "$WORK/e_empty.exp"
edge_ok "01_empty" "$WORK/e_empty.in" "$WORK/e_empty.exp"

printf '01020304\n' > "$WORK/e02.in"; printf '\004\003\002\001' > "$WORK/e02.exp"
edge_ok "02_single_word_le" "$WORK/e02.in" "$WORK/e02.exp"

printf '01234567' > "$WORK/e03.in"; printf '\147\105\043\001' > "$WORK/e03.exp"
edge_ok "03_eof_no_newline" "$WORK/e03.in" "$WORK/e03.exp"

printf 'DEADBEEF\n' > "$WORK/e04.in"; printf '\357\276\255\336' > "$WORK/e04.exp"
edge_ok "04_upper_hex" "$WORK/e04.in" "$WORK/e04.exp"

printf 'deadbeef\n' > "$WORK/e05.in"
edge_ok "05_lower_hex" "$WORK/e05.in" "$WORK/e04.exp"

printf 'DeAdBeEf\n' > "$WORK/e06.in"
edge_ok "06_mixed_hex" "$WORK/e06.in" "$WORK/e04.exp"

printf '00000000\n' > "$WORK/e07.in"; printf '\000\000\000\000' > "$WORK/e07.exp"
edge_ok "07_all_zero_word" "$WORK/e07.in" "$WORK/e07.exp"

printf 'FFFFFFFF\n' > "$WORK/e08.in"; printf '\377\377\377\377' > "$WORK/e08.exp"
edge_ok "08_all_ff_word" "$WORK/e08.in" "$WORK/e08.exp"

printf '   \t\n\t  \n' > "$WORK/e09.in"
edge_ok "09_whitespace_only" "$WORK/e09.in" "$WORK/e_empty.exp"

printf '# comment line only\n' > "$WORK/e10.in"
edge_ok "10_comment_only_lf" "$WORK/e10.in" "$WORK/e_empty.exp"

printf '# comment without trailing newline' > "$WORK/e11.in"
edge_ok "11_comment_eof_no_lf" "$WORK/e11.in" "$WORK/e_empty.exp"

printf '# ; \r deadbeef !@#\n11223344\n' > "$WORK/e12.in"; printf '\104\063\042\021' > "$WORK/e12.exp"
edge_ok "12_comment_special_chars" "$WORK/e12.in" "$WORK/e12.exp"

printf '12 34\t56 78\n' > "$WORK/e13.in"; printf '\170\126\064\022' > "$WORK/e13.exp"
edge_ok "13_split_nibbles_ws" "$WORK/e13.in" "$WORK/e13.exp"

printf 'aa # mid-word comment\nbbccdd\n' > "$WORK/e14.in"; printf '\335\314\273\252' > "$WORK/e14.exp"
edge_ok "14_split_nibbles_comment" "$WORK/e14.in" "$WORK/e14.exp"

printf '00000001 00000002\t00000003\n' > "$WORK/e15.in"
printf '\001\000\000\000\002\000\000\000\003\000\000\000' > "$WORK/e15.exp"
edge_ok "15_multi_word_line" "$WORK/e15.in" "$WORK/e15.exp"

# 16: Large payload > 4 KiB (1056 words = 4224 bytes) verified against load0.sh
awk 'BEGIN { for (i = 0; i < 1056; i++) printf "%08x\n", (i * 2654435761) % 4294967296 }' > "$WORK/e16.in"
run_to sh "$REPO_ROOT/seed/rung0/load0.sh" "$WORK/e16.in" "$WORK/e16.exp" || fail "load0.sh failed on e16"
[ "$(size_of "$WORK/e16.exp")" -eq 4224 ] || fail "e16 expected 4224 bytes"
edge_ok "16_large_payload_4224B" "$WORK/e16.in" "$WORK/e16.exp"

printf 'a' > "$WORK/e17.in"
edge_rc "17_odd_single_nibble" "$WORK/e17.in" 1

printf 'ab\n' > "$WORK/e18.in"
edge_rc "18_single_byte_partial" "$WORK/e18.in" 1

printf '1234567' > "$WORK/e19.in"
edge_rc "19_seven_nibbles_partial" "$WORK/e19.in" 1

printf '01020304 abcd' > "$WORK/e20.in"
edge_rc "20_word_plus_partial" "$WORK/e20.in" 1

printf '0123456G\n' > "$WORK/e21.in"
edge_rc "21_bad_char_upper_G" "$WORK/e21.in" 4

printf '0123456g\n' > "$WORK/e22.in"
edge_rc "22_bad_char_lower_g" "$WORK/e22.in" 4

printf '; semicolon is not a comment\n' > "$WORK/e23.in"
edge_rc "23_semicolon_outside_comment" "$WORK/e23.in" 4

printf '01020304\r\n' > "$WORK/e24.in"
edge_rc "24_cr_outside_comment" "$WORK/e24.in" 4

printf '\000' > "$WORK/e25.in"
edge_rc "25_nul_outside_comment" "$WORK/e25.in" 4

printf '\377' > "$WORK/e26.in"
edge_rc "26_0xff_outside_comment" "$WORK/e26.in" 4

if [ -w /dev/full ]; then
  _rc=0
  run_to "$QEMU_RV64" "$WORK/seed0_rv64i.bin" < "$WORK/e02.in" > /dev/full 2>"$WORK/edge.err" || _rc=$?
  [ "$_rc" -eq 3 ] || fail "edge 27_dev_full_write_err expected rc=3 got rc=$_rc"
  EDGE_PASS=$((EDGE_PASS + 1))
fi
pass "stage3 rung0 edge-case matrix passed ($EDGE_PASS cases under qemu-riscv64)"

# ===========================================================================
# Stage 4: Pure-Omega Gates (seed_m2_verify, gate_m2_multi_isa, gate_rv64_ladder)
# ===========================================================================
cat "$REPO_ROOT/si/directives/om2.om" "$REPO_ROOT/seed/ng/sha256.om" \
  "$REPO_ROOT/seed/substrate/m2_multi_isa/seed_m2_verify.om" \
  | run_to "$OMC" > "$WORK/seed_m2_verify" || fail "compile seed_m2_verify.om failed"
chmod 755 "$WORK/seed_m2_verify"
run_to "$WORK/seed_m2_verify" "$REPO_ROOT" > "$WORK/m2_verify.out" 2>&1 \
  || fail "seed_m2_verify failed: $(tail -n 10 "$WORK/m2_verify.out")"
grep -F -q "SEED_M2_VERIFY PASS checks=5 transitions=4106 neg_controls=4" "$WORK/m2_verify.out" \
  || fail "seed_m2_verify missing expected PASS banner"
_wrc=0
run_to "$WORK/seed_m2_verify" "$REPO_ROOT" wrong > "$WORK/m2_verify_wrong.out" 2>&1 || _wrc=$?
[ "$_wrc" -ge 1 ] && [ "$_wrc" -lt 124 ] || fail "seed_m2_verify wrong control unexpected rc=$_wrc"
pass "stage4 seed_m2_verify.om passed (4,106 transitions, 4/4 NCs, wrong control rc=$_wrc)"

# Build in-repo om4d + clean scratch mirror for gate_m2_multi_isa (never touches repo mode bits)
M2_GATE_STATUS="NOT_RUN"
if command -v qemu-x86_64 >/dev/null 2>&1; then
  QEMU_X86=$(command -v qemu-x86_64)
  cat "$REPO_ROOT/apps/mind4d/om/om4d_core.om" "$REPO_ROOT/apps/mind4d/om/om4d_cli.om" \
    | run_to "$OMC" > "$WORK/om4d" || fail "compile in-repo om4d failed"
  chmod 755 "$WORK/om4d"

  cat "$REPO_ROOT/si/directives/om2.om" "$REPO_ROOT/seed/ng/sha256.om" \
    "$REPO_ROOT/seed/substrate/m2_multi_isa/gate_m2_multi_isa.om" \
    | run_to "$OMC" > "$WORK/gate_m2_multi_isa" || fail "compile gate_m2_multi_isa.om failed"
  chmod 755 "$WORK/gate_m2_multi_isa"

  MIR="$WORK/m2_mirror"
  for mf in \
    si/directives/om2.om \
    seed/ng/sha256.om \
    seed/substrate/m2_multi_isa/seed_m2_verify.om \
    seed/substrate/m2_multi_isa/m2_efi_seed_check.om \
    seed/rung0/seed0.hex \
    seed/rung0/seed0.bin \
    seed/substrate/m2_multi_isa/seed0_x86_64.hex \
    seed/substrate/m2_multi_isa/seed0_x86_64.bin \
    seed/substrate/m2_multi_isa/seed0_rv64i.hex \
    seed/substrate/m2_multi_isa/seed0_rv64i.bin \
    seed/rung1/hex1.hex \
    seed/substrate/shards/substrate_m1_m6.tsv \
    seed/substrate/shards/substrate_m2.tsv
  do
    mkdir -p "$MIR/$(dirname "$mf")"
    cp "$REPO_ROOT/$mf" "$MIR/$mf"
  done

  run_to "$WORK/gate_m2_multi_isa" "$OMC" "$MIR" "$WORK/m2_scr" "$WORK/om4d" "$QEMU_X86" "$QEMU_RV64" \
    > "$WORK/gate_m2.out" 2>&1 || fail "gate_m2_multi_isa failed: $(tail -n 10 "$WORK/gate_m2.out")"
  grep -F -q "GATE_M2_MULTI_ISA PASS checks=4 cycle_edges=9 neg_controls=4 efi_pe32=1 om4d_verified=1" "$WORK/gate_m2.out" \
    || fail "gate_m2_multi_isa missing expected PASS banner"
  _gwrc=0
  run_to "$WORK/gate_m2_multi_isa" "$OMC" "$MIR" "$WORK/m2_scr_w" "$WORK/om4d" "$QEMU_X86" "$QEMU_RV64" wrong \
    > "$WORK/gate_m2_wrong.out" 2>&1 || _gwrc=$?
  [ "$_gwrc" -ge 1 ] && [ "$_gwrc" -lt 124 ] || fail "gate_m2_multi_isa wrong control unexpected rc=$_gwrc"
  M2_GATE_STATUS="PASS"
  pass "stage4 gate_m2_multi_isa.om passed (9-edge cross-ISA cycle, in-repo om4d, wrong control rc=$_gwrc)"
else
  note_not_run "stage4 gate_m2_multi_isa: qemu-x86_64 not on PATH"
fi

# Compile and run pure-OM-2 gate_rv64_ladder.om
run_to "$OMC" --out "$WORK/gate_rv64_ladder" < "$REPO_ROOT/seed/rv64/gate_rv64_ladder.om" \
  > "$WORK/gate_rv64_ladder.build.log" 2>&1 || fail "compile seed/rv64/gate_rv64_ladder.om failed"
chmod 755 "$WORK/gate_rv64_ladder"
run_to "$WORK/gate_rv64_ladder" "$REPO_ROOT" "$WORK/ladder_scr" "$OMC" "$QEMU_RV64" \
  > "$WORK/gate_rv64_ladder.out" 2>&1 || fail "gate_rv64_ladder failed: $(tail -n 10 "$WORK/gate_rv64_ladder.out")"
grep -F -q "GATE_RV64_LADDER PASS rungs=0..2 neg_controls=36 parity=qemu+rv64_sim" "$WORK/gate_rv64_ladder.out" \
  || fail "gate_rv64_ladder missing expected PASS banner"
pass "stage4 gate_rv64_ladder.om passed (rungs=0..2, 36/36 NCs, qemu+rv64_sim parity)"

# ===========================================================================
# Stage 5: Open-Verilog RTL Simulation (iverilog -g2012 + vvp)
# ===========================================================================
RTL_STATUS="NOT_RUN"
CORE_V=""
if [ "$RV64_CORE_V_EXPLICIT" -eq 1 ]; then
  [ -r "$RV64_CORE_V" ] || fail "RV64_CORE_V explicitly set but unreadable: $RV64_CORE_V"
  CORE_V="$RV64_CORE_V"
elif [ -r "$REPO_ROOT/rtl/rv64_om_core.v" ]; then
  CORE_V="$REPO_ROOT/rtl/rv64_om_core.v"
elif [ -r "${HOME:-}/workspace/omega-immortal/rtl/rv64_om_core.v" ]; then
  CORE_V="$HOME/workspace/omega-immortal/rtl/rv64_om_core.v"
fi

if [ -n "$CORE_V" ] && command -v iverilog >/dev/null 2>&1 && command -v vvp >/dev/null 2>&1; then
  run_to iverilog -g2012 -o "$WORK/sim.vvp" \
    "$CORE_V" "$REPO_ROOT/seed/substrate/m2_multi_isa/tb_seed_rv64i.v" \
    > "$WORK/iverilog.log" 2>&1 || fail "iverilog compile failed: $(cat "$WORK/iverilog.log")"

  run_rtl_case() {
    _rname="$1"
    _rbin="$2"
    _rin="$3"
    _rout="$4"
    _rexp="$5"
    run_to vvp "$WORK/sim.vvp" "+BIN=$_rbin" "+IN=$_rin" "+OUT=$_rout" > "$WORK/rtl_${_rname}.log" 2>&1 \
      || fail "vvp failed on $_rname"
    # tb_seed_rv64i.v exits vvp rc=0 even on errors/traps: assert exact stdout line.
    grep -F -q "RTL_SEED_DONE exit=0 trap=0 " "$WORK/rtl_${_rname}.log" \
      || fail "RTL $_rname did not reach exit=0 trap=0: $(cat "$WORK/rtl_${_rname}.log")"
    cmp -s "$_rout" "$_rexp" || fail "RTL $_rname output byte mismatch vs expected"
  }

  run_rtl_case "r0_self" "$WORK/seed0_rv64i.bin" \
    "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_rv64i.hex" "$WORK/rtl_r0.bin" "$WORK/seed0_rv64i.bin"
  run_rtl_case "r0_to_r1" "$WORK/seed0_rv64i.bin" \
    "$REPO_ROOT/seed/rv64/hex1_rv64.hex" "$WORK/rtl_r1.bin" "$WORK/hex1_rv64.bin"
  run_rtl_case "r1_self" "$WORK/hex1_rv64.bin" \
    "$REPO_ROOT/seed/rv64/hex1_rv64.hex1" "$WORK/rtl_r1_self.bin" "$WORK/hex1_rv64.bin"
  run_rtl_case "r1_to_r2" "$WORK/hex1_rv64.bin" \
    "$REPO_ROOT/seed/rv64/asm2_rv64.hex1" "$WORK/rtl_r2.bin" "$WORK/asm2_rv64.bin"
  run_rtl_case "r2_to_r0" "$WORK/asm2_rv64.bin" \
    "$WORK/r2_to_r0.in" "$WORK/rtl_r2_r0.bin" "$WORK/seed0_rv64i.bin"

  # RTL negative control: illegal opcode 0xffffffff at entry (offset 120) must assert trap=1.
  {
    dd if="$WORK/seed0_rv64i.bin" bs=1 count=120 2>/dev/null
    printf '\377\377\377\377'
    dd if="$WORK/seed0_rv64i.bin" bs=1 skip=124 2>/dev/null
  } > "$WORK/rtl_illegal.bin"
  run_to vvp "$WORK/sim.vvp" "+BIN=$WORK/rtl_illegal.bin" \
    "+IN=$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_rv64i.hex" "+OUT=$WORK/rtl_illegal.out" \
    > "$WORK/rtl_illegal.log" 2>&1 || fail "vvp failed on rtl_illegal negative control"
  grep -F -q "RTL_SEED_DONE " "$WORK/rtl_illegal.log" \
    || fail "RTL illegal-opcode NC missing RTL_SEED_DONE: $(cat "$WORK/rtl_illegal.log")"
  grep -F -q " trap=1 " "$WORK/rtl_illegal.log" \
    || fail "RTL illegal-opcode NC did not assert trap=1: $(cat "$WORK/rtl_illegal.log")"

  RTL_STATUS="RTL_SIM_IVERILOG"
  pass "stage5 open-Verilog RTL_SIM_IVERILOG passed (r0_self, r0->r1, r1_self, r1->r2, r2->r0 trap=0 + illegal NC trap=1)"
else
  note_not_run "stage5 rtl_sim: rv64_om_core.v or iverilog/vvp unavailable (set RV64_CORE_V=/path/to/rv64_om_core.v)"
fi

# ===========================================================================
# Stage 6: seed/out/omc --target rv64 parity & honest gap confirmation
# ===========================================================================
cat <<'EOF' > "$WORK/t_exit42.om"
fn helper a int b int to int
  ret add mul a 6 b
end
fn main to int
  s = int 0
  i = int 1
  while le i 4 bound 8
    s = add s i
    i = add i 1
  end
  ret helper 5 add s 2
end
EOF
run_to "$OMC" --target rv64 --out "$WORK/t_exit42.elf" < "$WORK/t_exit42.om" \
  > "$WORK/t_exit42.build.log" 2>&1 || fail "omc --target rv64 failed on t_exit42.om"
chmod 755 "$WORK/t_exit42.elf"
check_elf64_riscv_wx "$WORK/t_exit42.elf" || fail "t_exit42.elf failed ELF64 EM_RISCV W^X check"
_qrc=0; run_to "$QEMU_RV64" "$WORK/t_exit42.elf" || _qrc=$?
_src=0; run_to "$WORK/rv64_sim" "$WORK/t_exit42.elf" || _src=$?
[ "$_qrc" -eq 42 ] && [ "$_src" -eq 42 ] || fail "--target rv64 t_exit42 parity failed (qemu=$_qrc sim=$_src want=42)"

cat <<'EOF' > "$WORK/t_filter.om"
global buf uchar 64
fn main to int
  n = read 0 buf 0 64
  if le n 0
    ret 1
  end
  for i ulong ulong n bound 64
    c = get buf i
    if and ge c uchar 97 le c uchar 122
      put buf i sub c uchar 32
    end
  end
  w = write 1 buf 0 ulong n
  if ne w n
    ret 2
  end
  ret 0
end
EOF
run_to "$OMC" --target rv64 --out "$WORK/t_filter.elf" < "$WORK/t_filter.om" \
  > "$WORK/t_filter.build.log" 2>&1 || fail "omc --target rv64 failed on t_filter.om"
chmod 755 "$WORK/t_filter.elf"
check_elf64_riscv_wx "$WORK/t_filter.elf" || fail "t_filter.elf failed ELF64 EM_RISCV W^X check"
printf 'omega-seed-rv64!\n' > "$WORK/t_filter.in"
printf 'OMEGA-SEED-RV64!\n' > "$WORK/t_filter.exp"
run_to "$QEMU_RV64" "$WORK/t_filter.elf" < "$WORK/t_filter.in" > "$WORK/t_filter_q.out" \
  || fail "qemu-riscv64 t_filter failed"
run_to "$WORK/rv64_sim" "$WORK/t_filter.elf" --replay < "$WORK/t_filter.in" > "$WORK/t_filter_s.out" \
  || fail "rv64_sim t_filter failed"
cmp -s "$WORK/t_filter_q.out" "$WORK/t_filter.exp" || fail "t_filter qemu output mismatch"
cmp -s "$WORK/t_filter_s.out" "$WORK/t_filter.exp" || fail "t_filter rv64_sim output mismatch"

# Verify --build-app rv64-sim matches source rv64_sim.om and executes seed0_rv64i bit-exact.
run_to "$OMC" --build-app rv64-sim --out "$WORK/rv64_sim_app" \
  > "$WORK/rv64_sim_app.build.log" 2>&1 || fail "omc --build-app rv64-sim failed"
chmod 755 "$WORK/rv64_sim_app"
run_to "$WORK/rv64_sim_app" "$WORK/seed0_rv64i.bin" --replay \
  < "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_rv64i.hex" > "$WORK/seed0_app.bin" \
  || fail "--build-app rv64-sim failed on seed0_rv64i"
cmp -s "$WORK/seed0_app.bin" "$WORK/seed0_rv64i.bin" || fail "--build-app rv64-sim output mismatch"

# Honest gap confirmation: full seed/omc/omc.om must be refused by bounded --target rv64 (rc=61).
_gap_rc=0
run_to "$OMC" --target rv64 --out "$WORK/omc_rv64_gap.elf" < "$REPO_ROOT/seed/omc/omc.om" \
  > "$WORK/omc_rv64_gap.log" 2>&1 || _gap_rc=$?
[ "$_gap_rc" -eq 61 ] || fail "expected --target rv64 refusal rc=61 on seed/omc/omc.om, got rc=$_gap_rc"
pass "stage6 omc --target rv64 parity verified (arith=42, filter, --build-app rv64-sim; omc.om refused rc=61)"

# ===========================================================================
# Stage 7: Mandatory Negative Controls (a) through (e)
# ===========================================================================

assert_files_differ() {
  _afd_a="$1"
  _afd_b="$2"
  _afd_msg="$3"
  [ -f "$_afd_a" ] && [ -f "$_afd_b" ] || fail "$_afd_msg (missing cmp operand)"
  _afd_rc=0
  cmp -s "$_afd_a" "$_afd_b" || _afd_rc=$?
  [ "$_afd_rc" -eq 1 ] || fail "$_afd_msg (cmp_rc=$_afd_rc want=1)"
}

# (a) Tampered seed0_rv64i.hex rejected (hash mismatch + self-rebuild mismatch + bad char)
sed 's/^00600b13/00700b13/' "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_rv64i.hex" > "$WORK/nc_a_hex.hex"
assert_files_differ "$WORK/nc_a_hex.hex" "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_rv64i.hex" \
  "NC(a) mutation did not modify seed0_rv64i.hex"
run_to sh "$REPO_ROOT/seed/rung0/load0.sh" "$WORK/nc_a_hex.hex" "$WORK/nc_a_load.bin" \
  || fail "NC(a) load0 failed on mutated hex"
assert_files_differ "$WORK/nc_a_load.bin" "$WORK/seed0_rv64i.bin" "NC(a) tampered binary unexpectedly matched"
_want_s0_sha=$(awk '$1=="rung" && $2=="seed0" {print $3}' "$EXPECTED_FILE")
[ "$(sha_of "$WORK/nc_a_load.bin")" != "$_want_s0_sha" ] || fail "NC(a) tampered SHA matched expected"
run_to "$QEMU_RV64" "$WORK/seed0_rv64i.bin" < "$WORK/nc_a_hex.hex" > "$WORK/nc_a_self.bin" \
  || fail "NC(a) seed0 failed to emit mutated words"
assert_files_differ "$WORK/nc_a_self.bin" "$WORK/seed0_rv64i.bin" "NC(a) self-rebuild did not diverge"
cp "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_rv64i.hex" "$WORK/nc_a_junk.hex"
printf '!\n' >> "$WORK/nc_a_junk.hex"
_nc_a_rc=0; run_to "$QEMU_RV64" "$WORK/seed0_rv64i.bin" < "$WORK/nc_a_junk.hex" > "$WORK/nc_a_junk.out" || _nc_a_rc=$?
[ "$_nc_a_rc" -eq 4 ] || fail "NC(a) junk char in seed0 hex expected rc=4 got rc=$_nc_a_rc"
pass "stage7 NC(a) tampered seed0_rv64i.hex rejected (SHA mismatch, self-rebuild divergence, junk rc=4)"

# (b) Illegal RV64 opcode rejected by rv64_sim (rc=92) (plus seed_m2_verify + RTL trap=1)
{
  dd if="$WORK/seed0_rv64i.bin" bs=1 count=120 2>/dev/null
  printf '\377\377\377\377'
  dd if="$WORK/seed0_rv64i.bin" bs=1 skip=124 2>/dev/null
} > "$WORK/nc_b_illegal.bin"
_nc_b_rc=0
run_to "$WORK/rv64_sim" "$WORK/nc_b_illegal.bin" > "$WORK/nc_b.out" 2>&1 || _nc_b_rc=$?
[ "$_nc_b_rc" -eq 92 ] || fail "NC(b) illegal RV64 opcode expected rv64_sim rc=92 got rc=$_nc_b_rc"
pass "stage7 NC(b) illegal RV64 opcode rejected by rv64_sim (rc=92)"

# (c) Tampered expected-rv64-v2.0.0.txt rejected via REAL --check-expected path
if [ "${RV64_IN_NC_EXPECTED:-0}" != "1" ]; then
  # c1: 1-nibble SHA-256 flip on rung seed0
  awk '
    $1=="rung" && $2=="seed0" {
      c = substr($3, 1, 1)
      nc = (c == "0") ? "1" : "0"
      $3 = nc substr($3, 2)
    }
    { print }
  ' "$EXPECTED_FILE" > "$WORK/nc_c1_sha.txt"
  _c1_rc=0
  RV64_IN_NC_EXPECTED=1 run_to sh "$0" --repo-root "$REPO_ROOT" \
    --check-expected "$WORK/nc_c1_sha.txt" --expected-only > "$WORK/nc_c1.log" 2>&1 || _c1_rc=$?
  [ "$_c1_rc" -eq 1 ] || fail "NC(c1) tampered rung SHA expected rc=1 got rc=$_c1_rc"

  # c2: Byte size +4 tamper on input seed/rv64/hex1_rv64.hex1
  awk '
    $1=="input" && $2=="seed/rv64/hex1_rv64.hex1" { $4 = $4 + 4 }
    { print }
  ' "$EXPECTED_FILE" > "$WORK/nc_c2_size.txt"
  _c2_rc=0
  RV64_IN_NC_EXPECTED=1 run_to sh "$0" --repo-root "$REPO_ROOT" \
    --check-expected "$WORK/nc_c2_size.txt" --expected-only > "$WORK/nc_c2.log" 2>&1 || _c2_rc=$?
  [ "$_c2_rc" -eq 1 ] || fail "NC(c2) tampered input byte size expected rc=1 got rc=$_c2_rc"

  # c3: Dishonest ladder_scope tamper (injecting FULL_LADDER)
  awk '
    $1=="ladder_scope" { $0 = $0 " FULL_LADDER" }
    { print }
  ' "$EXPECTED_FILE" > "$WORK/nc_c3_scope.txt"
  _c3_rc=0
  RV64_IN_NC_EXPECTED=1 run_to sh "$0" --repo-root "$REPO_ROOT" \
    --check-expected "$WORK/nc_c3_scope.txt" --expected-only > "$WORK/nc_c3.log" 2>&1 || _c3_rc=$?
  [ "$_c3_rc" -eq 1 ] || fail "NC(c3) tampered ladder_scope expected rc=1 got rc=$_c3_rc"

  # c4: Wrong arch tamper (riscv64 -> aarch64)
  sed 's/^arch riscv64$/arch aarch64/' "$EXPECTED_FILE" > "$WORK/nc_c4_arch.txt"
  _c4_rc=0
  RV64_IN_NC_EXPECTED=1 run_to sh "$0" --repo-root "$REPO_ROOT" \
    --check-expected "$WORK/nc_c4_arch.txt" --expected-only > "$WORK/nc_c4.log" 2>&1 || _c4_rc=$?
  [ "$_c4_rc" -eq 1 ] || fail "NC(c4) tampered arch expected rc=1 got rc=$_c4_rc"

  # c5: Dropped required cross-build input line (seed/rung1/hex1.hex1)
  grep -v '^input seed/rung1/hex1\.hex1 ' "$EXPECTED_FILE" > "$WORK/nc_c5_drop.txt"
  _c5_rc=0
  RV64_IN_NC_EXPECTED=1 run_to sh "$0" --repo-root "$REPO_ROOT" \
    --check-expected "$WORK/nc_c5_drop.txt" --expected-only > "$WORK/nc_c5.log" 2>&1 || _c5_rc=$?
  [ "$_c5_rc" -eq 1 ] || fail "NC(c5) dropped required input expected rc=1 got rc=$_c5_rc"

  pass "stage7 NC(c) tampered expected tables rejected via --check-expected (sha, size, scope, arch, drop all rc=1)"
fi

# (d) Cross-arch refusal (AArch64 e_machine=183, x86-64 e_machine=62) + W^X RWX refusal (p_flags=7)
! check_elf64_riscv_wx "$REPO_ROOT/seed/rung0/seed0.bin" \
  || fail "NC(d) ELF checker failed to refuse AArch64 seed0.bin"
! check_elf64_riscv_wx "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_x86_64.bin" \
  || fail "NC(d) ELF checker failed to refuse x86-64 seed0_x86_64.bin"
{
  dd if="$WORK/seed0_rv64i.bin" bs=1 count=68 2>/dev/null
  printf '\007'
  dd if="$WORK/seed0_rv64i.bin" bs=1 skip=69 2>/dev/null
} > "$WORK/nc_d_rwx.bin"
! check_elf64_riscv_wx "$WORK/nc_d_rwx.bin" || fail "NC(d) ELF checker failed to refuse RWX p_flags=7"

_da_rc=0; run_to "$WORK/rv64_sim" "$REPO_ROOT/seed/rung0/seed0.bin" > "$WORK/nc_da.log" 2>&1 || _da_rc=$?
[ "$_da_rc" -eq 91 ] || fail "NC(d) rv64_sim AArch64 refusal expected rc=91 got rc=$_da_rc"
_dx_rc=0; run_to "$WORK/rv64_sim" "$REPO_ROOT/seed/substrate/m2_multi_isa/seed0_x86_64.bin" > "$WORK/nc_dx.log" 2>&1 || _dx_rc=$?
[ "$_dx_rc" -eq 91 ] || fail "NC(d) rv64_sim x86-64 refusal expected rc=91 got rc=$_dx_rc"
_dr_rc=0; run_to "$WORK/rv64_sim" "$WORK/nc_d_rwx.bin" > "$WORK/nc_dr.log" 2>&1 || _dr_rc=$?
[ "$_dr_rc" -eq 91 ] || fail "NC(d) rv64_sim RWX refusal expected rc=91 got rc=$_dr_rc"
pass "stage7 NC(d) cross-arch (AArch64/x86-64) and W^X RWX binaries refused by ELF check and rv64_sim (rc=91)"

# (e) Tampered rung inputs rejected cleanly by hex1_rv64 and asm2_rv64 (both qemu-riscv64 and rv64_sim)
check_rung_refuse() {
  _cname="$1"
  _rbin="$2"
  _cin="$3"
  _wrc="$4"
  _rq=0; run_to "$QEMU_RV64" "$_rbin" < "$_cin" > "$WORK/nc_e_q.out" 2>"$WORK/nc_e_q.err" || _rq=$?
  _rs=0; run_to "$WORK/rv64_sim" "$_rbin" --replay < "$_cin" > "$WORK/nc_e_s.out" 2>"$WORK/nc_e_s.err" || _rs=$?
  [ "$_rq" -eq "$_wrc" ] || fail "NC(e) $_cname qemu expected rc=$_wrc got rc=$_rq"
  [ "$_rs" -eq "$_wrc" ] || fail "NC(e) $_cname rv64_sim expected rc=$_wrc got rc=$_rs"
}

printf '0000006f%%q\n' > "$WORK/nc_e_h1_undef.in"
check_rung_refuse "hex1_undef_label" "$WORK/hex1_rv64.bin" "$WORK/nc_e_h1_undef.in" 5

printf ':a\n:a\n00000013\n' > "$WORK/nc_e_h1_dup.in"
check_rung_refuse "hex1_dup_label" "$WORK/hex1_rv64.bin" "$WORK/nc_e_h1_dup.in" 6

printf '1234567' > "$WORK/nc_e_h1_trunc.in"
check_rung_refuse "hex1_truncated" "$WORK/hex1_rv64.bin" "$WORK/nc_e_h1_trunc.in" 1

{ cat "$REPO_ROOT/seed/rv64/table_rv64.s2"; printf 'jal x0 NOWHERE\n'; } > "$WORK/nc_e_a2_undef.in"
check_rung_refuse "asm2_undef_label" "$WORK/asm2_rv64.bin" "$WORK/nc_e_a2_undef.in" 9

{ cat "$REPO_ROOT/seed/rv64/table_rv64.s2"; printf ':DUP\n:DUP\n'; } > "$WORK/nc_e_a2_dup.in"
check_rung_refuse "asm2_dup_label" "$WORK/asm2_rv64.bin" "$WORK/nc_e_a2_dup.in" 10

{ cat "$REPO_ROOT/seed/rv64/table_rv64.s2"; printf 'add x1 x2\n'; } > "$WORK/nc_e_a2_trunc.in"
check_rung_refuse "asm2_truncated_operands" "$WORK/asm2_rv64.bin" "$WORK/nc_e_a2_trunc.in" 4
pass "stage7 NC(e) tampered hex1_rv64 and asm2_rv64 inputs refused cleanly on qemu-riscv64 and rv64_sim"

# ===========================================================================
# Stage 8: omega-inspector scan --strict on all owned RV64 .om files
# ===========================================================================
INSPECTOR=""
if command -v omega-inspector >/dev/null 2>&1; then
  INSPECTOR=$(command -v omega-inspector)
elif [ -x "${HOME:-}/.local/bin/omega-inspector" ]; then
  INSPECTOR="$HOME/.local/bin/omega-inspector"
fi

INSP_STATUS="NOT_RUN"
if [ -n "$INSPECTOR" ]; then
  INSP_COUNT=0
  for omf in \
    seed/rv64/rv64_lib.om \
    seed/rv64/rv64_sim.om \
    seed/rv64/gate_rv64_ladder.om \
    seed/substrate/m2_multi_isa/seed_m2_verify.om \
    seed/substrate/m2_multi_isa/gate_m2_multi_isa.om
  do
    run_to "$INSPECTOR" scan "$REPO_ROOT/$omf" --strict > "$WORK/insp.out" 2>&1 \
      || fail "omega-inspector --strict failed on $omf: $(cat "$WORK/insp.out")"
    INSP_COUNT=$((INSP_COUNT + 1))
  done
  INSP_STATUS="CLEAN_${INSP_COUNT}_FILES"
  pass "stage8 omega-inspector scan --strict CLEAN on $INSP_COUNT RV64 .om files"
else
  note_not_run "stage8 omega-inspector: not found on PATH or ~/.local/bin"
fi

printf 'SEED_RV64_TEST PASS scope=PARTIAL_LADDER,RUNG0_VERIFIED,RUNG1_VERIFIED,RUNG2_VERIFIED,EMULATOR_VERIFIED,SIMULATOR_VERIFIED rtl=%s m2_gate=%s omc_target_rv64=BOUNDED_SUBSET_OSC1IR_32K edge_cases=%s inspector=%s\n' \
  "$RTL_STATUS" "$M2_GATE_STATUS" "$EDGE_PASS" "$INSP_STATUS"
exit 0
