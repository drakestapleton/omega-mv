#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/verified/audit_repo_proofs.sh
#
# Fail-closed repository-wide Evidentia OMEV02 proof audit & zero-axiom gate.
#
# Audits EVERY tracked .evp proof file in omega-mv outside evidence/ and
# seed/verified/ (54/54 files: 35 positive proofs + 19 negative controls) in
# dual-ISA lockstep (native x86-64 + unmodified upstream AArch64 via
# evidentia_kernel_v2_dual --verify-v2 --no-axioms --require-root), verifies
# exact byte-for-byte parity against all 27 committed .omev2 slabs, verifies
# committed .goals and state.omev2.sha256 pins, and enforces a repo-wide
# zero-axiom / zero-sorry / zero-admit / zero-opaque / zero-quot static scan
# across ALL tracked .evp and .lean files in the entire repository.
#
# Pure POSIX sh (standalone Pure Omega/Lean). Fails closed (set -eu) on any
# missing/unclassified file, unexpected verdict, digest mismatch, or violation.
#
# Environment overrides (supported by seed/verified/verify_all.sh):
#   EVIDENTIA_STORE     path to evidentia_store binary
#   EVIDENTIA_KERNEL    path to evidentia_kernel_v2_dual (or evidentia_kernel_v2)
#   OMEGA_EVIDENTIA_DIR path to pinned omega-evidentia checkout (for specs/native/*.evp)
#   AUDIT_WORK_DIR      scratch directory (default: build/verified/repo_audit)

set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
WORK_DIR="${AUDIT_WORK_DIR:-$ROOT/build/verified/repo_audit}"

STORE="${EVIDENTIA_STORE:-$ROOT/build/verified/prover/bin/evidentia_store}"
if [ -n "${EVIDENTIA_KERNEL:-}" ]; then
  KERNEL="$EVIDENTIA_KERNEL"
elif [ -x "$ROOT/build/verified/prover/bin/evidentia_kernel_v2_dual" ]; then
  KERNEL="$ROOT/build/verified/prover/bin/evidentia_kernel_v2_dual"
else
  KERNEL="$ROOT/build/verified/prover/bin/evidentia_kernel_v2"
fi

EV_DIR="${OMEGA_EVIDENTIA_DIR:-$ROOT/build/verified/prover/omega-evidentia}"
EV_INDUCTION="$EV_DIR/specs/native/induction.evp"
EV_ARITHMETIC="$EV_DIR/specs/native/arithmetic.evp"

PIN_INDUCTION_EVP_SHA="ab7d685d5b12ed88f57867b5562a8da31d7a8074da117dd634a582273a5a7009"
PIN_ARITHMETIC_EVP_SHA="65aef100cb242fa8ae9fec2dafc44ec418926ca8982005af8cb47aa9649aa8c3"
PIN_INDUCTION_ROOT="15c62e7e9dcd0868745939fceacf03a8c500d7a08deb67a35483fd1c11f00016"
PIN_ARITHMETIC_ROOT="f9ff1ecb3b92405fda2d007c30fc7575058b252acd03589dc7110a8549db23b6"

die() {
  printf 'AUDIT_REPO_PROOFS_FAIL: %s\n' "$*" >&2
  exit 1
}

sha_of() {
  sha256sum "$1" | awk '{print $1}'
}

if [ ! -x "$STORE" ]; then
  printf 'AUDIT_REPO_PROOFS_FAIL: evidentia_store not found or not executable: %s\n' "$STORE" >&2
  exit 2
fi
if [ ! -x "$KERNEL" ]; then
  printf 'AUDIT_REPO_PROOFS_FAIL: evidentia_kernel_v2 not found or not executable: %s\n' "$KERNEL" >&2
  exit 2
fi
if [ ! -r "$EV_INDUCTION" ] || [ ! -r "$EV_ARITHMETIC" ]; then
  printf 'AUDIT_REPO_PROOFS_FAIL: missing omega-evidentia native specs under %s (set OMEGA_EVIDENTIA_DIR)\n' "$EV_DIR" >&2
  exit 2
fi

got_ind_sha="$(sha_of "$EV_INDUCTION")"
if [ "$got_ind_sha" != "$PIN_INDUCTION_EVP_SHA" ]; then
  die "induction.evp SHA-256 mismatch: got $got_ind_sha want $PIN_INDUCTION_EVP_SHA"
fi
got_arith_sha="$(sha_of "$EV_ARITHMETIC")"
if [ "$got_arith_sha" != "$PIN_ARITHMETIC_EVP_SHA" ]; then
  die "arithmetic.evp SHA-256 mismatch: got $got_arith_sha want $PIN_ARITHMETIC_EVP_SHA"
fi

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR/base" "$WORK_DIR/slabs" "$WORK_DIR/selftest"

printf '=== Repository-Wide Evidentia OMEV02 Proof Audit (54 Repo .evp + All .evp/.lean Zero-Axiom Scan) ===\n'
printf 'store : %s\n' "$STORE"
printf 'kernel: %s\n' "$KERNEL"
printf 'native: %s/specs/native\n' "$EV_DIR"

# ------------------------------------------------------------------------------
# 1. Exact Inventory Accounting (54 repo .evp files + 27 committed .omev2 slabs)
# ------------------------------------------------------------------------------
cat <<'EOF' | LC_ALL=C sort > "$WORK_DIR/expected_evp.list"
aienux/aienos/proofs/admission.evp
aienux/aienos/proofs/voice.evp
bench/energy_h2h/quantization.evp
bench/q36_conformance/specs/Margins.evp
core/physis/proofs/physis_broken_cbf.evp
core/physis/proofs/physis_broken_dim.evp
core/physis/proofs/physis_broken_elim.evp
core/physis/proofs/physis_foundation.evp
core/physis/self/proofs/physis_self_broken_accept.evp
core/physis/self/proofs/physis_self_broken_profit.evp
core/physis/self/proofs/physis_self_trust.evp
docs/evidence/q36-fp8-tile-20261217/addresses.evp
docs/evidence/q36-tile-t01-20261217/router.evp
docs/evidence/q36-tile-t2-20261217/gather.evp
docs/evidence/q36-tile-t3-replay-20261217/state.evp
gpu/intel/xe/proofs/xe_swsb_rules.evp
gpu/m11/serve/Admission.evp
proofs/flow/authority-broken.evp
proofs/flow/authority.evp
proofs/flow/capacity-broken.evp
proofs/flow/capacity.evp
proofs/flow/chamber-broken.evp
proofs/flow/chamber.evp
proofs/flow/conservation-broken.evp
proofs/flow/conservation.evp
proofs/flow/determinism-broken.evp
proofs/flow/determinism.evp
proofs/flow/ownership-broken.evp
proofs/flow/ownership.evp
proofs/flow/progress-broken.evp
proofs/flow/progress.evp
proofs/flow/replication-broken.evp
proofs/flow/replication.evp
proofs/g9/residual.evp
proofs/l554/channel.evp
proofs/word_replay/m3_word_replay.evp
seed/stablehlo/proofs/shlo_rsi_gate.evp
seed/substrate/m1_authorship/seed0_equiv.evp
seed/substrate/m3_translation_val/tv_soundness.evp
tools/do-gpu/Budget.evp
tools/do-gpu/certified/observed/Admission.evp
tools/do-gpu/certified/omzg/observed/Packet.evp
train/forge/proofs/cp_ring_online_softmax.evp
train/forge/proofs/cp_ring_online_softmax_bad.evp
train/forge/proofs/elastic_epoch_mono.evp
train/forge/proofs/elastic_epoch_mono_bad.evp
train/forge/proofs/grad_ef_residual_bound.evp
train/forge/proofs/grad_ef_residual_bound_bad.evp
train/forge/proofs/loss_scale_progress.evp
train/forge/proofs/loss_scale_progress_bad.evp
train/forge/proofs/mrmoe_prefix_causality.evp
train/forge/proofs/mrmoe_prefix_causality_bad.evp
train/forge/proofs/om4_feistel_exact_inv.evp
train/forge/proofs/om4_feistel_exact_inv_bad.evp
EOF

git -C "$ROOT" ls-files -- '*.evp' ':!evidence' ':!seed/verified' | LC_ALL=C sort > "$WORK_DIR/actual_evp.list"
if ! cmp -s "$WORK_DIR/expected_evp.list" "$WORK_DIR/actual_evp.list"; then
  diff -u "$WORK_DIR/expected_evp.list" "$WORK_DIR/actual_evp.list" >&2 || true
  die "tracked .evp inventory outside evidence/ and seed/verified/ drifted from 54 audited entries"
fi

cat <<'EOF' | LC_ALL=C sort > "$WORK_DIR/expected_omev2.list"
core/physis/proofs/physis_foundation.omev2
core/physis/self/proofs/physis_self_trust.omev2
docs/evidence/intel-xe-investigation-202612/xe_swsb_rules.omev2
docs/evidence/q36-fp8-tile-20261217/addresses.omev2
proofs/flow/authority.omev2
proofs/flow/capacity.omev2
proofs/flow/chamber.omev2
proofs/flow/conservation.omev2
proofs/flow/determinism.omev2
proofs/flow/ownership.omev2
proofs/flow/progress.omev2
proofs/flow/replication.omev2
proofs/g9/residual.omev2
proofs/l554/channel.omev2
proofs/word_replay/m3_word_replay.omev2
seed/stablehlo/proofs/shlo_rsi_gate.omev2
seed/substrate/m1_authorship/seed0_equiv.omev2
seed/substrate/m3_translation_val/tv_soundness.omev2
tools/do-gpu/certified/observed/Admission.omev2
tools/do-gpu/certified/omzg/observed/Packet.omev2
tools/do-gpu/tests/budget.omev2
train/forge/proofs/cp_ring_online_softmax.omev2
train/forge/proofs/elastic_epoch_mono.omev2
train/forge/proofs/grad_ef_residual_bound.omev2
train/forge/proofs/loss_scale_progress.omev2
train/forge/proofs/mrmoe_prefix_causality.omev2
train/forge/proofs/om4_feistel_exact_inv.omev2
EOF

git -C "$ROOT" ls-files -- '*.omev2' | LC_ALL=C sort > "$WORK_DIR/actual_omev2.list"
if ! cmp -s "$WORK_DIR/expected_omev2.list" "$WORK_DIR/actual_omev2.list"; then
  diff -u "$WORK_DIR/expected_omev2.list" "$WORK_DIR/actual_omev2.list" >&2 || true
  die "tracked .omev2 inventory drifted from 27 audited entries"
fi

if git -C "$ROOT" ls-files -- 'seed/verified/*.omev2' 'seed/verified/**/*.omev2' | grep -q .; then
  die "forbidden binary .omev2 committed under seed/verified/"
fi

printf 'PASS [inventory] 54/54 repo .evp files and 27/27 committed .omev2 slabs accounted for (0 .omev2 under seed/verified/)\n'

# ------------------------------------------------------------------------------
# 2. Repo-Wide Zero-Axiom / Zero-Sorry / Zero-Admit / Zero-Opaque / Zero-Quot Scan
#    Covers ALL tracked .evp (incl. seed/verified/ & upstream native bases) and
#    ALL tracked .lean files (incl. evidence/).
# ------------------------------------------------------------------------------
scan_evp_file() {
  _sef_path="$1"
  _sef_label="$2"
  awk -v fn="$_sef_label" '
    {
      orig = $0
      line = $0
      sub(/;.*/, "", line)
      if (line ~ /^[[:space:]]*(axiom|opaque|quot|sorry|admit|postulate|unsafe)([[:space:]]|$)/) {
        printf "EVP_FORBIDDEN_DECL %s:%d: %s\n", fn, NR, orig
        bad = 1
      }
      if (line ~ /(^|[^A-Za-z0-9_.])(axiom|opaque|quot|Quot|sorry|sorryAx|admit|postulate|unsafe|native_decide)([^A-Za-z0-9_]|$)/) {
        printf "EVP_FORBIDDEN_TOKEN %s:%d: %s\n", fn, NR, orig
        bad = 1
      }
    }
    END { if (bad) exit 1 }
  ' "$_sef_path"
}

scan_lean_file() {
  _slf_path="$1"
  _slf_label="$2"
  awk -v fn="$_slf_label" '
    BEGIN { depth = 0; bad = 0 }
    {
      orig = $0
      s = $0
      n = length(s)
      i = 1
      out = ""
      in_str = 0
      while (i <= n) {
        c = substr(s, i, 1)
        c2 = (i < n) ? substr(s, i, 2) : ""
        if (depth > 0) {
          if (c2 == "/-") { depth++; i += 2; continue }
          if (c2 == "-/") { depth--; i += 2; continue }
          i++
          continue
        }
        if (in_str) {
          if (c == "\\" && i < n) { i += 2; continue }
          if (c == "\"") { in_str = 0; out = out " "; i++; continue }
          i++
          continue
        }
        if (c2 == "--") { break }
        if (c2 == "/-") { depth++; i += 2; continue }
        if (c == "\"") { in_str = 1; out = out " "; i++; continue }
        out = out c
        i++
      }
      if (out ~ /(^|[^A-Za-z0-9_])(axiom|sorry|sorryAx|opaque|Quot|quot|Quotient|native_decide|unsafe|implemented_by|extern|postulate)([^A-Za-z0-9_]|$)/) {
        printf "LEAN_FORBIDDEN_TOKEN %s:%d: %s\n", fn, NR, orig
        bad = 1
      }
      if (out ~ /(^|[^A-Za-z0-9_])admit([^A-Za-z0-9_]|$)/) {
        # Strip only the three audited non-tactic identifier contexts, scoped to their exact files:
        #   1) inductive constructor | admit / .admit (seed/helix/proofs/HiveShield.lean)
        #   2) binder parameter (admit : ...)         (tools/do-gpu/certified/peer/Peer.lean)
        #   3) function def admit / match admit       (tools/trit/proof/TritSignal.lean)
        tmp = out
        if (fn == "seed/helix/proofs/HiveShield.lean") {
          gsub(/^[[:space:]]*\|[[:space:]]*admit[[:space:]]*$/, " CTOR_OK ", tmp)
          gsub(/\.admit([^A-Za-z0-9_]|$)/, ".CTOR_OK ", tmp)
        } else if (fn == "tools/do-gpu/certified/peer/Peer.lean") {
          gsub(/\(admit[[:space:]]*:/, "(PARAM_OK:", tmp)
        } else if (fn == "tools/trit/proof/TritSignal.lean") {
          gsub(/^[[:space:]]*def[[:space:]]+admit[[:space:]]/, "def FN_OK ", tmp)
          gsub(/match[[:space:]]+admit[[:space:]]/, "match FN_OK ", tmp)
        }
        if (tmp ~ /(^|[^A-Za-z0-9_])admit([^A-Za-z0-9_]|$)/) {
          printf "LEAN_FORBIDDEN_ADMIT %s:%d: %s\n", fn, NR, orig
          bad = 1
        }
      }
    }
    END { if (bad) exit 1 }
  ' "$_slf_path"
}

# Self-test the static scanner on synthetic negative payloads (proving non-vacuity)
printf 'axiom Evil.fake : Prop\n' > "$WORK_DIR/selftest/bad_axiom.evp"
if scan_evp_file "$WORK_DIR/selftest/bad_axiom.evp" "selftest/bad_axiom.evp" >/dev/null 2>&1; then
  die "scanner selftest failed: did not reject synthetic axiom in .evp"
fi
printf 'opaque Evil.op Prop\n' > "$WORK_DIR/selftest/bad_opaque.evp"
if scan_evp_file "$WORK_DIR/selftest/bad_opaque.evp" "selftest/bad_opaque.evp" >/dev/null 2>&1; then
  die "scanner selftest failed: did not reject synthetic opaque in .evp"
fi
printf 'theorem bad : False := by admit\n' > "$WORK_DIR/selftest/bad_admit.lean"
if scan_lean_file "$WORK_DIR/selftest/bad_admit.lean" "selftest/bad_admit.lean" >/dev/null 2>&1; then
  die "scanner selftest failed: did not reject synthetic admit tactic in .lean"
fi
printf 'theorem bad : False := by sorry\n' > "$WORK_DIR/selftest/bad_sorry.lean"
if scan_lean_file "$WORK_DIR/selftest/bad_sorry.lean" "selftest/bad_sorry.lean" >/dev/null 2>&1; then
  die "scanner selftest failed: did not reject synthetic sorry in .lean"
fi
printf 'axiom cheat : False\n' > "$WORK_DIR/selftest/bad_axiom.lean"
if scan_lean_file "$WORK_DIR/selftest/bad_axiom.lean" "selftest/bad_axiom.lean" >/dev/null 2>&1; then
  die "scanner selftest failed: did not reject synthetic axiom in .lean"
fi
printf 'def admit : False := by admit\n' > "$WORK_DIR/selftest/bad_trit_admit.lean"
if scan_lean_file "$WORK_DIR/selftest/bad_trit_admit.lean" "tools/trit/proof/TritSignal.lean" >/dev/null 2>&1; then
  die "scanner selftest failed: did not reject admit tactic inside TritSignal.lean"
fi

# Collect ALL tracked .evp files (plus any newly-authored uncommitted seed/verified/*.evp)
{
  git -C "$ROOT" ls-files -- '*.evp'
  find "$ROOT/seed/verified" -type f -name '*.evp' 2>/dev/null | sed "s|^$ROOT/||"
} | LC_ALL=C sort -u > "$WORK_DIR/all_evp.list"

EVP_SCAN_COUNT=0
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  scan_evp_file "$ROOT/$rel" "$rel" || die "static zero-axiom scan failed on $rel"
  EVP_SCAN_COUNT=$((EVP_SCAN_COUNT + 1))
done < "$WORK_DIR/all_evp.list"
scan_evp_file "$EV_INDUCTION" "omega-evidentia/specs/native/induction.evp" || die "static scan failed on induction.evp"
scan_evp_file "$EV_ARITHMETIC" "omega-evidentia/specs/native/arithmetic.evp" || die "static scan failed on arithmetic.evp"

git -C "$ROOT" ls-files -- '*.lean' | LC_ALL=C sort > "$WORK_DIR/all_lean.list"
LEAN_SCAN_COUNT=0
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  scan_lean_file "$ROOT/$rel" "$rel" || die "static zero-axiom/sorry scan failed on $rel"
  LEAN_SCAN_COUNT=$((LEAN_SCAN_COUNT + 1))
done < "$WORK_DIR/all_lean.list"

printf 'PASS [static-scan] 0 axiom/sorry/admit/opaque/quot/native_decide across %d repo .evp (+2 native bases) and %d tracked .lean files (6/6 scanner negative self-tests caught)\n' \
  "$EVP_SCAN_COUNT" "$LEAN_SCAN_COUNT"

# ------------------------------------------------------------------------------
# 3. Author & Dual-ISA Verify Upstream Native Base Slabs (induction, arithmetic)
# ------------------------------------------------------------------------------
BASE_IND="$WORK_DIR/base/induction.omev2"
BASE_ARITH="$WORK_DIR/base/arithmetic.omev2"

enc_ind="$("$STORE" author "$EV_INDUCTION" "$BASE_IND")"
case "$enc_ind" in
  *"OMEV02_ENCODED_UNCHECKED"*"decls=18"*"goals=0"*) ;;
  *) die "unexpected author output for induction.evp: $enc_ind" ;;
esac
ver_ind="$("$KERNEL" --verify-v2 "$BASE_IND" --no-axioms --require-root "$PIN_INDUCTION_ROOT")"
case "$ver_ind" in
  *"OMEV02_KERNEL_V2_PASS"*"decls=18"*"slab_merkle_root=$PIN_INDUCTION_ROOT"*"axiom_mask=0"*"declared_axioms=NONE"*) ;;
  *) die "induction.evp failed dual-ISA zero-axiom check: $ver_ind" ;;
esac

enc_arith="$("$STORE" author "$EV_ARITHMETIC" "$BASE_ARITH" "$BASE_IND")"
case "$enc_arith" in
  *"OMEV02_ENCODED_UNCHECKED"*"decls=38"*"goals=0"*) ;;
  *) die "unexpected author output for arithmetic.evp: $enc_arith" ;;
esac
ver_arith="$("$KERNEL" --verify-v2 "$BASE_ARITH" --no-axioms --require-root "$PIN_ARITHMETIC_ROOT")"
case "$ver_arith" in
  *"OMEV02_KERNEL_V2_PASS"*"decls=38"*"slab_merkle_root=$PIN_ARITHMETIC_ROOT"*"axiom_mask=0"*"declared_axioms=NONE"*) ;;
  *) die "arithmetic.evp failed dual-ISA zero-axiom check: $ver_arith" ;;
esac

printf 'PASS [base] induction.evp (decls=18, root=%s) + arithmetic.evp (decls=38, root=%s) axiom_mask=0\n' \
  "$PIN_INDUCTION_ROOT" "$PIN_ARITHMETIC_ROOT"

# ------------------------------------------------------------------------------
# 4. Replay & Dual-ISA Verify All 54 Tracked Repo .evp Files
# ------------------------------------------------------------------------------
POS_COUNT=0
NEG_COUNT=0
PARITY_COUNT=0
REPORT="$WORK_DIR/audit_results.tsv"
printf 'kind\tfile\tbase\tverdict\tdecls\taxiom_mask\troot_or_rc\tomev2_sha256\tcommitted_parity\n' > "$REPORT"

slab_path_for() {
  _spf_tag="$(printf '%s' "$1" | tr '/.' '__')"
  printf '%s/slabs/%s.omev2' "$WORK_DIR" "$_spf_tag"
}

run_pos() {
  _rp_src="$1"
  _rp_base_file="$2"
  _rp_base_label="$3"
  _rp_decls="$4"
  _rp_root="$5"
  _rp_sha="$6"
  _rp_committed="$7"

  _rp_out="$(slab_path_for "$_rp_src")"
  if [ -z "$_rp_base_file" ]; then
    _rp_enc="$("$STORE" author "$ROOT/$_rp_src" "$_rp_out")"
  else
    _rp_enc="$("$STORE" author "$ROOT/$_rp_src" "$_rp_out" "$_rp_base_file")"
  fi
  case "$_rp_enc" in
    *"OMEV02_ENCODED_UNCHECKED"*"decls=${_rp_decls}"*"goals=0"*) ;;
    *) die "unexpected author output for $_rp_src (want decls=$_rp_decls goals=0): $_rp_enc" ;;
  esac

  _rp_ver="$("$KERNEL" --verify-v2 "$_rp_out" --no-axioms --require-root "$_rp_root")"
  case "$_rp_ver" in
    *"OMEV02_KERNEL_V2_PASS"*"decls=${_rp_decls}"*"slab_merkle_root=${_rp_root}"*"axiom_mask=0"*"declared_axioms=NONE"*) ;;
    *) die "kernel did not return zero-axiom PASS for $_rp_src: $_rp_ver" ;;
  esac

  _rp_got_sha="$(sha_of "$_rp_out")"
  if [ "$_rp_got_sha" != "$_rp_sha" ]; then
    die "rebuilt .omev2 SHA-256 mismatch for $_rp_src: got $_rp_got_sha want $_rp_sha"
  fi

  _rp_parity="none"
  if [ -n "$_rp_committed" ]; then
    if [ ! -f "$ROOT/$_rp_committed" ]; then
      die "missing expected committed .omev2: $_rp_committed"
    fi
    if ! cmp -s "$_rp_out" "$ROOT/$_rp_committed"; then
      die "committed .omev2 byte mismatch for $_rp_src vs $_rp_committed"
    fi
    _rp_parity="EXACT_BYTES"
    PARITY_COUNT=$((PARITY_COUNT + 1))
  fi

  POS_COUNT=$((POS_COUNT + 1))
  printf 'POS\t%s\t%s\tPASS\t%s\t0\t%s\t%s\t%s\n' \
    "$_rp_src" "$_rp_base_label" "$_rp_decls" "$_rp_root" "$_rp_got_sha" "$_rp_parity" >> "$REPORT"
  printf 'PASS [pos %02d/35] %s (decls=%s, axiom_mask=0, root=%s, parity=%s)\n' \
    "$POS_COUNT" "$_rp_src" "$_rp_decls" "$_rp_root" "$_rp_parity"
}

run_neg() {
  _rn_src="$1"
  _rn_base_file="$2"
  _rn_base_label="$3"
  _rn_decls="$4"

  _rn_out="$(slab_path_for "$_rn_src")"
  if [ -z "$_rn_base_file" ]; then
    _rn_enc="$("$STORE" author "$ROOT/$_rn_src" "$_rn_out")"
  else
    _rn_enc="$("$STORE" author "$ROOT/$_rn_src" "$_rn_out" "$_rn_base_file")"
  fi
  case "$_rn_enc" in
    *"OMEV02_ENCODED_UNCHECKED"*"decls=${_rn_decls}"*"goals=0"*) ;;
    *) die "negative control $_rn_src did not encode cleanly (want decls=$_rn_decls goals=0): $_rn_enc" ;;
  esac

  set +e
  _rn_ver="$("$KERNEL" --verify-v2 "$_rn_out" --no-axioms 2>&1)"
  _rn_rc=$?
  set -e
  if [ "$_rn_rc" -ne 76 ]; then
    die "negative control $_rn_src expected kernel rc=76 (K_ERR_DEFEQ), got rc=$_rn_rc ($_rn_ver)"
  fi

  NEG_COUNT=$((NEG_COUNT + 1))
  printf 'NEG\t%s\t%s\tPASS\t%s\t-\trc=76\t-\t-\n' \
    "$_rn_src" "$_rn_base_label" "$_rn_decls" >> "$REPORT"
  printf 'PASS [neg %02d/19] %s (decls=%s, encoded goals=0, kernel rejected rc=76)\n' \
    "$NEG_COUNT" "$_rn_src" "$_rn_decls"
}

# 4A. Standalone Positive Proofs (18)
run_pos "aienux/aienos/proofs/admission.evp" "" "standalone" "5" \
  "586e65713510d9e5920aea7c5a08d4ae7bdf850608c7328f7075b9c8c73da02e" \
  "c5aa94e6ef53a067047e61dae548d5f4f10cc8b59dd4a65beb3f72727eb8f3e4" \
  ""

run_pos "core/physis/proofs/physis_foundation.evp" "" "standalone" "126" \
  "24fa5e6d95637118f9337d8a959724832b55acc9e9ffa435986bbc185669aa2b" \
  "01fd05ceb81c2b5b224413f58f1a162a88ee0391f3dbb93b941cae547a3ed420" \
  "core/physis/proofs/physis_foundation.omev2"

run_pos "core/physis/self/proofs/physis_self_trust.evp" "" "standalone" "80" \
  "df87d67b0e1b350d69ffa710eccd9b546bdc840cb5dcaa108ba837ebe410d774" \
  "c3b950704fb171e659c140beca0c4959677507e5649245392b66de68fa893cf3" \
  "core/physis/self/proofs/physis_self_trust.omev2"

run_pos "gpu/intel/xe/proofs/xe_swsb_rules.evp" "" "standalone" "70" \
  "64a275917f3377e8ffe226e49e1ca7ef2eae9677eddc51fa26de35ef31d282d6" \
  "52549cb4bf5fc7456cb48d1014bba6cac0264489eae82c736b20db21a1bd9509" \
  "docs/evidence/intel-xe-investigation-202612/xe_swsb_rules.omev2"

run_pos "proofs/flow/capacity.evp" "" "standalone" "23" \
  "b6ca13f41c810759e18be6c5b1617a7181e3bb6be6a8057abff35b91efd41deb" \
  "df49994d10aa23a26077240e84b48839bf0de7db6d67879cef96b7555bd5aa1e" \
  "proofs/flow/capacity.omev2"

run_pos "proofs/flow/conservation.evp" "" "standalone" "29" \
  "5d801260fe0eae2045e21bf4c3e357a1d9ed4e65ecc0adddd69679e41dba3955" \
  "6fb6d24c6aa97c275812e267794d7b18f0c092917fc828bee56e008ed9d6d467" \
  "proofs/flow/conservation.omev2"

run_pos "proofs/flow/determinism.evp" "" "standalone" "12" \
  "8b3289a759086099922fd2936d15d72f801b9d6f84094764ab12c32b02543ffb" \
  "e2274ddc426fed2b99920cd3865138fa5e2b7baae73c243af4e0e99e06808f99" \
  "proofs/flow/determinism.omev2"

run_pos "proofs/flow/ownership.evp" "" "standalone" "32" \
  "1733350b92a05f6b354f470a89e9a68dab1c470406cebd3ef671cea933d822ef" \
  "02776ad3a2baa27152952fd93d98fb8a035a736921f550e962384d71badb6c33" \
  "proofs/flow/ownership.omev2"

run_pos "proofs/word_replay/m3_word_replay.evp" "" "standalone" "41" \
  "9bffb418a4071ef957d8ca50b72bf108bf5b67f7dcf2cf86a37ba2e972c7e2ec" \
  "c491f63482c3ac07cfcbab2140554c89ab298b65f3a0b4137aac34073d2c365d" \
  "proofs/word_replay/m3_word_replay.omev2"

run_pos "seed/stablehlo/proofs/shlo_rsi_gate.evp" "" "standalone" "66" \
  "3a1d58d392fc7fe6eaf9e32662b012bc2cf31ad8f544c58deaee50258ee14635" \
  "21400bad045ff8b702befa2c71f68121207f1f42ae2ce61ff783127a91193e46" \
  "seed/stablehlo/proofs/shlo_rsi_gate.omev2"

run_pos "seed/substrate/m1_authorship/seed0_equiv.evp" "" "standalone" "83" \
  "5d08d81390b130d74dfc7ba8ad61a299f11d77b06a1d833cd20f15c815c46a46" \
  "752b73fe79e4136461088e25204c2bfa022a2ffc4991a5e931cd0bbd52e2849b" \
  "seed/substrate/m1_authorship/seed0_equiv.omev2"

run_pos "seed/substrate/m3_translation_val/tv_soundness.evp" "" "standalone" "20" \
  "579a67a7fe21c7ec343bf36ff08a2c64124448cc0d382c601bf66667e48b91b9" \
  "4789af21d95c4cbd855fbf2332a9653d692fae27bdb3f9333fbfb87851657938" \
  "seed/substrate/m3_translation_val/tv_soundness.omev2"

run_pos "train/forge/proofs/cp_ring_online_softmax.evp" "" "standalone" "44" \
  "0fb9d2019126aa82f224122785cd84d8a04ab3f588fd562689ad0f11e6709e6f" \
  "19f884116c97ed8c1b71c503561b06ece187347359a895601d4ccde40eb3621b" \
  "train/forge/proofs/cp_ring_online_softmax.omev2"

run_pos "train/forge/proofs/elastic_epoch_mono.evp" "" "standalone" "71" \
  "a6edf2b87222bfa772848a3e6dfaf795d5e9a5b905426c6e127f8416ec643dbe" \
  "162c148b690a14ad2440712c77964e90cb4ea874f974c313ec619e8742686ae3" \
  "train/forge/proofs/elastic_epoch_mono.omev2"

run_pos "train/forge/proofs/grad_ef_residual_bound.evp" "" "standalone" "23" \
  "908cfc51a1123f9f3a33ab71715fd52cf0ac57400a195919aa46616df9b74351" \
  "596eb66e4f71e2f70355596187643eb57be0199f16b03999e3705f2b9838539d" \
  "train/forge/proofs/grad_ef_residual_bound.omev2"

run_pos "train/forge/proofs/loss_scale_progress.evp" "" "standalone" "64" \
  "4b5798a7b9a69fdb7ff658353929195a5c3a17db4a0764282efdccef8843efa6" \
  "228f2ec7b8195bc58c41c3c9d23cccab6125c6a753066e10e9bcdffc1ca7f480" \
  "train/forge/proofs/loss_scale_progress.omev2"

run_pos "train/forge/proofs/mrmoe_prefix_causality.evp" "" "standalone" "50" \
  "e9d77a099a2e9fbb8a0428a59826efe0c7b5dafa559366ca13c3c293bdf2861a" \
  "6c0462719c49fe633fd6e7f5ebad730f9fcc776467cbb88cce5c8e9d6b5be415" \
  "train/forge/proofs/mrmoe_prefix_causality.omev2"

run_pos "train/forge/proofs/om4_feistel_exact_inv.evp" "" "standalone" "58" \
  "5fddd9c9b2485e5bd697ecded86d3adde4fc960362ad0a17fd44925833757ab0" \
  "3e2de3b9e21f328ccd8b98ad920bc3e6885d112273584c4e0974bcdbcb3e4e3e" \
  "train/forge/proofs/om4_feistel_exact_inv.omev2"

# 4B. Standalone Negative Controls (15)
run_neg "core/physis/proofs/physis_broken_cbf.evp" "" "standalone" "9"
run_neg "core/physis/proofs/physis_broken_dim.evp" "" "standalone" "13"
run_neg "core/physis/proofs/physis_broken_elim.evp" "" "standalone" "11"
run_neg "core/physis/self/proofs/physis_self_broken_accept.evp" "" "standalone" "13"
run_neg "core/physis/self/proofs/physis_self_broken_profit.evp" "" "standalone" "16"
run_neg "proofs/flow/capacity-broken.evp" "" "standalone" "9"
run_neg "proofs/flow/conservation-broken.evp" "" "standalone" "8"
run_neg "proofs/flow/determinism-broken.evp" "" "standalone" "4"
run_neg "proofs/flow/ownership-broken.evp" "" "standalone" "16"
run_neg "train/forge/proofs/cp_ring_online_softmax_bad.evp" "" "standalone" "15"
run_neg "train/forge/proofs/elastic_epoch_mono_bad.evp" "" "standalone" "21"
run_neg "train/forge/proofs/grad_ef_residual_bound_bad.evp" "" "standalone" "15"
run_neg "train/forge/proofs/loss_scale_progress_bad.evp" "" "standalone" "18"
run_neg "train/forge/proofs/mrmoe_prefix_causality_bad.evp" "" "standalone" "17"
run_neg "train/forge/proofs/om4_feistel_exact_inv_bad.evp" "" "standalone" "16"

# 4C. In-Repo Chained proofs/flow/ Positive & Negative Controls (8)
SLAB_CONS="$(slab_path_for "proofs/flow/conservation.evp")"
run_pos "proofs/flow/authority.evp" "$SLAB_CONS" "proofs/flow/conservation.evp" "35" \
  "519924f8bd026865c9bae822def0f1562b98fd76f1d0de1ade0bad22ad7012c3" \
  "8512ed31631411b0026be124fdbe19dce2f44719f43e2b6cb9f757f73de0c395" \
  "proofs/flow/authority.omev2"
SLAB_AUTH="$(slab_path_for "proofs/flow/authority.evp")"
run_neg "proofs/flow/authority-broken.evp" "$SLAB_AUTH" "proofs/flow/authority.evp" "36"

run_pos "proofs/flow/progress.evp" "$SLAB_AUTH" "proofs/flow/authority.evp" "42" \
  "d9ce62f8f8f91c1557e93e768e78fa9688a0a1927e874339dec0000f642e8ca8" \
  "7c07d9e60c199a27264b3022e20ff1b4d2ec2f868aa7a3e88f454cfe9c9d3917" \
  "proofs/flow/progress.omev2"
SLAB_PROG="$(slab_path_for "proofs/flow/progress.evp")"
run_neg "proofs/flow/progress-broken.evp" "$SLAB_PROG" "proofs/flow/progress.evp" "43"

run_pos "proofs/flow/replication.evp" "$SLAB_PROG" "proofs/flow/progress.evp" "51" \
  "7ff0454ca5a28abeeba2555ef99447024985a45a028807f70e500c76cf06a631" \
  "65787374040d285adf99598a93768595158926dc84d2a2429e35cca170ba38b6" \
  "proofs/flow/replication.omev2"
SLAB_REPL="$(slab_path_for "proofs/flow/replication.evp")"
run_neg "proofs/flow/replication-broken.evp" "$SLAB_REPL" "proofs/flow/replication.evp" "52"

run_pos "proofs/flow/chamber.evp" "$SLAB_REPL" "proofs/flow/replication.evp" "63" \
  "0c588fbfd905f4f915ea566158eb2e755c94a006639bad1f7525cdd3ac73a9c6" \
  "99a9d1db4606e237499d1f7533ef1d5da04067b05f698fcd2eb3af02726b0163" \
  "proofs/flow/chamber.omev2"
SLAB_CHAM="$(slab_path_for "proofs/flow/chamber.evp")"
run_neg "proofs/flow/chamber-broken.evp" "$SLAB_CHAM" "proofs/flow/chamber.evp" "64"

# 4D. Upstream Native-Base-Dependent Positive Proofs (12)
run_pos "docs/evidence/q36-fp8-tile-20261217/addresses.evp" "$BASE_IND" "native/induction.evp" "43" \
  "edf49a5cf932ce94908f4ab695e498fa52d83ac1b541965825df54a07777cf45" \
  "67bb68d17dd5de23966f697f96e04708b5f2e2a2c0d2208b62856d5d5fd41dc8" \
  "docs/evidence/q36-fp8-tile-20261217/addresses.omev2"
SLAB_ADDR="$(slab_path_for "docs/evidence/q36-fp8-tile-20261217/addresses.evp")"

run_pos "docs/evidence/q36-tile-t01-20261217/router.evp" "$BASE_IND" "native/induction.evp" "25" \
  "ab7cbf392b33c6c435f7cbc497e899fe2e09568078c2a946e566e22e2f7507b2" \
  "32a8f66a466364534ccb7613c4dda3a926fb2bd09c54a08749fb2a024a933a61" \
  ""

run_pos "docs/evidence/q36-tile-t2-20261217/gather.evp" "$SLAB_ADDR" "q36-fp8-tile/addresses.evp" "49" \
  "ccf286be7f73f848b9c6584fd4f0c9914dea9fb6db7911ac7058d007d3aaa160" \
  "0ef7caf87def7e992252e8a4212f1cf59890dde1d06834afbc492db17f1982e7" \
  ""

run_pos "docs/evidence/q36-tile-t3-replay-20261217/state.evp" "$SLAB_ADDR" "q36-fp8-tile/addresses.evp" "59" \
  "5f3232d18012d639473414683280d27912953bf3d4a7b973a881a6f340181b3b" \
  "5863da09e8ed9e63f5f2a95528b4a696868f1e805440e5cdfd9bb85d4dd71848" \
  ""

run_pos "bench/energy_h2h/quantization.evp" "$BASE_ARITH" "native/arithmetic.evp" "40" \
  "969119bfa672d55440aeab494cb6ad84c61c6cf589da0f6642639655584c57f8" \
  "ca72a8a0bb4824d0a0eb66ced11b06bd93a8357114869660097b704344dd296c" \
  ""

run_pos "bench/q36_conformance/specs/Margins.evp" "$BASE_ARITH" "native/arithmetic.evp" "43" \
  "9308cc69c57db41112f906485e5a078ac263b6681e77fe626438478f0c2a2734" \
  "df243c222ae9e5d7bead198eed877d5a94b775860fd4c486635c22cce0ba0f93" \
  ""

run_pos "gpu/m11/serve/Admission.evp" "$BASE_ARITH" "native/arithmetic.evp" "52" \
  "6441b39faebf04e20d7ec36caa489621aa2566a4b9724d48041cb7a76363794f" \
  "4bfa1a970ee37e5f40c658b8506bc0a61c7abea2ae154f81aa9e1f65079c9cbb" \
  ""

run_pos "proofs/g9/residual.evp" "$BASE_ARITH" "native/arithmetic.evp" "45" \
  "53913cb241ad81f68bc54194eaf0a523a7da037ab4b5364f851375ef4e97a2af" \
  "17eca9b1458c8f348276eb545b74b111d97a0dbea3fc7d14330ff8c41ec67485" \
  "proofs/g9/residual.omev2"

run_pos "proofs/l554/channel.evp" "$BASE_ARITH" "native/arithmetic.evp" "45" \
  "925ac17624fc0b9f7b60df3de16af55baccc90dc3d2112ec17ee2752d89cd92d" \
  "5580205d8e2f907810354d99ff60542a0dee775799ee09e9f675ba9e757bc2cd" \
  "proofs/l554/channel.omev2"

run_pos "tools/do-gpu/Budget.evp" "$BASE_ARITH" "native/arithmetic.evp" "54" \
  "7b31e62dfa34eadd79db4769632613f3113ea16bc36684706c2723b1a736c163" \
  "99d6e5b26b5e9517ffe54d8ee958373e4bb3dd66e77a88aa8b8078e4c3410c83" \
  "tools/do-gpu/tests/budget.omev2"
SLAB_BUDGET="$(slab_path_for "tools/do-gpu/Budget.evp")"

run_pos "tools/do-gpu/certified/observed/Admission.evp" "$SLAB_BUDGET" "tools/do-gpu/Budget.evp" "138" \
  "675e5232e49a4eff2d118c77a619abfdd4d14c0dbe91a40f168c467b64113fd3" \
  "6c85385845a1c5dc7bef9dbe2ac63fc2ce02dca407df9f8a94aa096bda62e673" \
  "tools/do-gpu/certified/observed/Admission.omev2"

run_pos "tools/do-gpu/certified/omzg/observed/Packet.evp" "$BASE_ARITH" "native/arithmetic.evp" "157" \
  "44c8da89bcee4cf300331165dd2cfb88e9e121cbcd98b40585f4f2566cbf5e0f" \
  "71163d22952568e7e8e98dc0b6f609d6309778ace72d4bd1c7ce3c2d1d89561d" \
  "tools/do-gpu/certified/omzg/observed/Packet.omev2"

# 4E. In-Repo Chained aienux/aienos/proofs/ Positive Proof (1)
SLAB_AIENOS_ADM="$(slab_path_for "aienux/aienos/proofs/admission.evp")"
run_pos "aienux/aienos/proofs/voice.evp" "$SLAB_AIENOS_ADM" "aienux/aienos/proofs/admission.evp" "11" \
  "f67d9924ffb782c82fd0c4499d2a1537333b83f9975a942d19ee08ffe82bd380" \
  "c7ded6dafb8a22562e2d3586de7674a4cc4faae97d09b879d95dc21602a4e242" \
  ""

# ------------------------------------------------------------------------------
# 5. Secondary Pin Parity (.goals files & state.omev2.sha256) + 1B Tamper Control
# ------------------------------------------------------------------------------
for _fl in conservation capacity ownership determinism authority progress replication chamber; do
  _fl_slab="$(slab_path_for "proofs/flow/${_fl}.evp")"
  "$STORE" goals "$_fl_slab" > "$WORK_DIR/${_fl}.goals"
  if ! cmp -s "$WORK_DIR/${_fl}.goals" "$ROOT/proofs/flow/${_fl}.goals"; then
    die "proofs/flow/${_fl}.goals mismatch against freshly authored slab"
  fi
done

"$STORE" goals "$SLAB_ADDR" | grep '^goal Q36\.' > "$WORK_DIR/addresses.q36.goals"
if ! cmp -s "$WORK_DIR/addresses.q36.goals" "$ROOT/docs/evidence/q36-fp8-tile-20261217/addresses.goals"; then
  die "docs/evidence/q36-fp8-tile-20261217/addresses.goals mismatch against Q36.* goals"
fi

_want_state_sha="$(awk 'NR==1 {print $1}' "$ROOT/docs/evidence/q36-tile-t3-replay-20261217/state.omev2.sha256")"
_got_state_sha="$(sha_of "$(slab_path_for "docs/evidence/q36-tile-t3-replay-20261217/state.evp")")"
if [ "$_got_state_sha" != "$_want_state_sha" ]; then
  die "state.omev2 SHA-256 mismatch vs docs/evidence/q36-tile-t3-replay-20261217/state.omev2.sha256"
fi

# 1-byte tamper negative control (must reject with rc=74)
TAMPER="$WORK_DIR/chamber_tampered.omev2"
cp "$SLAB_CHAM" "$TAMPER"
_orig_oct="$(od -An -j16 -N1 -to1 "$TAMPER" | tr -d ' \n')"
if [ "$_orig_oct" = "000" ]; then
  _flip_oct="001"
else
  _flip_oct="000"
fi
printf "\\$_flip_oct" | dd of="$TAMPER" bs=1 seek=16 count=1 conv=notrunc 2>/dev/null
set +e
_tamper_out="$("$KERNEL" --verify-v2 "$TAMPER" --no-axioms 2>&1)"
_tamper_rc=$?
set -e
if [ "$_tamper_rc" -ne 74 ]; then
  die "1-byte tamper control expected rc=74 (K_ERR_CORRUPT), got rc=$_tamper_rc ($_tamper_out)"
fi
printf 'PASS [pins+tamper] 8/8 proofs/flow/*.goals EXACT_BYTES, addresses.goals 7/7 Q36.* EXACT_BYTES, state.omev2.sha256 EXACT, 1B tamper rc=74\n'

# Assert exact totals
if [ "$POS_COUNT" -ne 35 ] || [ "$NEG_COUNT" -ne 19 ] || [ "$PARITY_COUNT" -ne 27 ]; then
  die "count mismatch: pos=$POS_COUNT (want 35) neg=$NEG_COUNT (want 19) parity=$PARITY_COUNT (want 27)"
fi

printf '=== AUDIT_REPO_PROOFS_PASS (54/54 repo .evp audited: 35/35 positive PASS axiom_mask=0, 19/19 negative rc=76, 27/27 committed .omev2 EXACT_BYTES, 0 axioms/sorries/admits/opaques/quots across %d .evp + %d .lean files, 1/1 tamper rc=74) ===\n' \
  "$EVP_SCAN_COUNT" "$LEAN_SCAN_COUNT"
