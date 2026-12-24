# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# HD-13: cooperative quiet-flag guard (pure shell check, standalone Lean 4 core).
# Note: active DGX Spark GPU arbitration uses ~/handoffs/BOARD.md CLAIM/RELEASE.
QUIETLOCK_BOOT_GOALS := quietlock quietlock-check

QUIETLOCK_NEED_CHECK :=
ifeq ($(strip $(MAKECMDGOALS)),)
QUIETLOCK_NEED_CHECK := 1
endif
ifneq ($(strip $(filter-out $(QUIETLOCK_BOOT_GOALS),$(MAKECMDGOALS))),)
QUIETLOCK_NEED_CHECK := 1
endif

ifeq ($(QUIETLOCK_NEED_CHECK),1)
QUIETLOCK_STATUS := $(shell flag="$${QUIETLOCK_DIR:-$$HOME/workspace}/.spark-quiet"; \
	if [ -e "$$flag" ] && [ -z "$${QUIETLOCK_HOLD:-}" ]; then \
		echo "quietlock: QUIETLOCK_REFUSED active quiet flag $$flag (holder: $$(head -n 1 "$$flag" 2>/dev/null || echo unknown))" >&2; echo 75; \
	else echo 0; fi)
ifneq ($(QUIETLOCK_STATUS),0)
$(error QUIETLOCK_REFUSED this make run (status $(QUIETLOCK_STATUS)); wait for the quiet flag to clear or set QUIETLOCK_HOLD)
endif
endif

.PHONY: quietlock quietlock-check
quietlock:
	@echo "quietlock: pure-shell guard active (legacy C quietlock.c retired)"

quietlock-check:
	@echo "quietlock: clear for this make run"
