# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Offline MP3 assembly. No target in this file opens a GPU.
ifndef OMEGA_RSI_MK
OMEGA_RSI_MK := 1
ifndef BI_OUT
include mk/board_induction.mk
endif
RSI_OMC ?= $(BI_OMC)
RSI_INSPECT ?= $(BI_INSPECT)
RSI_OUT := $(OUT_DIR)/rsi
RSI_MP1 ?= $(RSI_OUT)/mp1-source.om
RSI_MP2 ?= $(RSI_OUT)/parent.om
RSI_CORE := src/turing/ty_core_lib.om
RSI_RANK := src/turing/rsi_rank.om
RSI_HOST := src/turing/rsi_host.om
RSI_POLICY := src/turing/rsi_policy.om
RSI_STATE := src/turing/rsi_state.om
RSI_SEARCH := $(addprefix src/turing/,rsi_input.om rsi_search.om rsi_structure.om)
RSI_TRAIN := $(RSI_STATE) $(RSI_SEARCH) $(addprefix src/turing/,rsi_winners.om rsi_loop.om rsi_entry.om)
RSI_LAB := $(RSI_POLICY) $(RSI_STATE) $(addprefix src/turing/,rsi_advice.om rsi_search.om rsi_structure.om \
           rsi_diagnose.om rsi_counter.om rsi_strategy.om rsi_improve.om)
RSI_REPAIR := $(RSI_LAB) $(addprefix src/turing/,rsi_route.om rsi_groups.om rsi_group_store.om \
              rsi_winners.om rsi_autonomous.om rsi_entry.om)
RSI_BIN := policy-test search-test check-cpu loop-cpu observer split report times replay-test \
           diagnose-test group-test repair-cpu pack view reads
RSI_DEVICE := check-gpu loop-gpu transfer repair-gpu
RSI_SYMBOLS := mp2-app lru-app mp3-app audit
RSI_SRC := $(addprefix $(RSI_OUT)/,$(addsuffix .om,$(RSI_BIN) $(RSI_DEVICE) $(RSI_SYMBOLS)))
.PRECIOUS: $(RSI_SRC)
.PHONY: rsi rsi-gb10 rsi-symbols test-rsi test-rsi-archive
rsi: $(addprefix $(RSI_OUT)/,$(RSI_BIN)) $(BI_OUT)/xlang
rsi-gb10: $(addprefix $(RSI_OUT)/,$(RSI_DEVICE))
rsi-symbols: $(addprefix $(RSI_OUT)/,$(RSI_SYMBOLS))

$(RSI_OUT)/policy-test.om: $(RSI_CORE) $(RSI_POLICY) src/turing/rsi_policy_test.om
$(RSI_OUT)/search-test.om: $(RSI_CORE) $(RSI_POLICY) $(RSI_RANK) $(RSI_HOST) $(RSI_SEARCH) src/turing/rsi_search_test.om
$(RSI_OUT)/loop-cpu.om: $(RSI_CORE) $(RSI_POLICY) $(RSI_RANK) $(RSI_HOST) $(RSI_TRAIN)
$(RSI_OUT)/diagnose-test.om: $(RSI_CORE) $(RSI_RANK) $(RSI_HOST) $(RSI_LAB) src/turing/rsi_diagnose_test.om
$(RSI_OUT)/group-test.om: $(RSI_CORE) $(RSI_RANK) $(RSI_HOST) $(RSI_LAB) \
                          src/turing/rsi_route.om src/turing/rsi_groups.om src/turing/rsi_group_test.om
$(RSI_OUT)/repair-cpu.om: $(RSI_CORE) $(RSI_RANK) $(RSI_HOST) $(RSI_REPAIR)
$(RSI_OUT)/pack.om: src/turing/rsi_pack.om
$(RSI_OUT)/view.om: $(RSI_CORE) $(RSI_POLICY) $(RSI_STATE) src/turing/rsi_advice.om src/turing/rsi_route.om src/turing/rsi_checked.om src/turing/rsi_view.om
$(RSI_OUT)/check-cpu.om: si/directives/om2.om $(RSI_RANK) $(RSI_HOST) src/turing/rsi_probe.om
$(RSI_OUT)/observer.om: src/turing/trace_source.om
$(RSI_OUT)/split.om: src/turing/rsi_split.om
$(RSI_OUT)/report.om: $(RSI_CORE) src/turing/rsi_metrics.om src/turing/rsi_report.om
$(RSI_OUT)/reads.om: $(RSI_CORE) src/turing/rsi_reads.om
$(RSI_OUT)/times.om: $(RSI_CORE) src/turing/rsi_times.om
$(RSI_OUT)/replay-test.om: $(RSI_OUT)/replay-lib.om src/turing/xlang_replay_test.om
$(RSI_OUT)/replay-lib.om: $(BI_OUT)/xlang.om mk/rsi.mk
	@mkdir -p $(@D)
	@sed 's/^fn main to int$$/fn unused_entry to int/' $< >$@.tmp && mv $@.tmp $@

# Assemble both historical controls from immutable commits. A source
# kit can supply the same assembled units via RSI_MP1 and RSI_MP2.
RSI_MP1_HEAD := a589f8e70e2d45daaa6260347b0ebbb2177f4707
RSI_PARENT := 320aa522a75949d47c7990eaf32ac3464a545227
$(RSI_OUT)/mp1-source.om: mk/rsi.mk
	@mkdir -p $(@D)
	@set -eu; for f in ty_core_lib board_core xlang; do \
	  git show "$(RSI_MP1_HEAD):src/turing/$$f.om"; \
	done >$@.parts
	@grep -hE '^(om2$$|global |const |text )' $@.parts >$@.tmp
	@grep -hvE '^(om2$$|global |const |text )' $@.parts >>$@.tmp
	@mv $@.tmp $@
$(RSI_OUT)/mp1.om: $(RSI_MP1) mk/rsi.mk
	@mkdir -p $(@D)
	@echo "325cddddebe52bb75a41d8380e82890ae61d09887b2815350b30bbbf4bf6eed8  $<" | shasum -a 256 -c -
	@cp $< $@.tmp && mv $@.tmp $@
$(RSI_OUT)/parent.om: mk/rsi.mk
	@mkdir -p $(@D)
	@set -eu; for f in ty_core_lib board_core xlang_synthesis xlang; do \
	  git show "$(RSI_PARENT):src/turing/$$f.om"; \
	done >$@.parts
	@grep -hE '^(om2$$|global |const |text )' $@.parts >$@.tmp
	@grep -hvE '^(om2$$|global |const |text )' $@.parts >>$@.tmp
	@mv $@.tmp $@
$(RSI_OUT)/symbol-lib.om: $(RSI_MP2) mk/rsi.mk
	@mkdir -p $(@D)
	@echo "ddf970f00290f5ac4ea73953d19903f61ce1aa7be44fb3ee628be2990db29696  $<" | shasum -a 256 -c -
	@sed 's/^fn main to int$$/fn unused_xlang to int/' $< >$@.tmp && mv $@.tmp $@
$(RSI_OUT)/mp2-app.om: $(RSI_OUT)/symbol-lib.om src/turing/symbol_cache.om src/turing/symbol_mp2.om
$(RSI_OUT)/lru-app.om: $(RSI_OUT)/symbol-lib.om src/turing/symbol_cache.om src/turing/symbol_lru.om
# Reuse the exact policy implementation for the second, independent
# state. Changing its namespace cannot change its instructions.
$(RSI_OUT)/retained.om: $(RSI_POLICY) src/turing/rsi_advice.om src/turing/rsi_route.om mk/rsi.mk
	@mkdir -p $(@D)
	@sed -E 's/(^|[^a-zA-Z0-9_])rt_/\1rb_/g' $(filter %.om,$^) >$@.tmp && mv $@.tmp $@
$(RSI_OUT)/mp3-app.om: $(RSI_OUT)/symbol-lib.om $(RSI_POLICY) $(RSI_STATE) $(RSI_RANK) $(RSI_HOST) $(RSI_SEARCH) \
                       $(RSI_OUT)/retained.om src/turing/symbol_cache.om src/turing/symbol_live.om \
                       src/turing/symbol_repair.om src/turing/symbol_mp3.om
$(RSI_OUT)/reader-lib.om: $(RSI_OUT)/mp3-app.om mk/rsi.mk
	@sed 's/^fn main to int$$/fn aq_reader to int/' $< >$@.tmp && mv $@.tmp $@
$(RSI_OUT)/audit.om: $(RSI_OUT)/reader-lib.om src/turing/rsi_metrics.om src/turing/rsi_checked.om src/turing/rsi_audit.om

# Keep the shared RM source and its runtime pin intact. Specialize only
# these three loops at assembly. 64 GiB / 16 KiB, 50 retries plus refusal,
# and a final hard cap above 30 s with a 100 us sleep. Existing timeout,
# sleep-error and fault exits remain in force.
$(RSI_OUT)/bounded-rm.om: gpu/nvidia/native/nvrm/context.om mk/rsi.mk
	@mkdir -p $(@D)
	@echo "c68edb7be3cd94fa4f2ae705e833bcf32c279571806287f1580f21d0acad7a04  $<" | shasum -a 256 -c -
	@sed -e '/^while lt off size$$/s/$$/ bound 4194304/' \
	     -e '/^while eq k 0$$/s/$$/ bound 51/' \
	     -e '/^while true$$/s/$$/ bound 1000000/' $< >$@.tmp
	@mv $@.tmp $@
RSI_TILE := si/directives/om2.om gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om \
  seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om $(RSI_OUT)/bounded-rm.om \
  gpu/nvidia/native/blackwell/vector.om gpu/nvidia/native/blackwell/launch.om \
  gpu/nvidia/native/blackwell/batch.om om/encoder/bw_enc_sm121.om gpu/tile/ir.om \
  gpu/tile/budget.om gpu/tile/sm121_addresses.om gpu/tile/emit_sm121.om
$(RSI_OUT)/tile-lib.om: $(RSI_TILE) gpu/tile/run_gb10.om $(RSI_RANK) gpu/tile/rsi_rank_sm121.om mk/rsi.mk
	@mkdir -p $(@D)
	@cat $(RSI_TILE) >$@.tmp
	@sed '/^fn main to int/,$$d' gpu/tile/run_gb10.om >>$@.tmp
	@cat $(RSI_RANK) gpu/tile/rsi_rank_sm121.om >>$@.tmp
	@mv $@.tmp $@
$(RSI_OUT)/train.om: $(RSI_CORE) $(RSI_POLICY) $(RSI_TRAIN) mk/rsi.mk
$(RSI_OUT)/repair.om: $(RSI_CORE) $(RSI_REPAIR) mk/rsi.mk
$(RSI_OUT)/train.om $(RSI_OUT)/repair.om:
	@mkdir -p $(@D)
	@sed -E 's/(^|[^a-zA-Z0-9_])sh_/\1tysh_/g; /^om2$$/d' $(filter %.om,$^) >$@.tmp && mv $@.tmp $@
$(RSI_OUT)/loop-gpu.om: $(RSI_OUT)/tile-lib.om $(RSI_OUT)/train.om
$(RSI_OUT)/repair-gpu.om: $(RSI_OUT)/tile-lib.om $(RSI_OUT)/repair.om
$(RSI_OUT)/check-gpu.om: $(RSI_OUT)/tile-lib.om src/turing/rsi_probe.om
$(RSI_OUT)/transfer.om: $(RSI_OUT)/tile-lib.om gpu/tile/rsi_transfer.om

$(RSI_SRC): mk/rsi.mk
	@mkdir -p $(@D)
	@grep -hE '^(om2$$|global |const |text )' $(filter %.om,$^) >$@.tmp
	@grep -hvE '^(om2$$|global |const |text )' $(filter %.om,$^) >>$@.tmp
	@mv $@.tmp $@
$(RSI_OUT)/%: $(RSI_OUT)/%.om $(RSI_OMC)
	@$(RSI_INSPECT) scan $< --strict --json
	@$(RSI_OMC) <$< >$@.tmp && chmod 700 $@.tmp && mv $@.tmp $@

# Everything below is offline. The workload comes from instrumenting a
# real compiled policy test. Each invocation gets a fresh private folder.
test-rsi: rsi rsi-symbols
	@set -eu; cd $(RSI_OUT); \
	./policy-test; ./group-test; \
	for caseName in policy-test group-test; do \
	  rc=0; ./"$$caseName" negative || rc=$$?; test "$$rc" = 67; done; \
	rc=0; ./group-test bad edit || rc=$$?; test "$$rc" = 67; \
	./check-cpu C; rc=0; ./check-cpu N || rc=$$?; test "$$rc" = 68; \
	./replay-test; rc=0; ./replay-test negative || rc=$$?; test "$$rc" = 69; \
	d=$$(mktemp -d "$$PWD/test-XXXXXX"); cd "$$d"; \
	rc=0; printf 'om2\n' |../observer 3>empty.sym >incomplete || rc=$$?; test "$$rc" = 65; \
	../observer <../policy-test.om 3>ids.sym >instrumented.om; \
	$(abspath $(RSI_OMC)) <instrumented.om >instrumented; chmod 700 instrumented; \
	./instrumented 4>short.calls; for turn in $$(seq 1 16); do cat short.calls; done >requests; \
	../split <requests 4>blind >fit; ../search-test <fit; \
	: >journal; ../loop-cpu c journal <fit >first; ../loop-cpu c journal <fit >second; \
	grep -q '^RSI gen=8 .*groups=2 ' second; cp journal base; \
	printf '?' |dd of=journal bs=1 seek=512 conv=notrunc 2>/dev/null; \
	../loop-cpu c journal <fit >fallback; grep -q ' recovered=1 ' fallback; \
	cp base journal; for offset in 0 512; do printf '?' |dd of=journal bs=1 seek=$$offset conv=notrunc 2>/dev/null; done; \
	rc=0; ../loop-cpu c journal <fit >deny || rc=$$?; test "$$rc" = 67; test ! -s deny; \
	../lru-app direct <requests 3<ids.sym >direct 2>direct.log; \
	for m in mp2 mp3; do ../"$$m-app" trace <requests 3<ids.sym 4<base 5>"$$m.tape" >"$$m.out" 2>"$$m.log"; \
	  cmp direct "$$m.out"; done; \
	../pack <mp2.tape 3<mp3.tape >pair; ../diagnose-test <pair; \
	head -c 128 mp3.tape >partial; rc=0; ../pack <mp2.tape 3<partial >deny || rc=$$?; test "$$rc" = 66; \
	mkdir plans cases; cp requests cases/1.calls; cp ids.sym cases/1.sym; cp base cases/1.base; \
	(cd plans; : >journal; : >routes; ../../repair-cpu c journal <../pair >first; \
	  ../../repair-cpu c journal <../pair >second; grep -q '^RSI gen=8 ' second; \
	  cp journal reference; : >PAUSE; ../../repair-cpu c journal <../pair >stopped; cmp journal reference; \
	  test ! -s stopped; ../../view sample >status; grep -q 'Grouped page reads' status; grep -q 'Paused' status); \
	for mode in serve route; do source=journal; if test "$$mode" = route; then source=routes; fi; \
	  ../mp3-app "$$mode" <requests 3<ids.sym 4<base 5<"plans/$$source" >"$$mode.out" 2>"$$mode.log"; \
	  cmp direct "$$mode.out"; done; \
	for m in direct mp3 mp2 route; do tail -1 "$$m.log"; done >baseline; \
	../report <baseline; ../audit route 2>reader.log; grep -q 'matched byte for byte' checks.txt; \
	cp baseline first-baseline; for j in 2 3; do \
	  for suffix in calls sym base; do cp "cases/1.$$suffix" "cases/$$j.$$suffix"; done; \
	  cat first-baseline >>baseline; ../audit route >check-$$j 2>>reader.log; \
	  cp checks.bin "saved-$$j"; done; \
	cp saved-2 plans/checks.bin; cp saved-3 plans/frozen.bin; \
	(cd plans; ../../view sample >extra; grep -q 'Separate workloads' extra; \
	  grep -q 'One-time test' extra; \
	  printf '?' |dd of=frozen.bin bs=1 seek=176 conv=notrunc 2>/dev/null; \
	  ../../view sample >torn; grep -q 'Separate workloads' torn; if grep -q 'One-time test' torn; then exit 1; fi; \
	  printf '?' |dd of=checks.bin bs=1 seek=176 conv=notrunc 2>/dev/null; \
	  ../../view sample >stale; if grep -q 'Separate workloads' stale; then exit 1; fi; grep -q 'Grouped page reads' stale); \
	head -3 baseline >short; sed '1s/page_reads=/page_reads=-/' baseline >negative; \
	sed '2s/demand_misses=/elapsed_ns=/' baseline >wrong-key; \
	for bad in short negative wrong-key; do rc=0; ../report <"$$bad" >deny || rc=$$?; \
	  test "$$rc" = 66; test ! -s deny; done; \
	cp plans/routes broken; printf '?' |dd of=broken bs=1 seek=0 conv=notrunc 2>/dev/null; \
	for bad in broken plans/journal; do rc=0; ../mp3-app route <requests 3<ids.sym 4<base 5<"$$bad" >deny 2>error || rc=$$?; \
	  test "$$rc" = 67; test ! -s deny; done; \
	rc=0; ../mp3-app serve <requests 3<ids.sym 4<base 5<plans/routes >deny 2>error || rc=$$?; \
	test "$$rc" = 67; test ! -s deny; \
	printf x >>cases/1.calls; rc=0; ../audit route >deny 2>error || rc=$$?; test "$$rc" = 67; test ! -s deny; \
	echo RSI_HOST_PASS

# The historical suite uses one filename for several different parents.
# Refuse an unrelated prior instead of overwriting an earlier experiment.
.PHONY: rsi-archive-prior
rsi-archive-prior: $(RSI_OUT)/mp1
	@mkdir -p $(BI_OUT)
	@set -eu; p=$(BI_OUT)/prior; \
	if test -e "$$p" || test -L "$$p"; then cmp "$<" "$$p"; \
	else cp "$<" "$$p"; fi

# E learns only on completed automatic admissions. Reopening replays
# the same decisions from pages. Run the older suite after staging MP1.
test-rsi-archive: rsi-archive-prior $(RSI_OUT)/loop-cpu $(RSI_OUT)/observer $(RSI_OUT)/split $(RSI_OUT)/policy-test $(RSI_OUT)/reads
	@$(MAKE) -s -f mk/rsi.mk compare-synthesis
	@set -eu; cd $(BI_OUT); r=$(abspath $(RSI_OUT)); d=$$(mktemp -d "$$PWD/evolve-XXXXXX"); \
	"$$r/observer" <"$$r/policy-test.om" 3>"$$d/test.sym" >"$$d/test.om"; \
	$(abspath $(RSI_OMC)) <"$$d/test.om" >"$$d/test"; chmod 700 "$$d/test"; "$$d/test" 4>"$$d/raw"; \
	for t in $$(seq 1 16); do cat "$$d/raw"; done |"$$r/split" 4>"$$d/blind" >"$$d/fit"; \
	: >"$$d/seed"; "$$r/loop-cpu" c 3<>"$$d/seed" <"$$d/fit" >"$$d/seed.log"; \
	for w in cycle groups formula burst transfer; do \
	  p="$$d/$$w"; cp learn.hk "$$p.hk"; \
	  for rep in $$(seq 1 11); do cat "$$w.frames"; done >"$$p.long"; head -c 84992 "$$p.long" >"$$p.feed"; \
	  { printf EO; cat "$$p.feed"; printf X; }|timeout 26 ./xlang 3<>"$$p.hk" >"$$p.out" 2>"$$p.log"; \
	  grep '^evolution .*trial_misses=' "$$p.log" >"$$p.decisions"; test "$$(wc -l <"$$p.decisions")" -eq 3; \
	  printf EOX|timeout 8 ./xlang 3<"$$p.hk" >"$$p.open" 2>"$$p.replay"; \
	  grep '^evolution .*trial_misses=' "$$p.replay"|cmp - "$$p.decisions"; \
	  tail -32 "$$w.ids" >"$$p.ids"; \
	  while read -r id; do printf F; cat "h$$id.F"; printf A; cat "h$$id.H"; printf PD; done <"$$p.ids" >"$$p.frames"; \
	  while read -r id; do cat "h$$id.P" "h$$id.D"; done <"$$p.ids" >"$$p.gold"; \
	  for mode in J E; do f="$$p.$$mode"; cp "$$p.hk" "$$f.hk"; \
	    { printf "%sO" "$$mode"; cat "$$p.frames"; printf X; }|timeout 9 ./xlang 3<>"$$f.hk" >"$$f.out" 2>"$$f.log"; \
	    grep '^archive=.* matched=[1-9]' "$$f.log" >"$$f.fits"; test "$$(wc -l <"$$f.fits")" -eq 32; \
	    tail -c 16896 "$$f.out" >"$$f.pd"; \
	    for i in $$(seq 0 31); do dd if="$$f.pd" bs=528 skip="$$i" count=1 2>/dev/null|tail -c 512; done |cmp "$$p.gold" -; \
	    "$$r/reads" <"$$f.fits" >"$$f.count"; printf '%s %s predictions=PASS ' "$$w" "$$mode"; cat "$$f.count"; \
	  done; \
	done; \
	grep -q 'post=32 page_reads=22 requests_with_reads=17' "$$d/burst.J.count"; \
	head -31 "$$d/burst.J.fits" >"$$d/incomplete"; rc=0; "$$r/reads" <"$$d/incomplete" >"$$d/deny" ||rc=$$?; \
	test "$$rc" = 66; test ! -s "$$d/deny"; \
	cp learn.hk "$$d/split.hk"; \
	{ printf EO; head -c 42496 "$$d/groups.feed"; printf X; }|./xlang 3<>"$$d/split.hk" >"$$d/a" 2>"$$d/first"; \
	{ printf eO; tail -c 42496 "$$d/groups.feed"; printf X; }|./xlang 3<>"$$d/split.hk" >"$$d/b" 2>"$$d/second"; \
	cmp "$$d/split.hk" "$$d/groups.hk"; grep '^evolution .*trial_misses=' "$$d/second"|cmp - "$$d/groups.decisions"; \
	grep -q 'active_groups=[1-8]' "$$d/groups.decisions"; grep -q 'active_groups=0' "$$d/cycle.decisions"; \
	printf EOTX|./xlang 3<"$$d/split.hk" 4<"$$d/seed" >"$$d/import" 2>"$$d/import.log"; grep -q '^archive_parent=4' "$$d/import.log"; \
	{ printf EOW3F; cat h205.F; printf X; }|./xlang 3<>"$$d/split.hk" >"$$d/manual" 2>"$$d/manual.log"; \
	cmp "$$d/split.hk" "$$d/groups.hk"; rc=0; \
	{ printf EOF; cat h205.F; printf A; cat h206.H; printf X; }|./xlang 3<>"$$d/split.hk" >"$$d/deny" 2>"$$d/wrong" ||rc=$$?; \
	test "$$rc" = 67; cmp "$$d/split.hk" "$$d/groups.hk"; \
	rc=0; printf EOX|./xlang 3<rejected.hk >"$$d/deny" 2>"$$d/tamper" ||rc=$$?; test "$$rc" = 69; test ! -s "$$d/deny"; \
	echo RSI_ARCHIVE_PASS
endif
