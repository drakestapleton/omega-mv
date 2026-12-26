# NVIDIA GB10: Known Traps & Record Conflicts (2026-11-14 to 2026-11-27)

## 7. Known traps (symptom; cause; fix; source)

1. Host-polled completion marker arrives about 1.06 s late or never (`marker2_wait word=0x0`); the marker memory
   was GPU-cacheable system memory, which NVIDIA's `nvos.h` says is not coherent with CPU mappings; allocate
   poll and marker memory with `nvrm_alloc_gpu_uncached`. [cortex d03a999a-1d55-4875-83d1-ba277daae049, a4f2b40e-5327-410c-8763-d38cac94202b]
2. GPU re-executes old commands or never reports the next job; CPU-rewritten, GPU-read memory (GPFIFO/USERD,
   pushbuffers, pools) was GPU-cacheable; make it GPU-uncached, or use NVIDIA's flush and invalidate sequence.
   Regression test: physics `nvrm/submission_visibility_gates.c`. [cortex d116ecf9-6d98-439e-880b-8a721d77cf46]
3. Decode slow (GEMV 153 of 273 GB/s) after "uncache everything"; chip-only intermediates were uncached, so every
   read went to DRAM; keep host-touched regions uncached and chip-only intermediates cached (153 to about
   207 GB/s, 2026-10-19). Caching weights gave no gain. [cortex 015433e3-f08c-43f6-a666-adf4fd1ca630]
4. Resident GPU program unreliable; fix was four rules: scoreboard every control word, uncached poll memory,
   regcount >= used + 2 (top 2 registers reserved), MEMBAR.SC.SYS before the tail store.
   [cortex 1d867912-a365-4af3-948d-74055e7bfef1]
5. `NV_ERR_TIMEOUT ... STOP_CHANNEL` jams (158 on 2026-09-28); our own tests were killed mid-run and the resident
   seat kept spinning; never kill, force-stop or `timeout` a chip test with a resident seat, run it detached,
   one GPU test at a time. [cortex d601e9b6-c4e7-4076-b2f9-9c6af933c604]
6. New GPU client fails at channel create with status 81 (0x51 NV_ERR_NO_MEMORY) while tens of GB are free; the
   driver wants one contiguous block and `/proc/buddyinfo` shows 0 free order-9 blocks; read MemFree and
   buddyinfo, not MemAvailable. What cleared it on 2026-11-12, run with root privileges: `sync`, then
   `sysctl vm.drop_caches=2`, then `sysctl vm.compact_memory=1` (see section 11 before using).
   [cortex 13b21036-23ea-497f-956a-9b12f476ead4, 45a41b22-bf26-4013-848f-1c2fb21156a9]
7. A gate inside the judge sat 83 minutes in `flock -x`; it re-opened the lock its own parent held; use physics
   `tests/gb10_lock.sh` (walks ancestors), honour `AIEN_GB10_LOCK_HELD=1`; to unstick, kill only the waiting
   flock, never the holder. [cortex f92b85a0-7c59-4ad6-b12f-14b9af1401f2]
8. Server answers 503 "GPU lock held" forever while sweeps run; its non-blocking poll never wins against queued
   flock(1) waiters; queued blocking acquire fixed the 27B door (2026-10-19). [cortex 53b7935d-e09a-404e-872b-bf92950945c1]
9. Builds stall for 25 min behind a measurement; `quiet-measure flock /tmp/aien-gb10.lock CMD` took the quiet
   lock first then queued for the chip; lock order is chip first, then quiet. The fix was recorded as not yet
   installed. [cortex 7c23b9f3-1cf9-4ebe-a1ad-07da3d83c94c]
10. Kernel refuses or misbehaves above 32 KiB shared memory; QMD word 36 was a constant; it is now written per
    launch, code cap 65536 bytes. Treat any such constant as unproven until a chip gate has run above it.
    [cortex e10e9c85-a431-4f9b-81cc-8089b1c247ac, omp-learn-6ef9994f2b45d5ef]
11. Hand-written cubin rejected by `cuModuleLoadData` (error 200) on sm_121; it lacks the `.nv.capmerc` and
    `.nv.merc.*` sections. [cortex omp-learn-73e93cda4e7f6b89, 2026-10-23]
12. A "native" harness secretly linked libcuda (M16, failed audit); prove independence with `ldd`, `nm -u` and
    `/proc/PID/maps`. [cortex 77d59ce6-40d7-4991-8e6a-f72cd34f2340]
13. Outputs left unwritten after completion was signalled (about 1 in 2,800 launches, marked UNVERIFIED in the
    record); a 200 ms host delay cut 781/6000 to 2/6000; full cause unresolved. [cortex a667cbb7-dd17-44f5-a7ce-085d3d3ab9f7]
14. Power: on 2026-11-08 a sustained full-GPU load hit an 85 W hard stop 3 times in 5 min (peak 87 W); notes from that workload's authors say
    some Sparks power off at sustained 88 to 92 W. Changing clocks (`nvidia-smi -lgc`) is Drake's call; the
    standing brief was stock clocks and power limits only. [BOARD 2026-11-08T23:37:31Z, 2026-11-09T01:46:45Z]
15. NVRM "Out of memory" retry lines without an Xid can appear in the kernel log on a run that still finishes
    rc 0 with correct numbers. [BOARD 2026-11-14T19:33:26Z]
16. A long job launched over ssh hangs; use `nohup setsid ... </dev/null >log 2>&1 &`.
    [cortex omp-learn-0bcfaab846d0e636]
17. Own-driver (`aien_gpu.ko`) Stage B stops immediately on a warm Spark (`mmio_us=230`, `polls=0,0,0,0`,
    `gsp_mb0=0x80000000`) and reloading `nvidia.ko` then fails (`ksec2PollForCanSend_IMPL: Timed out waiting for
    SEC2 command queue to be empty`, `0x110094=0xbadf4100`); unloading `nvidia.ko` leaves GSP suspended
    (`LIBOS_INTERRUPT_PROCESSOR_SUSPENDED`), and SEC2 only cold-starts GSP once per reset; never hot-swap
    `aien_gpu` onto a warm `nvidia`-booted Spark: own-driver GSP boot requires a cold boot with `nvidia`
    blacklisted (Window 0) and explicit operator approval for the restart. Also stop `aien-run-spark-sensors.service`
    beside `nvidia-persistenced` if unloading `nvidia*`, or `rmmod` returns `EBUSY`.
    [BOARD 2026-11-18T23:08:51Z, 23:17:45Z, 23:18:38Z]
18. Sysfs PCIe FLR (`echo 1 > /sys/bus/pci/devices/000f:01:00.0/reset`) drops SSH and forces a full SoC reboot
    (~60 s) instead of resetting only the GPU; `PDB_PROP_GPU_TRIGGER_PCIE_FLR` is `GB10B`-only (`NV_FALSE` on
    `GB20B`, `open-gpu-kernel-modules 580.173.02` `g_gpu_nvoc.c`); never use sysfs FLR as a non-reboot recovery or
    hand-back step on the Spark. [BOARD 2026-11-18T23:17:45Z, 23:42:35Z]
19. Driver patches, built `.ko` modules, staged GSP packages, and live logs disappear after a GPU swap/reboot;
    they were staged under `/tmp`; always stage driver checkouts, built modules, firmware packages, `.om` binaries,
    and checksum manifests in persistent storage and write live logs into `HANDOFFS` before any module swap or
    reboot. [BOARD 2026-11-18T23:17:45Z]
20. Cold-boot Stage B fails at `stage=7` (`polls=0,0,0,1`, `hwcfg2=0xbadf4100`, `gsp_mb0=0xbadf4100`) even with
    `NO_NVIDIA_LOADED`; the driver used `GB10B` HALs (`SEC2 MAILBOX0` poll, `COTv1`, `GB10B` images,
    `.fwsignature_gb10y`) on a `GB20B` die (`BOOT_42=0x1bba1000`), and step 8 mistook PRI target-mask lockdown
    (`0xbadf4100`) for lockdown release; port every HAL to `GB20B` (see `./references/gb20b-gsp-boot.md`) before
    spending a Window 0 reboot. [HANDOFFS/L332/window0-20261118T234217Z; BOARD 2026-11-18T23:44:02Z, 23:51Z]
21. HTTP server binary (`serve_cli.om`) parses a new mode flag (e.g. `--nv4`) without wiring the corresponding decode graph (`q38ReplayPre 10`), causing silent repetition/EOS while `decode_cli.om` works; verify `serve_cli.om` wires the graph and always check output coherence.
22. Heavy NVMe I/O (`du`, multi-100 GB `rm -f` cleanup) on a >90%-full Spark SSD running concurrently with an exclusive `spark-window` can starve `sshd` (ping stays alive while SSH banner exchange stalls/resets); serialize bulk disk cleanup outside live GPU windows.
23. `aien_gpu.ko` QUARANTINED (`RCCA-SPARK-DMA-UAF-20261126`): `~/work/claude-fresh-4c9fe76/kmod/aien_gpu.ko.QUARANTINED-RCCA-20261126` (`chmod 000`, SHA-256 `6105c3cf...`) is permanently disabled after Trap 24's DMA-UAF `inode_cache` corruption. NEVER rebuild or `insmod` `aien_gpu.ko`; on non-quarantined sanctioned paths, recover cleanly without re-asking for duplicate session permission.
24. **Kernel VFS/mm memory corruption & soft-lockup crash 1 s after `aien_gpu.ko` `chan_alloc`/`sc_pdb0`:** Spark ICMP ping stays alive (`2-3 ms`) while `ssh` stalls (`Connection timed out during banner exchange`) and `interplane.io` times out until hard reboot; `journalctl -b -1 -k` shows `Unable to handle kernel paging request at virtual address 3e933f5b3e20be2c` / `bebfbd413d9fbdbc` in `find_inode_fast` (or `BUG: Bad rss-counter state`), followed by `queued_spin_lock_slowpath` soft-lockups (`82-127 s`) on `du`/`kworker` and `pam_systemd(sshd:session): Connection timed out`. Observed twice on 2026-11-26 (`19:10:54 -> 19:12` and `20:17:29 -> 20:42`) right after `insmod /home/drakestapleton/work/claude-fresh-4c9fe76/kmod/aien_gpu.ko` (stale `06:35` `.ko` vs `07:08` `c0e2873` source). Fix: never `insmod` stale or unverified C `aien_gpu.ko` builds; retire C kernel wrappers in favor of pure seeded `.om` with DMA-disjointness and fence-before-recycle verification. When SSH stalls while ping works, inspect `journalctl -b -1 -k` for `Tainted: [D]=DIE` + `find_inode_fast` / `soft lockup` before suspecting UEFI/boot drivers.
25. **Stock `7.0.0-1019-nvidia` VFIO/IOMMUFD `-EINVAL` from ACPI IORT RMR (`omega-gpu-vfio` 2026-11-27 receipt):** BIOS ACPI IORT `RMR_NODE idx=50` sets `flags=0x10` (`ACPI_IORT_RMR_REMAP_PERMITTED=0`) across 3 carveouts (`0xa1600000..0xb97fffff`, `0x280000000..0x302ffffff`), forcing `dev->iommu->require_direct=1` so `VFIO_GROUP_GET_DEVICE_FD` and `VFIO_DEVICE_BIND_IOMMUFD` fail with `-22 (-EINVAL)` (while read-only `bar0_ident` passes). Note `7.0.0-1019-nvidia` has `CONFIG_ACPI_TABLE_UPGRADE=y` + `SecureBoot disabled` as an opt-in initrd IORT fallback, while the primary zero-Linux path is bare-metal Aienux (`SPARK.EFI`).
26. **Bare-Metal `SPARK.EFI` Safety & Hot-Load Architecture:** Unified `SPARK.EFI` (`aienux/spark/`: HDMI GOP `fb_con.om`, Stage 4B M16 `0x16c0ffee`, 4 GiB NC/WB pools disjoint from the 3 mandatory RMRs, `flight_rec.om`, `< 80 W` `WattCBF`, `hotload.om` `OMHL01` zero-reboot Ed25519 hot-loading on `:18100`, paired with `omega-link/build/spark-ctl-macos` and `omega-helix` `TARGET=gb10-bm` `context_bm.om`/`net_ckpt.om`) keeps `nvme0n1p2` strictly read-only and streams trained artifacts over RTL8127 10GbE; agents NEVER touch UEFI/ESP: only Drake runs `stage_bootnext.sh --apply --i-am-at-the-console` (one-shot `BootNext`, `Boot0001` Ubuntu untouched) + 10 s AC cold power-cycle.
27. **Silent false-green `XID_DELTA=0` under `dmesg_restrict=1` and unprivileged ACPI `EACCES` (`-13`):** Running `XID0=$(dmesg | grep -c "NVRM: Xid" || true)` as non-root fails with `dmesg: read kernel buffer failed: Operation not permitted` and silently records `0` from empty output (and unprivileged `/sys/firmware/acpi/tables/IORT` opens return `-13 -EACCES`). Always use a fail-closed `read_dmesg()` helper (`sudo -n dmesg` when non-root, aborting if unreadable or `DMESG_BASE <= 0`), log `DMESG_BASE`/`DMESG_END`, and scan `dmesg_delta` for `NVRM: Xid|NVRM: nvAssertOkFailed|NV_ERR_TIMEOUT|smmu.*fault|iommu.*fault|unable to handle kernel|soft lockup|bad rss-counter|oops`.
28. **Non-racy `SIGKILL` mid-dispatch recovery testing without Trap 5 (`STOP_CHANNEL` timeout):** A too-short test kernel (`<= 2M` single-warp iters) can finish during a `50 ms` shell poll window so `kill -9` hits a sleeping process instead of an in-flight kernel, while an infinite or `>= 20M`-stall loop risks `NV_ERR_TIMEOUT (0x65)` in `NVA06F_CTRL_CMD_STOP_CHANNEL`. Size the bounded SM121 loop so execution outlives fast kill polling (`15M` iters ≈ `200-500 ms` with `5 ms` harness polling) while remaining well under RM's preempt timeout, print `VICTIM_IN_FLIGHT` unbuffered immediately after `nvsend`, and have the victim poll its completion word (`1 ms`) to emit `VICTIM_ALREADY_FINISHED` if it finishes before `SIGKILL` so the harness fails closed on any race.


## 11. Where the records disagree or are unconfirmed

- Chip name: bare-metal `GPUID.TXT` (2026-11-12) and live `aien_gpu.ko` Stage A (2026-11-18) both confirmed
  `BOOT_0=0x1bb000a1`, `BOOT_42=0x1bba1000` (`GB20B`, arch `0x1B`, impl `0xB`; `g_hal_archimpl.h:96`). Driver boot
  HALs must target `GB20B`, not `GB10B` (section 13). Whether NVIDIA UVM's GB10B sticky-L2 quirk applies remains
  INFERRED, not measured (L1267); the cache traps in section 7 were measured on this chip either way.
- Which lock the MODEL_PORT server holds: chip-watchdog's header says the live server uses its own lock, and older
  start recipes set `AIEN_SERVE_GPU_LOCK=/tmp/aien-serve-MODEL_PORT.lock`; the motor-revival unit does not set it, and
  on 2026-11-15T01:54Z the server held `/tmp/aien-gb10.lock` exclusively. Whether the watchdog would kill an
  idle server holding that lock was not confirmed.
- Is the 35B retired? `q36-extra` says the 35B was retired by Drake on 2026-11-06 and MODEL_PORT is reserved for the
  own Omega LLM; the board shows the 35B started on MODEL_PORT by motor-revival through 2026-11-15.
- How the model is started may change: a lane is moving user units from systemd to `aien-supervise`
  (BOARD 2026-11-15T01:52Z). Check the board before trusting the `systemctl` commands in section 4.
- `drop_caches`: the coordinator allowed only `=1`, "never 2 or 3" (BOARD 2026-11-10T13:20:13Z); two days later
  only `=2` cleared the fragmentation (BOARD 2026-11-12T03:30:05Z). No later ruling found. Post on the board first.
- Bandwidth ceiling: TEAM-MEMORY:9 computes ceilings at 273 GB/s; the 2026-10-25 measurement says use 236.9.
- Max SM clock: one research brief quotes 3003 MHz from nvidia-smi (cortex bf03fc8c-0ece-40ab-baeb-c3caeaecc234);
  observed under load were 2548 and 2444 MHz.
- Shared memory per SM: 100 KiB carvable (measured), "99 KB" in L293, code cap 65536 bytes.
- Server memory while serving: about 47 GB resident (2026-10-25), 56089 MiB by nvidia-smi (2026-11-15), about
  62 GB RSS for the earlier 30B (2026-10-31). Different builds and context sizes; measure, do not assume.
- Not found in the records searched: a written list of everything that invalidates a timing; a documented power
  limit for this unit; a tool named `motor-revival` (it is a unit name and a ledger owner, not a command);
  any `LESSON-*.md` about the GPU (the only one is the harness wipe).
