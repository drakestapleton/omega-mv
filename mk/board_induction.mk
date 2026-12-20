# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
OUT_DIR ?= build
BI_OUT := $(OUT_DIR)/board-induction
BI_OMC ?= seed/out/omc
BI_INSPECT ?= omega-inspector
BI_UNITS = src/turing/ty_core_lib.om $(filter %board_core.om,$^) src/turing/$*.om
.PRECIOUS: $(BI_OUT)/%.om
$(BI_OUT)/%.om: src/turing/ty_core_lib.om src/turing/%.om mk/board_induction.mk
	@mkdir -p $(@D)
	@grep -hE '^(om2$$|global |const |text )' $(BI_UNITS) > $@.tmp
	@grep -hvE '^(om2$$|global |const |text )' $(BI_UNITS) >> $@.tmp
	@mv $@.tmp $@

$(BI_OUT)/%: $(BI_OUT)/%.om $(BI_OMC)
	$(BI_INSPECT) scan $< --strict --json
	$(BI_OMC) < $< > $@.tmp && chmod 700 $@.tmp && mv $@.tmp $@

.PHONY: test-board-induction
test-board-induction: $(BI_OUT)/board_induce $(BI_OUT)/board_oracle
	@cd $(BI_OUT) && set -e; for p in Q R; do \
	  printf %s "$$p" | ./board_oracle > $$p.data 2> $$p.ref; \
	  ./board_induce < $$p.data > $$p.next; \
	  ./board_induce < $$p.next > $$p.result; \
	  cmp $$p.result $$p.ref; cat $$p.result; mv $$p.next $$p.lesson; \
	done
	@cd $(BI_OUT) && set -e; cp Q.lesson broken; printf X | dd of=broken bs=1 seek=80 conv=notrunc 2>/dev/null; \
	  cp Q.data mismatch; printf 0 | dd of=mismatch bs=1 seek=63 conv=notrunc 2>/dev/null; printf '%064d' 0 >flat; \
	  for f in broken mismatch flat; do rc=0; ./board_induce < $$f >failed || rc=$$?; test ! -s failed; \
	  case $$f in broken) test "$$rc" = 65;; *) test "$$rc" = 67;; esac; echo "$$f rejected $$rc"; done

# XL1. Only the learner and the BI1 executable share the board predicate.
$(BI_OUT)/board_induce.om $(BI_OUT)/xlang.om: src/turing/board_core.om

.PHONY: test-xlang
test-xlang: test-board-induction $(BI_OUT)/xlang $(BI_OUT)/xlang_cases $(BI_OUT)/xlang_schedule
	@set -eu; cd $(BI_OUT); : >none; \
	for id in S L A C T U Y V G 2 4 8; do \
	  for stage in F H P D; do printf '%s%s' "$$id" "$$stage" | ./xlang_cases > "$$id.$$stage"; done; \
	done; \
	for test in none:S:S R.lesson:S:RS Q.lesson:S:QS none:U:U none:T:T S.mem:T:ST \
	  RS.mem:T:RST RS.mem:C:RSC RS.mem:L:RSL S.mem:L:SL S.mem:C:SC RS.mem:A:RSA \
	  RS.mem:G:RSG RS.mem:Y:RSY RS.mem:V:RSV S.mem:2:S2 S2.mem:4:S24 S24.mem:8:S248 S248.mem:8:chain; do \
	  lib=$${test%%:*}; task=$${test#*:}; task=$${task%%:*}; job=$${test##*:}; \
	  echo "RUN $$job"; \
	  { printf F; cat "$$lib" "$$task.F"; } | ./xlang >"$$job.proposal"; \
	  { printf A; cat "$$job.proposal" "$$task.H"; } | ./xlang >"$$job.next"; \
	  { printf P; cat "$$job.next"; } | ./xlang >"$$job.predict"; \
	  cmp "$$job.predict" "$$task.P"; \
	  { printf D; cat "$$job.next"; } | ./xlang >"$$job.far"; \
	  cmp "$$job.far" "$$task.D"; \
	  mv "$$job.next" "$$job.mem"; echo "$$job matched"; \
	done
	@set -eu; cd $(BI_OUT); \
	for test in none:L none:C none:A S.mem:A R.lesson:A QS.mem:A U.mem:L; do \
	  lib=$${test%%:*}; task=$${test##*:}; echo "BUDGET $$test"; \
	  rc=0; { printf F; cat "$$lib" "$$task.F"; } | ./xlang >denied || rc=$$?; \
	  echo "exit=$$rc"; test "$$rc" = 66; test ! -s denied; \
	done; \
	cp RS.mem bad; printf '?' | dd of=bad bs=1 seek=156 conv=notrunc 2>/dev/null; \
	rc=0; { printf P; cat bad; } | ./xlang >denied || rc=$$?; \
	echo "checksum=$$rc"; test "$$rc" = 65; test ! -s denied; \
	rc=0; { printf A; cat S.proposal U.H; } | ./xlang >denied || rc=$$?; \
	echo "unrelated=$$rc"; test "$$rc" = 67; test ! -s denied; \
	./xlang_schedule <RSC.predict; \
	rc=0; ./xlang_schedule <SL.predict >denied || rc=$$?; \
	echo "wrong_table=$$rc"; test "$$rc" = 67; test ! -s denied
	@set -eu; cd $(BI_OUT); { printf V; cat RSA.mem; } | ./xlang; \
	rc=0; { printf V; cat RSL.mem; } | ./xlang >denied || rc=$$?; \
	echo "wrong_audit=$$rc"; test "$$rc" = 65; test ! -s denied

.PHONY: test-selective-recall
test-selective-recall: test-xlang $(BI_OUT)/recall_bench
	@set -eu; cd $(BI_OUT); \
	for t in T C L A G Y V; do \
	  { printf F; cat RS.mem "$$t.F"; } >"$$t.request"; \
	  ./xlang <"$$t.request" >"$$t.new" 2>"$$t.nlog"; \
	  { printf B; cat RS.mem "$$t.F"; } | ./xlang >"$$t.gold" 2>"$$t.blog"; \
	  cmp "$$t.new" "$$t.gold"; cmp "$$t.new" "RS$$t.proposal"; \
	  case $$t in T) mask=0; grep -q ' cells=0 ' "$$t.nlog";; A|Y) mask=3;; *) mask=2;; esac; \
	  grep -q " used=$$mask .* exhaustive=0 " "$$t.nlog"; \
	  grep -q ' cells=8192 ' "$$t.blog"; \
	  echo "MATCH $$t"; tail -1 "$$t.nlog"; tail -1 "$$t.blog"; \
	done; grep -q 'xyd' chain.proposal
