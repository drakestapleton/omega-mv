# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# ---------------------------------------------------------------------------
# COMPOSITION-2 host ABI facade in pure seeded OM-2 (src/runtime/rxc_host_abi.om,
# src/runtime/rx_compose.om, tests/runtime/rxc_host_abi_test.om,
# tests/runtime/rxc_host_abi_unit.om). Standalone Pure Omega, zero external authority archive.
# ---------------------------------------------------------------------------
ifndef RX_COMPOSE_LIB_MK_LOADED
RX_COMPOSE_LIB_MK_LOADED := 1

.PHONY: rx-compose-lib test-rxc-host-abi

RXC_HOST_ABI_OMC ?= seed/out/omc
RXC_HOST_ABI_TEST = $(OUT_DIR)/rxc_host_abi_test_om

rx-compose-lib: $(RXC_HOST_ABI_TEST) test-rxc-host-abi-unit-om
	@echo "rx-compose-lib: pure seeded OM-2 composition host ABI verified"

test-rxc-host-abi: $(RXC_HOST_ABI_TEST) test-rxc-host-abi-unit-om
	./$(RXC_HOST_ABI_TEST)

endif
