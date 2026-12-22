# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# tools/omega_emit (aien-spark/omega#445, one-layer stage 2): legacy OSC binary IR tools
# (omega_emit.c, x445.c, typediff.c) depended on removed src/compiler/ (bb7f2dd68) and are retired.
# The v1 op-list emitter is pure OM-2. The retired OSC compiler and lift tests stay separate.
ifndef OMEGA_EMIT_MK
OMEGA_EMIT_MK := 1
.PHONY: omega-emit test-omega-emit-seeded test-omega-emit test-exp445
OME_DIR = $(OUT_DIR)/omega_emit

$(OME_DIR)/fake445: tools/exp445/fake445.om seed/out/omc
	@mkdir -p $(OME_DIR)
	seed/out/omc < tools/exp445/fake445.om > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

$(OME_DIR)/examples_expected: tools/exp445/examples_expected.om seed/out/omc
	@mkdir -p $(OME_DIR)
	seed/out/omc < tools/exp445/examples_expected.om > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

OME_EMIT_SRC = src/checker2/c2_om2_hdr.om seed/json/json.om src/checker2/c2_ir.om \
               src/checker2/c2_check.om tools/omega_emit/omega_emit.om
omega-emit: $(OME_DIR)/omega_emit

$(OME_DIR)/omega_emit: $(OME_EMIT_SRC) seed/out/omc
	@mkdir -p $(OME_DIR)
	cat $(OME_EMIT_SRC) > $@.om.$$$$ && seed/out/omc < $@.om.$$$$ > $@.tmp.$$$$ && rm $@.om.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

test-omega-emit-seeded: $(OME_DIR)/omega_emit
	@set -e; d=$$(mktemp -d $(OME_DIR)/controls.XXXXXXXX); \
	cat seed/build/common.om tools/omega_emit/test_emit.om > "$$d/check.om"; \
	seed/out/omc < "$$d/check.om" > "$$d/check"; chmod +x "$$d/check"; \
	"$$d/check" "$<" "$$d"

test-omega-emit test-exp445:
	@echo "MISSING_IMPLEMENTATION: $@ requires removed legacy src/compiler/ (osc_ir.h / oscc, removed in bb7f2dd68); legacy C tools retired" >&2
	@exit 3
endif
