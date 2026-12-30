#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
ARCH=$(uname -m)
W=$(mktemp -d "${TMPDIR:-/tmp}/omega_relgate.XXXXXX")
trap 'rm -rf "$W"' EXIT INT TERM

# Each native runner starts with an empty output directory. The publish step
# derives the sovereign run identity from OMEGA_RELEASE_* independently of all
# four target captures (zero GitLab CI dependency).
digest() {
  if [ "$(uname -s)" = Darwin ]; then shasum -a 256 "$@"; else sha256sum "$@"; fi
}

valid_token() {
  case "$1" in
    ""|*..*|*/*) return 1 ;;
  esac
  printf '%s\n' "$1" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9._:-]{0,63}$'
}

valid_job_id() {
  case "$1" in
    ""|*..*|*/*) return 1 ;;
  esac
  printf '%s\n' "$1" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$'
}

valid_repo_id() {
  case "$1" in
    ""|*..*|/*|*/) return 1 ;;
  esac
  printf '%s\n' "$1" | grep -Eq '^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$'
}

identify_run() {
  cd "$ROOT"
  release_repo="${OMEGA_RELEASE_REPO:-drakestapleton/omega-mv}"
  release_run="${OMEGA_RELEASE_RUN:-}"
  release_commit="${OMEGA_RELEASE_COMMIT:-}"
  if ! valid_repo_id "$release_repo"; then
    echo "FAIL invalid OMEGA_RELEASE_REPO" >&2
    exit 1
  fi
  if ! valid_token "$release_run"; then
    echo "FAIL missing or invalid OMEGA_RELEASE_RUN" >&2
    exit 1
  fi
  if ! printf '%s\n' "$release_commit" | grep -Eq '^[0-9a-f]{40}$'; then
    echo "FAIL missing or invalid OMEGA_RELEASE_COMMIT" >&2
    exit 1
  fi
  test "$(git rev-parse HEAD)" = "$release_commit" || { echo "FAIL OMEGA_RELEASE_COMMIT does not match HEAD" >&2; exit 1; }
  git diff --exit-code HEAD --quiet || { echo "FAIL tracked changes since checkout" >&2; exit 1; }
  test -z "${QEMU:-}${OMC_BIN:-}${OMC_TARGET:-}"
  printf '%s\n' "$release_repo" "$release_run" "$release_commit" > "$W/identity"
  digest "$W/identity" > "$W/id.sha"
  run_id=$(cut -d' ' -f1 "$W/id.sha")
}

capture() {
  identify_run
  release_job="${OMEGA_RELEASE_JOB:-}"
  if ! valid_job_id "$release_job"; then
    echo "FAIL missing or invalid OMEGA_RELEASE_JOB" >&2
    exit 1
  fi
  host=$(uname -sm)
  case "$1/$host" in
    "macos-arm64/Darwin arm64") compiler=seed/out/omc-macos ;;
    "linux-x86_64/Linux x86_64") compiler=seed/out/omc-x86_64 ;;
    "linux-arm64/Linux aarch64"|"nvidia-gb10/Linux aarch64") compiler=seed/out/omc ;;
    *) echo "FAIL native runner required for $1, got $host" >&2; exit 1 ;;
  esac
  job=build/release/$1
  mkdir -p build/release
  mkdir "$job" || { echo "FAIL reused job directory $job" >&2; exit 1; }
  digest si/release/CURRENT.tsv "$compiler" > "$job/inputs"
  {
    printf '%s\n' "$release_commit" "$run_id"
    head -1 "$job/inputs" | cut -d' ' -f1
    printf '%s\n' "$host"
  } > "$job/verdict.tsv"
  {
    printf 'run=%s job=%s commit=%s target=%s\n' "$run_id" "$release_job" "$release_commit" "$1"
    date -u +start=%Y-%m-%dT%H:%M:%SZ
    printf 'command=sh si/release/test_release_gate.sh --capture %s\n' "$1"
    printf 'platform=%s\n' "$host"
    uname -srm
    cat "$job/inputs"
    case "$1" in
      macos-arm64) sysctl -n hw.model ;;
      nvidia-gb10) nvidia-smi --query-gpu=name,driver_version --format=csv,noheader ;;
      *) grep -m1 -E 'model name|CPU part' /proc/cpuinfo ;;
    esac
  } > "$job/start"
  cat "$job/start" > "$job/output.log"
  # Run the actual workload in a separate shell with errexit enabled.
  status=0
  sh "$ROOT/si/release/test_release_gate.sh" --workload "$1" "$compiler" >> "$job/output.log" 2>&1 || status=$?
  {
    date -u +end=%Y-%m-%dT%H:%M:%SZ
    printf 'exit=%s\n' "$status"
  } > "$job/end"
  cat "$job/end" >> "$job/output.log"
  cat "$job/output.log"
  test "$status" = 0 || exit "$status"
  git diff --exit-code HEAD --quiet || { echo "FAIL tracked changes during workload" >&2; exit 1; }
  digest si/release/CURRENT.tsv "$compiler" > "$W/after"
  cmp "$W/after" "$job/inputs"
  case "$1" in
    nvidia-gb10)
      grep -q '^NVIDIA GB10,' "$job/start"
      grep -q '^PASS 6E GB10 hardware gate XID_DELTA=0 ' "$job/output.log"
      grep '^STRICT_GATE_TSV[[:space:]]' "$job/output.log" > "$W/strict"
      cut -f2,3,4,17,18 "$W/strict" >> "$job/verdict.tsv" ;;
    macos-arm64)
      tail -1 "$job/inputs" | cut -d' ' -f1 >> "$job/verdict.tsv"
      grep -q '^PASS live_a64macos_write ' "$job/output.log"
      grep -q '^PASS neg_bad_type ' "$job/output.log"
      grep -x 'GATE-MACOS-LIB PASS' "$job/output.log" >> "$job/verdict.tsv"
      grep -x 'GATE-MACOS PASS' "$job/output.log" >> "$job/verdict.tsv" ;;
    *)
      tail -1 "$job/inputs" | cut -d' ' -f1 >> "$job/verdict.tsv"
      grep -x 'PASS hello' "$job/output.log" >> "$job/verdict.tsv"
      grep -x 'PASS err03_unknown_name' "$job/output.log" >> "$job/verdict.tsv" ;;
  esac
  (cd "$job"; digest start inputs output.log end verdict.tsv > launcher.sha256; cat launcher.sha256)
}

case "${1:-}" in
  --rust-stream-native)
    # A host test for a freshly built compiler, separate from release admission.
    case "$(uname -sm)" in
      'Linux x86_64') target=x86linux; compiler=$ROOT/seed/out/omc-x86_64 ;;
      'Linux aarch64') target=a64linux; compiler=$ROOT/seed/out/omc ;;
      'Darwin arm64') target=a64macos; compiler=$ROOT/seed/out/omc-macos ;;
      *) echo 'unsupported stream host' >&2; exit 2 ;;
    esac
    compiler=${2:-$compiler}
    digest "$compiler"
    cat >"$W/sample.rs" <<'RS'
pub fn scale(x: u32) -> u32 { return ((x * 7 + 3) ^ 2) % 47; }
pub fn mixed(x: u32) -> u32 { return (((x - 4) / 3) & 7) | 64; }
pub fn hi(x: u32) -> u32 { return x + 65536 + 1 + 2 + 3 + 4 + 5; }
pub fn main() -> u8 {
    if scale(7) != 7 { return 3; };
    if mixed(16) != 68 { return 4; };
    if hi(1) != 65552 { return 5; };
    return 0;
}
RS
    compile_stream() {
      "$compiler" --mode rust --stream --target "$target" --out "$W/$1" <"$W/$2"
    }
    run_stream() {
      if [ "$target" = a64macos ]; then
        codesign --verify "$W/$1" && "$W/$1" < "$W/$1.records"
      else
        "$W/$1"
      fi
    }
    compile_stream good sample.rs
    run_stream good
    digest "$W/good" >"$W/before"
    sed 's/!= 68/!= 69/' "$W/sample.rs" >"$W/changed.rs"
    compile_stream changed changed.rs
    rc=0
    run_stream changed || rc=$?
    test "$rc" = 4
    printf '@\n' >>"$W/sample.rs"
    rc=0
    compile_stream bad sample.rs || rc=$?
    test "$rc" = 61
    test ! -e "$W/bad" && test ! -e "$W/bad.records" || exit 1
    if [ "$target" = a64macos ]; then
      digest "$W/good.records" >>"$W/before"
      if compile_stream good changed.rs; then exit 1; fi
    fi
    digest "$W/good" >"$W/after"
    if [ "$target" = a64macos ]; then digest "$W/good.records" >>"$W/after"; fi
    cmp "$W/before" "$W/after"
    echo "RUST_STREAM_NATIVE PASS $target"
    exit 0 ;;
  --rust-scale)
    cd "$ROOT"
    test "$ARCH" = aarch64
    sha256sum -c seed/out/omc.sha256
    # Exercise the stream parser across input refills and retain a good output on error.
    printf 'pub fn triple(x: u32) -> u32 { return x * 3; }\n' >"$W/feed.rs"
    head -c 1048578 /dev/zero | tr '\000' ' ' >>"$W/feed.rs"
    printf 'pub fn main() -> u8 { let n: u32 = triple(17); if n != 51 { return 1; }; return 0; }\n' >>"$W/feed.rs"
    seed/out/omc --mode rust --stream --out "$W/good" <"$W/feed.rs"
    "$W/good"
    sha256sum "$W/good" >"$W/before"
    sed 's/!= 51/!= 52/' "$W/feed.rs" >"$W/changed.rs"
    seed/out/omc --mode rust --stream --out "$W/changed" <"$W/changed.rs"
    rc=0
    "$W/changed" || rc=$?
    test "$rc" = 1
    printf 'pub fn broken(' >>"$W/feed.rs"
    if seed/out/omc --mode rust --stream --out "$W/good" <"$W/feed.rs"; then exit 1; fi
    sha256sum -c "$W/before"
    # Same layout with different values, then one value beyond unsigned 16 bits.
    cat >"$W/width.rs" <<'RS'
pub fn a(x: u32) -> u32 { return x + 65534 + 1 + 2 + 3 + 4 + 5; }
pub fn b(x: u32) -> u32 { return x + 65535 + 1 + 2 + 3 + 4 + 5; }
pub fn c(x: u32) -> u32 { return x + 65536 + 1 + 2 + 3 + 4 + 5; }
pub fn main() -> u8 {
    if a(1) != 65550 { return 1; };
    if b(1) != 65551 { return 2; };
    if c(1) != 65552 { return 3; };
    return 0;
}
RS
    seed/out/omc --mode rust --stream --out "$W/width" <"$W/width.rs" 2>"$W/width.err"
    test ! -s "$W/width.err"
    "$W/width"
    sed 's/65535/65X35/' "$W/width.rs" >"$W/invalid.rs"
    rc=0
    seed/out/omc --mode rust --stream --out "$W/invalid" <"$W/invalid.rs" 2>"$W/invalid.err" || rc=$?
    test "$rc" = 61 && test ! -e "$W/invalid" || exit 1
    grep -q 'line 2$' "$W/invalid.err"
    # Exercise both table growth and lookups beyond the former last slot.
    for helpers in 255 256 257; do
      for called in 1 "$helpers"; do
        for i in $(seq 1 "$helpers"); do
          printf 'pub fn helper%s(v: u32) -> u32 { return v; }\n' "$i"
        done >"$W/test.rs"
        printf 'pub fn main() -> u8 { let n: u32 = helper%s(12); if n != 12 { return 1; } return 0; }\n' "$called" >>"$W/test.rs"
        seed/out/omc --mode rust --out "$W/case$helpers-$called" <"$W/test.rs"
        "$W/case$helpers-$called"
      done
    done
    head -c 1048578 /dev/zero | tr '\000' '\n' >"$W/test.rs"
    printf 'pub fn main() -> u8 { return 0; }\n' >>"$W/test.rs"
    seed/out/omc --mode rust --out "$W/blank" <"$W/test.rs"
    "$W/blank"
    for size in 16777215 16777216 16777217; do
      printf 'pub fn main() -> u8 { return 0; }\n' >"$W/test.rs"
      head -c "$size" /dev/zero | tr '\000' ' ' >>"$W/test.rs"
      truncate -s "$size" "$W/test.rs"
      seed/out/omc --mode rust --out "$W/app$size" <"$W/test.rs"
      "$W/app$size"
    done
    printf '@\n' >>"$W/test.rs"
    rc=0
    seed/out/omc --mode rust <"$W/test.rs" >"$W/bad" 2>"$W/diagnostic" || rc=$?
    test "$rc" = 61 && test ! -s "$W/bad" || exit 1
    grep -q 'syntax error' "$W/diagnostic"
    echo 'RUST_SCALE PASS'
    exit 0 ;;
  --guide)
    # Package only tracked inputs, with paths relative to the offline guide.
    cd "$ROOT"
    test "$ARCH" = aarch64
    test -z "$(git status --porcelain --untracked-files=no)"
    test "$(git rev-parse HEAD)" = "${OMEGA_RELEASE_COMMIT:-$(git rev-parse HEAD)}"
    sha256sum -c seed/out/omc.sha256
    bash si/harness/examples/gate.sh seed/out/omc
    seed/out/omc <si/release/gallery.om >"$W/gallery"
    chmod +x "$W/gallery"
    git ls-files -z -- '*.jpg' '*.jpeg' '*.png' '*.svg' '*.webp' '*.gif' >"$W/images"
    mkdir "$W/guide"
    "$W/gallery" <"$W/images" >"$W/guide/GALLERY.md"
    if printf 'partial.png' | "$W/gallery" >/dev/null; then
      echo 'FAIL accepted incomplete gallery input' >&2
      exit 1
    fi
    git ls-files -z -- LICENSE NOTICE ACKNOWLEDGMENTS.md si/release/CURRENT.tsv \
      docs/handbook docs/PROMPT-KIT.md si/harness/prompts si/harness/examples \
      'si/harness/skills/*/examples/*' apps/omega-diffusion/img/compiler.tsv \
      apps/omega-diffusion/docs/MEDIA.md >"$W/text"
    cat "$W/images" "$W/text" >"$W/paths"
    xargs -0 sha256sum <"$W/paths" >"$W/guide/SHA256SUMS.txt"
    tar -cf "$W/files.tar" --null -T "$W/paths"
    tar -xf "$W/files.tar" -C "$W/guide"
    git rev-parse HEAD >"$W/guide/REVISION"
    (
      cd "$W/guide"
      test -s apps/omega-diffusion/img/compiler.tsv
      test -s docs/PROMPT-KIT.md
      test -s si/harness/prompts/OMEGA-SYSTEM-PROMPT.md
      sha256sum GALLERY.md REVISION >>SHA256SUMS.txt
      sha256sum -c --quiet SHA256SUMS.txt
    )
    mkdir -p build
    tar -czf build/omega-guide.tar.gz -C "$W/guide" .
    echo "GUIDE PASS $(git rev-parse HEAD)"
    exit 0 ;;
  --capture) test "$#" = 2; capture "$2"; exit 0 ;;
  --workload)
    case "$2" in
      macos-arm64)
        test "$(sysctl -n hw.optional.arm64)" = 1
        codesign -v "$3"
        sh seed/omc/gate-macos-lib.sh "$3"
        sh seed/macos/gate-macos.sh "$3" ;;
      nvidia-gb10)
        bash seed/omc/gate-release-strict.sh --gb10 ;;
      linux-arm64|linux-x86_64)
        for example in hello err03_unknown_name; do
          { if [ "$2" = linux-x86_64 ]; then printf 'target x86linux\n'; fi
            cat "si/harness/examples/$example.om"
          } > "$W/source"
          rc=0
          "$3" < "$W/source" > "$W/program" || rc=$?
          echo "$example compile=$rc"
          if [ "$example" = hello ]; then
            test "$rc" = 0
            chmod +x "$W/program"
            digest "$W/program"
            "$W/program" > "$W/actual"
            cmp si/harness/examples/hello.stdout "$W/actual"
          else
            test "$rc" = 3
          fi
          echo "PASS $example"
        done ;;
      *) exit 2 ;;
    esac
    exit 0 ;;
  --publish) test "$#" = 1; identify_run ;;
  "") test "$#" = 0 ;;
  *) echo "usage: $0 [--capture TARGET|--publish]" >&2; exit 2 ;;
esac

# A matching manifest is insufficient when the declared project license
# has changed. Verify the same MIT policy as the native and catalog gates.
sh "$ROOT/si/harness/scripts/check-license.sh" "$ROOT"

QEMU="${QEMU:-}"
TARGET_HDR=""
if [ -n "${OMC_BIN:-}" ]; then
  OMC="$OMC_BIN"
  if [ "${OMC_TARGET:-}" = "x86linux" ]; then
    TARGET_HDR="target x86linux\n"
  fi
elif [ "$ARCH" = "x86_64" ] || [ "$ARCH" = "amd64" ]; then
  OMC="$ROOT/seed/out/omc-x86_64"
  TARGET_HDR="target x86linux\n"
elif [ "$(uname -s)" = "Darwin" ]; then
  OMC="$ROOT/seed/out/omc-macos"
  TARGET_HDR="target a64macos\n"
else
  OMC="$ROOT/seed/out/omc"
fi

if [ ! -x "$OMC" ]; then
  echo "FAIL release_gate compiler missing: $OMC" >&2
  exit 1
fi

run_host() {
  if [ -n "$QEMU" ]; then
    "$QEMU" "$@"
  else
    "$@"
  fi
}

compile_host() {
  { if [ -n "$TARGET_HDR" ]; then printf "$TARGET_HDR"; fi
    cat
  } > "$W/host.om"
  run_host "$OMC" < "$W/host.om" > "$W/$1"
  chmod 755 "$W/$1"
  if [ "$(uname -s)" = Darwin ] && [ -z "$QEMU" ]; then
    codesign -s - -f "$W/$1" >/dev/null 2>&1
  fi
}

# Check every .om input using the actual manifest reader, including code
# that will be embedded as a source literal. A tag or file name is not a grant.
compile_host compose < "$ROOT/seed/omc/uni/omc_compose.om"
run_host "$W/compose" --check-mit --root "$ROOT" \
  --manifest "$ROOT/seed/omc/uni/omc-uni.units" --out "$W/checked.om"
test -s "$W/checked.om"
printf 'source:sample sample.om\n' > "$W/case.units"
for prefix in 'om2' 'target a64macos'; do
  for header in 'note SPDX-License-Identifier: Apache-2.0' 'note no license'; do
    printf '%s\n%s\n' "$prefix" "$header" > "$W/sample.om"
    rc=0
    run_host "$W/compose" --check-mit --root "$W" --manifest "$W/case.units" \
      --out "$W/rejected.om" 2>"$W/reject.log" || rc=$?
    if [ "$rc" != 6 ] || [ -e "$W/rejected.om" ] ||
       ! grep -Fqx "omc_compose: MIT header required for release unit: $W/sample.om" "$W/reject.log"; then
      echo "FAIL composer release header control" >&2
      exit 1
    fi
  done
done
run_host "$W/compose" --root "$W" --manifest "$W/case.units" --out "$W/custom.om"
test -s "$W/custom.om"
echo "PASS MIT composition and header refusal controls"

{ printf 'om2\n'
  sed '/^om2$/d' "$ROOT/seed/ng/sha256.om" "$ROOT/si/release/release_gate.om"
} > "$W/gate.om"
compile_host release_gate < "$W/gate.om"
run_gate() { run_host "$W/release_gate" "$@"; }

publish_head=""
gpu=build/release/nvidia-gb10/verdict.tsv
mac=build/release/macos-arm64/verdict.tsv
arm=build/release/linux-arm64/verdict.tsv
x86=build/release/linux-x86_64/verdict.tsv

check_launch() (
  case "$2" in
    macos-arm64) compiler=seed/out/omc-macos ;;
    linux-x86_64) compiler=seed/out/omc-x86_64 ;;
    linux-arm64|nvidia-gb10) compiler=seed/out/omc ;;
    *) exit 1 ;;
  esac
  digest si/release/CURRENT.tsv "$compiler" > "$W/inputs" || exit 1
  cd "$1" || exit 1
  cmp inputs "$W/inputs" || exit 1
  # Compare only these exact outputs, even if the uploaded manifest is empty
  # or has extra paths. Timestamps and commands are part of the raw trace.
  digest start inputs output.log end verdict.tsv > "$W/checked" || exit 1
  cmp launcher.sha256 "$W/checked" || exit 1
  head -n "$(wc -l < start)" output.log | cmp - start || exit 1
  tail -2 output.log | cmp - end || exit 1
  test "$(tail -1 end)" = exit=0 || exit 1
  head -1 start | grep -Eq "^run=$run_id job=[A-Za-z0-9][A-Za-z0-9._-]{0,63} commit=$publish_head target=$2$" || exit 1
  case "$(head -1 start | cut -d' ' -f2)" in
    job=*..*|job=*/*) exit 1 ;;
  esac
  grep -Fxq "command=sh si/release/test_release_gate.sh --capture $2" start || exit 1
  stamp='[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z'
  grep -Eq "^start=$stamp$" start || exit 1
  grep -Eq "^end=$stamp$" end || exit 1
  LC_ALL=C awk -F= '/^start=/{s=$2; n++} /^end=/{e=$2; m++}
    END {exit !(n==1 && m==1 && s<=e)}' start end || exit 1
  grep -Fxq "platform=$(sed -n '4p' verdict.tsv)" start || exit 1
  grep -Fxq "$(head -1 inputs)" start || exit 1
  grep -Fxq "$(tail -1 inputs)" start || exit 1
  case "$2" in
    nvidia-gb10)
      grep -q '^NVIDIA GB10,' start || exit 1
      grep -Eq '^PASS 6A GB10 open concurrent VRAM-only access verified \(mem_avail_mib=[0-9]+, correctness only\)$' output.log || exit 1
      grep -q '^PASS 6D .* FULL_WORKLOAD_GPU_PASS$' output.log || exit 1
      grep -q '^PASS 6E GB10 hardware gate XID_DELTA=0 ' output.log || exit 1
      grep '^STRICT_GATE_TSV[[:space:]]' output.log | cut -f2,3,4,17,18 > "$W/strict"
      tail -1 verdict.tsv | cmp - "$W/strict" || exit 1
      test "$(cut -f3 "$W/strict")" = "$(tail -1 inputs | cut -d' ' -f1)" || exit 1 ;;
    macos-arm64)
      grep -q '^PASS live_a64macos_write ' output.log || exit 1
      grep -q '^PASS neg_bad_type ' output.log || exit 1
      grep -x 'GATE-MACOS-LIB PASS\|GATE-MACOS PASS' output.log > "$W/controls"
      tail -2 verdict.tsv | cmp - "$W/controls" || exit 1 ;;
    linux-*)
      grep -x 'hello compile=0' output.log >/dev/null || exit 1
      grep -x 'err03_unknown_name compile=3' output.log >/dev/null || exit 1
      grep -x 'PASS hello\|PASS err03_unknown_name' output.log > "$W/controls"
      tail -2 verdict.tsv | cmp - "$W/controls" || exit 1 ;;
  esac
  if [ "$2" != nvidia-gb10 ]; then
    test "$(sed -n '5p' verdict.tsv)" = "$(tail -1 inputs | cut -d' ' -f1)" || exit 1
  fi
)

# Uniqueness is a property of the four jobs together. Rechecking a single
# trace must exercise its contents, even if we already saw its job ID.
record_job() {
  job_id=$(head -1 "$1/start" | cut -d' ' -f2)
  case "$job_id" in
    job=*..*|job=*/*|"") return 1 ;;
    job=*) ;;
    *) return 1 ;;
  esac
  mkdir "$W/$job_id" 2>/dev/null
}

if [ "${1:-}" = --publish ]; then
  publish_head=$release_commit
  for target in linux-arm64 macos-arm64 linux-x86_64 nvidia-gb10; do
    check_launch "build/release/$target" "$target" || { echo "FAIL $target launcher record"; exit 1; }
    record_job "build/release/$target" || { echo "FAIL $target duplicate or unreadable job ID"; exit 1; }
  done
  run_gate "$ROOT" "$publish_head" "$run_id"
else
  echo "Metadata checks only. Publication requires fresh native jobs for all four targets."
  run_gate "$ROOT"
fi

tsv_get() {
  awk -F'\t' -v k="$1" '$1==k{print $2; exit}' "$2"
}

REL_VER=$(tsv_get release_version "$ROOT/si/release/CURRENT.tsv")
REL_SERIES=$(tsv_get release_series "$ROOT/si/release/CURRENT.tsv")
REL_TAG=$(tsv_get release_tag "$ROOT/si/release/CURRENT.tsv")
REL_NOTES=$(tsv_get release_notes "$ROOT/si/release/CURRENT.tsv")
REL_SUMS=$(tsv_get release_sums "$ROOT/si/release/CURRENT.tsv")
IMG0=$(tsv_get hero_image "$ROOT/si/release/CURRENT.tsv")
IMG1=$(tsv_get social_image "$ROOT/si/release/CURRENT.tsv")
IMG2=$(tsv_get release_img_1 "$ROOT/si/release/CURRENT.tsv")
IMG3=$(tsv_get release_img_2 "$ROOT/si/release/CURRENT.tsv")
PROOF_EVP=$(tsv_get proof_evp "$ROOT/si/release/CURRENT.tsv")
PROOF_OMEV2=$(tsv_get proof_omev2 "$ROOT/si/release/CURRENT.tsv")

for _req in "$REL_VER" "$REL_SERIES" "$REL_TAG" "$REL_NOTES" "$REL_SUMS" "$IMG0" "$IMG1" "$IMG2" "$IMG3" "$PROOF_EVP" "$PROOF_OMEV2"; do
  if [ -z "$_req" ]; then
    echo "FAIL test_release_gate missing required key in si/release/CURRENT.tsv" >&2
    exit 1
  fi
done

REL_TAG_RE=$(printf '%s' "$REL_TAG" | sed 's/[.[\*^$()+?{|]/\\&/g')
REL_SERIES_RE=$(printf '%s' "$REL_SERIES" | sed 's/[.[\*^$()+?{|]/\\&/g')

# Helper to build a fast shadow copy (symlinks for immutable heavy dirs/binaries, real copies for mutable files)
make_shadow() {
  dst="$1"
  rm -rf "$dst"
  mkdir -p "$dst/seed/out" "$dst/seed/omc/proofs" "$dst/si/release" \
           "$dst/$(dirname "$REL_SUMS")" "$dst/$(dirname "$REL_NOTES")" \
           "$dst/$(dirname "$PROOF_EVP")" "$dst/$(dirname "$PROOF_OMEV2")" \
           "$dst/$(dirname "$IMG0")" "$dst/$(dirname "$IMG1")" \
           "$dst/$(dirname "$IMG2")" "$dst/$(dirname "$IMG3")" \
           "$dst/si/harness/prompts" "$dst/docs/handbook"
  cp "$ROOT/LICENSE" "$ROOT/NOTICE" "$ROOT/README.md" "$ROOT/AGENTS.md" "$ROOT/CITATION.cff" "$dst/"
  mkdir -p "$dst/docs/licenses"
  cp "$ROOT/docs/licenses/Apache-2.0-WITH-LLVM-exception.txt" "$ROOT/docs/licenses/omega-bridge-NOTICE.txt" "$dst/docs/licenses/"
  cp "$ROOT/seed/README.md" "$dst/seed/README.md"
  ln -s "$ROOT/seed/omc/omc.om" "$dst/seed/omc/omc.om"
  ln -s "$ROOT/$PROOF_EVP" "$dst/$PROOF_EVP"
  ln -s "$ROOT/$PROOF_OMEV2" "$dst/$PROOF_OMEV2"
  if [ -f "$ROOT/seed/omc/proofs/rg_ubnd_sound.evp" ] && [ ! -e "$dst/seed/omc/proofs/rg_ubnd_sound.evp" ]; then
    ln -s "$ROOT/seed/omc/proofs/rg_ubnd_sound.evp" "$dst/seed/omc/proofs/rg_ubnd_sound.evp"
  fi
  if [ -f "$ROOT/seed/omc/proofs/rg_ubnd_sound.omev2" ] && [ ! -e "$dst/seed/omc/proofs/rg_ubnd_sound.omev2" ]; then
    ln -s "$ROOT/seed/omc/proofs/rg_ubnd_sound.omev2" "$dst/seed/omc/proofs/rg_ubnd_sound.omev2"
  fi
  ln -s "$ROOT/seed/out/omc" "$dst/seed/out/omc"
  ln -s "$ROOT/seed/out/omc-macos" "$dst/seed/out/omc-macos"
  ln -s "$ROOT/seed/out/omc-x86_64" "$dst/seed/out/omc-x86_64"
  cp "$ROOT/seed/out/omc.sha256" "$ROOT/seed/out/omc-macos.sha256" "$ROOT/seed/out/omc-x86_64.sha256" "$dst/seed/out/"
  cp "$ROOT/si/release/CURRENT.tsv" "$dst/si/release/CURRENT.tsv"
  if [ -n "$publish_head" ]; then
    for record in "$arm" "$mac" "$x86" "$gpu"; do
      mkdir -p "$dst/$(dirname "$record")"
      cp "$ROOT/$record" "$dst/$record"
    done
  fi
  cp "$ROOT/$REL_SUMS" "$dst/$REL_SUMS"
  cp "$ROOT/$REL_NOTES" "$dst/$REL_NOTES"
  cp "$ROOT/docs/PROMPT-KIT.md" "$dst/docs/PROMPT-KIT.md"
  cp "$ROOT/si/harness/prompts/OMEGA-SYSTEM-PROMPT.md" "$dst/si/harness/prompts/OMEGA-SYSTEM-PROMPT.md"
  cp "$ROOT/docs/handbook/README.md" "$ROOT/docs/handbook/03-language-specification.md" \
     "$ROOT/docs/handbook/04-compiler-and-ir.md" "$ROOT/docs/handbook/09-verification-gates-and-evidence.md" \
     "$dst/docs/handbook/"
  cp "$ROOT/$IMG0" "$dst/$IMG0"
  cp "$ROOT/$IMG1" "$dst/$IMG1"
  cp "$ROOT/$IMG2" "$dst/$IMG2"
  cp "$ROOT/$IMG3" "$dst/$IMG3"
}

resign_sums() {
  dst="$1"
  (cd "$dst" && sha256sum \
    LICENSE NOTICE docs/licenses/Apache-2.0-WITH-LLVM-exception.txt docs/licenses/omega-bridge-NOTICE.txt README.md "$REL_NOTES" \
    "$IMG0" "$IMG1" "$IMG2" "$IMG3" \
    seed/out/omc seed/out/omc-macos seed/out/omc-x86_64 \
    seed/omc/omc.om "$PROOF_EVP" "$PROOF_OMEV2" \
    si/release/CURRENT.tsv docs/PROMPT-KIT.md si/harness/prompts/OMEGA-SYSTEM-PROMPT.md AGENTS.md \
    > "$REL_SUMS")
}

mutants=0
run_mutant() {
  name="$1"
  want_msg="$2"
  d="$W/$name"
  shift 2
  make_shadow "$d"
  "$@" "$d"
  set +e
  if [ -n "$publish_head" ]; then
    out=$(run_gate "$d" "$publish_head" "$run_id" 2>&1)
  else
    out=$(run_gate "$d" 2>&1)
  fi
  rc=$?
  set -e
  if [ "$rc" -ne 1 ]; then
    echo "FAIL mutant $name expected rc=1 got rc=$rc out=$out" >&2
    exit 1
  fi
  first_line=$(printf '%s' "$out" | head -n 1)
  if [ "$first_line" != "$want_msg" ]; then
    echo "FAIL mutant $name expected exact line [$want_msg] got [$first_line] (full: [$out])" >&2
    exit 1
  fi
  echo "PASS mutant $name caught rc=$rc msg=$first_line"
  mutants=$((mutants + 1))
}

m_stale_pk() {
  sed -i.bak "s/# Omega ${REL_SERIES_RE} Agent Prompt Kit/# Omega 1.3 Agent Prompt Kit/" "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_stale_hb() {
  x86_sha=$(awk -F'\t' '$1=="omc_x86_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${x86_sha}/0000000000000000000000000000000000000000000000000000000000000000/" "$1/docs/handbook/README.md"
  rm -f "$1/docs/handbook/README.md.bak"
}
m_stale_seed() {
  src_sha=$(awk -F'\t' '$1=="omc_src_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${src_sha}/1111111111111111111111111111111111111111111111111111111111111111/" "$1/seed/README.md"
  rm -f "$1/seed/README.md.bak"
}
m_big_img() {
  # Pad the REAL valid JPEG (preserving exact magic bytes) past 1,048,576 bytes to isolate max_image_bytes!
  cur_sz=$(wc -c < "$1/$IMG1" | tr -d ' ')
  pad=$((1048577 - cur_sz))
  dd if=/dev/zero bs="$pad" count=1 >> "$1/$IMG1" 2>/dev/null
  resign_sums "$1"
}
m_embedded_license() {
  # Replace only the shadow symlink. Include a NUL before the stale text.
  bin="$1/seed/out/omc-macos"
  test -L "$bin"
  rm "$bin"
  printf 'example\000note SPDX-License-Identifier: %s%s' 'LicenseRef-' 'SrCl-1.3' > "$bin"
}
m_missing_notice() {
  sed '/  NOTICE$/d' "$1/$REL_SUMS" > "$1/without-notice"
  mv "$1/without-notice" "$1/$REL_SUMS"
}
m_changed_llvm() {
  printf '\n' >> "$1/docs/licenses/Apache-2.0-WITH-LLVM-exception.txt"
}
m_banned() {
  printf '\nLanguage %s comparison\n' 'Index' >> "$1/$REL_NOTES"
  resign_sums "$1"
}
m_zero_cuda() {
  printf '\nZero-CUDA runtime\n' >> "$1/README.md"
  resign_sums "$1"
}
m_zero_python() {
  printf '\nZero Python helpers\n' >> "$1/docs/PROMPT-KIT.md"
  resign_sums "$1"
}
m_zero_c() {
  printf '\nBuilt with zero %s.\n' 'C' >> "$1/$REL_NOTES"
  resign_sums "$1"
}

m_stale_readme_hash() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${a64_sha}/5bfaaa84c2be479d5d8df574e5311c8cd433ae6c5494066063121db30b607c37/" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_swapped_image() {
  cp "$1/$IMG0" "$1/$IMG1"
  resign_sums "$1"
}
m_wrong_release_img_size() {
  hero_bytes=$(awk -F'\t' '$1=="hero_image_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  hero_comma=$(printf '%s' "$hero_bytes" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  bad_bytes=$((hero_bytes + 1))
  bad_comma=$(printf '%s' "$bad_bytes" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  sed -i.bak "s/${hero_comma}/${bad_comma}/g" "$1/$REL_NOTES"
  rm -f "$1/$REL_NOTES.bak"
  resign_sums "$1"
}
m_stale_prompt_kit_tag() {
  sed -i.bak "s/at tag ${REL_TAG_RE}/at tag v1.7.2/" "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_swapped_readme_hashes() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  mac_sha=$(awk -F'\t' '$1=="omc_macos_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak -e "s/${a64_sha}/__SWAP_TMP__/g" -e "s/${mac_sha}/${a64_sha}/g" -e "s/__SWAP_TMP__/${mac_sha}/g" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_swapped_release_img_bytes() {
  h_b=$(awk -F'\t' '$1=="hero_image_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  s_b=$(awk -F'\t' '$1=="social_image_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  h_c=$(printf '%s' "$h_b" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  s_c=$(printf '%s' "$s_b" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  sed -i.bak -e "s/${h_c}/__SWAP_B__/g" -e "s/${s_c}/${h_c}/g" -e "s/__SWAP_B__/${s_c}/g" "$1/$REL_NOTES"
  rm -f "$1/$REL_NOTES.bak"
  resign_sums "$1"
}
m_swapped_release_img_hashes() {
  h_h=$(awk -F'\t' '$1=="hero_image_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  s_h=$(awk -F'\t' '$1=="social_image_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak -e "s/${h_h}/__SWAP_H__/g" -e "s/${s_h}/${h_h}/g" -e "s/__SWAP_H__/${s_h}/g" "$1/$REL_NOTES"
  rm -f "$1/$REL_NOTES.bak"
  resign_sums "$1"
}
m_prefix_prompt_kit_tag() {
  sed -i.bak "s/at tag ${REL_TAG_RE}/at tag ${REL_TAG}1/" "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_swapped_prompt_kit_hashes() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  mac_sha=$(awk -F'\t' '$1=="omc_macos_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak -e "s/${a64_sha}/__SWAP_PK__/g" -e "s/${mac_sha}/${a64_sha}/g" -e "s/__SWAP_PK__/${mac_sha}/g" "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_swapped_handbook_hashes() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  mac_sha=$(awk -F'\t' '$1=="omc_macos_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak -e "s/${a64_sha}/__SWAP_HB__/g" -e "s/${mac_sha}/${a64_sha}/g" -e "s/__SWAP_HB__/${mac_sha}/g" "$1/docs/handbook/README.md"
  rm -f "$1/docs/handbook/README.md.bak"
}
m_plus_prompt_kit_tag() {
  sed -i.bak "s/at tag ${REL_TAG_RE}/at tag ${REL_TAG}+test/" "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_decimal_release_img_size() {
  hero_bytes=$(awk -F'\t' '$1=="hero_image_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  hero_comma=$(printf '%s' "$hero_bytes" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  sed -i.bak "s/${hero_comma}/${hero_comma}.1/g" "$1/$REL_NOTES"
  rm -f "$1/$REL_NOTES.bak"
  resign_sums "$1"
}
m_wrong_readme_omc_bytes() {
  a64_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_c=$(printf '%s' "$a64_b" | sed -E 's/([0-9])([0-9]{3})([0-9]{3})$/\1,\2,\3/')
  sed -i.bak "s/${a64_c}/7,999,999/g" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_wrong_release_omc_bytes() {
  a64_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_c=$(printf '%s' "$a64_b" | sed -E 's/([0-9])([0-9]{3})([0-9]{3})$/\1,\2,\3/')
  sed -i.bak "s/${a64_c}/7,999,999/g" "$1/$REL_NOTES"
  rm -f "$1/$REL_NOTES.bak"
  resign_sums "$1"
}
m_malformed_prompt_kit_sha() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${a64_sha}/${a64_sha}+bad/" "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_malformed_handbook_sha() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${a64_sha}/${a64_sha}+bad/" "$1/docs/handbook/README.md"
  rm -f "$1/docs/handbook/README.md.bak"
}
m_comma_prompt_kit_tag() {
  sed -i.bak "s/at tag ${REL_TAG_RE}/at tag ${REL_TAG},hotfix/" "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_semi_prompt_kit_tag() {
  sed -i.bak "s/at tag ${REL_TAG_RE}/at tag ${REL_TAG};test/" "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  resign_sums "$1"
}
m_div_release_img_size() {
  hero_bytes=$(awk -F'\t' '$1=="hero_image_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  hero_comma=$(printf '%s' "$hero_bytes" | sed -E 's/([0-9])([0-9]{3})$/\1,\2/')
  sed -i.bak "s|${hero_comma}|${hero_comma}/2|g" "$1/$REL_NOTES"
  rm -f "$1/$REL_NOTES.bak"
  resign_sums "$1"
}
m_superseded_readme_omc_bytes() {
  a64_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_c=$(printf '%s' "$a64_b" | sed -E 's/([0-9])([0-9]{3})([0-9]{3})$/\1,\2,\3/')
  a64_mib=$(awk -v b="$a64_b" 'BEGIN{printf "%.2f", b/1048576}')
  sed -i.bak "s|\`${a64_c}\` B (\`${a64_mib} MiB\`)|\`7,999,999\` B (formerly \`${a64_c}\` B)|" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_malformed_readme_sha() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  sed -i.bak "s/${a64_sha}/${a64_sha}+bad/" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_dup_readme_row() {
  a64_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_c=$(printf '%s' "$a64_b" | sed -E 's/([0-9])([0-9]{3})([0-9]{3})$/\1,\2,\3/')
  a64_mib=$(awk -v b="$a64_b" 'BEGIN{printf "%.2f", b/1048576}')
  awk -v sha="$a64_sha" -v bc="$a64_c" -v mib="$a64_mib" '
    /^\| `seed\/out\/omc` \|/ && !done {
      print "| `seed/out/omc` | Linux AArch64 static ELF64 | `" bc "` B (`" mib " MiB`) | `0000000000000000000000000000000000000000000000000000000000000000` |"
      print "| `seed/out/omc` | Linux AArch64 static ELF64 | `9,999,999` B (`9.54 MiB`) | `" sha "` |"
      done = 1
      next
    }
    { print }
  ' "$1/README.md" > "$1/README.md.tmp"
  mv "$1/README.md.tmp" "$1/README.md"
  resign_sums "$1"
}
m_wrong_readme_mib() {
  a64_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2}' "$1/si/release/CURRENT.tsv")
  a64_mib=$(awk -v b="$a64_b" 'BEGIN{printf "%.2f", b/1048576}')
  sed -i.bak "s/(\`${a64_mib} MiB\`)/(\`99.99 MiB\`)/" "$1/README.md"
  rm -f "$1/README.md.bak"
  resign_sums "$1"
}
m_wrong_checkout_plus_right_tag() {
  sed -i.bak "s|clone https://github\\.com/drakestapleton/omega-mv\\.git at tag ${REL_TAG_RE}|clone https://github.com/drakestapleton/omega-mv.git at tag v1.9.9|" "$1/docs/PROMPT-KIT.md"
  rm -f "$1/docs/PROMPT-KIT.md.bak"
  printf '\nExample note: at tag %s\n' "$REL_TAG" >> "$1/docs/PROMPT-KIT.md"
  resign_sums "$1"
}

run_mutant mut_stale_prompt_kit "FAIL prompt_kit missing_required_text" m_stale_pk
run_mutant mut_stale_handbook_hash "FAIL handbook_readme sha256_mismatch" m_stale_hb
run_mutant mut_stale_seed_readme "FAIL seed_readme sha256_mismatch" m_stale_seed
run_mutant mut_oversized_image "FAIL image file_too_large" m_big_img
run_mutant mut_missing_notice "FAIL release_sums missing_required_sum" m_missing_notice
run_mutant mut_embedded_license "FAIL omc_macos legacy_license_in_compiler" m_embedded_license
run_mutant mut_changed_llvm "FAIL release_sums sha256_mismatch" m_changed_llvm
run_mutant mut_banned_word "FAIL release_notes banned_phrase" m_banned
run_mutant mut_zero_cuda "FAIL readme banned_phrase" m_zero_cuda
run_mutant mut_zero_python "FAIL prompt_kit banned_phrase" m_zero_python
run_mutant mut_zero_c "FAIL release_notes banned_phrase" m_zero_c
run_mutant mut_stale_readme_hash "FAIL readme sha256_mismatch" m_stale_readme_hash
run_mutant mut_swapped_image "FAIL image size_mismatch" m_swapped_image
run_mutant mut_wrong_release_img_size "FAIL release_notes size_mismatch" m_wrong_release_img_size
run_mutant mut_stale_prompt_kit_tag "FAIL prompt_kit missing_required_text" m_stale_prompt_kit_tag
run_mutant mut_swapped_readme_hashes "FAIL readme sha256_mismatch" m_swapped_readme_hashes
run_mutant mut_swapped_release_img_bytes "FAIL release_notes size_mismatch" m_swapped_release_img_bytes
run_mutant mut_swapped_release_img_hashes "FAIL release_notes sha256_mismatch" m_swapped_release_img_hashes
run_mutant mut_prefix_prompt_kit_tag "FAIL prompt_kit missing_required_text" m_prefix_prompt_kit_tag
run_mutant mut_swapped_prompt_kit_hashes "FAIL prompt_kit sha256_mismatch" m_swapped_prompt_kit_hashes
run_mutant mut_swapped_handbook_hashes "FAIL handbook_readme sha256_mismatch" m_swapped_handbook_hashes
run_mutant mut_plus_prompt_kit_tag "FAIL prompt_kit missing_required_text" m_plus_prompt_kit_tag
run_mutant mut_decimal_release_img_size "FAIL release_notes size_mismatch" m_decimal_release_img_size
run_mutant mut_wrong_readme_omc_bytes "FAIL readme size_mismatch" m_wrong_readme_omc_bytes
run_mutant mut_wrong_release_omc_bytes "FAIL release_notes size_mismatch" m_wrong_release_omc_bytes
run_mutant mut_malformed_prompt_kit_sha "FAIL prompt_kit sha256_mismatch" m_malformed_prompt_kit_sha
run_mutant mut_malformed_handbook_sha "FAIL handbook_readme sha256_mismatch" m_malformed_handbook_sha
run_mutant mut_comma_prompt_kit_tag "FAIL prompt_kit missing_required_text" m_comma_prompt_kit_tag
run_mutant mut_semi_prompt_kit_tag "FAIL prompt_kit missing_required_text" m_semi_prompt_kit_tag
run_mutant mut_div_release_img_size "FAIL release_notes size_mismatch" m_div_release_img_size
run_mutant mut_superseded_readme_omc_bytes "FAIL readme size_mismatch" m_superseded_readme_omc_bytes
run_mutant mut_malformed_readme_sha "FAIL readme sha256_mismatch" m_malformed_readme_sha
run_mutant mut_dup_readme_row "FAIL readme duplicate_entry" m_dup_readme_row
run_mutant mut_wrong_readme_mib "FAIL readme size_mismatch" m_wrong_readme_mib
run_mutant mut_wrong_checkout_plus_right_tag "FAIL prompt_kit missing_required_text" m_wrong_checkout_plus_right_tag

if [ -n "$publish_head" ]; then
  m_mac_missing() { rm "$1/$mac"; }
  m_mac_cross() { sed -i.bak 's/Darwin arm64/Darwin x86_64/' "$1/$mac"; }
  m_mac_skipped() { sed -i.bak 's/GATE-MACOS-LIB PASS/GATE-MACOS-LIB NOT_RUN/' "$1/$mac"; }
  m_mac_stale() { sed -i.bak '3s/^./x/' "$1/$mac"; }
  m_mac_old_run() { sed -i.bak '2s/^./x/' "$1/$mac"; }
  m_gpu_missing() { rm "$1/$gpu"; }
  m_gpu_blocked() { sed -i.bak 's/FULL_WORKLOAD_GPU_PASS_XID_DELTA_0/BLOCKED_HARDWARE/' "$1/$gpu"; }
  m_gpu_skipped() { sed -i.bak 's/FULL_WORKLOAD_GPU_PASS_XID_DELTA_0/NOT_RUN/' "$1/$gpu"; }
  m_gpu_micro() { sed -i.bak 's/FULL_WORKLOAD_GPU_PASS/MICROKERNEL_SASS_PASS/' "$1/$gpu"; }
  m_gpu_xid() { sed -i.bak 's/XID_DELTA_0/XID_DELTA_1/' "$1/$gpu"; }
  m_gpu_stale() { sed -i.bak 's/strict-omega-2.0[[:space:]]./strict-omega-2.0	x/' "$1/$gpu"; }
  m_gpu_mixed() { sed -i.bak '1y/0123456789abcdef/123456789abcdef0/' "$1/$gpu"; }
  m_gpu_double() { cat "$ROOT/$gpu" >> "$1/$gpu"; }
  m_gpu_fail() { sed -i.bak 's/^PASS/FAIL/' "$1/$gpu"; }
  run_mutant mac_missing "FAIL $mac missing_or_unreadable" m_mac_missing
  run_mutant mac_cross "FAIL $mac native_PASS_required" m_mac_cross
  run_mutant mac_skipped "FAIL $mac native_PASS_required" m_mac_skipped
  run_mutant mac_stale "FAIL $mac sha256_mismatch" m_mac_stale
  run_mutant mac_old_run "FAIL $mac different_pipeline" m_mac_old_run
  run_mutant gpu_missing "FAIL $gpu missing_or_unreadable" m_gpu_missing
  run_mutant gpu_blocked "FAIL $gpu native_PASS_required" m_gpu_blocked
  run_mutant gpu_skipped "FAIL $gpu native_PASS_required" m_gpu_skipped
  run_mutant gpu_micro "FAIL $gpu native_PASS_required" m_gpu_micro
  run_mutant gpu_xid "FAIL $gpu native_PASS_required" m_gpu_xid
  run_mutant gpu_stale "FAIL $gpu sha256_mismatch" m_gpu_stale
  run_mutant gpu_mixed "FAIL $gpu different_source_commits" m_gpu_mixed
  run_mutant gpu_double "FAIL $gpu bad_format" m_gpu_double
  run_mutant gpu_fail "FAIL $gpu native_PASS_required" m_gpu_fail

  m_arm_missing() { rm "$1/$arm"; }
  m_x86_missing() { rm "$1/$x86"; }
  m_x86_dup() { cp "$1/$arm" "$1/$x86"; }
  m_x86_stale() { sed -i.bak '1s/^./x/' "$1/$x86"; }
  m_arm_skipped() { sed -i.bak 's/PASS hello/NOT_RUN hello/' "$1/$arm"; }
  m_arm_double() { printf 'status=FAIL\n' >> "$1/$arm"; }
  run_mutant arm_missing "FAIL $arm missing_or_unreadable" m_arm_missing
  run_mutant x86_missing "FAIL $x86 missing_or_unreadable" m_x86_missing
  run_mutant x86_dup "FAIL $x86 native_PASS_required" m_x86_dup
  run_mutant x86_stale "FAIL $x86 different_source_commits" m_x86_stale
  run_mutant arm_skipped "FAIL $arm native_PASS_required" m_arm_skipped
  run_mutant arm_double "FAIL $arm bad_format" m_arm_double
  original="$ROOT/build/release/nvidia-gb10"
  check_launch "$original" nvidia-gb10
  if record_job "$original"; then
    echo "FAIL accepted duplicate job ID" >&2; exit 1
  fi
  cp -R "$original" "$W/relabel"
  (cd "$W/relabel"
    sed -i.bak 's/^end=.*/end=2000-01-01T00:00:00Z/' end output.log
    digest start inputs output.log end verdict.tsv > launcher.sha256)
  if check_launch "$W/relabel" nvidia-gb10; then
    echo "FAIL accepted end before start" >&2; exit 1
  fi
  if (run_id=old; check_launch "$original" nvidia-gb10); then
    echo "FAIL accepted another run" >&2; exit 1
  fi
  cp -R "$original" "$W/no-workload"
  (cd "$W/no-workload"; cat start end > output.log
    digest start inputs output.log end verdict.tsv > launcher.sha256)
  if check_launch "$W/no-workload" nvidia-gb10; then
    echo "FAIL accepted empty workload with updated checksums" >&2; exit 1
  fi
  echo "PASS launcher refused duplicate job ID, end before start, mismatched run ID and missing workload"
  cp -R "$original" "$W/no-lease"
  (cd "$W/no-lease"
    sed -i.bak 's/, correctness only)$//' output.log
    digest start inputs output.log end verdict.tsv > launcher.sha256)
  if check_launch "$W/no-lease" nvidia-gb10; then
    echo "FAIL accepted incomplete GPU headroom/scope record" >&2; exit 1
  fi
  echo "PASS launcher refused a GPU record missing the headroom/scope marker"
fi

# Sovereign release identity controls (zero GitLab CI dependency).
valid_repo_id "drakestapleton/omega-mv" || { echo "FAIL valid_repo_id rejected default" >&2; exit 1; }
for bad_repo in "" "../escape" "/abs" "a..b" "a b"; do
  if valid_repo_id "$bad_repo"; then
    echo "FAIL valid_repo_id accepted [$bad_repo]" >&2; exit 1
  fi
done
valid_token "v2.1.1-20261228T1630Z" || { echo "FAIL valid_token rejected sovereign run" >&2; exit 1; }
valid_token "42" || { echo "FAIL valid_token rejected numeric attempt" >&2; exit 1; }
for bad_run in "" "../bad" "a..b" "a/b" "-flag" ".dot" "a b"; do
  if valid_token "$bad_run"; then
    echo "FAIL valid_token accepted [$bad_run]" >&2; exit 1
  fi
done
valid_job_id "spark-gb10-1" || { echo "FAIL valid_job_id rejected sovereign job" >&2; exit 1; }
valid_job_id "11" || { echo "FAIL valid_job_id rejected numeric job" >&2; exit 1; }
for bad_job in "" "../bad" "a..b" "a/b" "-flag" ".hidden" "a:b" "a b"; do
  if valid_job_id "$bad_job"; then
    echo "FAIL valid_job_id accepted [$bad_job]" >&2; exit 1
  fi
done
if env -i PATH="$PATH" TMPDIR="$W" \
    CI_PROJECT_ID=89173942 CI_PIPELINE_ID=12345 \
    CI_COMMIT_SHA=0000000000000000000000000000000000000000 \
    sh "$ROOT/si/release/test_release_gate.sh" --publish >"$W/ci_only.out" 2>&1; then
  echo "FAIL accepted legacy GitLab CI_* without OMEGA_RELEASE_*" >&2; exit 1
fi
grep -Fq "FAIL missing or invalid OMEGA_RELEASE_RUN" "$W/ci_only.out" || {
  echo "FAIL unexpected legacy CI refusal output" >&2; cat "$W/ci_only.out" >&2; exit 1
}
if env -i PATH="$PATH" TMPDIR="$W" \
    OMEGA_RELEASE_RUN=sovereign-ctrl-1 \
    OMEGA_RELEASE_COMMIT=0000000000000000000000000000000000000000 \
    sh "$ROOT/si/release/test_release_gate.sh" --publish >"$W/bad_head.out" 2>&1; then
  echo "FAIL accepted mismatched OMEGA_RELEASE_COMMIT" >&2; exit 1
fi
grep -Fq "FAIL OMEGA_RELEASE_COMMIT does not match HEAD" "$W/bad_head.out" || {
  echo "FAIL unexpected mismatched commit output" >&2; cat "$W/bad_head.out" >&2; exit 1
}
echo "PASS sovereign release identity controls (zero GitLab CI dependency)"
echo "RELEASE_GOVERNANCE_SELFTEST PASS positive=1 mutants=$mutants/$mutants"
