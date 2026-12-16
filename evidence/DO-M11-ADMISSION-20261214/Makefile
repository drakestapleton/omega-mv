# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.NOTPARALLEL:
.DELETE_ON_ERROR:
ROOT := $(abspath ../..)
EV ?= $(ROOT)/../omega-evidentia
OUT ?= $(ROOT)/build/do-m11-admission
M := $(ROOT)/gpu/m11/serve
D := $(ROOT)/tools/do-gpu
NV := $(ROOT)/gpu/nvidia/hopper
T := timeout -k 5 90
R := 6441b39faebf04e20d7ec36caa489621aa2566a4b9724d48041cb7a76363794f
OMC := $(ROOT)/seed/out/omc
.PHONY: verify inputs
verify:
	sha256sum -c SHA256SUMS.txt
	sha256sum -c MANIFEST.sha256
	test "$$(sha256sum results.tar.gz | cut -d' ' -f1)" = 31ef8a57220c0b10b2464e83fe5731dc932885aece6630ffe6e4082d3142d496
	test "$$(sha256sum trial.*.json | cut -d' ' -f1)" = "$$(echo trial.*.json | cut -d. -f2)"
	mkdir -m 700 -p "$(OUT)" "$(OUT)/returned"
	tar --no-same-owner -xzf results.tar.gz -C "$(OUT)/returned"
	grep -F 'slab_merkle_root=$(R)' "$(OUT)/returned/policy" | grep -F 'axiom_mask=0'
	grep -Fx 'OMEV02_KERNEL_V2_REJECT rc=76' "$(OUT)/returned/mutant"
	grep -Fx 'LAUNCH_NV_MOE_DRY=PASS kernels=20 bytes=123520' "$(OUT)/returned/dry"
	grep -Fx '2026-12-14T12:41:28Z' "$(OUT)/returned/start"
	grep -F 'H200' "$(OUT)/returned/device"
	grep -F "$$(sha256sum inputs.sha256 | cut -d' ' -f1)" "$(OUT)/returned/files"
	test ! -e "$(OUT)/returned/downloaded"; test ! -e "$(OUT)/returned/response.json"
	grep -F '"remote_rc": 124' trial.*.json; grep -F '"verdict": "FAIL"' trial.*.json
	$(MAKE) -C "$(M)" OUT="$(OUT)" EV="$(EV)" proof
	$(MAKE) -C "$(D)" OUT="$(OUT)" receipt
	$(T) "$(OUT)/receipt" verify --in receipt.omzk < MANIFEST.sha256
	sed 's/FAIL/PASS/' trial.*.json > "$(OUT)/wrong"
	sed "s/^$$(sha256sum trial.*.json | cut -d' ' -f1)/$$(sha256sum "$(OUT)/wrong" | cut -d' ' -f1)/" MANIFEST.sha256 > "$(OUT)/changed"
	rc=0; $(T) "$(OUT)/receipt" verify --in receipt.omzk < "$(OUT)/changed" || rc=$$?; test "$$rc" = 62
	@echo M11_FETCH_FAILURE_VERIFIED

inputs: verify
	$(MAKE) -C "$(M)" OUT="$(OUT)" build
	mkdir -m 700 -p "$(OUT)/rebuilt/bin"
	cp "$(OUT)"/proof/{Admission,Under}.omev2 "$(OUT)/rebuilt"
	cp "$(M)"/{model.curl,files.sha256,cases/c24.json} "$(OUT)/rebuilt"
	cp "$(OUT)/bin/serve" "$(OUT)/rebuilt/bin"
	{ printf 'target x86linux\n'; cat "$(EV)/src/evidentia_kernel_v2.om"; } | $(T) "$(OMC)" >"$(OUT)/rebuilt/kernel"
	{ printf 'target x86linux\n'; cat "$(D)/tests/xid.om"; } | $(T) "$(OMC)" >"$(OUT)/rebuilt/xid"
	{ printf 'target x86linux\n'; cat "$(ROOT)/gpu/moe/emit_plan_moe.om"; } | $(T) "$(OMC)" >"$(OUT)/rebuilt/bin/emit_plan_moe"
	{ printf 'target x86linux\nom2\n'; grep -hvE '^(om2|target x86linux)$$' $(NV)/{context,qmd,moe/sm90_moe_k1,moe/sm90_moe_k2,moe/sm90_moe_table,moe/launch_nv_moe}.om; } | $(T) "$(OMC)" >"$(OUT)/rebuilt/bin/launch_nv_moe"
	cd "$(OUT)/rebuilt"; sha256sum -c "$(CURDIR)/inputs.sha256"
	cp inputs.sha256 "$(OUT)/rebuilt/SHA256SUMS"
	cd "$(OUT)/rebuilt"; chmod 775 . kernel xid bin/*; chmod 700 bin; chmod 644 *.omev2 *.json *.sha256 *.curl; chmod 664 SHA256SUMS; \
	  tar --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 -czf ../bundle.tar.gz .
	test "$$(sha256sum "$(OUT)/bundle.tar.gz" |cut -d' ' -f1)" = b22b38c2570b1ba0822d29e6444b6d4873155ac274d6ad522afe4fdb2e8e2247
	@echo M11_BUNDLE_REBUILT
