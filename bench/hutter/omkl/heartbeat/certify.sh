#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# No certificate supplied by a proposer is trusted.
set -euo pipefail
export LC_ALL=C
bin=$(cd "$(dirname "$0")" && pwd)
lang=${1:?language}
dest=${2:?fresh proof directory}
mkdir "$dest"
cd "$dest"
"$bin/proof" graph "$lang" >language.egp3
"$bin/proof" check "$lang" <language.egp3
"$bin/egv" language.egp3 >egp.pass
grep -q '^NG-EGP3-CHECKER PASS ' egp.pass
"$bin/proof" wrong "$lang" >control.egp3
rc=0
"$bin/egv" control.egp3 >egp.reject 2>&1 || rc=$?
if test "$lang" = 1; then test "$rc" = 4; else test "$rc" = 9; fi
grep -qx "NG-EGP3-CHECKER FAIL code=$rc" egp.reject
{ cat "$bin/base.evp"
  "$bin/proof" evp "$lang"
} >language.evp
"$bin/store" author language.evp language.omev2 >author.pass
"$bin/kernel" --verify-v2 language.omev2 --no-axioms >kernel.pass
grep -q '^OMEV02_KERNEL_V2_PASS .*axiom_mask=0 declared_axioms=NONE' kernel.pass
{ cat "$bin/base.evp"
  "$bin/proof" broken "$lang"
} >control.evp
"$bin/store" author control.evp control.omev2 >author.control
rc=0
"$bin/kernel" --verify-v2 control.omev2 --no-axioms >kernel.reject 2>&1 || rc=$?
test "$rc" = 76
grep -q '^OMEV02_KERNEL_V2_REJECT rc=76' kernel.reject
sha256sum language.* control.* >proof.sha256
