# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Pure seeded OM-2 Omega GPU Engine (zero C, zero gcc, zero physics C dependency).
.PHONY: test-gpu-engine-compile test-gpu-engine test-gpu-engine-mutants test-gpu-engine-backend-compile test-gpu-engine-prod-build test-gpu-engine-sim test-gpu-engine-backend-mutants test-gpu-engine-gb10-compile gpu-engine-freestanding test-gpu-engine-freestanding test-gpu-serving-alloc test-codegen-freestanding test-gpu-fs-allowlist-control test-sha256-freestanding-parity test-gpu-session-platform test-gpu-session-mutants

test-gpu-engine-compile: $(OUT_DIR)/test_omega_gpu_engine_compile_om
	./$(OUT_DIR)/test_omega_gpu_engine_compile_om

test-gpu-engine: $(OUT_DIR)/test_omega_gpu_engine_om
	./$(OUT_DIR)/test_omega_gpu_engine_om

test-gpu-engine-mutants: seed/out/omc
	sh tools/gpu_engine_mutations.sh

test-gpu-engine-backend-compile: $(OUT_DIR)/test_omega_blackwell_engine_om
	@echo "test-gpu-engine-backend-compile: pure OM-2 src/omega_blackwell_engine.om compiled cleanly"

test-gpu-engine-prod-build:
	$(MAKE) build/omegatool

test-gpu-engine-sim: $(OUT_DIR)/test_omega_blackwell_engine_om
	./$(OUT_DIR)/test_omega_blackwell_engine_om

test-gpu-engine-backend-mutants: seed/out/omc
	sh tools/gpu_engine_backend_mutations.sh

test-gpu-engine-gb10-compile: $(OUT_DIR)/test_omega_gpu_engine_om
	@echo "test-gpu-engine-gb10-compile: pure OM-2 engine compiled cleanly"

build/gpu_serving_alloc_count_test: tests/gpu_om/gate_gpu_stage2_host.om seed/out/omc
	@mkdir -p build
	seed/out/omc < tests/gpu_om/gate_gpu_stage2_host.om > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

test-gpu-serving-alloc: test-gb10-gpu-2-host build/gpu_serving_alloc_count_test
	./build/gpu_serving_alloc_count_test --serving-alloc plain
	./build/gpu_serving_alloc_count_test --serving-alloc reserve
	./build/gpu_serving_alloc_count_test --serving-alloc bounds
	./build/gpu_serving_alloc_count_test --serving-alloc bounds-block
	./build/gpu_serving_alloc_count_test --serving-alloc rollback
	./build/gpu_serving_alloc_count_test --serving-alloc sweep
	./build/gpu_serving_alloc_count_test --serving-alloc pin
	./build/gpu_serving_alloc_count_test --serving-alloc seal-bare
	./build/gpu_serving_alloc_count_test --serving-alloc update
	@if ./build/gpu_serving_alloc_count_test --serving-alloc sweep-skip >build/gpu_serving_alloc_count_sweep_skip.log 2>&1; then echo "RED RUN PASSED: zero allocations over the row sweep do not need prepare + seal"; exit 1; fi
	@if [ "$$(grep -c "^FAIL" build/gpu_serving_alloc_count_sweep_skip.log)" -lt 1 ]; then echo "sweep-skip exited nonzero without a FAIL check"; exit 1; fi
	@if ./build/gpu_serving_alloc_count_test --serving-alloc reserve-skip >build/gpu_serving_alloc_count_skip.log 2>&1; then echo "RED RUN PASSED: zero-allocation assertion needs reservation call"; exit 1; fi
	@if [ "$$(grep -c "^FAIL" build/gpu_serving_alloc_count_skip.log)" -lt 1 ]; then echo "reserve-skip exited nonzero without a FAIL check"; exit 1; fi
	@echo "test-gpu-serving-alloc: PASS (pure OM-2, 9 green + 2 red controls)"

gpu-engine-freestanding: test-omega-codegen-freestanding-om test-sha256-freestanding-parity

test-gpu-engine-freestanding: $(OUT_DIR)/test_omega_gpu_engine_om $(OUT_DIR)/test_omega_gpu_platform_om
	./$(OUT_DIR)/test_omega_gpu_engine_om
	./$(OUT_DIR)/test_omega_gpu_platform_om

test-sha256-freestanding-parity: test-sha256-freestanding-parity-om

test-gpu-fs-allowlist-control: test-omega-codegen-freestanding-om

test-codegen-freestanding: test-omega-codegen-freestanding-om test-sha256-freestanding-parity

test-gpu-session-platform: $(OUT_DIR)/tr4_test_omega_gpu_session_platform_om $(OUT_DIR)/tr4_test_omega_gpu_platform_linux_om test-gpu-session-mutants
	./$(OUT_DIR)/tr4_test_omega_gpu_session_platform_om
	./$(OUT_DIR)/tr4_test_omega_gpu_platform_linux_om

GPU_SESSION_MUT_DIR = $(OUT_DIR)/gpu_session_mut
GPU_SESSION_OM_PRE = gpu/nvidia/native/nvrm/context.om om/gpu/bw_qmd.om om/gpu/bw_vecadd.om \
	src/omega_gpu_code_alloc.om src/omega_gpu_platform.om src/omega_gpu_platform_linux.om \
	src/omega_gpu_mem_cached.om src/omega_gpu_engine.om src/omega_blackwell_engine.om
GPU_SESSION_OM_POST = src/omega_gpu_fmt.om tests/test_omega_gpu_session_platform.om
test-gpu-session-mutants: seed/out/omc src/omega_gpu_session.om $(GPU_SESSION_OM_PRE) $(GPU_SESSION_OM_POST)
	@mkdir -p $(GPU_SESSION_MUT_DIR)
	@set -e; killed=0; \
	smut() { name=$$1; script=$$2; \
	  sed -e "$$script" src/omega_gpu_session.om > $(GPU_SESSION_MUT_DIR)/$$name.om; \
	  if cmp -s src/omega_gpu_session.om $(GPU_SESSION_MUT_DIR)/$$name.om; then echo "mutant $$name: pattern not found"; exit 1; fi; \
	  (printf 'om2\n'; sed -e '/^om2$$/d' -e 's/^export fn /fn /' $(GPU_SESSION_OM_PRE) $(GPU_SESSION_MUT_DIR)/$$name.om $(GPU_SESSION_OM_POST)) \
	    | seed/out/omc > $(GPU_SESSION_MUT_DIR)/$$name.tmp && chmod +x $(GPU_SESSION_MUT_DIR)/$$name.tmp && mv -f $(GPU_SESSION_MUT_DIR)/$$name.tmp $(GPU_SESSION_MUT_DIR)/$$name; \
	  if ./$(GPU_SESSION_MUT_DIR)/$$name > $(GPU_SESSION_MUT_DIR)/$$name.log 2>&1; then echo "mutant $$name SURVIVED"; exit 1; fi; \
	  echo "mutant $$name killed: $$(cat $(GPU_SESSION_MUT_DIR)/$$name.log)"; killed=$$((killed+1)); }; \
	smut release-when-latched '/^fn ogps_free /,/^end$$/ s|if ne get ogps_blocked 0 0|if false|'; \
	smut ignore-cancel 's|if ogps_take_cancel|if false|'; \
	smut no-latch-on-timeout 's|ogps_latch_uncertain ogps_e_timeout|ogps_set_error ogps_e_timeout|'; \
	smut stale-not-counted '/^fn ogps_free /,/^end$$/ s|put ogps_astats 4 add get ogps_astats 4 1|put ogps_astats 4 get ogps_astats 4|g'; \
	smut marker-not-polled '/^fn ogps_open /,/^end$$/ s|OGPS_RIGHTS_MARKER|OGPS_RIGHTS_DATA|'; \
	smut close-while-latched '/^fn ogps_close /,/^end$$/ { s|if and ne get ogps_open_flag 0 0 and eq get ogps_blocked 0 0 ne get ogps_plat_set 0 0|if and ne get ogps_open_flag 0 0 ne get ogps_plat_set 0 0|; s|if eq get ogps_blocked 0 0|if true|; }'; \
	smut recover-keeps-latch '/^fn ogps_recover /,/^end$$/ s|put ogps_blocked 0 0|put ogps_blocked 0 get ogps_blocked 0|'; \
	smut recover-without-close '/^fn ogps_recover /,/^end$$/ s|prc = ogpl_device_close get ogps_dev 0 get ogps_dev 1|prc = OGP_OK|'; \
	smut recover-when-not-latched '/^fn ogps_recover /,/^end$$/ s|latched = or ne get ogps_blocked 0 0 ne get ogps_mod_latched 0 0|latched = true|'; \
	smut recover-ignores-teardown-fault '/^fn ogps_recover /,/^end$$/ { s|if ne get ogps_mock_fail_close 0 0|if false|; s|if ne prc OGP_OK|if false|; }'; \
	smut recover-ignores-module-latch '/^fn ogps_recover /,/^end$$/ s|latched = or ne get ogps_blocked 0 0 ne get ogps_mod_latched 0 0|latched = ne get ogps_blocked 0 0|'; \
	echo "test-gpu-session-mutants: $$killed of 11 mutants killed"
