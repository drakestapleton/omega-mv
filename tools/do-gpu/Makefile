# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Only assembly, compilation and independent tests. The runtime is seeded Omega.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.NOTPARALLEL:
.DELETE_ON_ERROR:
ROOT := $(abspath ../..)
OMC ?= $(ROOT)/seed/out/omc
INSPECTOR ?= $(HOME)/.local/bin/omega-inspector
OUT ?= $(ROOT)/build/do-qualification
MANDATE ?= $(ROOT)/../omega-mandate
HALO ?= $(ROOT)/../omega-halo
BASE = $(ROOT)/seed/json/json.om rates.om broker.om
RUN := $(ROOT)/build/omega-do-gpu
G := $(MANDATE)/src/gate_b_net.om
B := $(MANDATE)/src/budget_coord.om
H := $(HALO)/src/halo_compute_policy.om
DECL := ^(global|const|text)[ ]
T := timeout -k 5s 60s
Q := $(OUT)/quote quote
ARGS := portable 140 450 60 300
.PHONY: check quote sources runner fixtures crosscheck
check: fixtures runner crosscheck proof seal-check
	@echo "DO_BURST_CHECK_PASS"
$(OUT):
	mkdir -m 700 -p "$@"

sources: | $(OUT)
	{ printf 'om2\n'; grep -hE '$(DECL)' $(BASE) quote.om; grep -hvE '$(DECL)' $(BASE) quote.om; } > "$(OUT)/quote.om"

quote: sources
	$(T) "$(INSPECTOR)" scan --strict "$(OUT)/quote.om"
	$(T) "$(OMC)" < "$(OUT)/quote.om" > "$(OUT)/quote"
	chmod +x "$(OUT)/quote"

fixtures: quote
	$(T) $(Q) $(ARGS) < tests/catalog.json | cmp - tests/expect.tsv
	$(T) $(Q) h200 140 447 53 300 < tests/catalog.json | grep -F $$'gpu-h200x1-141gb\tatl1\ton-demand\t141\t447\t300\t53'
	$(T) $(Q) spot 140 617 72 300 < tests/catalog.json | grep -F $$'gpu-b300x1-288gb-spot\tric1\tspot\t288\t617\t300\t72'
	sed 's/"price_hourly":2.59/"price_hourly":2.59,"regions":["atl1"]/' tests/catalog.json > "$(OUT)/cheaper"
	$(T) $(Q) $(ARGS) < "$(OUT)/cheaper" | grep -F $$'gpu-mi300x1-192gb\tatl1\ton-demand\t192\t259'
	sed 's/"price_hourly":3.8,/"price_hourly":3.801,/' tests/catalog.json > "$(OUT)/fraction"
	sed 's/"amount":256/"amount":80/' tests/catalog.json > "$(OUT)/wrong-memory"
	sed 's/"model":"amd_mi325x"/"model":"amd_mi300x"/' tests/catalog.json > "$(OUT)/wrong-vendor"
	sed 's/"available":true/"available":false/g' tests/catalog.json > "$(OUT)/disabled"
	for c in fraction wrong-memory wrong-vendor disabled; do rc=0; $(T) $(Q) amd 140 450 60 300 < "$(OUT)/$$c" > "$(OUT)/no" || rc=$$?; test "$$rc" = 67; test ! -s "$(OUT)/no"; done
	for spec in 'amd 140 379 60 300' 'amd 140 380 44 300' 'amd 257 450 60 300' 'spot 140 616 72 300' 'mi300x 140 450 60 300'; do rc=0; $(T) $(Q) $$spec < tests/catalog.json > "$(OUT)/no" || rc=$$?; test "$$rc" = 67; test ! -s "$(OUT)/no"; done
	for spec in 'amd 140 0 60 300' 'portable 140 450 60 3481' 'amd 140 18446744073709551617 60 300' 'bad 140 450 60 300'; do rc=0; $(T) $(Q) $$spec < tests/catalog.json > "$(OUT)/no" || rc=$$?; test "$$rc" = 2; test ! -s "$(OUT)/no"; done
	sed 's/"price_hourly":3.8,/"price_hourly":3.8,"pr\\u0069ce_hourly":3.8,/' tests/catalog.json > "$(OUT)/duplicate"
	sed '4p' tests/catalog.json > "$(OUT)/repeated"
	head -c 300 tests/catalog.json > "$(OUT)/truncated"
	for c in duplicate repeated truncated; do rc=0; $(T) $(Q) $(ARGS) < "$(OUT)/$$c" > "$(OUT)/no" || rc=$$?; test "$$rc" = 65; test ! -s "$(OUT)/no"; done

runner: | $(OUT)
	$(T) sh ./build.sh
	$(T) "$(INSPECTOR)" scan --strict "$(RUN).unit.om"
	$(T) "$(RUN)" quote $(ARGS) < tests/catalog.json | cmp - tests/expect.tsv
	rc=0; $(T) "$(RUN)" burst $(ARGS) 1 --max-cents 45 < tests/catalog.json || rc=$$?; test "$$rc" = 68
	rc=0; $(T) "$(RUN)" burst $(ARGS) "$$(date +%s)" --max-cents 45 --region tor1 < tests/catalog.json || rc=$$?; test "$$rc" = 2
	printf 'x\tRESERVE\t1\tx\tx\t30\t15\t0\tRESERVE' > "$(OUT)/partial"
	printf '1\tSPENT\t-\tx\tx\t30\t18446744073709551616\t0\tMANUAL\n' > "$(OUT)/overflow"
	printf '1\tSPENT\t-\tx\tx\t30\t1\t0\tx\tx\tx\tx\n' > "$(OUT)/extra"
	for c in partial overflow extra; do rc=0; $(T) "$(RUN)" budget-check gpu-mi325x1-256gb nyc2 300 5000 "$(OUT)/$$c" || rc=$$?; test "$$rc" = 66; done
	sed '/^fn main /,$$d' "$(RUN).unit.om" > "$(OUT)/core.om"
	{ printf 'om2\n'; grep -hE '$(DECL)' "$(OUT)/core.om" tests/holds.om; grep -hvE '^(om2$$|(global|const|text) )' "$(OUT)/core.om" tests/holds.om; } > "$(OUT)/holds.om"
	$(T) "$(INSPECTOR)" scan --strict "$(OUT)/holds.om"
	$(T) "$(OMC)" < "$(OUT)/holds.om" > "$(OUT)/holds"
	chmod +x "$(OUT)/holds"
	mkdir -m 700 "$(OUT)/state"
	cd "$(OUT)/state"; $(T) ../holds
	grep -F UNRESOLVED "$(OUT)/state/lost-delete.tsv"
	grep -F UNRESOLVED "$(OUT)/state/lost-create.tsv"

# Use the exact peer functions. No service, owner seed or network in this test.
crosscheck: | $(OUT)
	printf '%s  %s\n' ea64b9e88499de55c5288d2a4a219bb1570d561e168a31c8811b322b585a215e "$(H)" 7bb8d14eb935da29213d04622d307f922d5941a0fa2e793cc01ed5a98ca0093b "$(B)" 88d83f9a23a1ac5fce21db2424fa8e1f8411e7f430ebdbe98dd8d8d480b36fd8 "$(G)" | sha256sum --quiet -c -
	sed -n '/^fn gb_u64_le /,/^fn gb_rd_u64_le /{ /^fn gb_rd_u64_le /!p; }; /^fn gb_write_all /,/^fn gb_read_line /{ /^fn gb_read_line /!p; }; /^fn gb_file_read_exact /,/^fn gb_now_sec /{ /^fn gb_now_sec /!p; }' "$(G)" > "$(OUT)/peer.om"
	sed -n '/^const BG_/p; /^global bg_\(state\|path\|plen\) /p; /^fn bg_st_get /,/^fn bg_build_reply /{ /^fn bg_build_reply /!p; }; /^fn bg_commit_buf /,/^fn bg_handle_reserve /{ /^fn bg_handle_reserve /!p; }; /^fn bg_write_commit /,/^fn bg_write_release /{ /^fn bg_write_release /!p; }' "$(B)" >> "$(OUT)/peer.om"
	{ printf 'om2\n'; grep -hE '$(DECL)' $(BASE) "$(H)" "$(OUT)/peer.om" tests/policy.om; grep -hvE '$(DECL)' $(BASE) "$(H)" "$(OUT)/peer.om" tests/policy.om; } > "$(OUT)/policy.om"
	$(T) "$(INSPECTOR)" scan --strict "$(OUT)/policy.om"
	$(T) "$(OMC)" < "$(OUT)/policy.om" > "$(OUT)/policy"
	chmod +x "$(OUT)/policy"
	mkdir -m 700 "$(OUT)/pilot"
	cd "$(OUT)/pilot"; $(T) ../policy quote $(ARGS) < "$(CURDIR)/tests/catalog.json"

EV ?= $(ROOT)/../omega-evidentia
STORE ?= $(HOME)/.local/bin/evidentia_store
KERNEL ?= $(HOME)/.local/bin/evidentia_kernel_v2
ZINGA ?= $(HOME)/workspace/bazinga/bin/zinga
LEAN ?= $(HOME)/.elan/bin/lean
PROOF_ROOT := 7b31e62dfa34eadd79db4769632613f3113ea16bc36684706c2723b1a736c163
.PHONY: proof
proof: | $(OUT)
	{ printf 'om2\n'; grep -hE '$(DECL)' rates.om tests/costs.om; grep -hvE '$(DECL)' rates.om tests/costs.om; } > "$(OUT)/costs.om"
	$(T) "$(INSPECTOR)" scan --strict "$(OUT)/costs.om"
	$(T) "$(OMC)" < "$(OUT)/costs.om" > "$(OUT)/costs"
	chmod +x "$(OUT)/costs"
	$(T) "$(OUT)/costs" | cmp - tests/costs.tsv
	$(T) "$(STORE)" author "$(EV)/specs/native/induction.evp" "$(OUT)/types"
	$(T) "$(STORE)" author "$(EV)/specs/native/arithmetic.evp" "$(OUT)/base" "$(OUT)/types"
	$(T) "$(STORE)" author Budget.evp "$(OUT)/budget" "$(OUT)/base"
	cmp "$(OUT)/budget" tests/budget.omev2
	$(T) "$(KERNEL)" --verify-v2 "$(OUT)/budget" --no-axioms --require-root $(PROOF_ROOT)
	$(T) "$(ZINGA)" verify-proofs "$(KERNEL)" "$(OUT)/budget" $(PROOF_ROOT)
	sed 's/(Count.plus 9 51)/(Count.plus 9 50)/' Budget.evp > "$(OUT)/bad.evp"
	$(T) "$(STORE)" author "$(OUT)/bad.evp" "$(OUT)/bad" "$(OUT)/base"
	rc=0; $(T) "$(KERNEL)" --verify-v2 "$(OUT)/bad" --no-axioms || rc=$$?; test "$$rc" = 76
	$(T) "$(LEAN)" -DwarningAsError=true Budget.lean | cmp - tests/axioms.txt
	sed 's/hold 447 300 = 53/hold 447 300 = 52/' Budget.lean > "$(OUT)/bad.lean"
	rc=0; $(T) "$(LEAN)" -DwarningAsError=true "$(OUT)/bad.lean" > "$(OUT)/bad.txt" 2>&1 || rc=$$?; test "$$rc" = 1; grep -q 'is false' "$(OUT)/bad.txt"
	$(T) "$(INSPECTOR)" scan --strict tests/xid.om
	$(T) "$(OMC)" < tests/xid.om > "$(OUT)/xid"
	chmod +x "$(OUT)/xid"
	printf 'boot\nready\n' > "$(OUT)/before"
	printf 'boot\nready\nnew\n' > "$(OUT)/after"
	$(T) "$(OUT)/xid" < "$(OUT)/before" 3< "$(OUT)/after" | grep -F 'XID_DELTA=0'
	printf 'NVRM: Xid (PCI:0000): 1\n' >> "$(OUT)/after"
	rc=0; $(T) "$(OUT)/xid" < "$(OUT)/before" 3< "$(OUT)/after" || rc=$$?; test "$$rc" = 76
	rc=0; $(T) "$(OUT)/xid" < /dev/null 3< "$(OUT)/after" || rc=$$?; test "$$rc" = 65
	rc=0; $(T) "$(OUT)/xid" < "$(OUT)/after" 3< "$(OUT)/before" || rc=$$?; test "$$rc" = 65

SHA := $(ROOT)/seed/ng/sha256.om
ZK := $(ROOT)/apps/omega-zk/goldilocks_stark.om
.PHONY: receipt seal-check
receipt: | $(OUT)
	sed '/^fn main /,$$d' "$(ZK)" > "$(OUT)/zk.om"
	{ printf 'om2\n'; grep -hE '$(DECL)' "$(SHA)" "$(OUT)/zk.om" receipt.om; grep -hvE '$(DECL)' "$(SHA)" "$(OUT)/zk.om" receipt.om; } > "$(OUT)/receipt.om"
	$(T) "$(INSPECTOR)" scan --strict "$(OUT)/receipt.om"
	$(T) "$(OMC)" < "$(OUT)/receipt.om" > "$(OUT)/receipt"
	chmod +x "$(OUT)/receipt"

seal-check: receipt
	sha256sum tests/costs.tsv tests/budget.omev2 tests/expect.tsv > "$(OUT)/manifest"
	$(T) "$(OUT)/receipt" prove --out "$(OUT)/statement.omzk" < "$(OUT)/manifest"
	$(T) "$(OUT)/receipt" verify --in "$(OUT)/statement.omzk" < "$(OUT)/manifest" | tee "$(OUT)/summary.txt"
	grep -F 'extension_degree=2 blowup_factor=8 fri_queries=67 pow_grinding_bits=20 conjectured_soundness_bits=128 proven_johnson_bits=120.5' "$(OUT)/summary.txt"
	sed 's/costs/losts/' "$(OUT)/manifest" > "$(OUT)/changed"
	rc=0; $(T) "$(OUT)/receipt" verify --in "$(OUT)/statement.omzk" < "$(OUT)/changed" || rc=$$?; test "$$rc" = 62
	head -c 64 "$(OUT)/statement.omzk" > "$(OUT)/tiny"
	rc=0; $(T) "$(OUT)/receipt" verify --in "$(OUT)/tiny" < "$(OUT)/manifest" || rc=$$?; test "$$rc" = 60
	rc=0; $(T) "$(OUT)/receipt" verify --in "$(OUT)/statement.omzk" < /dev/null || rc=$$?; test "$$rc" = 65
