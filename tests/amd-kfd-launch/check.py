#!/usr/bin/env python3
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
"""Level 2 driver for the UXL brief, on the omega-mv tree.

Rebuilds the direct-KFD launcher and the gfx942 kernels with seed/out/omc
and compares them to gpu/amd/card.tsv (the receipt hashes). launch-x86 and
vadd are the hashes printed in Zenodo 10.5281/zenodo.24237047.

Arm64-only instruments (tests/amd-kfd-launch/trace.c in the CUDApp layout,
and tests/kfd/trace.c here) are SKIPPED on any host that is not aarch64.
A skip is counted and is not a pass. A hash mismatch exits 1. If omc cannot
be executed, the rebuild is SKIPPED and the exit is 77.
"""
from __future__ import annotations

import hashlib
import platform
import subprocess
import sys
import tempfile
from pathlib import Path

BRIEF_LAUNCH = "08a504911ec6e87a9746632a14d22245155597e3a8ed384c93c0e5260bb691e1"
BRIEF_VADD = "10eb12e019ff2117ddc0190650899d4254589375c62e5ebb970b1bbb7e67e55f"
ROOT = Path(__file__).resolve().parents[2]


def sha256_file(path):
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        while True:
            block = handle.read(1024 * 1024)
            if not block:
                break
            digest.update(block)
    return digest.hexdigest()


def card_rows(path):
    rows = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        kind, name, digest = line.split()
        rows.append((kind, name, digest))
    return rows


def select_host_omc():
    system = platform.system().lower()
    arch = platform.machine().lower()
    if system == "darwin" and arch in ("arm64", "aarch64"):
        return ROOT / "seed/out/omc-macos", "a64macos"
    if system == "linux" and arch in ("x86_64", "amd64"):
        return ROOT / "seed/out/omc-x86_64", "x86linux"
    return ROOT / "seed/out/omc", "a64linux"


def omc_runs(omc):
    try:
        proc = subprocess.run(
            [str(omc)],
            input=b"fn main to int\nret 7\nend\n",
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=90,
        )
    except OSError as exc:
        return False, "cannot execute %s (%s)" % (omc.name, exc)
    except subprocess.TimeoutExpired:
        return False, "%s timed out" % omc.name
    err = proc.stderr.decode("utf-8", "replace").strip()
    if proc.returncode != 0 or not proc.stdout.startswith(b"\x7fELF"):
        return False, "%s exit %s (%s)" % (omc.name, proc.returncode, err or "no ELF output")
    return True, "%s executed (%d byte program)" % (omc.name, len(proc.stdout))


def enable_hint(system, arch):
    return (
        "No runnable native omc found for %s/%s (expected seed/out/omc on Linux aarch64, "
        "seed/out/omc-x86_64 on Linux x86_64, or seed/out/omc-macos on macOS arm64). "
        "On Windows, run inside WSL 2."
        % (system, arch)
    )


def stream(cmd, cwd):
    proc = subprocess.Popen(
        cmd,
        cwd=str(cwd),
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    assert proc.stdout is not None
    lines = []
    for raw in proc.stdout:
        line = raw.decode("utf-8", "replace").rstrip("\n")
        print(line, flush=True)
        lines.append(line)
    code = proc.wait()
    return code, lines


def compare(kind, name, expected, artifact):
    if artifact is None or not artifact.is_file():
        computed = "MISSING"
        verdict = "MISMATCH"
    else:
        computed = sha256_file(artifact)
        verdict = "MATCH" if computed == expected else "MISMATCH"
    print(
        "HASH %s %s expected %s computed %s %s" % (kind, name, expected, computed, verdict),
        flush=True,
    )
    return verdict == "MATCH"


def main():
    system = platform.system()
    arch = platform.machine()
    print("HOST os=%s arch=%s python=%s" % (system, arch, platform.python_version()), flush=True)
    scan = subprocess.run([sys.executable, str(ROOT / "tools/uxl/windows_paths.py")])
    if scan.returncode:
        print("LEVEL2_COUNTS pass=0 fail=1 skip=0", flush=True)
        return 1

    arm = arch in ("aarch64", "arm64")
    skipped = 0
    if arm:
        trace = ROOT / "tests/amd-kfd-launch/trace.c"
        if not trace.is_file():
            print(
                "SKIP tests/amd-kfd-launch/trace.c: arm64-only instrument is not in this tree "
                "(it stays in CUDApp); host is %s/%s" % (system, arch),
                flush=True,
            )
            skipped += 1
    else:
        print(
            "SKIP tests/amd-kfd-launch/trace.c: arm64-only (AArch64 ptrace); "
            "detected host %s/%s; not compiled, not passed" % (system, arch),
            flush=True,
        )
        print(
            "SKIP tests/kfd/trace.c: arm64-only (AArch64 ptrace); "
            "detected host %s/%s; not compiled, not passed" % (system, arch),
            flush=True,
        )
        skipped += 2

    omc, host_target = select_host_omc()
    ok, detail = omc_runs(omc)
    print("OMC %s sha256=%s" % (detail, sha256_file(omc) if omc.is_file() else "MISSING"), flush=True)
    if not ok:
        print("SKIP Level 2 rebuild: %s" % enable_hint(system, arch), flush=True)
        print("LEVEL2_COUNTS pass=0 fail=0 skip=%d" % (skipped + 1), flush=True)
        return 77

    pinned = card_rows(ROOT / "gpu/amd/card.tsv")
    by_name = {(kind, name): digest for kind, name, digest in pinned}
    card_launch = by_name.get(("bin", "launch-x86"))
    if not card_launch or by_name.get(("obj", "vadd")) != BRIEF_VADD:
        print(
            "FAIL card.tsv missing bin launch-x86 or obj vadd does not match "
            "Zenodo 10.5281/zenodo.24237047",
            flush=True,
        )
        print("LEVEL2_COUNTS pass=0 fail=1 skip=%d" % skipped, flush=True)
        return 1
    print(
        "PINNED gpu/amd/card.tsv (MI300X receipt). launch-x86=%s; vadd matches "
        "Zenodo 10.5281/zenodo.24237047 (historical brief launch-x86=%s)."
        % (card_launch, BRIEF_LAUNCH),
        flush=True,
    )

    parent = Path(tempfile.mkdtemp(prefix="uxl-level2-"))
    scratch = parent / "work"
    scratch.mkdir(parents=True, exist_ok=True)
    print("LEVEL2 rebuild start (host_target=%s)" % host_target, flush=True)

    if host_target == "a64linux":
        gate = parent / "gate"
        blob = b"om2\n" + (ROOT / "seed/ng/sha256.om").read_bytes() + (ROOT / "gpu/amd/gate.om").read_bytes()
        proc = subprocess.run(
            [str(omc)],
            input=blob,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=180,
        )
        if proc.returncode != 0 or not proc.stdout:
            sys.stderr.write(proc.stderr.decode("utf-8", "replace"))
            print("FAIL building gpu/amd/gate.om exit %s" % proc.returncode, flush=True)
            print("LEVEL2_COUNTS pass=0 fail=1 skip=%d" % skipped, flush=True)
            return 1
        gate.write_bytes(proc.stdout)
        gate.chmod(0o700)
        code, _lines = stream([str(gate), str(omc), str(scratch)], ROOT)
        if code != 0:
            print("FAIL gpu/amd gate exit %s" % code, flush=True)
            print("LEVEL2_COUNTS pass=0 fail=1 skip=%d" % skipped, flush=True)
            return 1
    else:
        launch_files = [
            "gpu/amd/kfd/launch/common.om",
            "gpu/amd/kfd/launch/elf.om",
            "gpu/amd/kfd/launch/device.om",
            "gpu/amd/kfd/launch/dispatch.om",
            "gpu/amd/kfd/launch/plan.om",
            "gpu/amd/kfd/launch/main.om",
            "gpu/amd/kfd/cli.om",
        ]
        launch_body = b"".join((ROOT / p).read_bytes() for p in launch_files)
        p_lx = subprocess.run(
            [str(omc)],
            input=b"target x86linux\nom2\n" + launch_body,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=180,
        )
        if p_lx.returncode != 0 or not p_lx.stdout:
            sys.stderr.write(p_lx.stderr.decode("utf-8", "replace"))
            print("FAIL building launch-x86 exit %s" % p_lx.returncode, flush=True)
            print("LEVEL2_COUNTS pass=0 fail=1 skip=%d" % skipped, flush=True)
            return 1
        (scratch / "launch-x86.1").write_bytes(p_lx.stdout)

        hsaco_src = (ROOT / "gpu/amd/gfx942/hsaco.om").read_text(encoding="utf-8")
        if host_target == "a64macos":
            hsaco_build = "target a64macos\n" + hsaco_src.replace(
                "lf = memfd labname 0 len labname 0",
                "lf = fopen labname 0 len labname 578 384\nz_u1 = unlink labname 0 len labname",
            ).replace(
                "ff = memfd fmtname 0 len fmtname 0",
                "ff = fopen fmtname 0 len fmtname 578 384\nz_u2 = unlink fmtname 0 len fmtname",
            )
        else:
            hsaco_build = "target x86linux\n" + hsaco_src
        p_hs = subprocess.run(
            [str(omc)],
            input=hsaco_build.encode("utf-8"),
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=180,
        )
        if p_hs.returncode != 0 or not p_hs.stdout:
            sys.stderr.write(p_hs.stderr.decode("utf-8", "replace"))
            print("FAIL building hsaco emitter exit %s" % p_hs.returncode, flush=True)
            print("LEVEL2_COUNTS pass=0 fail=1 skip=%d" % skipped, flush=True)
            return 1
        hsaco_bin = parent / "hsaco"
        hsaco_bin.write_bytes(p_hs.stdout)
        hsaco_bin.chmod(0o700)
        for kind, name, _digest in pinned:
            if kind != "obj":
                continue
            r = subprocess.run(
                [str(hsaco_bin), str(ROOT / "gpu/amd/gfx942" / (name + ".isa"))],
                cwd=str(scratch),
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                timeout=60,
            )
            if r.returncode != 0:
                sys.stderr.write(r.stderr.decode("utf-8", "replace"))
                print("FAIL emitting %s.hsaco exit %s" % (name, r.returncode), flush=True)
                print("LEVEL2_COUNTS pass=0 fail=1 skip=%d" % skipped, flush=True)
                return 1
            (scratch / (name + ".hsaco")).write_bytes(r.stdout)

    passed = 0
    failed = 0
    launch = scratch / "launch-x86.1"
    if compare("launcher", "launch-x86", card_launch, launch):
        passed += 1
    else:
        failed += 1
    kernels = [name for kind, name, _digest in pinned if kind == "obj" and name != "vadd"]
    for name in kernels:
        if compare("kernel", name, by_name[("obj", name)], scratch / (name + ".hsaco")):
            passed += 1
        else:
            failed += 1
    if compare("object", "vadd", BRIEF_VADD, scratch / "vadd.hsaco"):
        passed += 1
    else:
        failed += 1
    print(
        "LEVEL2_COUNTS pass=%d fail=%d skip=%d kernels=%d"
        % (passed, failed, skipped, len(kernels)),
        flush=True,
    )
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
