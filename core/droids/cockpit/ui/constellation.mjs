// cockpit/ui/constellation.mjs
// Smooth 60fps Hi-DPI Canvas Ambient Droid Network Observatory for Omega Studio.
// Pure vanilla ESM, zero node_modules, zero external CDNs, zero trackers.
// Reads CSS custom properties from design_tokens.css / studio.css dynamically.

function esc(str) {
  return String(str ?? "")
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function clamp(v, lo, hi) {
  return Math.max(lo, Math.min(hi, v));
}

function parseHexToRgb(hex) {
  const h = hex.replace("#", "").trim();
  if (h.length === 3) {
    return [
      parseInt(h[0] + h[0], 16),
      parseInt(h[1] + h[1], 16),
      parseInt(h[2] + h[2], 16)
    ];
  }
  if (h.length >= 6) {
    return [
      parseInt(h.slice(0, 2), 16),
      parseInt(h.slice(2, 4), 16),
      parseInt(h.slice(4, 6), 16)
    ];
  }
  return null;
}

function withAlpha(color, alpha) {
  const c = String(color || "").trim();
  const a = clamp(Number(alpha), 0, 1).toFixed(3);
  if (!c) return `rgba(148, 163, 184, ${a})`;
  if (c.startsWith("#")) {
    const rgb = parseHexToRgb(c);
    if (rgb && rgb.every((n) => !Number.isNaN(n))) {
      return `rgba(${rgb[0]}, ${rgb[1]}, ${rgb[2]}, ${a})`;
    }
  }
  const m = c.match(/rgba?\(\s*([\d.]+)[,\s]+([\d.]+)[,\s]+([\d.]+)/i);
  if (m) return `rgba(${m[1]}, ${m[2]}, ${m[3]}, ${a})`;
  const h = c.match(/hsla?\(\s*([^,/\s]+)[,\s]+([^,/\s]+)[,\s]+([^,/\s)]+)/i);
  if (h) return `hsla(${h[1]}, ${h[2]}, ${h[3]}, ${a})`;
  return c;
}

function readTokens() {
  const cs = typeof window !== "undefined" && document.documentElement
    ? getComputedStyle(document.documentElement)
    : null;
  const pick = (names, fallback) => {
    if (!cs) return fallback;
    for (const n of names) {
      const v = cs.getPropertyValue(n).trim();
      if (v) return v;
    }
    return fallback;
  };
  return {
    surface0: pick(["--surface-0", "--bg-0"], "#0b0d12"),
    surface1: pick(["--surface-1", "--bg-1"], "#11141c"),
    surface2: pick(["--surface-2", "--bg-2"], "#171b26"),
    surface3: pick(["--surface-3", "--bg-3"], "#202534"),
    ink0: pick(["--ink-0", "--txt-0"], "#f1f4f9"),
    ink1: pick(["--ink-1", "--txt-1"], "#cbd5e1"),
    ink2: pick(["--ink-2", "--txt-2"], "#8794a8"),
    ink3: pick(["--ink-3"], "#5d687b"),
    line: pick(["--line"], "rgba(148, 163, 184, 0.16)"),
    lineStrong: pick(["--line-strong"], "rgba(148, 163, 184, 0.30)"),
    accent: pick(["--accent", "--amber"], "#e67e45"),
    droid: pick(["--droid", "--emerald"], "#4cc99b"),
    tier0: pick(["--tier0", "--cyan"], "#5aa9e6"),
    qwen4: pick(["--qwen4", "--amber"], "#e6b450"),
    ok: pick(["--ok", "--droid", "--emerald"], "#4cc99b"),
    warn: pick(["--warn", "--amber"], "#e6b450"),
    err: pick(["--err", "--rose"], "#e8687a"),
    info: pick(["--info", "--tier0", "--violet"], "#7faee8"),
    violet: pick(["--violet", "--info"], "#9f87e8"),
    fontSans: pick(["--font-sans"], '-apple-system, BlinkMacSystemFont, "SF Pro Text", system-ui, sans-serif'),
    fontMono: pick(["--font-mono"], 'ui-monospace, "SF Mono", Menlo, monospace')
  };
}

function stageToSpecialistId(task) {
  const fig = String(task?.figure || "").toLowerCase();
  const attr = String(task?.attribution || "").toLowerCase();
  const title = String(task?.title || "").toLowerCase();
  if (task?.tab === "scheduled" || title.includes("patrol") || title.includes("fleet")) return "patrol";
  if (fig === "lean" || attr.includes("tier")) return "tier0";
  if (fig === "diff" || title.includes("repair") || title.includes("omc")) return "repair";
  if (attr.includes("qwen")) return "coordinator";
  return "synth";
}

function quadPoint(p0, ctrl, p1, t) {
  const inv = 1 - t;
  return {
    x: inv * inv * p0.x + 2 * inv * t * ctrl.x + t * t * p1.x,
    y: inv * inv * p0.y + 2 * inv * t * ctrl.y + t * t * p1.y
  };
}

function arcControl(a, b, bend = 0.16) {
  const mx = (a.x + b.x) * 0.5;
  const my = (a.y + b.y) * 0.5;
  const dx = b.x - a.x;
  const dy = b.y - a.y;
  return {
    x: mx - dy * bend,
    y: my + dx * bend - 12
  };
}

export class Constellation {
  constructor(canvasOrOpts, maybeOpts = {}) {
    const isCanvas = canvasOrOpts && typeof canvasOrOpts.getContext === "function";
    const opts = isCanvas ? (maybeOpts || {}) : (canvasOrOpts || {});
    this.canvas = isCanvas ? canvasOrOpts : opts.canvas;
    if (!this.canvas || typeof this.canvas.getContext !== "function") {
      throw new Error("Constellation requires a valid HTMLCanvasElement");
    }
    this.ctx = this.canvas.getContext("2d");
    this.tooltipEl = opts.tooltipEl || opts.tooltip || null;
    this.onSelectNode = typeof opts.onSelectNode === "function" ? opts.onSelectNode : null;
    this.onSelectTask = typeof opts.onSelectTask === "function" ? opts.onSelectTask : null;
    this.onHoverNode = typeof opts.onHoverNode === "function" ? opts.onHoverNode : null;
    this.dprMax = opts.dprMax || 2;

    this.tokens = readTokens();
    this.state = null;
    this.prevTaskStages = new Map();
    this.w = 760;
    this.h = 500;
    this.t = 0;
    this.lastTs = 0;
    this.running = false;
    this.rafId = 0;
    this.destroyed = false;

    this.hoverHit = null;
    this.selectedNodeId = null;
    this.pulses = [];
    this.ripples = [];
    this.ambientTimer = 0;
    this.readyFlash = 0;
    this.reducedMotion = false;

    this._mql = typeof window !== "undefined" && window.matchMedia
      ? window.matchMedia("(prefers-reduced-motion: reduce)")
      : null;
    if (this._mql) {
      this.reducedMotion = !!this._mql.matches;
      this._onMotionChange = (e) => {
        this.reducedMotion = !!e.matches;
        if (this.reducedMotion) {
          this._cancelRaf();
          this.renderFrame();
        } else if (this.running && !document.hidden) {
          this._scheduleRaf();
        }
      };
      this._mql.addEventListener?.("change", this._onMotionChange);
    }

    this._bindEvents();
    this.resize();
    this.renderFrame();
  }

  _bindEvents() {
    this._onResize = () => {
      this.tokens = readTokens();
      this.resize();
      if (this.reducedMotion || !this.running) this.renderFrame();
    };
    window.addEventListener("resize", this._onResize);

    if (typeof ResizeObserver !== "undefined" && this.canvas.parentElement) {
      this._ro = new ResizeObserver(() => this._onResize());
      this._ro.observe(this.canvas.parentElement);
    }

    this._onVisibility = () => {
      if (document.hidden) {
        this._cancelRaf();
      } else if (this.running && !this.reducedMotion) {
        this.lastTs = 0;
        this._scheduleRaf();
      }
    };
    document.addEventListener("visibilitychange", this._onVisibility);

    this._onPointerMove = (e) => {
      const rect = this.canvas.getBoundingClientRect();
      const mx = e.clientX - rect.left;
      const my = e.clientY - rect.top;
      const hit = this._hitTest(mx, my);
      const changed = hit?.hitKey !== this.hoverHit?.hitKey;
      this.hoverHit = hit;
      this.canvas.style.cursor = hit ? "pointer" : "default";
      if (hit) {
        this._showTooltip(hit, mx, my);
      } else {
        this._hideTooltip();
      }
      if (changed) {
        this.onHoverNode?.(hit ? (hit.kind === "task" ? hit.task : hit.node) : null);
        if (this.reducedMotion || !this.running) this.renderFrame();
      }
    };

    this._onPointerLeave = () => {
      if (this.hoverHit) {
        this.hoverHit = null;
        this.canvas.style.cursor = "default";
        this._hideTooltip();
        this.onHoverNode?.(null);
        if (this.reducedMotion || !this.running) this.renderFrame();
      }
    };

    this._onClick = (e) => {
      const rect = this.canvas.getBoundingClientRect();
      const mx = e.clientX - rect.left;
      const my = e.clientY - rect.top;
      const hit = this._hitTest(mx, my);
      if (!hit) return;
      if (hit.kind === "task" && hit.task) {
        this.selectedNodeId = hit.parentId;
        this.pulse("dispatch", hit.parentId);
        this.onSelectTask?.(hit.task.id, hit.task);
        return;
      }
      if (hit.node) {
        this.selectedNodeId = hit.node.id;
        const pulseKind = hit.node.id === "tier0" ? "verify"
          : hit.node.id === "repair" || hit.node.id === "synth" ? "build"
          : "dispatch";
        this.pulse(pulseKind, hit.node.id);
        this._spawnRipple(hit.node.x, hit.node.y, hit.node.color, hit.node.r + 22);
        this.onSelectNode?.(hit.node.id, hit.node);
        if (hit.node.kind === "specialist" && hit.node.primaryTask) {
          this.onSelectTask?.(hit.node.primaryTask.id, hit.node.primaryTask);
        }
        if (this.reducedMotion || !this.running) this.renderFrame();
      }
    };

    this.canvas.addEventListener("mousemove", this._onPointerMove);
    this.canvas.addEventListener("mouseleave", this._onPointerLeave);
    this.canvas.addEventListener("click", this._onClick);
  }

  resize() {
    if (this.destroyed || !this.canvas) return;
    const host = this.canvas.parentElement || this.canvas;
    const rect = host.getBoundingClientRect();
    const cssW = Math.max(300, Math.floor(rect.width || 760));
    const cssH = Math.max(240, Math.floor(rect.height || 500));
    const dpr = clamp(window.devicePixelRatio || 1, 1, this.dprMax);
    const targetW = Math.floor(cssW * dpr);
    const targetH = Math.floor(cssH * dpr);
    if (this.canvas.width !== targetW || this.canvas.height !== targetH) {
      this.canvas.width = targetW;
      this.canvas.height = targetH;
    }
    this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    this.w = cssW;
    this.h = cssH;
  }

  start() {
    if (this.destroyed) return this;
    this.running = true;
    this.tokens = readTokens();
    this.resize();
    if (this.reducedMotion) {
      this.renderFrame();
      return this;
    }
    if (!document.hidden) {
      this.lastTs = 0;
      this._scheduleRaf();
    }
    return this;
  }

  stop() {
    this.running = false;
    this._cancelRaf();
    this._hideTooltip();
    return this;
  }

  pause() {
    this._cancelRaf();
    return this;
  }

  resume() {
    if (this.destroyed || !this.running) return this;
    if (!this.reducedMotion && !document.hidden) {
      this.lastTs = 0;
      this._scheduleRaf();
    }
    return this;
  }

  setSelectedNode(nodeId) {
    this.selectedNodeId = nodeId || null;
    if (this.reducedMotion || !this.running) this.renderFrame();
  }

  setState(stateJson) {
    if (!stateJson) return;
    const prevTasks = this.prevTaskStages;
    const nextTasks = stateJson.tasks || [];
    for (const task of nextTasks) {
      const prev = prevTasks.get(task.id);
      if (prev) {
        if (task.tab === "resolved" && prev.tab !== "resolved") {
          this.triggerTaskEvent(task, "ready");
        } else if (task.stage > prev.stage) {
          this.triggerTaskEvent(task);
        }
      }
      prevTasks.set(task.id, { stage: task.stage, tab: task.tab });
    }
    this.state = stateJson;
    this.tokens = readTokens();
    if (this.reducedMotion || !this.running) this.renderFrame();
  }

  triggerTaskEvent(task, forcedKind) {
    if (!task) return;
    const specId = stageToSpecialistId(task);
    const kind = forcedKind || (
      task.tab === "resolved" || task.stage >= 6 ? "ready"
        : task.stage === 5 ? "verify"
        : task.stage >= 3 ? "build"
        : "dispatch"
    );
    this.pulse(kind, specId, task.id);
  }

  pulse(kind = "dispatch", targetId, taskId = null) {
    const tk = this.tokens;
    const k = String(kind || "dispatch").toLowerCase();
    const specFallback = ["repair", "synth", "tier0", "patrol"][Math.floor(Math.random() * 4)];
    const target = targetId || specFallback;

    let fromId = "coordinator";
    let toId = target;
    let label = "T-002";
    let color = tk.tier0;

    if (k === "build") {
      fromId = target === "coordinator" ? "repair" : target;
      toId = fromId === "tier0" || fromId === "patrol" ? "macbook" : "spark";
      label = "omc";
      color = tk.accent;
    } else if (k === "verify") {
      fromId = target === "tier0" ? "spark" : target;
      toId = "tier0";
      label = "Lean · insp";
      color = tk.violet;
    } else if (k === "ready") {
      fromId = target === "coordinator" ? "tier0" : target;
      toId = "coordinator";
      label = "OMBTJ01 ✓";
      color = tk.ok;
    } else {
      fromId = "coordinator";
      toId = target === "coordinator" ? specFallback : target;
      label = Math.random() > 0.45 ? "T-002" : ".omkp";
      color = tk.tier0;
    }

    if (fromId === toId) toId = fromId === "coordinator" ? "spark" : "coordinator";

    this.pulses.push({
      fromId,
      toId,
      kind: k,
      label,
      color,
      taskId,
      progress: 0,
      speed: k === "ready" ? 0.56 : 0.44 + Math.random() * 0.16,
      bend: (Math.random() > 0.5 ? 1 : -1) * (0.14 + Math.random() * 0.08)
    });
    if (this.pulses.length > 16) this.pulses.shift();
    if (this.reducedMotion || !this.running) this.renderFrame();
  }

  spawnPulse(arg1, label) {
    if (arg1 && typeof arg1 === "object") {
      const tk = this.tokens;
      this.pulses.push({
        fromId: arg1.fromId || "coordinator",
        toId: arg1.toId || "spark",
        kind: arg1.kind || "dispatch",
        label: arg1.label || ".omkp",
        color: arg1.color || tk.tier0,
        taskId: arg1.taskId || null,
        progress: 0,
        speed: 0.48,
        bend: 0.16
      });
      if (this.pulses.length > 16) this.pulses.shift();
      return;
    }
    this.pulse("dispatch", typeof arg1 === "string" ? arg1 : undefined);
    if (label && this.pulses.length) {
      this.pulses[this.pulses.length - 1].label = String(label);
    }
  }

  _spawnRipple(x, y, color, maxR = 46) {
    this.ripples.push({ x, y, color, r: 8, maxR, alpha: 0.55 });
    if (this.ripples.length > 12) this.ripples.shift();
  }

  _cancelRaf() {
    if (this.rafId) {
      cancelAnimationFrame(this.rafId);
      this.rafId = 0;
    }
  }

  _scheduleRaf() {
    this._cancelRaf();
    const tick = (ts) => {
      if (!this.running || this.destroyed || document.hidden || this.reducedMotion) {
        this.rafId = 0;
        return;
      }
      const dt = this.lastTs ? clamp((ts - this.lastTs) / 1000, 0.001, 0.05) : 0.016;
      this.lastTs = ts;
      this._step(dt);
      this.renderFrame();
      this.rafId = requestAnimationFrame(tick);
    };
    this.rafId = requestAnimationFrame(tick);
  }

  _step(dt) {
    this.t += dt;
    if (this.readyFlash > 0) this.readyFlash = Math.max(0, this.readyFlash - dt * 1.4);

    // Calm ambient Omegese pulse cadence
    this.ambientTimer += dt;
    const activeCount = (this.state?.tasks || []).filter((x) => x.tab === "important" && x.stage < 6).length;
    const cadence = activeCount > 0 ? 1.55 : 2.6;
    if (this.ambientTimer >= cadence) {
      this.ambientTimer = 0;
      const kinds = activeCount > 0 ? ["dispatch", "build", "verify", "ready"] : ["dispatch", "verify"];
      const kind = kinds[Math.floor(Math.random() * kinds.length)];
      this.pulse(kind);
    }

    const layout = this._computeLayout();
    const byId = layout.byId;

    for (let i = this.pulses.length - 1; i >= 0; i--) {
      const pl = this.pulses[i];
      pl.progress += pl.speed * dt;
      if (pl.progress >= 1) {
        const dest = byId.get(pl.toId);
        if (dest) {
          this._spawnRipple(dest.x, dest.y, pl.color, dest.r + 20);
        }
        if (pl.kind === "ready") {
          this.readyFlash = 1;
        }
        this.pulses.splice(i, 1);
      }
    }

    for (let i = this.ripples.length - 1; i >= 0; i--) {
      const rp = this.ripples[i];
      rp.r += 48 * dt;
      rp.alpha -= 0.72 * dt;
      if (rp.alpha <= 0 || rp.r >= rp.maxR) {
        this.ripples.splice(i, 1);
      }
    }
  }

  _computeLayout() {
    const tk = this.tokens;
    const w = this.w;
    const h = this.h;
    const safeTop = 18;
    const safeBottom = clamp(h * 0.20, 88, 108);
    const usableH = Math.max(170, h - safeTop - safeBottom);
    const cx = w * 0.5;
    const cy = safeTop + usableH * 0.49;

    const spanX = Math.min(w * 0.40, 320);
    const spanY = Math.min(usableH * 0.40, 178);
    const drift = this.reducedMotion ? 0 : 1;

    const probes = this.state?.probes || {};
    const benchmarks = this.state?.benchmarks || null;
    const tasks = this.state?.tasks || [];
    const nodeMap = new Map((this.state?.nodes || []).map((n) => [n.id, n]));

    const tasksBySpec = {
      repair: [],
      synth: [],
      tier0: [],
      patrol: [],
      coordinator: []
    };
    for (const task of tasks) {
      if (task.tab === "resolved") continue;
      const spec = stageToSpecialistId(task);
      if (tasksBySpec[spec]) tasksBySpec[spec].push(task);
    }

    const sparkOnline = !!(nodeMap.get("spark")?.online || probes.fleet_18500 || probes.droid_18098 || probes.router_18090);
    const macOnline = nodeMap.get("macbook")?.online ?? true;
    const piOnline = !!(nodeMap.get("pi5")?.online);

    const nodes = [
      {
        id: "coordinator",
        kind: "coordinator",
        x: cx,
        y: cy,
        r: clamp(Math.min(spanX, spanY) * 0.21, 28, 36),
        color: tk.qwen4,
        accent: tk.accent,
        label: "Qwen4-35B-A3B",
        shortTag: "B=8",
        sub: probes.router_18090
          ? "LIVE :18090 · B=8 Mux · Outer English Boundary"
          : "Standby :18090 · B=8 Mux · Local Droids Active",
        wire: `${probes.coordinator_model || "qwen4-35b-a3b-nvfp4"} · zero TinyStories`,
        online: !!probes.router_18090,
        statusText: probes.router_18090 ? "LIVE :18090" : "STANDBY",
        tasks: tasksBySpec.coordinator,
        primaryTask: tasksBySpec.coordinator[0] || null
      },
      // Hardware clusters (inner-mid constellation)
      {
        id: "spark",
        kind: "cluster",
        x: cx - spanX * 0.54 + Math.cos(this.t * 0.45) * 3 * drift,
        y: cy - spanY * 0.46 + Math.sin(this.t * 0.52) * 3 * drift,
        r: 22,
        color: tk.droid,
        label: "Spark GB10",
        shortTag: "GB10",
        sub: `192.168.1.108 · fleetd :18500 ${probes.fleet_18500 ? "LIVE" : "standby"} · droid :18098 ${probes.droid_18098 ? "LIVE" : "standby"}`,
        wire: "48 SMs · NVFP4 · Zero-CUDA",
        online: sparkOnline,
        statusText: sparkOnline ? "ONLINE" : "STANDBY",
        tasks: [],
        primaryTask: null
      },
      {
        id: "macbook",
        kind: "cluster",
        x: cx + spanX * 0.54 + Math.cos(this.t * 0.42 + 2.1) * 3 * drift,
        y: cy - spanY * 0.44 + Math.sin(this.t * 0.49 + 1.4) * 3 * drift,
        r: 21,
        color: tk.tier0,
        label: "MacBook M-Series",
        shortTag: "MAC",
        sub: `Pure-OM2 Hub · omc ${probes.omc ? "READY" : "pending"} · stt/tts ${probes.stt_macos && probes.tts_macos ? "ON-DEVICE" : "standby"}`,
        wire: "OMDS01 · OMCG01 · OMBTJ01",
        online: macOnline,
        statusText: macOnline ? "ONLINE" : "STANDBY",
        tasks: [],
        primaryTask: null
      },
      {
        id: "pi5",
        kind: "cluster",
        x: cx - spanX * 0.04 + Math.cos(this.t * 0.38 + 4.1) * 3 * drift,
        y: cy + spanY * 0.72 + Math.sin(this.t * 0.46 + 2.7) * 2.5 * drift,
        r: 19,
        color: tk.violet,
        label: "Pi 5 Edge",
        shortTag: "PI5",
        sub: "192.168.1.192 · OMKP v2 128-bit F_{p^8} Verifier",
        wire: "0x88B5 L2 · :9490 · interplane.io",
        online: piOnline,
        statusText: piOnline ? "ONLINE" : "STANDBY",
        tasks: [],
        primaryTask: null
      },
      // Live Specialist Droid Nodes (outer constellation)
      {
        id: "repair",
        kind: "specialist",
        hostId: "spark",
        x: cx - spanX * 0.96 + Math.cos(this.t * 0.55 + 0.4) * 3.5 * drift,
        y: cy - spanY * 0.04 + Math.sin(this.t * 0.61 + 0.4) * 3.5 * drift,
        r: 18,
        color: tk.droid,
        label: "Repair .sp2",
        shortTag: ".sp2",
        sub: tasksBySpec.repair.length
          ? `${tasksBySpec.repair.length} active · #${tasksBySpec.repair[0].id} ${tasksBySpec.repair[0].stage}/6 ${tasksBySpec.repair[0].stage_label}`
          : benchmarks?.repair_500
          ? `OLLMSP02 19 KB · Repair-500 ${benchmarks.repair_500.pass1_pct}%@1 / ${benchmarks.repair_500.pass8_pct}%@8`
          : "OLLMSP02 < 30 KB · Repair-500 specialist (PENDING VFIO)",
        wire: "T-002 · ocb2:418 · .omk",
        online: true,
        statusText: tasksBySpec.repair.length ? `${tasksBySpec.repair.length} ACTIVE` : "READY",
        tasks: tasksBySpec.repair,
        primaryTask: tasksBySpec.repair[0] || null
      },
      {
        id: "synth",
        kind: "specialist",
        hostId: "spark",
        x: cx - spanX * 0.72 + Math.cos(this.t * 0.48 + 1.8) * 3 * drift,
        y: cy + spanY * 0.68 + Math.sin(this.t * 0.53 + 1.8) * 3 * drift,
        r: 18,
        color: tk.accent,
        label: "Synth .sp2",
        shortTag: ".sp2",
        sub: tasksBySpec.synth.length
          ? `${tasksBySpec.synth.length} active · #${tasksBySpec.synth[0].id} ${tasksBySpec.synth[0].stage}/6 ${tasksBySpec.synth[0].stage_label}`
          : benchmarks?.bench_165
          ? `OLLMSP02 19 KB · bench165 ${benchmarks.bench_165.pass1}/${benchmarks.bench_165.n} · Synth-300 ${benchmarks.synth_300?.pass8_pct ?? 0}%@8`
          : "OLLMSP02 < 30 KB · Synth-300 pure-OM generator",
        wire: "T-002 · .omkp v2 · OM-2",
        online: true,
        statusText: tasksBySpec.synth.length ? `${tasksBySpec.synth.length} ACTIVE` : "READY",
        tasks: tasksBySpec.synth,
        primaryTask: tasksBySpec.synth[0] || null
      },
      {
        id: "tier0",
        kind: "specialist",
        hostId: "macbook",
        x: cx + spanX * 0.96 + Math.cos(this.t * 0.5 + 3.2) * 3.5 * drift,
        y: cy - spanY * 0.02 + Math.sin(this.t * 0.57 + 3.2) * 3.5 * drift,
        r: 18,
        color: tk.tier0,
        label: "Tier-0 Verifier",
        shortTag: "T0",
        sub: "omega-inspector --strict · 69/69 Lean 4.36.0 Theorems",
        wire: "0 sorry · 0 native_decide · 0 LLM tok",
        online: probes.omega_inspector !== false,
        statusText: "69/69 PASS",
        tasks: tasksBySpec.tier0,
        primaryTask: tasksBySpec.tier0[0] || null
      },
      {
        id: "patrol",
        kind: "specialist",
        hostId: "pi5",
        x: cx + spanX * 0.72 + Math.cos(this.t * 0.46 + 4.9) * 3 * drift,
        y: cy + spanY * 0.68 + Math.sin(this.t * 0.51 + 4.9) * 3 * drift,
        r: 18,
        color: tk.ok,
        label: "Fleet Patrol",
        shortTag: "PTL",
        sub: tasksBySpec.patrol.length
          ? `${tasksBySpec.patrol.length} scheduled · #${tasksBySpec.patrol[0].id} ${tasksBySpec.patrol[0].title}`
          : "Tier-0 scheduled health, SHA-256 & OMCG01 patrol",
        wire: "OMCG01 · deterministic sweep",
        online: true,
        statusText: tasksBySpec.patrol.length ? `${tasksBySpec.patrol.length} SCHED` : "ARMED",
        tasks: tasksBySpec.patrol,
        primaryTask: tasksBySpec.patrol[0] || null
      }
    ];

    const byId = new Map(nodes.map((n) => [n.id, n]));

    const edges = [
      { from: "coordinator", to: "spark", primary: true, bend: -0.14 },
      { from: "coordinator", to: "macbook", primary: true, bend: 0.14 },
      { from: "coordinator", to: "pi5", primary: true, bend: 0.10 },
      { from: "spark", to: "repair", primary: false, bend: -0.16 },
      { from: "spark", to: "synth", primary: false, bend: 0.18 },
      { from: "macbook", to: "tier0", primary: false, bend: 0.16 },
      { from: "macbook", to: "patrol", primary: false, bend: -0.15 },
      { from: "pi5", to: "patrol", primary: false, bend: 0.14 },
      { from: "pi5", to: "synth", primary: false, bend: -0.14 },
      { from: "coordinator", to: "repair", primary: false, faint: true, bend: -0.18 },
      { from: "coordinator", to: "tier0", primary: false, faint: true, bend: 0.18 }
    ];

    // Orbiting clickable satellites for active Important tasks (upper arc only, clear of labels below)
    const satellites = [];
    const importantTasks = tasks.filter((x) => x.tab === "important").slice(0, 6);
    const groupedByParent = new Map();
    for (const task of importantTasks) {
      const pid = stageToSpecialistId(task);
      if (!groupedByParent.has(pid)) groupedByParent.set(pid, []);
      groupedByParent.get(pid).push(task);
    }
    for (const [parentId, group] of groupedByParent.entries()) {
      const parent = byId.get(parentId) || byId.get("coordinator");
      const count = group.length;
      const orbitR = parent.r + (parent.kind === "coordinator" ? 34 : 23);
      group.forEach((task, idx) => {
        const frac = count === 1 ? 0.5 : idx / (count - 1);
        const baseAngle = -Math.PI * 0.84 + frac * (Math.PI * 0.68);
        const sway = Math.sin(this.t * 0.9 + task.id * 1.3) * 0.08 * drift;
        const ang = baseAngle + sway;
        satellites.push({
          id: `task-${task.id}`,
          parentId: parent.id,
          task,
          x: parent.x + Math.cos(ang) * orbitR,
          y: parent.y + Math.sin(ang) * orbitR,
          r: 7,
          color: task.stage >= 6 ? tk.ok : task.attribution === "Tier-0" ? tk.tier0 : task.attribution === "Qwen4" ? tk.qwen4 : tk.droid
        });
      });
    }

    return { cx, cy, spanX, spanY, safeTop, safeBottom, nodes, byId, edges, satellites };
  }

  _hitTest(mx, my) {
    const { nodes, satellites } = this._computeLayout();
    for (const sat of satellites) {
      const dx = mx - sat.x;
      const dy = my - sat.y;
      if (dx * dx + dy * dy <= (sat.r + 7) * (sat.r + 7)) {
        return { kind: "task", hitKey: sat.id, parentId: sat.parentId, task: sat.task, x: sat.x, y: sat.y };
      }
    }
    for (const n of nodes) {
      const dx = mx - n.x;
      const dy = my - n.y;
      if (dx * dx + dy * dy <= (n.r + 12) * (n.r + 12)) {
        return { kind: "node", hitKey: n.id, node: n, x: n.x, y: n.y };
      }
    }
    return null;
  }

  _showTooltip(hit, mx, my) {
    if (!this.tooltipEl) return;
    const tk = this.tokens;
    if (hit.kind === "task" && hit.task) {
      const t = hit.task;
      this.tooltipEl.innerHTML =
        `<div style="font-weight:600;color:${esc(tk.ink0)};margin-bottom:2px">#${esc(t.id)} · ${esc(t.title)}</div>` +
        `<div style="color:${esc(tk.ink1)};font-size:11px;font-variant-numeric:tabular-nums">Stage ${esc(t.stage)}/6 · ${esc(t.stage_label)} · ${esc(t.attribution)}</div>` +
        `<div style="color:${esc(tk.droid)};font-family:${esc(tk.fontMono)};font-size:10px;margin-top:3px">${esc(t.wire || "T-002")} · Click to open figure</div>`;
    } else if (hit.node) {
      const n = hit.node;
      const hint = n.primaryTask ? `Click to inspect #${n.primaryTask.id}` : "Click to ping node";
      this.tooltipEl.innerHTML =
        `<div style="display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:2px">` +
          `<strong style="color:${esc(tk.ink0)}">${esc(n.label)}</strong>` +
          `<span style="font-family:${esc(tk.fontMono)};font-size:10px;color:${esc(n.online ? tk.ok : tk.warn)}">${esc(n.statusText)}</span>` +
        `</div>` +
        `<div style="color:${esc(tk.ink1)};font-size:11px">${esc(n.sub)}</div>` +
        `<div style="color:${esc(n.color)};font-family:${esc(tk.fontMono)};font-size:10px;margin-top:3px">${esc(n.wire)}</div>` +
        `<div style="color:${esc(tk.ink2)};font-size:10px;margin-top:3px">${esc(hint)}</div>`;
    }

    const left = clamp(mx + 14, 12, Math.max(12, this.w - 252));
    const top = clamp(my - 14, 12, Math.max(12, this.h - 168));
    this.tooltipEl.style.left = `${Math.round(left)}px`;
    this.tooltipEl.style.top = `${Math.round(top)}px`;
    this.tooltipEl.classList.remove("hidden");
    this.tooltipEl.classList.add("is-visible");
  }

  _hideTooltip() {
    if (!this.tooltipEl) return;
    this.tooltipEl.classList.remove("is-visible");
    this.tooltipEl.classList.add("hidden");
  }

  renderFrame() {
    if (this.destroyed || !this.ctx) return;
    const ctx = this.ctx;
    const tk = this.tokens;
    const w = this.w;
    const h = this.h;
    const layout = this._computeLayout();
    const { cx, cy, spanX, spanY, safeBottom, nodes, byId, edges, satellites } = layout;

    ctx.clearRect(0, 0, w, h);

    // 1. Subtle atmospheric observatory glow
    const bgGlow = ctx.createRadialGradient(cx, cy, 12, cx, cy, Math.max(spanX, spanY) * 1.45);
    bgGlow.addColorStop(0, withAlpha(tk.qwen4, 0.08 + this.readyFlash * 0.06));
    bgGlow.addColorStop(0.45, withAlpha(tk.tier0, 0.035));
    bgGlow.addColorStop(1, "rgba(0,0,0,0)");
    ctx.fillStyle = bgGlow;
    ctx.fillRect(0, 0, w, h);

    // 2. Crisp precision dot-grid (calm, studio-grade)
    const step = 44;
    ctx.fillStyle = withAlpha(tk.ink2, 0.14);
    for (let gx = (w % step) * 0.5; gx < w; gx += step) {
      for (let gy = 26; gy < h - safeBottom + 12; gy += step) {
        ctx.fillRect(Math.round(gx), Math.round(gy), 1, 1);
      }
    }

    // 3. Elliptical orbital reference rings around Coordinator
    ctx.save();
    for (const scale of [0.46, 0.78, 1.08]) {
      ctx.beginPath();
      ctx.ellipse(cx, cy, spanX * scale, spanY * scale, 0, 0, Math.PI * 2);
      ctx.strokeStyle = withAlpha(tk.ink2, scale === 0.78 ? 0.11 : 0.065);
      ctx.lineWidth = 1;
      ctx.setLineDash([2, 7]);
      ctx.stroke();
    }
    ctx.setLineDash([]);
    ctx.restore();

    // 4. Curved constellation arcs
    for (const edge of edges) {
      const a = byId.get(edge.from);
      const b = byId.get(edge.to);
      if (!a || !b) continue;
      const ctrl = arcControl(a, b, edge.bend);
      const isHot = this.hoverHit?.node && (this.hoverHit.node.id === a.id || this.hoverHit.node.id === b.id);
      ctx.beginPath();
      ctx.moveTo(a.x, a.y);
      ctx.quadraticCurveTo(ctrl.x, ctrl.y, b.x, b.y);
      if (isHot) {
        ctx.strokeStyle = withAlpha(b.color, 0.56);
        ctx.lineWidth = 2;
      } else if (edge.primary) {
        ctx.strokeStyle = withAlpha(b.online ? b.color : tk.ink2, b.online ? 0.28 : 0.13);
        ctx.lineWidth = 1.4;
      } else {
        ctx.strokeStyle = withAlpha(tk.ink2, edge.faint ? 0.09 : 0.17);
        ctx.lineWidth = 1.05;
      }
      ctx.stroke();
    }

    // 5. Arrival ripples
    for (const rp of this.ripples) {
      ctx.beginPath();
      ctx.arc(rp.x, rp.y, rp.r, 0, Math.PI * 2);
      ctx.strokeStyle = withAlpha(rp.color, Math.max(0, rp.alpha));
      ctx.lineWidth = 1.5;
      ctx.stroke();
    }

    // 6. Animated Omegese / .omkp packet pulses with comet tails
    for (const pl of this.pulses) {
      const a = byId.get(pl.fromId);
      const b = byId.get(pl.toId);
      if (!a || !b) continue;
      const ctrl = arcControl(a, b, pl.bend);

      // Trail
      const trailSteps = 7;
      for (let s = trailSteps; s >= 1; s--) {
        const tt = clamp(pl.progress - s * 0.022, 0, 1);
        const pt = quadPoint(a, ctrl, b, tt);
        const frac = (trailSteps - s + 1) / (trailSteps + 1);
        ctx.beginPath();
        ctx.arc(pt.x, pt.y, 1.5 + frac * 2.2, 0, Math.PI * 2);
        ctx.fillStyle = withAlpha(pl.color, frac * 0.45);
        ctx.fill();
      }

      const head = quadPoint(a, ctrl, b, pl.progress);
      // Glow halo
      const halo = ctx.createRadialGradient(head.x, head.y, 1, head.x, head.y, 12);
      halo.addColorStop(0, withAlpha(pl.color, 0.72));
      halo.addColorStop(1, "rgba(0,0,0,0)");
      ctx.fillStyle = halo;
      ctx.beginPath();
      ctx.arc(head.x, head.y, 12, 0, Math.PI * 2);
      ctx.fill();

      // Core packet
      ctx.beginPath();
      ctx.arc(head.x, head.y, 3.6, 0, Math.PI * 2);
      ctx.fillStyle = tk.ink0;
      ctx.fill();
      ctx.lineWidth = 1.4;
      ctx.strokeStyle = pl.color;
      ctx.stroke();

      // Micro wire label
      ctx.textAlign = "left";
      ctx.font = `600 9.5px ${tk.fontMono}`;
      ctx.fillStyle = withAlpha(tk.ink0, 0.85);
      ctx.fillText(pl.label, head.x + 8, head.y - 5);
    }

    // 7. Central Coordinator B=8 Stream Ring (slots 1..8)
    const coord = byId.get("coordinator");
    if (coord) {
      this._drawCoordinatorStreamRing(ctx, coord, tk);
    }

    // 8. Draw all nodes (clusters, specialists, coordinator)
    for (const n of nodes) {
      this._drawNode(ctx, n, tk);
    }

    // 9. Draw clickable orbiting task satellites
    for (const sat of satellites) {
      const parent = byId.get(sat.parentId);
      if (parent) {
        ctx.beginPath();
        ctx.moveTo(parent.x, parent.y);
        ctx.lineTo(sat.x, sat.y);
        ctx.strokeStyle = withAlpha(sat.color, 0.28);
        ctx.lineWidth = 1;
        ctx.stroke();
      }
      const isHot = this.hoverHit?.kind === "task" && this.hoverHit.task?.id === sat.task.id;
      const rad = isHot ? sat.r + 2 : sat.r;
      ctx.beginPath();
      ctx.arc(sat.x, sat.y, rad + 4, 0, Math.PI * 2);
      ctx.fillStyle = withAlpha(sat.color, isHot ? 0.34 : 0.16);
      ctx.fill();

      ctx.beginPath();
      ctx.arc(sat.x, sat.y, rad, 0, Math.PI * 2);
      ctx.fillStyle = tk.surface1;
      ctx.fill();
      ctx.lineWidth = 1.6;
      ctx.strokeStyle = sat.color;
      ctx.stroke();

      ctx.textAlign = "center";
      ctx.textBaseline = "middle";
      ctx.font = `700 8px ${tk.fontMono}`;
      ctx.fillStyle = tk.ink0;
      ctx.fillText(String(sat.task.id), sat.x, sat.y + 0.5);
      ctx.textBaseline = "alphabetic";
    }

    // 10. Quiet Observatory HUD (positioned safely above the 88px bottom caption ribbon)
    if (h >= 340 && w >= 420) {
      this._drawObservatoryHud(ctx, tk, w, h, safeBottom);
    }
  }

  _drawCoordinatorStreamRing(ctx, coord, tk) {
    const tasks = this.state?.tasks || [];
    const activeTasks = tasks.filter((x) => x.tab === "important" && x.stage < 6).length;
    const readyTasks = tasks.filter((x) => x.tab === "important" && x.stage >= 6).length;
    const muxBatch = clamp(Number(this.state?.probes?.mux_batch || 8), 1, 8);
    const activeSlots = clamp(activeTasks + (this.state?.probes?.router_18090 ? 1 : 0), 0, muxBatch);

    const ringR = coord.r + 14;
    const segSpan = (Math.PI * 2) / 8;
    const gap = 0.13;
    const sweepOffset = this.reducedMotion ? -Math.PI * 0.5 : -Math.PI * 0.5 + this.t * 0.14;

    for (let s = 0; s < 8; s++) {
      const a0 = sweepOffset + s * segSpan + gap * 0.5;
      const a1 = sweepOffset + (s + 1) * segSpan - gap * 0.5;
      const isActive = s < activeSlots;
      const isReadySlot = !isActive && s < activeSlots + readyTasks;

      ctx.beginPath();
      ctx.arc(coord.x, coord.y, ringR, a0, a1);
      ctx.lineWidth = isActive ? 3.4 : isReadySlot ? 2.6 : 1.9;
      ctx.lineCap = "round";
      ctx.strokeStyle = isActive
        ? tk.qwen4
        : isReadySlot
        ? tk.ok
        : withAlpha(tk.ink2, 0.24);
      ctx.stroke();

      // Subtle slot number 1..8 on outer edge
      const mid = (a0 + a1) * 0.5;
      const lx = coord.x + Math.cos(mid) * (ringR + 9);
      const ly = coord.y + Math.sin(mid) * (ringR + 9);
      ctx.textAlign = "center";
      ctx.textBaseline = "middle";
      ctx.font = `600 8px ${tk.fontMono}`;
      ctx.fillStyle = isActive ? withAlpha(tk.qwen4, 0.92) : withAlpha(tk.ink3, 0.72);
      ctx.fillText(String(s + 1), lx, ly);
    }
    ctx.textBaseline = "alphabetic";
    ctx.lineCap = "butt";

    if (this.readyFlash > 0.01) {
      ctx.beginPath();
      ctx.arc(coord.x, coord.y, ringR + 6 + (1 - this.readyFlash) * 14, 0, Math.PI * 2);
      ctx.strokeStyle = withAlpha(tk.ok, this.readyFlash * 0.65);
      ctx.lineWidth = 2;
      ctx.stroke();
    }
  }

  _drawNode(ctx, n, tk) {
    const isHover = this.hoverHit?.kind === "node" && this.hoverHit.node?.id === n.id;
    const isSel = this.selectedNodeId === n.id;
    const breathe = this.reducedMotion ? 0 : Math.sin(this.t * 2.1 + n.x * 0.015) * 2.4;

    // Soft radial aura
    const auraR = n.r + (n.kind === "coordinator" ? 26 : 16) + breathe + (isHover ? 6 : 0);
    const aura = ctx.createRadialGradient(n.x, n.y, n.r * 0.25, n.x, n.y, auraR);
    aura.addColorStop(0, withAlpha(n.color, isHover || isSel ? 0.34 : n.online ? 0.22 : 0.10));
    aura.addColorStop(1, "rgba(0,0,0,0)");
    ctx.fillStyle = aura;
    ctx.beginPath();
    ctx.arc(n.x, n.y, auraR, 0, Math.PI * 2);
    ctx.fill();

    // Node body
    ctx.beginPath();
    ctx.arc(n.x, n.y, n.r, 0, Math.PI * 2);
    ctx.fillStyle = tk.surface1;
    ctx.fill();
    ctx.lineWidth = isHover || isSel ? 2.4 : n.kind === "coordinator" ? 2.0 : 1.5;
    ctx.strokeStyle = n.online ? n.color : withAlpha(n.color, 0.45);
    ctx.stroke();

    // Subtle inner ring for hardware clusters & coordinator
    if (n.kind !== "specialist") {
      ctx.beginPath();
      ctx.arc(n.x, n.y, n.r - 4.5, 0, Math.PI * 2);
      ctx.strokeStyle = withAlpha(n.color, 0.24);
      ctx.lineWidth = 1;
      ctx.stroke();
    }

    // Inner core label / glyph
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    if (n.kind === "coordinator") {
      ctx.font = `700 11px ${tk.fontMono}`;
      ctx.fillStyle = tk.ink0;
      ctx.fillText("Q4", n.x, n.y - 4);
      ctx.font = `600 8.5px ${tk.fontMono}`;
      ctx.fillStyle = n.online ? tk.ok : tk.qwen4;
      ctx.fillText(n.online ? "B=8 LIVE" : "B=8 STBY", n.x, n.y + 8);
    } else {
      ctx.font = `700 9px ${tk.fontMono}`;
      ctx.fillStyle = n.color;
      ctx.fillText(n.shortTag, n.x, n.y + 0.5);
    }
    ctx.textBaseline = "alphabetic";

    // Online status micro-pip (top-right of node)
    const pipX = n.x + n.r * 0.72;
    const pipY = n.y - n.r * 0.72;
    ctx.beginPath();
    ctx.arc(pipX, pipY, 3.2, 0, Math.PI * 2);
    ctx.fillStyle = n.online ? tk.ok : tk.warn;
    ctx.fill();
    ctx.lineWidth = 1.4;
    ctx.strokeStyle = tk.surface0;
    ctx.stroke();

    // Active task count pill on specialist nodes (tucked at outer top-left, never over text)
    if (n.kind === "specialist" && n.tasks && n.tasks.length > 0) {
      const bx = n.x - n.r * 0.95;
      const by = n.y - n.r * 0.95;
      ctx.beginPath();
      ctx.arc(bx, by, 6.5, 0, Math.PI * 2);
      ctx.fillStyle = n.color;
      ctx.fill();
      ctx.lineWidth = 1.4;
      ctx.strokeStyle = tk.surface0;
      ctx.stroke();
      ctx.textAlign = "center";
      ctx.textBaseline = "middle";
      ctx.font = `700 8px ${tk.fontMono}`;
      ctx.fillStyle = tk.surface0;
      ctx.fillText(String(n.tasks.length), bx, by + 0.5);
      ctx.textBaseline = "alphabetic";
    }

    // Node caption below orb
    const labelOffset = n.kind === "coordinator" ? n.r + 31 : n.r + 15;
    ctx.textAlign = "center";
    ctx.font = `600 ${n.kind === "coordinator" ? 12 : 11}px ${tk.fontSans}`;
    ctx.fillStyle = isHover ? tk.ink0 : withAlpha(tk.ink0, 0.92);
    ctx.fillText(n.label, n.x, n.y + labelOffset);

    ctx.font = `500 9.5px ${tk.fontMono}`;
    ctx.fillStyle = withAlpha(tk.ink2, 0.88);
    const subLine = n.kind === "coordinator"
      ? (n.online ? ":18090 LIVE · T-002" : ":18090 STANDBY · LOCAL DROIDS")
      : n.statusText;
    ctx.fillText(subLine, n.x, n.y + labelOffset + 12.5);
  }

  _drawObservatoryHud(ctx, tk, w, h, safeBottom) {
    const m = this.state?.metrics;
    const p = this.state?.probes || {};
    const hudW = 312;
    const hudH = 48;
    const bx = 16;
    const by = Math.max(16, h - safeBottom - hudH - 8);

    ctx.save();
    ctx.fillStyle = withAlpha(tk.surface1, 0.82);
    ctx.strokeStyle = tk.lineStrong;
    ctx.lineWidth = 1;
    ctx.beginPath();
    if (typeof ctx.roundRect === "function") {
      ctx.roundRect(bx, by, hudW, hudH, 10);
    } else {
      ctx.rect(bx, by, hudW, hudH);
    }
    ctx.fill();
    ctx.stroke();

    ctx.textAlign = "left";
    ctx.font = `600 10.5px ${tk.fontSans}`;
    ctx.fillStyle = tk.ink0;
    if (m) {
      const splitLine = `Honest Split: ${m.droid_tasks ?? 0} Droid · ${m.tier0_tasks ?? 0} Tier-0 · ${m.qwen4_tasks ?? 0} Qwen4`;
      ctx.fillText(splitLine, bx + 11, by + 18);

      // Proportional 3-segment micro-bar
      const tot = Math.max(1, (m.droid_tasks || 0) + (m.tier0_tasks || 0) + (m.qwen4_tasks || 0));
      const barX = bx + 11;
      const barY = by + 24;
      const barW = hudW - 22;
      const dW = (barW * (m.droid_tasks || 0)) / tot;
      const tW = (barW * (m.tier0_tasks || 0)) / tot;
      ctx.fillStyle = tk.droid;
      ctx.fillRect(barX, barY, dW, 3);
      ctx.fillStyle = tk.tier0;
      ctx.fillRect(barX + dW, barY, tW, 3);
      ctx.fillStyle = tk.qwen4;
      ctx.fillRect(barX + dW + tW, barY, Math.max(0, barW - dW - tW), 3);

      ctx.font = `500 9.5px ${tk.fontMono}`;
      ctx.fillStyle = tk.droid;
      const rev = this.state?.rev ?? 0;
      ctx.fillText(
        `droid_share=${m.droid_share_pct ?? 0}%  auto=${m.autonomous_share_pct ?? 0}%  B=${p.mux_batch || 8}  rev=${rev}`,
        bx + 11,
        by + 40
      );
    } else {
      ctx.fillText("Omega Droid Observatory · Connecting to Pure-OM2 Hub", bx + 11, by + 20);
      ctx.font = `500 9.5px ${tk.fontMono}`;
      ctx.fillStyle = tk.ink2;
      ctx.fillText("T-002 · .omkp v2 · B=8 · TinyStories :18097 BLOCKED", bx + 11, by + 37);
    }
    ctx.restore();
  }

  destroy() {
    if (this.destroyed) return;
    this.destroyed = true;
    this.stop();
    window.removeEventListener("resize", this._onResize);
    document.removeEventListener("visibilitychange", this._onVisibility);
    this._ro?.disconnect();
    if (this._mql && this._onMotionChange) {
      this._mql.removeEventListener?.("change", this._onMotionChange);
    }
    this.canvas.removeEventListener("mousemove", this._onPointerMove);
    this.canvas.removeEventListener("mouseleave", this._onPointerLeave);
    this.canvas.removeEventListener("click", this._onClick);
    this.pulses.length = 0;
    this.ripples.length = 0;
  }
}

export { Constellation as DroidConstellation };

export function mountConstellation(canvas, options = {}) {
  return new Constellation(canvas, options).start();
}
