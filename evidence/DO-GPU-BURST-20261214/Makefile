# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Offline reproduction. No provider account or GPU access.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.NOTPARALLEL:
.DELETE_ON_ERROR:
ROOT := $(abspath ../..)
OMC := $(ROOT)/seed/out/omc
EV ?= $(ROOT)/../omega-evidentia
STORE ?= $(HOME)/.local/bin/evidentia_store
KERNEL ?= $(HOME)/.local/bin/evidentia_kernel_v2
OUT ?= $(ROOT)/build/do-hopper-replay
T := timeout -k 3 60
NV := $(ROOT)/gpu/nvidia/hopper
D := $(ROOT)/tools/do-gpu
R := 7b31e62dfa34eadd79db4769632613f3113ea16bc36684706c2723b1a736c163

.PHONY: verify inputs
verify:
	sha256sum -c SHA256SUMS.txt
	sha256sum -c MANIFEST.sha256
	test "$$(sha256sum results.tar.gz | cut -d' ' -f1)" = 23291ebaefad2d9fccbd926c5f0b296808c7183aaf93235357009310c47842c4
	mkdir -m 700 -p "$(OUT)/replay/results"
	tar -xzf results.tar.gz --no-same-owner -C "$(OUT)/replay/results"
	cd "$(OUT)/replay"; sha256sum -c results/checksums
	test "$$(sha256sum qualification.*.json | cut -d' ' -f1)" = "$$(echo qualification.*.json | cut -d. -f2)"
	$(MAKE) -C "$(D)" OUT="$(OUT)" receipt
	$(T) "$(OUT)/receipt" verify --in receipt.omzk < MANIFEST.sha256
	{ cat MANIFEST.sha256; printf '!'; } > "$(OUT)/changed"
	rc=0; $(T) "$(OUT)/receipt" verify --in receipt.omzk < "$(OUT)/changed" || rc=$$?; test "$$rc" = 62
	$(T) "$(KERNEL)" --verify-v2 "$(D)/tests/budget.omev2" --no-axioms --require-root $(R)
	grep -Fx 'KTEST_SUMMARY=PASS passed=20/20' "$(OUT)/replay/results/kernels.txt"
	grep -Fx 'DMESG_BASE=880 XID_BEFORE=0 XID_AFTER=0 XID_DELTA=0' "$(OUT)/replay/results/telemetry.txt"
	@echo HOPPER_OFFLINE_VERIFY_PASS

inputs: verify
	mkdir -m 700 "$(OUT)/rebuilt"
	{ printf 'target x86linux\n'; cat "$(EV)/src/evidentia_kernel_v2.om"; } > "$(OUT)/kernel.om"
	{ printf 'target x86linux\nom2\n'; grep -hvE '^(om2|target x86linux)$$' $(NV)/{context,qmd,moe/sm90_moe_k1,moe/sm90_moe_k2,moe/sm90_moe_table,moe/launch_nv_moe}.om; } > "$(OUT)/hopper.om"
	{ printf 'target x86linux\n'; cat "$(D)/tests/xid.om"; } > "$(OUT)/xid.om"
	cd "$(OUT)"; for unit in hopper kernel xid; do $(T) "$(OMC)" < "$$unit.om" > "rebuilt/$$unit"; done
	$(T) "$(STORE)" author "$(EV)/specs/native/induction.evp" "$(OUT)/types"
	$(T) "$(STORE)" author "$(EV)/specs/native/arithmetic.evp" "$(OUT)/base" "$(OUT)/types"
	$(T) "$(STORE)" author "$(D)/Budget.evp" "$(OUT)/rebuilt/budget.omev2" "$(OUT)/base"
	sed 's/(Count.plus 9 51)/(Count.plus 9 50)/' "$(D)/Budget.evp" > "$(OUT)/under.evp"
	$(T) "$(STORE)" author "$(OUT)/under.evp" "$(OUT)/rebuilt/under.omev2" "$(OUT)/base"
	cd "$(OUT)/rebuilt"; sha256sum -c "$(CURDIR)/inputs.sha256"
	rc=0; $(T) "$(KERNEL)" --verify-v2 "$(OUT)/rebuilt/under.omev2" --no-axioms || rc=$$?; test "$$rc" = 76
	@echo HOPPER_BUNDLE_INPUTS_PASS
