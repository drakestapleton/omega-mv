# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Included by omgc.mk. All inputs are local. The optional kernel is caller supplied.
W := $(D)/si2
WS := aienux/si2
WT := tests/si2
WLIB := si/directives/om2.om seed/ng/sha256.om protocol/omnet/om/sha512/sha512.om protocol/omnet/om/ed25519/ed25519.om
WPROD := $(WLIB) $(WS)/authority.om $(WS)/omrc01_verify.om
WTEST := $(WLIB) $(WT)/vector_authority.om $(WS)/omrc01_verify.om
WRUN := $(WS)/wx_maps.om $(WS)/omrc01_wx_gate.om $(WS)/si2_runtime.om
WMAKE := $(RULES) $(T)/si2.mk
QEMU_ARM64 ?= qemu-system-aarch64
ARM64_KERNEL ?=

$(W)/receipt.om: $(WPROD) $(WS)/verify_test.om
$(W)/check.om: $(WPROD) $(WS)/check.om
$(W)/test-check.om: $(WTEST) $(WS)/check.om
$(W)/vector.om: $(WTEST) protocol/uor-gpu/ed_sign.om $(WT)/vector.om $(WT)/vector_test.om
$(W)/production.om: $(WPROD) $(WRUN)
$(W)/test.om: $(WTEST) $(WRUN)
$(W)/native.om: $(WPROD) $(WS)/wx_maps.om $(WT)/wx_test.om
$(W)/init.om: $(WT)/guest_init.om
$(W)/suite.om: $(WT)/suite.om
WUNITS := receipt check test-check vector production test native init suite
$(addprefix $(W)/,$(addsuffix .om,$(WUNITS))): $(WMAKE) $(COMPOSE)
	@mkdir -p $(@D)
	printf 'decls %s\n' $(filter %.om,$^) > $@.units
	printf 'body %s\n' $(filter %.om,$^) >> $@.units
	$(COMPOSE) --manifest $@.units --out $@.tmp
	mv $@.tmp $@

$(W)/%.host: $(W)/%.om $(OMC)
	{ $(HOST_HEADER); cat $<; } | $(OMC) > $@.tmp
	chmod 755 $@.tmp
	$(SIGN) $@.tmp
	mv $@.tmp $@

# Recompile every guest program using both bootstrap paths.
$(W)/%.elf: $(W)/%.om $(D)/omgc $(D)/omgc-rebuilt
	$(ISOLATED) $(D)/omgc --pack-native $< > $@.omgs
	$(ISOLATED) $(D)/omgc --native $@.omgs > $@.tmp
	$(ISOLATED) $(D)/omgc-rebuilt --native $@.omgs > $@.again
	cmp $@.tmp $@.again
	chmod 755 $@.tmp
	mv $@.tmp $@

.PHONY: si2 check-si2 check-si2-guest
si2: $(W)/check.host $(W)/production.elf

check-si2: si2 $(W)/test-check.host $(W)/receipt.host $(W)/vector.host $(W)/test.elf $(W)/native.elf
	$(ISOLATED) $(W)/receipt.host
	$(ISOLATED) $(W)/vector.host $(W)/production.elf $(W)/test.elf > $(W)/packet.tmp
	@rc=0; $(ISOLATED) $(W)/vector.host $(W)/test.elf $(W)/production.elf > $(W)/bad-packet || rc=$$?; test $$rc = 24 && test ! -s $(W)/bad-packet
	@test "$$(wc -c < $(W)/packet.tmp)" -eq 4768
	mv $(W)/packet.tmp $(W)/packet
	$(ISOLATED) $(W)/test-check.host < $(W)/packet
	@rc=0; $(ISOLATED) $(W)/check.host < $(W)/packet || rc=$$?; test $$rc = 62
	@rc=0; $(ISOLATED) $(W)/test-check.host < /dev/null || rc=$$?; test $$rc = 65
	@rc=0; cat $(W)/packet $(W)/packet | $(ISOLATED) $(W)/test-check.host || rc=$$?; test $$rc = 65
	@set -e; for t in a64macos x86linux; do \
	  printf 'target %s\nom2\nfn main to int\nret int wxseal long 0 4096\nend\n' "$$t" > $(W)/unsupported.om; \
	  $(ISOLATED) $(D)/omgc --pack-native $(W)/unsupported.om > $(W)/unsupported.omgs; \
	  rc=0; $(ISOLATED) $(D)/omgc --native $(W)/unsupported.omgs > $(W)/bad.elf 2> $(W)/$$t.rejection || rc=$$?; \
	  test $$rc = 25 && test ! -s $(W)/bad.elf || exit 1; \
	done
	@echo 'PASS SI2 historic receipt, bound authorization, trust separation, invalid inputs and native target checks'

# Deliberately no disk, network adapter, host file sharing or monitor.
# The initramfs is an explicit list, not a recursive copy of the output directory.
check-si2-guest: check-si2 $(W)/init.host $(W)/suite.elf
	@test -s "$(ARM64_KERNEL)" || { echo 'Set ARM64_KERNEL to a local uncompressed Linux arm64 Image with initramfs, procfs and PL011'; exit 3; }
	@mkdir -p $(W)/root/proc $(W)/root/dev
	$(ISOLATED) $(W)/init.host > $(W)/root/init
	chmod 755 $(W)/root/init
	@set -e; for u in suite production test native; do cp $(W)/$$u.elf $(W)/root/$$u; done
	cp $(W)/packet $(W)/root/packet
	(cd $(W)/root && printf '%s\n' dev proc init suite production test native packet | cpio -o -H newc) > $(W)/initrd
	timeout 25 $(QEMU_ARM64) -machine virt -cpu max -accel tcg -m 640M -smp 1 \
	  -nodefaults -no-user-config -nic none -nographic -no-reboot -monitor none -serial stdio \
	  -kernel "$(ARM64_KERNEL)" -initrd $(W)/initrd \
	  -append 'console=ttyAMA0 rdinit=/init panic=-1 quiet' < /dev/null > $(W)/serial.log 2>&1
	tr -d '\r' < $(W)/serial.log > $(W)/guest.log
	@! grep -E 'Kernel panic|SI2_GUEST FAIL|WX_NATIVE FAIL' $(W)/guest.log
	@grep -Fx 'SI2_GUEST PASS' $(W)/guest.log
	@grep -Fx 'WX_NATIVE PASS private_pages=128 calls=256 guard_traps=15 maps_parser=PASS' $(W)/guest.log
	@test "$$(grep -Fc '  wx PASS OMRC01+OMWX01' $(W)/guest.log)" = 1
	@grep -Fx 'AIENUX_SI2_RUNTIME offline_checks PASS' $(W)/guest.log
	@echo 'PASS diskless AArch64 Linux guest. Production signing and physical hardware NOT_RUN.'
