# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Run from bench/q36_conformance. Reuse the local registry and decoder
# even when this fragment comes from a later comparison checkout.
T3 := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
include Makefile

$(OUT)/state: | preflight
$(OUT)/state.om: $(OUT)/capture.om $(T3)/state.decl $(T3)/state.om $(T3)/tile.mk
	@{ printf 'om2\n'; cat $(T3)/state.decl; sed -e '1d' \
	  -e 's/^fn qcAfter /fn tsObserve /' -e 's/^fn qcRun /fn tsJobs /' \
	  -e 's/^fn qcParse /fn tsParse /' $<; cat $(T3)/state.om; } >$@
	@test "$$(grep -c '^qcAfter kid$$' $@)" -eq 1
	@test "$$(grep -c '^fn tsObserve ' $@)" -eq 1

$(OUT)/state-check.om: $(FRAME) state-check.decl $(FRAME_CODE) state-check.om tile.mk
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out tile.mk,$^); } >$@

$(OUT)/rounding: | preflight
$(OUT)/rounding.om: $(OUT)/capture.om bridge.decl bridge.om precision.om rounding.decl rounding.om tile.mk
	@{ printf 'om2\n'; cat bridge.decl rounding.decl; sed -e '1d' \
	  -e 's/^fn qcAfter /fn tpOriginal /' -e 's/^fn qcTestOne /fn tpUnused /' \
	  -e 's/^fn qcRun /fn tpJobs /' -e 's/^fn qcParse /fn tpParse /' $<; \
	  { sed -n '/^fn qbSnapshot /,/^fn qbKeep /p' bridge.om | sed '$$d'; \
	    sed -n '/^fn rpBf /,/^fn rpF /p' precision.om | sed '$$d'; } | sed '/^exit /{ h; s/^exit /qcFail /; p; g; }'; \
	  cat rounding.om; } >$@
	@test "$$(grep -c '^fn qcAfter ' $@)" -eq 1
	@test "$$(grep -c '^fn rpBf ' $@)" -eq 1
	@test "$$(grep -c '^fn qbRestore ' $@)" -eq 1

$(OUT)/rounding-check.om: rounding.decl rounding.om precision.om rounding-check.om tile.mk
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat rounding.decl; echo 'global qbCells uchar 1048576'; echo 'global qcBuf uchar 1048576'; \
	  echo 'text tpControlOK "rounding controls passed\n"'; sed -n '/^fn rpBf /,/^fn rpF /p' precision.om | sed '$$d'; \
	  sed '/^fn tpAttend /,$$d' rounding.om; cat rounding-check.om; } >$@

$(OUT)/rounding-report.om: $(FRAME) routes.decl rounding-report.decl $(FRAME_CODE) moe.om routes.om rounding-report.om tile.mk
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(FRAME) routes.decl rounding-report.decl $(FRAME_CODE); \
	  sed '/^fn rmTop /,$$d' moe.om; sed '/^fn rtCase /,$$d' routes.om; cat rounding-report.om; } >$@

$(OUT)/rounding-fixture.om: wire.decl routes.decl wire.om moe.om rounding-fixture.om tile.mk
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat wire.decl routes.decl wire.om; sed '/^fn rmTop /,$$d' moe.om; cat rounding-fixture.om; } >$@

T3_SUFFIX := $(if $(filter Darwin,$(shell uname -s)),.mac,)
.PHONY: check-tile
check-tile: $(addprefix $(OUT)/,$(addsuffix $(T3_SUFFIX),state-check rounding-fixture rounding-report focus-check focus-report gate-control gate-report gate-adverse gate-verify))
	@b=$(OUT); d=$$(mktemp -d "$$b/rounding.XXXXXXXX"); \
	  f="$$b/rounding-fixture$(T3_SUFFIX)"; r="$$b/rounding-report$(T3_SUFFIX)"; \
	  "$$b/state-check$(T3_SUFFIX)"; \
	  "$$b/focus-check$(T3_SUFFIX)"; \
	  g="$$b/gate-control$(T3_SUFFIX)"; "$$g"; \
	  rc=0; "$$g" pack || rc=$$?; test "$$rc" = 203; \
	  rc=0; "$$g" weight invalid || rc=$$?; test "$$rc" = 201; \
	  g="$$b/gate-adverse$(T3_SUFFIX)"; "$$g"; \
	  rc=0; "$$g" packed || rc=$$?; test "$$rc" = 189; \
	  rc=0; "$$g" unused wide || rc=$$?; test "$$rc" = 189; \
	  rc=0; "$$g" wrong packed operand || rc=$$?; test "$$rc" = 190; \
	  for k in 0 1 2 3 4 5 6 7 8;do printf '%s\n' "$$k" | "$$f" >"$$d/$$k";done; \
	  rc=0; "$$b/gate-verify$(T3_SUFFIX)" "$$d/1" "$$d/1" . || rc=$$?; test "$$rc" = 194; \
	  "$$r" "$$d/0" "$$d/1" "$$d/2" >"$$d/ok.tsv"; \
	  test "$$(wc -l <"$$d/ok.tsv")" -eq 137; \
	  tail -8 "$$d/ok.tsv" |cmp - fixtures/t3-contrast.expect; \
	  for t in '0 3 2 101' '0 4 2 33' '0 5 2 108' '0 1 1 112' '1 1 2 115';do \
	    set -- $$t; rc=0; "$$r" "$$d/$$1" "$$d/$$2" "$$d/$$3" >"$$d/reject-$$4.tsv" || rc=$$?; \
	    if test "$$rc" != "$$4";then echo "expected $$4, got $$rc" >&2;exit 1;fi; \
	  done; r="$$b/focus-report$(T3_SUFFIX)"; \
	  "$$r" "$$d/1" "$$d/6" "$$d/7" >"$$d/sites.tsv"; \
	  test "$$(wc -l <"$$d/sites.tsv")" -eq 181; \
	  sed -n '7p' "$$d/sites.tsv" |cut -f1-8 |cmp - <(printf '1\t5\t40\t0\t0\t5\t15\t46\n'); \
	  rc=0; "$$r" "$$d/1" "$$d/8" "$$d/7" >"$$d/stale.tsv" || rc=$$?; test "$$rc" = 101; \
	  rc=0; "$$r" "$$d/1" "$$d/6" "$$d/6" >"$$d/short.tsv" || rc=$$?; test "$$rc" = 120; \
	  rc=0; "$$b/gate-report$(T3_SUFFIX)" "$$d/1" "$$d/1" "$$d/1" >"$$d/bad-gate.tsv" || rc=$$?; test "$$rc" = 160; \
	  echo 'Tile state, rounding, layer and batch gate controls PASS'

$(OUT)/focus-check.om: focus-plan.om focus-check.om tile.mk
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat focus-plan.om focus-check.om; } >$@

$(OUT)/focus: | preflight
$(OUT)/focus.om: $(OUT)/rounding.om focus.decl focus-plan.om focus.om tile.mk
	@{ printf 'om2\n'; cat focus.decl; sed -e '1d' -e '/^fn tpAttend /,$$d' $<; \
	  cat focus-plan.om focus.om; sed -n '/^fn qcParse /,$$p' $<; } >$@
	@test "$$(grep -c '^fn qcParse ' $@)" -eq 1
	@test "$$(grep -c '^fn qcAfter ' $@)" -eq 1
	@test "$$(grep -c '^fn qcTestOne ' $@)" -eq 1

$(OUT)/focus-report.om: $(OUT)/rounding-report.om focus-report.decl focus-plan.om focus-report.om tile.mk
	@{ printf 'om2\n'; cat focus-report.decl; sed -e '1d' -e '/^fn trReference /,$$d' $<; \
	  cat focus-plan.om focus-report.om; } >$@

$(OUT)/batch-gate: | preflight
$(OUT)/batch-gate.om: $(OUT)/capture.om batch-gate.decl gate-pair.om batch-gate.om precision.om rounding.om tile.mk
	@{ printf 'om2\n'; cat batch-gate.decl; sed -e '1d' \
	  -e 's/^fn qcAfter /fn tbObserve /' -e 's/^fn qcRun /fn tbJobs /' \
	  -e 's/^fn qcParse /fn tbParse /' $<; \
	  sed -n '/^fn tpWord /,/^fn tpWrite /p' rounding.om | sed '$$d'; \
	  sed -n '/^fn rpBf /,/^fn rpF /p' precision.om | sed '$$d' | sed '/^exit /{ h; s/^exit /qcFail /; p; g; }'; \
	  cat gate-pair.om batch-gate.om; } >$@
	@test "$$(grep -c '^fn tbObserve ' $@)" -eq 1
	@test "$$(grep -c '^fn qcAfter ' $@)" -eq 1
	@test "$$(grep -c '^fn qcRun ' $@)" -eq 1
	@test "$$(grep -c '^fn qcParse ' $@)" -eq 1

$(OUT)/gate-control.om: batch-gate.decl wire.decl gate-control.om gate-pair.om precision.om rounding.om tile.mk
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat wire.decl batch-gate.decl; \
	  sed -n '/^fn tpWord /,/^fn tpEqual /p' rounding.om | sed '$$d'; \
	  sed -n '/^fn rpBf /,/^fn rpF /p' precision.om | sed '$$d'; \
	  cat gate-pair.om gate-control.om; } >$@

$(OUT)/gate-report.om: $(OUT)/rounding-report.om batch-gate.decl gate-report.decl gate-pair.om precision.om rounding.om gate-report.om tile.mk
	@{ printf 'om2\n'; cat batch-gate.decl gate-report.decl; \
	  sed -e '1d' -e '/^fn main /,$$d' -e 's/^qfFetch qfKey job L 25 0$$/qfFetch qfKey job L 28 0/' $<; \
	  sed -n '/^fn tpWord /,/^fn tpEqual /p' rounding.om | sed '$$d'; \
	  sed -n '/^fn rpBf /,/^fn rpF /p' precision.om | sed '$$d'; \
	  echo 'fn qcFail status int to void'; echo 'exit status'; echo end; \
	  cat gate-pair.om gate-report.om; } >$@
	@test "$$(grep -c '^qfFetch qfKey job L 28 0$$' $@)" -eq 1

$(OUT)/gate-verify.om $(OUT)/gate-adverse.om: $(OUT)/%.om: $(REF) frames.decl $(REF_CODE) frames.om gate-replay.om %.om tile.mk
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out tile.mk,$^); } >$@
