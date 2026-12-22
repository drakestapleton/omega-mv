#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Sovereign Intelligence 2.0 Installer and Fail-Closed Bundle Verifier (v2.0.0)
# Pure POSIX sh. Zero telemetry. Zero piped remote execution. Zero firmware writes.
set -eu

export DO_NOT_TRACK=1
export DISABLE_TELEMETRY=1
export DISABLE_ERROR_REPORTING=1

SI_VERSION="2.0.0"
OMC_PIN_SHA256="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"

SIM_OS=""
SIM_ARCH=""
SIM_GPU=""
DRY_RUN=0
DO_INSTALL=0
JSON_OUT=0
BUNDLE_DIR=""
PREFIX="${HOME:-/tmp}/.local"
PROFILE="core"
REPO_BASE="${SI_REPO_BASE:-https://interplane.io/drakestapleton}"
OMEGA_WEB_BASE="${SI_OMEGA_BASE:-https://interplane.io/omega}"

# Pre-scan for --json so argument and validation errors also emit valid JSON.
for _arg in "$@"; do
    if [ "$_arg" = "--json" ]; then
        JSON_OUT=1
        break
    fi
done

# JSON string body for any byte string: quote, backslash and every control byte
# (0x00-0x1f, 0x7f) are escaped; valid UTF-8 passes through; each byte of an
# invalid UTF-8 sequence becomes U+FFFD, so the output is always valid JSON.
json_escape() {
    printf '%s' "$1" | od -An -v -tu1 | LC_ALL=C awk '
{ for (i = 1; i <= NF; i++) b[n++] = $i + 0 }
END {
    out = ""
    i = 0
    while (i < n) {
        c = b[i]
        if (c == 34) { out = out "\\\""; i++; continue }
        if (c == 92) { out = out "\\\\"; i++; continue }
        if (c == 8) { out = out "\\b"; i++; continue }
        if (c == 9) { out = out "\\t"; i++; continue }
        if (c == 10) { out = out "\\n"; i++; continue }
        if (c == 12) { out = out "\\f"; i++; continue }
        if (c == 13) { out = out "\\r"; i++; continue }
        if (c < 32 || c == 127) { out = out sprintf("\\u%04x", c); i++; continue }
        if (c < 128) { out = out sprintf("%c", c); i++; continue }
        len = 0; lo = 128; hi = 191
        if (c >= 194 && c <= 223) len = 2
        else if (c == 224) { len = 3; lo = 160 }
        else if ((c >= 225 && c <= 236) || c == 238 || c == 239) len = 3
        else if (c == 237) { len = 3; hi = 159 }
        else if (c == 240) { len = 4; lo = 144 }
        else if (c >= 241 && c <= 243) len = 4
        else if (c == 244) { len = 4; hi = 143 }
        ok = (len > 0 && i + len <= n)
        if (ok && (b[i + 1] < lo || b[i + 1] > hi)) ok = 0
        for (k = 2; ok && k < len; k++) if (b[i + k] < 128 || b[i + k] > 191) ok = 0
        if (!ok) { out = out "\\ufffd"; i++; continue }
        for (k = 0; k < len; k++) out = out sprintf("%c", b[i + k])
        i += len
    }
    printf "%s", out
}'
}

usage() {
    cat <<'EOF'
Usage: sh install-si-2.0.sh [OPTIONS]

Sovereign Intelligence 2.0 (v2.0.0) Cross-Platform Installer and Fail-Closed Verifier

Options:
  --profile core|studio|full        Component profile (default: core)
  --prefix <dir>                    Installation prefix (default: $HOME/.local)
  --verify-bundle <dir>             Verify <dir>/SHA256SUMS.txt fail-closed before any action
  --install                         Install verified bundle artifacts into --prefix
  --dry-run                         Print resolved topology, plan, and verification steps only
  --json                            Emit valid machine-readable JSON on both success and failure
  --sim-os linux|darwin|wsl2        Simulate host OS for cross-platform testing
  --sim-arch aarch64|arm64|x86_64   Simulate host CPU architecture
  --sim-gpu gb10|none               Simulate GB10 SM121 presence on linux-aarch64
  -h, --help                        Show this help message
EOF
}

die() {
    reason="$1"
    code="${2:-1}"
    if [ "$JSON_OUT" -eq 1 ]; then
        printf '{"ok":false,"version":"%s","error":"%s","exit_code":%s}\n' \
            "$(json_escape "$SI_VERSION")" \
            "$(json_escape "$reason")" \
            "$code"
    else
        printf 'SI_INSTALL_2_0 FAIL reason=%s\n' "$reason" >&2
    fi
    exit "$code"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --profile)
            [ $# -ge 2 ] || die "missing_profile_arg" 2
            PROFILE="$2"
            shift 2
            ;;
        --prefix)
            [ $# -ge 2 ] || die "missing_prefix_arg" 2
            PREFIX="$2"
            shift 2
            ;;
        --verify-bundle)
            [ $# -ge 2 ] || die "missing_verify_bundle_arg" 2
            BUNDLE_DIR="$2"
            shift 2
            ;;
        --install)
            DO_INSTALL=1
            shift
            ;;
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        --json)
            JSON_OUT=1
            shift
            ;;
        --sim-os)
            [ $# -ge 2 ] || die "missing_sim_os_arg" 2
            SIM_OS="$2"
            shift 2
            ;;
        --sim-arch)
            [ $# -ge 2 ] || die "missing_sim_arch_arg" 2
            SIM_ARCH="$2"
            shift 2
            ;;
        --sim-gpu)
            [ $# -ge 2 ] || die "missing_sim_gpu_arg" 2
            SIM_GPU="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "unknown_option:$1" 2
            ;;
    esac
done

case "$PROFILE" in
    core|studio|full) ;;
    *) die "unsupported_profile:$PROFILE" 2 ;;
esac

case "$PREFIX" in
    ""|*..*) die "unsafe_prefix:$PREFIX" 2 ;;
esac

detect_os() {
    if [ -n "$SIM_OS" ]; then
        printf '%s' "$SIM_OS"
        return
    fi
    raw_os=$(uname -s 2>/dev/null || printf 'unknown')
    case "$raw_os" in
        Linux)
            if [ -r /proc/version ] && grep -qi 'microsoft' /proc/version 2>/dev/null; then
                printf 'wsl2'
            else
                printf 'linux'
            fi
            ;;
        Darwin)
            printf 'darwin'
            ;;
        *)
            printf '%s' "$raw_os"
            ;;
    esac
}

detect_arch() {
    if [ -n "$SIM_ARCH" ]; then
        printf '%s' "$SIM_ARCH"
        return
    fi
    uname -m 2>/dev/null || printf 'unknown'
}

detect_gb10() {
    if [ -n "$SIM_GPU" ]; then
        printf '%s' "$SIM_GPU"
        return
    fi
    # Read-only hardware topology inspection; never opens GPU device nodes or writes firmware.
    if [ -r /sys/devices/virtual/dmi/id/product_name ] && grep -qi 'DGX Spark' /sys/devices/virtual/dmi/id/product_name 2>/dev/null; then
        printf 'gb10'
        return
    fi
    if [ -r /proc/device-tree/model ] && grep -qi 'GB10\|Spark' /proc/device-tree/model 2>/dev/null; then
        printf 'gb10'
        return
    fi
    for vfile in /sys/bus/pci/devices/*/vendor; do
        [ -r "$vfile" ] || continue
        v=$(cat "$vfile" 2>/dev/null || printf '')
        if [ "$v" = "0x10de" ]; then
            dfile="${vfile%/vendor}/device"
            d=$(cat "$dfile" 2>/dev/null || printf '')
            case "$d" in
                0x2e12|0x2900|0x2b85|0x2c18|0x2c19)
                    printf 'gb10'
                    return
                    ;;
            esac
        fi
    done
    if [ -e /dev/aien-gpu ]; then
        printf 'gb10'
        return
    fi
    printf 'none'
}

HOST_OS=$(detect_os)
HOST_ARCH=$(detect_arch)
HOST_GPU="none"
TOPOLOGY=""

case "$HOST_OS:$HOST_ARCH" in
    linux:aarch64|linux:arm64)
        HOST_GPU=$(detect_gb10)
        case "$HOST_GPU" in
            gb10) TOPOLOGY="linux-aarch64-gb10" ;;
            none) TOPOLOGY="linux-aarch64" ;;
            *) die "unsupported_sim_gpu:$HOST_GPU" 2 ;;
        esac
        ;;
    linux:x86_64|linux:amd64)
        TOPOLOGY="linux-x86_64"
        ;;
    darwin:arm64|darwin:aarch64)
        TOPOLOGY="macos-arm64"
        ;;
    wsl2:x86_64|wsl2:amd64)
        TOPOLOGY="wsl2-x86_64"
        ;;
    *)
        die "unsupported_topology:${HOST_OS}:${HOST_ARCH}" 2
        ;;
esac

SHA256_TOOL=""

# Pick the hashing tool once, in this shell, so a missing tool fails with the
# normal error line instead of inside a command substitution.
pick_sha256_tool() {
    if command -v sha256sum >/dev/null 2>&1; then
        SHA256_TOOL="sha256sum"
    elif command -v shasum >/dev/null 2>&1; then
        SHA256_TOOL="shasum"
    else
        die "missing_sha256_tool" 2
    fi
}

sha256_of_file() {
    if [ "$SHA256_TOOL" = "shasum" ]; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        sha256sum "$1" | awk '{print $1}'
    fi
}

is_hex64() {
    case "$1" in
        [0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f])
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

# Bundle names: every path component may use only these bytes. Anything else
# (space, tab, newline, quotes, glob or shell characters, non-ASCII) is refused
# before any line of SHA256SUMS.txt is read, so no name can be split or expanded.
SAFE_NAME_BYTES='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._+@=,:-'
NL='
'

is_safe_relpath() {
    case "$1" in
        ""|/*|*/|*//*|*..*|.|./*|*/./*|*/.) return 1 ;;
        *[!"$SAFE_NAME_BYTES"/]*) return 1 ;;
    esac
    return 0
}

VERIFIED_COUNT=0
VERIFIED_LIST=""
VERIFIED_PAIRS=""
BUNDLE_FILES=""

# Walk the whole bundle before trusting anything in it: refuse unsafe names,
# refuse every entry that is not a regular file or a directory (symbolic links,
# devices, FIFOs, sockets), and record the regular files, one per line.
scan_bundle() {
    bdir="$1"
    bad=$(cd "$bdir" && LC_ALL=C find . ! -name . -name "*[!$SAFE_NAME_BYTES]*" -print) || die "bundle_scan_failed" 1
    # The offending name is not echoed: it is untrusted bytes, and a name with a
    # newline cannot be printed one per line anyway.
    [ -z "$bad" ] || die "unsafe_bundle_name" 1
    odd=$(cd "$bdir" && LC_ALL=C find . ! -type f ! -type d -print) || die "bundle_scan_failed" 1
    if [ -n "$odd" ]; then
        first=$(printf '%s\n' "$odd" | sed 's|^\./||' | LC_ALL=C sort | sed -n 1p)
        die "unsupported_bundle_entry:$first" 1
    fi
    raw=$(cd "$bdir" && LC_ALL=C find . -type f -print) || die "bundle_scan_failed" 1
    BUNDLE_FILES=$(printf '%s\n' "$raw" | sed 's|^\./||' | LC_ALL=C sort)
}

verify_bundle() {
    bdir="$1"
    [ -d "$bdir" ] || die "bundle_dir_missing:$bdir" 1
    pick_sha256_tool
    sums="$bdir/SHA256SUMS.txt"
    [ -e "$sums" ] || die "missing_SHA256SUMS.txt" 1

    scan_bundle "$bdir"
    [ -f "$sums" ] && [ -r "$sums" ] || die "missing_SHA256SUMS.txt" 1

    VERIFIED_COUNT=0
    VERIFIED_LIST=""
    VERIFIED_PAIRS=""

    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in
            ""|\#*) continue ;;
        esac
        want_hash=$(printf '%s\n' "$line" | awk '{print $1}')
        rel_path=$(printf '%s\n' "$line" | awk '{print $2}')
        extra_col=$(printf '%s\n' "$line" | awk '{print $3}')
        [ -z "$extra_col" ] || die "malformed_checksum_line" 1
        is_hex64 "$want_hash" || die "malformed_sha256_hex" 1
        is_safe_relpath "$rel_path" || die "unsafe_bundle_path:$rel_path" 1
        [ "$rel_path" != "SHA256SUMS.txt" ] || die "self_referential_sums" 1
        case "$NL$BUNDLE_FILES$NL" in
            *"$NL$rel_path$NL"*) ;;
            *) die "missing_bundle_file:$rel_path" 1 ;;
        esac
        case "$VERIFIED_LIST$NL" in
            *"$NL$rel_path$NL"*) die "duplicate_bundle_path:$rel_path" 1 ;;
        esac
        got_hash=$(sha256_of_file "$bdir/$rel_path")
        if [ "$got_hash" != "$want_hash" ]; then
            die "sha256_mismatch:$rel_path" 1
        fi
        VERIFIED_COUNT=$((VERIFIED_COUNT + 1))
        VERIFIED_LIST="${VERIFIED_LIST}${NL}${rel_path}"
        VERIFIED_PAIRS="${VERIFIED_PAIRS}${NL}${want_hash} ${rel_path}"
    done < "$sums"

    [ "$VERIFIED_COUNT" -gt 0 ] || die "empty_SHA256SUMS.txt" 1

    # Fail closed if any regular file in the bundle is omitted from SHA256SUMS.txt.
    # Names are one per line and already checked safe, so nothing is split or expanded.
    while IFS= read -r candidate; do
        [ -n "$candidate" ] || continue
        [ "$candidate" = "SHA256SUMS.txt" ] && continue
        case "$VERIFIED_LIST$NL" in
            *"$NL$candidate$NL"*) ;;
            *) die "unverified_extra_file:$candidate" 1 ;;
        esac
    done <<EOF
$BUNDLE_FILES
EOF
}

# Destination of a verified file: executables go to bin/, everything else to
# share/si-2.0/. Prints the path relative to the prefix.
install_dest() {
    if [ -x "$1/$2" ]; then
        printf 'bin/%s' "${2##*/}"
    else
        printf 'share/si-2.0/%s' "${2##*/}"
    fi
}

install_verified_bundle() {
    bdir="$1"
    pfx="$2"
    # Two verified files must never land on the same destination, and none may
    # replace the installed copy of SHA256SUMS.txt.
    dests="${NL}share/si-2.0/SHA256SUMS.txt"
    while IFS=' ' read -r want rel; do
        [ -n "$rel" ] || continue
        d=$(install_dest "$bdir" "$rel")
        case "$dests$NL" in
            *"$NL$d$NL"*) die "install_name_collision:$d" 1 ;;
        esac
        dests="${dests}${NL}${d}"
    done <<EOF
$VERIFIED_PAIRS
EOF

    mkdir -p "$pfx/bin" "$pfx/share/si-2.0" 2>/dev/null || die "install_failed:mkdir" 1
    install_copy "$bdir/SHA256SUMS.txt" "$pfx/share/si-2.0/SHA256SUMS.txt" 644 ""
    while IFS=' ' read -r want rel; do
        [ -n "$rel" ] || continue
        d=$(install_dest "$bdir" "$rel")
        case "$d" in
            bin/*) install_copy "$bdir/$rel" "$pfx/$d" 755 "$want" ;;
            *) install_copy "$bdir/$rel" "$pfx/$d" 644 "$want" ;;
        esac
        if [ "$TOPOLOGY" = "macos-arm64" ]; then
            case "$d" in
                bin/*)
                    command -v xattr >/dev/null 2>&1 && xattr -d com.apple.quarantine "$pfx/$d" 2>/dev/null || true
                    command -v codesign >/dev/null 2>&1 && codesign -s - -f "$pfx/$d" >/dev/null 2>&1 || true
                    ;;
            esac
        fi
    done <<EOF
$VERIFIED_PAIRS
EOF
}

# Copy src to a temporary file beside dst, check the copy against the hash that
# was verified (the bundle could change between verify and copy), then rename.
install_copy() {
    src="$1"
    dst="$2"
    mode="$3"
    want="$4"
    tmp="$dst.si2-tmp.$$"
    rm -f "$tmp" 2>/dev/null || die "install_failed:${dst#"$PREFIX"/}" 1
    cp "$src" "$tmp" 2>/dev/null || { rm -f "$tmp"; die "install_failed:${dst#"$PREFIX"/}" 1; }
    if [ -n "$want" ]; then
        got=$(sha256_of_file "$tmp")
        if [ "$got" != "$want" ]; then
            rm -f "$tmp"
            die "install_hash_changed:${dst#"$PREFIX"/}" 1
        fi
    fi
    chmod "$mode" "$tmp" 2>/dev/null || { rm -f "$tmp"; die "install_failed:${dst#"$PREFIX"/}" 1; }
    mv -f "$tmp" "$dst" 2>/dev/null || { rm -f "$tmp"; die "install_failed:${dst#"$PREFIX"/}" 1; }
}

profile_components() {
    case "$PROFILE:$TOPOLOGY" in
        core:linux-aarch64-gb10)   printf 'omc,ng,omega-memo,omega-replay,omega-physics,omega-metabd,omega-mesh,si2-live,omega-gpu-vfio' ;;
        studio:linux-aarch64-gb10) printf 'omc,ng,omega-memo,omega-replay,omega-physics,omega-metabd,omega-mesh,si2-live,omega-gpu-vfio,omega-helix' ;;
        full:linux-aarch64-gb10)   printf 'omc,ng,omega-memo,omega-replay,omega-physics,omega-metabd,omega-mesh,si2-live,omega-gpu-vfio,omega-helix,omega-seats,aienux-si2' ;;
        core:*)                    printf 'omc,ng,omega-memo,omega-replay,omega-physics,omega-metabd,omega-mesh,si2-live' ;;
        studio:*)                  printf 'omc,ng,omega-memo,omega-replay,omega-physics,omega-metabd,omega-mesh,si2-live,omega-helix' ;;
        full:*)                    printf 'omc,ng,omega-memo,omega-replay,omega-physics,omega-metabd,omega-mesh,si2-live,omega-helix,omega-seats' ;;
    esac
}

find_bin_path() {
    name="$1"
    if [ -x "$PREFIX/bin/$name" ]; then
        printf '%s' "$PREFIX/bin/$name"
        return 0
    fi
    if found=$(command -v "$name" 2>/dev/null); then
        printf '%s' "$found"
        return 0
    fi
    if [ -x "${HOME:-/tmp}/.local/bin/$name" ]; then
        printf '%s' "${HOME:-/tmp}/.local/bin/$name"
        return 0
    fi
    return 1
}

print_topology_guidance() {
    case "$TOPOLOGY" in
        linux-aarch64-gb10)
            printf 'RUNTIME=pure-omega-aarch64-gb10-vfio\n'
            printf 'INSTALL_PATH=native-elf-and-pure-omega-vfio\n'
            printf 'OMC_DOWNLOAD_PAGE=%s/\n' "$OMEGA_WEB_BASE"
            printf 'NOTES=DGX Spark GB10 detected; pure seeded Omega native ELF plus userspace vfio-pci compute path (zero third-party GPU toolkit required)\n'
            ;;
        linux-aarch64)
            printf 'RUNTIME=pure-omega-aarch64-elf\n'
            printf 'INSTALL_PATH=native-static-elf\n'
            printf 'OMC_DOWNLOAD_PAGE=%s/\n' "$OMEGA_WEB_BASE"
            printf 'NOTES=Native Linux AArch64 pure seeded Omega ELF toolchain and SI 2.0 stack\n'
            ;;
        linux-x86_64)
            printf 'RUNTIME=pure-omega-x86linux-elf\n'
            printf 'INSTALL_PATH=static-x86linux-elf\n'
            printf 'OMC_DOWNLOAD_PAGE=%s/\n' "$OMEGA_WEB_BASE"
            printf 'NOTES=Native Linux x86_64 static x86linux omc ELF toolchain\n'
            ;;
        macos-arm64)
            printf 'RUNTIME=pure-omega-a64macos-macho\n'
            printf 'INSTALL_PATH=homebrew-or-verified-terminal-codesign\n'
            printf 'HOMEBREW_CMD=brew tap drakestapleton/omega %s/homebrew-omega.git && brew install drakestapleton/omega/omc\n' "$REPO_BASE"
            printf 'MACOS_POST_VERIFY=xattr -d com.apple.quarantine <bin> && codesign -s - -f <bin> (run ONLY after archive and binary SHA-256 pass)\n'
            printf 'NOTES=Apple Silicon macOS Mach-O build; zero notarization fees; avoid raw browser archive launches\n'
            ;;
        wsl2-x86_64)
            printf 'RUNTIME=pure-omega-wsl2-x86linux-elf\n'
            printf 'INSTALL_PATH=wsl2-static-x86linux-plus-online-compiler\n'
            printf 'ONLINE_COMPILER=%s/compile/\n' "$OMEGA_WEB_BASE"
            printf 'NOTES=Windows 10/11 via WSL 2 static x86linux ELF verified with sha256sum -c; no native Windows .exe is shipped\n'
            ;;
    esac
}

if [ -n "$BUNDLE_DIR" ]; then
    verify_bundle "$BUNDLE_DIR"
fi

COMPONENTS=$(profile_components)
OMC_PATH=$(find_bin_path omc || true)
HELIX_PATH=$(find_bin_path omega-helix || true)
OMC_INSTALL_CMD=""
case "$TOPOLOGY" in
    macos-arm64)
        OMC_INSTALL_CMD="brew tap drakestapleton/omega ${REPO_BASE}/homebrew-omega.git && brew install drakestapleton/omega/omc"
        ;;
    *)
        OMC_INSTALL_CMD="See ${OMEGA_WEB_BASE}/#downloads for SHA-256 verified static omc archive (or build from omega-mv seed/omega-from-seed.sh)"
        ;;
esac
HELIX_CLONE_CMD="git clone ${REPO_BASE}/omega-helix.git && cd omega-helix && sh install.sh --prefix \"$PREFIX\""
SI2_CLONE_CMD="git clone ${REPO_BASE}/omega-mv.git && cd omega-mv && sha256sum -c seed/out/omc.sha256"

MODE_NAME="plan-only"
ACTION_NAME="plan"
if [ "$DRY_RUN" -eq 1 ]; then
    MODE_NAME="dry-run"
    ACTION_NAME="dry-run"
elif [ "$DO_INSTALL" -eq 1 ]; then
    [ -n "$BUNDLE_DIR" ] || die "install_requires_verify_bundle" 2
    install_verified_bundle "$BUNDLE_DIR" "$PREFIX"
    MODE_NAME="install"
    ACTION_NAME="install"
elif [ -n "$BUNDLE_DIR" ]; then
    MODE_NAME="verify-only"
    ACTION_NAME="verify-bundle"
fi

if [ "$JSON_OUT" -eq 1 ]; then
    printf '{'
    printf '"ok":true,'
    printf '"version":"%s",' "$(json_escape "$SI_VERSION")"
    printf '"omc_pin_sha256":"%s",' "$(json_escape "$OMC_PIN_SHA256")"
    printf '"action":"%s",' "$(json_escape "$ACTION_NAME")"
    printf '"mode":"%s",' "$(json_escape "$MODE_NAME")"
    printf '"topology":"%s",' "$(json_escape "$TOPOLOGY")"
    printf '"profile":"%s",' "$(json_escape "$PROFILE")"
    printf '"prefix":"%s",' "$(json_escape "$PREFIX")"
    printf '"components":"%s",' "$(json_escape "$COMPONENTS")"
    printf '"telemetry":"disabled",'
    printf '"omc":{"installed":%s,"path":"%s","install_cmd":"%s"},' \
        "$([ -n "$OMC_PATH" ] && printf true || printf false)" \
        "$(json_escape "$OMC_PATH")" \
        "$(json_escape "$OMC_INSTALL_CMD")"
    printf '"omega_helix":{"installed":%s,"path":"%s","clone_install_cmd":"%s","studio_cmd":"omega-helix studio","agent_cmd":"omega-helix agent --json"},' \
        "$([ -n "$HELIX_PATH" ] && printf true || printf false)" \
        "$(json_escape "$HELIX_PATH")" \
        "$(json_escape "$HELIX_CLONE_CMD")"
    printf '"si2_verify_cmd":"%s",' "$(json_escape "$SI2_CLONE_CMD")"
    printf '"verified_files":%s' "$VERIFIED_COUNT"
    printf '}\n'
    exit 0
fi

printf 'VERSION=%s\n' "$SI_VERSION"
printf 'OMC_PIN_SHA256=%s\n' "$OMC_PIN_SHA256"
printf 'TOPOLOGY=%s\n' "$TOPOLOGY"
printf 'PROFILE=%s\n' "$PROFILE"
printf 'PREFIX=%s\n' "$PREFIX"
printf 'COMPONENTS=%s\n' "$COMPONENTS"
printf 'TELEMETRY=disabled\n'
print_topology_guidance
printf 'OMC_INSTALLED=%s\n' "$([ -n "$OMC_PATH" ] && printf 'yes (%s)' "$OMC_PATH" || printf 'no')"
printf 'HELIX_INSTALLED=%s\n' "$([ -n "$HELIX_PATH" ] && printf 'yes (%s)' "$HELIX_PATH" || printf 'no')"

if [ -n "$BUNDLE_DIR" ]; then
    printf 'VERIFY=PASS files=%s\n' "$VERIFIED_COUNT"
fi

if [ "$DRY_RUN" -eq 1 ]; then
    printf 'MODE=dry-run\n'
    printf 'SI_INSTALL_2_0 PASS action=dry-run\n'
    exit 0
fi

if [ "$DO_INSTALL" -eq 1 ]; then
    printf 'MODE=install\n'
    printf 'INSTALL=PASS files=%s prefix=%s\n' "$VERIFIED_COUNT" "$PREFIX"
    printf 'SI_INSTALL_2_0 PASS action=install\n'
    exit 0
fi

if [ -n "$BUNDLE_DIR" ]; then
    printf 'MODE=verify-only\n'
    printf 'SI_INSTALL_2_0 PASS action=verify-bundle\n'
    exit 0
fi

printf 'NEXT_STEP_OMC=%s\n' "$OMC_INSTALL_CMD"
printf 'NEXT_STEP_SI2=%s\n' "$SI2_CLONE_CMD"
printf 'NEXT_STEP_HELIX=%s\n' "$HELIX_CLONE_CMD"
printf 'MODE=plan-only\n'
printf 'SI_INSTALL_2_0 PASS action=plan\n'
exit 0
