#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Read-only verification of previously frozen outputs. No new selection.
set -euo pipefail
export LC_ALL=C
cd "${1:?completed trial directory}"
for file in binaries.sha256 sources.sha256 fitted.sha256 selected.sha256 \
    freeze.sha256 freeze.manifest sealed.sha256;do
  sha256sum -c --quiet "$file"
done
cmp frozen_active_rule_v1 frozen_random_rule_v1
cmp 5.model frozen_active_rule_v1
for name in active random; do
  read -r label choice votes orders queries comparisons rest < <(tail -1 "$name.selection")
  test "$label" = selection
  test "$choice" = 5
  test "$queries" = 5
  test "$comparisons" -le 100000
done
for id in b u g 5;do
  stem="sealed.$id"
  read -r tag n bits data dl packet total code basis decisions fp fn ops nodes checks probes dev <"$stem.score"
  test "$tag" = measured
  test "$n" = 10000000
  test "$bits" = "$((8*$(stat -c%s "$id.model")))"
  test "$data" = "$((dl-bits*1000000))"
  test "$packet" = "$(stat -c%s "$stem.packet")"
  test "$total" = "$((packet+bits/8))"
  test "$code" = "$(stat -c%s "$stem.ml")"
  test "$basis" = "$(stat -c%s "$id.b")"
  test "$decisions" = "$((8*(code-basis)))"
  test "$ops" -le 33554432
  test "$probes" -le 134217728
  test "$nodes" -le 8388607
  test "$decisions" -le 134217728
  # Both lengths include the same 128-bit packet header.
  residue=$((8*(packet-16)*1000000-(data-128000000)))
  test "$dev" = "${residue#-}"
  test "$dev" -le "$(((12+(decisions+8191)/8192)*1000000))"
  timeout 20 ./omkt decode "$id.model" <"$stem.packet" | cmp - "$stem.ml"
  timeout 20 ./omcheck audit sealed.ml "$id.model" <"$stem.ml" | cmp - "$stem.audit"
  timeout 20 ./omkl run <"$stem.ml" | cmp - sealed.raw
  tail -1 "$stem.audit" |cut -f2- |cmp - "$stem.terms"
  cut -f3-5,8-13 "$stem.score" |cmp - "$stem.terms"
  if test "$id" != 5;then
    gain=$((dl-$(cut -f5 sealed.5.score)))
    grep -qx "T_ideal_ub=$gain" "sealed.5.vs.$id.gain"
    grep -qx "T_specific_ub=$((gain/n))" "sealed.5.vs.$id.gain"
    test "$gain" -gt 0
    test "$total" -gt "$(cut -f7 sealed.5.score)"
  fi
  printf '%s\tmodel_B=%s\tpacket_B=%s\ttotal_B=%s\tabs_deviation_microbits=%s\n' \
    "$id" "$((bits/8))" "$packet" "$total" "$dev"
done
grep -qx 'T_ideal_ub=0' active.vs.random.gain
grep -qx 'T_ideal_ub=-80000000000000' memorizer.gain
grep -q '^T_ideal_ub=-' null.5.gain
test "$(stat -c%s sealed.b.z)" -lt "$(stat -c%s sealed.5.z)"
for i in b 5;do timeout 20 ./omkl unpack <"sealed.$i.z" |cmp - "sealed.$i.ml";done
echo "PASS integrity, gains, independent audit, exact decoding, budgets, controls and indexed regression"
