#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Pure seeded-Omega cross-platform build script for omega-harness/om
# (Linux AArch64 & x86-64 static ELF via omc; Darwin ARM64 Mach-O via @ng a64 macho).
set -eu

OM_ROOT="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
SRC_DIR="$OM_ROOT/src"
TEST_DIR="$OM_ROOT/tests"
BUILD_DIR="$OM_ROOT/build"
BIN_DIR="$OM_ROOT/bin"
mkdir -p "$BUILD_DIR" "$BIN_DIR"

HOST_OS="$(uname -s)"
HOST_ARCH="$(uname -m)"
MODE="${1:-all}"

file_size() {
  if [ "$HOST_OS" = "Linux" ]; then
    stat -c%s "$1"
  else
    stat -f%z "$1"
  fi
}

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1"
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1"
  else
    echo "ERROR: neither sha256sum nor shasum found" >&2
    exit 1
  fi
}

case "$HOST_OS" in
  Linux)
    case "$HOST_ARCH" in
      x86_64|amd64)
        NATIVE_TARGET="x86linux"
        ;;
      *)
        NATIVE_TARGET="a64linux"
        ;;
    esac
    OS_SRC="$SRC_DIR/os_linux.om"
    ;;
  Darwin)
    NATIVE_TARGET="a64macos"
    OS_SRC="$SRC_DIR/os_macos.om"
    ;;
  *)
    echo "ERROR: unsupported host OS: $HOST_OS" >&2
    exit 1
    ;;
esac

OMC_VERIFIED_PATH=
choose_omc_host() {
  if [ -n "${OMC:-}" ]; then
    [ -x "$OMC" ] || { echo "ERROR: OMC is not executable: $OMC" >&2; exit 2; }
    OMC_BIN="$OMC"
    return 0
  fi
  if [ "$HOST_OS" = "Linux" ]; then
    prefix=${OMEGA_MCP_PREFIX:-$HOME/.local/lib/omega-mcp-codex}
    if [ -n "${OMEGA_MCP_PREFIX:-}" ] || [ -d "$prefix/current/harness" ]; then
      OMC_BIN="$prefix/current/omc"
      return 0
    fi
    if [ -x "$BUILD_DIR/.omc-linux" ]; then
      OMC_BIN="$BUILD_DIR/.omc-linux"
      return 0
    fi
    if command -v omc >/dev/null 2>&1; then
      OMC_BIN="$(command -v omc)"
      return 0
    fi
    mv_git="${OMEGA_MV_GIT:-$HOME/git/omega-mv.git}"
    if [ -d "$mv_git" ]; then
      rev=$(sed -n 's/^omega-mv //p' "$OM_ROOT/../PIN")
      git -C "$mv_git" show "$rev:seed/out/omc" > "$BUILD_DIR/.omc-linux.tmp"
      [ "$(sha256_file "$BUILD_DIR/.omc-linux.tmp" | cut -d' ' -f1)" = "$(sed -n 's/^omc-sha256 //p' "$OM_ROOT/../PIN")" ] ||
        { echo "ERROR: extracted compiler differs from Harness lock" >&2; exit 2; }
      chmod +x "$BUILD_DIR/.omc-linux.tmp"
      mv -f "$BUILD_DIR/.omc-linux.tmp" "$BUILD_DIR/.omc-linux"
      OMC_BIN="$BUILD_DIR/.omc-linux"
      echo "EXTRACTED $OMC_BIN ($(file_size "$OMC_BIN") bytes)"
      return 0
    fi
    mv_dir="${OMEGA_MV_DIR:-$HOME/workspace/omega-mv}"
    if [ -x "$mv_dir/seed/out/omc" ]; then
      OMC_BIN="$mv_dir/seed/out/omc"
      return 0
    fi
    echo "ERROR: Linux omc not found (set OMC, place om/build/.omc-linux, or have ~/git/omega-mv.git)" >&2
    exit 1
  else
    if [ -x "$HOME/.local/bin/omc" ]; then
      OMC_BIN="$HOME/.local/bin/omc"
      return 0
    fi
    if command -v omc >/dev/null 2>&1; then
      OMC_BIN="$(command -v omc)"
      return 0
    fi
    echo "ERROR: Darwin omc not found (set OMC or install ~/.local/bin/omc)" >&2
    exit 1
  fi
}

ensure_omc_host() {
  [ -z "${OMC_VERIFIED_PATH:-}" ] || { OMC_BIN=$OMC_VERIFIED_PATH; return 0; }
  choose_omc_host
  if [ "$NATIVE_TARGET" = a64linux ]; then
    OMC_BIN=$(readlink -f "$OMC_BIN")
    want=$(sed -n 's/^omc-sha256 //p' "$OM_ROOT/../PIN")
    got=$(sha256_file "$OMC_BIN" | cut -d' ' -f1)
    [ -n "$want" ] && [ "$got" = "$want" ] ||
      { echo "ERROR: compiler sha256 $got differs from Harness lock $want" >&2; exit 2; }
    echo "compiler_sha256=$got"
  fi
  OMC_VERIFIED_PATH=$OMC_BIN
}

compile_omc_target() {
  target_kind="$1"
  out_bin="$2"
  shift 2
  ensure_omc_host

  tag="$(basename "$out_bin")"
  tmp_src="$BUILD_DIR/.${tag}.src.om.tmp"
  tmp_bin="${out_bin}.tmp"

  if [ "$target_kind" = "x86linux" ]; then
    {
      printf 'target x86linux\nom2\n'
      cat "$@"
    } > "$tmp_src"
    desc="omc x86_64 linux static"
  else
    {
      printf 'om2\n'
      cat "$@"
    } > "$tmp_src"
    desc="omc a64 linux static"
  fi

  set +e
  "$OMC_BIN" < "$tmp_src" > "$tmp_bin"
  rc=$?
  set -e
  rm -f "$tmp_src"
  if [ "$rc" -ne 0 ]; then
    rm -f "$tmp_bin"
    echo "ERROR: omc ($target_kind) failed for $out_bin (rc=$rc)" >&2
    exit "$rc"
  fi

  chmod +x "$tmp_bin"
  sz="$(file_size "$tmp_bin")"
  mv -f "$tmp_bin" "$out_bin"
  echo "BUILT $out_bin (${sz} bytes, $desc)"
}

ensure_ng_host() {
  if [ "$HOST_OS" = "Linux" ]; then
    NG_BIN="${NG_BIN:-$BUILD_DIR/.ng-linux}"
  else
    NG_BIN="${NG_BIN:-$BUILD_DIR/.ng-macos}"
  fi
  if [ -x "$NG_BIN" ]; then
    return 0
  fi

  ensure_omc_host
  mv_git="${OMEGA_MV_GIT:-$HOME/git/omega-mv.git}"
  mv_dir="${OMEGA_MV_DIR:-$HOME/workspace/omega-mv}"
  tmp_ng_src="$BUILD_DIR/.ng_bootstrap.om.tmp"

  if [ -n "${OMEGA_MV_DIR:-}" ] && [ -f "$OMEGA_MV_DIR/seed/ng/ng.units" ]; then
    {
      if [ "$HOST_OS" = "Darwin" ]; then
        printf 'target a64macos\n'
      elif [ "$NATIVE_TARGET" = "x86linux" ]; then
        printf 'target x86linux\n'
      fi
      while read -r _ p || [ -n "${p:-}" ]; do
        [ -n "${p:-}" ] && cat "$OMEGA_MV_DIR/$p"
      done < "$OMEGA_MV_DIR/seed/ng/ng.units"
    } > "$tmp_ng_src"
  elif [ -d "$mv_git" ] && git -C "$mv_git" cat-file -e main:seed/ng/ng.units 2>/dev/null; then
    {
      if [ "$HOST_OS" = "Darwin" ]; then
        printf 'target a64macos\n'
      elif [ "$NATIVE_TARGET" = "x86linux" ]; then
        printf 'target x86linux\n'
      fi
      git -C "$mv_git" show main:seed/ng/ng.units | while read -r _ p || [ -n "${p:-}" ]; do
        [ -n "${p:-}" ] && git -C "$mv_git" show "main:$p"
      done
    } > "$tmp_ng_src"
  elif [ -f "$mv_dir/seed/ng/ng.units" ]; then
    {
      if [ "$HOST_OS" = "Darwin" ]; then
        printf 'target a64macos\n'
      elif [ "$NATIVE_TARGET" = "x86linux" ]; then
        printf 'target x86linux\n'
      fi
      while read -r _ p || [ -n "${p:-}" ]; do
        [ -n "${p:-}" ] && cat "$mv_dir/$p"
      done < "$mv_dir/seed/ng/ng.units"
    } > "$tmp_ng_src"
  else
    echo "ERROR: missing seed/ng/ng.units in OMEGA_MV_GIT ($mv_git) or OMEGA_MV_DIR ($mv_dir); set NG_BIN" >&2
    exit 1
  fi

  set +e
  "$OMC_BIN" < "$tmp_ng_src" > "$NG_BIN.tmp"
  rc=$?
  set -e
  rm -f "$tmp_ng_src"
  if [ "$rc" -ne 0 ]; then
    rm -f "$NG_BIN.tmp"
    echo "ERROR: failed to bootstrap ng ($NG_BIN) via $OMC_BIN (rc=$rc)" >&2
    exit "$rc"
  fi
  chmod +x "$NG_BIN.tmp"
  if [ "$HOST_OS" = "Darwin" ]; then
    codesign --force --sign - "$NG_BIN.tmp" >/dev/null 2>&1
  fi
  mv -f "$NG_BIN.tmp" "$NG_BIN"
  echo "BOOTSTRAPPED $NG_BIN ($(file_size "$NG_BIN") bytes)"
}

compile_ng_macos() {
  out_bin="$1"
  shift
  ensure_ng_host

  tag="$(basename "$out_bin")"
  tmp_src="$BUILD_DIR/.${tag}.src.om.tmp"
  tmp_ir="$BUILD_DIR/.${tag}.ir.tmp"
  tmp_opt="$BUILD_DIR/.${tag}.opt.ir.tmp"
  tmp_bin="${out_bin}.tmp"

  {
    printf 'target macos\nom2\n'
    cat "$@"
  } > "$tmp_src"

  set +e
  { printf '@ng front-ir\n'; cat "$tmp_src"; } | "$NG_BIN" > "$tmp_ir"
  rc1=$?
  set -e
  if [ "$rc1" -ne 0 ]; then
    rm -f "$tmp_src" "$tmp_ir" "$tmp_opt" "$tmp_bin"
    echo "ERROR: @ng front-ir failed for $out_bin (rc=$rc1)" >&2
    exit "$rc1"
  fi

  set +e
  { printf '@ng opt\n'; cat "$tmp_ir"; } | "$NG_BIN" > "$tmp_opt"
  rc2=$?
  set -e
  if [ "$rc2" -ne 0 ]; then
    rm -f "$tmp_src" "$tmp_ir" "$tmp_opt" "$tmp_bin"
    echo "ERROR: @ng opt failed for $out_bin (rc=$rc2)" >&2
    exit "$rc2"
  fi

  set +e
  { printf '@ng a64 macho\n'; cat "$tmp_opt"; } | "$NG_BIN" > "$tmp_bin"
  rc3=$?
  set -e
  rm -f "$tmp_src" "$tmp_ir" "$tmp_opt"
  if [ "$rc3" -ne 0 ]; then
    rm -f "$tmp_bin"
    echo "ERROR: @ng a64 macho failed for $out_bin (rc=$rc3)" >&2
    exit "$rc3"
  fi

  chmod +x "$tmp_bin"
  if [ "$HOST_OS" = "Darwin" ]; then
    codesign --force --sign - "$tmp_bin" >/dev/null 2>&1
  fi
  sz="$(file_size "$tmp_bin")"
  mv -f "$tmp_bin" "$out_bin"
  echo "BUILT $out_bin (${sz} bytes, @ng a64 macho)"
}

compile_for_target() {
  t_kind="$1"
  shift
  case "$t_kind" in
    a64linux)
      compile_omc_target a64linux "$@"
      ;;
    x86linux)
      compile_omc_target x86linux "$@"
      ;;
    a64macos)
      compile_ng_macos "$@"
      ;;
    *)
      echo "ERROR: unknown build target: $t_kind" >&2
      exit 2
      ;;
  esac
}

os_src_for_target() {
  case "$1" in
    a64macos)
      printf '%s\n' "$SRC_DIR/os_macos.om"
      ;;
    *)
      printf '%s\n' "$SRC_DIR/os_linux.om"
      ;;
  esac
}

compile_target() {
  compile_for_target "$NATIVE_TARGET" "$@"
}

have_files() {
  for f in "$@"; do
    [ -f "$f" ] || return 1
  done
  return 0
}

build_unit_tests_for() {
  t_kind="$1"
  suf="$2"
  t_os="$(os_src_for_target "$t_kind")"
  compile_for_target "$t_kind" "$BIN_DIR/unit-tests${suf}" \
    "$SRC_DIR/defs.om" \
    "$SRC_DIR/cli_defs.om" \
    "$t_os" \
    "$SRC_DIR/json.om" \
    "$SRC_DIR/http.om" \
    "$SRC_DIR/gatekeepers.om" \
    "$TEST_DIR/unit_tests.om"
}

build_mock_router_for() {
  t_kind="$1"
  suf="$2"
  t_os="$(os_src_for_target "$t_kind")"
  compile_for_target "$t_kind" "$BIN_DIR/mock-router${suf}" \
    "$SRC_DIR/defs.om" \
    "$t_os" \
    "$SRC_DIR/json.om" \
    "$SRC_DIR/http.om" \
    "$TEST_DIR/mock_router.om"
}

build_omega_for() {
  t_kind="$1"
  suf="$2"
  t_os="$(os_src_for_target "$t_kind")"
  compile_for_target "$t_kind" "$BIN_DIR/omega${suf}" \
    "$SRC_DIR/defs.om" \
    "$SRC_DIR/cli_defs.om" \
    "$t_os" \
    "$SRC_DIR/json.om" \
    "$SRC_DIR/http.om" \
    "$SRC_DIR/tools.om" \
    "$SRC_DIR/omega_loop.om" \
    "$SRC_DIR/subagent.om" \
    "$SRC_DIR/principia.om" \
    "$SRC_DIR/gatekeepers.om" \
    "$SRC_DIR/parallel.om" \
    "$SRC_DIR/context.om" \
    "$SRC_DIR/cli.om"
  tmp_sym="$BIN_DIR/.q36-chat${suf}.tmp.$$"
  rm -f "$tmp_sym"
  ln -s "omega${suf}" "$tmp_sym"
  mv -f "$tmp_sym" "$BIN_DIR/q36-chat${suf}"
}

build_suite_for() {
  t_kind="$1"
  suf="$2"
  build_unit_tests_for "$t_kind" "$suf"
  build_mock_router_for "$t_kind" "$suf"
  build_omega_for "$t_kind" "$suf"
}

write_cross_checksums() {
  tmp_sums="$BIN_DIR/SHA256SUMS.txt.tmp"
  (
    cd "$BIN_DIR"
    for f in \
      omega-a64linux omega-x86linux omega-a64macos \
      unit-tests-a64linux unit-tests-x86linux unit-tests-a64macos \
      mock-router-a64linux mock-router-x86linux mock-router-a64macos
    do
      sha256_file "$f"
    done
  ) > "$tmp_sums"
  mv -f "$tmp_sums" "$BIN_DIR/SHA256SUMS.txt"
  echo "WROTE $BIN_DIR/SHA256SUMS.txt (9 artifacts)"
}

build_omega_router() {
  ensure_omc_host
  out_bin="$BIN_DIR/omega-router"
  tmp_bin="${out_bin}.tmp"
  set +e
  "$OMC_BIN" < "$OM_ROOT/router/omega_router.om" > "$tmp_bin"
  rc=$?
  set -e
  if [ "$rc" -ne 0 ]; then
    rm -f "$tmp_bin"
    echo "ERROR: omc failed for $out_bin (rc=$rc)" >&2
    exit "$rc"
  fi
  chmod +x "$tmp_bin"
  sz="$(file_size "$tmp_bin")"
  mv -f "$tmp_bin" "$out_bin"
  echo "BUILT $out_bin (${sz} bytes, omc a64 linux static)"
}

build_discovery_bin() {
  src_file="$1"
  bin_name="$2"
  ensure_omc_host
  out_bin="$BIN_DIR/$bin_name"
  tmp_bin="${out_bin}.tmp"
  set +e
  "$OMC_BIN" < "$src_file" > "$tmp_bin"
  rc=$?
  set -e
  if [ "$rc" -ne 0 ]; then
    rm -f "$tmp_bin"
    echo "ERROR: omc failed for $out_bin (rc=$rc)" >&2
    exit "$rc"
  fi
  chmod +x "$tmp_bin"
  sz="$(file_size "$tmp_bin")"
  mv -f "$tmp_bin" "$out_bin"
  echo "BUILT $out_bin (${sz} bytes, omc a64 linux static)"
}

build_discovery_board() {
  build_discovery_bin "$OM_ROOT/discovery/discovery_board.om" "discovery-board"
}

build_discovery_monitor_droid() {
  build_discovery_bin "$OM_ROOT/discovery/discovery_monitor_droid.om" "discovery-monitor-droid"
}

build_discovery_fulfill() {
  compile_omc_target "$NATIVE_TARGET" "$BIN_DIR/discovery-fulfill" \
    "$SRC_DIR/defs.om" \
    "$OS_SRC" \
    "$OM_ROOT/discovery/fulfill_defs.om" \
    "$OM_ROOT/discovery/fulfill_gen.om" \
    "$OM_ROOT/discovery/fulfill_core.om" \
    "$OM_ROOT/discovery/discovery_fulfill.om"
}

build_discovery_test_stub() {
  compile_omc_target "$NATIVE_TARGET" "$BIN_DIR/discovery-test-stub" \
    "$SRC_DIR/defs.om" \
    "$OS_SRC" \
    "$TEST_DIR/discovery_test_stub.om"
}

build_discovery_safety_test() {
  build_discovery_test_stub
  compile_omc_target "$NATIVE_TARGET" "$BIN_DIR/discovery-safety-test" \
    "$SRC_DIR/defs.om" \
    "$OS_SRC" \
    "$OM_ROOT/discovery/fulfill_defs.om" \
    "$OM_ROOT/discovery/fulfill_gen.om" \
    "$OM_ROOT/discovery/fulfill_core.om" \
    "$TEST_DIR/discovery_safety_test.om"
}

build_mock_zenodo() {
  build_discovery_bin "$OM_ROOT/discovery/mock_zenodo.om" "mock-zenodo"
}

build_unit_tests() {
  build_unit_tests_for "$NATIVE_TARGET" ""
}

build_mock_router() {
  build_mock_router_for "$NATIVE_TARGET" ""
}

build_omega() {
  build_omega_for "$NATIVE_TARGET" ""
}

build_m1_smoke() {
  smoke_src="$BUILD_DIR/.m1_smoke.om.tmp"
  cat > "$smoke_src" << 'EOF'
note M1 smoke verification entrypoint (temporary build artifact)
text sm_url "http://localhost:18090/v1/chat/completions"
text sm_expect_host "127.0.0.1"
text sm_expect_path "/v1/chat/completions"
text sm_json_raw "hi \"q36\"\n\t\\ok"
text sm_sse_sample "{\"choices\":[{\"delta\":{\"reasoning_content\":\"think\",\"content\":\"ans\",\"tool_calls\":[{\"index\":0,\"id\":\"call_1\",\"function\":{\"name\":\"read_file\",\"arguments\":\"{\\\"path\\\":\\\"a.om\\\",\\\"start_line\\\":\\\"10\\\"}\"}}]},\"finish_reason\":\"tool_calls\"}],\"usage\":{\"completion_tokens\":7},\"timings\":{\"decode_ms\":12.5},\"arboris\":{\"hit_pct\":87.5}}"
text sm_tag_chunk1 "Hello <thi"
text sm_tag_chunk2 "nk>secret</th"
text sm_tag_chunk3 "ink>World<tool_call>{\"x\":1}</tool_call>!"
text sm_sh_cmd "echo M1_SHELL_OK"
text sm_sh_expect "M1_SHELL_OK\n"
text sm_tmp_path "/tmp/om_m1_smoke_test.txt"
text sm_tmp_dir "/tmp"
text sm_env_home "HOME"
text sm_pass "M1_SMOKE_PASS\n"

fn sm_eq_slice a view uchar * alen ulong b view uchar * blen ulong to bool
  if ne alen blen
    ret false
  end
  for i ulong alen bound 4096
    if ne get a i get b i
      ret false
    end
  end
  ret true
end

fn main to int
  sh_out = new uchar 256 0
  sh_exit = new long 1 -1
  if not os_init
    ret 2
  end
  if lt os_argc ulong 1
    ret 3
  end
  if lt os_getenv sm_env_home long 1
    ret 4
  end
  if lt os_getcwd long 1
    ret 5
  end
  if eq os_monons ulong 0
    ret 6
  end
  if ne http_parse_url sm_url long 0
    ret 7
  end
  if ne get g_url_port 0 ulong 18090
    ret 8
  end
  if ne get g_url_host_len 0 len sm_expect_host
    ret 9
  end
  for i ulong len sm_expect_host bound 32
    if ne get g_url_host i get sm_expect_host i
      ret 10
    end
  end
  if ne get g_url_path_len 0 len sm_expect_path
    ret 11
  end
  for i ulong len sm_expect_path bound 64
    if ne get g_url_path i get sm_expect_path i
      ret 12
    end
  end

  note Test JSON request serialization and 500 KiB ceiling alarm
  http_req_begin_json sm_expect_host true ulong 1024 true
  http_req_add_msg_text sm_expect_host sm_json_raw false
  rc_end = http_req_end_json sm_expect_host ulong 0
  if ne rc_end long 0
    ret 13
  end
  if ne http_check_req_ceiling ulong 524280 long 0
    ret 14
  end
  if eq http_check_req_ceiling ulong 524281 long 0
    ret 15
  end

  note Test SSE JSON delta parsing + tool call + timings + arboris
  put g_sse_line_len 0 len sm_sse_sample
  for i ulong len sm_sse_sample bound 1024
    put g_sse_line i get sm_sse_sample i
  end
  if ne json_parse_sse_chunk long 0
    ret 16
  end
  if ne get g_sse_delta_reason_len 0 ulong 5
    ret 17
  end
  if ne get g_sse_delta_content_len 0 ulong 3
    ret 18
  end
  if ne get g_sse_delta_has_tc 0 ulong 1
    ret 19
  end
  if ne get g_sse_comp_tokens 0 long 7
    ret 20
  end
  if ne get g_sse_decode_ms_x100 0 long 1250
    ret 21
  end
  if ne get g_sse_arboris_hit_x100 0 long 8750
    ret 22
  end

  note Test split <think> / <tool_call> tag state machine
  tag_filter_reset
  tag_filter_feed sm_tag_chunk1 len sm_tag_chunk1
  ans1 = get g_tag_out_ans_len 0
  tag_filter_feed sm_tag_chunk2 len sm_tag_chunk2
  thk2 = get g_tag_out_think_len 0
  tag_filter_feed sm_tag_chunk3 len sm_tag_chunk3
  ans3 = get g_tag_out_ans_len 0
  tc3 = get g_tag_out_tc_len 0
  tag_filter_flush
  if or ne ans1 ulong 6 eq thk2 ulong 0
    ret 23
  end
  if or ne ans3 ulong 6 eq tc3 ulong 0
    ret 24
  end

  note Test file write, stat, read, list_dir, and bounded shell
  if ne os_write_file_slice sm_tmp_path sm_pass len sm_pass long 0
    ret 25
  end
  if ne os_stat_kind sm_tmp_path long 1
    ret 26
  end
  if ne os_read_file_slice sm_tmp_path long len sm_pass
    ret 27
  end
  if ne os_unlink_slice sm_tmp_path long 0
    ret 28
  end
  if lt os_list_dir sm_tmp_dir long 1
    ret 29
  end
  sh_n = os_run_shell sm_sh_cmd sh_out sh_exit
  if or ne get sh_exit 0 long 0 ne sh_n long len sm_sh_expect
    ret 30
  end
  if not sm_eq_slice sh_out ulong sh_n sm_sh_expect len sm_sh_expect
    ret 31
  end

  w = write 1 sm_pass 0 len sm_pass
  ret 0
end
EOF
  compile_target "$BUILD_DIR/m1-smoke" \
    "$SRC_DIR/defs.om" \
    "$OS_SRC" \
    "$SRC_DIR/json.om" \
    "$SRC_DIR/http.om" \
    "$smoke_src"
  rm -f "$smoke_src"
}

case "$MODE" in
  m1-smoke)
    build_m1_smoke
    ;;
  unit-tests)
    build_unit_tests
    ;;
  mock-router)
    build_mock_router
    ;;
  omega|q36-chat)
    build_omega
    ;;
  omega-router|router)
    build_omega_router
    ;;
  discovery-board)
    build_discovery_board
    ;;
  discovery-monitor-droid)
    build_discovery_monitor_droid
    ;;
  discovery-fulfill)
    build_discovery_fulfill
    ;;
  mock-zenodo)
    build_mock_zenodo
    ;;
  discovery-safety-test)
    build_discovery_safety_test
    ;;
  discovery)
    build_discovery_board
    build_discovery_monitor_droid
    build_discovery_fulfill
    build_mock_zenodo
    build_discovery_safety_test
    ;;
  a64linux)
    build_suite_for a64linux -a64linux
    ;;
  x86linux)
    build_suite_for x86linux -x86linux
    ;;
  a64macos)
    build_suite_for a64macos -a64macos
    ;;
  cross)
    build_suite_for a64linux -a64linux
    build_suite_for x86linux -x86linux
    build_suite_for a64macos -a64macos
    write_cross_checksums
    ;;
  all)
    built=0
    if have_files "$SRC_DIR/defs.om" "$SRC_DIR/cli_defs.om" "$OS_SRC" "$SRC_DIR/json.om" "$SRC_DIR/http.om" "$SRC_DIR/gatekeepers.om" "$TEST_DIR/unit_tests.om"; then
      build_unit_tests
      built=$((built + 1))
    fi
    if have_files "$SRC_DIR/defs.om" "$OS_SRC" "$SRC_DIR/json.om" "$SRC_DIR/http.om" "$TEST_DIR/mock_router.om"; then
      build_mock_router
      built=$((built + 1))
    fi
    if have_files "$SRC_DIR/defs.om" "$SRC_DIR/cli_defs.om" "$OS_SRC" "$SRC_DIR/json.om" "$SRC_DIR/http.om" "$SRC_DIR/tools.om" "$SRC_DIR/omega_loop.om" "$SRC_DIR/subagent.om" "$SRC_DIR/principia.om" "$SRC_DIR/gatekeepers.om" "$SRC_DIR/parallel.om" "$SRC_DIR/context.om" "$SRC_DIR/cli.om"; then
      build_omega
      built=$((built + 1))
    fi
    if [ "$built" -eq 0 ]; then
      build_m1_smoke
    fi
    ;;
  *)
    echo "Usage: $0 [all|a64linux|x86linux|a64macos|cross|m1-smoke|unit-tests|mock-router|omega|q36-chat|omega-router|discovery|discovery-board|discovery-monitor-droid]" >&2
    exit 2
    ;;
esac
