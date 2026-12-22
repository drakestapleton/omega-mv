# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
OUT_DIR ?= build
BI_OUT := $(OUT_DIR)/board-induction
BI_OMC ?= seed/out/omc
BI_INSPECT ?= omega-inspector
BI_EVOLVE := $(addprefix src/turing/,rsi_policy.om rsi_rank.om rsi_host.om rsi_state.om rsi_search.om xlang_evolve.om)
BI_UNITS = src/turing/ty_core_lib.om $(filter %board_core.om %xlang_synthesis.om $(BI_EVOLVE),$^) src/turing/$*.om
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
$(BI_OUT)/xlang.om: src/turing/xlang_synthesis.om $(BI_EVOLVE)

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

# KL1 correctness. Each admission receives a frozen proposal from another
# process. All case selection and file handling here belong to the test.
.PHONY: test-knowledge-library
test-knowledge-library: test-selective-recall
	@set -eu; cd $(BI_OUT); \
	for t in S 2 4 8 U a b c d e f g h i j; do \
	 for stage in F H P D; do printf '%s%s' "$$t" "$$stage"|./xlang_cases > "ex$$t.$$stage"; done; \
	done; \
	{ printf K; cat R.lesson; }|./xlang >seed.kl 2>seed.log; \
	cp seed.kl state.kl; \
	for t in S 2 4 8 U a b c d e f g h i j; do \
	 echo "LEARN $$t"; \
	 { printf F; cat state.kl ex$$t.F; }|./xlang >ex$$t.p0 2>ex$$t.log; \
	 tail -1 ex$$t.log; \
	 cat ex$$t.p0 ex$$t.H >ex$$t.admit; \
	 { printf A; cat ex$$t.admit; }|./xlang >ex$$t.kl 2>ex$$t.gate; \
	 tail -1 ex$$t.gate; \
	 for stage in P D; do \
	 { printf "$$stage"; cat ex$$t.admit; }|./xlang >pred 2>verify.log; \
	 cmp pred "ex$$t.$$stage"; \
	 done; \
	 cp ex$$t.kl state.kl; \
	done; \
	{ printf I; cat state.kl; }|./xlang >directory 2>index.log; \
	cat directory; \
	grep -q "^rules=16 " directory; \
	for t in S 2 4 8 U a b c d e f g h i j; do \
	 { printf F; cat state.kl ex$$t.F; }|./xlang >recalled 2>ex$$t.hit; \
	 tail -1 ex$$t.hit; \
	 { printf A; cat recalled ex$$t.H; }|./xlang >duplicate.kl 2>duplicate.log; \
	 tail -1 duplicate.log; \
	 grep -q "rules=16 added=0" duplicate.log; \
	 grep -Eq " hit=[1-9]" ex$$t.hit; \
	done; \
	for t in T C L A G Y V k l m; do \
	 out=target$$t; \
	 if test "$$t" = l; then out=route; fi; \
	 for stage in F H P D; do printf '%s%s' "$$t" "$$stage"|./xlang_cases > "$$out.$$stage"; done; \
	 echo "SOLVE $$t"; \
	 { printf F; cat state.kl $$out.F; }|./xlang >$$out.p0 2>$$out.log; \
	 tail -1 $$out.log; \
	 cat $$out.p0 $$out.H >$$out.admit; \
	 { printf A; cat $$out.admit; }|./xlang >$$out.kl 2>$$out.gate; \
	 tail -1 $$out.gate; \
	 for stage in P D; do \
	 { printf "$$stage"; cat $$out.admit; }|./xlang >pred 2>verify.log; \
	 cmp pred "$$out.$$stage"; \
	 done; \
	done; \
	echo BASE_PASS;
	@set -eu; cd $(BI_OUT); \
	grep -q 'hit=16 ' targetm.log; \
	grep -q 'candidates=2' targetm.log; \
	grep -q 'refs=32768' targetm.gate; \
	grep -q 'opened=5 ' route.log; \
	{ printf F; cat targetk.kl targetk.F; }|./xlang >again 2>again.log; \
	{ printf A; cat again targetk.H; }|./xlang >hot.kl 2>hot.log; \
	{ printf I; cat hot.kl; }|./xlang >ranked 2>hot.log; \
	cat ranked; \
	grep -q 'rank=e/2/' ranked; \
	{ printf F; cat hot.kl route.F; }|./xlang >promoted 2>promote.log; \
	tail -1 promote.log; \
	grep -q 'opened=1 ' promote.log; \
	tail -c 15 promoted >expr1; \
	tail -c 15 route.p0 >expr2; \
	cmp expr1 expr2; \
	for stage in P D; do \
	 { printf "$$stage"; cat promoted route.H; }|./xlang >pred 2>verify.log; \
	 cmp pred "route.$$stage"; \
	done; \
	for stage in F H P D; do printf 'n%s' "$$stage" |./xlang_cases >deep.$$stage; done; \
	printf K|./xlang >empty.kl; \
	{ printf F; cat empty.kl deep.F; }|./xlang >deep.p0; \
	for stage in P D; do \
	 { printf "$$stage"; cat deep.p0 deep.H; }|./xlang >pred 2>verify.log; \
	 cmp pred "deep.$$stage"; \
	done; \
	for t in T C L A G Y V; do \
	 { printf F; cat exS.kl "target$$t.F"; } > "small$$t.request"; \
	 ./xlang <"small$$t.request" >"small$$t.gold" 2>"small$$t.log"; \
	 { printf F; cat state.kl "target$$t.F"; } > "big$$t.request"; \
	 tail -c 15 "small$$t.gold" >expr1; \
	 tail -c 15 "target$$t.p0" >expr2; \
	 cmp expr1 expr2; \
	 { printf D; cat "small$$t.gold" "target$$t.H"; }|./xlang >pred 2>verify.log; \
	 cmp pred "target$$t.D"; \
	done; \
	cp state.kl invalid; \
	printf X|dd of=invalid bs=1 seek=604 conv=notrunc 2>/dev/null; \
	for t in invalid truncated index; do \
	 case "$$t" in truncated) head -c 72 state.kl >invalid;; index) cp state.kl invalid; printf X|dd of=invalid bs=1 seek=1610 conv=notrunc 2>/dev/null;; esac; \
	 rc=0; { printf I; cat invalid; } |./xlang >denied 2>failed.log || rc=$$?; \
	 test "$$rc" = 65; test ! -s denied; echo "$$t rejected $$rc"; \
	done; \
	rc=0; { printf A; cat targetm.p0 targetk.H; }|./xlang >denied 2>badgate || rc=$$?; \
	test "$$rc" = 67; test ! -s denied; echo "wrong holdout rejected $$rc"; \
	rc=0; { printf F; cat exS.kl targetk.F; }|./xlang >denied 2>nohit || rc=$$?; \
	test "$$rc" = 66; test ! -s denied; echo "insufficient rules rejected $$rc"; \
	echo KL_PASS;
	@set -eu; cd $(BI_OUT); \
	{ printf Q; cat state.kl; } >batch; \
	: >answers; \
	for q in targetT targetC targetL targetA targetG targetY targetV; do \
	 cat "$$q.F" >>batch; \
	 tail -c 15 "$$q.p0" >>answers; \
	done; \
	./xlang <batch >batch.out 2>batch.log; \
	cmp answers batch.out; \
	cp batch mixed; \
	cp answers all; \
	for q in targetm route targetk ex8 exj exS ex2 targetA targetm; do \
	 cat "$$q.F" >>mixed; \
	 tail -c 15 "$$q.p0" >>all; \
	done; \
	./xlang <mixed >mixed.out 2>mixed.log; \
	cmp all mixed.out; \
	{ printf Q; cat empty.kl deep.F targetT.F deep.F; }|./xlang >trees 2>trees.log; \
	{ tail -c 15 deep.p0; tail -c 15 targetT.p0; tail -c 15 deep.p0; } >tree.gold; \
	cmp trees tree.gold; \
	rc=0; { cat batch; printf 3; }|./xlang >denied 2>badbatch ||rc=$$?; \
	test "$$rc" = 65; test ! -s denied; echo "bad batch rejected $$rc"; \
	echo BATCH_PASS;
	@set -eu; cd $(BI_OUT); \
	cp state.kl capacity.kl; \
	for id in 041 042 043 044 045 046 047 050 051 052 053 054 055 056 057 060 061; do \
	 echo "CAP $$id"; \
	 for stage in F H P D; do printf "\\$$id%s" "$$stage" |./xlang_cases >"cap.$$stage"; done; \
	 { printf F; cat capacity.kl cap.F; }|./xlang >cap.p0 2>cap.log; \
	 tail -1 cap.log; \
	 rc=0; { printf A; cat cap.p0 cap.H; }|./xlang >next.kl 2>cap.gate || rc=$$?; \
	 tail -1 cap.gate; \
	 if test "$$id" = 061; then \
	  echo "full rc=$$rc"; test "$$rc" = 68; test ! -s next.kl; \
	 else \
	  test "$$rc" = 0; grep -q 'added=1' cap.gate; \
	  for stage in P D; do \
	   { printf "$$stage"; cat cap.p0 cap.H; }|./xlang >pred 2>verify.log; \
	   cmp pred "cap.$$stage"; \
	  done; \
	  mv next.kl capacity.kl; \
	 fi; \
	done; \
	{ printf I; cat capacity.kl; }|./xlang >full.idx 2>index.log; \
	cat full.idx; \
	grep -q '^rules=32 ' full.idx; \
	echo CAPACITY_PASS;
	@set -eu; cd $(BI_OUT); \
	for stage in F H P D; do printf 'r%s' "$$stage"|./xlang_cases >"last.$$stage"; done; \
	{ printf F; cat capacity.kl last.F; }|./xlang >last.p0 2>last.log; \
	tail -1 last.log; \
	grep -q 'hit=32 ' last.log; \
	{ printf A; cat last.p0 last.H; }|./xlang >last.kl 2>last.gate; \
	tail -1 last.gate; \
	grep -q 'refs=2147483648' last.gate; \
	for stage in P D; do \
	 { printf "$$stage"; cat last.p0 last.H; }|./xlang >pred 2>verify.log; \
	 cmp pred "last.$$stage"; \
	done; \
	{ printf I; cat last.kl; }|./xlang >last.idx 2>index.log; \
	grep -q 'I/1/' last.idx; \
	echo SLOT32_PASS;
	@set -eu; cd $(BI_OUT); \
	cp last.kl aged.kl; \
	for round in 1 2 3 4 5 6 7 8; do \
	 for step in 1 2 3 4 5 6 7 8; do \
	  { printf F; cat aged.kl last.F; }|./xlang >again 2>aging.log; \
	  { printf A; cat again last.H; }|./xlang >renew 2>age.gate; \
	  mv renew aged.kl; \
	 done; \
	done; \
	{ printf I; cat aged.kl; }|./xlang >aged.idx 2>verify.log; \
	grep -q '^rules=32 rank=I/33/' aged.idx; \
	cat aged.idx; \
	echo AGING_PASS;

# Supply the archived selective-recall executable in the private output directory.
.PHONY: compare-knowledge-library
compare-knowledge-library: test-knowledge-library
	@set -eu; cd $(BI_OUT); \
	for t in T C L A G Y V; do \
	 { printf F; cat RS.mem "target$$t.F"; } >"base$$t.request"; \
	 ./prior <"base$$t.request" >"base$$t.gold" 2>"base$$t.log"; \
	 tail -c 15 "base$$t.gold" >expr1; \
	 tail -c 15 "target$$t.p0" >expr2; \
	 cmp expr1 expr2; \
	 { printf A; cat "base$$t.gold" "target$$t.H"; }|./prior >old.mem 2>ogate; \
	 for stage in P D; do \
	 { printf "$$stage"; cat old.mem; }|./prior >pred 2>old.log; \
	 cmp pred "target$$t.$$stage"; \
	 done; \
	 echo "$$t prior, KL2, KL16"; tail -1 "base$$t.log"; tail -1 "small$$t.log"; tail -1 "target$$t.log"; \
	done; \
	for t in targetk route targetm; do \
	 for b in RS.mem S248.mem; do \
	 rc=0; { printf F; cat "$$b" "$$t.F"; } |./prior >try 2>old.log ||rc=$$?; \
	 echo "$$b $$t prior=$$rc"; tail -1 old.log; \
	 if test "$$b" = RS.mem || test "$$t" = targetm; then \
	 test "$$rc" = 66; test ! -s try; \
	 else \
	 test "$$rc" = 0; \
	 { printf A; cat try "$$t.H"; }|./prior >base4.mem 2>base4.log; \
	 { printf D; cat base4.mem; }|./prior >pred 2>old.log; \
	 cmp pred "$$t.D"; \
	 fi; \
	 done; \
	done; \
	{ printf F; cat S248.mem exj.F; }|./prior >old5 2>old.log; \
	{ printf A; cat old5 exj.H; }|./prior >old5.mem 2>old.log; \
	rc=0; { printf F; cat old5.mem targetk.F; }|./prior >denied 2>old.log ||rc=$$?; \
	echo "prior sixth fit with five saved rules rc=$$rc"; test "$$rc" = 65; test ! -s denied; \
	echo COMPARE_PASS;

# RM1. Stream requests to one process. Goldens come from independent
# KL1 processes and the case generator, not from a second resident run.
.PHONY: test-resident compare-resident time-resident
test-resident: test-knowledge-library $(BI_OUT)/resident_mutant $(BI_OUT)/resident_bench
	@set -eu; cd $(BI_OUT); \
	{ printf RL; cat state.kl; printf F; cat route.F; printf A; cat route.H; printf DSX; }|./xlang >res1 2>res1.log; \
	{ printf L; tail -c 15 route.p0; printf A; cat route.D route.kl; } >gold1; \
	cmp res1 gold1; \
	grep '^resident=' res1.log; \
	rc=0; printf RLF |./xlang >deny || rc=$$?; test "$$rc" = 65; test ! -s deny; echo INVALID_OK;
	@set -eu; cd $(BI_OUT); \
	cp seed.kl alt.kl; \
	for id in S 2 4 8 U a b c d e f g h i j; do \
	 if test "$$id" = S; then printf 'yx-xy-+........' >alt.expr; else tail -c 15 "ex$$id.p0" >alt.expr; fi; \
	 { printf A; cat alt.kl "ex$$id.F" alt.expr "ex$$id.H"; }|./xlang >alt.next 2>alt.log; \
	 mv alt.next alt.kl; \
	done; \
	{ printf RL; cat state.kl; printf L; cat state.kl; printf L; cat hot.kl; printf L; cat alt.kl; printf F; cat route.F; printf A; cat route.H; printf D; printf C; cat state.kl; printf S; printf X; } |./xlang >swap 2>swap.log; \
	{ printf LLLL; tail -c 15 route.p0; printf A; cat route.D; printf C; cat state.kl; } >swap.gold; \
	cmp swap swap.gold; \
	grep '^resident=' swap.log; \
	grep -q 'rules=16 verified=4 affected=30 ' swap.log; \
	test "$$(grep -c '^resident=L rules=16 verified=0 affected=0 ' swap.log)" = 2; \
	{ printf RL; cat seed.kl; \
	 for id in S 2 4 8 U a b c d e f g h i j; do printf F; cat "ex$$id.F"; printf A; cat "ex$$id.H"; done; \
	 printf SX; } |./xlang >growth 2>growth.log; \
	{ printf L; \
	 for id in S 2 4 8 U a b c d e f g h i j; do tail -c 15 "ex$$id.p0"; printf A; done; \
	 cat state.kl; } >growth.gold; \
	cmp growth growth.gold; \
	test "$$(grep -c '^resident=A .* verified=1 ' growth.log)" = 15; \
	{ printf RL; cat state.kl; printf F; cat targetk.F; printf A; cat targetk.H; printf F; cat targetk.F; printf A; cat targetk.H; printf S; printf F; cat route.F; printf X; }|./xlang >ranks 2>ranks.log; \
	{ printf L; tail -c 15 targetk.p0; printf A; tail -c 15 targetk.p0; printf A; cat hot.kl; tail -c 15 route.p0; } >ranks.gold; \
	cmp ranks ranks.gold; \
	grep -q '^resident=A rules=16 verified=0 ' ranks.log; \
	grep -q 'opened=1 ' ranks.log; \
	{ printf RL; cat capacity.kl; printf F; cat last.F; printf A; cat last.H; printf DSPX; }|./xlang >r32 2>r32.log; \
	{ printf L; tail -c 15 last.p0; printf A; cat last.D last.kl last.P; } >r32.gold; \
	cmp r32 r32.gold; \
	echo RESIDENT_PASS;
	@set -eu; cd $(BI_OUT); \
	for s in F H P D; do printf '!%s' "$$s"|./xlang_cases >"leaf.$$s"; done; \
	{ printf F; cat exi.kl leaf.F; }|./xlang >leaf.p0 2>leaf.fit; \
	{ printf A; cat leaf.p0 leaf.H; }|./xlang >leaf.kl 2>leaf.gate; \
	{ printf K; cat Q.lesson; }|./xlang >queen.kl 2>queen.log; \
	{ printf F; cat empty.kl exS.F; }|./xlang >bare.p0 2>bare.fit; \
	{ printf A; cat bare.p0 exS.H; }|./xlang >bare.kl 2>bare.gate; \
	{ printf RL; cat state.kl; printf F; cat targetm.F; printf L; cat leaf.kl; printf F; cat leaf.F; printf A; cat leaf.H; printf D; printf L; cat state.kl; printf F; cat targetm.F; printf X; } |./xlang >replace 2>replace.log; \
	{ printf L; tail -c 15 targetm.p0; printf L; tail -c 15 leaf.p0; printf A; cat leaf.D; printf L; tail -c 15 targetm.p0; } >replace.gold; \
	cmp replace replace.gold; \
	test "$$(grep -c 'rules=16 verified=1 affected=32768 ' replace.log)" = 2; \
	grep -q '^resident=A rules=16 verified=0 ' replace.log; \
	{ printf RL; cat capacity.kl; for f in state.kl empty.kl bare.kl queen.kl seed.kl exS.kl state.kl capacity.kl; do printf L; cat "$$f"; printf S; done; printf F; cat last.F; printf X; }|./xlang >resize 2>resize.log; \
	{ printf L; for f in state.kl empty.kl bare.kl queen.kl seed.kl exS.kl state.kl capacity.kl; do printf L; cat "$$f"; done; tail -c 15 last.p0; } >resize.gold; \
	cmp resize.gold resize; \
	grep -q 'rules=0 verified=0 .*cells=0' resize.log; \
	grep -q 'rules=32 verified=16 ' resize.log; \
	{ printf RL; cat state.kl; printf F; cat route.F; printf A; cat route.H; printf L; cat alt.kl; printf F; cat route.F; printf A; cat route.H; printf D; printf X; }|./xlang >renewed 2>renewed.log; \
	test "$$(grep -c '^resident=A rules=16 verified=1 ' renewed.log)" = 2; \
	tail -c 4096 renewed >route.got; \
	cmp route.D route.got; \
	{ printf RL; cat state.kl; for t in T C L A G Y V; do printf F; cat "target$$t.F"; done; printf X; }|./xlang >group.out 2>group.log; \
	{ printf L; cat answers; } >group.gold; \
	cmp group.gold group.out; \
	test "$$(grep -c '^resident=F rules=16 verified=0 ' group.log)" = 7; \
	echo TRANSITIONS_PASS;
	@set -eu; cd $(BI_OUT); \
	{ cat state.kl; tail -c 96 exb.admit; }|./resident_mutant >stale.kl; \
	rc=0; ./resident_mutant <state.kl >deny ||rc=$$?; test "$$rc" = 65; test ! -s deny; \
	for cmd in L C; do \
	 rc=0; { printf RL; cat state.kl; printf "$$cmd"; cat stale.kl; printf SX; }|./xlang >deny 2>"stale.$$cmd" ||rc=$$?; \
	 echo "stale dependency $$cmd=$$rc"; \
	 test "$$rc" = 65; \
	 printf L >allowed; \
	 cmp allowed deny; \
	 tail -1 "stale.$$cmd"; \
	 grep -q 'postfix=xyx-+' "stale.$$cmd"; \
	done; \
	cp state.kl bad.kl; \
	printf X |dd of=bad.kl bs=1 seek=149 conv=notrunc 2>/dev/null; \
	for mode in seal truncated ticket badlabel replaylabel dangling oversize; do \
	 printf L >allowed; \
	 { printf RL; cat state.kl; } >broken; \
	 case "$$mode" in \
	 seal) { printf L; cat bad.kl; } >>broken;; \
	 truncated) { printf L; head -c 200 state.kl; } >>broken;; \
	 ticket) { printf F; cat targetA.F; printf L; cat hot.kl; printf A; cat targetA.H; } >>broken; tail -c 15 targetA.p0 >>allowed; printf L >>allowed;; \
	 badlabel) { printf F; cat targetm.F; printf A; cat targetk.H; } >>broken; tail -c 15 targetm.p0 >>allowed;; \
	 replaylabel) { printf F; cat targetk.F; printf A; cat targetk.H; printf F; cat targetk.F; printf A; cat targetm.H; } >>broken; { tail -c 15 targetk.p0; printf A; tail -c 15 targetk.p0; } >>allowed;; \
	 dangling) printf F3 >>broken;; \
	 oversize) printf 'LK1z' >>broken;; \
	 esac; \
	 rc=0; ./xlang <broken >deny 2>rejection ||rc=$$?; \
	 echo "$$mode reject=$$rc"; \
	 case "$$mode" in badlabel|replaylabel) test "$$rc" = 67;; *) test "$$rc" = 65;; esac; \
	 cmp allowed deny; \
	done; \
	echo REJECTIONS_PASS;
	@set -eu; cd $(BI_OUT); \
	{ printf RL; cat state.kl; printf F; cat targetm.F; } >generations; \
	{ printf L; tail -c 15 targetm.p0; } >generations.gold; \
	{ printf L; cat leaf.kl; printf L; cat state.kl; } >round1; \
	printf LL >expected1; \
	for r in 2 4 8 16 32 64 128; do \
	 cat round1 round1 >twice; \
	 mv twice round1; \
	 cat expected1 expected1 >twice; \
	 mv twice expected1; \
	done; \
	cat round1 >>generations; \
	cat expected1 >>generations.gold; \
	{ printf F; cat targetm.F; printf A; cat targetm.H; printf DX; } >>generations; \
	{ tail -c 15 targetm.p0; printf A; cat targetm.D; } >>generations.gold; \
	./xlang <generations >epochs 2>epochs.log; \
	cmp epochs generations.gold; \
	test "$$(grep -c 'verified=1 affected=32768 ' epochs.log)" = 256; \
	echo GENERATIONS_PASS;

# Install the pinned KL1 xlang as prior in the private build directory first.
compare-resident: test-resident
	@set -eu; cd $(BI_OUT); \
	./prior <batch >previous.out 2>previous.log; \
	cmp previous.out answers; \
	for task in targetT targetC targetL targetA targetG targetY targetV last; do \
	 lib=state.kl; \
	 if test "$$task" = last; then lib=capacity.kl; fi; \
	 { printf Q; cat "$$lib" "$$task.F"; } >"$$task.query"; \
	 tail -c 15 "$$task.p0" >"$$task.answer"; \
	 ./prior <"$$task.query" >previous.out 2>previous.log; \
	 cmp previous.out "$$task.answer"; \
	 { printf A; cat "$$task.p0" "$$task.H"; }|./prior >old.kl 2>prior.gate; \
	 cmp old.kl "$$task.kl"; \
	 { printf D; cat "$$task.p0" "$$task.H"; }|./prior >old.D 2>prior.gate; \
	 cmp old.D "$$task.D"; \
	 { printf RL; cat "$$lib"; printf F; cat "$$task.F"; printf A; cat "$$task.H"; printf DSX; }|./xlang >current 2>current.log; \
	 { printf L; cat "$$task.answer"; printf A; cat old.D old.kl; } >old.out; \
	 cmp old.out current; \
	 echo "MATCH $$task"; \
	done; \
	cp targetT.answer expected; \
	rc=0; timeout 10 ./resident_bench <targetL.query >deny 2>reject ||rc=$$?; \
	test "$$rc" = 65; test ! -s deny; echo "incorrect benchmark answer rejected $$rc"; \
	echo PRIOR_PASS;

# Run after compare-resident inside the host's quiet CPU scheduler.
time-resident:
	@set -eu; cd $(BI_OUT); \
	for t in targetT targetC targetL targetA targetG targetY targetV last; do \
	 cp "$$t.answer" expected; \
	 timeout 12 ./resident_bench <"$$t.query" >"$$t.times"; \
	 echo "$$t"; tail -1 "$$t.times"; \
	done; \
	cp answers expected; \
	timeout 12 ./resident_bench <batch >seven.times; \
	echo seven; tail -1 seven.times; \
	for pair in state:state state:hot state:leaf state:alt exi:state; do \
	 from=$${pair%:*}; to=$${pair#*:}; \
	 cp "$$to.kl" expected; \
	 timeout 12 ./resident_bench delta <"$$from.kl" >"$$from-$$to.times"; \
	 echo "$$pair"; tail -1 "$$from-$$to.times"; \
	done; \
	echo TIMING_PASS;

# HK1 only writes private, disposable test fixtures in BI_OUT.
.PHONY: test-hierarchy compare-hierarchy time-hierarchy
test-hierarchy: test-resident
	@set -eu; cd $(BI_OUT); \
	for id in 061 200 201 202 203 204 205 206 207 210 211 212 213 214 215 216 217; do \
	 for stage in F H P D; do printf "\\$$id%s" "$$stage"|./xlang_cases >"h$$id.$$stage"; done; \
	done; \
	{ printf HL; cat capacity.kl; } >learn.in; \
	for id in 061 200 201 202 203 204 205 206 207 210 211 212 213 214 215 216; do \
	 { printf F; cat "h$$id.F"; printf A; cat "h$$id.H"; printf PD; } >>learn.in; \
	done; \
	printf X >>learn.in; \
	: >learn.hk; \
	./xlang 3<>learn.hk <learn.in >learn.out 2>learn.log; \
	grep '^archive=' learn.log|tail -3; \
	grep -q 'archive=48 ' learn.log; \
	cp learn.hk before.hk; \
	{ printf HO; printf F; cat h217.F; printf A; cat h217.H; printf PDX; }|./xlang 3<>learn.hk >new.out 2>new.log; \
	tail -c 8192 new.out >new.pd; \
	cat h217.P h217.D >new.gold; \
	cmp new.gold new.pd; \
	tail -6 new.log; \
	echo GROWTH_PASS; \
	exec 4<learn.out; \
	dd bs=1 count=1 <&4 >ack 2>/dev/null; \
	printf L|cmp - ack; \
	for id in 061 200 201 202 203 204 205 206 207 210 211 212 213 214 215 216; do \
	 dd bs=1 count=15 <&4 >"h$$id.expr" 2>/dev/null; \
	 dd bs=1 count=1 <&4 >ack 2>/dev/null; \
	 printf A|cmp - ack; \
	 for stage in P D; do \
	  dd bs=256 count=1 <&4 >check 2>/dev/null; \
	  cmp check "h$$id.$$stage"; \
	 done; \
	done; \
	cat <&4 >end.out; \
	test ! -s end.out; \
	exec 4<&-; \
	echo PANELS_PASS; \
	{ printf HO; for t in T C L A G Y V; do printf F; cat "target$$t.F"; done; printf X; }|./xlang 3<learn.hk >large7 2>seven.log; \
	{ printf O; cat answers; } >gold7; \
	cmp gold7 large7; \
	grep '^archive=' seven.log|tail -8; \
	echo SEVEN_PASS;
	@set -eu; cd $(BI_OUT); \
	{ printf HO; for id in 061 200 061 061; do printf F; cat "h$$id.F"; done; printf X; } |./xlang 3<learn.hk >cycle.out 2>cycle.log; \
	grep '^archive=' cycle.log; \
	test "$$(grep -c 'reads=1 evicted=1 matched=33 ' cycle.log)" = 2; \
	grep -q 'reads=0 evicted=0 matched=33 ' cycle.log; \
	grep -q 'reads=1 evicted=1 matched=34 ' cycle.log; \
	grep -q '^resident=O rules=8 verified=48 ' cycle.log; \
	test "$$(grep -c '^resident=F rules=8 verified=0 ' cycle.log)" = 4; \
	cp learn.hk promotion.hk; \
	{ printf HOF; cat h061.F; printf A; cat h061.H; printf PDSX; } |./xlang 3<>promotion.hk >use.out 2>use.log; \
	grep -q '^resident=A rules=8 verified=0 ' use.log; \
	dd if=use.out bs=1 skip=17 count=512 2>/dev/null >use.pd; \
	cat h061.P h061.D|cmp - use.pd; \
	dd if=use.out bs=1 skip=529 2>/dev/null >active.kl; \
	{ printf RL; cat active.kl; printf SX; } |./xlang >project.out 2>project.log; \
	{ printf L; cat active.kl; } |cmp - project.out; \
	printf HOX|./xlang 3<promotion.hk >reopened 2>reopen.log; \
	grep -q 'local_ids=1 2 3 4 5 6 12 48 ' seven.log; \
	grep 'local_ids=1 2 3 4 5 12 33 48 ' reopen.log; \
	for t in T C L A G Y V; do \
	 cp learn.hk entry.hk; \
	 { printf HOF; cat "target$$t.F"; printf A; cat "target$$t.H"; printf PDX; } |./xlang 3<>entry.hk >entry.out 2>entry.log; \
	 tail -c 8192 entry.out >entry.pd; \
	 cat "target$$t.P" "target$$t.D"|cmp - entry.pd; \
	done; \
	echo RETENTION_PASS; \
	cp learn.hk bad.hk; \
	rc=0; { printf HOF; cat h217.F; printf A; cat targetA.H; printf X; } |./xlang 3<>bad.hk >deny 2>reject ||rc=$$?; \
	test "$$rc" = 67; cmp learn.hk bad.hk; \
	rc=0; printf HL|./xlang 3<>bad.hk >deny 2>reject ||rc=$$?; \
	test "$$rc" = 69; cmp learn.hk bad.hk; \
	printf Z|dd of=bad.hk bs=1 seek=8470 conv=notrunc 2>/dev/null; \
	cp learn.hk partial.hk; printf Z >>partial.hk; \
	for file in bad.hk partial.hk; do \
	 rc=0; printf HOX|./xlang 3<"$$file" >deny 2>reject ||rc=$$?; \
	 test "$$rc" = 69; test ! -s deny; \
	done; \
	echo ARCHIVE_CONTROLS_PASS;
	@set -eu; cd $(BI_OUT); \
	cp learn.hk restore.hk; \
	for id in 061 200 201 202 203 204 205 206 207 210 211 212 213 214 215 216; do \
	 if test "$$id" = 216; then \
	  cp restore.hk transfer.hk; \
	  { printf HOF; cat h217.F; printf A; cat h217.H; printf PDX; }|./xlang 3<>transfer.hk >transfer.out 2>transfer.log; \
	  grep 'reads=1 evicted=1 matched=48 ' transfer.log; \
	  tail -c 8192 transfer.out|cmp - new.gold; \
	 fi; \
	 { printf HOF; cat "h$$id.F"; printf A; cat "h$$id.H"; printf PDX; }|./xlang 3<>restore.hk >retrieved 2>"h$$id.restore"; \
	 grep -q '^resident=O rules=8 verified=48 ' "h$$id.restore"; \
	 grep -q '^resident=A rules=8 verified=0 ' "h$$id.restore"; \
	 grep -q '^rules=8 added=0 ' "h$$id.restore"; \
	 tail -c 512 retrieved >check; \
	 cat "h$$id.P" "h$$id.D"|cmp - check; \
	done; \
	echo RETRIEVAL_PASS;

# Place the exact previous RM1 executable in BI_OUT/prior.
compare-hierarchy: test-hierarchy
	@set -eu; cd $(BI_OUT); \
	rc=0; { printf RL; cat capacity.kl; printf F; cat h061.F; printf A; cat h061.H; printf X; }|./prior >limit.out 2>limit.log ||rc=$$?; \
	test "$$rc" = 68; echo "prior rule 33 rejected $$rc"; \
	for lib in state capacity; do \
	 : >"$$lib.hk"; \
	 { printf HL; cat "$$lib.kl"; printf X; }|./xlang 3<>"$$lib.hk" >ok 2>"$$lib.load"; \
	 { printf Q; cat "$$lib.kl"; for t in T C L A G Y V; do cat "target$$t.F"; done; } >"$$lib.q"; \
	 ./prior <"$$lib.q" >response 2>reference.log; \
	 cmp response answers; \
	done; \
	{ printf Q; cat capacity.kl h061.F targetT.F; } >switch.q; \
	./prior <switch.q >switch.answer 2>switch.base; \
	{ printf HOF; cat h061.F; printf F; cat targetT.F; printf X; }|./xlang 3<learn.hk >switch.out 2>switch.log; \
	{ printf O; cat switch.answer; }|cmp - switch.out; \
	test "$$(grep -c 'reads=1 evicted=1 ' switch.log)" = 2; \
	cp learn.hk benchmark.hk; \
	cp answers expected; \
	printf Z|dd of=expected bs=1 seek=3 conv=notrunc 2>/dev/null; \
	rc=0; timeout 12 ./resident_bench hot archive <state.q >deny 2>reject ||rc=$$?; \
	test "$$rc" = 65; test ! -s deny; \
	echo HIERARCHY_COMPARE_PASS;

# Run after compare-hierarchy under the host quiet CPU scheduler.
time-hierarchy:
	@set -eu; cd $(BI_OUT); \
	cp answers expected; \
	for pair in state:state capacity:capacity capacity:learn state:learn; do \
	 from=$${pair%:*}; to=$${pair#*:}; \
	 cp "$$to.hk" benchmark.hk; \
	 timeout 12 ./resident_bench hot archive <"$$from.q" >"$$from-$$to.times"; \
	 echo "$$pair"; tail -1 "$$from-$$to.times"; \
	done; \
	cp switch.answer expected; \
	timeout 12 ./resident_bench hot archive <switch.q >switch.times; \
	echo switch; tail -1 switch.times; \
	echo HIERARCHY_TIMING_PASS;

# MP1 automatically learns from accepted single-reference reuse events.
.PHONY: test-memory-policy compare-memory-policy time-memory-policy
test-memory-policy: test-hierarchy
	@set -eu; cd $(BI_OUT); \
	for mode in M N; do \
	 { printf "%sO" "$$mode"; for repeat in 1 2; do for t in T C L A G Y V; do printf F; cat "target$$t.F"; done; done; printf X; }|./xlang 3<learn.hk >"seven$$mode" 2>"seven$$mode.log"; \
	 { printf O; cat answers answers; }|cmp - "seven$$mode"; \
	done; \
	test "$$(grep -c 'memo=1' sevenM.log)" = 7; \
	test "$$(grep -c 'memo=1' sevenN.log)" = 0; \
	echo SEVEN_OK;
	@set -eu; cd $(BI_OUT); \
	warm="061 200 201 202 203 204 061 200 201 202 203 204 061 200 201 202"; \
	shifted="205 206 207 210 211 212 205 206 207 210 211 212 205 206 207 210"; \
	scan="061 200 201 202 203 204 205 206 207 210 211 212 061 200 201 202"; \
	for series in warm shifted scan; do \
	 case "$$series" in \
	 warm) items=$$warm ;; \
	 shifted) items=$$shifted ;; \
	 scan) items=$$scan ;; \
	 esac; \
	 for id in $$items; do printf F; cat "h$$id.F"; printf A; cat "h$$id.H"; done >"$$series.block"; \
	done; \
	cat warm.block warm.block warm.block warm.block warm.block warm.block >prelude; \
	cat shifted.block shifted.block >recent; \
	cat scan.block scan.block scan.block scan.block >pressure; \
	cat prelude recent >first; \
	cat first pressure >all.frames; \
	cp learn.hk learned.hk; \
	{ printf MO; cat first; printf X; } |./xlang 3<>learned.hk >first.out 2>first.log; \
	grep '^policy_lane=1 samples=128 .*selected=1 .*T_ideal_micro=79000000 ' first.log; \
	cp learned.hk reversed.hk; \
	{ printf MO; cat pressure; printf X; } |./xlang 3<>reversed.hk >returned.out 2>returned.log; \
	grep '^policy_lane=1 samples=160 .*selected=0 .*T_ideal_micro=29000000 ' returned.log; \
	cp learn.hk together.hk; \
	{ printf MO; cat all.frames; printf X; } |./xlang 3<>together.hk >combined.out 2>combined.log; \
	cmp reversed.hk together.hk; \
	grep '^policy_lane=' returned.log >resumed.decisions; \
	grep '^policy_lane=' combined.log |cmp - resumed.decisions; \
	cp learn.hk fooled.hk; \
	{ printf MO; cat warm.block warm.block shifted.block warm.block; printf X; } |./xlang 3<>fooled.hk >fooled.out 2>fooled.log; \
	grep '^policy_lane=1 samples=64 .*candidate=1 selected=0 .*T_ideal_micro=-31000000 ' fooled.log; \
	echo DECISIONS_PASS;
	@set -eu; cd $(BI_OUT); \
	cp learned.hk trial.hk; \
	{ printf MOW3; cat warm.block warm.block shifted.block warm.block; printf W1F; cat h205.F; printf W3F; cat h205.F; printf X; }|./xlang 3<>trial.hk >lanes.out 2>lanes.log; \
	grep -q 'lane=1 using=1 ' lanes.log; \
	grep -q 'lane=3 using=0 ' lanes.log; \
	grep -q 'policy_lane=3 samples=64 .*candidate=1 selected=0' lanes.log; \
	{ printf MO; for t in T C L A G Y V; do printf F; cat "target$$t.F"; done; printf X; } |./xlang 3<learned.hk >protected.out 2>protected.log; \
	{ printf O; cat answers; } |cmp - protected.out; \
	test "$$(grep -c 'lane=2 using=0 ' protected.log)" = 7; \
	for t in T C L A G Y V; do \
	 cp learned.hk panel.hk; \
	 { printf MOF; cat "target$$t.F"; printf F; cat "target$$t.F"; printf A; cat "target$$t.H"; printf PDX; }|./xlang 3<>panel.hk >panel.out 2>panel.log; \
	 grep -q 'memo=1' panel.log; \
	 tail -c 8192 panel.out >panel.pd; \
	 cat "target$$t.P" "target$$t.D"|cmp - panel.pd; \
	done; \
	cp learned.hk guard.hk; \
	rc=0; { printf MOF; cat h205.F; printf F; cat h205.F; printf A; cat h206.H; printf X; }|./xlang 3<>guard.hk >deny 2>reject ||rc=$$?; \
	test "$$rc" = 67; grep -q 'memo=1' reject; cmp guard.hk learned.hk; \
	rc=0; { printf MOF; cat h205.F; printf W3A; cat h205.H; printf X; }|./xlang 3<>guard.hk >deny 2>reject ||rc=$$?; \
	test "$$rc" = 65; cmp guard.hk learned.hk; \
	rc=0; printf MOW9X|./xlang 3<guard.hk >deny 2>reject ||rc=$$?; \
	test "$$rc" = 65; \
	printf Z |dd of=guard.hk bs=1 seek=12982 conv=notrunc 2>/dev/null; \
	rc=0; printf MOX|./xlang 3<guard.hk >deny 2>reject ||rc=$$?; \
	test "$$rc" = 69; test ! -s deny; \
	echo ISOLATION_PASS;

# Supply the unmodified HK1 executable from 7c1aa0d2 as BI_OUT/prior.
compare-memory-policy: test-memory-policy
	@set -eu; cd $(BI_OUT); \
	rc=0; { printf RL; cat capacity.kl; printf F; cat h061.F; printf A; cat h061.H; printf X; }|./prior >limit.out 2>limit.log ||rc=$$?; \
	test "$$rc" = 68; echo "prior rule 33 rejected $$rc"; \
	for lib in state capacity; do \
	 : >"$$lib.hk"; \
	 { printf HL; cat "$$lib.kl"; printf X; }|./xlang 3<>"$$lib.hk" >ok 2>"$$lib.load"; \
	 { printf Q; cat "$$lib.kl"; for t in T C L A G Y V; do cat "target$$t.F"; done; } >"$$lib.q"; \
	 ./prior <"$$lib.q" >response 2>reference.log; \
	 cmp response answers; \
	done; \
	{ printf Q; cat capacity.kl h061.F targetT.F; } >switch.q; \
	./prior <switch.q >switch.answer 2>switch.base; \
	{ printf HOF; cat h061.F; printf F; cat targetT.F; printf X; }|./xlang 3<learn.hk >switch.out 2>switch.log; \
	{ printf O; cat switch.answer; }|cmp - switch.out; \
	test "$$(grep -c 'reads=1 evicted=1 ' switch.log)" = 2; \
	cp learn.hk benchmark.hk; \
	cp answers expected; \
	printf Z|dd of=expected bs=1 seek=3 conv=notrunc 2>/dev/null; \
	rc=0; timeout 12 ./resident_bench hot archive <state.q >deny 2>reject ||rc=$$?; \
	test "$$rc" = 65; test ! -s deny; \
	echo HIERARCHY_COMPARE_PASS;
	@set -eu; cd $(BI_OUT); \
	cp learn.hk original.hk; \
	{ printf HO; cat first; printf X; }|./prior 3<>original.hk >original.out 2>original.log; \
	cmp original.out first.out; \
	printf Q >move.q; \
	cat state.kl >>move.q; \
	for id in 205 206 207 210 211 212 211 210 207 206 205 212; do cat "h$$id.F"; done >>move.q; \
	for pair in prior:H xlang:M xlang:N; do \
	 bin=$${pair%:*}; mode=$${pair#*:}; \
	 { printf "%sO" "$$mode"; for id in 205 206 207 210 211 212 211 210 207 206 205 212; do printf F; cat "h$$id.F"; done; printf X; }|./"$$bin" 3<learned.hk >"move$$mode.out" 2>"move$$mode.log"; \
	done; \
	cmp moveH.out moveM.out; \
	cmp moveH.out moveN.out; \
	tail -c 180 moveH.out >move.answer; \
	test "$$(grep -c '^archive=48 live=8 reads=1 evicted=1 ' moveH.log)" = 12; \
	test "$$(grep -c '^archive=48 live=8 reads=6 evicted=6 ' moveM.log)" = 1; \
	test "$$(grep -c '^archive=48 live=8 reads=0 evicted=0 ' moveM.log)" = 11; \
	cp learned.hk exercise.hk; \
	for id in 205 206 207 210 211 212; do \
	 { printf MOF; cat "h$$id.F"; printf A; cat "h$$id.H"; printf PDX; }|./xlang 3<>exercise.hk >result.out 2>result.log; \
	 tail -c 512 result.out >result.pd; \
	 cat "h$$id.P" "h$$id.D"|cmp - result.pd; \
	done; \
	echo RECALL_COMPARE_PASS;
	@set -eu; cd $(BI_OUT); \
	cp learn.hk benchmark.hk; \
	cp answers expected; \
	printf Z|dd of=expected bs=1 seek=2 conv=notrunc 2>/dev/null; \
	rc=0; timeout 10 ./resident_bench policy hot fits <batch >deny 2>reject ||rc=$$?; \
	test "$$rc" = 65; test ! -s deny; \
	echo POLICY_COMPARE_PASS;

# Run after compare-memory-policy on a quiet CPU.
time-memory-policy:
	@set -eu; cd $(BI_OUT); \
	for pair in state:seven capacity:seven learn:seven learn:switch learned:move; do \
	 lib=$${pair%:*}; item=$${pair#*:}; \
	 cp "$$lib.hk" benchmark.hk; \
	 q=batch; answer=answers; \
	 if test "$$item" != seven; then q="$$item.q"; answer="$$item.answer"; fi; \
	 cp "$$answer" expected; \
	 for mode in search reuse; do \
	  if test "$$mode" = search; then set -- policy hot fits uncached; else set -- policy hot fits; fi; \
	  f="result-$$lib-$$item-$$mode.times"; \
	  timeout 13 ./resident_bench $(BI_SYNTH) "$$@" <"$$q" >"$$f"; \
	  echo "$$lib $$item $$mode"; tail -1 "$$f"; \
	 done; \
	done; \
	echo POLICY_TIMING_PASS;

# MP2. Put the MP1 executable in prior. The earlier full compatibility
# gates are prerequisites. Compare P and D, since local token IDs may move.
.PHONY: compare-synthesis time-synthesis
compare-synthesis: compare-memory-policy
	@set -eu; cd $(BI_OUT); \
	for scenario in cycle groups formula burst transfer; do \
	 case $$scenario in \
	  cycle) ids="061 200 201 202 203 204 205"; before=32; after=6 ;; \
	  groups) ids="061 200 201 202 203 204 205 206"; before=32; after=25 ;; \
	  formula) ids="202 201 205 061 061 200 206 200 061 203 061 203 200 200 202 202"; before=6; after=3 ;; \
	  burst) ids="200 201 202 203 204 205 200 201 206 207 210 211 212 213 206 207"; before=16; after=16 ;; \
	  transfer) ids="202 206 061 205 204 200 203 201 205 061 206 201 202 200 204 203 061 205 204 200 203 201 202 206 206 201 202 200 204 203 205 061"; before=16; after=15 ;; \
	 esac; \
	 for rep in 1 2 3 4 5 6 7 8 9 10 11 12 13 14; do for id in $$ids; do echo "$$id"; done; done >series; \
	 if test "$$scenario" = transfer; then \
	  { head -64 groups.ids; head -32 series; } >transfer.ids; \
	 else head -96 series >"$$scenario.ids"; fi; \
	 while read -r id; do printf F; cat "h$$id.F"; printf A; cat "h$$id.H"; done <"$$scenario.ids" >"$$scenario.frames"; \
	 head -c 5312 "$$scenario.frames" >"$$scenario.train"; \
	 tail -32 "$$scenario.ids" >post.ids; \
	 while read -r id; do printf F; cat "h$$id.F"; printf A; cat "h$$id.H"; printf PD; done <post.ids >post.frames; \
	 while read -r id; do cat "h$$id.P" "h$$id.D"; done <post.ids >gold; \
	 for mode in M J; do \
	  bin=xlang; want=$$after; if test "$$mode" = M; then bin=prior; want=$$before; fi; \
	  p="$$scenario-$$mode"; cp learn.hk "$$p.hk"; \
	  { printf "%sO" "$$mode"; cat "$$scenario.train" post.frames; printf X; } |./"$$bin" 3<>"$$p.hk" >"$$p.out" 2>"$$p.log"; \
	  grep '^archive=.* matched=[1-9]' "$$p.log" >fits; test "$$(wc -l <fits)" -eq 96; \
	  tail -32 fits >"$$p.post"; \
	  test "$$(grep -c ' reads=1 ' "$$p.post")" = "$$want"; \
	  test "$$(grep -Ec ' reads=[01] ' "$$p.post")" = 32; \
	  tail -c 16896 "$$p.out" >pd; \
	  for i in $$(seq 0 31); do dd if=pd bs=528 skip="$$i" count=1 2>/dev/null|tail -c 512; done |cmp gold -; \
	  echo "$$p post=32 reads=$$want predictions=PASS"; \
	 done; \
	done; \
	grep '^synthesis=.*predicate=0 programs=5 .*T_ideal_micro=126000000 .*active=9$$' cycle-J.log; \
	grep '^synthesis=.*predicate=130 programs=0,0 .*T_ideal_micro=16000000 .*active=9$$' groups-J.log; \
	grep -q 'lane=9 ' groups-J.post; grep -q 'lane=10 ' groups-J.post; \
	grep '^synthesis=.*predicate=0 programs=31 .*T_ideal_micro=11000000 .*active=9$$' formula-J.log; \
	grep '^synthesis=.*T_ideal_micro=-64000000 .*active=0$$' burst-J.log
	@set -eu; cd $(BI_OUT); \
	cp learn.hk continuous.hk; cp learn.hk resumed.hk; \
	{ printf JO; cat groups.train burst.train; printf X; }|./xlang 3<>continuous.hk >full.out 2>full.log; \
	head -c 3320 groups.train >opening; tail -c 1992 groups.train >ending; \
	{ printf JO; cat opening; printf X; }|./xlang 3<>resumed.hk >start.out 2>start.log; \
	if grep -q '^synthesis=' start.log; then exit 1; fi; \
	{ printf jO; cat ending burst.train; printf X; }|./xlang 3<>resumed.hk >end.out 2>end.log; \
	cmp continuous.hk resumed.hk; grep '^synthesis=' full.log >decisions; grep '^synthesis=' end.log |cmp - decisions; \
	grep '^synthesis=.*uses=128 .*reset_micro=4000000 active=0$$' decisions; \
	{ printf JOW3; cat groups.train; printf X; }|./xlang 3<>resumed.hk >manual.out 2>manual.log; \
	grep '^synthesis=' manual.log|cmp - decisions; \
	{ printf JO; for t in T C L A G Y V; do printf F; cat "target$$t.F"; done; printf X; }|./xlang 3<groups-J.hk >protected2 2>protected2.log; \
	{ printf O; cat answers; }|cmp - protected2; \
	cp groups-J.hk rejected.hk; rc=0; \
	{ printf JOF; cat h205.F; printf A; cat h206.H; printf X; }|./xlang 3<>rejected.hk >deny 2>wrong.log ||rc=$$?; \
	test "$$rc" = 67; cmp rejected.hk groups-J.hk; \
	printf '?'|dd of=rejected.hk bs=1 seek=12984 conv=notrunc 2>/dev/null; \
	rc=0; printf JOX|./xlang 3<rejected.hk >deny 2>tamper.log ||rc=$$?; test "$$rc" = 69; test ! -s deny; \
	cp learn.hk dims.hk; \
	{ printf JO; for i in $$(seq 1 64); do printf F; cat h217.F; printf A; cat h217.H; done; printf PDX; }|./xlang 3<>dims.hk >dims.out 2>dims.log; \
	grep '^synthesis=2 uses=64 .*active=0$$' dims.log; \
	tail -c 8192 dims.out >dims.pd; cat h217.P h217.D|cmp - dims.pd; \
	echo SYNTHESIS_PASS

time-synthesis: BI_SYNTH = paired synthesis
time-synthesis: time-memory-policy
