#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Import the unchanged OMK-L parser and the independent definition expander.
set -euo pipefail
set -C
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
omc=$(realpath "${OMC:-$HOME/.local/bin/omc}")
parser="$here/omcheck.om"
test "$(sha256sum "$parser"|cut -d' ' -f1)" = db10449942265171eca2c7454089221a1a410977fa9faee8b6dd0ba324739fa1
case "$(sha256sum "$omc"|cut -d' ' -f1)" in
  0ca853b6af366b294d3835640bac81b4251b15e42c6f174e9576cf262585a1d8|\
  1ab34108e7a96436cabbf530e3201349681534dafbeb2e8c68937d44e1221782) ;;
  *) exit 1 ;;
esac
cd "${OUT_DIR:-.}"
{
  if test "${TARGET:-native}" != native;then printf 'target %s\n' "$TARGET";fi
  sed '/^fn /,$d' "$parser"
  sed '1d;/^fn /,$d' "$here/view.om"
  sed -n '/^fn jRead /,/^fn jCompare /{ /^fn jCompare /!p; }' "$parser"
  sed -n '/^fn /,$p' "$here/view.om"
} >omview.build.om
timeout 20 "$omc" <omview.build.om >omview
chmod +x omview
timeout 10 omega-inspector scan omview.build.om --strict --json >omview.scan
sha256sum omview
