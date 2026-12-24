#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# One command for the UXL checks across AArch64 Linux, x86-64 Linux, and Apple Silicon macOS.
# On AArch64 Linux with runnable seed/out/omc and default (zero-argument) invocation,
# runs pure seeded-Omega seed/build/release.om uxl directly (standalone Pure Omega on the delivery path).
# On Apple Silicon macOS (seed/out/omc-macos) and x86-64 Linux (seed/out/omc-x86_64), or when
# CLI flags are passed (--install-deps, --evidence, --level1, --help), runs tools/uxl/run_all.py
# with native host omc execution (zero QEMU).
cd "$(dirname "$0")" || exit 1
want_install=0
want_py=0
for arg in "$@"; do
    case "$arg" in
        --install-deps) want_install=1; want_py=1 ;;
        *) want_py=1 ;;
    esac
done
if [ "$want_py" -eq 0 ] && [ -x seed/out/omc ] && [ "$(uname -s)-$(uname -m)" = "Linux-aarch64" ]; then
    mkdir -p build/uxl-om
    BIN="build/uxl-om/om-release.$$"
    WORK="build/uxl-om/work.$$"
    trap 'rm -rf "$BIN" "$WORK"' EXIT INT TERM
    cat seed/build/common.om seed/build/release.om | seed/out/omc > "$BIN" || exit 1
    chmod 755 "$BIN"
    rc=0
    "./$BIN" uxl "$WORK" || rc=$?
    exit "$rc"
fi
if [ "$want_install" -eq 1 ] && ! command -v python3 >/dev/null 2>&1; then
    if [ -f /etc/debian_version ]; then
        if [ "$(id -u)" -eq 0 ]; then
            DEBIAN_FRONTEND=noninteractive apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y python3 || exit 1
        else
            sudo DEBIAN_FRONTEND=noninteractive apt-get update && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y python3 || exit 1
        fi
    fi
fi
exec python3 tools/uxl/run_all.py "$@"
