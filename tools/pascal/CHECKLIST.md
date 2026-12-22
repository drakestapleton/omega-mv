<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Pascal test for Hans

Thanks for offering both GTX 1080 Tis. The most useful first result is one
native Linux run. If time permits, repeat it under WSL2 on the same machine
with the same archive. A failure report is useful too.

## First run

- [ ] Use an x86-64 Linux shell with glibc 2.34 or newer, for example Ubuntu
      22.04 or 24.04. On WSL2, use the Linux home directory and the NVIDIA
      driver supplied by Windows.
- [ ] Leave both cards visible, close other GPU workloads, and keep the same
      clock, power and SLI settings on both systems. No root access, CUDA
      toolkit, model weights or clock changes are needed.
- [ ] Put the archive and its checksum file in a writable directory. Check
      the download, extract it once and verify the files.

```sh
sha256sum -c omega-pascal-sm61.tar.gz.sha256 &&
tar -xzf omega-pascal-sm61.tar.gz &&
cd omega-pascal-sm61 &&
sha256sum -c SHA256SUMS
```

- [ ] If all checksums match, run this one command from the extracted folder.

```sh
./omega-pascal
```

- [ ] Keep the printed `omega-pascal.<sha256>.json` file. Each run gets its
      own file. A peer route marked `NOT_RUN can_access_peer=0` is useful
      information. Leave the system configuration alone.
- [ ] If the command reports `FAIL` or `BLOCKED_HARDWARE`, stop there and send
      the report. If no report appeared, share the exact terminal error after
      removing private paths. Check that you extracted the whole directory.

## Optional model comparison

If you already have both CUDA builds, you can substitute the command below
for the first run. It repeats the same hardware checks before benchmarking.
Use the Qwen3.6-35B-A3B Q4_K_S GGUF from your post and two separate
`b13448` build directories. Replace the three paths with your own.

```sh
./omega-pascal --bench \
  "/path/to/model.gguf" \
  "/path/to/stock/build/bin/llama-bench" \
  "/path/to/second-wind/build/bin/llama-bench"
```

This runs stock layer split, stock tensor split, then Second Wind tensor
split. It measures prompt processing and generation separately. The Omega
tests are standalone kernels. This round does not run a model through Omega.

## Send back

- [ ] Review and attach the JSON for each run. Say which file came from
      native Linux and which came from WSL2. Nothing is uploaded automatically.
- [ ] Note whether an SLI bridge is installed, whether SLI is enabled, the
      PCIe slot widths if known, and any overclock, power limit or display load.
- [ ] For a model run, include the llama.cpp and Second Wind revisions,
      CUDA toolkit version and any local patch changes. Mention any errors.
- [ ] Please keep weights, prompts, full environment dumps and unedited
      console logs local. The JSON contains the model hash for a model run.

A short reply is enough.

> - Native Linux report attached. WSL2 report attached / not run.
> - SLI bridge and settings ...
> - PCIe slots, clocks, power and display use ...
> - Optional build revisions and anything unexpected ...
