# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
OUT_DIR ?= build
BI_OUT := $(OUT_DIR)/board-induction
BI_OMC ?= seed/out/omc
BI_INSPECT ?= omega-inspector
.PRECIOUS: $(BI_OUT)/%.om
$(BI_OUT)/%.om: src/turing/ty_core_lib.om src/turing/%.om mk/board_induction.mk
	@mkdir -p $(@D)
	@grep -hE '^(om2$$|global |const |text )' $(filter %.om,$^) > $@.tmp
	@grep -hvE '^(om2$$|global |const |text )' $(filter %.om,$^) >> $@.tmp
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
