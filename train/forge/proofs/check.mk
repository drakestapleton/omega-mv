# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Run from the root with a private, empty PROOF_OUT for each invocation.
EVIDENTIA_KERNEL_V2 ?= $(HOME)/.local/bin/evidentia_kernel_v2
EVIDENTIA_STORE ?= $(HOME)/.local/bin/evidentia_store
P := train/forge/proofs
O := $(PROOF_OUT)
M1 := loss_scale_progress
M3 := mrmoe_prefix_causality om4_feistel_exact_inv
M4 := cp_ring_online_softmax grad_ef_residual_bound
M5 := elastic_epoch_mono
PROOFS := $(M1) $(M3) $(M4) $(M5)
ROOTS := $(addprefix root-,$(PROOFS))

loss_scale_progress := 4b5798a7b9a69fdb7ff658353929195a5c3a17db4a0764282efdccef8843efa6
mrmoe_prefix_causality := e9d77a099a2e9fbb8a0428a59826efe0c7b5dafa559366ca13c3c293bdf2861a
om4_feistel_exact_inv := 5fddd9c9b2485e5bd697ecded86d3adde4fc960362ad0a17fd44925833757ab0
cp_ring_online_softmax := 0fb9d2019126aa82f224122785cd84d8a04ab3f588fd562689ad0f11e6709e6f
grad_ef_residual_bound := 908cfc51a1123f9f3a33ab71715fd52cf0ac57400a195919aa46616df9b74351
elastic_epoch_mono := a6edf2b87222bfa772848a3e6dfaf795d5e9a5b905426c6e127f8416ec643dbe

.PHONY: check m1 m3 m4 m5 m6 kernel tools $(PROOFS) $(ROOTS)
check: $(PROOFS)
m1: $(M1)
m3: $(M3)
m4: $(M4)
m5: $(M5)
m6: $(ROOTS)

kernel:
	@test -x "$(EVIDENTIA_KERNEL_V2)" || { echo "NOT_RUN missing Evidentia kernel" >&2; exit 3; }

tools: kernel
	@test -x "$(EVIDENTIA_STORE)" || { echo "NOT_RUN missing Evidentia store" >&2; exit 3; }
	@test -n "$(O)" && test -d "$(O)" || { echo "Set PROOF_OUT to a fresh private directory" >&2; exit 3; }

$(ROOTS): root-%: kernel
	"$(EVIDENTIA_KERNEL_V2)" --verify-v2 "$(P)/$*.omev2" --no-axioms --require-root "$($*)"

# The store encodes both sources. Only the kernel checks the theorem.
# A source error or a damaged encoding cannot count as a refutation.
$(PROOFS): %: root-% tools
	"$(EVIDENTIA_STORE)" author "$(P)/$@.evp" "$(O)/$@.omev2"
	cmp "$(P)/$@.omev2" "$(O)/$@.omev2"
	"$(EVIDENTIA_STORE)" author "$(P)/$@_bad.evp" "$(O)/$@_bad.omev2"
	@rc=0; "$(EVIDENTIA_KERNEL_V2)" --verify-v2 "$(O)/$@_bad.omev2" --no-axioms > "$(O)/$@.bad.log" 2>&1 || rc=$$?; \
	  test "$$rc" = 76 && grep -qx 'OMEV02_KERNEL_V2_REJECT rc=76' "$(O)/$@.bad.log" || \
	  { echo "FAIL $@ expected theorem rejection 76, got $$rc" >&2; exit 1; }
	@echo "  neg_bad_evp $@ rejected by kernel rc=76"
	cp "$(P)/$@.omev2" "$(O)/$@.tampered"
	@set -eu; f="$(O)/$@.tampered"; \
	  dd if="$$f" of="$$f.byte" bs=1 skip=100 count=1 2>/dev/null; \
	  b=$$(od -An -tu1 "$$f.byte" | tr -d ' '); nb=$$(( (b ^ 1) )); \
	  printf "\\$$(printf '%03o' "$$nb")" | dd of="$$f" bs=1 seek=100 count=1 conv=notrunc 2>/dev/null; \
	  rc=0; "$(EVIDENTIA_KERNEL_V2)" --verify-v2 "$$f" --no-axioms > "$$f.log" 2>&1 || rc=$$?; \
	  test "$$rc" = 74 && grep -qx 'OMEV02_KERNEL_V2_REJECT rc=74' "$$f.log" || \
	  { echo "FAIL $@ expected damaged proof rejection 74, got $$rc" >&2; exit 1; }
	@echo "  neg_tamper_omev2 $@ rejected by kernel rc=74"
