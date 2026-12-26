# NVIDIA GB10: Docs, GB20B Boot Checklist & `spark-b87b` VFIO Inventory (2026-11-14 to 2026-11-26)

## 12. NVIDIA's own documentation (fetch it, never recall it)

Do not answer a vendor question from memory. Fetch the current page through Context7 (MCP server `context7`;
without the tools: `curl -G https://context7.com/api/v1/<id> --data-urlencode type=txt --data-urlencode topic=...`)
and quote the source URL. Library ids checked 2026-11-14:
- `/websites/nvidia_dgx_dgx-spark` (docs.nvidia.com/dgx/dgx-spark: user guide, known issues, updates, recovery)
- `/nvidia/open-gpu-kernel-modules` (the driver source we run; ioctl, UVM and error notes)
- `/websites/build_nvidia_spark` (NVIDIA's Spark playbooks; all CUDA-stack, comparison arm only)
The offline copies in `DOCS` (section 1) and the docs-read hook (section 2) still apply on the Spark.

What those pages say that matters here (fetched 2026-11-14, each from the URL named):
- Memory reporting on this unified-memory machine is a documented known issue. NVIDIA publishes a C routine that
  estimates allocatable memory from `/proc/meminfo`: MemAvailable plus free swap, adjusted for hugetlbfs pages,
  which cannot be swapped. [docs.nvidia.com/dgx/dgx-spark/known-issues.html] This Spark has no swap (0 B, read
  2026-11-14), and our own records add that mapped model pages must be subtracted (section 5).
- NVIDIA's documented workaround for memory-reporting problems is `sudo sh -c 'sync; echo 3 > /proc/sys/vm/drop_caches'`
  and then restarting the application. [same page] This is a third position beside the two in section 11
  ("=1 only" and "=2 worked"). It drops caches for every lane on the machine: post on the board first.
- Update path: `sudo apt update && sudo apt dist-upgrade`, `sudo fwupdmgr refresh`, `sudo fwupdmgr upgrade`,
  reboot. [docs.nvidia.com/dgx/dgx-spark/os-and-component-update.html] An update can change the driver
  (580.173.02 on 2026-11-15) and firmware under every measurement, and it reboots the machine: needs Drake.
- Firmware setup for Secure Boot changes is reached with `sudo systemctl reboot --firmware-setup`.
  [docs.nvidia.com/dgx/dgx-spark/dgx-spark.pdf] Secure Boot state is tied to the native-boot work: needs Drake.
- Device nodes: `ls /dev/nvidia*` is NVIDIA's first check when the GPU is not reachable. [same PDF]
- NVIDIA's container examples for this machine use CUDA 13 images (`nvcr.io/nvidia/cuda:13.0.1-devel-ubuntu24.04`).
  [docs.nvidia.com/dgx/dgx-spark/ngc.html] For us that is the comparison arm only (section 8).
- Driver recovery in the open-module notes is unload and reload: `rmmod nvidia_uvm nvidia_drm nvidia`, then
  `modprobe nvidia`, `modprobe nvidia_uvm`. [github.com/nvidia/open-gpu-kernel-modules, _autodocs/errors.md]
  That stops every GPU user on the Spark, so it follows the idle-chip rule in [SKILL.md section 10](../SKILL.md#10-what-needs-drake)
  (Drake, 2026-11-30): go ahead without asking only when the board (`BOARD.md`) shows nobody else actively holds the
  GPU, post `CLAIM` before and `RELEASE` after, and never under a resident seat (trap 5). While anyone holds the GPU, wait.
- The user-space control interface named there: `NV_ESC_CARD_INFO`, `NV_ESC_REGISTER_FD`, `NV_ESC_ALLOC_OS_EVENT`,
  `NV_ESC_CHECK_VERSION_STR`, `NV_ESC_IOCTL_XFER_CMD`, `NV_ESC_EXPORT_TO_DMABUF_FD`, `NV_ESC_WAIT_OPEN_COMPLETE`
  on `/dev/nvidia0`. [same repo, _autodocs/QUICK_REFERENCE.md] The `_autodocs` pages are generated summaries;
  for anything our driver code depends on, read the header in the pinned source instead.

## 13. Own-driver (aien-gpu) GB20B boot checklist

Before editing `aien-gpu` or scheduling a Window 0 cold boot on the Spark, read
[gb20b-gsp-boot.md](./references/gb20b-gsp-boot.md). For the 4x-verified bit-for-bit structure of
`gsp_ga10x.bin` (`580.173.02`) and firmware study hygiene rules (`0700` local-only, zero repo contamination),
read [gsp-firmware-580-173-02.md](./references/gsp-firmware-580-173-02.md). Summary:

- **Check prior work first:** prior pure-Omega GB20B SEC2/COTv2 work (`ogd-qual-gsp` / `omega-gpu-driver`
  `GB20B.md`) and `HANDOFFS/L332/` receipts already document the `580.173.02` HAL bindings; do not port from
  `GB10B` scratch assumptions.
- **Cold boot only (Window 0):** never hot-swap `aien_gpu` after `nvidia.ko` (trap 17) and never issue sysfs FLR
  on `000f:01:00.0` (trap 18). Stage all artifacts and checksums outside `/tmp` (trap 19); `spark-window` state
  resets across a reboot, so reclaim/track it on the board and remove any one-boot `nvidia` blacklist before the
  restore reboot (`BOARD 2026-11-18T23:42:35Z`).
- **Verify all GB20B HALs + ABI + mutants before spending a reboot:** `.fwsignature_gb20y`, `GspRmBoot_GB20B`
  (`monCodeOff=0xf000`), `GspRmFmcGfwProdSigned_GB20B`, FWSEC `0x5e0==0xFF`, `COTv2` (`860 B`, `FRTS=0`), SEC2
  `MSGQ` (`0x840c80/84`, `TAIL` before `HEAD` ack), Stage C bit-30 `RUNLIST_DOORBELL_ENABLE` (`| 0x40000000`),
  backwards-compatible `AGPU_ABI_VERSION=1` (version sub-blocks instead), `_Static_assert` wire layouts, and full
  fresh-clone + QEMU + mutation gates.
- **Live GB20B Window 0 Proven Invariants (2026-11-26, `~/work/claude-fresh-4c9fe76` @ `c974b3f`, receipts `~/handoffs/L332/`):**
  - **Pre-bootstrap hardware requirements:** Enable **9 MSI-X vectors** (`pci_alloc_irq_vectors`) and program the **sysmem flush buffer** (`NV_PFB_FBHUB0_PCIE_FLUSH_SYSMEM_ADDR_{LO,HI}` at `0x008a1d58/5c`) before `kgspBootstrap_GH100`; omitting either causes `GSP_INIT_DONE` to fail with `0x40 (NV_ERR_INVALID_STATE)`.
  - **Pre-boot RPC & `statq` link:** Queue both `GspSystemInfo` (`fn=72`, incl. `acpiMethodData.jt/caps=0x59`, `bPreserveVideoMemoryAllocations=1`, live `sysTimerOffsetNs`) AND `SET_REGISTRY` (`fn=73`, 37 keys incl. `OpenRmEnableUnsupportedGpus=1`, `EnableGpuFirmware=18`, `RMSecBusResetEnable=1`) before boot; retry `!linked && code == 1` in `agpu_boot_wait` (avoiding 0 us `statq` race) and assert `GSP_INIT_DONE` `rpc_result == 0`.
  - **Stage C channel & GMMU invariants:** Bound `om_call` refusal check to `[1000000, 1000100)` (valid 64-bit PDE/PTE words are `>= 1 MB`); allocate GPFIFO ring GPU-VA-only (not `M_CONTIG`); place `kva` at `8 GiB` (`< 40-bit`, avoiding `0x1000000000000` 48-bit truncation to `0x0`); patch `SC_PDB(0)` (`inst+0x2a0`) and promote global GR buffers (`engine[17..23]`) to eliminate `HUB_SCC_NB` NULL MMU faults.
  - **Window 1 `B_COMPUTE (0xcec0)` unlock (2026-11-26, `c0e2873` / `8f7070c`):** On GB20B (`bOverrideContextBuffersToGpuCached = NV_FALSE`), map ALL GR context buffers (`MAIN`, `PATCH`, `PAM`, `GCB[0..6]`) **GPU-uncached** (`VER3 PTE PCF=0x11`); otherwise FECS golden-context writes stay trapped in GPU L2 and GSP returns `NV_ERR_NO_MEMORY (0x51)`. Guard `GCB[5..6]` `bInitialize=1` once (`rm->gcb_init`) and unmap/free `gcb_map` on release/unload.
  - **Pure-Omega final state (Drake, 2026-11-26):** Stop iterating on Linux C shims. All new GB20B driver/OS/Helix code goes into pure seeded `.om`: `aienux/native/omega/gpu/` (16/16 `kcheck` units incl. `gb20b_policy.om`), `aienux/native/omega/helix/` (`aienos_helix.om` + QEMU-tested `AIENOS-HELIX-AA64.EFI` staged strictly in `build/`), `omega-gpu-driver/chan/gb20b_policy.om`, and `omega-helix/native/gpu/aien_m16.om`.
  - **UEFI guarddog hygiene:** Never include literal blocked firmware tool/path tokens even inside `# comments` of `run_command` shell scripts (the `PreToolUse` UEFI guarddog matches raw command text).

## 14. Pure-Omega Userspace VFIO & Verified `spark-b87b` Silicon Inventory (2026-11-26)

- **Pure-Omega Userspace GPU Path (`vfio-pci` + ARM SMMUv3):** Preferred Linux GPU path (no `nvidia.ko` or custom kernel module), currently **`BLOCKED_HARDWARE` on stock `7.0.0-1019-nvidia`** due to ACPI IORT `RMR_NODE idx=50` `remap_permitted=0` (Trap 25; use `CONFIG_ACPI_TABLE_UPGRADE=y` opt-in initrd or bare-metal `SPARK.EFI`). `000f:01:00.0` (GB20B `10de:2e12`) sits **alone** in `IOMMU group 20` (`type = DMA`), so ARM SMMUv3 hardware physically blocks a userspace GPU bug from corrupting Linux kernel VFS/mm memory.
- **Spark `7.0.0-1019-nvidia` VFIO/IOMMUFD Kernel Config:** `CONFIG_VFIO=m`, `CONFIG_VFIO_PCI=m`, `CONFIG_VFIO_DEVICE_CDEV=y`, `CONFIG_IOMMUFD=m`, `CONFIG_IOMMUFD_VFIO_CONTAINER=y`. Do **not** look for `vfio_iommu_type1` (`CONFIG_VFIO_CONTAINER` is unset: `iommufd` provides `/dev/vfio/vfio` container compatibility). Bind via `sudo modprobe iommufd && sudo modprobe vfio-pci` + `driver_override=vfio-pci` + `drivers_probe` (never trigger sysfs PCIe FLR `reset`, Trap 18).
- **Built-in `omc` VFIO Support:** `seed/omc/omc.om` already provides standalone VFIO descriptor-kind tracking (~line 8933), `DSB SY`-bracketed 32/64-bit `mmapio` (~line 10693), and bounded `GET_IRQ_INFO`/`SET_IRQS` ioctls (no arbitrary `USERPTR`).
- **Verified Grace ARMv9.2 CPU Silicon Flags (`lscpu`, 10× Cortex-X925 + 10× Cortex-A725, 25 MiB L2 + 24 MiB L3):**
  - Hardware crypto: `sha3`, `svesha3`, `sha512`, `sha2`, `aes`, `sveaes`, `pmull`, `svepmull`, `sm3`, `sm4`, `crc32`
  - Hardware vector/matrix: `sve`, `sve2`, `svei8mm`, `svebf16`, `svebitperm`
  - Hardware security: `paca`, `pacg` (Pointer Authentication), `bti` (Branch Target ID), `dit` (Data-Independent Timing), `sb`
- **Verified `spark-b87b` Peripherals & Hardware Monitors (`lspci -nnk`, `lsusb`, `/sys/bus/event_source`):**
  - Monitors & hypervisor: `15× smmuv3_pmcg_*`, `arm_spe_0`, `armv8_pmuv3_{0,1}`, `/dev/kvm`, `/dev/vhost-{net,vsock}`
  - Security & resilience: `/dev/hwrng` (`arm_smccc_trng`), `/dev/watchdog0` (`sbsa_gwdt`), YubiKey 4/5 (`1050:0407`, Bus 005), CyberPower `PR1500LCDRT2U` UPS (`0764:0601`, Bus 001)
  - NICs & storage: Realtek `RTL8127` 10GbE (`10ec:8127`, `enP7s7`), unused MediaTek `MT7925E` Wi-Fi 7 + BT 5.4 (`14c3:7925`, `wlP9s9` currently `DOWN`), Samsung 4 TB NVMe (`144d:a810`, `/dev/nvme0`), HDMI Audio / Tensilica HiFi DSPs. Note: **no `mlx5` ConnectX-7 PCI function** currently enumerates in `lspci` on `spark-b87b`.
