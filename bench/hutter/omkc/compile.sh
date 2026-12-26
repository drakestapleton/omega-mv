#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -eu
for name do
./omc <"$name.om" >"$name"
chmod +x "$name"
done
