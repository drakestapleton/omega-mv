# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Omega Visor V1 (lead-owned). The `omega` binary and every Visor lane and test
# are 100% pure seeded OM-2 and PHYSICS-FREE: compiled directly from $(OMEGA_OM_SRCS)
# by seed/out/omc (zero Visor C remains).
OMEGA_BIN = $(OUT_DIR)/omega
# Seeded compiler for the pure OM-2 Visor lane tests.
VISOR_OMC ?= seed/out/omc
# Pure OM-2 units shared with the C bridge (om/units.sh); their `export fn` is a plain fn here.
VISOR_OM_UNITS = om/aarch64/aarch64_om2.om om/visor/verify_om2.om om/visor/validate_om2.om
# The language lane lowers fn definitions through visor_program.om, so it follows it.
OMEGA_OM_SRCS = src/visor/visor.om $(VISOR_OM_UNITS) src/visor/visor_program.om \
	src/language/omega_lex.om src/language/omega_parse.om src/language/omega_lower.om \
	src/visor/visor_semantic.om src/visor/visor_machine.om \
	src/visor/visor_realization.om \
	src/visor/visor_verify.om src/visor/visor_evidence.om src/visor/visor_world.om \
	src/visor/visor_effect_request.om src/visor/visor_parse_command.om src/visor/visor_console_hooks.om \
	tools/omega_ops.om tools/omega_wire.om src/visor/visor_console.om tools/omega.om

$(OUT_DIR)/tests-visor $(OUT_DIR)/tests-language:
	mkdir -p $@

$(OMEGA_BIN): $(OMEGA_OM_SRCS) seed/out/omc | $(OUT_DIR)
	(printf 'om2\n'; sed -e '/^om2$$/d' -e 's/^export fn /fn /' $(OMEGA_OM_SRCS)) | seed/out/omc > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

.PHONY: omega
omega: $(OMEGA_BIN)
	cp $(OMEGA_BIN) ./omega

$(OUT_DIR)/tests-language/%: tests/language/%.om seed/out/omc | $(OUT_DIR)/tests-language
	seed/out/omc < $< > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

# ---- aggregate Visor gates (lead-owned) --------------------------------------
# Physics-free lane tests (no PHYSICS_DIR needed):
.PHONY: test-visor-core visor-physics-free-check test-visor
test-visor-core: test-visor-semantic test-language test-visor-verify test-visor-evidence \
	test-visor-machine test-visor-realization test-visor-console visor-authority-check

# Proves the omega binary builds without any physics checkout at all.
visor-physics-free-check:
	rm -rf $(OUT_DIR)/pf-check
	$(MAKE) OUT_DIR=$(OUT_DIR)/pf-check PHYSICS_DIR=/nonexistent PHYSICS_LOCK_CHECK=0 $(OUT_DIR)/pf-check/omega
	@echo OMEGA_VISOR_PHYSICS_FREE_BUILD_PASS

# Full Visor suite: physics-free gates + the two runtime-linked hostile/world tests
# (those need PHYSICS_DIR for omega_evidence.c's nvrm.h and VISOR_AUTH_CAP_LIB).
test-visor: test-visor-core visor-physics-free-check test-visor-world test-visor-authority
