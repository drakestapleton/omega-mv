# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# These targets only build and test offline. No provider calls.
MSHA := $(CORE)/vendor/sha256.om
MOUT := $(OUT)/meter-tests
MROOT := 99323125d1ad30998b848cf283b13f397d067522952eb2610621d8bf630b1c31
BS := env -i PATH=/usr/bin:/bin bwrap --unshare-all --new-session --die-with-parent
QEMU := --ro-bind /lib /lib --ro-bind /usr/lib /usr/lib --ro-bind /usr/bin/qemu-x86_64 /qemu
BROKER := $(ROOT)/tools/do-gpu
.PHONY: meter-build meter-test demand-proof verify-meter

define assemble-meter
	{ echo om2; grep -hE '$(DECL)' "$(MSHA)" meter.om $(2); \
	  grep -hvE '$(DECL)' "$(MSHA)" meter.om $(2) | sed 's/^while ne get hmeta 0 56$$/& bound 64/'; \
	} > "$(MOUT)/$(1).om"
endef
meter-build: | $(OUT)
	mkdir -p "$(OUT)/bin" "$(MOUT)"
	cd "$(ROOT)"; sha256sum --quiet -c seed/out/omc.sha256
	printf '%s  %s\n' 4f88dad60464eacd1655ba980f66b74000c6966ec0becbb80346ac1898e87a76 "$(MSHA)" | sha256sum -c -
	$(call assemble-meter,meter,observe.om)
	$(call assemble-meter,fetch,fetch.om)
	$(call assemble-meter,demand,demand.om)
	$(call assemble-meter,client,cases/fetch_client.om)
	for b in meter fetch demand client; do \
	  $(T) "$(INSPECTOR)" scan --strict "$(MOUT)/$$b.om"; \
	  $(T) "$(OMC)" < "$(MOUT)/$$b.om" > "$(MOUT)/$$b"; chmod +x "$(MOUT)/$$b"; \
	done
	for b in meter fetch; do \
	  { echo 'target x86linux'; cat "$(MOUT)/$$b.om"; } | $(T) "$(OMC)" > "$(OUT)/bin/$$b"; \
	  chmod +x "$(OUT)/bin/$$b"; \
	done
	cd "$(MOUT)"; sha256sum *.om fetch meter demand client ../bin/fetch ../bin/meter

demand-proof: meter-build
	mkdir -m700 "$(MOUT)/proof"
	$(T) "$(MOUT)/demand" > "$(MOUT)/proof/Demand.evp"
	cd "$(MOUT)/proof"; \
	  $(T) "$(STORE)" author "$(EV)/specs/native/induction.evp" types; \
	  $(T) "$(STORE)" author "$(EV)/specs/native/arithmetic.evp" base types; \
	  $(T) "$(STORE)" author Demand.evp Demand.omev2 base; \
	  $(T) "$(KERNEL)" --verify-v2 Demand.omev2 --no-axioms --require-root $(MROOT); \
	  $(T) "$(ZINGA)" verify-proofs "$(KERNEL)" Demand.omev2 $(MROOT); \
	  sed '/^theorem Demand.product0c0 /s/(Count.times 0 8)/(Count.times 1 8)/' Demand.evp > wrong.evp; \
	  sed '/^theorem Demand.hourly2c1 /s/(Count.times 2 7)/(Count.times 2 6)/' Demand.evp > hourly.evp; \
	  for u in wrong hourly; do \
	    $(T) "$(STORE)" author "$$u.evp" "$$u.omev2" base; \
	    rc=0; $(T) "$(KERNEL)" --verify-v2 "$$u.omev2" --no-axioms || rc=$$?; test $$rc = 76; \
	  done
	$(T) lean -DwarningAsError=true Demand.lean
	sed 's/= 757056760/= 757056759/;s/= 141317262/= 141317261/;s/= 164 /= 163 /' Demand.lean > "$(MOUT)/proof/False.lean"
	rc=0; $(T) lean "$(MOUT)/proof/False.lean" > "$(MOUT)/refuted" 2>&1 || rc=$$?; test $$rc = 1
	test "$$(grep -c 'is false' "$(MOUT)/refuted")" = 3
	$(MAKE) --no-print-directory -C "$(BROKER)" quote OUT="$(MOUT)/broker" OMC="$(OMC)"
	q="$(MOUT)/broker/quote"; c="$(BROKER)/tests/catalog.json"; \
	  "$$q" quote h200 140 447 164 1200 < "$$c" > "$(MOUT)/example"; \
	  tail -n1 "$(MOUT)/example" | cut -f5-7 | grep -Fx $$'447\t1200\t164'; \
	  rc=0; "$$q" quote h200 140 447 163 1200 < "$$c" || rc=$$?; test $$rc = 67
	@echo M11_DEMAND_PROOF_PASS

meter-test: meter-build
	$(T) "$(MOUT)/meter" plan 168 > "$(MOUT)/plan"
	$(T) "$(MOUT)/meter" plan 900 | tail -n1 >> "$(MOUT)/plan"
	cmp "$(MOUT)/plan" cases/demand.tsv
	for t in 0 3481; do \
	  rc=0; "$(MOUT)/meter" plan "$$t" || rc=$$?; test $$rc = 64; \
	done
	for arch in arm intel; do \
	  cmd=(/fetch); b="$(MOUT)/fetch"; \
	  if test "$$arch" = intel; then cmd=(/qemu /fetch); b="$(OUT)/bin/fetch"; fi; \
	  for opt in A B C D E; do \
	    job="$(MOUT)/$$arch-$$opt"; mkdir -m700 "$$job"; \
	    cp shapes.tsv model.curl "$$job/"; printf '%s' "$$opt" > "$$job/case"; \
	    rc=0; timeout -k 2 18 $(BS) $(QEMU) --ro-bind "$$b" /fetch --ro-bind "$(MOUT)/client" /usr/bin/curl \
	      --bind "$$job" /run --chdir /run -- "$${cmd[@]}" 6 > "$$job/log" || rc=$$?; \
	    printf '%s %s %s\n' "$$arch" "$$opt" "$$rc"; \
	    case "$$opt" in \
	      A) test $$rc = 0; tail -n1 "$$job/log" | cut -f1,4-7,11 | grep -Fx $$'LENGTHS_ONLY\t44\t44\t127185535671\t0\t0'; \
	         check=0; (cd "$$job"; head -1 "$(D)/files.sha256" | sha256sum --quiet -c -) > "$$job/mismatch" 2>&1 || check=$$?; \
	         test $$check = 1; grep -Fx 'model/config.json: FAILED' "$$job/mismatch" ;; \
	      B) test $$rc = 65; test "$$(wc -l < "$$job/log")" = 2 ;; \
	      C) test $$rc = 65; tail -n1 "$$job/log" | cut -f1,4-6,11 | grep -Fx $$'SHORT\t2\t1\t500022982\t0' ;; \
	      D) test $$rc = 69; tail -n1 "$$job/log" | cut -f1,4-6,11 | grep -Fx $$'ERROR\t2\t1\t500022982\t22' ;; \
	      E) test $$rc = 124; grep '^FETCH' "$$job/log"; \
	         tail -n1 "$$job/log" | cut -f1,4-7,9,11 | grep -Fx $$'TIMEOUT\t2\t1\t500022982\t126685512689\tNA\tNA' ;; \
	    esac; \
	  done; \
	done
	cd "$(MOUT)/arm-E"; rc=0; ../meter observe 168 168000 > snapshot || rc=$$?; test $$rc = 76; \
	  rc=0; qemu-x86_64 "$(OUT)/bin/meter" observe 168 168000 > x || rc=$$?; test $$rc = 76; cmp x snapshot; \
	  tail -n1 snapshot | cut -f1-7,9 | grep -Fx $$'INCOMPLETE\t168000\t168000\t2\t1\t500022982\t126685512689\tNA'
	cd "$(MOUT)/arm-A"; rc=0; $(T) $(BS) --ro-bind ../fetch /fetch --bind "$$PWD" /run --chdir /run -- /fetch 6 || rc=$$?; test $$rc = 73
	mkdir -m700 "$(MOUT)/changed"
	cp shapes.tsv model.curl "$(MOUT)/changed"
	cd "$(MOUT)/changed"; printf x >> model.curl; \
	  rc=0; $(T) $(BS) --ro-bind ../fetch /fetch --bind "$$PWD" /run --chdir /run -- /fetch 6 || rc=$$?; test $$rc = 65; test ! -e model; \
	  printf x >> shapes.tsv; rc=0; ../meter plan 168 || rc=$$?; test $$rc = 65
	cd "$(MOUT)/arm-C"; rc=0; ../meter observe 168 3600001 || rc=$$?; test $$rc = 64
	@echo M11_METER_PASS

verify-meter: meter-test demand-proof
	@echo M11_METER_AND_PROOF_PASS
