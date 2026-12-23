#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
REPO_ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"
DEFAULT_EXPECTED="c1a9fc97b26324bc04c3e173048f278fbba952082f1cb9d4d73a3a8d1dde032a"
CANON_FILE="$REPO_ROOT/docs/CANONICAL_LICENSE.sha256"
EXCLUSIONS_TSV="$REPO_ROOT/LICENSE_EXCLUSIONS.tsv"

if [ -f "$CANON_FILE" ]; then
  EXPECTED="$(awk "NR==1{print \$1}" "$CANON_FILE")"
else
  EXPECTED="$DEFAULT_EXPECTED"
fi
if [ "$EXPECTED" != "$DEFAULT_EXPECTED" ]; then
  echo "LICENSE FAIL: $CANON_FILE hash=$EXPECTED does not match canonical SRCL-1.3 $DEFAULT_EXPECTED" >&2
  exit 1
fi

TRADEMARK_MARKER="Section 6 of the Sovereign Resource Commons License 1\.3 \(SRCL-1\.3\) does not grant trademark rights\."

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
  tr "\r\n" "  " | tr -s " " | grep -Eq "$TRADEMARK_MARKER"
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
      echo "LICENSE FAIL $r: NOTICE missing SRCL-1.3 Section 6 trademark marker" >&2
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
  if [ ! -f "$dir/LICENSE" ]; then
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
  if [ -e "$dir/LICENSE.md" ] || [ -e "$dir/LICENSE.txt" ]; then
    echo "LICENSE FAIL $dir: conflicting LICENSE.md or LICENSE.txt at root" >&2
    fail=$((fail + 1))
    continue
  fi
  if [ ! -f "$dir/NOTICE" ]; then
    echo "LICENSE FAIL $dir: missing root NOTICE" >&2
    fail=$((fail + 1))
    continue
  fi
  if ! notice_has_marker < "$dir/NOTICE"; then
    echo "LICENSE FAIL $dir: NOTICE missing SRCL-1.3 Section 6 trademark marker" >&2
    fail=$((fail + 1))
    continue
  fi
  echo "LICENSE PASS $dir ($got)"
done

[ "$fail" -eq 0 ]
