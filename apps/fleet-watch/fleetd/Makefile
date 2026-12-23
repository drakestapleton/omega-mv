SPARK ?= spark
SPARK_DIR ?= ~/omega-fleet
OMC ?= ~/canon/omega-mv/seed/out/omc
SHA256_OM ?= ~/canon/omega-mv/seed/ng/sha256.om

.PHONY: ui spark-sync spark-build spark-test spark-restart mac-build mac-test bridges-test inspector-check clean

ui:
	mkdir -p ui/dist
	cp ui/index.html ui/tactical.css ui/dist/
	node ui/build-ui.mjs
	node --check ui/dist/app.js

spark-sync: ui
	COPYFILE_DISABLE=1 tar --no-xattrs --exclude='.git' --exclude='._*' --exclude='.DS_Store' --exclude='bin' -cf - . \
	  | ssh $(SPARK) "mkdir -p $(SPARK_DIR) && tar -xf - -C $(SPARK_DIR)"

spark-build: spark-sync
	ssh $(SPARK) "cd $(SPARK_DIR) && OMC=$(OMC) SHA256_OM=$(SHA256_OM) sh backend/build.sh"

spark-test: spark-build
	ssh $(SPARK) "cd $(SPARK_DIR) && (./bin/mock-llm 18591 >/tmp/mock-llm.log 2>&1 & MPID=\$$!; trap 'kill \$$MPID 2>/dev/null || true' EXIT; sleep 0.3; ./bin/fleet-gate 18591)"

spark-bench: spark-build
	ssh $(SPARK) "cd $(SPARK_DIR) && taskset -c 5 ./bin/mesh-bench"

bridges-test: spark-build
	ssh $(SPARK) "cd $(SPARK_DIR) && ./bin/omegese-wire --self-test && ./bin/signal-bridge --self-test && ./bin/telegram-bridge --self-test && ./bin/omega-trace --self-test"

spark-restart: spark-build
	ssh $(SPARK) "cd $(SPARK_DIR) && (pkill -x fleetd 2>/dev/null || true); sleep 0.2; setsid -f \$$(pwd)/bin/fleetd 18500 \$$(pwd)/ui/dist >/tmp/omega-fleet.log 2>&1 </dev/null; sleep 0.5; pgrep -a fleetd && cat /tmp/omega-fleet.log"

mac-build: spark-sync
	sh worker-mac/build-mac.sh

mac-test: mac-build
	FLEET_MAC_CHECK=1 ./bin/fleet-mac

inspector-check:
	@if [ -x "$$HOME/.local/bin/omega-inspector-hook" ]; then \
	  "$$HOME/.local/bin/omega-inspector-hook" --repo .; \
	elif command -v omega-inspector >/dev/null 2>&1; then \
	  for f in $$(find . -maxdepth 4 -name '*.om' ! -path './.git/*' | sort); do \
	    omega-inspector scan "$$f" --json >/dev/null; \
	  done; \
	  echo "[omega-inspector] PASS"; \
	else \
	  echo "[omega-inspector] SKIP: omega-inspector not installed"; \
	fi

clean:
	rm -rf bin ui/dist
