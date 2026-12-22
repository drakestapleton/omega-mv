# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Host-only controls. No service, checkpoint, cache, network call or device is needed.
include Makefile
.DEFAULT_GOAL := check
EXE := $(if $(filter Darwin,$(shell uname -s)),.mac,)
HOST_UNITS := control request response tokenize stream records index seal compare hidden mockhidden fixture pulsebits plan rank attention modecheck witness select peer
M ?= $(OMEGA)/docs/evidence/q36-tile-t01-20261217/checkpoint.sha256
F := fixtures
.PHONY: check check-frames check-import check-transport check-invariants
check: check-invariants check-frames check-transport check-import
	@echo "Q36 host controls PASS"

# A rejected control must exit with the intended code.
define status
rc=0; $(1) || rc=$$?; if test "$$rc" != "$(2)";then echo "unexpected status $$rc (expected $(2)) at $(3)" >&2;exit 1;fi
endef

check-invariants: $(addprefix $(OUT)/,$(addsuffix $(EXE),$(HOST_UNITS)))
	@set -euo pipefail; b=$(OUT); \
	$$b/control$(EXE); d=$$(mktemp -d "$$b/control.XXXXXXXX"); \
	$$b/control$(EXE) x >"$$d/mini"; $$b/index$(EXE) "$$d/mini"|cmp - <(printf 'w\t63\t4\tBF16\t2\n'); \
	$(call status,$$b/index$(EXE) "$$d/mini" invalid >/dev/null,3,index-mode); \
	$(call status,$$b/control$(EXE) xx,141,e4m3); \
	$(call status,$$b/control$(EXE) xxx,143,bf16); \
	$$b/pulsebits$(EXE); $(call status,$$b/pulsebits$(EXE) x,133,bits); \
	printf '1\t511\t0\t128\n' | $$b/plan$(EXE) |grep 'QTake.*511' >/dev/null; \
	$(call status,printf '1\t511\t3\t128\n' | $$b/plan$(EXE) >/dev/null,67,profile); \
	printf '1\t0\n'|$$b/request$(EXE) $(F)/case.ids |grep -F '"prompt":[17]' >/dev/null; \
	$(call status,printf '2\t0\n'|$$b/request$(EXE) $(F)/case.ids >/dev/null,67,length); \
	printf '1\t511\t127\t128\n' | $$b/plan$(EXE) |grep -F 'PROFILE := 127' >/dev/null; \
	$(call status,printf '1\t511\t128\t128\n'|$$b/plan$(EXE) >/dev/null,67,mask); \
	echo 'Arithmetic, perturbation, schedule and request controls PASS'

check-frames: check-invariants
	@set -euo pipefail; umask 077; b=$(OUT); f=$(F); d=$$(mktemp -d "$$b/frames.XXXXXXXX"); echo "$$d"; \
	for k in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16;do \
	  printf '%s\n' "$$k" |$$b/fixture$(EXE) >$$d/raw; p=case; case "$$k" in 6|7)p=case-attention;;12|13|14)p=case-peer;;esac; \
	  rc=0; $$b/seal$(EXE) $$f/case.ids $(M) $$f/$$p.plan $$d/raw >$$d/$$k.qcf || rc=$$?; \
	  case "$$k" in 9)test $$rc = 44;;10)test $$rc = 48;;15|16)test $$rc = 84;;*)test $$rc = 0;;esac; \
	  case "$$k" in 0|3|4|5|8|11) \
	    rc=0;printf '99\t1\t36\t36\n'|$$b/modecheck$(EXE) $$d/raw $$d/raw >/dev/null||rc=$$?; \
	    case "$$k-$$rc" in 0-0|3-210|4-211|5-209|8-207|11-212) :;;*) echo "mode check $$k status $$rc";exit 1;;esac;; \
	  esac; \
	  if test $$k = 8;then \
	    $(call status,printf '99\t1\t36\t36\n'|$$b/modecheck$(EXE) $$d/raw $$d/raw >/dev/null,207,missing-layer); \
	    $(call status,$$b/select$(EXE) 1 <$$d/raw >/dev/null,6,selected-missing); \
	  fi; \
	  if test $$k = 0;then \
	    $$b/seal$(EXE) $$f/wrong.ids $(M) $$f/$$p.plan $$d/raw >$$d/wrong.qcf; \
	    $(call status,$$b/seal$(EXE) $$f/case.ids $$f/case.ids $$f/case.plan $$d/raw >/dev/null,63,manifest); \
	    $(call status,printf '0\t0\t0\n' |$$b/compare$(EXE) $$d/raw $$d/raw >/dev/null,81,unbound); \
	    printf '99\t1\t36\t36\n'|$$b/modecheck$(EXE) $$d/raw $$d/raw >$$d/self.tsv; \
	    $(call status,printf '99\t1\t36\t1000\n'|$$b/modecheck$(EXE) $$d/raw $$d/raw >/dev/null,204,profile-tag); \
	    $$b/select$(EXE) 1 <$$d/raw|cmp - $$d/raw; \
	    head -c 35 $$d/raw >$$d/partial; \
	    $(call status,$$b/seal$(EXE) $$f/case.ids $(M) $$f/case.plan $$d/partial >/dev/null,45,short); \
	  fi; \
	done; \
	$(call status,printf '17\n'|$$b/fixture$(EXE) >/dev/null,67,kind); \
	for t in 0:0:0 1:0:0 2:0:0 3:0:55 4:0:94 5:0:94 8:0:58 8:2:58 11:0:94 12:4:0 12:5:58 12:0:58 13:5:0 13:2:0 14:3:0 wrong:0:83;do \
	  IFS=: read -r k scope exp <<<"$$t"; rc=0; \
	  printf '0\t0\t%s\n' "$$scope"|$$b/compare$(EXE) $$d/0.qcf $$d/$$k.qcf >$$d/$$k-$$scope.tsv ||rc=$$?; \
	  test "$$rc" = "$$exp" || { echo "comparison $$t got $$rc";exit 1; }; \
	done; \
	sed -n '11,14p' $$d/1-0.tsv|cut -f7-10,21,28-31|cmp - $$f/permuted.tsv; \
	sed -n '11,14p' $$d/2-0.tsv|cut -f7-10,21,28-31|cmp - $$f/exchanged.tsv; \
	printf '0\n'|$$b/attention$(EXE) $$d/6.qcf >$$d/positive.tsv; \
	$(call status,printf '0\n'|$$b/attention$(EXE) $$d/7.qcf >$$d/device.tsv,19,attention); \
	sed -n '2p' $$d/device.tsv|cut -f18-19|cmp - <(printf '0\t1\n'); \
	printf '0\t2\t0\n'|$$b/rank$(EXE) $$f/case.ids $$d/0.qcf $$d/0.qcf >$$d/exact.tsv; \
	$(call status,printf '0\t2\t0\n'|$$b/rank$(EXE) $$f/wrong.ids $$d/0.qcf $$d/0.qcf >/dev/null,126,rank-binding); \
	$(call status,printf '0\t2\t0\n'|$$b/rank$(EXE) $$f/case.ids $$d/0.qcf $$d/4.qcf >/dev/null,122,flat); \
	$(call status,printf '0\t2\t0\n'|$$b/rank$(EXE) $$f/case.ids $$d/0.qcf $$d/5.qcf >/dev/null,121,nonfinite); \
	$(call status,printf '0\t2\t0\n'|$$b/rank$(EXE) $$f/case.ids $$d/0.qcf $$d/11.qcf >/dev/null,124,pick); \
	printf '0\t0\t1\t0\t1\t2\n' | $$b/witness$(EXE) $$f/case.ids $$d/0.qcf >$$d/witness; \
	tail -1 $$d/witness|cut -f5-7|cmp - <(printf '0\t1\t1.000000000000e0\n'); \
	$(call status,printf '0\t0\t0\t0\t1\t2\n' | $$b/witness$(EXE) $$f/case.ids $$d/0.qcf >/dev/null,215,identical-pair); \
	$(call status,printf '0\t0\t1\t0\t1\t2\n' | $$b/witness$(EXE) $$f/case.ids $$d/3.qcf >/dev/null,214,duplicated-expert); \
	rm $$d/raw $$d/*.qcf;echo 'Trace scope, identity, route alignment, numerical and winner controls PASS'

check-transport: check-invariants
	@set -euo pipefail; umask 077; b=$(OUT); f=$(F); d=$$(mktemp -d "$$b/transport.XXXXXXXX"); echo "$$d"; \
	$$b/tokenize$(EXE) <$$f/chat.json |grep -F '"add_special_tokens":false' >/dev/null; \
	$(call status,printf '{}\n'|$$b/tokenize$(EXE) >/dev/null,16,chat); \
	{ cat $$f/data.sse;echo; }|$$b/stream$(EXE) >$$d/response 2>$$d/usage; \
	printf 'Σ = 8'|cmp - $$d/response;printf '6\t2\t1\t6\n'|cmp - $$d/usage; \
	$(call status,$$b/stream$(EXE) <$$f/data.sse >$$d/partial,45,truncated);test ! -s $$d/partial; \
	{ sed 's/"total_tokens":8/"total_tokens":7/' $$f/data.sse;echo; } >$$d/wrong; \
	$(call status,$$b/stream$(EXE) <$$d/wrong >$$d/partial,39,usage);test ! -s $$d/partial; \
	$$b/records$(EXE) $$f/handover.txt $$f/citations.txt $$f/citations.topics >$$d/alignment 2>$$d/report 3>$$d/alternatives; \
	tail -1 $$d/report|cmp - <(printf '2\t2\t2\t4\t8\t1\t2\t1\t9\t20\t1\t2\t1\t1\t0\t1\t1\t1\n'); \
	for list in '1 and 2' '1 AND 2' '1,2' '1, and 2' '1,  2';do \
	  sed "s/Records 1, 2/records $$list/" $$f/citations.txt >$$d/answer; \
	  $$b/records$(EXE) $$f/handover.txt $$d/answer $$f/citations.topics >$$d/items 2>$$d/score 3>$$d/options; \
	  cmp $$d/items $$d/alignment;tail -1 $$d/score|cut -f12-15|cmp - <(printf '2\t1\t1\t0\n'); \
	done; \
	for list in '1-2' '1–2' '1 through 2' '1 and' '1 2' '1/2' '1 AND' '1 THROUGH 2' '1 OR 2';do \
	  sed "s|Records 1, 2|Records $$list|" $$f/citations.txt >$$d/answer; \
	  $(call status,$$b/records$(EXE) $$f/handover.txt $$d/answer $$f/citations.topics >$$d/items 2>$$d/score 3>$$d/options,35,ambiguous);test ! -s $$d/score; \
	done; \
	sed 's/Record 2 /Record 1 /' $$f/handover.txt >$$d/duplicate; \
	$(call status,$$b/records$(EXE) $$d/duplicate >/dev/null,18,record); \
	echo 'Stream integrity and evidence-attribution controls PASS'

check-import: check-invariants
	@set -euo pipefail; umask 077; b=$(OUT); f=$(F); d=$$(mktemp -d "$$b/import.XXXXXXXX"); echo "$$d"; \
	printf '1\t0\n' | $$b/response$(EXE) $$f/hidden.ids $$f/hidden.json |cut -f1-4 |cmp - <(printf '0\t1\t1\t0\n'); \
	printf '1\t4\n' | $$b/response$(EXE) $$f/case.ids $$f/control-echo.json |cmp - <(printf '4\t1\t1\t0\n'); \
	$(call status,printf '1\t4\n'|$$b/response$(EXE) $$f/wrong.ids $$f/control-echo.json >/dev/null,23,echo); \
	$(call status,printf '1\t4\n'|$$b/response$(EXE) $$f/case.ids $$f/control-unechoed.json >$$d/missing,84,no-echo); \
	$(call status,printf '1\t4\n'|$$b/response$(EXE) $$f/case.ids $$f/control-invalid.json >/dev/null,41,outside); \
	sed 's/"token_ids":\[0\]/"token_ids":[248320]/' $$f/hidden.json >$$d/bad-pick; \
	$(call status,printf '1\t0\n'|$$b/response$(EXE) $$f/hidden.ids $$d/bad-pick >/dev/null,41,vocab); \
	sed 's/"token_ids":\[0\]/"token_ids":[1]/' $$f/hidden.json >$$d/nonmax; \
	$(call status,printf '1\t0\n'|$$b/response$(EXE) $$f/hidden.ids $$d/nonmax >/dev/null,42,non-max); \
	$(call status,printf '1\t1\t46\n'|$$b/peer$(EXE) $$f/hidden.ids $$f/hidden.json >/dev/null,2,unpaired); \
	$(call status,printf '1\t1\t50\n'|$$b/peer$(EXE) $$f/hidden.ids $$f/hidden.json $$f/hidden.json >/dev/null,2,observed); \
	filename=$$(printf '1\t1\n' |$$b/hidden$(EXE) $$f/hidden.ids $$f/hidden.json); test "$$filename" = cmpl-abcdefgh-0.safetensors; \
	sed 's/abcdefgh-0\.safetensors/abcdefgh-0-fedcba99.safetensors/' $$f/hidden.json >$$d/tail; \
	printf '1\t1\n'|$$b/hidden$(EXE) $$f/hidden.ids $$d/tail |cmp - <(printf 'cmpl-abcdefgh-0-fedcba99.safetensors\n'); \
	for tag in 'abcdefghX-0' 'abcdefgh-0-9zz00000' 'abcdefgh-01';do \
	  sed "s/abcdefgh-0.safetensors/$$tag.safetensors/" $$f/hidden.json >$$d/wrong; \
	  $(call status,printf '1\t1\n'|$$b/hidden$(EXE) $$f/hidden.ids $$d/wrong >/dev/null,113,cache-suffix); \
	done; \
	for k in 0 1 2 3; do mkdir "$$d/$$k";printf '%s\n' "$$k" | $$b/mockhidden$(EXE) >"$$d/$$k/$$filename"; \
	  rc=0;printf '1\t1\n'|$$b/hidden$(EXE) $$f/hidden.ids $$f/hidden.json "$$d/$$k/$$filename" >$$d/$$k/raw||rc=$$?; \
	  case "$$k-$$rc" in 0-0|1-109|2-111|3-112) :;;*) echo "cache $$k got $$rc";exit 1;;esac; \
	done; \
	$(call status,printf '4\n'|$$b/mockhidden$(EXE) >/dev/null,67,mock); \
	echo 'Prompt ID, sentinel, log probability and hidden-state import controls PASS'
