<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Release hardware minimum

**Before publishing, require at least one successful native run on each of Linux ARM64,
Apple Silicon macOS, Linux x86-64 and an NVIDIA GPU.** Any missing result,
`NOT_RUN` or `BLOCKED_HARDWARE` on these targets holds the release.
Extra runs on one platform cannot replace another.
Report additional devices separately and identify anything left untested.

## How a release qualifies

The [tag pipeline](../../.gitlab-ci.yml) builds and checks both Linux
targets and runs the shipped Mac compiler and the live NVIDIA workload.
Each runner uses a clean checkout of the tag commit and a new output
directory. The release job depends on all four jobs and the existing
release metadata checks. Ordinary branch tests qualify metadata only.

| Required machine | Invocation of `sh si/release/test_release_gate.sh` | Required execution |
| --- | --- | --- |
| Linux ARM64 | `--capture linux-arm64` | Native compiler, hello output and diagnostic control |
| Apple Silicon macOS | `--capture macos-arm64` | Signed compiler, live libraries, negative control and self-rebuild |
| Linux x86-64 | `--capture linux-x86_64` | Native compiler, hello output and diagnostic control |
| NVIDIA GB10 on Spark | `--capture nvidia-gb10` | Strict suite with `--gb10`, full workloads and `XID_DELTA=0` |

The protected `omega-gb10` runner needs an exclusive Spark window and a
Realizer lease held by the job or its ancestor. The strict suite checks the
active claim. An unavailable runner leaves publication pending. A failed
workload fails the pipeline. The optional Mac cross-build diagnostic cannot
satisfy the native Mac requirement.

## Inspect the run

The release gate runs the compiler composer with `--check-mit`. Each
`.om` in `seed/omc/uni/omc-uni.units` must start with the MIT notice
or place it after `om2`. The check reads each file before embedding and
preserves separate notices inside it. Custom builds can still use the
composer without the release flag.

The job launcher binds the project, pipeline and commit from GitLab to
the input hashes, job ID, platform, device, UTC start and end, command,
exit status and checked output under `build/release/<target>/`.
Keep the job trace with the artifacts. The launcher prints their digests.
Use a new pipeline for a new attempt. Never commit or restore these outputs
from a cache. The jobs rely on trusted runners and GitLab artifact delivery.

`sh si/release/test_release_gate.sh --publish` checks the artifacts from
the required jobs against this pipeline and the shipped compiler hashes,
then runs refusal tests. Running the command without arguments checks
release metadata only. A dated receipt from another run is historical.
