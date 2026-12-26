---
name: nvidia-gb10
description: "Load before touching the Spark GB10 GPU: chip lock, spark-window timing, shared model service, memory guards, and bare-metal/VFIO safety."
---

# NVIDIA GB10 (the Spark's GPU): how to work on it without repeating old mistakes

Researched 2026-11-14 (Spark clock 2026-11-15T01:54Z) from our own records, plus NVIDIA's documentation fetched
through Context7 the same day (section 12). Every line carries a source. Sources:
`RULES` = the agent instruction file installed on the Spark from this repository's `rules/rules.txt` plus the
machine's local overlay (generated, binding, newer than anything here);
`BOARD <time>` = a line of `HANDOFFS/BOARD.md` on the Spark; `Lnnn` = an entry of `ledger list all` on the Spark;
`cortex <id>` = `cortex_get <id>`; `TEAM-MEMORY:n` = line n of `HANDOFFS/TEAM-MEMORY.md`.
Machine-local places are named, not spelled out; the Spark's local configuration says where each one is:
`HANDOFFS` = the team's shared handoff folder (board, team memory, evidence); `BIN` = the operator's local tool
folder; `STATE` = the operator's local state folder; `DOCS` = the offline vendor manuals; `YARDSTICKS` = the
timing windows and receipts folder; `MODEL_PORT` = the local port of the shared model service.
The Spark's local overlay of RULES spells out the real folders and port that `HANDOFFS`, `BIN`, `STATE`, `DOCS` and
`MODEL_PORT` stand for; the header of
`spark-receipt` names `YARDSTICKS`. Substitute the real values from there before running a command below.
Numbers are quoted from those records with their dates. Nothing here was re-measured.
If a record and this file disagree, the record wins. Section 11 lists what the records themselves disagree on.

## 1. What the hardware is

- NVIDIA GB10 Grace Blackwell superchip: Blackwell GPU, compute capability SM 12.1 (`sm_121`, not datacenter
  Blackwell), with 10 Cortex-X925 + 10 Cortex-A725 cores. [Spark skill `spark-hardware-manual` section 1]
- PCI device 10de:2e12 at 000f:01:00.0. `nvidia-smi` names it "NVIDIA GB10", driver 580.173.02
  (open kernel modules). [GPUID.TXT below; `nvidia-smi --query-gpu=name,driver_version` read 2026-11-15T01:54Z]
- The chip's own identity registers say GB20B, not GB10B: BOOT_0 0x1bb000a1, BOOT_42 0x1bba1000 = architecture
  0x1B (GB200), implementation 0xB. Read on bare metal 2026-11-12T05:45Z.
  [`HANDOFFS/hive/finalize/spark-boot/result-20261112T054515Z/GPUID.TXT`; L1267; cortex ca5df793-54f4-4bdc-9d43-36e91c4750ba]
- Unified memory: one LPDDR5x pool for CPU and GPU, no separate GPU memory. `nvidia-smi` shows memory total as
  N/A; that is normal here. Linux MemTotal is 127598752 kB = 121.69 GiB (aien-calc, not stored). Marketing size
  is 128 GB. [`spark-hardware-manual` section 1; `/proc/meminfo` read 2026-11-15T01:54Z]
- Two dies. Memory controllers sit on the CPU die, so every GPU byte to or from DRAM crosses NVLink-C2C
  (345 GB/s per direction per `nvidia-smi c2c -s`). GPU L2 is 24 MiB. [TEAM-MEMORY:5; whitepaper `DOCS/gb10/`]
- Memory bandwidth: 273 GB/s is derived (8533 MT/s x 256 bit), aggregate for reads and writes. Measured GPU DRAM
  read ceiling 236.9 GB/s on 2026-10-25. [cortex omp-learn-ef4477f648e01652]
- 48 SMs, 1536 threads per SM, 65,536 registers per SM, 100 KiB shared memory per SM carvable (measured
  2026-10-25). A launch of 1024-thread CTAs fits one CTA per SM, so one wave is 48 CTAs.
  [cortex omp-learn-ef4477f648e01652; TEAM-MEMORY:16]
- SM clock: idle 208 MHz, 2548 MHz observed under a 35B load (2026-10-25); 2444 MHz seen under a sustained full-GPU load
  (2026-11-08). `nvidia-smi` gives memory clock and power limit as N/A. [same cortex id; BOARD 2026-11-08T23:37:31Z]
- Vendor documents are kept offline in `DOCS` (GB10 whitepaper and Hot Chips deck in `DOCS/gb10/`), searched
  with `doc-grep` / `doc-page`. The Blackwell Tuning Guide is datacenter-first: only its CC 12.x lines apply.
  Doc traps: "8 TB/s HBM3E" is GB300 and "126 MB L2" is GB200. [TEAM-MEMORY:18; cortex omp-learn-ef4477f648e01652]

## 2. Binding rules that govern GPU use (read RULES; this is only an index)

- "Shared model on MODEL_PORT: claim time on the board" (Drake, 2026-11-14). See section 4.
- "Play well together" (2026-10-24): look first, say on the board what you run and for how long, use an idle chip
  without asking anyone, step aside when asked, never kill or block a coworker's job. Never ask Drake for
  permission to use an idle shared resource.
- "Debugging a machine" (2026-10-03): read the manufacturer's documentation before experimenting. A hook
  (the harness hook `manual-guard.sh`) blocks chip and driver edits and launches until
  `docs-read REPO "SOURCE" "QUOTED LINE or DOCS SILENT on X"` is recorded (valid 8 h). Load the Spark skills
  `spark-hardware-manual` and `investigate` first.
- "Hardware first" (2026-10-24): reason from the chip, memory movement and measured bottlenecks; new code is Omega.
- "Build our own, close to the metal" (2026-10-16): outside tools are research or a comparison point, never the
  plan. Report speed against the hardware ceiling, not only the old baseline.
- Cite recorded measurements. Derive quantities in native Omega with [omega-native-math](../omega-native-math/SKILL.md) and retain inputs, units and outputs. Label missing measurements explicitly.
- "Harness lock": never swap which model serves on MODEL_PORT unless its four conditions hold (Drake's words from
  this session quoted on the board, replacement proven, undo written first, plain note to Drake).
- "Spark is for development, not serving" (Drake, 2026-11-14): never leave any model running when you are not
  using it; bring yours up and down with a trap; no model service enabled at boot.
  [`HANDOFFS/RULE-spark-no-idle-models.md`; BOARD 2026-11-14T13:36:01Z]
- Never kill, stop or restart another lane's job; coordinate a restart with that lane on the board (any agent
  may take the coordinator role). [RULES]

## 3. Before you touch the chip

1. Look: `spark-window status`, `nvidia-smi --query-compute-apps=pid,name,used_memory --format=csv`,
   `ps`, and the last 40 lines of `~/handoffs/BOARD.md` (lowercase `handoffs`, ~3 MB: always `tail` it or `grep ... | cut -c1-600`). [RULES "Play well together"]
2. If a current CLAIM, START or RESERVED line names the chip or MODEL_PORT, wait or settle it on the board.
3. Post a GPU lease claim before you start (what, how long, how to reach or pause you) and release it after via
   `omega-realizer lease claim` / `omega-realizer lease release` (HTTP `POST http://127.0.0.1:18080/api/realizer/lease/{claim,release}`).
   `~/handoffs/BOARD.md` is a read-only mirror (`chmod 444`); never append to it directly. [RULES "Team board"]
4. The chip lock is the file `/tmp/aien-gb10.lock` (flock). Take it through `spark-window`, not by hand, when
   timing. `spark-window locks gb10` shows holders and queue. [`BIN/spark-window` header]
5. Check memory before any load (section 5).
6. CPU-side work during someone's timing window: run under the queen pool locks
   (`HANDOFFS/hive/queen/pool-*.lock`, flock), `taskset`, `nice 10`, and post pid/pgid so the timing lane can
   SIGSTOP and SIGCONT you. [cortex omp-learn-0bcfaab846d0e636]

`spark-window` usage (from its header, read 2026-11-14; do not paraphrase from memory, run `sed -n 1,60p` on it):
- `spark-window open NAME [--ledger ID] [--lease MIN] [--gb10 exclusive|shared|none] [--quiet exclusive|none] [--wait]`
- `spark-window run CMD...` sets `SPARK_WINDOW`, `SPARK_WINDOW_DIR` and, if it holds the chip, `AIEN_GB10_LOCK_HELD=1`.
- `spark-window close [ID]`, `status`, `id`, `locks [gb10|quiet]`.
- Always capture the window id and close with an `EXIT` trap (`WID=$(spark-window open <name> --lease 15 --gb10 exclusive --quiet exclusive | tail -n 1); trap 'spark-window close "$WID" >/dev/null 2>&1 || true' EXIT`). `--lease` takes integer minutes (`15`, not `15m`) and `NAME` is positional.
- **Verify CLI flags before passing `--sim` to any GPU test binary**: some tests (e.g. `gpu_qmma_probe_test`) only support `--host-only` and treat unknown flags as a live-GPU run. Check `main()` or `--help` first so a host check never opens the GB10 outside a window.
- One window at a time. Exclusive windows are for timing receipts only and last at most 20 min; an overrun gets
  NO VERDICT. `--quiet none` is for value checks and must never produce a number reported as a speed.
- `open` waits for a quiet machine (gives up after 2700 s by default: load at most 10, at most 3 quiet-lock
  jobs), then waits for the chip lock with no timeout. [cortex omp-learn-923b7b170bf8244f, read from source 2026-10-30]
- `STATE/aien-coordinator/CHIP-RESERVED` is a courtesy note that spark-window prints; it is not a gate.
  [RULES; TEAM-MEMORY:11]
- `spark-receipt` syntax: always invoke inside `spark-window run` with positional `NAME` (`spark-window run spark-receipt NAME -- CMD`), never `--window` or `--out`, so `window_id` is recorded cleanly.
- Live 35B `q36-serve` teacher launches: use `~/.local/bin/q36-35b --port PORT` (`--model-dir`, not `--model`) and allow a **90-120 s cold-load readiness wait** when page cache is cold (34.7 GB safetensors observed at `43-72 s`).
- Multi-shard Full-APU `omega-engine` launches (`qwen3.8-flash-next`, 131 shards / 173 GB): allow **>= 420 s** for `/health` readiness (`~243 s` observed), clean up all 20 forked CPU APU workers with `pkill -P`, and note `q4PrefillSeq` caps prompts at `2048` tokens (`bound 2048`).
- Never run 165-task `ollm-gb10 gsample` loops inside a 20m exclusive GPU window; run 16-way parallel CPU `ollm sample` outside the window instead.

Automatic actors you will meet:
- `chip-watchdog` (`BIN/chip-watchdog`, seen running on 2026-11-15): every 5 s it checks the
  exclusive holder of `/tmp/aien-gb10.lock`. If that process tree used no CPU and 0 % GPU for 45 s
  (`CHIP_WATCHDOG_WINDOW`), it sends SIGTERM then SIGKILL and posts a board line. Holding the lock through an
  idle baseline gets you killed (BOARD 2026-11-14T15:20:25Z and 15:22:10Z). A client that holds the lock for a
  detached container is killed at about 45 s while the container keeps running.
  [script source; cortex omp-learn-b2a3151da06520eb]
- TracePause (a loop run from another session, seen 2026-11-15): SIGSTOPs other lanes' CPU jobs during a timing window and
  SIGCONTs them after. A stopped job shows rc 147. Check the board for an open PAUSE line before starting jobs.
  [BOARD 2026-11-15T00:05:26Z, 00:06:50Z; TEAM-MEMORY:27]

## 4. The shared model on port MODEL_PORT

- What it is (2026-11-14): `aien-serve-http --engine omega`, model `qwen3.6-35b-a3b-fp8` (the "35B"), started by the
  systemd user unit `motor-revival.service` (L1015). The unit checks the sha256 of the binary and then of the
  weights before it starts the server; read its working directory, environment and command line from
  `systemctl --user cat motor-revival.service` (read 2026-11-15), not from a copy. On 2026-11-15 the unit pinned
  the server to two X925 cores inside `quiet-measure`'s set (section 6): check its `CPUAffinity` before timing
  beside a running server.
- The unit is disabled and normally inactive since 2026-11-14. [`HANDOFFS/RULE-spark-no-idle-models.md`; `is-enabled` = disabled]
- Check: `nvidia-smi --query-compute-apps=pid,name,used_memory --format=csv`, `spark-window locks gb10`, and
  `curl -s localhost:MODEL_PORT/health` (reported fields: status, model, engine, concurrency, in_flight).
  [BOARD 2026-11-14T10:04:23Z; cortex omp-learn-a9344da0159c83f9]
- Start (after a board CLAIM): `systemctl --user start motor-revival.service`. Stop: `systemctl --user stop
  motor-revival.service`; wrap both in a script with a trap so the model goes down on every exit path.
  [BOARD 2026-11-13T20:26:56Z, 2026-11-14T13:40:52Z]
- The rule (Drake, 2026-11-14): the model may be shut down and left DOWN; nobody has to put it back. Do not stop
  it under a lane with a current claim. Post a quiet-time or test claim, then a RELEASE line. [RULES]
- While it runs it uses about 56 GiB of the shared pool (56089 MiB, nvidia-smi 2026-11-15T01:54Z) and, as started
  by the unit, holds `/tmp/aien-gb10.lock` exclusively for its whole life. Any other chip job then waits or
  reports NOT_RUN (L1072). [`spark-window status` 2026-11-15T01:54Z]
- Do not wrap a request to the server in `flock /tmp/aien-gb10.lock`: the server takes that lock itself and
  answers 503. Send when `flock -n /tmp/aien-gb10.lock true` succeeds and retry only on 503. Its default is
  top_k 20; send top_k 0 for greedy work. [cortex d4e0f1ee-96de-4c63-be17-aca1d032c712, 2026-10-20, 27B build]
- A second large model never fits beside it: on 2026-10-25T02:47Z a second 35B load passed its MemAvailable check
  and the kernel OOM killer took the live server. [cortex omp-learn-17961307b17bbeac]
- For A/B timing of serving builds use a private port, not MODEL_PORT, so other clients do not contaminate the arms.
  Test-server ports have owners (TEAM-MEMORY:2). [cortex omp-learn-a9344da0159c83f9]
- The server refuses requests that carry tools ("tool calling is not supported"). [L1150]
- If you must kill a server by hand, select the pid by `--port`, not by a pgrep pattern (a pattern once matched
  the caller's own shell). [cortex omp-learn-465866d88240ca4b]

## 5. Memory: one pool, and MemAvailable lies

- GPU allocations come out of host RAM. A device upload plus host buffers next to a resident server triggered the
  OOM killer on 2026-10-18 (it killed the live server). Guard used since: refuse unless MemAvailable is at least
  the upload size + 12 GiB. [cortex 0d7da592-3ac5-41f7-b8d4-5559a1044163]
- MemAvailable counts mmapped model file pages as reclaimable while they are in use. Admission should use
  MemAvailable minus Mapped. [cortex omp-learn-17961307b17bbeac; `BIN/q36-extra` header v4]
- Wait for memory first, then take the chip lock, then check memory again; if short, drop the lock and loop.
  Never wait for memory while holding the lock. [cortex 19998b69-4c84-4c7d-ad44-0b0d771249e9]
- Leave about 10 s (or a readiness check) between one chip process exiting and the next starting: RM frees memory
  late and the next process dies with NV_ERR_NO_MEMORY. [cortex 9eb3320d-52bb-4e2d-b331-7b3a7b0e520b]

## 6. Measuring speed correctly

- Value checks (tokens, logits, cosines) may share the chip. Only timing needs it alone, for as short as the
  measurement needs. [RULES "Play well together"; spark-window header, L405 policy]
- A speed number counts only from an exclusive window on a quiet machine:
  `spark-window open NAME --wait`, then `spark-window run spark-receipt NAME -- CMD`, then `spark-window close`.
  `quiet-measure CMD...` pins CMD to the X925 cores (5-9,15-19) under the quiet lock.
  [headers of `spark-window`, `spark-receipt`, `quiet-measure`]
- What invalidates a number: the window overran its lease (NO VERDICT); it ran with `--quiet none`; builds ran
  beside it (label it "shared machine"); other clients hit the same server; the model on MODEL_PORT was generating.
  A contaminated baseline was discarded on 2026-10-24 when untouched kernels moved 3.86 to 4.02 ms.
  [spark-window header; cortex 9eb3320d-52bb-4e2d-b331-7b3a7b0e520b]
- Budget a sweep against the lease deadline (mtime of `$SPARK_WINDOW_DIR/held` + lease), not your own start time;
  wrap each run in `timeout`; log skipped cells NOT_RUN. [cortex omp-learn-923b7b170bf8244f]
- `GraphStats.chip_ns` is host-clock time from submit to marker seen (50 us poll after a 2000 us spin), not GPU
  time. Use per-launch device stamps for a true split. [cortex omp-learn-f5a39ecbf8ef75f3, 2026-10-31]
- An instrument's off-switch control must also reject stale data from an earlier run (stamps once came back
  "valid" with stamping off). [cortex ec9876e5-643e-4558-9aa5-8b0b0589664f]
- The engine flushes GPU L2 at launch end, so a GPU-cached "control" read after completion proves nothing.
  [TEAM-MEMORY:15]
- Compute bytes-per-token floors with a stated bandwidth and say which: 273 GB/s nominal or 236.9 GB/s measured.
  Before tuning a grid constant: waves = ceil(CTAs / 48). About 22 us per launch is fixed cost, so fewer
  launches beat better grids. [TEAM-MEMORY:9, 16, 24; cortex omp-learn-ef4477f648e01652]
- Head-to-head runs: freeze the protocol before any timed number, check correctness first, report prompt
  processing and generation separately, record driver, clocks, power state and load per session, and disclose
  which arms load NVIDIA user-space libraries. Model: `HANDOFFS/H2H9B/PROTOCOL.md` (v3, 2026-10-27).
- Drake on comparisons (2026-11-13): if ours does not beat theirs, assign a root cause and corrective action,
  fix, retest. [cortex omp-learn-3d51cac320c021a3]
- Receipts: `spark-receipt` writes `YARDSTICKS/receipts/<date>-<NAME>.json` (energy, GPU W, load, MemAvailable,
  lock holders, NVRM error delta, exit code, git head). Wall energy under about 20 J is noise.
- **2026-11-28 Silicon Scope & Honesty Gate (`omega-receipt-lint`):** Every passing GPU receipt MUST explicitly tag its workload scope: **`MICROKERNEL_SASS_PASS`** for `<= 512 B` arithmetic/SASS/M16 probes vs **`FULL_WORKLOAD_GPU_PASS`** for full GEMM, attention, or multi-layer transformer runs (with concrete scale metadata): AND record **`XID_DELTA=0`**. Never conflate a `512 B` micro-kernel pass with a full workload pass, never emit bare `PASS` without scope, and preserve `PASS / FAIL / NOT_RUN / BLOCKED_HARDWARE` discipline (`skills/audit-receipt-linter/SKILL.md`).


## 7. Known traps & record conflicts (summary)

- **Coherence:** Host-polled completion markers, GPFIFO/USERD, and pushbuffers MUST use `nvrm_alloc_gpu_uncached` (cached polling hangs ~1.06 s or drops submissions), while chip-only intermediates must stay cached (~207 vs 153 GB/s).
- **Residency & recovery:** Never hot-swap or FLR `000f:01:00.0` (SoC reboot trap), never touch quarantined `aien_gpu.ko` (`RCCA-SPARK-DMA-UAF-20261126`), wait ~10 s or check free RAM between GPU exits, use fail-closed `sudo -n dmesg` for `XID_DELTA=0`, and size `SIGKILL` recovery kernels (`15M` iters) to avoid races or `NV_ERR_TIMEOUT`.
- **VFIO / bare-metal `SPARK.EFI`:** Linux `7.0.0-1019-nvidia` ACPI IORT RMR flags reject `VFIO_DEVICE_BIND_IOMMUFD` (`-EINVAL`) unless using initrd IORT override or bare-metal `SPARK.EFI`.
- **VFIO GSP lifecycle & teardown (`ollm-gb10-vfio` / `omega-vfio-compute`):** Never `pkill`/`kill` a running `ollm-gb10-vfio` process while it holds `/dev/vfio/20`: unclean VFIO close before `gsp_unload_ok` triggers a Spark SoC reset. Always size `--until` step targets to finish naturally inside the `spark-window` lease so `gsp_unload_ok` runs, stop daemonized `omega-vfio-compute` only via `/tmp/omega_vfio_stop`, and keep strictly **1 VFIO GSP lifecycle per boot** (a second VFIO/SEC2 open on the same boot resets the SoC).
- Full 28 numbered traps and unresolved record conflicts: [references/known-traps-and-conflicts.md](references/known-traps-and-conflicts.md).

## 8. What we do not use

- No CUDA toolkit in our path: no CUDA C++, nvcc, cuBLAS/cuDNN, CUDA runtime (Drake, 2026-09-23).
  [operator memory note `decision-leave-max.md`, `founding-principle-metal-first.md`]
- No new C/CUDA tools; new code is Omega (2026-10-24). [TEAM-MEMORY:4; RULES]
- No MAX for new model paths (2026-09-23). No Python as a structural part; Python is allowed for outside tools,
  references and measuring instruments (2026-10-29). [`decision-leave-max.md`; RULES "Python boundary"]
- Still used, and say so: NVIDIA's open kernel modules 580.173.02 (nvidia, nvidia-uvm) and NVIDIA's signed GSP
  firmware. "No CUDA" does not mean "no driver". Never claim "no NVIDIA code at all".
  [cortex omp-learn-6ef9994f2b45d5ef, omp-learn-b654f9a92d110794; operator memory note `sovereignty-no-outside-deps.md`]
- Own kernel driver work (L332 / `aien-gpu`, public on Interplane & GitHub `drakestapleton/aien-gpu` @ `8f7070c`):
  **HISTORICAL RECEIPT ONLY: `aien_gpu.ko` QUARANTINED (`chmod 000`) by `RCCA-SPARK-DMA-UAF-20261126` (Trap 23/24); DO NOT rebuild or `insmod`.** Window 1 earlier passed (2026-11-26) with zero `nvidia.ko`:
  Stage A/B/C, M16 (`0x16c0ffee` on `0xcec0`), 16 KB pure-Omega `aien-m16-om`, and full `ollm-gb10` compute
  (`456.80 TF` NVFP4, `D=2048` `gtrain4` `12,840 ms` = `1.17x` faster than `nvidia.ko`, `17/17` runs `fault_st=0x0`).
  Receipts: `aien-gpu/docs/evidence/window1-20261126T123915Z/` (`26` files + `SHA256SUMS.txt`).
  Guided installer & rollback: `sh scripts/install-gsp.sh` (`--status`, `--restore-nvidia`).
- NVIDIA user-space CUDA appears only as the comparison arm in head-to-heads. [`HANDOFFS/H2H9B/PROTOCOL.md`]

## 9. Where evidence goes

- Windows: `YARDSTICKS/windows/<id>/open.json`, `close.json`. Receipts: `YARDSTICKS/receipts/`.
- Keep native Omega calculation receipts beside the underlying logs, including units and precision.
- Facts others need: one BOARD line; lasting facts one line in `HANDOFFS/TEAM-MEMORY.md`; progress in the ledger
  (`ledger note ID "TEXT"`, `ledger done ID "EVIDENCE"`).
- Lessons: Cortex `aien-lessons` (Symptom / Root cause / Fix / Verified). Hardware investigations follow the
  `investigate` skill. [RULES]

## 10. What needs Drake

- Swapping the model that serves on MODEL_PORT, or changing a harness. [RULES "Harness lock"]
- Changing GPU clocks or power limits. [BOARD 2026-11-09T00:28:25Z]
- Touching UEFI NVRAM/SPI flash or the signed boot chain (always forbidden for agents; console-only for Drake).
- Re-enabling any model service at boot. [`HANDOFFS/RULE-spark-no-idle-models.md`]
- **Not Drake (autonomous when idle):** Using an idle chip, stopping an idle shared model under a board `CLAIM`, binding/unbinding `vfio-pci`, or performing a clean 1x `grub-reboot` VFIO recovery when `~/handoffs/BOARD.md` shows nobody else actively holds the GPU (Drake, 2026-11-30). Always acquire/release leases via `omega-realizer lease claim/release` (`BOARD.md` read-only mirror) and never `pkill` a running VFIO process or trigger sysfs PCIe FLR `reset`.


## 11-14. Reference inventories & boot checklists

- **Vendor docs (`DOCS` + Context7):** Always verify Spark known issues, `drop_caches` policy, and RM ioctls against NVIDIA docs rather than memory.
- **Own-driver GB20B (`580.173.02`) & VFIO silicon inventory (`spark-b87b`):** See [references/vfio-and-gb20b-inventory.md](references/vfio-and-gb20b-inventory.md), [references/gb20b-gsp-boot.md](references/gb20b-gsp-boot.md), and [references/gsp-firmware-580-173-02.md](references/gsp-firmware-580-173-02.md).
