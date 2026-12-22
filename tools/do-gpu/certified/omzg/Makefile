# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Only fixture and archive replay targets. Use fresh private directories.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.NOTPARALLEL:
.DELETE_ON_ERROR:
ROOT := $(abspath ../../../..)
EV ?= $(ROOT)/../omega-evidentia
MILLION ?= $(ROOT)/../omega-million
R12 := $(MILLION)/om/wormhole_zk_fhe_r12.om
OUT ?= $(ROOT)/build/settlement-omzg
D := $(abspath $(OUT))
O := $(CURDIR)/observed
SC := $(CURDIR)/../observed/settlement
OMC := $(ROOT)/seed/out/omc
MAC ?= $(HOME)/.local/bin/omc
INSPECTOR ?= $(HOME)/.local/bin/omega-inspector
ZINGA ?= $(HOME)/workspace/bazinga/bin/zinga
LEAN ?= $(HOME)/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean
A := $(ROOT)/evidence/DO-GPU-BURST-20261214
B := $(ROOT)/evidence/DO-M11-ADMISSION-20261214
CAT := $(ROOT)/tools/do-gpu/tests/catalog.json
IDA := 33ad0b3ac749e5c3fc5f830a1ec4a95231d990464a4f4afd0f655651a31747d4
IDB := b1b456b4429b27158b7ad0f7cb086ede8b2b21fa5887df57b8c3b60a51a3aed3
KROOT := 44c8da89bcee4cf300331165dd2cfb88e9e121cbcd98b40585f4f2566cbf5e0f
T := timeout -k 10 165
pin = printf '%s  %s\n' '$(1)' '$(2)' | shasum -a 256 --quiet -c -
.PHONY: verify portable theory mac build packet replay mutations provider
verify: theory packet replay mutations provider
	@echo OMZG_SETTLEMENT_PASS provider_calls=0 key_operations=0

# Pinned SHA, Goldilocks Fp2, AIR, commit/open, proof reader and packet
# writer. No R12 key generation, FHE, workload claims, CLI or files.
portable:
	mkdir -m 700 -p "$(D)"
	shasum -a 256 --quiet -c observed/parent.sha256
	cd "$(O)"; shasum -a 256 --quiet -c packets.sha256
	$(call pin,8dbb6e0b8ac3eca46b361a0054ae01624e339c6b508bc6dc8a82d16e09647c59,$(R12))
	f="$(R12)"; for name in gene genefile; do \
	  c=cli.om; if test "$$name" = genefile; then c=file.om; fi; \
	  { sed -n '1,2p;18,19p;25p;41,49p;57,61p;169,231p;234,239p' "$$f"; \
	    sed -n '/^const DO_MAX_CENTS_CAP /p' ../../rates.om; \
	    sed -n '/^text sc_head /p;/^text sc_key[0-5] /p' ../close.om; sed '/^fn /,$$d' packet.om; \
	    sed -n '433,617p;1989,2911p;2965,2987p;3008,3026p;3587,3608p' "$$f"; \
	    sed -n '/^fn /,$$p' packet.om; cat "$$c"; } > "$(D)/$$name.om"; done
	f="$(R12)"; { sed -n '1,2p;18,19p;25p;59,60p;177,183p' "$$f"; \
	  sed '/^fn /,$$d;s/theorem Permit\./theorem Layout./' ../witness.om; sed '/^fn /,$$d' layout.om; \
	  sed -n '/^fn do_streq /,/^fn do_parse_u64 /p;/^fn do_fmt_u64 /,/^fn do_slug_rate /p' ../../rates.om |sed '/^fn do_parse_u64 /d;/^fn do_slug_rate /d'; \
	  sed -n '/^fn get_hdr_u64 /,/^fn build_omfr_header /p' "$$f" |sed '$$d'; \
	  sed -n '/^fn pc_put /,/^fn pc_label /p;/^fn pc_plus3 /,/^fn pc_priced /p' ../witness.om |sed '/^fn pc_label /d;/^fn pc_priced /d'; \
	  sed -n '/^fn /,$$p' layout.om; } > "$(D)/genelayout.om"
	cd "$(D)"; head -3 "$(O)/units.sha256" | shasum -a 256 --quiet -c -

theory:
	mkdir -m 700 -p "$(D)"
	if grep -wE 'sorry|admit|native_decide' Packet.lean; then exit 1; fi
	"$(LEAN)" -j1 -DwarningAsError=true Packet.lean > "$(D)/axioms.txt"
	cmp "$(D)/axioms.txt" observed/axioms.txt
	cat Packet.lean Broken.lean.in > "$(D)/Broken.lean"
	rc=0; "$(LEAN)" -j1 "$(D)/Broken.lean" > "$(D)/broken.log" 2>&1 || rc=$$?; \
	  test "$$rc" = 1; test "$$(grep -c 'error:' "$(D)/broken.log")" = 8; test "$$(grep -c 'is false' "$(D)/broken.log")" = 8
	@echo OMZG_THEORY_PASS

mac: portable theory
	$(call pin,31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72,$(MAC))
	cd "$(D)"; for f in gene genelayout; do \
	  { printf 'target a64macos\n'; cat "$$f.om"; } | "$(MAC)" > "$$f.mac"; \
	  chmod +x "$$f.mac"; codesign -s - -f "$$f.mac"; codesign --verify --strict "$$f.mac"; \
	done; shasum -a 256 --quiet -c "$(O)/macos.sha256"
	cd "$(D)"; for i in a b; do \
	  { printf P; cat "$(SC)/$$i.tsv"; } | ./gene.mac > "$$i.omzg"; cmp "$$i.omzg" "$(O)/$$i.omzg"; \
	  { printf V; cat "$$i.omzg" "$(SC)/$$i.tsv"; } | ./gene.mac | grep -Fx OMZG01_SETTLEMENT_VERIFIED; \
	  ./genelayout.mac < "$$i.omzg" | cmp - "$(O)/Packet.evp"; done; \
	  rc=0; { printf V; cat a.omzg "$(SC)/b.tsv"; } | ./gene.mac || rc=$$?; test "$$rc" = 62; \
	  rc=0; ./genelayout.mac < /dev/null > rejected || rc=$$?; test "$$rc" = 61; test ! -s rejected
	@echo OMZG_MAC_PASS

# Preserve the existing broker and its portable seal. Build an additive
# binary with exactly three extra checks and a separate provider fixture.
build: portable
	$(MAKE) -C .. sc-build OUT="$(D)" EV="$(EV)"
	$(call pin,00e5063198d80e47dcc6836e833bb82972cd80c2322cfff8eb865a87ddc5ebeb,$(D)/settled.om)
	$(call pin,41d8c803b42d94337598090a32d85ab758c72eccc1cc501f091680af24738d67,$(D)/scfixture.om)
	for name in genesettle genetrial; do \
	  base="$(D)/settled.om"; end=sb_finish; \
	  if test "$$name" = genetrial; then base="$(D)/scfixture.om"; end=sb_test_finish; fi; \
	  { sed '/^fn /,$$d' "$$base"; sed '/^fn /,$$d' bridge.om; \
	    if test "$$name" = genetrial; then sed '/^fn /,$$d' outage.om; fi; \
	    sed -n '/^fn /,$$p' "$$base" |sed 's/^  if not sc_ready$$/  if not sb_guard/;s/^  if not sc_complete$$/  if not '"$$end"' id/;s/^  if not sc_audit part buf 0 used$$/  if not sb_verify part buf 0 used/'; \
	    sed -n '/^fn /,$$p' bridge.om; if test "$$name" = genetrial; then sed -n '/^fn /,$$p' outage.om; fi; \
	  } > "$(D)/$$name.om"; done
	cd "$(D)"; sha256sum -c "$(O)/units.sha256"; for name in gene genefile genelayout genesettle genetrial; do \
	  $(T) "$(INSPECTOR)" scan --strict "$$name.om"; $(T) "$(OMC)" < "$$name.om" > "$$name"; chmod 700 "$$name"; \
	done; sha256sum -c "$(O)/linux.sha256"; cp genefile settlement-packet; cp genesettle checked
	$(T) sh "$(ROOT)/om/tls/build.sh" -p "$(OMC)" "$(D)/checked"
	$(call pin,7b9f1332713f470a1d444316ceab5f4243d75935d08c72b62a4c251ab8959ddf,$(D)/checked)
	@echo OMZG_BUILD_PASS

packet: build
	cd "$(D)"; for i in a b; do \
	  { printf P; cat "$(SC)/$$i.tsv"; } | $(T) ./gene > "$$i.omzg"; cmp "$$i.omzg" "$(O)/$$i.omzg"; \
	  { printf V; cat "$$i.omzg" "$(SC)/$$i.tsv"; } | $(T) ./gene | grep -Fx OMZG01_SETTLEMENT_VERIFIED; \
	  $(T) ./genelayout < "$$i.omzg" > "$$i.evp"; cmp "$$i.evp" "$(O)/Packet.evp"; done; \
	  $(T) ./evidentia_store author "$(EV)/specs/native/induction.evp" packet-types; \
	  $(T) ./evidentia_store author "$(EV)/specs/native/arithmetic.evp" packet-base packet-types; \
	  $(T) ./evidentia_store author a.evp Packet.omev2 packet-base; cmp Packet.omev2 "$(O)/Packet.omev2"; \
	  $(T) ./evidentia_kernel_v2 --verify-v2 Packet.omev2 --no-axioms --require-root $(KROOT); \
	  $(T) "$(ZINGA)" verify-proofs "$(D)/evidentia_kernel_v2" Packet.omev2 $(KROOT)
	cd "$(D)"; sed '1s/Count.times 3 8/Count.times 3 7/' a.evp > short.evp; \
	  sed '/Layout.johnsonTotalc0 /s/Count.plus 8 6/Count.plus 8 7/' a.evp > wrong.evp; \
	  for t in short wrong; do \
	    $(T) ./evidentia_store author "$$t.evp" "$$t.bad" packet-base; \
	    rc=0; $(T) ./evidentia_kernel_v2 --verify-v2 "$$t.bad" --no-axioms || rc=$$?; test "$$rc" = 76; done
	@echo OMZG_LAYOUT_PASS

replay: packet
	cd "$(D)"; cp "$(A)/results.tar.gz" a; cp "$(B)/results.tar.gz" b; \
	  $(T) ./checked replay h200 140 447 60 300 1636 1696 11 0 "$(A)/inputs.sha256" "$(A)/MANIFEST.sha256" a < "$(CAT)" > a.log; \
	  $(T) ./checked replay h200 140 447 49 270 1647 1696 32 124 "$(B)/inputs.sha256" "$(B)/MANIFEST.sha256" b < "$(CAT)" > b.log; \
	  grep -Fx 'SETTLEMENT_SEALED mode=0 remote_rc=0 debit_cents=11 outcome_sha256=$(IDA)' a.log; \
	  grep -Fx 'SETTLEMENT_SEALED mode=0 remote_rc=124 debit_cents=32 outcome_sha256=$(IDB)' b.log; \
	  for n in a b; do test -d "$$n.permit/COMPLETE"; cmp "$$n.permit/Settlement.omzg" "$$n.omzg"; \
	    cmp "$$n.permit/outcome.tsv" "$(SC)/$$n.tsv"; done; \
	  $(T) ./checked verify a $(IDA) "$(A)/inputs.sha256" "$(A)/MANIFEST.sha256" | grep -Fx SETTLEMENT_VERIFIED; \
	  $(T) ./checked verify b $(IDB) "$(B)/inputs.sha256" "$(B)/MANIFEST.sha256" | grep -Fx SETTLEMENT_VERIFIED
	cd "$(D)"; cp b.omzg a.permit/Settlement.omzg; \
	  rc=0; $(T) ./checked verify a $(IDA) "$(A)/inputs.sha256" "$(A)/MANIFEST.sha256" > denied || rc=$$?; \
	  test "$$rc" = 76; if grep -q SETTLEMENT_VERIFIED denied; then exit 1; fi; \
	  cp a.omzg a.permit/Settlement.omzg; \
	  $(T) ./checked verify a $(IDA) "$(A)/inputs.sha256" "$(A)/MANIFEST.sha256" | grep -Fx SETTLEMENT_VERIFIED
	@echo OMZG_REPLAY_PASS

# The rebound case uses a complete, valid proof for a different public
# input under the correct header. It must reach the endpoint comparison.
mutations: packet
	cd "$(D)"; { head -c 192 a.omzg; tail -c +193 b.omzg; } > rebound; \
	  { head -c 8 a.omzg; printf '\001'; tail -c +10 a.omzg; } > legacy; \
	  { head -c 160 a.omzg; printf '\001'; tail -c +162 a.omzg; } > metadata; \
	  { head -c 192 a.omzg; printf '\000'; tail -c +194 a.omzg; } > inner; \
	  { head -c 200 a.omzg; printf '\377\377\377\377\377\377\377\377'; tail -c +209 a.omzg; } > limb; \
	  { head -c 568 a.omzg; printf '\377\377\377\377\000\000\000\000'; tail -c +577 a.omzg; } > nonce; \
	  { head -c -1 a.omzg; printf '\002'; } > final; head -c -1 a.omzg > short; \
	  { cat a.omzg; printf 'x'; } > long; \
	  for f in rebound legacy metadata inner limb nonce final short long; do \
	    case "$$f" in rebound) want=66;; legacy|metadata) want=62;; inner|final) want=64;; limb|nonce) want=63;; short|long) want=61;; esac; \
	    rc=0; $(T) ./settlement-packet V "$$f" < "$(SC)/a.tsv" || rc=$$?; test "$$rc" = "$$want"; done; \
	  rc=0; $(T) ./settlement-packet V a.omzg < "$(SC)/b.tsv" || rc=$$?; test "$$rc" = 62; \
	  rc=0; $(T) ./settlement-packet P a.omzg < "$(SC)/a.tsv" || rc=$$?; test "$$rc" = 74; cmp a.omzg "$(O)/a.omzg"
	cd "$(D)"; sed '2s/^0/3/' "$(SC)/a.tsv" > mode; sed '2s/^0/00/' "$(SC)/a.tsv" > zero; \
	  sed '2s/1696/1636/' "$(SC)/a.tsv" > cap; sed '2s/1647/1648/' "$(SC)/a.tsv" > sum; \
	  sed '2s/42/43/' "$(SC)/a.tsv" > change; sed '3s/6c85/6C85/' "$(SC)/a.tsv" > upper; \
	  sed '4s/input_sha256/job_sha256/' "$(SC)/a.tsv" > duplicate; \
	  head -c -1 "$(SC)/a.tsv" > partial; { cat "$(SC)/a.tsv"; echo; } > suffix; \
	  for f in mode zero cap sum change upper duplicate partial suffix; do \
	    rc=0; { printf P; cat "$$f"; } | $(T) ./gene > refused || rc=$$?; test "$$rc" = 65; test ! -s refused; done; \
	  for f in short legacy metadata; do want=62; if test "$$f" = short; then want=61; fi; \
	    rc=0; $(T) ./genelayout < "$$f" > refused || rc=$$?; test "$$rc" = "$$want"; test ! -s refused; done
	@echo OMZG_MUTATIONS_PASS

# genetrial replaces all provider operations with the existing offline
# provider fixture. The real production driver is never called in burst mode.
provider: build
	cd "$(D)"; for mode in occupied wrongtool missing changed uncertain refuse ok timeout; do \
	  mkdir -m 700 "t-$$mode"; cd "t-$$mode"; \
	  cp -R ../zk ../evidentia_kernel_v2 ../evidentia_store ../budget.omev2 ../settlement-packet .; \
	  if test "$$mode" = wrongtool; then printf X >> settlement-packet; fi; \
	  rc=0; $(T) ../genetrial burst h200 140 447 60 300 "$$(date +%s)" --max-cents 53 --image fixture \
	    --ssh-key fixture --bundle "$(CAT)" --remote-cmd "$$mode" --out result < "$(CAT)" > run.log 2> run.err || rc=$$?; \
	  case "$$mode" in \
	    ok|timeout) want=0; if test "$$mode" = timeout; then want=124; fi; test "$$rc" = "$$want"; \
	      test -d result.permit/COMPLETE; test -f result.permit/Settlement.omzg; \
	      cut -f2,7 dry.tsv | cmp - <(printf 'RESERVE\t53\nDESTROYED\t8\n'); \
	      id=$$(sed -n 's/.* outcome_sha256=//p' run.log); \
	      $(T) ../checked verify result "$$id" "$(CAT)" "$$mode" > verify.log; \
	      grep -Fx SETTLEMENT_VERIFIED verify.log; grep -F "mode=2 remote_rc=$$want debit_cents=8 " run.log;; \
	    occupied|missing|changed) test "$$rc" = 78; cut -f2,7 dry.tsv | cmp - <(printf 'RESERVE\t53\nDESTROYED\t8\n'); \
	      if test "$$mode" = occupied; then cmp result.permit/Settlement.omzg <(printf 'already present\n'); \
	        test -f result.permit/Settlement.omzk; fi;; \
	    uncertain) test "$$rc" = 72; cut -f2,7 dry.tsv | cmp - <(printf 'RESERVE\t53\nUNRESOLVED\t53\n');; \
	    refuse) test "$$rc" = 71; cut -f2,7 dry.tsv | cmp - <(printf 'RESERVE\t53\nDECLINED\t0\n');; \
	    wrongtool) test "$$rc" = 78; test ! -e result.permit; test ! -e dry.tsv;; \
	  esac; \
	  if test "$$mode" != ok && test "$$mode" != timeout; then test ! -e result.permit/COMPLETE; \
	    if grep -q SETTLEMENT_SEALED run.log; then exit 1; fi; fi; \
	  printf 'OMZG_PROVIDER_TEST %s rc=%s\n' "$$mode" "$$rc"; cd ..; done
	@echo OMZG_PROVIDER_PASS
