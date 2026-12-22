# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build, download pinned inputs and exercise the offline gates. Never creates a Droplet.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.NOTPARALLEL:
.DELETE_ON_ERROR:
ROOT := $(abspath ../../..)
OUT ?= $(ROOT)/build/m11-serve
EV ?= $(ROOT)/../omega-evidentia
MODEL ?= $(OUT)/profile
HEADERS ?= $(OUT)/headers
PORT ?= 18673
OMC ?= $(ROOT)/seed/out/omc
INSPECTOR ?= $(HOME)/.local/bin/omega-inspector
STORE ?= $(HOME)/.local/bin/evidentia_store
KERNEL ?= $(HOME)/.local/bin/evidentia_kernel_v2
ZINGA ?= $(HOME)/workspace/bazinga/bin/zinga
R := 6441b39faebf04e20d7ec36caa489621aa2566a4b9724d48041cb7a76363794f
T := timeout -k 3 90
DECL := ^(global|const|text)[ ]
CORE := $(ROOT)/core/sovereign-core/om
TQ := $(CORE)/qwen-native/tokenizer
TOK := $(TQ)/tokio.om $(CORE)/vendor/json.om $(CORE)/vendor/sha256.om $(TQ)/model.om $(TQ)/unicode.om $(TQ)/unicode-data.om $(TQ)/tokenizer.om
NET := $(ROOT)/seed/net/http.om $(ROOT)/seed/net/notls.om
CLIENT := request.om transcript.om plan.om
WORKER := preflight.om launch.om
AUDIT := $(OUT)/chat
PLAN := $(OUT)/bin/emit_plan_moe
ARCH := $(ROOT)/docs/evidence/do-m11-moe-35b-122b
AMD := $(ARCH)/mi325x-35b-122b/122b
NV := $(ARCH)/h200-35b
D := $(CURDIR)
.PHONY: build profile headers check proof plans loopback verify
$(OUT):
	mkdir -m 700 -p "$@" "$@/bin"
define assemble
	{ printf 'om2\n'; grep -hE '$(DECL)' $(2); grep -hvE '$(DECL)' $(2); } > "$(OUT)/$(1).om"
endef
build: | $(OUT)
	mkdir -p "$(OUT)/bin"
	cd "$(ROOT)"; sha256sum --quiet -c seed/out/omc.sha256
	$(call assemble,tokenize,$(TOK) $(TQ)/cli.om)
	$(call assemble,chat,$(TOK) $(CLIENT) reply.om cli.om)
	$(call assemble,serve,$(TOK) $(NET) $(CLIENT) reply.om $(WORKER) http.om)
	$(call assemble,packets,$(TOK) $(CLIENT) $(WORKER) packets.om)
	$(call assemble,arena,$(TQ)/tokio.om arena.om)
	cp capacity.om "$(OUT)/capacity.om"
	$(call assemble,application,$(CLIENT) reply.om $(WORKER) http.om)
	$(T) "$(INSPECTOR)" scan --strict "$(OUT)/application.om"
	for x in chat serve capacity packets arena tokenize; do \
	  $(T) "$(INSPECTOR)" scan --strict "$(OUT)/$$x.om"; \
	  $(T) "$(OMC)" < "$(OUT)/$$x.om" > "$(OUT)/$$x"; \
	  chmod +x "$(OUT)/$$x"; \
	done
	$(T) "$(OMC)" < ../../moe/emit_plan_moe.om > "$(PLAN)"
	{ printf 'target x86linux\n'; cat "$(OUT)/serve.om"; } | $(T) "$(OMC)" > "$(OUT)/bin/serve"
	chmod +x "$(PLAN)" "$(OUT)/bin/serve"
	sed 's@  @  model/@' profile.sha256 weights.sha256 | cmp - files.sha256
	cut -f1 shapes.tsv | cmp - "$(AMD)/shards.txt"
	$(T) "$(OUT)/packets" > "$(OUT)/args"
	grep '^model/' "$(OUT)/args" | sed 's@^model/@@' | cmp - <(cat "$(AMD)/shards.txt" "$(AMD)/shards.txt")
	grep '^hsaco/' "$(OUT)/args" | cmp - cases/kernels.txt
	sha256sum "$(OUT)"/{chat,serve,bin/serve,bin/emit_plan_moe}

# Download only metadata and the first MiB of each shard. Separate directory from real weights.
profile: | $(OUT)
	mkdir "$(OUT)/fetch"
	mkdir "$(OUT)/fetch/model"
	cd "$(OUT)/fetch"; sed '/000\[01-39\]/,$$d' "$(D)/model.curl" > profile.curl; $(T) curl -K profile.curl
	cd "$(OUT)/fetch/model"; sha256sum --quiet -c "$(D)/profile.sha256"
	mv -T "$(OUT)/fetch/model" "$(OUT)/profile"

headers: | $(OUT)
	mkdir "$(OUT)/sparse"
	mkdir "$(OUT)/sparse/model"
	cd "$(OUT)/sparse"; $(T) curl --range 0-1048575 --max-filesize 1048576 -K "$(D)/model.curl"
	cd "$(OUT)/sparse/model"; sha256sum --quiet -c "$(D)/headers.sha256"
	cd "$(OUT)/sparse/model"; cp "$(MODEL)"/*.json "$(MODEL)/chat_template.jinja" .; sha256sum --quiet -c "$(D)/profile.sha256"
	cd "$(OUT)/sparse/model"; while read -r file bytes digest; do test -f "$$file"; truncate -s "$$bytes" "$$file"; done < "$(D)/shapes.tsv"
	mv -T "$(OUT)/sparse/model" "$(OUT)/headers"

check: build
	cd "$(MODEL)"; sha256sum --quiet -c "$(D)/profile.sha256"
	for f in c24 smaller history; do \
	  $(T) "$(AUDIT)" encode "$(MODEL)" < cases/$$f.json | cmp - cases/$$f.ids; \
	done
	for f in c24 history; do \
	  $(T) "$(OUT)/tokenize" decode "$(MODEL)" < cases/$$f.ids | cmp - <(cat "cases/$$f.txt"; printf '\n'); \
	done
	for f in duplicate marker; do \
	  rc=0; $(T) "$(AUDIT)" encode "$(MODEL)" < cases/$$f.json > "$(OUT)/refusal" || rc=$$?; test "$$rc" = 65; test ! -s "$(OUT)/refusal"; \
	done
	$(OUT)/capacity > "$(OUT)/cap.json"
	$(OUT)/capacity over > "$(OUT)/over.json"
	$(T) "$(AUDIT)" encode "$(MODEL)" < "$(OUT)/cap.json" > "$(OUT)/cap.ids"
	test "$$(wc -l < "$(OUT)/cap.ids")" = 131071
	rc=0; $(T) "$(AUDIT)" encode "$(MODEL)" < "$(OUT)/over.json" > "$(OUT)/refusal" || rc=$$?; test "$$rc" = 65; test ! -s "$(OUT)/refusal"
	$(T) "$(AUDIT)" audit "$(MODEL)" cases/c24.json amd < "$(AMD)/c24-rep1.log" | cmp - "$(AMD)/decoded-c24.txt"
	$(T) "$(AUDIT)" replay "$(MODEL)" cases/c24.json amd < "$(AMD)/c24-rep1.log" | cmp - cases/amd-replay.json
	$(T) "$(AUDIT)" audit "$(MODEL)" cases/c24.json nv < "$(NV)/c24-rep1.log" | cmp - cases/nv-35b.txt
	sed 's/tok=8160 /tok=8161 /' "$(AMD)/c24-rep1.log" > "$(OUT)/changed.log"
	rc=0; $(T) "$(AUDIT)" replay "$(MODEL)" cases/c24.json amd < "$(OUT)/changed.log" || rc=$$?; test "$$rc" = 76
	rc=0; $(T) "$(AUDIT)" replay "$(MODEL)" cases/c24.json nv < "$(AMD)/c24-rep1.log" || rc=$$?; test "$$rc" = 76
	mkdir "$(OUT)/preflight"
	cd "$(OUT)/preflight"; cp "$(D)/files.sha256" .; mkdir model; cp "$(MODEL)"/{config.json,tokenizer.json,model.safetensors.index.json,tokenizer_config.json,chat_template.jinja} model; \
	  { head -n5 files.sha256; for i in {1..39}; do head -n2 files.sha256 | tail -1; done; } > good; \
	  $(T) "$(OUT)/packets" verify-list < good; sed '44s/tokenizer.json/config.json/' good > bad; \
	  rc=0; $(T) "$(OUT)/packets" verify-list < bad > bad.log 2>&1 || rc=$$?; test "$$rc" = 76; \
	  rc=0; $(T) "$(OUT)/serve" nv model $(PORT) 1 > missing.log 2>&1 || rc=$$?; test "$$rc" = 76
	@echo M11_CHAT_CHECK_PASS

plans: check
	$(T) "$(PLAN)" "$(HEADERS)" "$(OUT)/c24.plan" 88 64 @cases/c24.ids
	$(T) "$(AUDIT)" plan "$(MODEL)" cases/c24.json < "$(OUT)/c24.plan"
	rc=0; $(T) "$(AUDIT)" plan "$(MODEL)" cases/smaller.json < "$(OUT)/c24.plan" || rc=$$?; test "$$rc" = 76
	$(T) "$(PLAN)" "$(HEADERS)" "$(OUT)/cap.plan" 131072 1 "@$(OUT)/cap.ids"
	$(T) "$(AUDIT)" plan "$(MODEL)" "$(OUT)/cap.json" < "$(OUT)/cap.plan"
	cd "$(OUT)"; sha256sum -c "$(D)/cases/plans.sha256"
	for x in c24 cap; do $(T) "$(OUT)/arena" < "$(OUT)/$$x.plan"; done
	rc=0; $(T) "$(OUT)/arena" < cases/c24.ids > /dev/null || rc=$$?; test "$$rc" = 65
	@echo M11_CHAT_PLANS_PASS

loopback: plans
	mkdir -m 700 "$(OUT)/listen"
	cd "$(OUT)/listen"; ln -s "$(HEADERS)" model; ln -s "$(OUT)/bin" bin; \
	  $(T) "$(OUT)/serve" check model $(PORT) 8 > out 2> err & child=$$!; \
	  url=http://127.0.0.1:$(PORT); \
	  curl -fs --retry-connrefused --retry 12 --retry-delay 1 --max-time 5 "$$url/healthz" | grep '"inference":false'; \
	  curl -fs --max-time 5 "$$url/v1/models" | grep -F '"data":[]'; \
	  for f in "$(D)"/cases/{c24,smaller}.json "$(OUT)/cap.json"; do \
	    test "$$(curl -sS --max-time 40 -w '%{http_code}' -o response -H 'Content-Type: application/json' --data-binary "@$$f" "$$url/v1/chat/completions")" = 503; grep -Fq 'Plan verified' response; \
	  done; \
	  test "$$(curl -sS --max-time 40 -w '%{http_code}' -o refusal --data-binary "@$(OUT)/over.json" "$$url/v1/chat/completions")" = 413; \
	  test "$$(curl -sS --max-time 40 -w '%{http_code}' -o refusal --data-binary "@$(D)/cases/marker.json" "$$url/v1/chat/completions")" = 400; \
	  curl -fs --max-time 5 "$$url/metrics" | grep -F '"requests":5,"verified_plans":3,"completions":0'; \
	  wait "$$child"; test ! -e request.plan; test ! -e request.ids; test ! -e child.stdout
	@echo M11_CHAT_LOOPBACK_PASS

proof: | $(OUT)
	mkdir -p "$(OUT)/proof"
	$(T) "$(STORE)" author "$(EV)/specs/native/induction.evp" "$(OUT)/proof/types"
	$(T) "$(STORE)" author "$(EV)/specs/native/arithmetic.evp" "$(OUT)/proof/base" "$(OUT)/proof/types"
	$(T) "$(STORE)" author Admission.evp "$(OUT)/proof/Admission.omev2" "$(OUT)/proof/base"
	$(T) "$(KERNEL)" --verify-v2 "$(OUT)/proof/Admission.omev2" --no-axioms --require-root $(R)
	$(T) "$(ZINGA)" verify-proofs "$(KERNEL)" "$(OUT)/proof/Admission.omev2" $(R)
	sed 's/Count.plus 17 23/Count.plus 17 22/' Admission.evp > "$(OUT)/proof/under.evp"
	$(T) "$(STORE)" author "$(OUT)/proof/under.evp" "$(OUT)/proof/Under.omev2" "$(OUT)/proof/base"
	rc=0; $(T) "$(KERNEL)" --verify-v2 "$(OUT)/proof/Under.omev2" --no-axioms || rc=$$?; test "$$rc" = 76
	$(T) lean -DwarningAsError=true Admission.lean
	sed 's/270 = 49/270 = 48/' Admission.lean > "$(OUT)/proof/False.lean"
	rc=0; $(T) lean "$(OUT)/proof/False.lean" > "$(OUT)/proof/refused" 2>&1 || rc=$$?; test "$$rc" = 1; grep -F 'is false' "$(OUT)/proof/refused"
	@echo M11_CHAT_ADMISSION_PASS
verify: loopback proof

# Check the full x86 packet and both plans with all host devices hidden.
.PHONY: preflight
preflight: plans
	$(T) sh ../pack-m11.sh "$(OUT)/vendor.tar.gz"
	mkdir -m 700 "$(OUT)/vendor"
	tar -xzf "$(OUT)/vendor.tar.gz" -C "$(OUT)/vendor"
	cd "$(OUT)/vendor"; ln -s "$(HEADERS)" model; \
	  for f in c24 cap; do cp "$(OUT)/$$f.plan" request.plan; \
	    for v in nv amd; do \
	      mapfile -t argv < <(sed -n "/^bin\\/launch_$${v}_moe\$$/,/^120000000000\$$/p" "$(OUT)/args"); \
	      if test "$$v" = amd; then \
	        rc=0; $(T) bwrap --ro-bind / / --dev /dev --unshare-net --unshare-pid --proc /proc --die-with-parent --unsetenv OMEGA_KFD_NODE --chdir "$$PWD" qemu-x86_64 "$${argv[@]}" > "$$f-unset.log" 2>&1 || rc=$$?; \
	        test "$$rc" = 66; grep -F node-unset "$$f-unset.log"; \
	      fi; \
	      rc=0; $(T) bwrap --ro-bind / / --dev /dev --unshare-net --unshare-pid --proc /proc --die-with-parent --setenv OMEGA_KFD_NODE 1 --chdir "$$PWD" qemu-x86_64 "$${argv[@]}" > "$$f-$$v.log" 2>&1 || rc=$$?; \
	      if test "$$v" = nv; then test "$$rc" = 2; grep -F gpu_open_failed "$$f-$$v.log"; \
	      else test "$$rc" = 77; grep -F device=absent "$$f-$$v.log"; fi; \
	    done; \
	  done
	@echo M11_LAUNCH_PREFLIGHT_PASS

include meter.mk
