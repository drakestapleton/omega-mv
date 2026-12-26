#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
REPO_ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"
# Read the same pin that the native gate compiles. A missing or divergent
# checksum file is a packaging error, including on a fresh CI checkout.
EXPECTED=$(awk '$1=="text" && $2=="lgt_lic_sha" {gsub(/"/, "", $3); print $3}' "$REPO_ROOT/om/law_gate.om")
CANON_FILE="$REPO_ROOT/docs/CANONICAL_LICENSE.sha256"
EXCLUSIONS_TSV="$REPO_ROOT/LICENSE_EXCLUSIONS.tsv"

if [ "${#EXPECTED}" -ne 64 ] || ! printf '%s\n' "$EXPECTED" | grep -Eq '^[0-9a-f]{64}$' ||
   ! printf '%s  LICENSE\n' "$EXPECTED" | cmp -s - "$CANON_FILE"; then
  echo "LICENSE FAIL: $CANON_FILE disagrees with the native MIT pin" >&2
  exit 1
fi

hash_stdin() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum | awk "{print \$1}"
  else
    shasum -a 256 | awk "{print \$1}"
  fi
}

is_excluded() {
  if [ -f "$EXCLUSIONS_TSV" ]; then
    awk -F "\t" -v r="$1" "NR>1 && \$1==r {found=1; exit} END {exit(found?0:1)}" "$EXCLUSIONS_TSV"
    return $?
  fi
  case " cJSON ggml git klib lua lz4 sqlite zlib zstd MojoLlama encounter hive-not-swarm " in
    *" $1 "*) return 0 ;;
    *) return 1 ;;
  esac
}

notice_has_marker() {
  awk '/^License identifier:/ {n++; if ($0 != "License identifier: MIT") bad=1}
       grant && $0=="documentation in this revision under the MIT License in LICENSE." {n++}
       {grant=($0=="Drake Stapleton licenses the first-party software and its accompanying")}
       END {exit (n==1 && !bad ? 0 : 1)}'
}

# Check the original tree before a standalone copy can rewrite a header.
# Preserve release history, archived terms and immutable evidence verbatim.
check_omega_sources() {
  [ -f "$1/seed/omc/uni/omc-uni.units" ] || return 0
  source_root=$1
  if [ -e "$source_root/.git" ]; then
    set --
  else
    set -- --no-index --exclude-standard
  fi
  if git -C "$source_root" grep "$@" -IilE '[S]PDX-License-Identifier:([[:blank:]]*SRCL|[^[:cntrl:]]*LicenseRef-SRCL)([-.[:space:]]|$)' \
      -- . ':!evidence/**' ':!docs/evidence/**' ':!docs/releases/**' ':!docs/srcl/**' \
      ':!si/release-*/**' ':!intelligence/resir/receipts/**' ':!build/**'; then
    echo "LICENSE FAIL $source_root: stale license identifier in current Omega source" >&2
    return 1
  else
    [ "$?" -eq 1 ] || { echo "LICENSE FAIL $source_root: source scan failed" >&2; return 1; }
  fi
}

if [ "${1:-}" = "--spark-catalog" ]; then
  CATALOG="${2:-$HOME/interplane-store-owner/catalog.tsv}"
  GIT_ROOT="${3:-$HOME/git}"
  pass=0
  fail=0
  skipped=0
  repos=$(awk -F"\t" "\$5==\"public\"{print \$1}" "$CATALOG" | sort)
  for r in $repos; do
    if is_excluded "$r"; then
      skipped=$((skipped + 1))
      continue
    fi
    bare="$GIT_ROOT/$r.git"
    if [ ! -d "$bare" ]; then
      echo "LICENSE FAIL $r: missing bare repo $bare" >&2
      fail=$((fail + 1))
      continue
    fi
    if ! git -C "$bare" cat-file -e HEAD:LICENSE 2>/dev/null; then
      echo "LICENSE FAIL $r: missing root LICENSE" >&2
      fail=$((fail + 1))
      continue
    fi
    got=$(git -C "$bare" show HEAD:LICENSE | hash_stdin)
    if [ "$got" != "$EXPECTED" ]; then
      echo "LICENSE FAIL $r: LICENSE sha256=$got expected=$EXPECTED" >&2
      fail=$((fail + 1))
      continue
    fi
    if git -C "$bare" cat-file -e HEAD:LICENSE.md 2>/dev/null || git -C "$bare" cat-file -e HEAD:LICENSE.txt 2>/dev/null; then
      echo "LICENSE FAIL $r: conflicting LICENSE.md or LICENSE.txt at root" >&2
      fail=$((fail + 1))
      continue
    fi
    if ! git -C "$bare" cat-file -e HEAD:NOTICE 2>/dev/null; then
      echo "LICENSE FAIL $r: missing root NOTICE" >&2
      fail=$((fail + 1))
      continue
    fi
    if ! git -C "$bare" show HEAD:NOTICE | notice_has_marker; then
      echo "LICENSE FAIL $r: NOTICE must identify MIT exactly once" >&2
      fail=$((fail + 1))
      continue
    fi
    pass=$((pass + 1))
  done
  echo "SPARK_CATALOG_LICENSE_AUDIT pass=$pass fail=$fail excluded=$skipped expected=$EXPECTED"
  [ "$fail" -eq 0 ]
  exit $?
fi

if [ "$#" -eq 0 ]; then
  set -- .
fi

fail=0
for dir in "$@"; do
  if [ ! -f "$dir/LICENSE" ] || [ -L "$dir/LICENSE" ]; then
    echo "LICENSE FAIL $dir: missing root LICENSE" >&2
    fail=$((fail + 1))
    continue
  fi
  got=$(hash_stdin < "$dir/LICENSE")
  if [ "$got" != "$EXPECTED" ]; then
    echo "LICENSE FAIL $dir: LICENSE sha256=$got expected=$EXPECTED" >&2
    fail=$((fail + 1))
    continue
  fi
  if [ -e "$dir/LICENSE.md" ] || [ -e "$dir/LICENSE.txt" ] || [ -L "$dir/LICENSE.md" ] || [ -L "$dir/LICENSE.txt" ]; then
    echo "LICENSE FAIL $dir: conflicting LICENSE.md or LICENSE.txt at root" >&2
    fail=$((fail + 1))
    continue
  fi
  if [ ! -f "$dir/NOTICE" ] || [ -L "$dir/NOTICE" ]; then
    echo "LICENSE FAIL $dir: missing root NOTICE" >&2
    fail=$((fail + 1))
    continue
  fi
  if ! notice_has_marker < "$dir/NOTICE"; then
    echo "LICENSE FAIL $dir: NOTICE must identify MIT exactly once" >&2
    fail=$((fail + 1))
    continue
  fi
  if ! check_omega_sources "$dir"; then
    fail=$((fail + 1))
    continue
  fi
  echo "LICENSE PASS $dir ($got)"
done

[ "$fail" -eq 0 ]
