#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Milestone A9 gate: OIR v2 purity & physical contracts (@pure/@exact/@tol/@err/@deadline/@hard_deadline/@power)
# and canonical per-function SEMANTIC_ID emission under om2 receipt.
# Usage: sh seed/omc/gate-contracts-v2.sh [path/to/omc] [x86linux|a64macos]
set -eu
OMC="${1:-seed/out/omc}"
TGT="${2:-}"
T="$(mktemp -d "${TMPDIR:-/tmp}/gate-contracts-v2.XXXXXX")"
trap 'rm -rf "$T"' EXIT INT TERM

HDR=""
RUN_PFX=""
if [ "$TGT" = "x86linux" ]; then
  HDR="target x86linux"
  RUN_PFX="qemu-x86_64"
elif [ "$TGT" = "a64macos" ]; then
  HDR="target a64macos"
fi

write_src() {
  path="$1"
  src="$2"
  { [ -n "$HDR" ] && printf '%s\n' "$HDR"; printf '%s\n' "$src"; } > "$path"
}

check_err() {
  name="$1"
  want="$2"
  src="$3"
  write_src "$T/$name.om" "$src"
  rc=0
  "$OMC" < "$T/$name.om" > "$T/$name.bin" 2>"$T/$name.err" || rc=$?
  if [ "$rc" -ne "$want" ]; then
    echo "FAIL $name: got compile rc=$rc expected $want ($(cat "$T/$name.err"))" >&2
    exit 1
  fi
  echo "PASS $name (compile error $rc)"
}

# 1. Positive: all 7 annotations, bare + paren forms, transitive @pure calls, text/view reads, receipt + omc-sem-id
write_src "$T/pos_a9_full.om" 'om2
text tbl "ABCD"

@pure
@exact
@deadline(100)
@hard_deadline
@power(500)
fn helper x ulong to ulong
  ret add mul x 3 ulong get tbl 0
end

@pure
@tol(5)
@deadline 250
@power 1200
fn caller a view ulong 4 to ulong
  s = ulong 0
  for i ulong 4
    s = add s helper get a i
  end
  ret s
end

@err 3
@hard_deadline(50)
fn approx x ulong to ulong
  ret add x 1
end

fn main to int
  arr = new ulong 4 0
  put arr 0 1
  put arr 1 2
  put arr 2 3
  put arr 3 4
  if ne caller arr 290
    ret 1
  end
  if ne approx 9 10
    ret 2
  end
  ret 0
end'

OMC_RECEIPT=1 "$OMC" < "$T/pos_a9_full.om" > "$T/pos_a9_full.bin" 2>"$T/pos_a9_full.err"
chmod 755 "$T/pos_a9_full.bin"
if [ -n "$RUN_PFX" ]; then
  $RUN_PFX "$T/pos_a9_full.bin"
else
  "$T/pos_a9_full.bin"
fi
grep -q "^omc-receipt 1 " "$T/pos_a9_full.err"
grep -q "^omc-sem-id 2 fn=helper semantic_id=[0-9a-f]\{64\} pure=1 prec=1 hard_dl=1 err=0 deadline_us=100 power_mw=500$" "$T/pos_a9_full.err"
grep -q "^omc-sem-id 2 fn=caller semantic_id=[0-9a-f]\{64\} pure=1 prec=2 hard_dl=0 err=5 deadline_us=250 power_mw=1200$" "$T/pos_a9_full.err"
grep -q "^omc-sem-id 2 fn=approx semantic_id=[0-9a-f]\{64\} pure=0 prec=2 hard_dl=1 err=3 deadline_us=50 power_mw=0$" "$T/pos_a9_full.err"
echo "PASS pos_a9_full (rc=0 + exact omc-sem-id 2 fields)"

# 2. Positive: SEMANTIC_ID invariance across renaming, comments, blank lines, and whitespace
write_src "$T/pos_a9_inv1.om" 'om2
@pure
@exact
@deadline 100
fn f_alpha x ulong to ulong
  ret add x 42
end
fn main to int
  ret int sub f_alpha 1 43
end'

write_src "$T/pos_a9_inv2.om" 'om2
@pure
note comment between attributes
@exact
@deadline(100)
fn f_beta x ulong to ulong
  note comment inside body

    ret    add   x   42
end
fn main to int
  ret int sub f_beta 1 43
end'

OMC_RECEIPT=1 "$OMC" < "$T/pos_a9_inv1.om" > "$T/pos_a9_inv1.bin" 2>"$T/pos_a9_inv1.err"
OMC_RECEIPT=1 "$OMC" < "$T/pos_a9_inv2.om" > "$T/pos_a9_inv2.bin" 2>"$T/pos_a9_inv2.err"
id1=$(awk '/^omc-sem-id 2 fn=f_alpha /{for(i=1;i<=NF;i++) if($i~/^semantic_id=/) print $i}' "$T/pos_a9_inv1.err")
id2=$(awk '/^omc-sem-id 2 fn=f_beta /{for(i=1;i<=NF;i++) if($i~/^semantic_id=/) print $i}' "$T/pos_a9_inv2.err")
if [ -z "$id1" ] || [ "$id1" != "$id2" ]; then
  echo "FAIL pos_a9_sem_id_invariance: $id1 != $id2" >&2
  exit 1
fi
echo "PASS pos_a9_sem_id_invariance ($id1)"

# 3. Positive: SEMANTIC_ID changes when contract or body changes
write_src "$T/pos_a9_diff_con.om" 'om2
@pure
@tol 1
@deadline 100
fn f_alpha x ulong to ulong
  ret add x 42
end
fn main to int
  ret int sub f_alpha 1 43
end'
OMC_RECEIPT=1 "$OMC" < "$T/pos_a9_diff_con.om" > "$T/pos_a9_diff_con.bin" 2>"$T/pos_a9_diff_con.err"
id3=$(awk '/^omc-sem-id 2 fn=f_alpha /{for(i=1;i<=NF;i++) if($i~/^semantic_id=/) print $i}' "$T/pos_a9_diff_con.err")
if [ -z "$id3" ] || [ "$id3" = "$id1" ]; then
  echo "FAIL pos_a9_sem_id_contract_sensitivity: expected different digest" >&2
  exit 1
fi
echo "PASS pos_a9_sem_id_contract_sensitivity (contract change alters digest)"

write_src "$T/pos_a9_diff_body.om" 'om2
@pure
@exact
@deadline 100
fn f_alpha x ulong to ulong
  ret add x 43
end
fn main to int
  ret int sub f_alpha 1 44
end'
OMC_RECEIPT=1 "$OMC" < "$T/pos_a9_diff_body.om" > "$T/pos_a9_diff_body.bin" 2>"$T/pos_a9_diff_body.err"
id4=$(awk '/^omc-sem-id 2 fn=f_alpha /{for(i=1;i<=NF;i++) if($i~/^semantic_id=/) print $i}' "$T/pos_a9_diff_body.err")
if [ -z "$id4" ] || [ "$id4" = "$id1" ]; then
  echo "FAIL pos_a9_sem_id_body_sensitivity: expected different digest" >&2
  exit 1
fi
echo "PASS pos_a9_sem_id_body_sensitivity (body change alters digest)"

# 4. Positive: zero-contract unit omits omc-sem-id (100% backward compatible omc-receipt 1)
write_src "$T/pos_a9_plain.om" 'om2
fn main to int
  ret 0
end'
OMC_RECEIPT=1 "$OMC" < "$T/pos_a9_plain.om" > "$T/pos_a9_plain.bin" 2>"$T/pos_a9_plain.err"
grep -q "^omc-receipt 1 " "$T/pos_a9_plain.err"
if grep -q "^omc-sem-id " "$T/pos_a9_plain.err"; then
  echo "FAIL pos_a9_plain: unexpected omc-sem-id on contract-free unit" >&2
  exit 1
fi
echo "PASS pos_a9_plain (backward-compatible omc-receipt 1 without v2 contracts)"

# 5. Negative controls (16 fail-closed compile refusals)
check_err "neg_a9_pure_edit_param" 30 'om2
@pure
fn f a edit ulong 4 to ulong
  put a 0 1
  ret 0
end
fn main to int
  ret 0
end'

check_err "neg_a9_pure_write_io" 30 'om2
text msg "hi\n"
@pure
fn f to ulong
  r = write 1 msg 0 3
  ret ulong r
end
fn main to int
  ret int f
end'

check_err "neg_a9_pure_host_clock" 30 'om2
@pure
fn f to long
  ret monons
end
fn main to int
  ret int f
end'

check_err "neg_a9_pure_global_read" 30 'om2
global g ulong 4
@pure
fn f to ulong
  ret get g 0
end
fn main to int
  ret int f
end'

check_err "neg_a9_pure_global_write" 30 'om2
global g ulong 4
@pure
fn f to ulong
  put g 0 1
  ret 0
end
fn main to int
  ret int f
end'

check_err "neg_a9_pure_impure_call" 30 'om2
fn imp x ulong to ulong
  ret add x 1
end
@pure
fn f x ulong to ulong
  ret imp x
end
fn main to int
  ret int f 1
end'

check_err "neg_a9_pure_exit" 30 'om2
@pure
fn f to ulong
  exit 0
end
fn main to int
  ret int f
end'

check_err "neg_a9_pure_trap" 30 'om2
@pure
fn f to ulong
  trap 1
end
fn main to int
  ret int f
end'

check_err "neg_a9_exact_and_tol" 30 'om2
@exact
@tol 1
fn f x ulong to ulong
  ret x
end
fn main to int
  ret int f 0
end'

check_err "neg_a9_exact_nonzero_err" 30 'om2
@exact
@err 2
fn f x ulong to ulong
  ret x
end
fn main to int
  ret int f 0
end'

check_err "neg_a9_hard_dl_no_time" 30 'om2
@hard_deadline
fn f x ulong to ulong
  ret x
end
fn main to int
  ret int f 0
end'

check_err "neg_a9_zero_deadline" 8 'om2
@deadline 0
fn f x ulong to ulong
  ret x
end
fn main to int
  ret int f 0
end'

check_err "neg_a9_dangling_global" 30 'om2
@pure
global g ulong 4
fn main to int
  ret 0
end'

check_err "neg_a9_unknown_attr" 30 'om2
@bogus
fn f x ulong to ulong
  ret x
end
fn main to int
  ret int f 0
end'

check_err "neg_a9_om1_attr" 16 '@pure
fn main to int
  ret 0
end'

check_err "neg_a9_in_body_attr" 30 'om2
fn main to int
  @pure
  ret 0
end'

check_err "neg_a9_pure_global_arrarg" 30 'om2
global gbuf uchar 8
@pure
fn rd a view uchar 8 to uchar
  ret get a 0
end
@pure
fn bad to uchar
  ret rd view gbuf
end
fn main to int
  put gbuf 0 77
  ret int bad
end'

echo "GATE-CONTRACTS-V2 PASS"
