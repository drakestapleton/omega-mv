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
test "$(sha256sum "$parser"|cut -d' ' -f1)" = 48afdb3a0125ececd01233f5a238c0211f4a0d5b88065faae15be6d3bbc7202f
case "$(sha256sum "$omc"|cut -d' ' -f1)" in
  7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7|\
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
