# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Host assembly and test orchestration only. No account access or rentals.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.NOTPARALLEL:
.ONESHELL:
.DELETE_ON_ERROR:
.DEFAULT_GOAL := verify
ROOT := $(abspath ../../../..)
OUT ?= $(ROOT)/build/public-work
D := $(abspath $(OUT))
P := $(CURDIR)
O := $(P)/observed
SC := $(P)/../observed/settlement
CAT := $(P)/../../tests/catalog.json
MANDATE ?= $(ROOT)/../omega-mandate
HALO ?= $(ROOT)/../omega-halo
EV ?= $(ROOT)/../omega-evidentia
MILLION ?= $(ROOT)/../omega-million
H := $(HALO)/src/halo_compute_policy.om
B := $(MANDATE)/src/budget_coord.om
G := $(MANDATE)/src/gate_b_net.om
OMC ?= $(ROOT)/seed/out/omc
ALT ?= $(HOME)/.local/bin/omc-6c562dd1
MAC ?= $(HOME)/.local/bin/omc
LEAN ?= $(HOME)/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean
INSPECTOR ?= $(HOME)/.local/bin/omega-inspector
A := $(ROOT)/evidence/DO-GPU-BURST-20261214
C := $(ROOT)/evidence/DO-M11-ADMISSION-20261214
T := timeout -k 10s 165s
BOX := $(T) env -i PATH=/usr/bin:/bin bwrap --unshare-all --new-session --die-with-parent --bind "$$PWD" /w --chdir /w --dev /dev --proc /proc --
export LC_ALL := C
pin = printf '%s  %s\n' '$(1)' '$(2)' | shasum -a 256 --quiet -c -
.PHONY: theory portable mac previous units build replay controls simulate verify

theory:
	mkdir -p -m700 "$(D)"
	$(T) "$(LEAN)" -j1 -DwarningAsError=true Peer.lean > "$(D)/axioms.txt"
	cmp "$(D)/axioms.txt" observed/axioms.txt
	cat Peer.lean False.lean.in > "$(D)/False.lean"
	rc=0; $(T) "$(LEAN)" -j1 "$(D)/False.lean" > "$(D)/False.txt" ||rc=$$?; test $$rc = 1
	test "$$(grep -c 'is false' "$(D)/False.txt")" = 4

portable:
	mkdir -p -m700 "$(D)"
	$(call pin,ea64b9e88499de55c5288d2a4a219bb1570d561e168a31c8811b322b585a215e,$(H))
	$(call pin,7bb8d14eb935da29213d04622d307f922d5941a0fa2e793cc01ed5a98ca0093b,$(B))
	$(call pin,88d83f9a23a1ac5fce21db2424fa8e1f8411e7f430ebdbe98dd8d8d480b36fd8,$(G))
	$(call pin,c943bca7897083ca03ba5f2567d53cd26f79d9cf04104476233625c4320c86c1,observed/a.policy)
	$(call pin,5811bee5a439e3413ff25ee7add8973a205e7fc52d92d775e844cc515b0e7e1e,observed/b.policy)
	sed -n '/^fn gb_u64_le /,/^fn gb_rd_u64_le /{ /^fn gb_rd_u64_le /!p; }' "$(G)" > "$(D)/logic.om"
	sed -n '/^const BG_/p; /^global bg_state /p; /^fn bg_st_get /,/^fn bg_build_reply /{ /^fn bg_build_reply /!p; }; /^fn bg_copy_state /,/^fn bg_load_state /{ /^fn bg_load_state /!p; }; /^fn bg_find_occ /,/^fn bg_handle_reserve /{ /^fn bg_handle_reserve /!p; }; /^fn bg_write_commit /,/^fn bg_handle_commit /{ /^fn bg_handle_commit /!p; }' "$(B)" >> "$(D)/logic.om"
	sed -n '/^const HCP6_JOB_/p; /^fn hcp6_job_kind_ok /,/^fn hcp6_adr47_compute_admit /{ /^fn hcp6_adr47_compute_admit /!p; }; /^fn hcp6_cortex_isolation_ok /,/^fn hcp6_min_specialist_loads /{ /^fn hcp6_min_specialist_loads /!p; }' "$(H)" >> "$(D)/logic.om"
	$(call pin,1145bd0d7ffccc39c97bd5967bb5d1ef6e166eee135c1f1670ff84b882352c89,$(D)/logic.om)
	sed -n '/^const DO_MAX_CENTS_CAP /p' ../../rates.om > "$(D)/declarations"
	sed -n '/^text sc_head /p' ../close.om >> "$(D)/declarations"
	cd "$(D)"; { echo om2; cat declarations; \
	  grep -hE '^(const|global|text) ' logic.om "$(P)/engine.om" "$(P)/model.om"; \
	  grep -hvE '^(const|global|text) ' logic.om "$(P)/engine.om" "$(P)/model.om"; } > mpmodel.om
	$(call pin,422d19dabaa8f03027b9e99f5dae3fab112927710eef496511e4eab4e125ca1e,$(D)/mpmodel.om)
	cd "$(D)"; for i in a b; do \
	  o="$(SC)/$$i.tsv"; cut -f2 "$$o" | sed -n '4,5p' | tr -d '\n' > "$$i.ids"; \
	  { sed -n '3p' "$$o" | cut -f2 | tr -d '\n'; cat "$(O)/$$i.policy"; } | shasum -a256 | cut -c1-32 | xxd -r -p > "$$i.occ"; \
	  { cat "$(O)/$$i.policy" "$$i.ids" "$$i.occ"; head -n2 "$$o"; } > "$$i.input"; \
	done
	cd "$(D)"; { head -c 288 a.input; head -n2 "$(SC)/a.tsv" | sed 's/1696/1640/'; } > over; \
	  { printf '1\t0'; tail -c +4 a.input; } > personal; \
	  { head -c 288 a.input; head -n2 "$(SC)/a.tsv" | sed 's/1647/1648/'; } > sum; \
	  { head -c 288 b.input; head -n2 "$(SC)/b.tsv" | sed 's/124/0124/'; } > leading; \
	  head -c 287 b.input > short
	$(T) "$(INSPECTOR)" scan --strict "$(D)/mpmodel.om"

define model
cd "$(D)"; for k in a b; do $(T) ./$(1) < "$$k.input" > "$$k.states"; done; \
  shasum -a256 --quiet -c "$(O)/states.sha256"; \
  for n in personal over short leading sum; do \
    want=65; case "$$n" in personal) want=77;; over) want=66;; esac; \
    rc=0; $(T) ./$(1) < "$$n" > rejected || rc=$$?; test $$rc = $$want; test ! -s rejected; \
  done
endef

mac: portable theory
	$(call pin,31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72,$(MAC))
	cd "$(D)"; { printf 'target a64macos\n'; cat mpmodel.om; } | $(T) "$(MAC)" > mpmodel.mac; \
	  chmod 700 mpmodel.mac; codesign -s - -f mpmodel.mac; codesign --verify --strict mpmodel.mac
	$(call pin,b49b99b3d3d71f73d402b2d342f30233ce5aca32f534cf5c13b6add63d7062de,$(D)/mpmodel.mac)
	$(call model,mpmodel.mac)
	@echo PUBLIC_WORK_MAC_PASS

previous:
	$(MAKE) -C ../omzg build OUT="$(D)/prior" EV="$(EV)" MILLION="$(MILLION)" OMC="$(OMC)"

units: portable previous
	cd "$(D)/prior"; sha256sum --quiet -c "$(P)/../omzg/observed/units.sha256"
	cp "$(D)/prior/"{genesettle.om,genetrial.om} "$(D)"
	cd "$(D)"; for j in mpwork mptrial; do \
	  main=genesettle.om; lib=(logic.om "$(P)/engine.om" "$(P)/link.om"); edit=''; \
	  if test "$$j" = mptrial; then main=genetrial.om; lib+=("$(P)/trial.om"); edit='s/^result = do_api_create cs st$$/result = mt_pre cs st/'; fi; \
	  { sed '/^fn /,$$d' "$$main"; grep -hE '^(const|text|global) ' "$${lib[@]}"; \
	    sed -n '/^fn /,$$p' "$$main" | sed -f "$(P)/link.sed" -e "$$edit"; \
	    grep -hvE '^(const|text|global) ' "$${lib[@]}"; } > "$$j.om"; \
	done; sha256sum --quiet -c "$(O)/units.sha256"
	cd "$(D)"; if grep -E 'mt_pre|FIXTURE_CREATE|fn bg_sign_rec' mpwork.om; then exit 1; fi; \
	  grep -Fx 'result = mt_pre cs st' mptrial.om; grep -Fx 'result = do_api_create cs st' mpwork.om
build: units
	$(call pin,6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173,$(OMC))
	$(call pin,34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3,$(ALT))
	cd "$(D)"; for j in mpwork mptrial mpmodel; do \
	  $(T) "$(INSPECTOR)" scan --strict "$$j.om"; \
	  $(T) "$(OMC)" < "$$j.om" > "$$j"; $(T) "$(ALT)" < "$$j.om" > "$$j.old"; \
	  chmod 700 "$$j" "$$j.old"; \
	done; sha256sum --quiet -c "$(O)/linux.sha256"
	$(call model,mpmodel)
	$(call model,mpmodel.old)
	cp -R "$(D)/prior/"{zk,evidentia_kernel_v2,evidentia_store,budget.omev2,settlement-packet} "$(D)"
	cp "$(D)/mpwork" "$(D)/public-work"
	$(T) sh "$(ROOT)/om/tls/build.sh" -p "$(OMC)" "$(D)/public-work"
	$(call pin,cb5a72b31aa42980ec69f3b9766df42b54e2d1acec6ae4017862972573776f67,$(D)/public-work)

replay: build
	cd "$(D)"
	for app in mpwork.old public-work; do
	  mkdir -m700 "$$app.r"
	  cd "$$app.r"
	  cp -R ../{zk,evidentia_kernel_v2,evidentia_store,budget.omev2,settlement-packet} .
	  cp "../$$app" runner
	  cp "$(CAT)" catalog
	  for k in a b; do
	    src="$(A)"; params=(60 300 1636 1696 11 0)
	    if test "$$k" = b; then src="$(C)"; params=(49 270 1647 1696 32 124); fi
	    cp "$$src/results.tar.gz" "$$k"
	    cp "$$src/inputs.sha256" "$$k.payload"
	    cp "$$src/MANIFEST.sha256" "$$k.job"
	    cp "$(O)/$$k.policy" workload.tsv
	    id=$$(sha256sum "$(SC)/$$k.tsv" | cut -d' ' -f1)
	    $(BOX) ./runner replay h200 140 447 "$${params[@]}" "$$k.payload" "$$k.job" "$$k" <catalog >"$$k.log"
	    test -d "$$k.permit/COMPLETE"
	    cmp "$$k.permit/outcome.tsv" "$(SC)/$$k.tsv"
	    cmp "$$k.permit/Settlement.omzg" "$(P)/../omzg/observed/$$k.omzg"
	    cat "$$k.permit/"{Reservation,Settlement}.state | cmp - "../$$k.states"
	    $(BOX) ./runner verify "$$k" "$$id" "$$k.payload" "$$k.job" > "$$k.check"
	    grep -Fx MANDATE_IMAGE_VERIFIED "$$k.check"
	    grep -Fx SETTLEMENT_VERIFIED "$$k.check"
	  done
	  cd ..
	done
	echo ARCHIVES_OK

controls: replay
	cd "$(D)/public-work.r"
	id=$$(sha256sum "$(SC)/a.tsv" | cut -d' ' -f1)
	mkdir -m700 clean
	cp a.permit/{Reservation,Settlement}.state clean
	for mutation in shorter longer hold final swap absent ticket cross kind empty; do
	  cp clean/*.state a.permit/
	  cp "$(O)/a.policy" workload.tsv
	  case "$$mutation" in
	    shorter) head -c 2591 clean/Reservation.state >a.permit/Reservation.state;;
	    longer) printf X >>a.permit/Settlement.state;;
	    hold) cp b.permit/Reservation.state a.permit/;;
	    final) cp b.permit/Settlement.state a.permit/;;
	    swap) cp clean/Reservation.state a.permit/Settlement.state;;
	    absent) mv a.permit/Reservation.state absent;;
	    ticket) printf X >>workload.tsv;;
	    cross) cp "$(O)/b.policy" workload.tsv;;
	    kind) sed 's/^1/2/' "$(O)/a.policy" >workload.tsv;;
	    empty) : >workload.tsv;;
	  esac
	  rc=0
	  $(BOX) ./runner verify a "$$id" a.payload a.job >"$$mutation.log" 2>&1 || rc=$$?
	  echo "$$mutation $$rc"
	  test $$rc = 76
	  if grep -Eq '^(MANDATE_IMAGE_VERIFIED|SETTLEMENT_VERIFIED)$$' "$$mutation.log"; then exit 1; fi
	done
	cp clean/*.state a.permit/
	cp "$(O)/a.policy" workload.tsv
	$(BOX) ./runner verify a "$$id" a.payload a.job | grep -Fx MANDATE_IMAGE_VERIFIED
	echo MUTANTS_OK

simulate: build
	t="$(D)/fixtures"; z="$(D)"; bin="$(D)"
	catalog="$(CAT)"
	modes="ok timeout private raw link missingrow occupied wrongtool missing changed revoked uncertain refuse noopt dirty cell blind kind extra job payload badlen short"
	mkdir -m700 "$$t"; cd "$$t"
	for mode in $$modes;do
	    mkdir -m700 "$$mode";cd "$$mode";cp -R "$$z"/{zk,evidentia_kernel_v2,evidentia_store,budget.omev2,settlement-packet} .;cp "$$bin"/{mpwork,mptrial} .;cp "$$catalog" catalog
	  review=$$'1\t1\t1\t1\t0\t0\t1';input=$$(sha256sum catalog|cut -d' ' -f1);job=$$(printf %s "$$mode"|sha256sum|cut -d' ' -f1)
	  case "$$mode" in
	  wrongtool) printf X >> settlement-packet;;
	  private) review=$$'1\t0\t1\t1\t0\t0\t1';;
	  noopt) review=$$'1\t1\t0\t1\t0\t0\t1';;
	  dirty) review=$$'1\t1\t1\t0\t0\t0\t1';;
	  raw) review=$$'1\t1\t1\t1\t1\t0\t1';;
	  cell) review=$$'1\t1\t1\t1\t0\t1\t1';;
	  blind) review=$$'1\t1\t1\t1\t0\t0\t0';;
	  kind) review=$$'5\t1\t1\t1\t0\t0\t1';;
	  extra) review=$$'1\t1\t2\t1\t0\t0\t1';;
	  job) job=$$input;;
	  payload) input=$$job;;
	  esac
	  printf '%s\t%s\t%s\n' "$$review" "$$input" "$$job" >policy
	  case "$$mode" in
	  missingrow) :;;
	  link) ln -s policy workload.tsv;;
	  badlen) cp policy workload.tsv;printf X >>workload.tsv;;
	  short) head -c 143 policy >workload.tsv;;
	  *) cp policy workload.tsv;;
	  esac
	  run=($(BOX)proc /proc --)
	  rc=0;"$${run[@]}" ./mptrial burst h200 140 447 60 300 "$$(date +%s)" --max-cents 53 --image fixture --ssh-key fixture --bundle catalog --remote-cmd "$$mode" --out result <catalog > log 2> err ||rc=$$?
	  echo "$$mode $$rc";case "$$mode" in
	  ok|timeout) want=0;if test "$$mode" = timeout;then want=124;fi;test "$$rc" = "$$want"
	  test -d result.permit/COMPLETE;test -f result.permit/Settlement.omzg;test -f result.permit/Settlement.state
	  cut -f2,7 dry.tsv | cmp - <(printf 'RESERVE\t53\nDESTROYED\t8\n')
	  id=$$(sed -n 's/.* outcome_sha256=//p' log);"$${run[@]}" ./mpwork verify result "$$id" catalog "$$mode" > verify.log
	  grep -Fx MANDATE_IMAGE_VERIFIED verify.log;grep -Fx SETTLEMENT_VERIFIED verify.log;grep -Fq "mode=2 remote_rc=$$want debit_cents=8 " log;;
	  occupied|missing|changed|revoked) test "$$rc" = 78;cut -f2,7 dry.tsv |cmp - <(printf 'RESERVE\t53\nDESTROYED\t8\n');test -s result.permit/Reservation.state;if test "$$mode" = revoked;then grep -Fxq FIXTURE_DELETE log;test ! -e result;fi;;
	  uncertain) test "$$rc" = 72;cut -f2,7 dry.tsv |cmp - <(printf 'RESERVE\t53\nUNRESOLVED\t53\n');;
	  refuse) test "$$rc" = 71;cut -f2,7 dry.tsv |cmp - <(printf 'RESERVE\t53\nDECLINED\t0\n');;
	  *) test "$$rc" = 78;test ! -e result.permit;test ! -e dry.tsv;if grep -q FIXTURE_CREATE log;then exit 1;fi;;
	  esac
	  if test "$$mode" != ok && test "$$mode" != timeout;then test ! -e result.permit/COMPLETE;test ! -e result.permit/Settlement.state;if grep -q SETTLEMENT_SEALED log;then exit 1;fi;fi
	cd ..;done;echo FULL_SIM_OK

verify: theory controls simulate
	@echo PUBLIC_WORK_CHECKED
