#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/nvidia/hopper/session-h2/pack.sh: Build self-contained x86-64 NVIDIA Hopper/H200 Session H2 bundle.
# Usage: sh gpu/nvidia/hopper/session-h2/pack.sh OUT_DIR
set -eu

if [ "$#" -ne 1 ]; then
  echo "usage: sh gpu/nvidia/hopper/session-h2/pack.sh OUT_DIR" >&2
  exit 2
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/../../../.." && pwd)
OUT_DIR=$1
OMC="$ROOT/seed/out/omc"

if [ "$(uname -m)" != "aarch64" ] && [ "$(uname -m)" != "arm64" ]; then
  echo "SESSION-H2-PACK NOT_RUN: pack.sh requires native AArch64 Linux for pinned seed/out/omc" >&2
  exit 3
fi

want_omc=$(awk 'NR==1 {print $1}' "$ROOT/seed/out/omc.sha256")
got_omc=$(sha256sum "$OMC" | awk '{print $1}')
if [ "$got_omc" != "$want_omc" ]; then
  echo "SESSION-H2-PACK REFUSED: seed/out/omc sha256=$got_omc want=$want_omc" >&2
  exit 69
fi

BUNDLE="$OUT_DIR/hopper-session-h2-bundle"
rm -rf "$BUNDLE" "$OUT_DIR/hopper-session-h2-bundle.tar.gz"
mkdir -p "$BUNDLE/bin"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

build_om() {
  out=$1; shift
  "$OMC" < "$1" > "$out" 2>"$work/err"
  if [ -s "$work/err" ]; then
    cat "$work/err" >&2
    exit 1
  fi
  chmod 755 "$out"
}

echo "[pack] compiling static x86-64 Hopper infer + serve + emit-plan binaries"
{
  printf 'target x86linux\nom2\n'
  grep -hvE '^(target x86linux|om2)$' \
    "$ROOT/gpu/nvidia/hopper/context.om" \
    "$ROOT/gpu/nvidia/hopper/qmd.om" \
    "$ROOT/gpu/nvidia/hopper/infer/sm90_q38_k1.om" \
    "$ROOT/gpu/nvidia/hopper/infer/sm90_q38_k2.om" \
    "$ROOT/gpu/nvidia/hopper/infer/sm90_q38_k3.om" \
    "$ROOT/gpu/nvidia/hopper/infer/sm90_q38_v2_k1.om" \
    "$ROOT/gpu/nvidia/hopper/infer/sm90_q38_v2_k2.om" \
    "$ROOT/gpu/nvidia/hopper/infer/sm90_q38_v2_k3.om" \
    "$ROOT/gpu/nvidia/hopper/infer/sm90_q38_v2_k4.om" \
    "$ROOT/gpu/nvidia/hopper/infer/sm90_q38_v3_chunk.om" \
    "$ROOT/gpu/tile/sm90_kern.om" \
    "$ROOT/gpu/nvidia/hopper/infer/sm90_q38_table.om" \
    "$ROOT/gpu/nvidia/hopper/infer/launch_nv.om"
} > "$work/launch_nv_all.om"
build_om "$BUNDLE/bin/launch-nv-x86" "$work/launch_nv_all.om"

{
  printf 'target x86linux\n'
  cat "$ROOT/gpu/amd/plan-gen/emit_plan.om"
} > "$work/emit_plan_x86.om"
build_om "$BUNDLE/bin/emit-plan-x86" "$work/emit_plan_x86.om"

{
  printf 'target x86linux\nom2\n'
  grep -vE '^(target x86linux|om2)$' "$ROOT/gpu/nvidia/hopper/serve/omega_serve_nv.om"
} > "$work/omega_serve_nv_x86.om"
build_om "$BUNDLE/bin/omega-serve-nv" "$work/omega_serve_nv_x86.om"

cp "$HERE/run-session-h2.sh" "$BUNDLE/run-session-h2.sh"
chmod 755 "$BUNDLE/run-session-h2.sh"

src_rev=$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo "unknown")
tree_state=clean
if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]; then
  if [ "${SESSION_H2_ALLOW_DIRTY:-0}" != "1" ]; then
    echo "SESSION-H2-PACK REFUSED: dirty tree at $src_rev; commit or set SESSION_H2_ALLOW_DIRTY=1" >&2
    exit 69
  fi
  tree_state=dirty
fi

cat > "$BUNDLE/MANIFEST.txt" <<EOF
OMEGA_HOPPER_SESSION_H2_BUNDLE v2
source_commit=$src_rev
source_tree=$tree_state
omc_sha256=$got_omc
launch_nv_x86_sha256=$(sha256sum "$BUNDLE/bin/launch-nv-x86" | awk '{print $1}')
emit_plan_x86_sha256=$(sha256sum "$BUNDLE/bin/emit-plan-x86" | awk '{print $1}')
omega_serve_nv_sha256=$(sha256sum "$BUNDLE/bin/omega-serve-nv" | awk '{print $1}')
EOF

(cd "$BUNDLE" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
tar -czf "$OUT_DIR/hopper-session-h2-bundle.tar.gz" -C "$OUT_DIR" hopper-session-h2-bundle
tar_sha=$(sha256sum "$OUT_DIR/hopper-session-h2-bundle.tar.gz" | awk '{print $1}')
echo "SESSION-H2-PACK PASS bundle=$OUT_DIR/hopper-session-h2-bundle.tar.gz sha256=$tar_sha"
