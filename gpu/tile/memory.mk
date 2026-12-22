# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Synthetic data only. omemc is the independent standalone entry used by
# Spark. The installed compiler and the merged compiler both build it.
MEM := $(D)/memory
MS := train/forge/memc
MINSPECT ?= $(HOME)/.local/bin/omega-inspector
MEMCORE := $(shell grep '^raw train/forge/memc/' $(UNITS) | cut -d' ' -f2)
MLOCK := $(T)/memory.mk $(D)/omc $(UNITS) $(OMC)
MHDR := si/directives/om2.om
MTEST := omemc fixture enumerate q4-ple

$(MEM)/omemc.om: $(MHDR) $(MEMCORE) $(MS)/driver.om
$(MEM)/fixture.om: $(MHDR) $(MS)/io.om $(MS)/fixture.om
$(MEM)/q4-ple.om: $(MHDR) om/gpu/engine/config.om om/gpu/engine/safetensors.om $(MS)/io.om $(MS)/qwen4.om
$(MEM)/enumerate.om: $(MHDR) $(addprefix $(MS)/,io.om fit.om a64.om elf.om mix.om mix_a64.om enumerate.om)
$(addprefix $(MEM)/,$(addsuffix .om,$(MTEST))): $(MLOCK)
	@mkdir -p $(@D)
	cat $(filter %.om,$^) > $@
	$(MINSPECT) scan --json $@ > $@.scan
	$(OMC) < $@ > $@.pin
	$(ISOLATED) $(D)/omc < $@ > $@.elf
	cmp $@.pin $@.elf
	$(ISOLATED) $(D)/omgc --pack-native $@ > $@.omg
	$(ISOLATED) $(D)/omgc --native $@.omg > $@.packed
	cmp $@.elf $@.packed

# The standalone driver has declarations interleaved with function bodies.
# Use the standard composer for the ordered, strictly scanned comparison.
$(MEM)/ordered.om: $(MEM)/omemc.om $(COMPOSE)
	printf 'decls %s\n' $(MHDR) $(MEMCORE) $(MS)/driver.om > $@.units
	printf 'body %s\n' $(MHDR) $(MEMCORE) $(MS)/driver.om >> $@.units
	$(COMPOSE) --manifest $@.units --out $@
	$(MINSPECT) scan --strict --json $@ > $@.scan

$(MEM)/%.host: $(MEM)/%.om $(MLOCK)
	{ $(HOST_HEADER); cat $<; } > $@.om
	$(OMC) < $@.om > $@.pin
	$(ISOLATED) $(D)/omc < $@.om > $@.tmp
	cmp $@.pin $@.tmp
	chmod 700 $@.tmp
	$(SIGN) $@.tmp
	mv $@.tmp $@

.PHONY: check-memory check-memory-guest
check-unified: check-memory

check-memory: $(MEM)/omemc.host $(MEM)/fixture.host $(MEM)/enumerate.host $(MEM)/ordered.host $(MEM)/q4-ple.om
	@set -eu; c="$(abspath $(D))"; cd $(MEM); \
	  ./fixture.host --structured 1024 256 128 > table; \
	  ./fixture.host --ids 1024 256 > ids; \
	  ./fixture.host --reverse 1024 256 > reverse; \
	  ./fixture.host --permuted 1024 256 > permuted; \
	  cat ids reverse permuted > requests; \
	  ./fixture.host --ids 1023 1 > before; ./fixture.host --ids 1280 1 > after; \
	  head -c 7 ids > short; : > empty; \
	  for mode in emit-elf emit-a64 emit-om emit-unit emit-mix-elf emit-mix-a64 report scan scan-mix; do \
	    set -- --$$mode 1024 256 128; case $$mode in scan*) set -- "$$@" 128;; esac; \
	    $(ISOLATED) ./omemc.host "$$@" < table > $$mode; test -s $$mode; \
	    $(ISOLATED) ./ordered.host "$$@" < table > test.out; cmp $$mode test.out; \
	    for name in omc omgc; do \
	      $(ISOLATED) "$$c/$$name" --memory "$$@" < table > test.out; cmp $$mode test.out; \
	    done; \
	  done; \
	  $(MINSPECT) scan --strict --json emit-om > generated.scan; \
	  $(ISOLATED) "$$c/omgc" --pack-native emit-om > program.omg; \
	  $(ISOLATED) "$$c/omc" < program.omg > portable; \
	  "$(abspath $(OMC))" < emit-om > portable.pin; cmp portable portable.pin; \
	  ./enumerate.host 1024 256 128 64 < table > enum; \
	  ./enumerate.host 1024 256 128 64 --mix < table > enum-mix
	@set -eu; c="$(abspath $(D))"; cd $(MEM); \
	  dd if=table of=front bs=128 count=128 2>/dev/null; dd if=table of=back bs=128 skip=128 2>/dev/null; \
	  { cat front; head -c 128 back; } > part0; { cat back; head -c 128 front; } > part1; \
	  { cat table; head -c 128 table; } > part2; \
	  for span in '0 128 0' '128 128 1' '0 256 2'; do \
	    set -- $$span; i=$$3; set -- --mix-object "$$1" "$$2" 128 256 7; \
	    ./omemc.host "$$@" < part$$i > obj$$i; \
	    for name in omc omgc; do \
	      $(ISOLATED) "$$c/$$name" --memory "$$@" < part$$i > test.out; cmp obj$$i test.out; \
	    done; \
	  done; \
	  cat obj0 obj1 > objects; set -- --link-mix 1024 256 128; \
	  ./omemc.host "$$@" < objects > linked; \
	  $(ISOLATED) "$$c/omc" --memory "$$@" < objects > double; cmp linked double; \
	  $(ISOLATED) "$$c/omgc" --memory "$$@" < obj2 > single; cmp linked single; \
	  cat obj0 obj0 > duplicate; cat objects short > extra; \
	  for f in obj0 obj1 duplicate extra; do \
	    rc=0; $(ISOLATED) "$$c/omgc" --memory "$$@" < $$f > refused || rc=$$?; test $$rc = 61; \
	  done
	@set -eu; c="$(abspath $(D))"; cd $(MEM); \
	  for f in '1024 256 128' '1 1 8' '17 31 264' '4294967265 31 128' '100 4096 8'; do \
	    set -- $$f; ./fixture.host --structured "$$@" > problem; ./fixture.host --ids "$$1" "$$2" > queries; \
	    $(ISOLATED) "$$c/omgc" --memory --emit-om "$$@" < problem > generated; \
	    { $(HOST_HEADER); cat generated; } > program.om; \
	    $(ISOLATED) "$$c/omgc" --pack-native program.om > host.omg; \
	    $(ISOLATED) "$$c/omc" < host.omg > run.tmp; \
	    "$(abspath $(OMC))" < program.om > ref; cmp run.tmp ref; \
	    chmod 700 run.tmp; $(SIGN) run.tmp; mv run.tmp run.host; \
	    $(ISOLATED) ./run.host < queries > reply; cmp problem reply; \
	    if test "$$1" = 1024; then \
	      for q in before after short; do \
	        rc=0; $(ISOLATED) ./run.host < $$q > refused || rc=$$?; test $$rc = 2; test ! -s refused; \
	      done; \
	    fi; \
	  done; \
	  for f in '0 0 8' '0 4097 8' '4 1 19' '4294967295 2 8'; do \
	    rc=0; $(ISOLATED) "$$c/omc" --memory --emit-om $$f < empty > refused 2> err || rc=$$?; \
	    test $$rc = 2; test ! -s refused; \
	  done; \
	  for f in short ids; do \
	    rc=0; $(ISOLATED) "$$c/omgc" --memory --emit-om 1 1 8 < $$f > refused || rc=$$?; \
	    test $$rc = 61; test ! -s refused; \
	  done
	@echo 'PASS memory compiler, 11 modes, five exact portable runs, fragment joins and refusal controls'

$(MEM)/suite: tests/memory/guest.om $(MLOCK)
	@mkdir -p $(@D)
	$(MINSPECT) scan --strict --json $< > $@.scan
	$(OMC) < $< > $@.pin
	$(ISOLATED) $(D)/omc < $< > $@
	cmp $@.pin $@

check-memory-guest: check-memory $(MEM)/suite $(W)/init.host $(D)/omgc.om
	@test -s "$(ARM64_KERNEL)" || { echo 'Set ARM64_KERNEL to a local uncompressed Linux arm64 test Image'; exit 3; }
	@set -eu; d=$(MEM); r=$$d/root; mkdir -p $$r/dev $$r/proc; \
	  $(W)/init.host > $$r/init; $(OMC) < $(D)/omgc.om > $$r/omc; \
	  $(ISOLATED) $(D)/omc < $(D)/omgc.om > $$r/omgc; cmp $$r/omc $$r/omgc; \
	  files="suite emit-elf emit-mix-elf emit-om linked enum enum-mix portable objects requests table short before after empty"; \
	  for f in $$files; do cp $$d/$$f $$r/$$f; done; \
	  (cd $$r; chmod 700 init suite omc omgc emit-elf emit-mix-elf linked enum enum-mix portable; \
	   printf '%s\n' dev proc init omc omgc $$files | cpio -o -H newc) > $$d/initrd
	timeout 75 $(QEMU_ARM64) -machine virt -cpu max -accel tcg -m 1024M -smp 1 \
	  -nodefaults -no-user-config -nic none -nographic -no-reboot -monitor none -serial stdio \
	  -kernel "$(ARM64_KERNEL)" -initrd $(MEM)/initrd \
	  -append 'console=ttyAMA0 rdinit=/init panic=-1 quiet' < /dev/null > $(MEM)/serial.log 2>&1
	tr -d '\r' < $(MEM)/serial.log > $(MEM)/guest.log
	@! grep -E 'Kernel panic|MEMORY_GUEST FAIL' $(MEM)/guest.log
	@grep -Fx 'MEMORY_ARM64 PASS native compiler outputs and both link paths' $(MEM)/guest.log
	@test "$$(grep -c '^MEMORY_ROWS PASS' $(MEM)/guest.log)" = 4
	@grep -Fx 'MEMORY_GUEST PASS' $(MEM)/guest.log
	@echo 'PASS four memory programs, 768 IDs per program and 12 refusal cases on simulated AArch64 Linux. Physical GPU NOT_RUN.'
