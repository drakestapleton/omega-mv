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

.PHONY: check-memory check-memory-ans check-memory-proof check-memory-guest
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
	@$(MAKE) --no-print-directory -f $(T)/omgc.mk OUT_DIR=$(D) check-memory-ans

check-memory-ans: $(MEM)/omemc.host $(MEM)/fixture.host $(MEM)/ordered.host $(D)/omc $(D)/omgc
	@set -eu; c="$(abspath $(D))"; cd $(MEM); \
	  ./fixture.host --structured 1024 256 128 > table; \
	  ./fixture.host --ids 1024 256 > ids; \
	  ./fixture.host --reverse 1024 256 > reverse; \
	  ./fixture.host --permuted 1024 256 > permuted; \
	  cat ids reverse permuted > requests; \
	  ./fixture.host --ids 1023 1 > before; ./fixture.host --ids 1280 1 > after; \
	  head -c 7 ids > short; : > empty; \
	  for mode in emit-ans-x86-elf emit-ans-x86 emit-ans-a64-elf emit-ans-a64 emit-ans-om emit-ans-unit scan-ans; do \
	    set -- --$$mode 1024 256 128; case $$mode in scan*) set -- "$$@" 128;; esac; \
	    $(ISOLATED) ./omemc.host "$$@" < table > $$mode; test -s $$mode; \
	    $(ISOLATED) ./ordered.host "$$@" < table > test.out; cmp $$mode test.out; \
	    for name in omc omgc; do \
	      $(ISOLATED) "$$c/$$name" --memory "$$@" < table > test.out; cmp $$mode test.out; \
	    done; \
	  done; \
	  $(MINSPECT) scan --strict --json emit-ans-om > generated-ans.scan; \
	  head -c 16384 table > afront; tail -c 16384 table > aback; \
	  $(ISOLATED) ./omemc.host --ans-object 0 128 128 256 < afront > aobj0; \
	  $(ISOLATED) ./omemc.host --ans-object 128 128 128 256 < aback > aobj1; \
	  $(ISOLATED) ./omemc.host --ans-object 0 256 128 256 < table > aobj2; \
	  for name in ordered.host; do \
	    $(ISOLATED) ./$$name --ans-object 0 128 128 256 < afront > test.out; cmp aobj0 test.out; \
	  done; \
	  for name in omc omgc; do \
	    $(ISOLATED) "$$c/$$name" --memory --ans-object 0 128 128 256 < afront > test.out; cmp aobj0 test.out; \
	  done; \
	  cat aobj0 aobj1 > aobjs; \
	  cat aobj0 aobj0 > adup; cat aobj1 aobj0 > aooo; cat aobjs short > aextra; \
	  cp aobj1 abad; b=$$(dd if=abad bs=1 skip=70 count=1 2>/dev/null | od -An -tu1 | tr -d ' '); \
	  printf "\\$$(printf '%03o' $$((b ^ 1)))" | dd of=abad bs=1 seek=70 count=1 conv=notrunc 2>/dev/null; \
	  cat aobj0 abad > acksum; \
	  for lmode in link-ans-x86 link-ans-a64; do \
	    $(ISOLATED) ./omemc.host --$$lmode 1024 256 128 < aobjs > $$lmode; test -s $$lmode; \
	    $(ISOLATED) ./ordered.host --$$lmode 1024 256 128 < aobjs > test.out; cmp $$lmode test.out; \
	    for name in omc omgc; do \
	      $(ISOLATED) "$$c/$$name" --memory --$$lmode 1024 256 128 < aobjs > test.out; cmp $$lmode test.out; \
	    done; \
	    for bf in aobj0 adup aooo acksum aextra; do \
	      rc=0; $(ISOLATED) "$$c/omgc" --memory --$$lmode 1024 256 128 < $$bf > refused || rc=$$?; test $$rc = 61; \
	    done; \
	  done; \
	  for f in '1024 256 128' '1 1 8' '17 31 264' '4294967265 31 128' '100 4096 8'; do \
	    set -- $$f; ./fixture.host --structured "$$@" > problem; \
	    ./fixture.host --ids "$$1" "$$2" > queries; \
	    $(ISOLATED) "$$c/omgc" --memory --emit-ans-om "$$@" < problem > gen-ans.om; \
	    { $(HOST_HEADER); cat gen-ans.om; } > prog-ans.om; \
	    $(ISOLATED) "$$c/omc" < prog-ans.om > run-ans.tmp; \
	    chmod 700 run-ans.tmp; $(SIGN) run-ans.tmp; mv run-ans.tmp run-ans.host; \
	    $(ISOLATED) ./run-ans.host < queries > reply; cmp problem reply; \
	    $(ISOLATED) ./run-ans.host < empty > reply; test ! -s reply; \
	    if test "$$1" = 1024; then \
	      for q in before after short; do \
	        rc=0; $(ISOLATED) ./run-ans.host < $$q > refused || rc=$$?; test $$rc = 2; test ! -s refused; \
	      done; \
	    fi; \
	    if test "$$(uname -m)" = x86_64; then \
	      $(ISOLATED) "$$c/omgc" --memory --emit-ans-x86-elf "$$@" < problem > run-ans.x86; \
	      chmod 700 run-ans.x86; \
	      $(ISOLATED) ./run-ans.x86 < queries > reply; cmp problem reply; \
	      $(ISOLATED) ./run-ans.x86 < empty > reply; test ! -s reply; \
	      if test "$$1" = 1024; then \
	        $(ISOLATED) ./run-ans.x86 < requests > r3; test "$$(wc -c < r3)" -eq 98304; \
	        head -c 32768 r3 | cmp - problem; \
	        for q in before after short; do \
	          rc=0; $(ISOLATED) ./run-ans.x86 < $$q > refused || rc=$$?; test $$rc = 2; test ! -s refused; \
	        done; \
	        cp run-ans.x86 tampered.x86; \
	        off=$$(($$(wc -c < tampered.x86) - 10)); \
	        b=$$(dd if=tampered.x86 bs=1 skip=$$off count=1 2>/dev/null | od -An -tu1 | tr -d ' '); \
	        printf "\\$$(printf '%03o' $$((b ^ 1)))" | dd of=tampered.x86 bs=1 seek=$$off count=1 conv=notrunc 2>/dev/null; \
	        chmod 700 tampered.x86; \
	        rc=0; $(ISOLATED) ./tampered.x86 < queries > refused || rc=$$?; test $$rc = 61; test ! -s refused; \
	      fi; \
	    fi; \
	    if test "$$(uname -m)" = aarch64; then \
	      $(ISOLATED) "$$c/omgc" --memory --emit-ans-a64-elf "$$@" < problem > run-ans.a64; \
	      chmod 700 run-ans.a64; \
	      $(ISOLATED) ./run-ans.a64 < queries > reply; cmp problem reply; \
	      $(ISOLATED) ./run-ans.a64 < empty > reply; test ! -s reply; \
	      if test "$$1" = 1024; then \
	        $(ISOLATED) ./run-ans.a64 < requests > r3; test "$$(wc -c < r3)" -eq 98304; \
	        head -c 32768 r3 | cmp - problem; \
	        for q in before after short; do \
	          rc=0; $(ISOLATED) ./run-ans.a64 < $$q > refused || rc=$$?; test $$rc = 2; test ! -s refused; \
	        done; \
	        cp run-ans.a64 tampered.a64; \
	        off=$$(($$(wc -c < tampered.a64) - 10)); \
	        b=$$(dd if=tampered.a64 bs=1 skip=$$off count=1 2>/dev/null | od -An -tu1 | tr -d ' '); \
	        printf "\\$$(printf '%03o' $$((b ^ 1)))" | dd of=tampered.a64 bs=1 seek=$$off count=1 conv=notrunc 2>/dev/null; \
	        chmod 700 tampered.a64; \
	        rc=0; $(ISOLATED) ./tampered.a64 < queries > refused || rc=$$?; test $$rc = 61; test ! -s refused; \
	      fi; \
	    elif command -v qemu-aarch64-static >/dev/null 2>&1; then \
	      $(ISOLATED) "$$c/omgc" --memory --emit-ans-a64-elf "$$@" < problem > run-ans.a64; \
	      chmod 700 run-ans.a64; \
	      qemu-aarch64-static ./run-ans.a64 < queries > reply; cmp problem reply; \
	      if test "$$1" = 1024; then \
	        qemu-aarch64-static ./run-ans.a64 < requests > r3; test "$$(wc -c < r3)" -eq 98304; \
	        head -c 32768 r3 | cmp - problem; \
	        for q in before after short; do \
	          rc=0; qemu-aarch64-static ./run-ans.a64 < $$q > refused || rc=$$?; test $$rc = 2; test ! -s refused; \
	        done; \
	        cp run-ans.a64 tampered.a64; \
	        off=$$(($$(wc -c < tampered.a64) - 10)); \
	        b=$$(dd if=tampered.a64 bs=1 skip=$$off count=1 2>/dev/null | od -An -tu1 | tr -d ' '); \
	        printf "\\$$(printf '%03o' $$((b ^ 1)))" | dd of=tampered.a64 bs=1 seek=$$off count=1 conv=notrunc 2>/dev/null; \
	        chmod 700 tampered.a64; \
	        rc=0; qemu-aarch64-static ./tampered.a64 < queries > refused || rc=$$?; test $$rc = 61; test ! -s refused; \
	      fi; \
	    fi; \
	  done; \
	  if test "$$(uname -m)" = x86_64; then \
	    for dist in structured fp8 sparse-fp8 hetero-fp8 ple-outlier; do \
	      ./fixture.host --$$dist 1024 256 128 > $$dist.tbl; \
	      raw=$$(wc -c < $$dist.tbl); \
	      mix=$$($(ISOLATED) "$$c/omc" --memory --scan-mix 1024 256 128 256 < $$dist.tbl | awk '{print $$7}'); \
	      ans=$$($(ISOLATED) "$$c/omc" --memory --scan-ans 1024 256 128 256 < $$dist.tbl | awk '{print $$7}'); \
	      test "$$ans" -lt "$$raw"; test "$$ans" -lt "$$mix"; \
	      $(ISOLATED) "$$c/omgc" --memory --emit-ans-x86-elf 1024 256 128 < $$dist.tbl > $$dist.x86; \
	      test "$$(wc -c < $$dist.x86)" -eq "$$ans"; \
	      chmod 700 $$dist.x86; \
	      $(ISOLATED) ./$$dist.x86 < ids > $$dist.out; cmp $$dist.tbl $$dist.out; \
	    done; \
	    cp link-ans-x86 link-ans.x86.run; chmod 700 link-ans.x86.run; \
	    $(ISOLATED) ./link-ans.x86.run < ids > reply; cmp table reply; \
	    cp link-ans-x86 link-dtamp.x86; off=$$(($$(wc -c < link-dtamp.x86) - 36)); \
	    b=$$(dd if=link-dtamp.x86 bs=1 skip=$$off count=1 2>/dev/null | od -An -tu1 | tr -d ' '); \
	    printf "\\$$(printf '%03o' $$((b ^ 1)))" | dd of=link-dtamp.x86 bs=1 seek=$$off count=1 conv=notrunc 2>/dev/null; \
	    chmod 700 link-dtamp.x86; \
	    rc=0; $(ISOLATED) ./link-dtamp.x86 < ids > refused || rc=$$?; test $$rc = 61; test ! -s refused; \
	    ./fixture.host --ple-outlier 5000 8192 128 > big.tbl; \
	    ./fixture.host --ids 5000 8192 > big.ids; \
	    : > big.objs; s=0; while test $$s -lt 32; do \
	      dd if=big.tbl bs=32768 skip=$$s count=1 2>/dev/null | $(ISOLATED) "$$c/omc" --memory --ans-object $$((s * 256)) 256 128 8192 >> big.objs; \
	      s=$$((s + 1)); \
	    done; \
	    $(ISOLATED) "$$c/omgc" --memory --link-ans-x86 5000 8192 128 < big.objs > big.x86; \
	    test "$$(wc -c < big.x86)" -lt "$$(wc -c < big.tbl)"; \
	    chmod 700 big.x86; \
	    $(ISOLATED) ./big.x86 < big.ids > big.out; cmp big.tbl big.out; \
	    if command -v qemu-aarch64-static >/dev/null 2>&1; then \
	      $(ISOLATED) "$$c/omgc" --memory --link-ans-a64 5000 8192 128 < big.objs > big.a64; \
	      test "$$(wc -c < big.a64)" -lt "$$(wc -c < big.tbl)"; \
	      chmod 700 big.a64; \
	      qemu-aarch64-static ./big.a64 < big.ids > big.a64.out; cmp big.tbl big.a64.out; \
	    fi; \
	  fi; \
	  if test "$$(uname -m)" = aarch64; then \
	    for dist in structured fp8 sparse-fp8 hetero-fp8 ple-outlier; do \
	      ./fixture.host --$$dist 1024 256 128 > $$dist.tbl; \
	      raw=$$(wc -c < $$dist.tbl); \
	      mix=$$($(ISOLATED) "$$c/omc" --memory --scan-mix 1024 256 128 256 < $$dist.tbl | awk '{print $$7}'); \
	      ans=$$($(ISOLATED) "$$c/omc" --memory --scan-ans 1024 256 128 256 < $$dist.tbl | awk '{print $$7}'); \
	      test "$$ans" -lt "$$raw"; test "$$ans" -lt "$$mix"; \
	      $(ISOLATED) "$$c/omgc" --memory --emit-ans-x86-elf 1024 256 128 < $$dist.tbl > $$dist.x86; \
	      test "$$(wc -c < $$dist.x86)" -eq "$$ans"; \
	      $(ISOLATED) "$$c/omgc" --memory --emit-ans-a64-elf 1024 256 128 < $$dist.tbl > $$dist.a64; \
	      test "$$(wc -c < $$dist.a64)" -lt "$$raw"; test "$$(wc -c < $$dist.a64)" -lt "$$mix"; \
	      chmod 700 $$dist.a64; \
	      $(ISOLATED) ./$$dist.a64 < ids > $$dist.out; cmp $$dist.tbl $$dist.out; \
	    done; \
	    cp link-ans-a64 link-ans.a64.run; chmod 700 link-ans.a64.run; \
	    $(ISOLATED) ./link-ans.a64.run < ids > reply; cmp table reply; \
	    cp link-ans-a64 link-dtamp.a64; off=$$(($$(wc -c < link-dtamp.a64) - 36)); \
	    b=$$(dd if=link-dtamp.a64 bs=1 skip=$$off count=1 2>/dev/null | od -An -tu1 | tr -d ' '); \
	    printf "\\$$(printf '%03o' $$((b ^ 1)))" | dd of=link-dtamp.a64 bs=1 seek=$$off count=1 conv=notrunc 2>/dev/null; \
	    chmod 700 link-dtamp.a64; \
	    rc=0; $(ISOLATED) ./link-dtamp.a64 < ids > refused || rc=$$?; test $$rc = 61; test ! -s refused; \
	    ./fixture.host --ple-outlier 5000 8192 128 > big.tbl; \
	    ./fixture.host --ids 5000 8192 > big.ids; \
	    : > big.objs; s=0; while test $$s -lt 32; do \
	      dd if=big.tbl bs=32768 skip=$$s count=1 2>/dev/null | $(ISOLATED) "$$c/omc" --memory --ans-object $$((s * 256)) 256 128 8192 >> big.objs; \
	      s=$$((s + 1)); \
	    done; \
	    $(ISOLATED) "$$c/omgc" --memory --link-ans-a64 5000 8192 128 < big.objs > big.a64; \
	    test "$$(wc -c < big.a64)" -lt "$$(wc -c < big.tbl)"; \
	    chmod 700 big.a64; \
	    $(ISOLATED) ./big.a64 < big.ids > big.a64.out; cmp big.tbl big.a64.out; \
	  fi; \
	  for f in '0 0 8' '0 4097 8' '4 1 19' '4294967295 2 8'; do \
	    rc=0; $(ISOLATED) "$$c/omc" --memory --emit-ans-x86-elf $$f < empty > refused 2> err || rc=$$?; \
	    test $$rc = 2; test ! -s refused; \
	  done; \
	  for f in short ids; do \
	    rc=0; $(ISOLATED) "$$c/omgc" --memory --emit-ans-x86-elf 1 1 8 < $$f > refused || rc=$$?; \
	    test $$rc = 61; test ! -s refused; \
	  done
	@echo 'PASS memory rANS v2 backend, 10 modes, strict OM-2 scan, 5 shapes, 5 distributions winning vs raw and mix, 8192-row multi-shard link (x86-64 + QEMU AArch64), tamper rc=61 and refusal controls'

MEM_PROOF_ROOT := deab310b22d4541cd9ba959cb6280bee6ebe7f3528c5cc9800a5e471091ab4fb
check-memory-proof:
	@set -eu; p=$$(mktemp -d /tmp/memc-proof.XXXXXX); trap 'rm -rf "$$p"' EXIT; \
	  $(L5_STORE) author proofs/memc/telescoping.evp "$$p/telescoping.omev2"; \
	  cmp proofs/memc/telescoping.omev2 "$$p/telescoping.omev2"; \
	  $(L5_KERNEL) --verify-v2 proofs/memc/telescoping.omev2 --no-axioms --require-root $(MEM_PROOF_ROOT); \
	  $(L5_STORE) author proofs/memc/telescoping_bad.evp "$$p/bad.omev2"; \
	  rc=0; $(L5_KERNEL) --verify-v2 "$$p/bad.omev2" --no-axioms > "$$p/bad.log" 2>&1 || rc=$$?; \
	  test "$$rc" = 76 && grep -qx 'OMEV02_KERNEL_V2_REJECT rc=76' "$$p/bad.log"; \
	  cp proofs/memc/telescoping.omev2 "$$p/tamper.omev2"; \
	  dd if="$$p/tamper.omev2" of="$$p/b" bs=1 skip=100 count=1 2>/dev/null; \
	  b=$$(od -An -tu1 "$$p/b" | tr -d ' '); \
	  printf "\\$$(printf '%03o' $$((b ^ 1)))" | dd of="$$p/tamper.omev2" bs=1 seek=100 count=1 conv=notrunc 2>/dev/null; \
	  rc=0; $(L5_KERNEL) --verify-v2 "$$p/tamper.omev2" --no-axioms > "$$p/tamper.log" 2>&1 || rc=$$?; \
	  test "$$rc" = 74 && grep -qx 'OMEV02_KERNEL_V2_REJECT rc=74' "$$p/tamper.log"
	@echo 'PASS memory telescoping OMEV02 proof (61 decls, zero axioms), bad theorem rejected rc=76, tamper rejected rc=74'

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
