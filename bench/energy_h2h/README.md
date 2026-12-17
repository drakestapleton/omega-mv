# Spark GB10 Energy Head-to-Head Harness (`bench/energy_h2h/`)

**What this unlocks for you:** A self-contained, Pure Seeded OM-2 benchmark and reduction suite that measures **gross wall Joules per successfully completed answer** (plus incremental wall J, J/token, cold-start J, GPU board-level J, and grounding quality) with non-shrinking systematic quantization bounds, zero Python/C hot-path wrappers, and strict fail-closed negative controls.

See [PROTOCOL.md](PROTOCOL.md) for the pre-registered measurement rules, sensor accuracy audit, M2 preconditions, and the **M3 L1340 VFIO hold gate**.

## Components (Pure Seeded OM-2)

| File | Role |
| --- | --- |
| `PROTOCOL.md` | Pre-registered 4-arm protocol, sensor uncertainty model, M2 preconditions, M3 L1340 hold. |
| `energy_reduce.om` | Exact integer-millijoule trapezoidal integrator + systematic quantization intervals (`+/-5 W` centered, `+/-10 W` full-bin; doubled on incremental subtraction) + 8-case `--self-test`. |
| `energy_sense.om` | Read-only sensor cadence/quantization auditor and watchdog-safe idle-baseline extractor (`driver_contact=NONE`, `gb10_lock_held=0`). |
| `energy_bench.om` | Native TCP/HTTP/1.1 SSE client, grounding verifier (`prompt-ground-truth.json`), cache-OFF TTFT-collapse negative control, and 6-case `--self-test`. |
| `test_loopback.om` | Single-shot loopback HTTP/1.1 SSE mock server for CPU-only end-to-end verification of `energy_bench -> energy_reduce`. |

## CPU-Only Verification (Milestone 1 Gate)

```sh
OMC="$HOME/.local/bin/omc"
mkdir -p build/energy_h2h
for f in energy_reduce energy_sense energy_bench test_loopback; do
  "$OMC" < "bench/energy_h2h/$f.om" > "build/energy_h2h/$f"
  chmod +x "build/energy_h2h/$f"
done

omega-inspector scan --strict bench/energy_h2h/energy_reduce.om
omega-inspector scan --strict bench/energy_h2h/energy_sense.om
omega-inspector scan --strict bench/energy_h2h/energy_bench.om
omega-inspector scan --strict bench/energy_h2h/test_loopback.om

build/energy_h2h/energy_reduce --self-test
build/energy_h2h/energy_bench --self-test
build/energy_h2h/energy_sense --audit ~/yardsticks/sensors/$(date +%F).csv
```
