<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Independent host controls

The normal regression suite is `sh gpu/spirv/llm-gate.sh`. The following additional control models only the fixed 15-instruction vadd sequence. Run it with the corresponding compiler after checking the emitted vadd bytes against Intel IGA. From an AArch64 Linux source checkout run

```sh
set -eu
mkdir -p build
cat gpu/intel/xe/encode.om >build/vadd-model.om
sed '/^fn main /,$d' gpu/intel/xe/launch.om >>build/vadd-model.om
cat tests/intel-uxl/vadd_model.om >>build/vadd-model.om
seed/out/omc <build/vadd-model.om >build/vadd-model
chmod 755 build/vadd-model
build/vadd-model
```

For x86-64, prepend the target directive to the assembled unit. The model decodes the lane immediates, three inline pointer slots, load destinations, arithmetic sources and destination, and store source. It uses the launcher's synthetic input and checked result layouts. A wrong operation and a fence-only packet must fail. This is a limited operand test. It does not emulate scheduling or GPU memory.

The raw EU fixtures in `gpu/intel/xe/tests/*.invalid` are negative test inputs. Never submit them. The SPIR-V fixtures in `gpu/spirv/tests/` are for lint or software-only checks. The three extra matrix cases change subgroup size, K and the range comparison respectively. `devices.raw` is synthetic. Both listed Intel devices have the same name to catch model-name selection.

## Xe query replies

Exercise the launcher's actual query parsers against synthetic Xe2 and Xe3 records. The assembly selects the declarations and pure functions so that the test also works on hosts without Linux ioctl support.

```sh
set -eu
mkdir -p build
{
echo om2
grep '^const SLOT ' gpu/intel/xe/encode.om
grep -E '^(const XE_CLASS_COMPUTE |global gqbuf |global gdev )' gpu/intel/xe/launch.om
sed -n '/^fn gq16 /,/^fn query_dev /{ /^fn query_dev /!p
}' gpu/intel/xe/launch.om
cat tests/intel-uxl/query_model.om
} >build/query.om
seed/out/omc <build/query.om >build/query
chmod 755 build/query
build/query
```

The control rejects an empty configuration, truncated records, unknown PCI ID, short VA width, invalid or oversized alignment, wrong memory class or index, a media GT, wrong IP generation, unreachable system memory and a compute engine on the wrong GT. Change `le a SLOT` to `le a 131072` in the assembled test to simulate the old overlapping-slot failure. The test must exit 2. These are synthetic inputs and no device is opened.
