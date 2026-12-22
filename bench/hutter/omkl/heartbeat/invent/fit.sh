#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -euo pipefail
set -C
export LC_ALL=C
dir=$(cd "$(dirname "$0")" && pwd)
bin=$(realpath "${1:?registered binaries}")
six=$(realpath "${2:?first six generations}")
root=$(realpath -m "${3:?new research directory}")
stage=${4:?1 or 2}
(cd "$dir";sha256sum --quiet -c fixed.sha256)
(cd "$bin";sha256sum --quiet -c fixed.sha256)
source "$dir/paired.sh"
if test "$stage" = 1; then
  mkdir "$root"
elif test "$stage" = 2; then
  (cd "$root/fit1";sha256sum --quiet -c fit.sha256)
else
  exit 2
fi
mkdir "$root/fit$stage"
cd "$root/fit$stage"
hash "$dir/fixed.sha256" >proposer
hash "$bin/fixed.sha256" >referee
if test "$stage" = 1; then
  { echo 6; bash "$dir/history.sh" "$six"; } >training
  printf '0 0 0 0 12\n' >m0.params
else
  for s in 7 8 9 10 11 12 13; do
    (cd "$root/run$s/1";sha256sum --quiet -c final.sha256)
  done
  { echo 13
    tail -n+2 ../fit1/training
    for s in 7 8 9 10 11 12 13; do cat "$root/run$s/1/feedback"; done
  } >training
  cp ../fit1/*.params .
fi
timeout 10 /usr/bin/time -f '%e %U %S %M' -o control.time "$dir/invent" control <training >control.fit
timeout 10 /usr/bin/time -f '%e %U %S %M' -o learn.time "$dir/invent" learn <training >learn.fit
head -1 control.fit >"c$stage.params"
head -1 learn.fit >"m$stage.params"
for file in *.params; do
  p=${file%.params}
  "$dir/invent" source <"$file" >"$p.omkl"
  "$bin/omkl" build <"$p.omkl" >"$p.ml"
  "$bin/omkl" run <"$p.ml" >"$p.vm"
  tr '\t' ' ' <"$file" | cmp - "$p.vm"
  "$dir/invent" replay "$p.vm" <training >"$p.replay"
done
(cd "$dir";sha256sum --quiet -c fixed.sha256)
manifest fit.sha256
chmod -R a-w "$root/fit$stage"
cat learn.fit control.fit
sha256sum fit.sha256
