# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Included from omgc.mk. The default tests use synthetic, public inputs.
G9T := tests/discovery/g9
G9SRC := $(T)/discovery/g9
G9OUT := $(D)/g9
G9SCAN ?= $(HOME)/.local/bin/omega-inspector
G9TARGET := $(if $(filter Darwin,$(HOST)),a64macos,$(if $(filter x86_64,$(shell uname -m)),x86linux,a64linux))
G9ORDERS := 0:7 1:508 2:1009
G9BASE := f9ff1ecb3b92405fda2d007c30fc7575058b252acd03589dc7110a8549db23b6
G9ROOT := 53913cb241ad81f68bc54194eaf0a523a7da037ab4b5364f851375ef4e97a2af
G9SCALE := 0ccd29d2fcff7380b6e960421d36e0bd233ceb58c34b0d0c40d209829cd7b094
G9SWAP := c9db04357b64b7aad89035408065c6aa1863c569b3ba68b48eb399f1ae0d8bab
G9WORK := 10066e906608a41605f1848691814b9a2abbe54d4fb39e76eb1b1cbe796da940

# f is an output stem. Compare unsigned images before host signing.
G9BUILD = $(ISOLATED) $(D)/omc < "$$f.om" > "$$f.raw"; \
  $(OMC) < "$$f.om" > "$$f.pin"; cmp "$$f.pin" "$$f.raw"; \
  cp "$$f.raw" "$$f.exe"; chmod 700 "$$f.exe"; $(SIGN) "$$f.exe"
G9PAIR = $(ISOLATED) $(D)/omgc --pair g9 $(G9TARGET) --sm121 < "$$p/training" > "$$p/execute.omg" 3> "$$p/verify.omg" 4> "$$p/orders.sass"; \
  $(ISOLATED) $(D)/omc --pair g9 $(G9TARGET) --sm121 < "$$p/training" > "$$p/execute.alt" 3> "$$p/verify.alt" 4> "$$p/orders.alt"; \
  cmp "$$p/orders.sass" "$$p/orders.alt"; \
  test "$$(shasum -a 256 "$$p/orders.sass" | cut -c1-64)" = "$(G9DIGEST)"; \
  shasum -a 256 "$$p/training" | cut -c1-64 > "$$p/id"; \
  for unit in execute verify; do f="$$p/$$unit"; cmp "$$f.alt" "$$f.omg"; \
    dd if="$$f.omg" of="$$f.om" bs=80 skip=1 2>/dev/null; $(G9BUILD); \
    $(ISOLATED) $(D)/omc < "$$f.omg" > "$$f.direct"; cmp "$$f.raw" "$$f.direct"; \
    $(ISOLATED) $(D)/omgc --native "$$f.omg" > "$$f.native"; cmp "$$f.raw" "$$f.native"; \
    $(ISOLATED) "$$f.exe" --check-image < "$$p/orders.sass" > "$$f.image-id"; cmp "$$p/id" "$$f.image-id"; \
    $(ISOLATED) "$$f.exe" --identity > "$$f.id"; cmp "$$p/id" "$$f.id"; \
  done

.PHONY: check-g9 check-g9-proof check-g9-targets check-g9-inspect
check-unified: check-g9

$(G9OUT)/fixture.exe: $(D)/omc $(G9T)/fixture.om $(T)/g9.mk
	@mkdir -p $(@D)
	@set -e; f=$(G9OUT)/fixture; { $(HOST_HEADER); cat $(G9T)/fixture.om; } > "$$f.om"; $(G9BUILD)

check-g9: $(G9OUT)/fixture.exe
	@set -eu; p=$(G9OUT); $(ISOLATED) "$$p/fixture.exe" 0 > "$$p/training"; $(G9PAIR); \
	  for pair in $(G9ORDERS); do j=$${pair%:*}; token=$${pair#*:}; \
	    $(ISOLATED) "$$p/execute.exe" $$j $$token > "$$p/reply$$j"; \
	    $(ISOLATED) "$$p/verify.exe" $$j $$token < "$$p/reply$$j" > "$$p/win$$j" 3> "$$p/stream$$j"; \
	    cmp "$$p/win0" "$$p/win$$j"; cmp "$$p/stream0" "$$p/stream$$j"; \
	    $(ISOLATED) "$$p/execute.exe" $$j $$token --packets > "$$p/w$$j" 3> "$$p/x$$j"; \
	  done; \
	  (cd "$$p"; shasum -a 256 -c "$(abspath $(G9T))/fixture.sha256"); \
	  $(ISOLATED) "$$p/execute.exe" --packet-series 0 7 1 508 2 1009 > "$$p/orders" 3> "$$p/cases"; \
	  cat "$$p/w0" "$$p/w1" "$$p/w2" | cmp - "$$p/orders"; \
	  cat "$$p/x0" "$$p/x1" "$$p/x2" | cmp - "$$p/cases"; \
	  $(ISOLATED) "$$p/execute.exe" --series 0 7 1 508 2 1009 > "$$p/replies"; \
	  cat "$$p/reply0" "$$p/reply1" "$$p/reply2" | cmp - "$$p/replies"; \
	  $(ISOLATED) "$$p/verify.exe" --time-series 0 7 1 508 2 1009 < "$$p/replies" > "$$p/wins" 3> "$$p/streams" 2> "$$p/series"; \
	  cat "$$p/win0" "$$p/win1" "$$p/win2" | cmp - "$$p/wins"; \
	  cat "$$p/stream0" "$$p/stream1" "$$p/stream2" | cmp - "$$p/streams"
	@set -eu; p=$(G9OUT); f="$$p/refuse"; \
	  { sed '/^fn main /,$$d' "$$p/verify.om"; cat $(G9T)/refuse.om; } > "$$f.om"; $(G9BUILD); \
	  $(ISOLATED) "$$f.exe" 0 < "$$p/reply0" > "$$p/good" 3> "$$p/good.bin"; \
	  cmp "$$p/good" "$$p/win0"; cmp "$$p/good.bin" "$$p/stream0"; \
	  for fault in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18; do \
	    rc=0; $(ISOLATED) "$$f.exe" $$fault < "$$p/reply0" > "$$p/bad" 3> "$$p/bad.bin" || rc=$$?; \
	    test $$rc = 65; test ! -s "$$p/bad"; test ! -s "$$p/bad.bin"; \
	  done; \
	  for args in "0 8" "1 7" "3 7" "0 1024" "0 -1" "--series 0 7 1 7" "--series 0 7 1 3" "--series 0 7 1"; do \
	    rc=0; $(ISOLATED) "$$p/verify.exe" $$args < "$$p/reply0" > "$$p/bad" 3> "$$p/bad.bin" || rc=$$?; \
	    test $$rc = 65; test ! -s "$$p/bad"; test ! -s "$$p/bad.bin"; \
	  done; \
	  rc=0; $(ISOLATED) "$$p/verify.exe" --series 0 7 1 509 2 1009 < "$$p/replies" > "$$p/good" 3> "$$p/good.bin" || rc=$$?; \
	  test $$rc = 65; cmp "$$p/good" "$$p/win0"; cmp "$$p/good.bin" "$$p/stream0"; \
	  head -c 3350015 "$$p/reply0" > "$$p/short"; \
	  for bad in short replies; do \
	    rc=0; "$$p/verify.exe" 0 7 < "$$p/$$bad" > "$$p/bad" 3> "$$p/bad.bin" || rc=$$?; \
	    test $$rc = 65; test ! -s "$$p/bad"; test ! -s "$$p/bad.bin"; \
	  done
	@set -eu; p=$(G9OUT); \
	  head -n 3869 "$$p/training" > "$$p/short.tsv"; \
	  { cat "$$p/training"; printf '\n'; } > "$$p/long.tsv"; \
	  sed '1s/^0/00/' "$$p/training" > "$$p/leading.tsv"; \
	  sed '1s/3000.1.1.2.0$$/3000	0	1	2	0/' "$$p/training" > "$$p/free.tsv"; \
	  sed '1s/3000/99999/' "$$p/training" > "$$p/limit.tsv"; \
	  sed '1s/3000.1.1.2.0$$/3000	1	4	2	0/' "$$p/training" > "$$p/grade.tsv"; \
	  for kind in short long leading free limit grade; do \
	    rc=0; $(ISOLATED) $(D)/omgc --pair g9 $(G9TARGET) < "$$p/$$kind.tsv" > "$$p/bad" 3> "$$p/bad.bin" 2> "$$p/error" || rc=$$?; \
	    test $$rc = 65; test ! -s "$$p/bad"; test ! -s "$$p/bad.bin"; \
	  done; \
	  rc=0; $(ISOLATED) $(D)/omgc --pair g9 invalid < "$$p/training" > "$$p/bad" 3> "$$p/bad.bin" 2> "$$p/error" || rc=$$?; \
	  test $$rc = 2; test ! -s "$$p/bad"; test ! -s "$$p/bad.bin"; \
	  rc=0; $(ISOLATED) $(D)/omgc --pair g9 $(G9TARGET) < "$$p/training" > "$$p/bad" 3>&- 2> "$$p/error" || rc=$$?; \
	  test $$rc = 3; test ! -s "$$p/bad"; grep -q 'two writable outputs' "$$p/error"
	@echo 'PASS G9, two independent algorithms, three orders, streaming, 18 injected faults and malformed controls'

check-g9-targets: check-g9
	@set -eu; p=$(G9OUT); for target in a64macos a64linux x86linux; do \
	  $(ISOLATED) $(D)/omgc --pair g9 $$target < "$$p/training" > "$$p/execute.$$target.omg" 3> "$$p/verify.$$target.omg"; \
	  for u in execute verify; do f="$$p/$$u.$$target"; \
	    dd if="$$f.omg" of="$$f.om" bs=80 skip=1 2>/dev/null; \
	    $(OMC) < "$$f.om" > "$$f.pin"; $(ISOLATED) $(D)/omc < "$$f.omg" > "$$f.raw"; cmp "$$f.pin" "$$f.raw"; \
	    $(ISOLATED) $(D)/omgc --native "$$f.omg" > "$$f.direct"; cmp "$$f.raw" "$$f.direct"; \
	  done; \
	done
	@echo 'PASS G9 paired native emission for a64macos a64linux x86linux'

check-g9-inspect: check-g9
	@set -e; for u in fixture execute verify refuse; do \
	  $(G9SCAN) scan $(G9OUT)/$$u.om --strict --json > $(G9OUT)/$$u.scan; \
	done
	@echo 'PASS G9 strict inspector'

check-g9-proof:
	@set -e; mkdir -p $(G9OUT); p=$$(mktemp -d "$(G9OUT)/proof.XXXXXX"); \
	  $(L5_STORE) author "$(L5_EV_DIR)/specs/native/induction.evp" "$$p/nat"; \
	  $(L5_STORE) author "$(L5_EV_DIR)/specs/native/arithmetic.evp" "$$p/base" "$$p/nat"; \
	  $(L5_KERNEL) --verify-v2 "$$p/base" --no-axioms --require-root $(G9BASE); \
	  $(L5_STORE) author proofs/g9/residual.evp "$$p/residual" "$$p/base"; \
	  cmp "$$p/residual" proofs/g9/residual.omev2; \
	  $(L5_KERNEL) --verify-v2 proofs/g9/residual.omev2 --no-axioms --require-root $(G9ROOT); \
	  $(L5_STORE) goals "$$p/residual" > "$$p/goals"; \
	  grep -Fx 'goal G9.swapMiss $(G9SWAP)' "$$p/goals"; \
	  grep -Fx 'goal G9.scaledQuotient $(G9SCALE)' "$$p/goals"; \
	  grep -Fx 'goal G9.workTelescopes $(G9WORK)' "$$p/goals"; \
	  sed '/^  (forall fee Nat (Eq@1 Nat (G9.spend 0 fee) 0))/s/fee) 0))/fee) 1))/' proofs/g9/residual.evp > "$$p/broken.evp"; \
	  $(L5_STORE) author "$$p/broken.evp" "$$p/broken" "$$p/base"; \
	  rc=0; $(L5_KERNEL) --verify-v2 "$$p/broken" --no-axioms || rc=$$?; test $$rc = 76
	@echo 'PASS G9 residual allowance, zero axioms, broken exhaustion theorem rejected'

# Use the same diskless Linux init as SI2. No shared folders, monitor, or NIC.
.PHONY: check-g9-guest
$(G9OUT)/guest.elf: $(G9T)/guest.om $(D)/omc $(T)/g9.mk
	@mkdir -p $(@D)
	@set -e; f=$(G9OUT)/guest; { printf 'target a64linux\n'; cat $<; } > "$$f.om"; \
	  $(ISOLATED) $(D)/omc < "$$f.om" > "$$f.elf"; $(OMC) < "$$f.om" > "$$f.pin"; cmp "$$f.pin" "$$f.elf"; \
	  $(G9SCAN) scan "$$f.om" --strict --json > "$$f.scan"

define G9GUEST
test -s "$(ARM64_KERNEL)" || { echo 'Set ARM64_KERNEL to a local Linux arm64 Image with initramfs, procfs and PL011'; exit 3; }; \
  root="$$p/root"; mkdir -p "$$root/proc" "$$root/dev"; \
  $(ISOLATED) $(W)/init.host > "$$root/init"; cp $(G9OUT)/guest.elf "$$root/suite"; \
  cp "$$p/execute.a64linux.raw" "$$root/execute"; cp "$$p/verify.a64linux.raw" "$$root/verify"; \
  chmod 700 "$$root/init" "$$root/suite" "$$root/execute" "$$root/verify"; \
  cp "$$p/reply2" "$$root/expected"; cat "$$p/stream2" "$$p/win2" > "$$root/gold"; \
  (cd "$$root" && printf '%s\n' dev proc init suite execute verify expected gold | cpio -o -H newc) > "$$p/initrd"; \
  timeout 30 $(QEMU_ARM64) -machine virt -cpu max -accel tcg -m 512M -smp 1 \
    -nodefaults -no-user-config -nic none -nographic -no-reboot -monitor none -serial stdio \
    -kernel "$(ARM64_KERNEL)" -initrd "$$p/initrd" \
    -append 'console=ttyAMA0 rdinit=/init panic=-1 quiet' < /dev/null > "$$p/serial.log" 2>&1; \
  tr -d '\r' < "$$p/serial.log" > "$$p/guest.log"; \
  if grep -E 'Kernel panic|G9_GUEST FAIL' "$$p/guest.log"; then exit 1; fi; \
  grep -Fx 'G9_GUEST PASS pairs=418752 decisions=8 stale=65' "$$p/guest.log"
endef

check-g9-guest: check-g9-targets $(G9OUT)/guest.elf $(W)/init.host
	@set -eu; p=$(G9OUT); $(G9GUEST)

# Owner-only optional replay. G9_DATA points at a local archive, never a
# remote URL. All specialized programs and outputs stay in a fresh private
# subdirectory of that archive, outside the source checkout.
G9_DATA ?=
G9_PRIVATE_MANIFEST := $(abspath $(G9T)/archive.sha256)
define G9PRIVATE
test -n "$(G9_DATA)" || { echo 'Set G9_DATA to the local G9 archive directory'; exit 3; }; \
  umask 077; data="$(abspath $(G9_DATA))"; src="$$data/inputs/batches"; matrix="$$data/inputs/matrix"; \
  value="$$data/archive/value"; timed="$$data/archive/timed"; \
  (cd "$$data"; shasum -a 256 -c "$(G9_PRIVATE_MANIFEST)"); \
  mkdir -p "$$data/verify"; p=$$(mktemp -d "$$data/verify/discovery.XXXXXX"); echo "Private G9 replay $$p"; \
  (cd "$$data/archive"; grep -E '  (value|timed)/' all.sha256 > "$$p/selected.sha256"; \
    test "$$(wc -l < "$$p/selected.sha256")" -eq 36; shasum -a 256 -c "$$p/selected.sha256" > "$$p/value.log"); \
  (cd "$$matrix"; shasum -a 256 -c schedule.sha256 > "$$p/matrix.log"); \
  test "$$(wc -l < "$$p/matrix.log")" -eq 18; \
  cp "$$src/ref/training" "$$p/training"; $(G9PAIR); \
  for unit in execute verify; do $(G9SCAN) scan "$$p/$$unit.om" --strict --json > "$$p/$$unit.scan"; done
endef

define G9ORACLE
for unit in reference host; do f="$$p/$$unit"; \
    { $(HOST_HEADER); cat "$$src/$$unit.om"; } > "$$f.om"; $(G9BUILD); \
  done; \
  for scope in 0 1 2 3; do $(ISOLATED) "$$p/reference.exe" $$scope < "$$p/training"; done > "$$p/enumerated"; \
  cmp "$$p/enumerated" "$$src/oracle"; \
  for pair in $(G9ORDERS); do j=$${pair%:*}; ep=$${pair#*:}; \
    cmp "$$matrix/y$$j" "$$value/reply$$j"; cmp "$$matrix/stream$$j" "$$value/stream$$j"; cmp "$$matrix/win$$j" "$$value/win$$j"; \
    $(ISOLATED) "$$p/host.exe" $$j 1 $$ep < "$$p/training" 7< "$$value/reply$$j" \
      8> "$$p/count$$j" 3> "$$p/original$$j" > "$$p/choices$$j"; \
    cmp "$$p/count$$j" "$$value/count$$j"; cmp "$$p/original$$j" "$$p/enumerated"; cmp "$$p/choices$$j" "$$value/win$$j"; \
    $(ISOLATED) "$$p/execute.exe" $$j $$ep --packets > "$$p/w$$j" 3> "$$p/x$$j"; \
    cmp "$$p/w$$j" "$$matrix/w$$j"; cmp "$$p/x$$j" "$$matrix/x$$j"; \
    $(ISOLATED) "$$p/execute.exe" $$j $$ep > "$$p/reply$$j"; cmp "$$p/reply$$j" "$$value/reply$$j"; \
    $(ISOLATED) "$$p/verify.exe" $$j $$ep --measure < "$$value/reply$$j" > "$$p/win$$j" 3> "$$p/stream$$j" 2> "$$p/times$$j"; \
    cmp "$$p/stream$$j" "$$p/enumerated"; cmp "$$p/stream$$j" "$$value/stream$$j"; cmp "$$p/win$$j" "$$value/win$$j"; \
    rc=0; $(ISOLATED) "$$p/verify.exe" $$j 0 < "$$value/reply$$j" > "$$p/reject" 3> "$$p/reject.bin" || rc=$$?; \
    test $$rc = 65; test ! -s "$$p/reject"; test ! -s "$$p/reject.bin"; \
  done; \
  echo 'PASS all 3 archived responses, 1256256 pairs, independent enumerator, 3 stale controls'
endef

# Build the measurement units with the original host as the reference.
# The paired runner imports the actual generated plan. It first compares
# every case, menu and scope size against the original parser.
define G9EXPERIMENT
for unit in budget bench statistics series; do f="$$p/$$unit"; \
    sed '/^fn main /,$$d' "$$src/host.om" > "$$f.parts"; \
    if test "$$unit" = bench; then \
      sed -n '/^fn g9_init /,/^end/p' "$$p/verify.om" >> "$$f.parts"; \
      cat $(G9SRC)/residual.om >> "$$f.parts"; sed '/^fn main /,$$d' $(G9SRC)/checker.om >> "$$f.parts"; \
    fi; \
    if test "$$unit" = series; then sed '/^fn main /,$$d' $(G9T)/statistics.om >> "$$f.parts"; fi; \
    cat $(G9T)/$$unit.om >> "$$f.parts"; \
    { $(HOST_HEADER); sed -En '1p; /^(const|global|text) /p' "$$f.parts"; \
      sed -E '1d; /^(const|global|text) /d' "$$f.parts"; } > "$$f.om"; \
    $(G9BUILD); $(G9SCAN) scan "$$f.om" --strict --json > "$$f.scan"; \
  done; \
  $(ISOLATED) "$$p/budget.exe" < "$$timed/fields" > "$$p/budget.tsv"; \
  for pair in $(G9ORDERS); do j=$${pair%:*}; ep=$${pair#*:}; \
    $(ISOLATED) "$$p/bench.exe" $$j $$ep < "$$p/training" 7< "$$value/reply$$j" \
      > "$$p/bench.win$$j" 3> "$$p/bench.stream$$j" 2> "$$p/bench.time$$j"; \
    cmp "$$p/bench.win$$j" "$$value/win$$j"; cmp "$$p/bench.stream$$j" "$$p/enumerated"; \
  done; \
  { tail -n 1 "$$p/budget.tsv"; cat "$$p/bench.time0" "$$p/bench.time1" "$$p/bench.time2" \
    "$$p/times0" "$$p/times1" "$$p/times2"; } > "$$p/study.tsv"; \
  $(ISOLATED) "$$p/statistics.exe" < "$$p/study.tsv" > "$$p/statistics.tsv"; \
  head -n 56 "$$timed/fields" > "$$p/short.fields"; \
  rc=0; $(ISOLATED) "$$p/budget.exe" < "$$p/short.fields" > "$$p/reject" 2> "$$p/short.err" || rc=$$?; \
  test $$rc != 0; test ! -s "$$p/reject"; \
  sed '2s/^0/1/' "$$p/study.tsv" > "$$p/bad.study"; \
  rc=0; $(ISOLATED) "$$p/statistics.exe" < "$$p/bad.study" > "$$p/reject" || rc=$$?; \
  test $$rc = 65; test ! -s "$$p/reject"; \
  cat "$$p/budget.tsv"; sed -n '1p;2p;7p;12p;16p' "$$p/statistics.tsv"
endef

# Feed the exact 57 historical schedules to the CPU scorer, with fresh
# tokens. The checker consumes a new reply each time. Drain checks each
# complete canonical stream and does not retain the 57 copies.
define G9SERIES
args=$$(cut -f2,3 "$$timed/fields"); \
  { $(ISOLATED) "$$p/execute.exe" --series $$args && touch "$$p/producer.ok"; } | \
  { $(ISOLATED) "$$p/verify.exe" --time-series $$args 3>&1 > "$$p/decisions" 2> "$$p/series.time" && touch "$$p/checker.ok"; } | \
    $(ISOLATED) $(G9OUT)/drain.exe 3< "$$src/oracle"; \
  test -f "$$p/producer.ok"; test -f "$$p/checker.ok"; cmp "$$p/decisions" "$$timed/wins"; \
  cat "$$timed/fields" "$$p/series.time" | $(ISOLATED) "$$p/series.exe" > "$$p/series.tsv"; \
  sed -n '1p;2p;7p;11p' "$$p/series.tsv"; \
  echo 'PASS CPU replay of 57 schedules, 57 complete canonical streams, 456 decisions. Live GPU NOT_RUN.'
endef

.PHONY: check-g9-archive check-g9-archive-guest
$(G9OUT)/drain.exe: $(G9T)/drain.om $(D)/omc $(T)/g9.mk
	@mkdir -p $(@D)
	@set -eu; f=$(G9OUT)/drain; { $(HOST_HEADER); cat $<; } > "$$f.om"; $(G9BUILD); \
	  $(G9SCAN) scan "$$f.om" --strict --json > "$$f.scan"

check-g9-archive: $(G9OUT)/drain.exe $(G9OUT)/warp.exe
	@set -eu; $(G9PRIVATE); $(G9ORACLE); $(G9EXPERIMENT); $(G9SERIES); $(G9WARP_RUN)

check-g9-archive-guest: $(G9OUT)/guest.elf $(W)/init.host
	@set -eu; $(G9PRIVATE); \
	  $(ISOLATED) $(D)/omgc --pair g9 a64linux < "$$p/training" > "$$p/execute.elf.omg" 3> "$$p/verify.elf.omg"; \
	  for unit in execute verify; do f="$$p/$$unit"; \
	    $(ISOLATED) $(D)/omc < "$$f.elf.omg" > "$$f.a64linux.raw"; \
	    dd if="$$f.elf.omg" bs=80 skip=1 2>/dev/null | $(OMC) > "$$f.a64linux.pin"; cmp "$$f.a64linux.pin" "$$f.a64linux.raw"; \
	  done; \
	  cp "$$value/reply2" "$$p/reply2"; cp "$$value/stream2" "$$p/stream2"; cp "$$value/win2" "$$p/win2"; \
	  cmp "$$p/stream2" "$$src/oracle"; $(G9GUEST)

# This model decodes the raw words independently of the compiler IR.
# It has three synthetic mappings. No device node or native launch path.
G9WARP := $(G9T)/warp_io.om $(T)/sha256_dyn.om $(T)/sm121_addresses.om \
          $(T)/discovery/decode.om $(T)/discovery/warp.om
G9DIGEST := 44731cea157492af5d2d8ff76930d2e143d51004d57fc1b182cf9a5dbaf7157e
$(G9OUT)/warp.exe: $(G9WARP) $(COMPOSE) $(D)/omc $(T)/g9.mk
	@mkdir -p $(@D)
	@set -eu; f=$(G9OUT)/warp; \
	  printf 'decls %s\n' $(G9WARP) > "$$f.units"; printf 'body %s\n' $(G9WARP) >> "$$f.units"; \
	  $(COMPOSE) --manifest "$$f.units" --out "$$f.source"; \
	  { $(HOST_HEADER); cat "$$f.source"; } > "$$f.om"; $(G9BUILD); \
	  $(G9SCAN) scan "$$f.om" --strict --json > "$$f.scan"

$(G9OUT)/quotient.exe: $(G9OUT)/warp.exe $(G9T)/quotient.om
	@set -eu; f=$(G9OUT)/quotient; \
	  { sed '/^fn main /,$$d' $(G9OUT)/warp.om; cat $(G9T)/quotient.om; } > "$$f.om"; \
	  $(G9BUILD); $(G9SCAN) scan "$$f.om" --strict --json > "$$f.scan"

define G9WARP_RUN
for j in 0 1 2; do \
    timeout 65 $(ISOLATED) $(G9OUT)/warp.exe 0 418752 < "$$p/orders.sass" 3< "$$p/w$$j" 4< "$$p/x$$j" > "$$p/sim$$j"; \
    cmp "$$p/sim$$j" "$$p/reply$$j"; \
  done; \
  echo 'PASS G9 decoded SM121 simulation, all 1256256 pairs. Hardware NOT_RUN.'
endef

.PHONY: check-g9-sm121 check-g9-warp
check-g9-sm121: check-g9 $(G9OUT)/quotient.exe
	@set -eu; p=$(G9OUT); \
	  $(ISOLATED) "$$p/quotient.exe" < "$$p/orders.sass"; \
	  $(ISOLATED) "$$p/warp.exe" 0 128 < "$$p/orders.sass" 3< "$$p/w0" 4< "$$p/x0" > "$$p/prefix"; \
	  head -c 1024 "$$p/reply0" | cmp - "$$p/prefix"; \
	  for off in 4 24 108 143 164 261 273 320 523 540 628 1672 1937 1949 1985 2000 2047; do \
	    cp "$$p/orders.sass" "$$p/mutant.sass"; \
	    printf '\125' | dd of="$$p/mutant.sass" bs=1 seek=$$off conv=notrunc 2>/dev/null; \
	    rc=0; $(ISOLATED) "$$p/warp.exe" 0 4 < "$$p/mutant.sass" 3< "$$p/w0" 4< "$$p/x0" > "$$p/denied" || rc=$$?; \
	    test $$rc = 65; test ! -s "$$p/denied"; \
	    rc=0; $(ISOLATED) "$$p/verify.exe" --check-image < "$$p/mutant.sass" > "$$p/denied" || rc=$$?; \
	    test $$rc = 65; test ! -s "$$p/denied"; \
	  done; \
	  cp "$$p/orders.sass" "$$p/wrong.sass"; \
	  printf '\000\000\000\000' | dd of="$$p/wrong.sass" bs=1 seek=1556 conv=notrunc 2>/dev/null; \
	  $(ISOLATED) "$$p/warp.exe" 0 128 < "$$p/wrong.sass" 3< "$$p/w0" 4< "$$p/x0" > "$$p/changed"; \
	  if cmp -s "$$p/prefix" "$$p/changed"; then exit 1; fi; \
	  rc=0; $(ISOLATED) "$$p/quotient.exe" < "$$p/wrong.sass" || rc=$$?; test $$rc = 65; \
	  rc=0; $(ISOLATED) "$$p/verify.exe" --check-image < "$$p/wrong.sass" > "$$p/denied" || rc=$$?; \
	  test $$rc = 65; test ! -s "$$p/denied"; \
	  rc=0; $(ISOLATED) $(D)/omc --pair g9 $(G9TARGET) --sm121 < "$$p/training" 3> "$$p/denied" 4>&- > "$$p/empty" 2> "$$p/error" || rc=$$?; \
	  test $$rc = 3; test ! -s "$$p/denied"; test ! -s "$$p/empty"; \
	  rc=0; $(ISOLATED) $(D)/omc --pair g9 $(G9TARGET) --wrong < "$$p/training" 3> "$$p/denied" > "$$p/empty" 2> "$$p/error" || rc=$$?; \
	  test $$rc = 2; test ! -s "$$p/denied"; test ! -s "$$p/empty"
	@echo 'PASS G9 image, 17 structural controls, all 15256 residual quotients and a decoded arithmetic mutant'

check-g9-warp: check-g9-sm121
	@set -eu; p=$(G9OUT); $(G9WARP_RUN)

# A separate differential test uses new data and both frozen algorithms.
# It needs the locally verified reference sources. Nothing goes to a GPU.
.PHONY: check-g9-variants
check-g9-variants: $(G9OUT)/fixture.exe
	@set -eu; $(G9PRIVATE); \
	  for u in reference host; do f="$$p/$$u"; \
	    { $(HOST_HEADER); cat "$$src/$$u.om"; } > "$$f.om"; $(G9BUILD); \
	  done; \
	  dir="$$p"; p="$$dir/synthetic"; mkdir "$$p"; \
	  for i in 0 1 2 3 4 5 6 7 8 9; do \
	    $(ISOLATED) $(G9OUT)/fixture.exe $$i > "$$p/training"; $(G9PAIR); \
	    for h in 0 1 2 3; do $(ISOLATED) "$$dir/reference.exe" $$h < "$$p/training"; done > "$$p/gold"; \
	    for pair in 0:0 1:100 2:1023; do j=$${pair%:*}; ep=$${pair#*:}; \
	      $(ISOLATED) "$$p/execute.exe" $$j $$ep > "$$p/reply"; \
	      $(ISOLATED) "$$p/verify.exe" $$j $$ep < "$$p/reply" 3> "$$p/stream" > "$$p/winners"; \
	      $(ISOLATED) "$$dir/host.exe" $$j 1 $$ep < "$$p/training" 7< "$$p/reply" \
	        3> "$$p/check" 8> "$$p/count" > "$$p/expected"; \
	      cmp "$$p/gold" "$$p/stream"; cmp "$$p/check" "$$p/stream"; cmp "$$p/expected" "$$p/winners"; \
	      printf '%s %s %s ' "$$i" "$$j" "$$ep" >> "$$p/checks.log"; shasum -a 256 "$$p/stream" | cut -c1-64 >> "$$p/checks.log"; \
	    done; \
	  done; test "$$(wc -l < "$$p/checks.log")" -eq 30
	@echo 'PASS 10 independent synthetic problems by 3 orders, 30 exact stream and ranking comparisons'
