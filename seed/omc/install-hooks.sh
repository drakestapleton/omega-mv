#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/install-hooks.sh -- Opt-in git pre-commit installer so non-Antigravity
# agents (Codex, omp, Claude, pi) hit the exact same omc-gate-stamp verification.
set -eu

FORCE=0
if [ "${1:-}" = "--force" ]; then
  FORCE=1
fi

HOOK=$(git rev-parse --git-path hooks/pre-commit)
STAMP_CMD='$(git rev-parse --git-path omc-gate-stamp)'
mkdir -p "$(dirname "$HOOK")"

if [ -e "$HOOK" ] && [ "$FORCE" -ne 1 ]; then
  echo "install-hooks: $HOOK already exists (re-run with --force to replace)" >&2
  exit 2
fi

cat > "$HOOK" <<'EOF'
#!/bin/sh
set -eu
ROOT=$(git rev-parse --show-toplevel) || { echo "BLOCKED: git rev-parse failed." >&2; exit 1; }
MAN_TOOL="$ROOT/seed/omc/omc-manifest.sh"
if [ ! -f "$MAN_TOOL" ] || [ ! -r "$MAN_TOOL" ]; then
  echo "BLOCKED: missing shared manifest generator $MAN_TOOL." >&2
  exit 1
fi

TRIG_RC=0
bash "$MAN_TOOL" --check-staged-trigger || TRIG_RC=$?
if [ "$TRIG_RC" -eq 0 ]; then
  exit 0
fi
if [ "$TRIG_RC" -ne 10 ]; then
  echo "BLOCKED: manifest staged-trigger check failed (rc=$TRIG_RC)." >&2
  exit 1
fi

STAMP=$(git rev-parse --git-path omc-gate-stamp)
if [ ! -f "$STAMP" ] || [ ! -r "$STAMP" ]; then
  echo "BLOCKED: compiler source, policy script, embedded input, binary, or sidecar is staged without $STAMP." >&2
  echo "Run: sh seed/omc/verify-compiler.sh" >&2
  exit 1
fi

TMP_MOUT=$(mktemp "${TMPDIR:-/tmp}/omc-hook-mout.XXXXXX")
TMP_BLOB=$(mktemp "${TMPDIR:-/tmp}/omc-hook-blob.XXXXXX")
trap 'rm -f "$TMP_MOUT" "$TMP_BLOB"' EXIT INT TERM

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    _s_line=$(sha256sum "$1") || return 1
  else
    _s_line=$(shasum -a 256 "$1") || return 1
  fi
  printf '%s\n' "${_s_line%% *}"
}

# Reject duplicate or malformed records across the entire stamp before checking values.
awk -F= '
  NF < 2 || $1 !~ /^[a-z0-9_]+$/ { exit 2 }
  seen[$1]++ { exit 3 }
' "$STAMP" || {
  echo "BLOCKED: $STAMP contains duplicate or malformed key records." >&2
  echo "Run: sh seed/omc/verify-compiler.sh" >&2
  exit 1
}

stamp_val() {
  awk -v k="$1" '
    index($0, k "=") == 1 {
      c++
      v = substr($0, length(k) + 2)
    }
    END {
      if (c != 1) exit 1
      print v
    }
  ' "$STAMP"
}

require_stamp_exact() {
  _v=$(stamp_val "$1") || {
    echo "BLOCKED: $STAMP missing or duplicate key $1." >&2
    echo "Run: sh seed/omc/verify-compiler.sh" >&2
    exit 1
  }
  if [ "$_v" != "$2" ]; then
    echo "BLOCKED: $STAMP $1 mismatch (want=$2 got=${_v:-empty})." >&2
    echo "Run: sh seed/omc/verify-compiler.sh" >&2
    exit 1
  fi
}

index_sha() {
  if ! git cat-file -e ":$1" 2>/dev/null; then
    echo "BLOCKED: required staged path missing from index: $1" >&2
    exit 1
  fi
  if ! git show ":$1" > "$TMP_BLOB"; then
    echo "BLOCKED: git show failed for required staged path: $1" >&2
    exit 1
  fi
  _h=$(sha256_file "$TMP_BLOB") || {
    echo "BLOCKED: sha256 failed for required staged path: $1" >&2
    exit 1
  }
  case "$_h" in
    [0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f])
      printf '%s\n' "$_h"
      ;;
    *)
      echo "BLOCKED: invalid sha256 digest for staged path: $1" >&2
      exit 1
      ;;
  esac
}

bash "$MAN_TOOL" --mode index > "$TMP_MOUT" || {
  echo "BLOCKED: staged manifest verification failed." >&2
  exit 1
}

WANT_MAN=$(sed -n 's/^sha256=//p' "$TMP_MOUT" | head -n 1)
WANT_FILES=$(sed -n 's/^files=//p' "$TMP_MOUT" | head -n 1)
require_stamp_exact composition_manifest_source worktree
if [ -z "$WANT_FILES" ]; then
  echo "BLOCKED: empty manifest file count." >&2
  exit 1
fi
require_stamp_exact composition_manifest_files "$WANT_FILES"
if [ -z "$WANT_MAN" ]; then
  echo "BLOCKED: empty manifest sha256." >&2
  exit 1
fi
require_stamp_exact composition_manifest_sha256 "$WANT_MAN"

WANT_OM=$(index_sha seed/omc/omc.om)
require_stamp_exact omc_om_sha256 "$WANT_OM"

for pair in "seed/out/omc:omc_a64_sha256" "seed/out/omc-macos:omc_macos_sha256" "seed/out/omc-x86_64:omc_x86_sha256"; do
  fpath=${pair%%:*}
  fkey=${pair#*:}
  WANT_B=$(index_sha "$fpath")
  require_stamp_exact "$fkey" "$WANT_B"
done

OS=$(uname -s)
if [ "$OS" = "Linux" ]; then
  WANT_BIN=$(index_sha seed/out/omc)
  require_stamp_exact omc_bin_sha256 "$WANT_BIN"
  require_stamp_exact qualification_scope FULL_RELEASE_LINUX
elif [ "$OS" = "Darwin" ]; then
  WANT_BIN=$(index_sha seed/out/omc-macos)
  require_stamp_exact omc_bin_sha256 "$WANT_BIN"
fi

REQ="corpus diff enc suites crucible uni_m1 uni_m2 uni_m3 uni_m4 uni_m5 uni_m6 uni_m7 uni_m8"
if [ "$OS" = "Linux" ]; then
  REQ="$REQ strict_release"
fi
for k in $REQ; do
  require_stamp_exact "$k" PASS
done
exit 0
EOF
chmod 755 "$HOOK"
echo "Installed pre-commit compiler stamp hook -> $HOOK"
