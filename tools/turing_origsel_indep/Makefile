# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
OMC ?= ../../seed/out/omc

origsel_indep: origsel_indep.om
	$(OMC) < origsel_indep.om > $@ && chmod +x $@

selftest: origsel_indep
	./origsel_indep --selftest

clean:
	rm -f origsel_indep

.PHONY: selftest clean
