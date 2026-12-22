# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Run from the omega-mv root. All schedule decisions and fixture generation are seeded .om.
OMC ?= seed/out/omc
OUT ?= build/flow-chamber
EV ?= ../omega-evidentia/build
NG ?= seed/out/ng
NGCHECK ?= seed/out/ngcheck
ROUTE ?= ../omega-route
TRACE ?= ../omega-trace
TEST := tests/flow/chamber
include $(TEST)/assemble.mk
CH := core/flow/chamber
SEED := si/directives/om2.om
SHA := gpu/tile/sha256_dyn.om
VM := seed/ng/replay/tok_journal.om seed/ng/replay/slab_ckpt.om
PRED := $(addprefix $(CH)/,decision.om model.om check.om replay.om anchor.om)
ENGINE := $(SEED) $(SHA) $(VM) $(PRED) $(CH)/engine.om
WIRE := $(ENGINE) $(CH)/wire.om $(CH)/journal.om
FIXTURE := $(TEST)/fixture.om
FLOW := $(SEED) $(SHA) gpu/tsnc/tsnc_codec.om \
  $(addprefix seed/ng/flow/,ir.om codec.om canonical.om ownership.om effects.om progress.om validate.om) \
  core/flow/reference.om core/flow/transition.om core/flow/simulator.om apps/omega-flow/commands.om
PROOFS := proofs/flow
.PHONY: check host history native pure linked qualify supervised
.DEFAULT_GOAL := check
.DELETE_ON_ERROR:
.PRECIOUS: $(OUT)/%.om
$(OUT):
	@mkdir -p "$@"

$(OUT)/chamber.om: $(WIRE) apps/omega-flow/chamber.om | $(OUT)
	cat $^ > "$@.parts"
	$(call flow_assemble,$@)
$(OUT)/fixture.om: $(SEED) $(SHA) $(VM) $(PRED) $(FIXTURE) $(TEST)/generate.om | $(OUT)
	cat $^ > "$@.parts"
	$(call flow_assemble,$@)
$(OUT)/demo.om $(OUT)/oracle.om: $(OUT)/%.om: $(ENGINE) $(FIXTURE) $(TEST)/%.om | $(OUT)
	cat $^ > "$@.parts"
	$(call flow_assemble,$@)
$(OUT)/negative.om $(OUT)/limits.om $(OUT)/supervision.om: $(OUT)/%.om: $(WIRE) $(FIXTURE) $(TEST)/%.om | $(OUT)
	cat $^ > "$@.parts"
	$(call flow_assemble,$@)
$(OUT)/scalar.om: $(SEED) $(CH)/decision.om $(TEST)/pure.om | $(OUT)
	cat $^ > "$@.parts"
	$(call flow_assemble,$@)
$(OUT)/bind.om: $(FLOW) $(VM) $(PRED) $(CH)/engine.om $(CH)/wire.om $(CH)/lower.om $(FIXTURE) $(TEST)/bind.om | $(OUT)
	cat $^ > "$@.parts"
	$(call flow_assemble,$@)
$(OUT)/resources.om: $(WIRE) core/physis/types.om core/physis/units.om core/physis/intervals.om $(CH)/resources.om $(FIXTURE) $(TEST)/resources.om | $(OUT)
	cat $^ > "$@.parts"
	$(call flow_assemble,$@)
$(OUT)/lineage.om: $(FLOW) $(CH)/decision.om core/flow/replication.om $(TEST)/lineage.om | $(OUT)
	cat $^ > "$@.parts"
	$(call flow_assemble,$@)
$(OUT)/m0.om: $(FLOW) tests/flow/gate_flow.om | $(OUT)
	cat $^ > "$@.parts"
	$(call flow_assemble,$@)

# Optional upstream adapters are bounded to the exact sources in DEPENDENCIES.tsv.
$(OUT)/route.om: $(SEED) seed/ng/sha256.om $(ROUTE)/om/route_core.om core/flow/route.om $(TEST)/route.om | $(OUT)
	@echo 'f02cad0006936c110d5df556ee3b83b0bba9278d8f95a3c155883cccc3e851e8  $(ROUTE)/om/route_core.om' | shasum -a 256 -c -
	cat $^ > "$@.parts"
	$(call flow_assemble,$@)
$(OUT)/diag.om: $(ENGINE) $(TRACE)/src/omega_trace.om $(CH)/trace.om $(FIXTURE) $(TEST)/trace.om | $(OUT)
	@echo '5af92f77d2abecaf47c4288e6c1c7ac08587070754cec438f714d4d4ef7eb3a7  $(TRACE)/src/omega_trace.om' | shasum -a 256 -c -
	cat $(ENGINE) > "$@.parts"
	sed '1d; /^fn main to int/,$$d' "$(TRACE)/src/omega_trace.om" >> "$@.parts"
	cat $(CH)/trace.om $(FIXTURE) $(TEST)/trace.om >> "$@.parts"
	$(call flow_assemble,$@)

$(OUT)/%.bin: $(OUT)/%.om
	@set -eu; if [ "$$(uname -s)" = Darwin ]; then \
	  { printf 'target a64macos\n'; cat "$<"; } | "$(OMC)" > "$@.tmp"; \
	  codesign --force --sign - "$@.tmp"; codesign --verify "$@.tmp"; \
	else "$(OMC)" < "$<" > "$@.tmp"; fi; chmod 700 "$@.tmp"; mv "$@.tmp" "$@"

host: $(addprefix $(OUT)/,chamber.bin fixture.bin demo.bin scalar.bin negative.bin oracle.bin limits.bin bind.bin lineage.bin resources.bin)
	@set -eu; bad="$(OUT)/late.om"; cat "$(OUT)/scalar.om" > "$$bad"; \
	  echo 'global misplaced ulong 1' >> "$$bad"; rc=0; \
	  "$(INSPECTOR)" scan "$$bad" --strict --json > "$$bad.inspect" || rc=$$?; \
	  test "$$rc" = 5; grep -q '"decl_after_fn":1' "$$bad.inspect"
	$(OUT)/scalar.bin
	$(OUT)/demo.bin
	$(OUT)/lineage.bin
	$(OUT)/resources.bin
	$(OUT)/negative.bin
	$(OUT)/oracle.bin
	$(OUT)/limits.bin
	$(OUT)/bind.bin $(TEST)/factory.om
	@rc=0; $(OUT)/bind.bin tests/flow/factories/04-recycling-loop/factory.om || rc=$$?; test $$rc = 66
	@set -eu; for h in 1 2 3; do \
	  $(OUT)/fixture.bin $$h > $(OUT)/frozen$$h.req; \
	  $(OUT)/chamber.bin solve < $(OUT)/frozen$$h.req > $(OUT)/frozen$$h.out; \
	  cat $(OUT)/frozen$$h.req $(OUT)/frozen$$h.out | $(OUT)/chamber.bin verify > $(OUT)/frozen$$h.txt; \
	  cat $(OUT)/frozen$$h.req $(OUT)/frozen$$h.out | $(OUT)/chamber.bin flight > $(OUT)/frozen$$h.journal; \
	  cat $(OUT)/frozen$$h.req $(OUT)/frozen$$h.out $(OUT)/frozen$$h.journal | $(OUT)/chamber.bin audit; \
	  head -1 $(OUT)/frozen$$h.txt; \
	done
	@rc=0; cat $(OUT)/frozen3.req $(OUT)/frozen2.out | $(OUT)/chamber.bin verify || rc=$$?; test $$rc = 67
	@rc=0; head -c 847 $(OUT)/frozen3.req | $(OUT)/chamber.bin solve || rc=$$?; test $$rc = 65
	@cd $(OUT) && shasum -a 256 -c "$(abspath $(TEST))/fixtures.sha256"

history: $(OUT)/m0.bin
	@tail -n +2 tests/flow/trusted_boundary.tsv | tr '\t' ' ' | sed 's/ /  /' | shasum -a 256 -c - >/dev/null
	$(OUT)/m0.bin

native: | $(OUT)
	@set -eu; out=$$(mktemp -d "$(OUT)/proofs.XXXXXXXX"); \
	while read -r name parent root; do \
	  base=""; badbase=""; \
	  if [ "$$parent" != - ]; then base="$(PROOFS)/$$parent.omev2"; badbase="$(PROOFS)/$$name.omev2"; fi; \
	  "$(EV)/evidentia_store" author "$(PROOFS)/$$name.evp" "$$out/$$name" $$base; \
	  cmp "$$out/$$name" "$(PROOFS)/$$name.omev2"; \
	  "$(EV)/evidentia_store" goals "$$out/$$name" > "$$out/$$name.goals"; \
	  cmp "$$out/$$name.goals" "$(PROOFS)/$$name.goals"; \
	  "$(EV)/evidentia_kernel_v2" --verify-v2 "$$out/$$name" --require-root "$$root" --no-axioms; \
	  "$(EV)/evidentia_store" author "$(PROOFS)/$$name-broken.evp" "$$out/$$name.bad" $$badbase; \
	  rc=0; "$(EV)/evidentia_kernel_v2" --verify-v2 "$$out/$$name.bad" --no-axioms || rc=$$?; test $$rc = 76; \
	done < $(TEST)/roots.tsv; \
	rc=0; "$(EV)/evidentia_kernel_v2" --verify-v2 "$$out/chamber" --no-axioms \
	  --require-root 519924f8bd026865c9bae822def0f1562b98fd76f1d0de1ade0bad22ad7012c3 || rc=$$?; test $$rc = 74

pure: $(OUT)/chamber.om $(OUT)/scalar.om
	{ printf '@ng front-ir\n'; sed 's/^note @/@/' $(OUT)/chamber.om; } | "$(NG)" > $(OUT)/chamber.ir
	"$(NGCHECK)" < $(OUT)/chamber.ir
	{ printf '@ng front-ir\nom2\nglobal scratch ulong 1\n'; \
	  sed -e '1d' -e 's/^note @/@/' -e '/^fn tq_budget/r $(TEST)/write-mutant.inc' $(OUT)/scalar.om; \
	} | "$(NG)" > $(OUT)/mutant.ir
	@rc=0; "$(NGCHECK)" < $(OUT)/mutant.ir > $(OUT)/mutant.log 2>&1 || rc=$$?; test $$rc = 22 && grep 'EFFECT' $(OUT)/mutant.log

linked: $(OUT)/route.bin $(OUT)/diag.bin
	$(OUT)/route.bin
	$(OUT)/diag.bin

supervised: host $(OUT)/supervision.bin
	$(OUT)/supervision.bin
	@set -eu; cd $(OUT); for i in 0 1 2 3 4 5 6 7; do \
	  ./supervision.bin $$i > w$$i.ctl; done; \
	for i in 0 1 2; do \
	  ./chamber.bin watch 3<w$$i.ctl < frozen3.req > w$$i.out; \
	  cat frozen3.req w$$i.out | ./chamber.bin watch-verify 3<w$$i.ctl > w$$i.txt; \
	  cat frozen3.req w$$i.out | ./chamber.bin watch-flight 3<w$$i.ctl > w$$i.journal; \
	  cat frozen3.req w$$i.out w$$i.journal | ./chamber.bin watch-audit 3<w$$i.ctl; \
	done; \
	for ext in out txt journal; do cmp frozen3.$$ext w0.$$ext; done; \
	cat w1.ctl | ./chamber.bin watch 3<&0 < frozen3.req > pipe.out; cmp pipe.out w1.out; \
	grep '^CANCELLED .*charged_steps=20 ' w1.txt; grep '^EXHAUSTED .*charged_steps=100 ' w2.txt; \
	for i in 1 2; do \
	  rc=0; cat frozen3.req w$$i.out | ./chamber.bin verify > w$$i.refused || rc=$$?; \
	  test $$rc = 67; test ! -s w$$i.refused; \
	done; \
	rc=0; cat frozen3.req w1.out | ./chamber.bin watch-verify 3<w2.ctl || rc=$$?; test $$rc = 67; \
	rc=0; cat frozen3.req w1.out w2.journal | ./chamber.bin watch-audit 3<w1.ctl || rc=$$?; test $$rc = 67; \
	for i in 3 4 5 6 7; do \
	  rc=0; ./chamber.bin watch 3<w$$i.ctl < frozen3.req > w$$i.refused || rc=$$?; \
	  test $$rc = 68; test ! -s w$$i.refused; \
	done; \
	rc=0; cat frozen3.req w0.out | ./chamber.bin verify >&- || rc=$$?; test $$rc = 74; \
	rc=0; cat frozen3.req w1.out w1.journal | ./chamber.bin watch-audit 3<w1.ctl >&- || rc=$$?; test $$rc = 74; \
	rc=0; ./chamber.bin watch 3</dev/null < frozen3.req > missing.refused || rc=$$?; \
	test $$rc = 68; test ! -s missing.refused; \
	cp frozen3.req badmagic.req; printf '\000' | dd of=badmagic.req bs=1 count=1 conv=notrunc 2>/dev/null; \
	for cmd in watch-verify watch-flight watch-audit; do \
	  rc=0; cat badmagic.req w0.out w0.journal | ./chamber.bin $$cmd 3<w0.ctl >/dev/null || rc=$$?; \
	  test $$rc = 65; \
	done; echo "CHAMBER_CONTROL_STREAM_PASS"

check: supervised history
qualify: check native pure linked
