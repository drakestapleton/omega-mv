# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Negative scheduler cases use synthetic IDs and the plan-check target only.
# The complete reference run needs the separately pinned checkpoint.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
OUT ?= build
EXE := $(if $(filter Darwin,$(shell uname -s)),.mac,)
.PHONY: check
check:
	@test -x "$(OUT)/plan$(EXE)"
	@umask 077;src=$$PWD;b=$(abspath $(OUT));d=$$(mktemp -d "$$b/guard.XXXXXXXX");echo "$$d"; \
	ln -s "$$b/plan$(EXE)" "$$d/plan"; \
	export TOOLS=$$d IDS=$$src/fixtures/case.ids; \
	printf '1\t1\t0\t128\n' >"$$d/baseline"; \
	export IDS_SHA=$$(sha256sum "$$IDS"|cut -d' ' -f1); \
	export EXPECT_SHA=$$(sha256sum "$$d/baseline"|cut -d' ' -f1); \
	for c in missing override injected changed ids ok; do \
	  mkdir "$$d/$$c"; cd "$$d/$$c";cp ../baseline expected.tsv; \
	  "$$d/plan" <expected.tsv >schedule.mk; \
	  export IDS=$$src/fixtures/case.ids;unset PROFILE; \
	  case $$c in \
	    missing) sed '$$d' schedule.mk >missing.mk;mv missing.mk schedule.mk;; \
	    override) export PROFILE=1;; \
	    injected) printf '%s\n' 'untrusted := $$(shell touch marker)' >>schedule.mk;; \
	    changed) printf '1\t1\t2\t128\n' >expected.tsv;; \
	    ids) export IDS=$$src/fixtures/wrong.ids;; \
	  esac; \
	  rc=0;$(MAKE) --no-print-directory -f "$$src/forward.mk" plan-check >check.log 2>&1 ||rc=$$?; \
	  echo "$$c $$rc";test ! -e marker;test ! -e .q36-run/complete; \
	  if test "$$c" = ok;then test $$rc = 0;sha256sum --quiet --strict -c .q36-run/request; \
	  else test $$rc = 2;fi; \
	done; echo 'Q36 request controls PASS'
