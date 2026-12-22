# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Host assembly only. The evaluator, measurement, arithmetic and tests are seeded Omega.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DELETE_ON_ERROR:
OUT ?= build
OMC ?= $(HOME)/.local/bin/omc
OMEGA := ../..
Q := $(OMEGA)/om/gpu/q36
D := $(Q)/decode
GPU := $(OMEGA)/gpu/nvidia/native
TILE := $(OMEGA)/gpu/tile
TARGETS := $(OMEGA)/seed/ng/target
QSTACK := $(TILE)/sha256_dyn.om $(TARGETS)/target_desc.om $(TARGETS)/chips_tsv.om $(TARGETS)/regalloc.om \
  $(TILE)/ir.om $(OMEGA)/om/encoder/bw_enc_sm121.om $(Q)/emit_fast.om $(Q)/emit_prefill.om $(Q)/head/emit_head.om $(TILE)/q36_ir.om
STACK := $(GPU)/nvrm/context.om $(GPU)/blackwell/vector.om $(GPU)/blackwell/launch.om $(GPU)/blackwell/batch.om $(QSTACK) $(Q)/arboris/prefetch.om
DEVICE_UNITS := capture bridge pulse factor
MANIFEST := $(TILE)/sm121_addresses.om $(TILE)/q36_manifest.om
PRECHECK := $(OUT)/preflight
ifeq ($(shell uname -s),Darwin)
PRECHECK := $(OUT)/preflight.mac
endif

# Same two production registries and Tile stack used by seed/build/gpucoord.om.
# Emission is host only. Re-run the guard even when an earlier executable exists.
.PHONY: preflight
preflight: $(PRECHECK)
	@"$(PRECHECK)" | cmp - $(OMEGA)/docs/evidence/q36-tile-t3-20261217/images.tsv
	@cd $(OMEGA) && "$(abspath $(PRECHECK))" --ir | cmp - docs/evidence/q36-tile-t3-20261217/graphs.tsv
$(addprefix $(OUT)/,$(DEVICE_UNITS)): | preflight
$(OUT)/preflight.om: $(QSTACK) $(MANIFEST) $(D)/decode_run.om $(D)/prefill_host.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(QSTACK) $(MANIFEST); \
	  sed -n '/^fn qdEmitAll to void$$/,/^fn /{ /^fn qdEmitAll to void$$/p; /^fn /!p; }' $(D)/decode_run.om; \
	  sed -n '/^fn qdPreEmitKernels to void$$/,/^fn /{ /^fn qdPreEmitKernels to void$$/p; /^fn /!p; }' $(D)/prefill_host.om; } >$@
	@test "$$(grep -c '^fn qdEmitAll to void$$' $@)" -eq 1
	@test "$$(grep -c '^fn qdPreEmitKernels to void$$' $@)" -eq 1

$(OUT)/capture.om: wire.decl capture.decl $(STACK) $(D)/decode_run.om $(D)/prefill_host.om wire.om capture.om stop.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat wire.decl capture.decl; sed '/^exit /{ h; s/^exit /qcFail /; p; g; }' $(STACK); cat stop.om; \
	sed -e '/^fn main to int$$/,$$d' -e 's/^fn qdPktEmitGy /fn qcRawEmitGy /' \
	    -e 's/^if not qdParityOK bestId$$/if not qcParity bestId/' -e '/^exit /{ h; s/^exit /qcFail /; p; g; }' $(D)/decode_run.om; \
	sed -e '/^exit /{ h; s/^exit /qcFail /; p; g; }' -e 's/^if le B 16$$/if and le B 16 qcSplit L/' \
	    -e 's/^if eq B QP_MAX_B$$/if and eq B QP_MAX_B eq get qcLive 0 0/' $(D)/prefill_host.om; \
	sed '/^exit /{ h; s/^exit /qcFail /; p; g; }' wire.om capture.om; } >$@
	@test "$$(grep -c '^if not qcParity bestId$$' $@)" -eq 1
	@test "$$(grep -c '^if and le B 16 qcSplit L$$' $@)" -eq 2
	@test "$$(grep -c '^if and eq B QP_MAX_B eq get qcLive 0 0$$' $@)" -eq 1
	@test "$$(grep -c '^fn qcRawEmitGy ' $@)" -eq 1
$(OUT)/%: $(OUT)/%.om
	@"$(OMC)" <$< >$@.tmp && chmod +x $@.tmp && mv $@.tmp $@
$(OUT)/%.mac: $(OUT)/%.om
	@{ printf 'target a64macos\n'; cat $<; } | "$(OMC)" >$@.tmp
	@chmod +x $@.tmp && codesign -f -s - $@.tmp && codesign -v $@.tmp && mv $@.tmp $@
.PRECIOUS: $(OUT)/%.om

COMMON := wire.decl report.decl
COMMON_CODE := wire.om report.om
FRAME := $(COMMON) frames.decl
FRAME_CODE := $(COMMON_CODE) frames.om
$(OUT)/compare.om: $(FRAME) compare.decl $(FRAME_CODE) compare.om moe.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(FRAME) compare.decl $(FRAME_CODE); sed '/^fn rmTop /,$$d' moe.om; cat compare.om; } >$@

$(OUT)/attention.om: $(FRAME) attention.decl $(FRAME_CODE) attention.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

SAFE := $(COMMON) tensor.decl
SAFE_CODE := $(COMMON_CODE) tensor.om
$(OUT)/index.om: $(SAFE) $(SAFE_CODE) index.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

$(OUT)/control.om: $(COMMON) precision.decl control.decl $(COMMON_CODE) precision.om control.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

$(OUT)/request.om: $(COMMON) request.decl $(COMMON_CODE) request.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

REF := $(SAFE) precision.decl reference.decl
REF_CODE := $(SAFE_CODE) precision.om linear.om
$(OUT)/projection.om: $(REF) $(REF_CODE) projection.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

$(OUT)/projectcheck.om: $(FRAME) compare.decl $(FRAME_CODE) compare.om projectcheck.om moe.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(FRAME) compare.decl $(FRAME_CODE); sed '/^fn rmTop /,$$d' moe.om; sed '/^fn main to int$$/,$$d' compare.om; cat projectcheck.om; } >$@

NETWORK := $(REF_CODE) gdn.om causal.om moe.om
$(OUT)/reference.om: $(REF) $(NETWORK) reference.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

$(OUT)/slice.om: $(REF) slice.decl $(NETWORK) reference.om slice.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(REF) slice.decl $(NETWORK); sed '/^fn main to int$$/,$$d' reference.om; cat slice.om; } >$@

$(OUT)/plan.om: $(COMMON) plan.decl $(COMMON_CODE) plan.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@
$(OUT)/select.om: $(FRAME) $(FRAME_CODE) select.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

JSON := $(OMEGA)/seed/json/json.om $(OMEGA)/seed/json/jsonw.om $(OMEGA)/seed/json/jsonf.om
$(OUT)/response.om: $(COMMON) response.decl $(JSON) $(COMMON_CODE) response.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(COMMON) response.decl; grep -h '^const ' $(JSON); \
	   sed '/^const /d' $(JSON); cat $(COMMON_CODE) response.om; } >$@

$(OUT)/headcheck.om: $(FRAME) tensor.decl headcheck.decl $(FRAME_CODE) tensor.om headcheck.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

$(OUT)/tokenize.om: $(COMMON) response.decl tokenize.decl $(JSON) $(COMMON_CODE) response.om tokenize.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(COMMON) response.decl tokenize.decl; grep -h '^const ' $(JSON); \
	   sed '/^const /d' $(JSON); cat $(COMMON_CODE); sed '/^fn jxOne /,$$d' response.om; cat tokenize.om; } >$@

$(OUT)/peer.om: $(COMMON) response.decl peer.decl $(JSON) $(COMMON_CODE) response.om moe.om linear.om peer.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(COMMON) response.decl peer.decl; grep -h '^const ' $(JSON); \
	   sed '/^const /d' $(JSON); cat $(COMMON_CODE); sed '/^fn main to int$$/,$$d' response.om; \
	   sed '/^fn rmTop /,$$d' moe.om; sed -n '/^fn rfFloats /,/^fn rfReadArgs /p' linear.om | sed '$$d'; cat peer.om; } >$@

NG_SHA := $(OMEGA)/seed/ng/sha256.om
$(OUT)/seal.om: $(FRAME) seal.decl $(NG_SHA) $(FRAME_CODE) seal.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

$(OUT)/routes.om: $(FRAME) routes.decl $(FRAME_CODE) moe.om routes.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(FRAME) routes.decl $(FRAME_CODE); sed '/^fn rmTop /,$$d' moe.om; cat routes.om; } >$@

# The intervention binary accepts a single job. Baseline capture is independently buildable.
$(OUT)/bridge.om: $(OUT)/capture.om bridge.decl bridge.om Makefile
	@{ printf 'om2\n'; cat bridge.decl; sed -e '1d' -e 's/^fn qcAfter /fn qbObserve /' \
	-e 's/^fn qcTestOne /fn qbOriginal /' -e 's/^fn qcRun /fn qbUnused /' \
	-e 's/^fn qcParse /fn qbBaseParse /' $<; \
	sed '/^exit /{ h; s/^exit /qcFail /; p; g; }' bridge.om; } >$@

$(OUT)/transfers.om: $(FRAME) $(FRAME_CODE) transfers.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

$(OUT)/fixture.om: $(FRAME) fixture.decl $(FRAME_CODE) fixture.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

$(OUT)/pulse.om: $(OUT)/bridge.om pulse.decl pulse.om Makefile
	@{ printf 'om2\n'; cat pulse.decl; sed -e '1d' -e 's/^qcAfter kid$$/qpAfter kid/' \
	  -e 's/^fn qcRun /fn qbRun /' -e 's/^if lt m 20000$$/if or lt m 20000 ge m 30000/' $<; sed '/^exit /{ h; s/^exit /qcFail /; p; g; }' pulse.om; } >$@
	@test "$$(grep -c '^qpAfter kid$$' $@)" -eq 1

$(OUT)/pulseplan.om: $(FRAME) pulseplan.decl $(FRAME_CODE) transfers.om pulseplan.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(FRAME) pulseplan.decl $(FRAME_CODE); sed '/^fn qtFollow /,$$d' transfers.om; cat pulseplan.om; } >$@

$(OUT)/pulsebits.om: bridge.decl pulse.om pulsebits.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat bridge.decl; sed '/^fn qpWrite /,$$d' pulse.om; cat pulsebits.om; } >$@

$(OUT)/rank.om: $(FRAME) compare.decl response.decl seal.decl rank.decl $(NG_SHA) $(JSON) $(FRAME_CODE) response.om compare.om rank.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(FRAME) compare.decl response.decl seal.decl rank.decl; grep -h '^const ' $(JSON); cat $(NG_SHA); \
	sed '/^const /d' $(JSON); cat $(FRAME_CODE); sed '/^fn main to int$$/,$$d' response.om; \
	sed -n '/^fn qmRank /,/^fn qmIds /p' compare.om | sed '$$d'; cat rank.om; } >$@

$(OUT)/align.om: $(FRAME) compare.decl response.decl seal.decl tensor.decl align.decl $(NG_SHA) $(JSON) $(FRAME_CODE) response.om tensor.om rank.om precision.om linear.om align.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(FRAME) compare.decl response.decl seal.decl tensor.decl align.decl; grep -h '^const ' $(JSON); cat $(NG_SHA); \
	sed '/^const /d' $(JSON); cat $(FRAME_CODE) tensor.om; sed '/^fn main to int$$/,$$d' response.om; \
	sed -n '/^fn rkPin /,/^fn rkReport /p' rank.om | sed '$$d'; \
	sed -n '/^fn rpBf /,/^fn rpF /p' precision.om | sed '$$d'; sed -n '/^fn rfB16 /,/^fn rfParams /p' linear.om | sed '$$d'; cat align.om; } >$@

$(OUT)/local.om: $(REF) frames.decl local.decl $(REF_CODE) frames.om moe.om local.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(REF) frames.decl local.decl $(REF_CODE) frames.om; sed '/^fn rmTop /,$$d' moe.om; cat local.om; } >$@

$(OUT)/factor.om: $(OUT)/bridge.om factor.decl factor.om Makefile
	@{ printf 'om2\n'; cat factor.decl; sed -e '1d' -e 's/^qcAfter kid$$/fxAfter kid/' \
	  -e 's/^fn qcRun /fn qbRun /' -e 's/^if lt m 20000$$/if or lt m 20000 ge m 60000/' $<; sed '/^exit /{ h; s/^exit /qcFail /; p; g; }' factor.om; } >$@
	@test "$$(grep -c '^fxAfter kid$$' $@)" -eq 1

$(OUT)/factorplan.om: $(FRAME) factorplan.decl $(FRAME_CODE) transfers.om precision.om factorplan.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(FRAME) factorplan.decl $(FRAME_CODE); sed '/^fn qtFollow /,$$d' transfers.om; \
	sed -n '/^fn rpBf /,/^fn rpF /p' precision.om | sed '$$d'; cat factorplan.om; } >$@

$(OUT)/hidden.om: $(COMMON) response.decl hidden.decl $(JSON) $(COMMON_CODE) response.om frames.om hidden.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(COMMON) response.decl hidden.decl; grep -h '^const ' $(JSON); \
	   sed '/^const /d' $(JSON); cat $(COMMON_CODE); sed '/^fn main to int$$/,$$d' response.om; \
	   sed '/^fn qfWidth /,$$d' frames.om; cat hidden.om; } >$@
$(OUT)/mockhidden.om: $(COMMON) $(COMMON_CODE) mockhidden.decl mockhidden.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(COMMON) mockhidden.decl $(COMMON_CODE) mockhidden.om; } >$@

$(OUT)/stream.om: $(COMMON) response.decl stream.decl $(JSON) $(COMMON_CODE) response.om stream.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(COMMON) response.decl stream.decl; grep -h '^const ' $(JSON); \
	   sed '/^const /d' $(JSON); cat $(COMMON_CODE); sed '/^fn jxF /,$$d' response.om; cat stream.om; } >$@

$(OUT)/records.om: $(COMMON) records.decl $(COMMON_CODE) records.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(filter-out Makefile,$^); } >$@

$(OUT)/modecheck.om: $(FRAME) modecheck.decl $(FRAME_CODE) modecheck.om select.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(FRAME) modecheck.decl $(FRAME_CODE); sed -n '/^fn qsNeeded /,/^fn qsPayload /p' select.om | sed '$$d'; cat modecheck.om; } >$@

$(OUT)/witness.om: $(FRAME) compare.decl seal.decl witness.decl $(NG_SHA) $(FRAME_CODE) compare.om rank.om moe.om witness.om Makefile
	@mkdir -p $(OUT)
	@{ printf 'om2\n'; cat $(FRAME) compare.decl seal.decl witness.decl $(NG_SHA) $(FRAME_CODE); sed '/^fn rmTop /,$$d' moe.om; \
	sed -n '/^fn qmRank /,/^fn qmIds /p' compare.om | sed '$$d'; sed '/^fn rkResponse /,$$d' rank.om; cat witness.om; } >$@
