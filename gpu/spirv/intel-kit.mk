# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Linux Arm source package. Build from the committed tree, in a fresh directory.
.PHONY: intel-host-kit
rev := $(shell git rev-parse HEAD)
name := omega-intel-host-$(rev)
out := build/$(name)
files := LICENSE NOTICE docs/INTEL-UXL-KIT.md docs/uxl-agent-skill gpu/intel gpu/spirv \
         seed/build/common.om seed/build/gpucoord.om seed/omc/omc.om seed/out \
         si/directives/target-x86linux.om
intel-host-kit:
	git diff --quiet HEAD -- $(files)
	mkdir -p build
	mkdir $(out)
	git archive $(rev) $(files) > $(out).tar
	tar -xf $(out).tar -C $(out)
	rm $(out).tar
	cd $(out) && sha256sum -c seed/out/omc.sha256
	cd $(out) && cat si/directives/target-x86linux.om seed/omc/omc.om > cross.om
	cd $(out) && seed/out/omc < cross.om > seed/out/omc-x86_64 && rm cross.om
	cd $(out) && chmod 755 seed/out/omc-x86_64
	cd $(out) && sha256sum seed/out/omc-x86_64 > seed/out/omc-x86_64.sha256
	cd $(out) && cp gpu/spirv/llm-gate.sh run-intel-uxl-kit.sh
	cd $(out) && cp docs/INTEL-UXL-KIT.md README.md
	cd $(out) && echo $(rev) > SOURCE_COMMIT
	cd $(out) && find . -type f ! -name SHA256SUMS.txt -print0 | LC_ALL=C sort -z | xargs -0 sha256sum > SHA256SUMS.txt
	cd $(out) && sha256sum --quiet -c SHA256SUMS.txt
	cd build && tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --mode='u+rwX,go+rX,go-w' -czf $(name).tar.gz $(name)
	cd build && sha256sum $(name).tar.gz > $(name).tar.gz.sha256
