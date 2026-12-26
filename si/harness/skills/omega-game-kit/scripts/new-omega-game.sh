#!/bin/sh
set -eu

# Pure-Omega Game & Graphics Kit Scaffolder (Standalone Pure-Omega scaffolder)
# Usage: sh new-omega-game.sh <game-slug> [output-dir]

GAME_NAME="${1:-omega-world}"
OUT_DIR="${2:-./$GAME_NAME}"

mkdir -p "$OUT_DIR/om" "$OUT_DIR/proofs" "$OUT_DIR/web" "$OUT_DIR/bin"

cat > "$OUT_DIR/om/physics_kernel.om" <<'EOF'
om2
note Pure Seeded OM-2 Collider-Rooted Physics Kernel (Q16.16 Fixed-Point)
note Exact swept CCD SolidBoundary stop + FluidVolume drag + WattCBF power guard.
note Standalone Pure-Omega, bit-exact across Apple Silicon, Linux AArch64, and Pi 5.

const FNV_OFF ulong 14695981039346656037
const FNV_PRM ulong 1099511628211
const Q16_ONE long 65536
const SOLID_WALL_X long 655360
const WATT_MAX_MW ulong 80000

global g_out uchar 256
global g_olen ulong 1
global g_tmp uchar 32

text t_hex "0123456789abcdef"
text t_pass "OMEGA_GAME_PHYSICS_PASS fnv64="
text t_tail " solid_stop_q16=655360 fluid_pass=1 watt_cbf_refuse=81\n"
text t_fail "OMEGA_GAME_PHYSICS_FAIL\n"

fn ob_reset to void
  put g_olen ulong 0 ulong 0
end

fn ob_ch c uchar to void
  p = get g_olen ulong 0
  if lt p ulong 250
    put g_out p c
    put g_olen ulong 0 (add p ulong 1)
  end
end

fn ob_str s view uchar * to void
  n = len s
  for i ulong n bound 128
    ob_ch (get s i)
  end
end

fn ob_hex64 v ulong to void
  for i ulong 16 bound 17
    sh = mul (sub ulong 15 i) ulong 4
    ob_ch (get t_hex (and (shr v sh) ulong 15))
  end
end

fn ob_flush to void
  k = write int 1 g_out ulong 0 (get g_olen ulong 0)
end

fn fnv_u64 h ulong v ulong to ulong
  x = xor h v
  ret mul x FNV_PRM
end

fn step_ccd_solid x_q16 long vx_q16 long dt_q16 long to long
  note Swept continuous collision against SOLID_WALL_X (no tunneling at any velocity)
  dx = div (mul vx_q16 dt_q16) Q16_ONE
  nx = add x_q16 dx
  if and (le x_q16 SOLID_WALL_X) (gt nx SOLID_WALL_X)
    ret SOLID_WALL_X
  end
  ret nx
end

fn step_fluid_drag vx_q16 long drag_q16 long to long
  note Exact Q16.16 fluid drag pass-through: v' = v - (v * drag) / 65536
  loss = div (mul vx_q16 drag_q16) Q16_ONE
  ret sub vx_q16 loss
end

fn check_watt_cbf power_mw ulong to ulong
  if gt power_mw WATT_MAX_MW
    ret ulong 81
  end
  ret ulong 0
end

fn main to int
  note 1. High-speed projectile (20 m/s) approaching solid wall at x=10.0m -> must clamp at 10.0m (655360)
  x1 = step_ccd_solid (mul long 9 Q16_ONE) (mul long 20 Q16_ONE) (div Q16_ONE long 4)
  if ne x1 SOLID_WALL_X
    ob_reset
    ob_str t_fail
    ob_flush
    ret int 1
  end

  note 2. Fluid volume (12.5% drag = 8192/65536) slows body cleanly without hard wall stop
  v1 = step_fluid_drag (mul long 8 Q16_ONE) long 8192
  if ne v1 (mul long 7 Q16_ONE)
    ob_reset
    ob_str t_fail
    ob_flush
    ret int 2
  end

  note 3. WattCBF negative control: 95,000 mW (> 80,000 mW ceiling) must refuse with status 81
  rc_ok = check_watt_cbf ulong 42000
  rc_bad = check_watt_cbf ulong 95000
  if or (ne rc_ok ulong 0) (ne rc_bad ulong 81)
    ob_reset
    ob_str t_fail
    ob_flush
    ret int 3
  end

  h = fnv_u64 FNV_OFF (bitcast ulong x1)
  h = fnv_u64 h (bitcast ulong v1)
  h = fnv_u64 h rc_bad
  ob_reset
  ob_str t_pass
  ob_hex64 h
  ob_str t_tail
  ob_flush
  ret int 0
end
EOF

cat > "$OUT_DIR/proofs/GameSafety.lean" <<'EOF'
-- Pure-Omega Game Physics Safety Theorem Template (Lean 4, 0 sorry, 0 native_decide)

def solidWallX : Int := 655360

def stepCcdSolid (x vx dt : Int) : Int :=
  let nx := x + (vx * dt) / 65536
  if x ≤ solidWallX ∧ nx > solidWallX then solidWallX else nx

theorem solid_ccd_never_tunnels (x vx dt : Int) (hx : x ≤ solidWallX) :
    stepCcdSolid x vx dt ≤ solidWallX := by
  unfold stepCcdSolid
  split_ifs with h
  · exact le_refl _
  · omega

-- Broken-model negative control: removing the CCD clamp permits tunneling past solidWallX
def brokenStepNoCcd (x vx dt : Int) : Int :=
  x + (vx * dt) / 65536

theorem neg_ctrl_broken_step_tunnels :
    ∃ x vx dt : Int, x ≤ solidWallX ∧ brokenStepNoCcd x vx dt > solidWallX := by
  refine ⟨9 * 65536, 20 * 65536, 16384, ?_, ?_⟩ <;> decide
EOF

cat > "$OUT_DIR/web/index.html" <<EOF
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${GAME_NAME}: Built with Omega Game Kit</title>
  <style>
    html, body { margin: 0; height: 100%; background: #0b0e14; color: #eef2f8; font-family: system-ui, sans-serif; overflow: hidden; }
    canvas { width: 100vw; height: 100vh; display: block; cursor: grab; }
    canvas:active { cursor: grabbing; }
    .hud { position: fixed; top: 12px; left: 12px; background: rgba(11,14,20,0.82); border: 1px solid #25324a; border-radius: 10px; padding: 8px 12px; font-family: ui-monospace, monospace; font-size: 12px; }
  </style>
</head>
<body>
  <canvas id="c"></canvas>
  <div class="hud" id="hud">${GAME_NAME} · Powered by Omega Helix · WASD Move · Drag Orbit</div>
  <script type="module" src="./game.mjs"></script>
</body>
</html>
EOF

cat > "$OUT_DIR/web/game.mjs" <<'EOF'
// Minimal Zero-Dependency WebGL2 Starter Stage for Omega Game Kit
// Uses right-handed screen-space WASD: F = (sin az, cos az), R = F x Up = (-cos az, sin az).
const canvas = document.getElementById("c");
const hud = document.getElementById("hud");
const gl = canvas.getContext("webgl2", { antialias: true });
const keys = new Set();
let yaw = 0.6, pitch = 0.35, dist = 12, dragging = false, lx = 0, ly = 0;
let px = 0, pz = 0;

addEventListener("keydown", (e) => keys.add(e.code));
addEventListener("keyup", (e) => keys.delete(e.code));
canvas.addEventListener("pointerdown", (e) => { dragging = true; lx = e.clientX; ly = e.clientY; });
canvas.addEventListener("pointermove", (e) => {
  if (!dragging) return;
  yaw -= (e.clientX - lx) * 0.006;
  pitch = Math.max(0.1, Math.min(1.3, pitch + (e.clientY - ly) * 0.005));
  lx = e.clientX; ly = e.clientY;
});
addEventListener("pointerup", () => { dragging = false; });

function tick(t) {
  const w = canvas.clientWidth * devicePixelRatio, h = canvas.clientHeight * devicePixelRatio;
  if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
  const ex = px + Math.sin(yaw) * Math.cos(pitch) * dist;
  const ez = pz + Math.cos(yaw) * Math.cos(pitch) * dist;
  const lookAz = Math.atan2(px - ex, pz - ez);
  const fx = Math.sin(lookAz), fz = Math.cos(lookAz);
  const rx = -Math.cos(lookAz), rz = Math.sin(lookAz);
  const fwd = (keys.has("KeyW") || keys.has("ArrowUp") ? 1 : 0) - (keys.has("KeyS") || keys.has("ArrowDown") ? 1 : 0);
  const str = (keys.has("KeyD") || keys.has("ArrowRight") ? 1 : 0) - (keys.has("KeyA") || keys.has("ArrowLeft") ? 1 : 0);
  px = Math.min(10, Math.max(-10, px + (fx * fwd + rx * str) * 0.12));
  pz = Math.min(10, Math.max(-10, pz + (fz * fwd + rz * str) * 0.12));
  if (gl) {
    gl.viewport(0, 0, canvas.width, canvas.height);
    gl.clearColor(0.08 + 0.03 * Math.sin(t * 0.001), 0.14, 0.22, 1.0);
    gl.clear(gl.COLOR_BUFFER_BIT);
  }
  hud.textContent = `Omega Game Kit · pos=(${px.toFixed(1)}, ${pz.toFixed(1)}) · Solid Wall x<=10.0m · WASD/Drag`;
  requestAnimationFrame(tick);
}
requestAnimationFrame(tick);
EOF

cat > "$OUT_DIR/build.sh" <<'EOF'
#!/bin/sh
set -eu
OMC_BIN="${OMC:-$HOME/.local/bin/omc}"
if [ ! -x "$OMC_BIN" ]; then
  echo "error: omc not found (set OMC=/path/to/omc)" >&2
  exit 1
fi
OS="$(uname -s)"
if [ "$OS" = "Darwin" ]; then
  { printf 'target a64macos\n'; cat om/physics_kernel.om; } > /tmp/om_game_mac.om
  "$OMC_BIN" < /tmp/om_game_mac.om > bin/physics-kernel-macos
  rm -f /tmp/om_game_mac.om
  chmod +x bin/physics-kernel-macos
  codesign --force --sign - bin/physics-kernel-macos >/dev/null 2>&1 || true
  ./bin/physics-kernel-macos
fi
"$OMC_BIN" < om/physics_kernel.om > bin/physics-kernel-linux-aarch64
chmod +x bin/physics-kernel-linux-aarch64
echo "BUILT_LINUX_ELF bin/physics-kernel-linux-aarch64 ($(wc -c < bin/physics-kernel-linux-aarch64 | tr -d ' ') bytes)"
EOF
chmod +x "$OUT_DIR/build.sh"
echo "SCAFFOLDED_OMEGA_GAME $OUT_DIR"
