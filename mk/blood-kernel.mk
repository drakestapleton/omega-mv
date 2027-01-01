# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Blood @kernel functions to SM121 machine code without Clang, PTX or ptxas (gpu/blood/README.md).
#   test-blood-kernel-host : compile and refuse; opens no device
#   test-blood-kernel-gpu  : also compare the kernels with the CPU on the Spark GPU
.PHONY: test-blood-kernel-host test-blood-kernel-gpu
test-blood-kernel-host: seed/out/omc
	OMC=seed/out/omc gpu/blood/gate.sh host
test-blood-kernel-gpu: seed/out/omc
	OMC=seed/out/omc gpu/blood/gate.sh gpu
