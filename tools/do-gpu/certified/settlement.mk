# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Included by Makefile. These tests do not provision any provider resource.
SC := $(O)/settlement
A := $(ROOT)/evidence/DO-GPU-BURST-20261214
C := $(ROOT)/evidence/DO-M11-ADMISSION-20261214
A_ROOT := 2648e87bae5b93d8039abd2e193e6ad77556a89ffd02f5632ea4c7ccfb932130
B_ROOT := c0d6ecd3f163e34c53ef6eb7db6e15a505a4402393d08517eb06def17877d370
A_ID := 33ad0b3ac749e5c3fc5f830a1ec4a95231d990464a4f4afd0f655651a31747d4
B_ID := b1b456b4429b27158b7ad0f7cb086ede8b2b21fa5887df57b8c3b60a51a3aed3
A_PARAMS := h200 140 447 60 300 1636 1696 11 0
B_PARAMS := h200 140 447 49 270 1647 1696 32 124
A_DIGESTS := $(shell cut -f2 "$(SC)/a.tsv" | sed -n '3,6p')
B_DIGESTS := $(shell cut -f2 "$(SC)/b.tsv" | sed -n '3,6p')
SC_PREVIEW := $(ROOT)/seed/json/json.om ../rates.om ../broker.om witness.om "$(D)/sc-read" balance.om balance_cli.om
SC_T := timeout -k 5 125
.PHONY: sc-preview sc-theory sc-mac sc-build sc-archives sc-controls sc-fixtures settlement

sc-preview:
	mkdir -p -m 700 "$(D)"
	$(call pin,$(A_ID),$(SC)/a.tsv)
	$(call pin,$(B_ID),$(SC)/b.tsv)
	sed '/^fn main /,$$d' print.om > "$(D)/sc-read"
	{ echo om2; grep -hE '$(DECL)' $(SC_PREVIEW); \
	  grep -hvE '$(DECL)' $(SC_PREVIEW); } > "$(D)/scprint.om"
	$(call pin,0f80f10c006cbf88a04d8bf9707aab80a218936206257f7b808981c5c381ba1f,$(D)/scprint.om)
	"$(INSPECTOR)" scan --strict "$(D)/scprint.om"

# Parameters from the pinned OMZK01 receipt verifier.
# extension_degree: 2
# blowup_factor: 8
# fri_queries: 67
# pow_grinding_bits: 20
# conjectured_soundness_bits: 128
# proven_johnson_bits: 120.5
# lean_version: 4.36.0
# sorry_count: 0
# native_decide_count: 0
# axioms: [propext, Classical.choice, Quot.sound]
# broken_model_controls: 5/5 refuted (REFUTED_AS_EXPECTED)
sc-theory:
	mkdir -p -m 700 "$(D)"
	if grep -wE 'sorry|admit|native_decide' Settlement.lean; then exit 1; fi
	"$(LEAN)" -j1 -DwarningAsError=true Settlement.lean > "$(D)/sc-axioms"
	cmp "$(D)/sc-axioms" "$(SC)/axioms.txt"; test "$$(grep -c axioms "$(D)/sc-axioms")" = 16
	cp SettlementBroken.lean.in "$(D)/SettlementBroken.lean"
	rc=0; "$(LEAN)" -j1 "$(D)/SettlementBroken.lean" > "$(D)/sc-bad" 2>&1 || rc=$$?; \
	  test "$$rc" = 1; test "$$(grep -c 'Tactic .*decide.* proved' "$(D)/sc-bad")" = 5

sc-mac: sc-preview sc-theory
	$(call pin,31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72,$(MAC))
	{ printf 'target a64macos\n'; cat "$(D)/scprint.om"; } | "$(MAC)" > "$(D)/scprint"
	chmod 700 "$(D)/scprint"; codesign -s - -f "$(D)/scprint"
	cd "$(D)"; ./scprint quote $(A_PARAMS) $(A_DIGESTS) < "$(CAT)" > a.evp; \
	  ./scprint quote $(B_PARAMS) $(B_DIGESTS) < "$(CAT)" > b.evp; \
	  rc=0; ./scprint quote $(PL) 54 0 $(A_DIGESTS) < "$(CAT)" > refused || rc=$$?; test "$$rc" = 76; test ! -s refused
	$(call pin,9e9e227b51c02967aadd4e6fd9d979bb6591a5870c0b07d39c2e046d7bd3b824,$(D)/a.evp)
	$(call pin,569eafa36a64354f2eac80ff42ddad142114ab6e330b97cd3e9e3565d0947caf,$(D)/b.evp)
	@echo SETTLEMENT_MAC_PASS

# The original unit, authorization and CLI remain pinned. Give the wrappers
# distinct entry points without replacing any accounting or transport logic.
sc-build: build sc-preview
	$(call pin,01f3f54f94c3240416a0badd3a898d5eeebc41eeba69661c51c427472a1b527c,$(D)/unit)
	sed 's/^fn do_cmd_run /fn sc_run /;s/^fn do_run_print_done /fn sc_status /' "$(D)/unit" > "$(D)/sc-unit"
	sed 's/^fn pc_gates /fn sc_authorize /;s/ADMISSION_ARITHMETIC root=/NATIVE_ARITHMETIC root=/' check.om > "$(D)/sc-check"
	sed 's/^fn main /fn sc_entry /' entry.om > "$(D)/sc-entry"
	sed -e 's/^fn do_init_paths_and_tok /fn cf_unused_init /' \
	  -e 's/^fn do_trust_load /fn cf_unused_trust /' -e 's/^fn do_api_create /fn cf_unused_create /' \
	  -e 's/^fn do_json_droplet_id /fn cf_unused_id /' -e 's/^fn do_run_worker /fn cf_unused_worker /' \
	  -e 's/^fn do_api_delete_wait /fn cf_unused_delete /' "$(D)/sc-unit" > "$(D)/sc-mock"
	for name in settled scfixture; do \
	  unit="$(D)/sc-unit"; extra=""; \
	  if test "$$name" = scfixture; then unit="$(D)/sc-mock"; extra=close_fixture.om; fi; \
	  set -- witness.om "$(D)/sc-check" "$(D)/sc-entry" "$(D)/sc-read" balance.om close.om $$extra; \
	  { echo om2; grep -hE '$(DECL)' "$$unit" "$$@"; \
	    grep -hvE '^(om2$$|(global|const|text) )' "$$unit" "$$@"; } > "$(D)/$$name.om"; \
	  { echo om2; grep -hE '$(DECL)' "$$@"; grep -hvE '$(DECL)' "$$@"; } > "$(D)/$$name.parts"; \
	  $(T) "$(INSPECTOR)" scan --strict "$(D)/$$name.parts"; done
	$(call pin,00e5063198d80e47dcc6836e833bb82972cd80c2322cfff8eb865a87ddc5ebeb,$(D)/settled.om)
	$(call pin,41d8c803b42d94337598090a32d85ab758c72eccc1cc501f091680af24738d67,$(D)/scfixture.om)
	cd "$(D)"; for name in settled scfixture scprint; do \
	  $(T) "$(INSPECTOR)" scan --strict "$$name.om"; \
	  $(T) "$(OMC)" < "$$name.om" > "$$name"; chmod 700 "$$name"; done
	$(call pin,8ad17353b31d6bd1c60523b8febaa0c2f409ca5c3dcefc26ee3c6289f6973e90,$(D)/settled)
	$(T) sh "$(ROOT)/om/tls/build.sh" -p "$(OMC)" "$(D)/settled"
	$(call pin,da37925cf045455662f617ee2543d307ce6b8621996a390577bbb5d72d37af50,$(D)/settled)
	$(call pin,0d5fc4882b2b7df4a4da1523801bec451d7700f2af0e936663b3684f1ae76576,$(D)/scfixture)
	$(call pin,fb4af83b3c8ba306c1e013ee4bf9b7cd43574ddd998b1d2f887aafa46b2c7b82,$(D)/scprint)
	$(MAKE) -C .. receipt OUT="$(D)/zk" OMC="$(OMC)"
	$(call pin,379fa9bac08404d14d6433dc96f648fa96afa70806fec533124de11dc374dbed,$(D)/zk/receipt)
	@echo SETTLEMENT_BUILD_PASS

sc-archives: sc-build
	cd "$(D)"; cp "$(A)/results.tar.gz" a; cp "$(C)/results.tar.gz" b; \
	  $(SC_T) ./settled replay $(A_PARAMS) "$(A)/inputs.sha256" "$(A)/MANIFEST.sha256" a < "$(CAT)" | tee a.log; \
	  $(SC_T) ./settled replay $(B_PARAMS) "$(C)/inputs.sha256" "$(C)/MANIFEST.sha256" b < "$(CAT)" | tee b.log; \
	  grep -Fx 'SETTLEMENT_SEALED mode=0 remote_rc=0 debit_cents=11 outcome_sha256=$(A_ID)' a.log; \
	  grep -Fx 'SETTLEMENT_SEALED mode=0 remote_rc=124 debit_cents=32 outcome_sha256=$(B_ID)' b.log; \
	  cmp "$(SC)/a.tsv" a.permit/outcome.tsv; cmp "$(SC)/b.tsv" b.permit/outcome.tsv; \
	  $(T) ./scprint quote $(A_PARAMS) $(A_DIGESTS) < "$(CAT)" | cmp - a.permit/Settlement.evp; \
	  $(T) ./scprint quote $(B_PARAMS) $(B_DIGESTS) < "$(CAT)" | cmp - b.permit/Settlement.evp; \
	  $(T) ./settled verify a $(A_ID) "$(A)/inputs.sha256" "$(A)/MANIFEST.sha256"; \
	  $(T) ./settled verify b $(B_ID) "$(C)/inputs.sha256" "$(C)/MANIFEST.sha256"; \
	  for n in a b; do root=$(A_ROOT); if test "$$n" = b; then root=$(B_ROOT); fi; \
	    test "$$(wc -l < "$$n.permit/Settlement.evp")" = 133; \
	    $(T) ./evidentia_kernel_v2 --verify-v2 "$$n.permit/Settlement.omev2" --no-axioms --require-root "$$root"; \
	    $(T) "$(ZINGA)" verify-proofs "$(D)/evidentia_kernel_v2" "$$n.permit/Settlement.omev2" "$$root"; done
	@echo SETTLEMENT_ARCHIVES_PASS

sc-controls: sc-archives
	cd "$(D)"; rc=0; $(T) ./settled verify a $(B_ID) "$(A)/inputs.sha256" "$(A)/MANIFEST.sha256" || rc=$$?; test $$rc = 76; \
	  rc=0; $(T) ./settled verify a $(A_ID) "$(C)/inputs.sha256" "$(A)/MANIFEST.sha256" || rc=$$?; test $$rc = 76; \
	  rc=0; $(T) ./settled verify a $(A_ID) "$(A)/inputs.sha256" "$(C)/MANIFEST.sha256" || rc=$$?; test $$rc = 76; \
	  for f in a a.permit/outcome.tsv a.permit/Admission.omev2 a.permit/Settlement.omev2 a.permit/Settlement.omzk; do \
	    cp "$$f" pristine; printf x >> "$$f"; rc=0; \
	    $(T) ./settled verify a $(A_ID) "$(A)/inputs.sha256" "$(A)/MANIFEST.sha256" || rc=$$?; \
	    mv pristine "$$f"; test $$rc = 76; done; \
	  mv a.permit/COMPLETE incomplete; rc=0; \
	  $(T) ./settled verify a $(A_ID) "$(A)/inputs.sha256" "$(A)/MANIFEST.sha256" || rc=$$?; \
	  mv incomplete a.permit/COMPLETE; test $$rc = 76; \
	  rc=0; $(T) ./settled replay $(A_PARAMS) "$(A)/inputs.sha256" "$(A)/MANIFEST.sha256" a < "$(CAT)" || rc=$$?; test $$rc = 66; \
	  $(T) ./settled verify a $(A_ID) "$(A)/inputs.sha256" "$(A)/MANIFEST.sha256"
	cd "$(D)"; for args in '7 0' '54 0' '11 256'; do \
	    rc=0; $(T) ./scprint quote $(PL) $$args $(A_DIGESTS) < "$(CAT)" > invalid || rc=$$?; test $$rc = 76; test ! -s invalid; \
	  done; rc=0; $(T) ./scprint quote $(PL) 11 0 broken $(wordlist 2,4,$(A_DIGESTS)) < "$(CAT)" > invalid || rc=$$?; \
	  test $$rc = 2; test ! -s invalid; \
	  sed 's/Permit.d23291eba/Permit.d03291eba/' a.permit/Settlement.evp > swapped.evp; \
	  $(T) ./evidentia_store author swapped.evp swapped.omev2 budget.omev2; \
	  rc=0; $(T) ./evidentia_kernel_v2 --verify-v2 swapped.omev2 --no-axioms --require-root $(A_ROOT) || rc=$$?; test $$rc = 74; \
	  rc=0; $(T) ./zk/receipt verify --in a.permit/Settlement.omzk < swapped.omev2 || rc=$$?; test $$rc = 62; \
	  sed '/Permit.a6c853858.*c0 /s/Count.plus 1 2/Count.plus 1 3/' a.permit/Settlement.evp > bad-credit.evp; \
	  $(T) ./evidentia_store author bad-credit.evp bad-credit.omev2 budget.omev2; \
	  rc=0; $(T) ./evidentia_kernel_v2 --verify-v2 bad-credit.omev2 --no-axioms || rc=$$?; test $$rc = 76
	@echo SETTLEMENT_CONTROLS_PASS

# Only the network-free provider double receives burst arguments during tests.
sc-fixtures: sc-build
	cd "$(D)"; for mode in ok timeout missing changed uncertain refuse stale raw wrongtool; do \
	  mkdir -m 700 "sc-$$mode"; cd "sc-$$mode"; cp -R ../zk ../evidentia_store ../evidentia_kernel_v2 ../budget.omev2 .; \
	  if test "$$mode" = stale; then printf original > result; fi; \
	  if test "$$mode" = raw; then printf original > result.raw; fi; \
	  if test "$$mode" = wrongtool; then printf x >> zk/receipt; fi; \
	  rc=0; $(SC_T) ../scfixture burst h200 140 447 60 300 "$$(date +%s)" --max-cents 53 --image fixture \
	    --ssh-key fixture --bundle "$(CAT)" --remote-cmd "$$mode" --out result < "$(CAT)" > run.log 2> run.err || rc=$$?; \
	  case "$$mode" in \
	    ok|timeout) \
	      want=0; if test "$$mode" = timeout; then want=124; fi; test $$rc = "$$want"; \
	      cut -f2,7 dry.tsv | cmp - <(printf 'RESERVE\t53\nDESTROYED\t8\n'); \
	      grep -E '^(FIXTURE_|RUN_DONE|SETTLEMENT_SEALED)' run.log | cut -d' ' -f1 | \
	        cmp - <(printf 'FIXTURE_CREATE\nFIXTURE_DELETE\nRUN_DONE\nSETTLEMENT_SEALED\n'); \
	      grep -F "SETTLEMENT_SEALED mode=2 remote_rc=$$want debit_cents=8 " run.log; \
	      id=$$(sed -n 's/.* outcome_sha256=//p' run.log); \
	      $(T) ../settled verify result "$$id" "$(CAT)" "$$mode" > verify.log; \
	      grep -Fx SETTLEMENT_VERIFIED verify.log; test "$$(tail -1 verify.log | cut -f2)" = "$$want"; \
	      bad=0; $(T) ../settled verify result "$$id" "$(CAT)" other || bad=$$?; test $$bad = 76;; \
	    missing|changed) test $$rc = 78; cut -f2 dry.tsv | cmp - <(printf 'RESERVE\nDESTROYED\n');; \
	    uncertain) test $$rc = 72; cut -f2,7 dry.tsv | cmp - <(printf 'RESERVE\t53\nUNRESOLVED\t53\n');; \
	    refuse) test $$rc = 71; cut -f2,7 dry.tsv | cmp - <(printf 'RESERVE\t53\nDECLINED\t0\n');; \
	    stale|raw|wrongtool) test $$rc = 78; test ! -e dry.tsv; test ! -e result.permit; \
	      if test "$$mode" = stale; then test "$$(cat result)" = original; fi; \
	      if test "$$mode" = raw; then test "$$(cat result.raw)" = original; fi;; \
	  esac; \
	  if test "$$mode" != ok && test "$$mode" != timeout; then \
	    test ! -e result.permit/COMPLETE; ! grep -q '^SETTLEMENT_SEALED' run.log; \
	  fi; printf 'SETTLEMENT_FIXTURE %s rc=%s\n' "$$mode" "$$rc"; cd ..; \
	done
	@echo SETTLEMENT_FIXTURES_PASS

settlement: sc-theory sc-controls sc-fixtures
	@echo SETTLEMENT_PASS provider_calls=0

# Optional fresh CPU simulation of both pairs in the same pinned circuit.
# The companion regenerates the compiler in its MV checkout. Use a private copy.
DRV ?= $(ROOT)/../omega-drv
.PHONY: sc-rtl
sc-rtl: sc-archives
	$(call pin,6fa73600796e79bcd3bbc3949ff731702b468d70dac0bc931bd7e3efa44fbb2b,$(DRV)/verification/stream/Makefile)
	$(call pin,ffb74cd585e840aa09d741de1f14abac56c23468df93d5557cbd3fd74ccbac1c,$(DRV)/verification/stream/tb_replay.v)
	for n in a b; do root=$(A_ROOT); if test "$$n" = b; then root=$(B_ROOT); fi; \
	  $(MAKE) -C "$(DRV)/verification/stream" replay MV="$(ROOT)" OUT="$(D)/rtl-$$n" \
	    SLAB="$(D)/$$n.permit/Settlement.omev2" STARK="$(D)/$$n.permit/Settlement.omzk" EXPECTED_ROOT="$$root"; \
	  cmp "$(D)/rtl-$$n/replay/replay.log" "$(SC)/$$n.rtl.txt"; done
	@echo SETTLEMENT_RTL_REPLAY_PASS
