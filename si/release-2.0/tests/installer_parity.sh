#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Tests for the SI 2.0 installer: the shell bootstrap (install-si-2.0.sh) and its OM-2
# replacement (si_install_2_0.om).
#
#   sh si/release-2.0/tests/installer_parity.sh [SI_INSTALL_2_0_BINARY]
#
# Every case runs the shell installer and checks its exit code and its error or PASS line.
# With a binary built from si_install_2_0.om, every case also runs the binary and requires
# the same stdout, stderr and exit code byte for byte, and the same installed tree.
# SI2_RUNNER, if set, is put in front of the binary (for example qemu-aarch64-static on an
# x86-64 host). SI2_SH_INSTALLER, if set, replaces the shell installer under test (used to show
# that these tests fail on the 2.0.0 installer). Exit 0 when every check passes, 1 otherwise.
set -u
umask 022

here=$(cd "$(dirname "$0")" && pwd)
SH_INSTALLER="${SI2_SH_INSTALLER:-$here/../install-si-2.0.sh}"
OM_BIN="${1:-}"
RUNNER="${SI2_RUNNER:-}"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/si2-installer-test.XXXXXX")
trap 'chmod -R u+rwx "$WORK" 2>/dev/null; rm -rf "$WORK"' EXIT
HOST_PATH="$PATH"
NL='
'
PASS=0
FAIL=0
CASES=0

mkdir -p "$WORK/home"

# sha FILE: lowercase SHA-256 hex (GNU sha256sum or BSD/macOS shasum)
sha() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

# mode FILE: permission bits in octal (GNU or BSD stat)
mode() {
    stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"
}

fail() {
    FAIL=$((FAIL + 1))
    printf 'FAIL %s: %s\n' "$CASE" "$1"
}

run_sh() {
    env -i HOME="$WORK/home" PATH="$HOST_PATH" sh "$SH_INSTALLER" "$@" >"$WORK/sh.out" 2>"$WORK/sh.err"
    SH_RC=$?
}

run_om() {
    # shellcheck disable=SC2086
    env -i HOME="$WORK/home" PATH="$HOST_PATH" $RUNNER "$OM_BIN" "$@" >"$WORK/om.out" 2>"$WORK/om.err"
    OM_RC=$?
}

# check CASE RC EXPECT -- ARGS: the shell installer exits RC and its output contains EXPECT;
# the .om binary (when given) prints the same bytes and exits the same way.
check() {
    CASE="$1"
    want_rc="$2"
    want="$3"
    shift 4
    CASES=$((CASES + 1))
    before=$FAIL
    run_sh "$@"
    [ "$SH_RC" -eq "$want_rc" ] || fail "shell exit $SH_RC, want $want_rc"
    if ! grep -qF -- "$want" "$WORK/sh.out" "$WORK/sh.err"; then
        fail "shell output lacks: $want"
        sed -n 1,3p "$WORK/sh.out" "$WORK/sh.err" | sed 's/^/    /'
    fi
    if [ -n "$OM_BIN" ]; then
        run_om "$@"
        [ "$OM_RC" -eq "$SH_RC" ] || fail "om exit $OM_RC, shell $SH_RC"
        cmp -s "$WORK/sh.out" "$WORK/om.out" || { fail "stdout differs"; diff "$WORK/sh.out" "$WORK/om.out" | sed -n 1,6p | sed 's/^/    /'; }
        cmp -s "$WORK/sh.err" "$WORK/om.err" || { fail "stderr differs"; diff "$WORK/sh.err" "$WORK/om.err" | sed -n 1,6p | sed 's/^/    /'; }
    fi
    [ "$FAIL" -eq "$before" ] && PASS=$((PASS + 1))
}

# bundle NAME FILE...: a fresh bundle directory with the named files (content = name),
# listed in SHA256SUMS.txt; prints its path
bundle() {
    d="$WORK/$1"
    shift
    rm -rf "$d"
    mkdir -p "$d"
    : >"$d/SHA256SUMS.txt"
    for f in "$@"; do
        mkdir -p "$d/$(dirname "$f")"
        printf '%s\n' "$f" >"$d/$f"
        printf '%s  %s\n' "$(sha "$d/$f")" "$f" >>"$d/SHA256SUMS.txt"
    done
    printf '%s' "$d"
}

tree() {
    (cd "$1" && find . -print | LC_ALL=C sort | while IFS= read -r p; do
        if [ -f "$p" ]; then
            printf '%s %s %s\n' "$p" "$(mode "$p")" "$(sha "$p")"
        else
            printf '%s %s\n' "$p" "$(mode "$p")"
        fi
    done)
}

SIM="--sim-os linux --sim-arch x86_64"

# ---- plans, topologies, profiles
check plan-text 0 "SI_INSTALL_2_0 PASS action=plan" -- $SIM
check plan-json 0 '"action":"plan"' -- $SIM --json
for p in core studio full; do
    check "gb10-$p" 0 "TOPOLOGY=linux-aarch64-gb10" -- --sim-os linux --sim-arch aarch64 --sim-gpu gb10 --profile "$p"
    check "gb10-$p-json" 0 '"topology":"linux-aarch64-gb10"' -- --sim-os linux --sim-arch aarch64 --sim-gpu gb10 --profile "$p" --json
done
check aarch64 0 "TOPOLOGY=linux-aarch64" -- --sim-os linux --sim-arch arm64 --sim-gpu none --profile studio
check macos 0 "TOPOLOGY=macos-arm64" -- --sim-os darwin --sim-arch arm64
check macos-json 0 '"topology":"macos-arm64"' -- --sim-os darwin --sim-arch aarch64 --json
check wsl2 0 "TOPOLOGY=wsl2-x86_64" -- --sim-os wsl2 --sim-arch amd64 --profile full
check dry-run 0 "SI_INSTALL_2_0 PASS action=dry-run" -- $SIM --dry-run --install
check env-bases 0 "OMC_DOWNLOAD_PAGE=https://omegese.com/downloads/" -- $SIM

# ---- usage errors
check unknown-option 2 '"error":"unknown_option:--bogus"' -- --json --bogus
check missing-prefix 2 "reason=missing_prefix_arg" -- --prefix
check missing-profile-json 2 '"error":"missing_profile_arg"' -- --json --profile
check bad-profile 2 "reason=unsupported_profile:huge" -- --profile huge
check dotdot-prefix 2 '"error":"unsafe_prefix:/tmp/../etc"' -- --prefix /tmp/../etc --json
check empty-prefix 2 "reason=unsafe_prefix:" -- --prefix ""
check bad-topology 2 '"error":"unsupported_topology:darwin:x86_64"' -- --sim-os darwin --sim-arch x86_64 --json
check bad-sim-gpu 2 "reason=unsupported_sim_gpu:h100" -- --sim-os linux --sim-arch aarch64 --sim-gpu h100
check install-no-bundle 2 '"error":"install_requires_verify_bundle"' -- $SIM --install --json

# ---- JSON escaping (Codex P2): control bytes, quote, backslash, UTF-8 and an invalid byte
odd_prefix=$(printf '/tmp/x\ty\001"\\\303\251\377\nz')
check json-escape 0 '"prefix":"/tmp/x\ty\u0001\"\\é\ufffd\nz"' -- $SIM --json --prefix "$odd_prefix"
check json-escape-error 2 '"error":"unsupported_profile:a\"b\\c\u001b\r"' -- --json --profile "$(printf 'a"b\\c\033\r')"
if command -v python3 >/dev/null 2>&1; then
    CASES=$((CASES + 1))
    CASE=json-parse
    run_sh $SIM --json --prefix "$odd_prefix"
    if python3 -c 'import json,sys; json.load(open(sys.argv[1], encoding="utf-8"))' "$WORK/sh.out"; then
        PASS=$((PASS + 1))
    else
        fail "python3 cannot parse the JSON"
    fi
else
    printf 'NOT_RUN json-parse: no python3\n'
fi

# ---- bundle verification
B=$(bundle good a sub/b.txt)
printf '#!/bin/sh\n' >"$B/tool"
chmod 755 "$B/tool"
printf '%s  tool\n' "$(sha "$B/tool")" >>"$B/SHA256SUMS.txt"
printf '# comment\n\n' >>"$B/SHA256SUMS.txt"
check verify 0 "VERIFY=PASS files=3" -- $SIM --verify-bundle "$B"
check verify-json 0 '"verified_files":3' -- $SIM --verify-bundle "$B" --json

# Codex P1: listed a and b, unlisted "a b" used to pass because the scan split it in two
B=$(bundle spaced a b)
printf 'not listed\n' >"$B/a b"
check spaced-name 1 '"error":"unsafe_bundle_name"' -- $SIM --verify-bundle "$B" --json
B=$(bundle globbed a)
printf 'x\n' >"$B/*"
check glob-name 1 "reason=unsafe_bundle_name" -- $SIM --verify-bundle "$B"
B=$(bundle newline a)
printf 'x\n' >"$B/a${NL}b"
check newline-name 1 "reason=unsafe_bundle_name" -- $SIM --verify-bundle "$B"
B=$(bundle nested-space a)
mkdir -p "$B/d d"
printf 'x\n' >"$B/d d/x"
check nested-space 1 "reason=unsafe_bundle_name" -- $SIM --verify-bundle "$B"
B=$(bundle symlink a)
ln -s a "$B/link"
check symlink 1 "reason=unsupported_bundle_entry:link" -- $SIM --verify-bundle "$B"
B=$(bundle symlink-dir a)
mkdir "$B/real"
ln -s real "$B/zdir"
check symlink-dir 1 "reason=unsupported_bundle_entry:zdir" -- $SIM --verify-bundle "$B"
B=$(bundle fifo a)
mkfifo "$B/pipe"
check fifo 1 "reason=unsupported_bundle_entry:pipe" -- $SIM --verify-bundle "$B"
B=$(bundle extra a)
printf 'x\n' >"$B/zz"
printf 'x\n' >"$B/m"
check extra-file 1 '"error":"unverified_extra_file:m"' -- $SIM --verify-bundle "$B" --json
B=$(bundle mismatch a b)
printf 'changed\n' >"$B/b"
check mismatch 1 "reason=sha256_mismatch:b" -- $SIM --verify-bundle "$B"
B=$(bundle cols a)
printf '%s  a  extra\n' "$(sha "$B/a")" >"$B/SHA256SUMS.txt"
check three-columns 1 "reason=malformed_checksum_line" -- $SIM --verify-bundle "$B"
B=$(bundle upper a)
tr 'a-f' 'A-F' <"$B/SHA256SUMS.txt" | sed 's/  A$/  a/' >"$B/s" && mv "$B/s" "$B/SHA256SUMS.txt"
check uppercase-hex 1 "reason=malformed_sha256_hex" -- $SIM --verify-bundle "$B"
for bad in ../a ./a a//b /a a/ a/./b a/. .; do
    B=$(bundle "path-$(printf '%s' "$bad" | tr './' 'dS')" a)
    printf '%s  %s\n' "$(sha "$B/a")" "$bad" >"$B/SHA256SUMS.txt"
    check "unsafe-path $bad" 1 "reason=unsafe_bundle_path:$bad" -- $SIM --verify-bundle "$B"
done
B=$(bundle self a)
printf '%s  SHA256SUMS.txt\n' "$(sha "$B/a")" >>"$B/SHA256SUMS.txt"
check self-reference 1 "reason=self_referential_sums" -- $SIM --verify-bundle "$B"
B=$(bundle missing a)
printf '%s  gone\n' "$(sha "$B/a")" >>"$B/SHA256SUMS.txt"
check missing-file 1 "reason=missing_bundle_file:gone" -- $SIM --verify-bundle "$B"
B=$(bundle listed-dir a)
mkdir "$B/dir"
printf '%s  dir\n' "$(sha "$B/a")" >>"$B/SHA256SUMS.txt"
check listed-directory 1 "reason=missing_bundle_file:dir" -- $SIM --verify-bundle "$B"
B=$(bundle dup a)
sed -n 1p "$B/SHA256SUMS.txt" >>"$B/SHA256SUMS.txt"
check duplicate 1 "reason=duplicate_bundle_path:a" -- $SIM --verify-bundle "$B"
B=$(bundle empty)
printf '# nothing\n' >"$B/SHA256SUMS.txt"
check empty-sums 1 "reason=empty_SHA256SUMS.txt" -- $SIM --verify-bundle "$B"
B=$(bundle nosums a)
rm "$B/SHA256SUMS.txt"
check missing-sums 1 '"error":"missing_SHA256SUMS.txt"' -- $SIM --verify-bundle "$B" --json
check missing-dir 1 "reason=bundle_dir_missing:$WORK/none" -- $SIM --verify-bundle "$WORK/none"

# ---- install
P="$WORK/prefix"
B=$(bundle inst a sub/b.txt)
printf '#!/bin/sh\necho hi\n' >"$B/tool"
chmod 755 "$B/tool"
printf '%s  tool\n' "$(sha "$B/tool")" >>"$B/SHA256SUMS.txt"
rm -rf "$P"
check install 0 "INSTALL=PASS files=3 prefix=$P" -- $SIM --verify-bundle "$B" --install --prefix "$P"
CASES=$((CASES + 1))
CASE=install-tree
before=$FAIL
want_tree=$(printf '%s\n' ". 755" "./bin 755" "./bin/tool 755 $(sha "$B/tool")" "./share 755" "./share/si-2.0 755" \
    "./share/si-2.0/SHA256SUMS.txt 644 $(sha "$B/SHA256SUMS.txt")" \
    "./share/si-2.0/a 644 $(sha "$B/a")" \
    "./share/si-2.0/b.txt 644 $(sha "$B/sub/b.txt")")
rm -rf "$P"
run_sh $SIM --verify-bundle "$B" --install --prefix "$P"
sh_tree=$(tree "$P")
[ "$sh_tree" = "$want_tree" ] || { fail "shell installed tree differs"; printf '%s\n' "$sh_tree" | sed 's/^/    /'; }
if [ -n "$OM_BIN" ]; then
    rm -rf "$P"
    run_om $SIM --verify-bundle "$B" --install --prefix "$P"
    om_tree=$(tree "$P")
    [ "$om_tree" = "$sh_tree" ] || { fail "om installed tree differs"; printf '%s\n' "$om_tree" | sed 's/^/    /'; }
fi
[ "$FAIL" -eq "$before" ] && PASS=$((PASS + 1))

rm -rf "$P"
check install-json 0 '"action":"install"' -- $SIM --verify-bundle "$B" --install --prefix "$P" --json
check found-omc 0 "OMC_INSTALLED=no" -- $SIM --prefix "$P"
mkdir -p "$P/bin"
printf '#!/bin/sh\n' >"$P/bin/omc"
chmod 755 "$P/bin/omc"
check found-omc-prefix 0 "OMC_INSTALLED=yes ($P/bin/omc)" -- $SIM --prefix "$P"
check found-omc-json 0 "\"omc\":{\"installed\":true,\"path\":\"$P/bin/omc\"" -- $SIM --prefix "$P" --json
mkdir -p "$WORK/home/.local/bin"
printf '#!/bin/sh\n' >"$WORK/home/.local/bin/omega-helix"
chmod 755 "$WORK/home/.local/bin/omega-helix"
check found-helix-home 0 "HELIX_INSTALLED=yes ($WORK/home/.local/bin/omega-helix)" -- $SIM --prefix "$P"
rm -rf "$WORK/home/.local"

B=$(bundle collide x/same y/same)
check install-collision 1 "reason=install_name_collision:share/si-2.0/same" -- $SIM --verify-bundle "$B" --install --prefix "$WORK/p2"
B=$(bundle collide-sums a sub/SHA256SUMS.txt)
check install-sums-collision 1 "reason=install_name_collision:share/si-2.0/SHA256SUMS.txt" -- $SIM --verify-bundle "$B" --install --prefix "$WORK/p3"
B=$(bundle blocked a)
mkdir -p "$WORK/p4"
printf 'file\n' >"$WORK/p4/bin"
check install-mkdir-fails 1 '"error":"install_failed:mkdir"' -- $SIM --verify-bundle "$B" --install --prefix "$WORK/p4" --json
B=$(bundle readonly-share a)
mkdir -p "$WORK/p5/bin" "$WORK/p5/share/si-2.0"
chmod 555 "$WORK/p5/share/si-2.0"
if [ "$(id -u)" -ne 0 ]; then
    check install-copy-fails 1 "reason=install_failed:share/si-2.0/SHA256SUMS.txt" -- $SIM --verify-bundle "$B" --install --prefix "$WORK/p5"
else
    printf 'NOT_RUN install-copy-fails: running as root, a read-only directory does not stop root\n'
fi

# ---- help: same options; only the program name differs
CASES=$((CASES + 1))
CASE=help
before=$FAIL
run_sh --help
[ "$SH_RC" -eq 0 ] || fail "shell --help exit $SH_RC"
grep -q -- '--verify-bundle <dir>' "$WORK/sh.out" || fail "shell --help lacks --verify-bundle"
if [ -n "$OM_BIN" ]; then
    run_om -h
    [ "$OM_RC" -eq 0 ] || fail "om -h exit $OM_RC"
    sed 1d "$WORK/sh.out" >"$WORK/sh.help"
    sed 1d "$WORK/om.out" >"$WORK/om.help"
    cmp -s "$WORK/sh.help" "$WORK/om.help" || fail "help text differs"
fi
[ "$FAIL" -eq "$before" ] && PASS=$((PASS + 1))

# ---- host detection: the binary reports its own CPU, so it matches the shell only natively
if [ -n "$OM_BIN" ]; then
    CASES=$((CASES + 1))
    CASE=host-detect
    run_om --json
    if [ "$OM_RC" -eq 0 ] && grep -q '"topology":"linux-' "$WORK/om.out"; then
        PASS=$((PASS + 1))
    else
        fail "om host detection exit $OM_RC: $(cat "$WORK/om.out" "$WORK/om.err")"
    fi
fi

# ---- release checksum list: current, and covering every file in the folder
CASES=$((CASES + 1))
CASE=release-sums
before=$FAIL
rel="$here/.."
if command -v sha256sum >/dev/null 2>&1; then
    (cd "$rel" && sha256sum -c --quiet SHA256SUMS-2.0.txt) >/dev/null 2>&1 || fail "SHA256SUMS-2.0.txt does not match the files"
else
    (cd "$rel" && shasum -a 256 -c -s SHA256SUMS-2.0.txt) >/dev/null 2>&1 || fail "SHA256SUMS-2.0.txt does not match the files"
fi
listed=$(awk '{print $2}' "$rel/SHA256SUMS-2.0.txt" | LC_ALL=C sort)
present=$(cd "$rel" && find . -type f ! -name SHA256SUMS-2.0.txt -print | sed 's|^\./||' | LC_ALL=C sort)
[ "$listed" = "$present" ] || fail "SHA256SUMS-2.0.txt does not list exactly the files in the folder"
[ "$FAIL" -eq "$before" ] && PASS=$((PASS + 1))

om_state="NOT_RUN"
[ -n "$OM_BIN" ] && om_state="compared"
if [ "$FAIL" -eq 0 ]; then
    printf 'INSTALLER_TESTS PASS cases=%s om=%s\n' "$CASES" "$om_state"
    exit 0
fi
printf 'INSTALLER_TESTS FAIL cases=%s failed_checks=%s om=%s\n' "$CASES" "$FAIL" "$om_state"
exit 1
