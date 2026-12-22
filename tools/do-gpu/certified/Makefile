# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build and tests only. No invocation here dispatches a paid command.
SHELL := /bin/bash
.SHELLFLAGS := -euo pipefail -c
.NOTPARALLEL:
.DELETE_ON_ERROR:
ROOT := $(abspath ../../..)
EV ?= $(ROOT)/../omega-evidentia
OMC := $(ROOT)/seed/out/omc
MAC ?= $(HOME)/.local/bin/omc
INSPECTOR ?= $(HOME)/.local/bin/omega-inspector
ZINGA ?= $(HOME)/workspace/bazinga/bin/zinga
LEAN ?= $(HOME)/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean
OUT ?= $(ROOT)/build/certified
D := $(abspath $(OUT))
O := $(CURDIR)/observed
CAT := $(abspath ../tests/catalog.json)
RECEIPT_ROOT := 675e5232e49a4eff2d118c77a619abfdd4d14c0dbe91a40f168c467b64113fd3
BASE_ROOT := 7b31e62dfa34eadd79db4769632613f3113ea16bc36684706c2723b1a736c163
B := $(ROOT)/build/omega-do-gpu.unit.om
DECL := ^(global|const|text)[ ]
PREVIEW := $(ROOT)/seed/json/json.om ../rates.om ../broker.om witness.om print.om
T := timeout -k 5s 90s
PL := h200 140 447 60 300 1636 1696
OPTS := --image fixture --ssh-key fixture --bundle fixture --remote-cmd fixture --out probe
pin = printf '%s  %s\n' '$(1)' '$(2)' | shasum -a 256 --quiet -c -
.DEFAULT_GOAL := verify
.PHONY: preview mac theory assemble build proof plans concurrency offline seal verify

preview:
	mkdir -p -m 700 "$(D)"
	$(call pin,1ad19eb747eef4d460b9197068b60cf53616717f5fbcb7461b8da14dec65d6c6,$(CAT))
	{ echo om2; grep -hE '$(DECL)' $(PREVIEW); grep -hvE '$(DECL)' $(PREVIEW); } > "$(D)/pcprint.om"
	$(call pin,4a66d150da0453c67115ade1b191c0a3c8b849a781fff67f9f4e978de0e592c7,$(D)/pcprint.om)
	"$(INSPECTOR)" scan --strict "$(D)/pcprint.om"

mac: preview theory
	$(call pin,31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72,$(MAC))
	{ printf 'target a64macos\n'; cat "$(D)/pcprint.om"; } | "$(MAC)" > "$(D)/pcprint"
	chmod +x "$(D)/pcprint"; codesign -s - -f "$(D)/pcprint"
	cd "$(D)"; ./pcprint quote $(PL) < "$(CAT)" | cmp - "$(O)/Admission.evp"
	cd "$(D)"; rc=0; ./pcprint quote h200 140 447 60 300 1679 1696 < "$(CAT)" > refused || rc=$$?; \
	  test "$$rc" = 66; test ! -s refused
	@echo CERTIFIED_MAC_PASS

# Permit.lean dependency transcript and controls are checked below.
# lean_version: 4.36.0
# sorry_count: 0
# native_decide_count: 0
# axioms: [propext, Classical.choice, Quot.sound]
# broken_model_controls: 4/4 refuted (REFUTED_AS_EXPECTED)
theory:
	mkdir -p -m 700 "$(D)"
	"$(LEAN)" -j1 -DwarningAsError=true Permit.lean > "$(D)/axioms.txt"; cmp "$(D)/axioms.txt" observed/axioms.txt
	cp Broken.lean.in "$(D)/Broken.lean"; rc=0; "$(LEAN)" -j1 "$(D)/Broken.lean" > "$(D)/broken.txt" || rc=$$?; \
	  test "$$rc" = 1; test "$$(grep -c 'Tactic .*decide.* proved' "$(D)/broken.txt")" = 4

assemble: preview
	$(call pin,6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173,$(OMC))
	$(T) sh ../build.sh
	$(call pin,9084bb57ac673405eefa18f245f66b84ae5335f739c38f372650e8d2bf4eb200,$(B))
	sed '/^fn main /,$$d;s/^fn do_afford_locked /fn pc_original /' "$(B)" > "$(D)/unit"
	sed 's/^fn do_init_paths_and_tok /fn pc_unused_init /;s/^fn do_trust_load /fn pc_unused_trust /;s/^fn do_api_create /fn pc_unused_create /' "$(D)/unit" > "$(D)/test-unit"
	for name in certified pc-race pc-fixture; do \
	  unit="$(D)/unit"; end=entry.om; \
	  if test "$$name" = pc-race; then end=race.om; fi; \
	  if test "$$name" = pc-fixture; then unit="$(D)/test-unit"; end=fixture.om; fi; \
	  { echo om2; grep -hE '$(DECL)' "$$unit" witness.om check.om "$$end"; \
	    grep -hvE '^(om2$$|(global|const|text) )' "$$unit" witness.om check.om "$$end"; } > "$(D)/$$name.om"; \
	  { echo om2; grep -hE '$(DECL)' witness.om check.om "$$end"; \
	    grep -hvE '$(DECL)' witness.om check.om "$$end"; } > "$(D)/$$name.parts"; \
	  $(T) "$(INSPECTOR)" scan --strict "$(D)/$$name.parts"; done
	$(call pin,8abd46eaa31ea578def96aadae7dbaba329223ea56843ec5f147ee34a5582b97,$(D)/certified.om)
	$(call pin,56cbc482cc5fd84b2f8c0f781cb0edf940cc84a3e482c7c41a0a88486ed32a66,$(D)/pc-fixture.om)
	$(call pin,990769429a486803cd790b7e0fe99a26273d85c7b748fecc5f3bb4164638d828,$(D)/pc-race.om)

build: assemble
	$(call pin,2d71c338e7a01d9997db45cde7ae25fdda7a1f83624aa44e7639f607627a22ec,$(EV)/src/evidentia_store.om)
	$(call pin,1e4232ee095a7fab0950d6afe6a8e850954833bbfa0dfc7af5616b0ffde9fb1f,$(EV)/src/evidentia_kernel_v2.om)
	cp ../tests/budget.omev2 "$(D)/"
	cd "$(D)"; for n in evidentia_store evidentia_kernel_v2; do $(T) "$(OMC)" < "$(EV)/src/$$n.om" > "$$n"; chmod 700 "$$n"; done
	cd "$(D)"; for n in pcprint certified pc-fixture pc-race; do \
	  $(T) "$(INSPECTOR)" scan --strict "$$n.om"; \
	  $(T) "$(OMC)" < "$$n.om" > "$$n"; chmod 700 "$$n"; done
	cd "$(D)"; $(T) "$(OMC)" < certified.om > second; cmp certified second
	$(T) sh "$(ROOT)/om/tls/build.sh" -p "$(OMC)" "$(D)/certified"
	$(T) sh "$(ROOT)/om/tls/build.sh" -p "$(OMC)" "$(D)/second"
	cd "$(D)"; cmp certified second; sha256sum -c "$(O)/build.sha256"
	@echo CERTIFIED_BUILD_PASS

proof: build theory
	$(MAKE) -C .. proof OUT="$(D)/base" OMC="$(OMC)" EV="$(EV)" STORE="$(D)/evidentia_store" KERNEL="$(D)/evidentia_kernel_v2" LEAN="$(LEAN)" ZINGA="$(ZINGA)"
	cd "$(D)"; $(T) ./certified plan $(PL) sample < "$(CAT)" > preview.log; \
	  $(T) ./pcprint quote $(PL) < "$(CAT)" | cmp - sample.permit/Admission.evp; \
	  cmp sample.permit/Admission.evp "$(O)/Admission.evp"; \
	  cmp sample.permit/Admission.omev2 "$(O)/Admission.omev2"; \
	  grep -Fx 'ADMISSION_ARITHMETIC root=$(RECEIPT_ROOT)' preview.log; \
	  test "$$(wc -l < sample.permit/Admission.evp)" = 84; \
	  $(T) ./evidentia_kernel_v2 --verify-v2 sample.permit/Admission.omev2 --no-axioms --require-root $(RECEIPT_ROOT); \
	  $(T) "$(ZINGA)" verify-proofs "$(D)/evidentia_kernel_v2" sample.permit/Admission.omev2 $(RECEIPT_ROOT)
	cd "$(D)"; sed '1s/Count.plus 0 1/Count.plus 0 2/' sample.permit/Admission.evp > capacity.evp; \
	  sed '/Permit.reservec0/s/Count.plus 6 3/Count.plus 6 2/' sample.permit/Admission.evp > amount.evp; \
	  sed '/Permit.costc0/s/Count.times 7 0/Count.times 7 1/' sample.permit/Admission.evp > product.evp; \
	  for n in capacity amount product; do \
	    $(T) ./evidentia_store author "$$n.evp" "$$n.bad" budget.omev2; \
	    rc=0; $(T) ./evidentia_kernel_v2 --verify-v2 "$$n.bad" --no-axioms || rc=$$?; test "$$rc" = 76; done; \
	  rc=0; $(T) ./evidentia_kernel_v2 --verify-v2 sample.permit/Admission.omev2 --no-axioms --require-root $(BASE_ROOT) || rc=$$?; test "$$rc" = 74

plans: proof
	sed 's/"price_hourly":2.59/"price_hourly":2.59,"regions":["atl1"]/' "$(CAT)" > "$(D)/cheaper"
	cd "$(D)"; $(T) ./certified quote portable 140 450 60 300 < "$(CAT)" | cmp - "$(CURDIR)/../tests/expect.tsv"; \
	  $(T) ./certified plan portable 140 450 60 300 5 50 amd < "$(CAT)" | grep -F 'gpu-mi325x1-256gb'; \
	  $(T) ./certified plan portable 140 450 60 300 0 31 mi3 < cheaper | grep -F 'gpu-mi300x1-192gb'; \
	  $(T) ./certified plan spot 140 617 72 300 0 72 spot < "$(CAT)" | grep -F 'gpu-b300x1-288gb-spot'; \
	  $(T) ./certified plan spot 288 617 617 3480 0 617 hour < "$(CAT)" | grep -F 'gpu-b300x1-288gb-spot'; \
	  $(T) ./certified plan h200 140 447 164 1200 1679 1843 long < "$(CAT)" | grep -F 'gpu-h200x1-141gb'; \
	  for n in amd mi3 spot hour long; do $(T) ./evidentia_kernel_v2 --verify-v2 "$$n.permit/Admission.omev2" --no-axioms; done
	cd "$(D)"; for spec in 'h200 140 447 60 300 1679 1696' 'spot 140 617 72 300 0 71' \
	    'h200 140 447 60 300 0 5001' 'portable 140 450 60 300 3 47' 'portable 140 450 60 300 6 5'; do \
	  rc=0; $(T) ./certified plan $$spec denied < "$(CAT)" > rejected || rc=$$?; \
	  test "$$rc" = 66; test ! -s rejected; test ! -d denied.permit; done; \
	  rc=0; $(T) ./certified plan $(PL) sample < "$(CAT)" > rejected || rc=$$?; test "$$rc" = 66; \
	  cmp sample.permit/Admission.omev2 "$(O)/Admission.omev2"; \
	  rc=0; $(T) ./certified plan spot 140 616 72 300 0 72 refused < "$(CAT)" || rc=$$?; test "$$rc" = 67; \
	  rc=0; $(T) ./certified plan h200 140 447 60 3481 0 5000 refused < "$(CAT)" || rc=$$?; test "$$rc" = 2; \
	  test ! -d refused.permit; \
	  for cmd in run destroy sweep list; do rc=0; $(T) ./certified "$$cmd" || rc=$$?; test "$$rc" = 2; done
	@echo CERTIFIED_PREVIEW_PASS

concurrency: build
	cd "$(D)"; mkdir -m 700 race; cp budget.omev2 evidentia_kernel_v2 evidentia_store race/; \
	  cd race; $(T) ../pc-race quote portable 140 450 60 300 < "$(CAT)" | tee race.log; \
	  grep -F 'CERTIFIED_TEST_PASS' race.log; \
	  test "$$(find . -name Admission.omev2 | wc -l)" = 3; test ! -e denied.permit

offline: build
	cd "$(D)"; mkdir -m 700 mock; cp budget.omev2 evidentia_kernel_v2 evidentia_store mock/; cd mock; \
	  $(T) ../pc-fixture fixture h200 140 447 60 300 "$$(date +%s)" --max-cents 53 $(OPTS) < "$(CAT)" > fixture.log 2> error.log; \
	  grep -Fx 'OFFLINE_CREATE_AFTER_VERIFIED_HOLD' fixture.log; grep -Fx 'PREFLIGHT_TEST_PASS refusal=released' fixture.log; \
	  grep -F 'http_code=422' error.log; cut -f2 offline.tsv | cmp - <(printf 'RESERVE\nDECLINED\n'); \
	  test "$$(cut -f3 offline.tsv | sort -u | wc -l)" = 1; \
	  head -1 probe.permit/Admission.evp | grep -E "^theorem Permit.q3s4t[1-9][0-9]*r$$(head -1 offline.tsv | cut -f3)\.capacityc0 "; \
	  rc=0; $(T) ../evidentia_kernel_v2 --verify-v2 probe.permit/Admission.omev2 --no-axioms --require-root $(RECEIPT_ROOT) || rc=$$?; test "$$rc" = 74
	cd "$(D)"; mkdir -m 700 controls; cd controls; \
	  for flag in --ledger --region --ttl --max-cents --mock-exec; do \
	    rc=0; $(T) ../pc-fixture fixture h200 140 447 60 300 "$$(date +%s)" --max-cents 53 \
	      --image fixture --ssh-key fixture --bundle fixture --remote-cmd fixture "$$flag" other < "$(CAT)" > no || rc=$$?; \
	    test "$$rc" = 2; test ! -s no; done; \
	  rc=0; $(T) ../pc-fixture fixture h200 140 447 60 300 1 --max-cents 53 $(OPTS) < "$(CAT)" > no || rc=$$?; test "$$rc" = 68; \
	  test ! -e offline.tsv; test ! -e probe.permit
	cd "$(D)"; for fail in budget.omev2 evidentia_store evidentia_kernel_v2; do \
	  mkdir -m 700 "bad-$$fail"; cp budget.omev2 evidentia_kernel_v2 evidentia_store "bad-$$fail/"; \
	  (cd "bad-$$fail"; printf X >> "$$fail"; \
	   rc=0; $(T) ../pc-fixture fixture h200 140 447 60 300 "$$(date +%s)" --max-cents 53 $(OPTS) < "$(CAT)" > no 2> err || rc=$$?; \
	   test "$$rc" = 66; test ! -s offline.tsv; test ! -e probe.permit; \
	   if grep -F 'OFFLINE_CREATE' no; then exit 1; fi); done
	@echo CERTIFIED_OFFLINE_PASS

seal: proof
	$(MAKE) -C .. receipt OUT="$(D)/zk" OMC="$(OMC)"
	cd "$(D)"; $(T) zk/receipt prove --out proof.omzk < sample.permit/Admission.omev2; cmp proof.omzk "$(O)/Admission.omzk"; \
	  $(T) zk/receipt verify --in proof.omzk < sample.permit/Admission.omev2; \
	  rc=0; $(T) zk/receipt verify --in proof.omzk < budget.omev2 || rc=$$?; test "$$rc" = 62

include settlement.mk

verify: plans concurrency offline seal settlement
	@echo CERTIFIED_VERIFY_PASS provider_calls=0
