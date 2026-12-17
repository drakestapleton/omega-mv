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
