# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build from the ordered fragments in <output>.parts. Preserve the relative
# order of declarations, functions and NG annotations within each section.
# Inspect the exact unit the compiler will see, including any external units.
INSPECTOR ?= omega-inspector
define flow_assemble
	@set -eu; src="$(1).parts"; tmp="$(1).tmp"; \
	  test "$$(head -1 "$$src")" = om2; \
	  { sed -En '1p; /^(const|global|text) /p' "$$src"; \
	    sed -E '1d; /^(const|global|text) /d' "$$src"; } > "$$tmp"; \
	  "$(INSPECTOR)" scan "$$tmp" --strict --json > "$(1).inspect" || \
	    { cat "$(1).inspect" >&2; exit 1; }; \
	  mv "$$tmp" "$(1)"
endef
