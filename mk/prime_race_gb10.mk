# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Prime Drag Race: legacy C GB10 harness retired to pure seeded OM-2.
ifndef PRIME_RACE_GB10_MK
PRIME_RACE_GB10_MK := 1
.PHONY: prime-race-gb10 prime-race-gb10-host-test prime-race-gb10-launch-cost
prime-race-gb10: test-gpu-stage2-host
prime-race-gb10-host-test: test-bw-cpu-core-om test-gpu-stage2-host
prime-race-gb10-launch-cost: test-gpu-stage2-host
endif
