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
