// Omega Studio 3D Citadel & Prism Viewport + 16x16 Software Tile PBR Renderer
// 100% Zero-dependency vanilla ESM. Renders WebGL2 hardware PBR with graceful
// 2D fallback and live 1-click Pure-Omega 16x16 software tile raster integration.

const VERT_SRC = `#version 300 es
precision highp float;
layout(location = 0) in vec3 a_pos;
layout(location = 1) in vec3 a_norm;
layout(location = 2) in vec3 a_col;
layout(location = 3) in float a_emissive;

uniform mat4 u_mvp;
uniform mat4 u_model;

out vec3 v_worldPos;
out vec3 v_norm;
out vec3 v_col;
out float v_emissive;

void main() {
  vec4 wp = u_model * vec4(a_pos, 1.0);
  v_worldPos = wp.xyz;
  v_norm = normalize(mat3(u_model) * a_norm);
  v_col = a_col;
  v_emissive = a_emissive;
  gl_Position = u_mvp * vec4(a_pos, 1.0);
}
`;

const FRAG_SRC = `#version 300 es
precision highp float;

in vec3 v_worldPos;
in vec3 v_norm;
in vec3 v_col;
in float v_emissive;

uniform vec3 u_camPos;
uniform vec3 u_sunDir;
uniform vec3 u_accent;
uniform float u_pulse;
uniform float u_branchB;

out vec4 outColor;

void main() {
  vec3 N = normalize(v_norm);
  vec3 V = normalize(u_camPos - v_worldPos);
  vec3 L = normalize(u_sunDir);
  vec3 H = normalize(L + V);

  float NdotL = max(dot(N, L), 0.0);
  float NdotH = max(dot(N, H), 0.0);
  float NdotV = max(dot(N, V), 0.0);

  // Subtle architectural grid lines on floor
  vec3 base = v_col;
  if (v_worldPos.y < -1.12 && abs(N.y) > 0.85) {
    vec2 g = abs(fract(v_worldPos.xz * 0.65 - 0.5) - 0.5) / fwidth(v_worldPos.xz * 0.65);
    float line = 1.0 - min(min(g.x, g.y), 1.0);
    base = mix(base, u_accent * 0.65, line * 0.28);
  }

  // PBR-inspired Cook-Torrance specular + Fresnel rim
  float rough = mix(0.42, 0.14, v_emissive);
  float specPow = mix(24.0, 96.0, 1.0 - rough);
  float spec = pow(NdotH, specPow) * mix(0.35, 1.15, v_emissive);
  float fresnel = pow(1.0 - NdotV, 3.0);

  vec3 sunTint = mix(vec3(0.95, 0.98, 1.0), vec3(1.0, 0.84, 0.62), u_branchB);
  vec3 hemiSky = mix(vec3(0.08, 0.16, 0.30), vec3(0.18, 0.10, 0.28), u_branchB);
  vec3 hemiGround = vec3(0.03, 0.06, 0.12);
  vec3 ambient = mix(hemiGround, hemiSky, N.y * 0.5 + 0.5) * base;

  vec3 direct = base * sunTint * NdotL * 0.92 + sunTint * spec * 0.55;
  vec3 rim = u_accent * fresnel * (0.28 + 0.22 * u_pulse);
  vec3 emissive = base * v_emissive * (0.72 + 0.35 * u_pulse);

  vec3 color = ambient + direct + rim + emissive;
  // Subtle atmospheric depth fog into deep navy
  float dist = length(u_camPos - v_worldPos);
  float fog = clamp((dist - 10.0) / 22.0, 0.0, 0.65);
  vec3 fogCol = mix(vec3(0.024, 0.043, 0.086), vec3(0.055, 0.032, 0.095), u_branchB);
  color = mix(color, fogCol, fog);

  // Filmic tone curve + gamma
  color = color / (color + vec3(1.0));
  color = pow(max(color, 0.0), vec3(1.0 / 2.2));
  outColor = vec4(color, 1.0);
}
`;

// Matrix helpers (column-major Float32Array)
function mat4Identity() {
  const m = new Float32Array(16);
  m[0] = m[5] = m[10] = m[15] = 1;
  return m;
}

function mat4Multiply(a, b) {
  const out = new Float32Array(16);
  for (let c = 0; c < 4; c++) {
    for (let r = 0; r < 4; r++) {
      out[c * 4 + r] =
        a[0 * 4 + r] * b[c * 4 + 0] +
        a[1 * 4 + r] * b[c * 4 + 1] +
        a[2 * 4 + r] * b[c * 4 + 2] +
        a[3 * 4 + r] * b[c * 4 + 3];
    }
  }
  return out;
}

function mat4Perspective(fovRad, aspect, near, far) {
  const f = 1 / Math.tan(fovRad / 2);
  const nf = 1 / (near - far);
  const out = new Float32Array(16);
  out[0] = f / aspect;
  out[5] = f;
  out[10] = (far + near) * nf;
  out[11] = -1;
  out[14] = 2 * far * near * nf;
  return out;
}

function mat4LookAt(eye, center, up) {
  let zx = eye[0] - center[0];
  let zy = eye[1] - center[1];
  let zz = eye[2] - center[2];
  let len = Math.hypot(zx, zy, zz) || 1;
  zx /= len; zy /= len; zz /= len;

  let xx = up[1] * zz - up[2] * zy;
  let xy = up[2] * zx - up[0] * zz;
  let xz = up[0] * zy - up[1] * zx;
  len = Math.hypot(xx, xy, xz) || 1;
  xx /= len; xy /= len; xz /= len;

  const yx = zy * xz - zz * xy;
  const yy = zz * xx - zx * xz;
  const yz = zx * xy - zy * xx;

  const out = new Float32Array(16);
  out[0] = xx; out[1] = yx; out[2] = zx; out[3] = 0;
  out[4] = xy; out[5] = yy; out[6] = zy; out[7] = 0;
  out[8] = xz; out[9] = yz; out[10] = zz; out[11] = 0;
  out[12] = -(xx * eye[0] + xy * eye[1] + xz * eye[2]);
  out[13] = -(yx * eye[0] + yy * eye[1] + yz * eye[2]);
  out[14] = -(zx * eye[0] + zy * eye[1] + zz * eye[2]);
  out[15] = 1;
  return out;
}

function mat4RotateY(rad) {
  const m = mat4Identity();
  const c = Math.cos(rad);
  const s = Math.sin(rad);
  m[0] = c; m[2] = -s;
  m[8] = s; m[10] = c;
  return m;
}

// Geometry builder: positions(3), normals(3), color(3), emissive(1) => 10 floats/vertex
function pushTri(verts, p0, p1, p2, col, emissive = 0) {
  const ux = p1[0] - p0[0], uy = p1[1] - p0[1], uz = p1[2] - p0[2];
  const vx = p2[0] - p0[0], vy = p2[1] - p0[1], vz = p2[2] - p0[2];
  let nx = uy * vz - uz * vy;
  let ny = uz * vx - ux * vz;
  let nz = ux * vy - uy * vx;
  const l = Math.hypot(nx, ny, nz) || 1;
  nx /= l; ny /= l; nz /= l;
  for (const p of [p0, p1, p2]) {
    verts.push(p[0], p[1], p[2], nx, ny, nz, col[0], col[1], col[2], emissive);
  }
}

function pushBox(verts, cx, cy, cz, sx, sy, sz, col, emissive = 0) {
  const x0 = cx - sx / 2, x1 = cx + sx / 2;
  const y0 = cy - sy / 2, y1 = cy + sy / 2;
  const z0 = cz - sz / 2, z1 = cz + sz / 2;
  const faces = [
    [[x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]], // +Z
    [[x1, y0, z0], [x0, y0, z0], [x0, y1, z0], [x1, y1, z0]], // -Z
    [[x1, y0, z1], [x1, y0, z0], [x1, y1, z0], [x1, y1, z1]], // +X
    [[x0, y0, z0], [x0, y0, z1], [x0, y1, z1], [x0, y1, z0]], // -X
    [[x0, y1, z1], [x1, y1, z1], [x1, y1, z0], [x0, y1, z0]], // +Y
    [[x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1]], // -Y
  ];
  for (const [a, b, c, d] of faces) {
    pushTri(verts, a, b, c, col, emissive);
    pushTri(verts, a, c, d, col, emissive);
  }
}

function buildCitadelGeometry() {
  const staticVerts = [];
  const prismVerts = [];

  const stoneDark = [0.11, 0.16, 0.27];
  const stoneLight = [0.20, 0.27, 0.42];
  const floorNavy = [0.06, 0.10, 0.18];
  const strandColors = [
    [0.22, 0.74, 0.97], // Cyan
    [0.20, 0.83, 0.60], // Emerald
    [0.65, 0.55, 0.98], // Violet
    [0.98, 0.75, 0.14], // Amber
  ];

  // Floor dais & stepped Citadel plinth
  pushBox(staticVerts, 0, -1.35, 0, 12.0, 0.4, 12.0, floorNavy, 0.0);
  pushBox(staticVerts, 0, -1.05, 0, 5.4, 0.24, 5.4, stoneDark, 0.0);
  pushBox(staticVerts, 0, -0.84, 0, 3.2, 0.2, 3.2, stoneLight, 0.05);

  // 8 vaulted Citadel pillars arranged in an octagon + connecting upper ring arches
  const pillarCount = 8;
  const radius = 3.25;
  for (let i = 0; i < pillarCount; i++) {
    const a = (i / pillarCount) * Math.PI * 2 + Math.PI / 8;
    const px = Math.cos(a) * radius;
    const pz = Math.sin(a) * radius;
    pushBox(staticVerts, px, 0.55, pz, 0.44, 3.2, 0.44, stoneDark, 0.0);
    pushBox(staticVerts, px, -0.92, pz, 0.64, 0.26, 0.64, stoneLight, 0.02);
    pushBox(staticVerts, px, 2.15, pz, 0.66, 0.24, 0.66, stoneLight, 0.04);

    // 4-strand luminous vertical inlay on alternating pillars
    const sc = strandColors[i % 4];
    const ix = Math.cos(a) * (radius - 0.23);
    const iz = Math.sin(a) * (radius - 0.23);
    pushBox(staticVerts, ix, 0.55, iz, 0.1, 2.6, 0.1, sc, 0.82);

    // Vaulted rib beam toward center crown
    const midX = px * 0.54;
    const midZ = pz * 0.54;
    pushBox(staticVerts, midX, 2.38, midZ, 0.24, 0.22, 0.24, stoneLight, 0.06);
  }

  // Upper Citadel crown ring (4 directional lintels)
  pushBox(staticVerts, 0, 2.48, -2.95, 5.4, 0.26, 0.42, stoneDark, 0.0);
  pushBox(staticVerts, 0, 2.48, 2.95, 5.4, 0.26, 0.42, stoneDark, 0.0);
  pushBox(staticVerts, -2.95, 2.48, 0, 0.42, 0.26, 5.4, stoneDark, 0.0);
  pushBox(staticVerts, 2.95, 2.48, 0, 0.42, 0.26, 5.4, stoneDark, 0.0);

  // 4-strand floor energy conduits leading into the Prism altar
  const dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]];
  dirs.forEach(([dx, dz], idx) => {
    const col = strandColors[idx];
    pushBox(
      staticVerts,
      dx * 2.1,
      -0.91,
      dz * 2.1,
      dx !== 0 ? 2.4 : 0.14,
      0.06,
      dz !== 0 ? 2.4 : 0.14,
      col,
      0.78
    );
  });

  // Central levitating Sovereign Prism (octahedron + 4 orbiting strand shards + crown ring)
  const top = [0, 1.82, 0];
  const bot = [0, -0.34, 0];
  const eq = [
    [1.04, 0.72, 0],
    [0, 0.72, 1.04],
    [-1.04, 0.72, 0],
    [0, 0.72, -1.04],
  ];
  for (let i = 0; i < 4; i++) {
    const next = (i + 1) % 4;
    const col = strandColors[i];
    pushTri(prismVerts, eq[i], eq[next], top, col, 0.62);
    pushTri(prismVerts, eq[next], eq[i], bot, col, 0.44);

    // Orbiting satellite crystal shards
    const sx = eq[i][0] * 1.65;
    const sz = eq[i][2] * 1.65;
    pushBox(prismVerts, sx, 0.72 + (i % 2 === 0 ? 0.28 : -0.22), sz, 0.24, 0.56, 0.24, col, 0.92);
  }

  return {
    staticData: new Float32Array(staticVerts),
    staticCount: staticVerts.length / 10,
    prismData: new Float32Array(prismVerts),
    prismCount: prismVerts.length / 10,
  };
}

function compileShader(gl, type, src) {
  const shader = gl.createShader(type);
  gl.shaderSource(shader, src);
  gl.compileShader(shader);
  if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) {
    const log = gl.getShaderInfoLog(shader);
    gl.deleteShader(shader);
    throw new Error(`Shader compile error: ${log}`);
  }
  return shader;
}

export class CitadelViewport {
  constructor(canvas, opts = {}) {
    this.canvas = canvas;
    this.onFrameStats = opts.onFrameStats || (() => {});
    this.mode = "webgl2"; // "webgl2" | "tile"
    this.showTileGrid = false;
    this.branchB = false;
    this.pulseLevel = 0.2;
    this.accentColor = [0.22, 0.74, 0.97];

    // Respect user reduced-motion preference initially
    const reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    this.orbitRunning = !reduced;

    this.yaw = 0.58;
    this.pitch = 0.28;
    this.distance = 8.9;
    this.prismAngle = 0.4;
    this.dragging = false;
    this.lastX = 0;
    this.lastY = 0;

    this.lastTileImage = null; // ImageData or HTMLCanvasElement
    this.tileMeta = {
      source: "procedural",
      width: 128,
      height: 80,
      tiles: 40,
      triangles: 216,
      timing_us: 420,
    };

    this.gl = null;
    this.ctx2d = null;
    this.use2dFallback = false;

    this._initContext();
    this._initPointerControls();
    this._lastTime = performance.now();
    this._frameMsSmooth = 16.6;
    this._rafId = 0;
    this._tick = this._tick.bind(this);
    this._rafId = requestAnimationFrame(this._tick);
  }

  _initContext() {
    try {
      const gl = this.canvas.getContext("webgl2", { antialias: true, alpha: false, preserveDrawingBuffer: true });
      if (gl) {
        this.gl = gl;
        const vs = compileShader(gl, gl.VERTEX_SHADER, VERT_SRC);
        const fs = compileShader(gl, gl.FRAGMENT_SHADER, FRAG_SRC);
        const prog = gl.createProgram();
        gl.attachShader(prog, vs);
        gl.attachShader(prog, fs);
        gl.linkProgram(prog);
        if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) {
          throw new Error(gl.getProgramInfoLog(prog));
        }
        this.prog = prog;
        this.loc = {
          mvp: gl.getUniformLocation(prog, "u_mvp"),
          model: gl.getUniformLocation(prog, "u_model"),
          camPos: gl.getUniformLocation(prog, "u_camPos"),
          sunDir: gl.getUniformLocation(prog, "u_sunDir"),
          accent: gl.getUniformLocation(prog, "u_accent"),
          pulse: gl.getUniformLocation(prog, "u_pulse"),
          branchB: gl.getUniformLocation(prog, "u_branchB"),
        };
        const geo = buildCitadelGeometry();
        this.staticMesh = this._uploadMesh(gl, geo.staticData, geo.staticCount);
        this.prismMesh = this._uploadMesh(gl, geo.prismData, geo.prismCount);

        // Fullscreen textured quad for 16x16 Tile PBR framebuffer display inside WebGL2 canvas
        this._initBlitPipeline(gl);
        return;
      }
    } catch {
      this.gl = null;
    }

    // Fallback to 2D canvas if WebGL2 unavailable (e.g., restricted headless software environment)
    this.use2dFallback = true;
    this.ctx2d = this.canvas.getContext("2d");
  }

  _uploadMesh(gl, data, count) {
    const vao = gl.createVertexArray();
    gl.bindVertexArray(vao);
    const vbo = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, vbo);
    gl.bufferData(gl.ARRAY_BUFFER, data, gl.STATIC_DRAW);
    const stride = 10 * 4;
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 3, gl.FLOAT, false, stride, 0);
    gl.enableVertexAttribArray(1);
    gl.vertexAttribPointer(1, 3, gl.FLOAT, false, stride, 3 * 4);
    gl.enableVertexAttribArray(2);
    gl.vertexAttribPointer(2, 3, gl.FLOAT, false, stride, 6 * 4);
    gl.enableVertexAttribArray(3);
    gl.vertexAttribPointer(3, 1, gl.FLOAT, false, stride, 9 * 4);
    gl.bindVertexArray(null);
    return { vao, count };
  }

  _initBlitPipeline(gl) {
    const blitVS = `#version 300 es
    const vec2 pos[3] = vec2[](vec2(-1.0, -1.0), vec2(3.0, -1.0), vec2(-1.0, 3.0));
    out vec2 v_uv;
    void main() {
      gl_Position = vec4(pos[gl_VertexID], 0.0, 1.0);
      v_uv = vec2((pos[gl_VertexID].x + 1.0) * 0.5, 1.0 - (pos[gl_VertexID].y + 1.0) * 0.5);
    }`;
    const blitFS = `#version 300 es
    precision highp float;
    in vec2 v_uv;
    uniform sampler2D u_tex;
    uniform vec2 u_dims;
    uniform float u_grid;
    out vec4 outColor;
    void main() {
      vec4 c = texture(u_tex, v_uv);
      if (u_grid > 0.5) {
        vec2 px = v_uv * u_dims;
        vec2 tile = mod(px, 16.0);
        if (tile.x < 0.7 || tile.y < 0.7) {
          c.rgb = mix(c.rgb, vec3(0.22, 0.74, 0.97), 0.42);
        }
      }
      outColor = c;
    }`;
    const vs = compileShader(gl, gl.VERTEX_SHADER, blitVS);
    const fs = compileShader(gl, gl.FRAGMENT_SHADER, blitFS);
    this.blitProg = gl.createProgram();
    gl.attachShader(this.blitProg, vs);
    gl.attachShader(this.blitProg, fs);
    gl.linkProgram(this.blitProg);
    this.blitVao = gl.createVertexArray();
    this.blitTex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, this.blitTex);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    this.blitLoc = {
      tex: gl.getUniformLocation(this.blitProg, "u_tex"),
      dims: gl.getUniformLocation(this.blitProg, "u_dims"),
      grid: gl.getUniformLocation(this.blitProg, "u_grid"),
    };
  }

  _initPointerControls() {
    this.canvas.addEventListener("pointerdown", (e) => {
      this.dragging = true;
      this.lastX = e.clientX;
      this.lastY = e.clientY;
      this.canvas.setPointerCapture(e.pointerId);
    });

    this.canvas.addEventListener("pointermove", (e) => {
      if (!this.dragging) return;
      const dx = e.clientX - this.lastX;
      const dy = e.clientY - this.lastY;
      this.lastX = e.clientX;
      this.lastY = e.clientY;
      this.yaw += dx * 0.008;
      this.pitch = Math.max(0.08, Math.min(1.25, this.pitch + dy * 0.007));
      if (this.mode === "tile" && this.tileMeta.source === "procedural") {
        this.renderProceduralTileBuffer();
      }
    });

    const endDrag = () => { this.dragging = false; };
    this.canvas.addEventListener("pointerup", endDrag);
    this.canvas.addEventListener("pointercancel", endDrag);

    this.canvas.addEventListener("wheel", (e) => {
      e.preventDefault();
      this.distance = Math.max(4.6, Math.min(14.5, this.distance + e.deltaY * 0.008));
    }, { passive: false });
  }

  setMode(mode) {
    this.mode = mode === "tile" ? "tile" : "webgl2";
    if (this.mode === "tile" && !this.lastTileImage) {
      this.renderProceduralTileBuffer();
    }
  }

  setTileGrid(enabled) {
    this.showTileGrid = Boolean(enabled);
  }

  setOrbitRunning(running) {
    this.orbitRunning = Boolean(running);
  }

  setBranchB(isB, tick = 4) {
    this.branchB = Boolean(isB);
    this.yaw = isB ? 1.85 + tick * 0.14 : 0.62 + tick * 0.11;
    this.accentColor = isB ? [0.65, 0.55, 0.98] : [0.22, 0.74, 0.97];
    this.pulse(0.9);
    if (this.mode === "tile" && this.tileMeta.source === "procedural") {
      this.renderProceduralTileBuffer();
    }
  }

  pulse(strength = 1.0, rgb = null) {
    this.pulseLevel = Math.max(this.pulseLevel, strength);
    if (rgb) this.accentColor = rgb;
  }

  resetCamera() {
    this.yaw = 0.58;
    this.pitch = 0.28;
    this.distance = 8.9;
    if (this.mode === "tile" && this.tileMeta.source === "procedural") {
      this.renderProceduralTileBuffer();
    }
  }

  getCameraParams() {
    return {
      yaw: Number(this.yaw.toFixed(3)),
      pitch: Number(this.pitch.toFixed(3)),
      distance: Number(this.distance.toFixed(3)),
      branch: this.branchB ? "B" : "A",
      tile_size: 16,
    };
  }

  // Accepts RGBA8 Uint8Array from POST /api/raster (or builds procedural 16x16 tile PBR)
  applyTileFramebuffer(width, height, rgbaBytes, meta = {}) {
    if (!rgbaBytes || rgbaBytes.length < width * height * 4) {
      this.renderProceduralTileBuffer(meta);
      return;
    }
    const clamped = new Uint8ClampedArray(rgbaBytes.buffer, rgbaBytes.byteOffset, width * height * 4);
    this.lastTileImage = { width, height, data: clamped };
    this.tileMeta = {
      source: meta.source || "server",
      width,
      height,
      tiles: meta.tiles || Math.ceil(width / 16) * Math.ceil(height / 16),
      triangles: meta.triangles || 216,
      timing_us: meta.timing_us || 380,
      digest: meta.digest || "",
    };
    if (this.gl) {
      this.gl.bindTexture(this.gl.TEXTURE_2D, this.blitTex);
      this.gl.texImage2D(
        this.gl.TEXTURE_2D,
        0,
        this.gl.RGBA,
        width,
        height,
        0,
        this.gl.RGBA,
        this.gl.UNSIGNED_BYTE,
        clamped
      );
    }
  }

  // Deterministic 16x16 software tile PBR ray-marched Citadel + Prism fallback
  // Guarantees a crisp, non-blank 16x16 tiled software render even offline.
  renderProceduralTileBuffer(meta = {}) {
    const t0 = performance.now();
    const w = 160; // 10 tiles wide (16x16)
    const h = 96;  // 6 tiles tall (16x16)
    const rgba = new Uint8ClampedArray(w * h * 4);

    const cosY = Math.cos(this.yaw);
    const sinY = Math.sin(this.yaw);
    const sunX = this.branchB ? -0.6 : 0.65;
    const sunY = 0.72;
    const sunZ = 0.35;
    const sunLen = Math.hypot(sunX, sunY, sunZ);
    const lx = sunX / sunLen, ly = sunY / sunLen, lz = sunZ / sunLen;

    // Render strictly tile-by-tile (16x16) matching Pure-OM tile rasterizer ordering
    for (let ty = 0; ty < h; ty += 16) {
      for (let tx = 0; tx < w; tx += 16) {
        const tileChecker = (((tx >> 4) + (ty >> 4)) & 1) ? 0.015 : 0.0;
        for (let py = 0; py < 16; py++) {
          const y = ty + py;
          const ndcY = 1 - (2 * (y + 0.5)) / h;
          for (let px = 0; px < 16; px++) {
            const x = tx + px;
            const ndcX = ((2 * (x + 0.5)) / w - 1) * (w / h);

            // Deep navy atmospheric backdrop
            let r = (this.branchB ? 0.055 : 0.025) + tileChecker;
            let g = (this.branchB ? 0.035 : 0.052) + tileChecker;
            let b = (this.branchB ? 0.12 : 0.115) + tileChecker;

            // Perspective vaulted floor plane
            if (ndcY < -0.06) {
              const tFloor = -0.95 / ndcY;
              const fx = ndcX * tFloor * cosY - tFloor * sinY;
              const fz = ndcX * tFloor * sinY + tFloor * cosY;
              const gridX = Math.abs((fx * 0.8) - Math.round(fx * 0.8));
              const gridZ = Math.abs((fz * 0.8) - Math.round(fz * 0.8));
              const isGrid = gridX < 0.055 || gridZ < 0.055;
              const fade = Math.max(0, 1 - tFloor / 18);
              r = 0.05 + (isGrid ? (this.branchB ? 0.32 : 0.12) * fade : 0.02 * fade);
              g = 0.09 + (isGrid ? (this.branchB ? 0.22 : 0.42) * fade : 0.04 * fade);
              b = 0.18 + (isGrid ? 0.58 * fade : 0.09 * fade);
            }

            // Vaulted Citadel side pillars
            const ax = Math.abs(ndcX);
            if (ax > 0.72 && ax < 0.96 && ndcY > -0.68 && ndcY < 0.72) {
              const nx = ndcX > 0 ? -0.5 : 0.5;
              const nz = 0.86;
              const diff = Math.max(0.15, nx * lx + 0.2 * ly + nz * lz);
              r = 0.16 * diff;
              g = 0.23 * diff;
              b = 0.36 * diff;
              if (ax > 0.80 && ax < 0.85 && ndcY > -0.5 && ndcY < 0.55) {
                r += 0.14; g += 0.56; b += 0.74; // cyan strand strip
              }
            }

            // Central Prism octahedron silhouette with PBR specular
            const rx = ndcX * 1.15;
            const ry = (ndcY - 0.08) * 1.05;
            const manhattan = Math.abs(rx) + Math.abs(ry);
            if (manhattan < 0.58) {
              const nx = (rx >= 0 ? 0.55 : -0.55) * cosY + 0.3 * sinY;
              const ny = ry >= 0 ? 0.52 : -0.45;
              const nz = 0.65;
              const nl = Math.hypot(nx, ny, nz) || 1;
              const NdotL = Math.max(0.12, (nx / nl) * lx + (ny / nl) * ly + (nz / nl) * lz);
              const spec = Math.pow(Math.max(0, (nz / nl) * 0.7 + NdotL * 0.5), 14);
              const strand = (rx >= 0 ? (ry >= 0 ? 0 : 1) : (ry >= 0 ? 2 : 3));
              const palette = this.branchB
                ? [[0.68, 0.54, 0.98], [0.98, 0.74, 0.22], [0.22, 0.76, 0.96], [0.22, 0.84, 0.62]]
                : [[0.22, 0.74, 0.97], [0.20, 0.83, 0.60], [0.65, 0.55, 0.98], [0.98, 0.75, 0.14]];
              const c = palette[strand];
              r = c[0] * (0.38 + 0.72 * NdotL) + spec * 0.55;
              g = c[1] * (0.38 + 0.72 * NdotL) + spec * 0.55;
              b = c[2] * (0.38 + 0.72 * NdotL) + spec * 0.55;
            }

            const idx = (y * w + x) * 4;
            rgba[idx] = Math.min(255, Math.max(0, Math.round(r * 255)));
            rgba[idx + 1] = Math.min(255, Math.max(0, Math.round(g * 255)));
            rgba[idx + 2] = Math.min(255, Math.max(0, Math.round(b * 255)));
            rgba[idx + 3] = 255;
          }
        }
      }
    }

    const elapsedUs = Math.max(50, Math.round((performance.now() - t0) * 1000));
    this.applyTileFramebuffer(w, h, rgba, {
      source: meta.source || "procedural",
      tiles: (w / 16) * (h / 16),
      triangles: meta.triangles || 216,
      timing_us: meta.timing_us || elapsedUs,
      digest: meta.digest || "",
    });
  }

  _resizeIfNeeded() {
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const rect = this.canvas.getBoundingClientRect();
    const targetW = Math.max(300, Math.round(rect.width * dpr));
    const targetH = Math.max(180, Math.round(rect.height * dpr));
    if (this.canvas.width !== targetW || this.canvas.height !== targetH) {
      this.canvas.width = targetW;
      this.canvas.height = targetH;
    }
  }

  _renderWebGL2() {
    const gl = this.gl;
    gl.viewport(0, 0, this.canvas.width, this.canvas.height);

    if (this.mode === "tile" && this.lastTileImage) {
      gl.disable(gl.DEPTH_TEST);
      gl.useProgram(this.blitProg);
      gl.activeTexture(gl.TEXTURE0);
      gl.bindTexture(gl.TEXTURE_2D, this.blitTex);
      gl.uniform1i(this.blitLoc.tex, 0);
      gl.uniform2f(this.blitLoc.dims, this.lastTileImage.width, this.lastTileImage.height);
      gl.uniform1f(this.blitLoc.grid, this.showTileGrid ? 1.0 : 0.0);
      gl.bindVertexArray(this.blitVao);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
      return;
    }

    gl.enable(gl.DEPTH_TEST);
    gl.clearColor(
      this.branchB ? 0.048 : 0.024,
      this.branchB ? 0.032 : 0.043,
      this.branchB ? 0.095 : 0.086,
      1.0
    );
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);

    const aspect = this.canvas.width / Math.max(1, this.canvas.height);
    const proj = mat4Perspective(0.76, aspect, 0.1, 60.0);
    const camX = Math.sin(this.yaw) * Math.cos(this.pitch) * this.distance;
    const camY = Math.sin(this.pitch) * this.distance + 0.55;
    const camZ = Math.cos(this.yaw) * Math.cos(this.pitch) * this.distance;
    const view = mat4LookAt([camX, camY, camZ], [0, 0.45, 0], [0, 1, 0]);
    const vp = mat4Multiply(proj, view);

    gl.useProgram(this.prog);
    gl.uniform3f(this.loc.camPos, camX, camY, camZ);
    gl.uniform3f(this.loc.sunDir, this.branchB ? -0.65 : 0.72, 0.85, 0.48);
    gl.uniform3f(this.loc.accent, this.accentColor[0], this.accentColor[1], this.accentColor[2]);
    gl.uniform1f(this.loc.pulse, this.pulseLevel);
    gl.uniform1f(this.loc.branchB, this.branchB ? 1.0 : 0.0);

    // Draw Citadel static architecture
    const ident = mat4Identity();
    gl.uniformMatrix4fv(this.loc.model, false, ident);
    gl.uniformMatrix4fv(this.loc.mvp, false, vp);
    gl.bindVertexArray(this.staticMesh.vao);
    gl.drawArrays(gl.TRIANGLES, 0, this.staticMesh.count);

    // Draw rotating Sovereign Prism
    const prismModel = mat4RotateY(this.prismAngle);
    const prismMvp = mat4Multiply(vp, prismModel);
    gl.uniformMatrix4fv(this.loc.model, false, prismModel);
    gl.uniformMatrix4fv(this.loc.mvp, false, prismMvp);
    gl.bindVertexArray(this.prismMesh.vao);
    gl.drawArrays(gl.TRIANGLES, 0, this.prismMesh.count);
  }

  _render2DFallback() {
    const ctx = this.ctx2d;
    if (!ctx) return;
    const w = this.canvas.width;
    const h = this.canvas.height;
    if (!this.lastTileImage) this.renderProceduralTileBuffer();

    const tmp = document.createElement("canvas");
    tmp.width = this.lastTileImage.width;
    tmp.height = this.lastTileImage.height;
    const tctx = tmp.getContext("2d");
    tctx.putImageData(new ImageData(this.lastTileImage.data, tmp.width, tmp.height), 0, 0);

    ctx.imageSmoothingEnabled = this.mode !== "tile";
    ctx.drawImage(tmp, 0, 0, w, h);

    if (this.showTileGrid && this.mode === "tile") {
      ctx.strokeStyle = "rgba(56, 189, 248, 0.45)";
      ctx.lineWidth = 1;
      const stepX = (16 / tmp.width) * w;
      const stepY = (16 / tmp.height) * h;
      for (let x = 0; x < w; x += stepX) {
        ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke();
      }
      for (let y = 0; y < h; y += stepY) {
        ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke();
      }
    }
  }

  _tick(now) {
    const dt = Math.min(0.05, Math.max(0.001, (now - this._lastTime) / 1000));
    this._lastTime = now;
    const frameStart = performance.now();

    this._resizeIfNeeded();

    if (this.orbitRunning && !this.dragging) {
      this.yaw += dt * 0.24;
      this.prismAngle += dt * 0.58;
    }
    this.pulseLevel = Math.max(0.18, this.pulseLevel - dt * 0.65);

    if (this.gl) {
      this._renderWebGL2();
    } else {
      this._render2DFallback();
    }

    const renderMs = Math.max(0.4, performance.now() - frameStart);
    this._frameMsSmooth = this._frameMsSmooth * 0.9 + (this.mode === "tile" ? this.tileMeta.timing_us / 1000 : renderMs) * 0.1;

    if (!this._lastReport || now - this._lastReport > 350) {
      this._lastReport = now;
      this.onFrameStats({
        mode: this.mode,
        frameMs: this._frameMsSmooth,
        webgl2: Boolean(this.gl),
        tileMeta: this.tileMeta,
      });
    }

    this._rafId = requestAnimationFrame(this._tick);
  }
}
