# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/intel/hw_qual/Makefile: Build & run pure seeded OM-2 Intel Hardware Qualification Package.

ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))../../..)
BUILD_DIR := $(ROOT)/build/intel_hw_qual
BIN := $(BUILD_DIR)/qual_runner

UNAME_S := $(shell uname -s)
UNAME_M := $(shell uname -m)

COMMON_SRCS := \
	$(ROOT)/gpu/tile/sha256_dyn.om \
	$(ROOT)/gpu/tsnc/tsnc_codec.om \
	$(ROOT)/gpu/tsnc/tsnc_bc1.om \
	$(ROOT)/gpu/tsnc/tsnc_mlp.om \
	$(ROOT)/gpu/intel/hw_qual/qual_core.om

ifeq ($(UNAME_S),Darwin)
  OMC ?= $(HOME)/.local/bin/omc
  HDR := printf 'target a64macos\nom2\n'
  PLAT_SRC := $(ROOT)/gpu/intel/hw_qual/qual_macos.om
  POST_LINK := codesign -s - -f $(BIN) >/dev/null 2>&1 || true
else
  OMC ?= $(ROOT)/seed/out/omc
  ifeq ($(UNAME_M),x86_64)
    HDR := printf 'target x86linux\nom2\n'
  else
    HDR := cat $(ROOT)/si/directives/om2.om
  endif
  PLAT_SRC := $(ROOT)/gpu/intel/hw_qual/qual_linux.om
  POST_LINK := true
endif

RUNNER_SRC := $(ROOT)/gpu/intel/hw_qual/qual_runner.om
ALL_SRCS := $(COMMON_SRCS) $(PLAT_SRC) $(RUNNER_SRC)

.PHONY: all build dry-run live test-tamper test clean

all: build

$(BIN): $(ALL_SRCS)
	@mkdir -p $(BUILD_DIR)
	@({ $(HDR); cat $(ALL_SRCS); } | $(OMC) > $(BIN).tmp 2> $(BUILD_DIR)/omc.err) || (cat $(BUILD_DIR)/omc.err >&2; rm -f $(BIN).tmp; exit 1)
	@chmod +x $(BIN).tmp
	@mv -f $(BIN).tmp $(BIN)
	@$(POST_LINK)

build: $(BIN)

dry-run: $(BIN)
	@cd $(ROOT) && $(BIN) --dry-run

live: $(BIN)
	@cd $(ROOT) && $(BIN) --live

test-tamper: $(BIN)
	@cd $(ROOT) && rc=0; $(BIN) --verify-tamper || rc=$$?; [ "$$rc" -eq 61 ] || (echo "FAIL: expected rc=61, got $$rc" >&2; exit 1)

test: $(BIN) dry-run test-tamper
	@cd $(ROOT) && rc=0; $(BIN) --live || rc=$$?; if [ "$$rc" -ne 0 ] && [ "$$rc" -ne 79 ]; then echo "FAIL: unexpected --live rc=$$rc" >&2; exit 1; fi
	@echo "HW_QUAL_MAKE_TEST PASS"

clean:
	@rm -rf $(BUILD_DIR)
