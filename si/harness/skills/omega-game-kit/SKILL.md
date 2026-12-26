---
name: omega-game-kit
description: "Build seeded Omega games with fixed-point physics, Evidentia checks, WattCBF, replay and WebGPU or WebGL2 rendering."
---

# Omega Game & Graphics Kit (`omega-game-kit`)

Use this skill whenever a developer or AI agent wants to build a 3D game, interactive world, physics sandbox, or graphics engine in **Pure Seeded Omega (`OM-2`)**: standalone, portable, and with **mathematical/physical rigor that conventional floating-point engines cannot match**.

## 1. Why Omega Beats Conventional Game Engines
Conventional engines (Unreal, Unity, Godot, PhysX, Havok) run unverified `f32` approximations that drift across CPUs, tunnel through walls, desync multiplayer, and burn unbounded watts. Every game built with `omega-game-kit` is rooted directly in **Omega's physics, mathematics, and collider stack**:

| Layer | Conventional Engine | Omega Game Kit (`OM-2`) | Canonical Source |
| --- | --- | --- | --- |
| **Collision & Rigid Bodies** | `f32` discrete checks (tunneling, NaNs, CPU drift) | **Exact `Q32.32` / `Q16.16` swept CCD + disjoint XPBD islands**, bit-exact across macOS ARM64, DGX Spark, Pi 5, and Wasm | `omega-verdant/om/world/verdant_world.om` |
| **Formal Safety & Units** | None (runtime crashes / energy explosions) | **Native Omega symbolic check, supported Evidentia OMEV02 proof and broken-model controls** enforcing `WattCBF > @err > @deadline` | `omega-verdant/docs/proofs/VerdantWorldSafety.lean`, `omega-mv/seed/helix/proofs/PhysicsDispatch.lean` |
| **Netcode & Time-Travel** | Fragile float state snapshots | **`OMEGA-MEMO` counterfactual forking (`98%` hit)** + **`STCH2` 4-of-8 Cauchy RS + `OMTN01`** keyed auth & replay guard | `omega-verdant/om/cartridge/verdant_cartridge.om`, `om/mesh/verdant_mesh.om` |
| **Graphics & Shaders** | Multi-GB C++ engine runtime | **WebGPU / WebGL2 HD + Pure-OM `16x16` tile PBR + Pure-OM Wasm `v128` SIMD (`416 B`)**, material-class encoded PBR (`0/1/2/3`) | `omega-verdant/om/uhd/verdant_uhd_pbr.om`, `om/wasm/irwasm_v128.om` |
| **World NPCs & Droids** | Serial `k=1` cloud LLM API calls | **4-worker parallel `OLLMCK03` Looped-Core + `MTP-4` (`K >= 4`)** local Omegese droids (zero `k=1`, zero TinyStories) | `omega-verdant/om/llm/verdant_llm_worker.om`, `om/studio_backend/` |

## 2. Project setup

Start from the seeded physics kernel and web assets. Skip the legacy scaffold that generates `GameSafety.lean`. Keep physics checks and the browser build separate. Record the exact fixed-point model and verify it with Evidentia.

## 3. Mandatory Physics-First Workflow (Collider-Rooted)
Never invent ad-hoc `f32` gameplay physics in JavaScript or C. Always build physics through the 4-stage Omega math/collider loop:

1. Use [omega-native-math](../omega-native-math/SKILL.md) to check equations of motion, collision TOI (time of impact), symplectic energy drift bounds, orbital/buoyancy constants, and unit dimensions (`kg`, `m`, `s`, `N`, `J`, `W`).
2. Verify the discrete fixed-point invariant with Evidentia OMEV02. Run a broken-model control that disables the guard and demonstrate the safety violation.
3. **Implement in Pure Seeded `OM-2` (`writing-omega` / `omega-encoding`):**
   - Use signed `long` `Q16.16` (`65536 = 1.0 m`) or `Q32.32` (`4294967296 = 1.0 m`) fixed-point arithmetic: never `f32` for authoritative simulation state.
   - Always use `div ... long 65536` (OM-2 has no `ashr`) and `bitcast ulong` before masking signed `long` bits (never `ulong <negative>`, which triggers Trap 5).
   - Separate `SolidBoundary` (exact TOI stop) from `FluidVolume` (smooth drag/buoyancy pass-through).
   - Enforce `WattCBF` (`<= 80,000 mW` GB10 / `<= 10,000 mW` edge -> refusal `81`).
4. **Verify Cross-Platform Bit-Exact Parity:** Run the `.om` physics self-test on MacBook ARM64 and Linux AArch64 (`spark` / `hub` Pi 5) and assert identical FNV-64 state hashes. If the physics invention is novel, trigger `omega-principia-collider`.

## 4. Graphics, Camera, Animation & Shader Invariants (Hard-Won Rules)
Apply these exact conventions so every 3D scene looks sharp and controls cleanly on the first frame:

1. **Right-Handed Screen-Space WASD / Arrow Strafe (`R = F × Up`):**
   - Given camera `lookAz = atan2(target.x - eye.x, target.z - eye.z)`:
     - Forward: `fx = Math.sin(lookAz)`, `fz = Math.cos(lookAz)`
     - **Screen-Right (`D` / `ArrowRight`)**: `rx = -Math.cos(lookAz)`, `rz = Math.sin(lookAz)` *(never `+cos, -sin`, which flips A/D backwards!)*
2. **WebGPU Anisotropic Sampler Rule (Prevents Pitch-Black Chrome Canvas):**
   - Whenever creating a `GPUSampler` with `maxAnisotropy > 1`, you **MUST** set `mipmapFilter: "linear"` alongside `magFilter: "linear"` and `minFilter: "linear"`. Omitting `mipmapFilter` fails `CreateSampler` per W3C WebGPU spec and silently drops every frame.
3. **PBR Material-Class Encoding (`floor(a_col.r)`):**
   - `0.00..0.99` (`matMatte`): stone, terrain, cloth, skin (procedural micro-grain normal detail)
   - `1.00..1.99` (`matWater`): reflective water with **distance-faded** wave normal perturbation (`1.0 - smoothstep(18.0, 85.0, d)` to prevent horizon moire)
   - `2.00..2.99` (`matMetal`): brushed brass, copper, steel (`metallic=0.72, roughness=0.28`)
   - `3.00..3.99` (`matEmissive`): self-lit crystals, beacons, neon, visors (`+0.85..0.92` radiance boost)
4. **Smooth Procedural Architecture & Rigging:**
   - Sweep curved arches and ribbed domes with **tangent-aligned cross-sections** (never un-tilted horizontal boxes).
   - Extend oceans/ground planes to `>= 240×240` so edges vanish seamlessly into fog.
   - Use **2-bone analytic Foot-IK** (`hip -> knee -> ankle`) + zero-allocation unrolled 4-bone LBS skinning + true Hermite `CUBICSPLINE` tangent evaluation for glTF 2.0 `.glb` rigs.
5. **Parallel LLM Loops & Pure-Omega Studio Servers:**
   - Serve games via `omega-verdant/om/studio_backend/omega-studio-backend-*` (pure-OM multi-process HTTP/1.1 + streaming static + `/api/omega/*` + `/api/omega/wasm/v128`).
   - Route NPC dialogue and world directors through parallel `OLLMCK03` (`n_tok >= 4`) + `MTP-4` (`K >= 4`).

## 5. Verification Checklist Before Shipping Any Omega Game
- [ ] Pure-OM physics kernel compiles cleanly under locked `omc` (`target a64macos` + static Linux AArch64 ELF) and passes deterministic FNV-64 self-test + negative controls (`WattCBF`, tamper, replay).
- [ ] `omega-inspector` static hazard scan passes (`blocked=0`).
- [ ] `node --check` passes on all browser `.mjs` modules with zero external CDN/tracker fetches.
- [ ] Headless Chrome (`--headless=new --enable-unsafe-webgpu`) renders live frames with `0` WebGPU/WebGL validation errors and non-zero animation deltas.
- [ ] Screen-space `mat4LookAt` direction test verifies `W/S/A/D` match screen forward/back/left/right across camera yaw angles.
