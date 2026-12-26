#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/pi5/dory2/m2/build.sh: Deterministic Pure Seeded OM-2 builder for Raspberry Pi 5
# Dory 2.0 Milestone 2 bare-metal BOOTAA64.EFI (Pi 5 & QEMU virt GICv2) and host tools.
# Usage: sh aienux/pi5/dory2/m2/build.sh [all|pi5|qemu|tools] [out_dir]

set -eu

if [ "$#" -gt 2 ]; then
  echo "usage: sh aienux/pi5/dory2/m2/build.sh [all|pi5|qemu|tools] [out_dir]" >&2
  exit 2
fi

MODE="${1:-all}"
case "$MODE" in
  all|pi5|qemu|tools) ;;
  *)
    echo "FAIL: unknown mode '$MODE' (expected all, pi5, qemu, or tools)" >&2
    exit 2
    ;;
esac

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT="$(CDPATH= cd -- "$DIR/../../../.." && pwd)"
SRC="$DIR/src"
OMC="${OMC:-$ROOT/seed/out/omc}"

if [ ! -x "$OMC" ]; then
  echo "FAIL: missing executable compiler at $OMC" >&2
  exit 2
fi

if [ "$#" -eq 2 ]; then
  OUT_DIR="$2"
elif [ -n "${OUT_DIR:-}" ]; then
  OUT_DIR="$OUT_DIR"
else
  OUT_DIR="$(mktemp -d "${TMPDIR:-/tmp}/aienos-pi5-dory2-m2-out.XXXXXX")"
fi

if [ -z "$OUT_DIR" ] || [ "$OUT_DIR" = "/" ]; then
  echo "FAIL: unsafe output directory: '$OUT_DIR'" >&2
  exit 2
fi
if [ -L "$OUT_DIR" ]; then
  echo "FAIL: refusing symlink output directory: $OUT_DIR" >&2
  exit 2
fi
if [ -e "$OUT_DIR" ] && [ ! -d "$OUT_DIR" ]; then
  echo "FAIL: output path exists and is not a directory: $OUT_DIR" >&2
  exit 2
fi
mkdir -p "$OUT_DIR"

TMP="$(mktemp -d "${TMPDIR:-/tmp}/aienos-pi5-dory2-m2-build.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT INT TERM

INSP=""
if command -v omega-inspector >/dev/null 2>&1; then
  INSP="$(command -v omega-inspector)"
elif [ -x "$HOME/.local/bin/omega-inspector" ]; then
  INSP="$HOME/.local/bin/omega-inspector"
fi

inspect_unit() {
  label="$1"
  ufile="$2"
  if [ -n "$INSP" ]; then
    jout="$(timeout --kill-after=10s 60s "$INSP" scan --strict --json "$ufile")"
    case "$jout" in
      *'"verdict":"CLEAN"'*) ;;
      *)
        echo "FAIL: omega-inspector --strict failed on $label: $jout" >&2
        exit 1
        ;;
    esac
  fi
}

install_atomic() {
  staged="$1"
  dest="$2"
  perm="$3"
  if [ -L "$dest" ] || [ -d "$dest" ]; then
    echo "FAIL: refusing to overwrite symlink or directory at $dest" >&2
    exit 2
  fi
  dest_tmp="$OUT_DIR/.$(basename -- "$dest").tmp.$$"
  cp "$staged" "$dest_tmp"
  chmod "$perm" "$dest_tmp"
  mv -f "$dest_tmp" "$dest"
}

check_dit_host() {
  bin="$1"
  label="$2"
  if command -v objdump >/dev/null 2>&1; then
    dit_n="$(objdump -d "$bin" 2>/dev/null | grep -i -E '\bdit\b' | wc -l | tr -d ' ' || true)"
    if [ "$dit_n" != "0" ]; then
      echo "FAIL: DIT instruction violation in $label: $dit_n" >&2
      exit 3
    fi
    echo "0"
  else
    echo "skipped"
  fi
}

build_pe_patcher() {
  unit="$SRC/pi5_pe_gicv2.om"
  staged="$TMP/pi5_pe_gicv2"
  inspect_unit "pi5_pe_gicv2" "$unit"
  timeout --kill-after=10s 60s "$OMC" < "$unit" > "$staged"
  if [ ! -s "$staged" ]; then
    echo "FAIL: compiler produced empty binary for pi5_pe_gicv2" >&2
    exit 1
  fi
  chmod +x "$staged"
  dit_s="$(check_dit_host "$staged" "pi5_pe_gicv2")"
  if [ "$MODE" = "all" ] || [ "$MODE" = "tools" ]; then
    install_atomic "$staged" "$OUT_DIR/pi5_pe_gicv2" 0755
    bytes="$(wc -c < "$OUT_DIR/pi5_pe_gicv2" | tr -d ' ')"
    sha="$(sha256sum "$OUT_DIR/pi5_pe_gicv2" | awk '{print $1}')"
    echo "BUILT $OUT_DIR/pi5_pe_gicv2 bytes=$bytes dit=$dit_s sha256=$sha"
  fi
}

build_mk_test_cap() {
  raw="$TMP/mk_cap_raw.om"
  unit="$TMP/mk_cap_unit.om"
  staged="$TMP/m2_mk_test_cap"
  {
    cat "$SRC/common_decls.om"
    cat "$SRC/sha256_decls.om"
    cat "$SRC/m2_mk_test_cap.om"
    cat "$SRC/common_math.om"
    cat "$SRC/sha256_bare.om"
  } > "$raw"
  {
    printf 'om2\n'
    awk '/^(const|text|global) / { d = d $0 "\n"; next } { b = b $0 "\n" } END { printf "%s\n%s", d, b }' "$raw"
  } > "$unit"
  inspect_unit "m2_mk_test_cap" "$unit"
  timeout --kill-after=10s 60s "$OMC" < "$unit" > "$staged"
  if [ ! -s "$staged" ]; then
    echo "FAIL: compiler produced empty binary for m2_mk_test_cap" >&2
    exit 1
  fi
  chmod +x "$staged"
  dit_s="$(check_dit_host "$staged" "m2_mk_test_cap")"
  install_atomic "$staged" "$OUT_DIR/m2_mk_test_cap" 0755
  bytes="$(wc -c < "$OUT_DIR/m2_mk_test_cap" | tr -d ' ')"
  sha="$(sha256sum "$OUT_DIR/m2_mk_test_cap" | awk '{print $1}')"
  echo "BUILT $OUT_DIR/m2_mk_test_cap bytes=$bytes dit=$dit_s sha256=$sha"
}

build_efi() {
  plat="$1"
  out_name="$2"
  plat_file="$SRC/plat_${plat}.om"
  raw_om="$TMP/m2_${plat}_raw.om"
  unit="$TMP/m2_${plat}_unit.om"
  raw_efi="$TMP/m2_${plat}_raw.efi"
  patched_efi="$TMP/$out_name"

  # Adapt ACPI MADT parser for GICv2 GICC PA (offset +32 -> acpi_info[16])
  sed 's/^global acpi_info ulong 16$/global acpi_info ulong 20/; /^put acpi_cpu_mpidr nc mpidr$/i if eq get acpi_info 16 0\ngcc = fwld add e 32 8\nif ne gcc 0\nput acpi_info 16 gcc\nend\nend' \
    "$SRC/orig_acpi.om" > "$TMP/acpi_gicv2.om"

  # Adapt MMU base unit for 512 PT frames and Pi 5 / QEMU carveout helper
  sed 's/^const MMU_MAX_PT_FRAMES ulong 256$/const MMU_MAX_PT_FRAMES ulong 512/; s/^global mmu_pt_frames ulong 256$/global mmu_pt_frames ulong 512/' \
    "$SRC/orig_mmu.om" \
    | awk '/^fn mmu_carve_nc_pool /{skip=1} /^note Enter EL1h /{skip=0} !skip{print}' \
    > "$TMP/mmu_base.om"

  {
    printf 'target a64efi\nom2\n'
    cat "$plat_file"
    cat "$SRC/common_decls.om" "$SRC/sha256_decls.om"
    cat "$SRC/orig_efirt.om"
    cat "$SRC/orig_fwops.om"
    cat "$SRC/orig_uart.om"
    cat "$SRC/orig_frames.om"
    cat "$TMP/acpi_gicv2.om"
    cat "$TMP/mmu_base.om"
    cat "$SRC/orig_hailo_parse.om"
    cat "$SRC/orig_hailo_pci.om"
    cat "$SRC/common_math.om"
    cat "$SRC/sha256_bare.om"
    cat "$SRC/pi5_wdt.om"
    cat "$SRC/pi5_fb.om"
    cat "$SRC/pi5_omd2_loader.om"
    cat "$SRC/pi5_acpi_gicv2.om"
    cat "$SRC/pi5_mmu.om"
    cat "$SRC/pi5_smp_gemv.om"
    cat "$SRC/pi5_m2_main.om"
  } > "$raw_om"

  # Hoist const/text/global declarations above first fn while preserving target/om2 header
  {
    printf 'target a64efi\nom2\n'
    tail -n +3 "$raw_om" | awk '/^(const|text|global) / { d = d $0 "\n"; next } { b = b $0 "\n" } END { printf "%s\n%s", d, b }'
  } > "$unit"

  inspect_unit "m2_${plat}" "$unit"
  timeout --kill-after=10s 120s "$OMC" < "$unit" > "$raw_efi"
  if [ ! -s "$raw_efi" ]; then
    echo "FAIL: compiler produced empty raw EFI for $plat" >&2
    exit 1
  fi
  timeout --kill-after=10s 60s "$TMP/pi5_pe_gicv2" "$raw_efi" "$patched_efi" >/dev/null
  if [ ! -s "$patched_efi" ]; then
    echo "FAIL: pi5_pe_gicv2 produced empty EFI for $plat" >&2
    exit 1
  fi

  dit_s="skipped"
  icc_s="skipped"
  ich_s="skipped"
  svc_s="skipped"
  if command -v objdump >/dev/null 2>&1; then
    dis="$TMP/m2_${plat}.dis"
    objdump -d "$patched_efi" > "$dis" 2>/dev/null || true
    dit_n="$(grep -i -E '\bdit\b' "$dis" | wc -l | tr -d ' ' || true)"
    icc_n="$(grep -i -E 'icc_' "$dis" | wc -l | tr -d ' ' || true)"
    ich_n="$(grep -i -E 'ich_' "$dis" | wc -l | tr -d ' ' || true)"
    svc_n="$(grep -i -E 'svc[[:space:]]+#0' "$dis" | wc -l | tr -d ' ' || true)"
    if [ "$dit_n" != "0" ] || [ "$icc_n" != "0" ] || [ "$ich_n" != "0" ] || [ "$svc_n" != "0" ]; then
      echo "FAIL: ISA violation in $out_name (dit=$dit_n icc=$icc_n ich=$ich_n svc0=$svc_n)" >&2
      exit 3
    fi
    dit_s="0"
    icc_s="0"
    ich_s="0"
    svc_s="0"
  fi

  install_atomic "$patched_efi" "$OUT_DIR/$out_name" 0644
  bytes="$(wc -c < "$OUT_DIR/$out_name" | tr -d ' ')"
  sha="$(sha256sum "$OUT_DIR/$out_name" | awk '{print $1}')"
  echo "BUILT $OUT_DIR/$out_name bytes=$bytes dit=$dit_s icc=$icc_s ich=$ich_s svc0=$svc_s sha256=$sha"
}

build_pe_patcher
if [ "$MODE" = "all" ] || [ "$MODE" = "tools" ]; then
  build_mk_test_cap
fi
if [ "$MODE" = "all" ] || [ "$MODE" = "pi5" ]; then
  build_efi pi5 BOOTAA64.EFI
fi
if [ "$MODE" = "all" ] || [ "$MODE" = "qemu" ]; then
  build_efi qemu BOOTAA64-QEMU.EFI
fi
