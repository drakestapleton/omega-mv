#!/bin/bash
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
set -eu
for name do
./omc <"$name.om" >"$name"
chmod +x "$name"
done
