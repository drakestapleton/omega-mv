# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Native Evidentia. Supply distinct executables, the checked-out specification
# directory and a fresh OUT. The signed release of each tool is an external input.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
OUT ?= build
EVROOT ?= ../../../omega-evidentia
EVSPEC := $(EVROOT)/specs/native
ROOT := 9308cc69c57db41112f906485e5a078ac263b6681e77fe626438478f0c2a2734
SHA := shasum -a 256
.PHONY: check
check:
	@test -x "$(STORE)" && test -x "$(KERNEL)" && test "$(STORE)" != "$(KERNEL)"
	@mkdir -p "$(OUT)"
	@d=$$(mktemp -d "$(OUT)/margins.XXXXXXXX"); echo "$$d"; \
	$(SHA) "$(STORE)" "$(KERNEL)" >"$$d/executables"; cat "$$d/executables"; \
	$(SHA) -c specs/Margins.inputs; \
	(cd "$(EVSPEC)" && $(SHA) -c -) <specs/Margins.bases; \
	"$(STORE)" author "$(EVSPEC)/induction.evp" "$$d/types" >"$$d/types.log"; \
	"$(STORE)" author "$(EVSPEC)/arithmetic.evp" "$$d/arithmetic" "$$d/types" >"$$d/arithmetic.log"; \
	"$(STORE)" author specs/Margins.evp "$$d/Margins.omev2" "$$d/arithmetic" >"$$d/author.log"; \
	(cd "$$d" && $(SHA) -c -) <specs/Margins.bytes; \
	"$(KERNEL)" --verify-v2 "$$d/Margins.omev2" --no-axioms --require-root "$(ROOT)" |tee "$$d/replay.log"; \
	grep -F 'OMEV02_KERNEL_V2_PASS' "$$d/replay.log" |grep -F 'axiom_mask=0' >/dev/null; \
	sed 's/(Eq@1 Nat x (Count.plus (Count.plus b up) (Nat.succ z)))/(Eq@1 Nat x (Count.plus (Count.plus b up) z))/' specs/Margins.evp >"$$d/false.evp"; \
	if cmp -s specs/Margins.evp "$$d/false.evp";then exit 1;fi; \
	"$(STORE)" author "$$d/false.evp" "$$d/false.omev2" "$$d/arithmetic" >"$$d/false.log"; \
	rc=0; "$(KERNEL)" --verify-v2 "$$d/false.omev2" --no-axioms >"$$d/refuted.log" 2>&1 ||rc=$$?; echo "changed statement $$rc"; test $$rc = 76; \
	head -c 449 "$$d/Margins.omev2" >"$$d/short"; \
	rc=0; "$(KERNEL)" --verify-v2 "$$d/short" --no-axioms >"$$d/truncated.log" 2>&1 ||rc=$$?; echo "short certificate $$rc"; test $$rc = 74; \
	rc=0; "$(KERNEL)" --verify-v2 "$$d/Margins.omev2" --no-axioms --require-root 0000000000000000000000000000000000000000000000000000000000000000 >"$$d/root.log" 2>&1 ||rc=$$?; echo "wrong root $$rc"; test $$rc = 74; \
	$(SHA) -c "$$d/executables"; echo 'Q36 Evidentia controls PASS'
