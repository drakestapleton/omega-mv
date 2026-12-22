# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# #622 first bounded handwritten C importer; no exporter/lowering/proof claim.
.PHONY: c-u64-import test-c-u64-import
c-u64-import:
	python3 tools/adapters/build-c-import.py
test-c-u64-import: c-u64-import
	python3 tests/universal/c_import_gate.py --importer build/L589/c-import --out build/L589/gate-$$(python3 -c 'import uuid; print(uuid.uuid4().hex)')
	python3 tests/universal/c_import_controls.py --out build/L589/controls-$$(python3 -c 'import uuid; print(uuid.uuid4().hex)')
	python3 tests/universal/c_import_preproc_controls.py --importer build/L589/c-import --out build/L589/preproc-$$(python3 -c 'import uuid; print(uuid.uuid4().hex)')
