# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Offline build. The CUDA stub resolves symbols only and is never packaged.
.DELETE_ON_ERROR:
.DEFAULT_GOAL := all
ifneq ($(wildcard common.om),)
COMMON := common.om
B ?= build
else
COMMON := ../../seed/build/common.om
B ?= ../../build/pascal-sm61
endif
OMC ?= $(or $(wildcard ../../seed/out/omc-x86_64),$(shell command -v omc),omc)
PTXAS ?= ptxas
NVDISASM ?= nvdisasm
CUDA_HOME ?= /usr/local/cuda
CUDA_LIB ?= $(or $(wildcard $(CUDA_HOME)/lib64/stubs/libcuda.so),-L/usr/lib/wsl/lib -l:libcuda.so.1)
DEVICE := $(B)/pascal-device
RUN := $(B)/omega-pascal
ARCHIVE := omega-pascal-sm61
COMMIT := $(shell if test -f SOURCE_COMMIT; then cat SOURCE_COMMIT; else git rev-parse HEAD 2>/dev/null || echo unversioned; fi)
STATE := $(shell if test -f SOURCE_COMMIT; then (cd .. && sha256sum --check --quiet SHA256SUMS >/dev/null 2>&1) || echo -dirty; elif test -n "$$(git status --porcelain 2>/dev/null)"; then echo -dirty; fi)
SOURCES := $(filter-out common.om,$(wildcard *.om))

.PHONY: all test host-test run kit FORCE
all: $(RUN)

$(B):
	mkdir -p "$@"

# Compose headed x86linux OM-2 programs. Never execute a refused compile.
define compile
	@{ printf '%s\n' 'target x86linux'; cat $(COMMON) $(filter-out $(COMMON) Makefile FORCE,$^); } > "$@.om"
	"$(OMC)" < "$@.om" > "$@"
	chmod 755 "$@"
endef

$(B)/emit: $(COMMON) kernels.om Makefile FORCE | $(B)
	$(compile)
$(B)/generate: $(COMMON) fixtures.om fixture-main.om Makefile FORCE | $(B)
	$(compile)
$(B)/plan: $(COMMON) fixtures.om abi.om device.om Makefile FORCE | $(B)
	$(compile)
$(B)/check-ptx: $(COMMON) fixtures.om check-ptx.om Makefile FORCE | $(B)
	$(compile)

$(B)/omega.ptx: $(B)/emit
	$< > "$@"
$(B)/fixtures.bin: $(B)/generate
	$< > "$@"
$(B)/device.s: $(B)/plan
	$< > "$@"

$(B)/omega.cubin: $(B)/omega.ptx
	$(PTXAS) -arch=sm_61 -O3 -v -o "$@" "$<"
# Passing .s directly to the linker would record a random cc*.o symbol.
$(B)/device.o: $(B)/device.s $(B)/omega.cubin $(B)/fixtures.bin
	$(CC) -c -Wa,-I$(B) -o "$@" "$<"
$(DEVICE): $(B)/device.o
	$(CC) -pie -Wl,-z,now,-z,relro -o "$@" "$<" $(CUDA_LIB)
$(B)/identity.om: $(DEVICE)
	@set -eu; omc=$$(command -v "$(OMC)"); { \
	  printf 'text revision "%s"\n' "$(COMMIT)$(STATE)"; \
	  printf 'text device_pin "%s"\n' "$$(sha256sum "$(DEVICE)" | cut -c1-64)"; \
	  printf 'text cubin_pin "%s"\n' "$$(sha256sum "$(B)/omega.cubin" | cut -c1-64)"; \
	  printf 'text compiler_pin "%s"\n' "$$(sha256sum "$$omc" | cut -c1-64)"; \
	} > "$@"
$(RUN): $(COMMON) $(B)/identity.om fixtures.om report.om process.om bench.om runner.om Makefile
	$(compile)

host-test: $(B)/omega.ptx $(B)/check-ptx $(B)/fixtures.bin
	$(B)/check-ptx $(B)/omega.ptx
	@set -eu; for mutation in 's/0x01010101/0x02020202/g' 's/0x20202020/0x21212121/g' \
	  's/%d1,292/%d1,290/g' 's/%f0,16,31/%f0,15,31/g' 's/setp.ge.u32/setp.lt.u32/' \
	  's/%r5,%r5,%r6,0;/%r5,%r5,%r6,1;/' 's/st.global.u32.*;/ret;/'; do \
	  sed "$$mutation" $(B)/omega.ptx > $(B)/mutant.ptx; rc=0; \
	  $(B)/check-ptx $(B)/mutant.ptx 2>$(B)/mutation.log || rc=$$?; \
	  test $$rc = 1 && grep -q '^FAIL host PTX subset' $(B)/mutation.log || exit 1; \
	done; echo 'PASS rejected all PTX mutations'
	@set -eu; grep -q '^[.]target sm_61$$' $(B)/omega.ptx; \
	  test "$$(sha256sum $(B)/fixtures.bin | cut -c1-64)" = "$$(awk -F'"' '/^text fixture_pin /{print $$2}' report.om)"

$(B)/check-bench: $(COMMON) $(B)/identity.om fixtures.om report.om process.om bench.om check-bench.om Makefile
	$(compile)

test: host-test $(RUN) $(B)/check-bench
	$(B)/check-bench
	$(NVDISASM) $(B)/omega.cubin > $(B)/omega.sass
	@set -eu; cd $(B); \
	  for k in dp4a_i8 q4_k_q8_k q6_k_q8_k; do \
	    sed -n "/^\\.text\\.omega_$$k:/,/^\\.text\\./p" omega.sass | grep -q 'IDP\.4A\.S8\.S8'; \
	  done; echo 'PASS verified native signed DP4A in three entries'; \
	  ./omega-pascal --host-only; \
	  rc=0; CUDA_VISIBLE_DEVICES='' ./omega-pascal > mask.log 2>&1 || rc=$$?; \
	  test $$rc = 3; grep -q BLOCKED_HARDWARE mask.log; \
	  rc=0; ./omega-pascal --unknown > usage.log 2>&1 || rc=$$?; test $$rc = 2; \
	  echo 'PASS host-only, empty mask and invalid option (GPU NOT_RUN)'

run: $(RUN)
	$(RUN)

# Source checkout only. Keep stage directories fresh and exclude all reports.
kit: test
	@test ! -f SOURCE_COMMIT && test -z "$(STATE)" && git rev-parse --verify HEAD >/dev/null || \
	  { echo 'Packaging requires a clean repository checkout.' >&2; exit 1; }
	@readelf -d $(DEVICE) > $(B)/dynamic.txt
	@grep -Fq '[libcuda.so.1]' $(B)/dynamic.txt && grep -Fq '[libc.so.6]' $(B)/dynamic.txt
	@test "$$(grep -c '(NEEDED)' $(B)/dynamic.txt)" = 2 && ! grep -Eq 'RPATH|RUNPATH' $(B)/dynamic.txt
	@set -eu; stage=$$(mktemp -d "$(B)/stage.XXXXXXXX"); root=$$stage/$(ARCHIVE); \
	  mkdir -p "$$root/src"; \
	  install -m755 $(RUN) $(DEVICE) "$$root/"; \
	  install -m644 $(B)/omega.ptx $(B)/omega.cubin README.md CHECKLIST.md VERIFICATION.md ../../LICENSE ../../NOTICE "$$root/"; \
	  install -m644 Makefile $(COMMON) $(SOURCES) "$$root/src/"; \
	  printf '%s\n' "$(COMMIT)" > "$$root/src/SOURCE_COMMIT"; \
	  (cd "$$root"; sha256sum CHECKLIST.md LICENSE NOTICE README.md VERIFICATION.md omega-pascal omega.cubin omega.ptx pascal-device src/* > SHA256SUMS); \
	  tar -C "$$stage" --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 --mode=u+rwX,go+rX \
	    -czf "$(B)/$(ARCHIVE).tar.gz" "$(ARCHIVE)"; \
	  cd "$(B)"; sha256sum "$(ARCHIVE).tar.gz" | tee "$(ARCHIVE).tar.gz.sha256"
