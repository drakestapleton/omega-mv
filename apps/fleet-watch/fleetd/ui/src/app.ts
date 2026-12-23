interface FleetNode {
  id: number;
  name: string;
  task: string;
  state: number;
  role: number;
  host: number;
  squad: number;
  tokens: number;
  budget: number;
  steps: number;
  cron_sec: number;
  x: number;
  y: number;
  orbit: number;
  trace: string;
  diff: string;
}

interface FleetEdge {
  from: number;
  to: number;
  kind: number;
  pulse: number;
}

interface FleetReceipt {
  id: number;
  droid: number;
  verdict: number;
  sha256: string;
  summary: string;
}

interface FleetComm {
  from: number;
  to: number;
  msg: string;
}

interface FleetSnapshot {
  tick: number;
  q36_online: number;
  mac_online: number;
  guard_blocks: number;
  guard_last_code: number;
  store: {
    raw_bytes: number;
    max_bytes: number;
    evicted_bytes: number;
    receipts: number;
  };
  rsi: {
    state: number;
    queued: number;
    threshold: number;
    gen: number;
    gb10_lock: number;
  };
  droids_mode?: boolean;
  cascade?: {
    tier: number;
    t0_runs: number;
    t1_runs: number;
    t2_runs: number;
    router_port: number;
    cpu_port: number;
    mail_port: number;
    router_up: number;
    cpu_up: number;
    mail_up: number;
    patrols: number;
    mail_inbox: number;
    mail_drafts: number;
    dna_crystals: number;
  };
  mrmoe?: {
    cycles: number;
    slice_budget: number;
    jitter: number;
    fast_1_1: number;
    med_1_4: number;
    slow_1_16: number;
    rg_fires: number;
    rg_suppressed: number;
    compacted: number;
    rotor_norm: number;
    feistel_step: number;
    feistel_undos: number;
    feistel_drift: number;
    t002_demotes: number;
    strands_sp2: number;
    cert_18098_up: number;
    trace_audits?: number;
  };
  nodes: FleetNode[];
  edges: FleetEdge[];
  memory: string[];
  gitlab?: {
    valid: number;
    pipeline_id: number;
    status: number;
    alert: number;
    urls_ok: number;
    urls_total: number;
    neg_ctrl_ok: number;
    dns_ok: number;
    tls_min_days: number;
    x86_ok: number;
    aegis_x86_ok: number;
    zenodo_delta: number;
    updated_ts: number;
    alert_cnt: number;
    recover_cnt: number;
    patrol_reads: number;
    gh_in_prs: number;
    gh_out_prs: number;
    gh_out_action: number;
    gh_sync_ok: number;
    mirror_in_sync: number;
    mirror_total: number;
    pr_alert_cnt: number;
    gh_inbound_pending?: number;
    gh_rel_missing?: number;
    rel_alert_cnt?: number;
    report_sha256: string;
  };
  receipts_list: FleetReceipt[];
  comms: FleetComm[];
}

interface Star {
  x: number;
  y: number;
  r: number;
  depth: number;
  phase: number;
  hue: string;
}

interface WarpBurst {
  x: number;
  y: number;
  born: number;
  color: string;
}

const STATE_NAMES = ['IDLE', 'THINKING', 'TOOL', 'DRAINING', 'PAUSED', 'KILLED', 'ERROR'];
const ROLE_NAMES = ['COMMAND DROID', 'ENGINEERING DROID', 'RESEARCH & MAIL DROID', 'PATROL WATCHDOG DROID', 'SHARED BLACKBOARD', 'HELIX DNA CRYSTAL', 'CRON PATROL ARRAY'];
const RSI_NAMES = ['IDLE', 'DRAINING', 'LEAKAGE', 'GB10 LOCK', 'TRAINING', 'PROMOTED'];

const canvas = document.getElementById('universe') as HTMLCanvasElement;
const ctx = canvas.getContext('2d')!;
const miniCanvas = document.getElementById('minimap') as HTMLCanvasElement;
const miniCtx = miniCanvas.getContext('2d')!;

let snapshot: FleetSnapshot | null = null;
let selectedId: number | null = null;
let hoveredId: number | null = null;
let lastGuardBlocks = -1;
let audioEnabled = false;
let audioCtx: AudioContext | null = null;

let camX = 800;
let camY = 500;
let camZoom = 1;
let dragging = false;
let dragStartX = 0;
let dragStartY = 0;
let camStartX = 0;
let camStartY = 0;

const bursts: WarpBurst[] = [];
const stars: Star[] = [];
const starHues = ['#ffffff', '#cfe8ff', '#a8d1ff', '#ffe9c4', '#d8c4ff'];
for (let i = 0; i < 460; i++) {
  stars.push({
    x: Math.random(),
    y: Math.random(),
    r: Math.random() < 0.09 ? 1.8 + Math.random() * 1.2 : 0.45 + Math.random() * 1.05,
    depth: 0.15 + Math.random() * 0.85,
    phase: Math.random() * Math.PI * 2,
    hue: starHues[i % starHues.length],
  });
}

function playTone(freq: number, dur = 0.12, type: OscillatorType = 'sine'): void {
  if (!audioEnabled) return;
  if (!audioCtx) audioCtx = new AudioContext();
  const osc = audioCtx.createOscillator();
  const gain = audioCtx.createGain();
  osc.type = type;
  osc.frequency.setValueAtTime(freq, audioCtx.currentTime);
  gain.gain.setValueAtTime(0.05, audioCtx.currentTime);
  gain.gain.exponentialRampToValueAtTime(0.0001, audioCtx.currentTime + dur);
  osc.connect(gain);
  gain.connect(audioCtx.destination);
  osc.start();
  osc.stop(audioCtx.currentTime + dur);
}

function triggerRedAlert(): void {
  const el = document.getElementById('red-alert')!;
  el.classList.remove('active');
  void el.offsetWidth;
  el.classList.add('active');
  playTone(190, 0.24, 'sawtooth');
}

function addBurst(wx: number, wy: number, color = '#38e8ff'): void {
  bursts.push({ x: wx, y: wy, born: performance.now(), color });
}

function nodePos(n: FleetNode, t: number): { wx: number; wy: number } {
  if (n.role === 0 || n.orbit === 3) return { wx: n.x, wy: n.y };
  const drift = n.state === 5 ? 0 : 7;
  return {
    wx: n.x + Math.cos(t * 0.55 + n.id * 1.3) * drift,
    wy: n.y + Math.sin(t * 0.48 + n.id * 1.7) * drift,
  };
}

function resize(): void {
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  canvas.width = Math.floor(window.innerWidth * dpr);
  canvas.height = Math.floor(window.innerHeight * dpr);
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  if (camZoom === 1 && snapshot) fitCamera();
}

function fitCamera(): void {
  camX = 800;
  camY = 500;
  const sx = (window.innerWidth - 80) / 1400;
  const sy = (window.innerHeight - 170) / 860;
  camZoom = Math.max(0.55, Math.min(1.18, Math.min(sx, sy)));
}

function worldToScreen(wx: number, wy: number): { x: number; y: number } {
  return {
    x: (wx - camX) * camZoom + window.innerWidth / 2,
    y: (wy - camY) * camZoom + window.innerHeight / 2,
  };
}

function screenToWorld(sx: number, sy: number): { x: number; y: number } {
  return {
    x: (sx - window.innerWidth / 2) / camZoom + camX,
    y: (sy - window.innerHeight / 2) / camZoom + camY,
  };
}

function nodeColor(n: FleetNode): string {
  if (n.state === 5) return '#ff4d6d';
  if (n.state === 3) return '#e066ff';
  if (n.role === 0) return '#38e8ff';
  if (n.role === 1) return n.host === 1 ? '#7aa8ff' : '#38e8ff';
  if (n.role === 2) return '#b983ff';
  if (n.role === 3) return '#34f5a8';
  if (n.role === 4) return '#5b8cff';
  if (n.role === 5) return '#e066ff';
  return '#ffcb6b';
}

function drawNebulaAndStars(t: number): void {
  const w = window.innerWidth;
  const h = window.innerHeight;
  const bg = ctx.createRadialGradient(w * 0.5, h * 0.48, 40, w * 0.5, h * 0.5, Math.max(w, h) * 0.78);
  bg.addColorStop(0, '#091126');
  bg.addColorStop(0.45, '#040814');
  bg.addColorStop(1, '#010206');
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, w, h);

  const neb1 = ctx.createRadialGradient(w * 0.76, h * 0.25, 10, w * 0.76, h * 0.25, w * 0.34);
  neb1.addColorStop(0, 'rgba(72, 118, 255, 0.09)');
  neb1.addColorStop(1, 'rgba(0, 0, 0, 0)');
  ctx.fillStyle = neb1;
  ctx.fillRect(0, 0, w, h);

  const neb2 = ctx.createRadialGradient(w * 0.76, h * 0.76, 10, w * 0.76, h * 0.76, w * 0.30);
  neb2.addColorStop(0, 'rgba(210, 72, 255, 0.08)');
  neb2.addColorStop(1, 'rgba(0, 0, 0, 0)');
  ctx.fillStyle = neb2;
  ctx.fillRect(0, 0, w, h);

  const ox = (camX - 800) * 0.04;
  const oy = (camY - 500) * 0.04;
  for (const s of stars) {
    const sx = ((s.x * w - ox * s.depth) % w + w) % w;
    const sy = ((s.y * h - oy * s.depth) % h + h) % h;
    const alpha = 0.30 + 0.65 * (0.5 + 0.5 * Math.sin(t * (0.8 + s.depth) + s.phase));
    ctx.globalAlpha = alpha;
    ctx.fillStyle = s.hue;
    ctx.beginPath();
    ctx.arc(sx, sy, s.r, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.globalAlpha = 1;
}

function drawConstellationsAndGrid(t: number): void {
  const c = worldToScreen(800, 500);
  const rings = [
    { rx: 230, ry: 195, alpha: 0.16, dash: [4, 7] },
    { rx: 390, ry: 320, alpha: 0.11, dash: [2, 10] },
    { rx: 560, ry: 440, alpha: 0.06, dash: [1, 14] },
  ];
  ctx.save();
  ctx.strokeStyle = 'rgba(95, 165, 255, 0.07)';
  ctx.lineWidth = 1;
  ctx.beginPath();
  ctx.moveTo(c.x - 640 * camZoom, c.y);
  ctx.lineTo(c.x + 640 * camZoom, c.y);
  ctx.moveTo(c.x, c.y - 470 * camZoom);
  ctx.lineTo(c.x, c.y + 470 * camZoom);
  ctx.stroke();

  for (const r of rings) {
    ctx.strokeStyle = `rgba(90, 180, 255, ${r.alpha})`;
    ctx.setLineDash(r.dash);
    ctx.beginPath();
    ctx.ellipse(c.x, c.y, r.rx * camZoom, r.ry * camZoom, 0, 0, Math.PI * 2);
    ctx.stroke();
  }
  ctx.setLineDash([]);

  // Sector labels
  const sectors = [
    { x: 310, y: 170, label: 'WATCHDOG PERIMETER' },
    { x: 1290, y: 170, label: 'BLACKBOARD CORE' },
    { x: 310, y: 845, label: 'MACBOOK ARM64 SECTOR' },
    { x: 1290, y: 845, label: 'HELIX RLVR FORGE' },
  ];
  ctx.fillStyle = 'rgba(130, 175, 240, 0.35)';
  ctx.font = `600 ${Math.max(8, Math.round(10 * camZoom))}px "SF Mono", Menlo, monospace`;
  ctx.textAlign = 'center';
  for (const sec of sectors) {
    const p = worldToScreen(sec.x, sec.y);
    ctx.fillText(sec.label, p.x, p.y);
  }

  const sweepAngle = (t * 0.35) % (Math.PI * 2);
  ctx.strokeStyle = 'rgba(56, 232, 255, 0.14)';
  ctx.lineWidth = 1.5;
  ctx.beginPath();
  ctx.moveTo(c.x, c.y);
  ctx.lineTo(c.x + Math.cos(sweepAngle) * 230 * camZoom, c.y + Math.sin(sweepAngle) * 195 * camZoom);
  ctx.stroke();
  ctx.restore();
}

function drawConduits(t: number): void {
  if (!snapshot) return;
  const byId = new Map<number, FleetNode>();
  for (const n of snapshot.nodes) byId.set(n.id, n);

  for (let i = 0; i < snapshot.edges.length; i++) {
    const e = snapshot.edges[i];
    const a = byId.get(e.from);
    const b = byId.get(e.to);
    if (!a || !b) continue;

    const wa = nodePos(a, t);
    const wb = nodePos(b, t);
    const pa = worldToScreen(wa.wx, wa.wy);
    const pb = worldToScreen(wb.wx, wb.wy);
    const mx = (pa.x + pb.x) / 2;
    const my = (pa.y + pb.y) / 2 - 26 * camZoom;

    const color =
      e.kind === 0 ? 'rgba(56, 232, 255, ' :
      e.kind === 1 ? 'rgba(91, 140, 255, ' :
      e.kind === 2 ? 'rgba(224, 102, 255, ' : 'rgba(255, 203, 107, ';

    ctx.save();
    ctx.strokeStyle = color + (e.pulse ? '0.38)' : '0.15)');
    ctx.lineWidth = (e.pulse ? 1.8 : 1.1) * Math.max(0.75, camZoom);
    ctx.beginPath();
    ctx.moveTo(pa.x, pa.y);
    ctx.quadraticCurveTo(mx, my, pb.x, pb.y);
    ctx.stroke();

    if (e.pulse || a.state === 1 || a.state === 2) {
      const p = (t * 0.44 + i * 0.23) % 1;
      const inv = 1 - p;
      const px = inv * inv * pa.x + 2 * inv * p * mx + p * p * pb.x;
      const py = inv * inv * pa.y + 2 * inv * p * my + p * p * pb.y;

      const glow = ctx.createRadialGradient(px, py, 0, px, py, 9 * camZoom);
      glow.addColorStop(0, color + '0.95)');
      glow.addColorStop(1, color + '0)');
      ctx.fillStyle = glow;
      ctx.beginPath();
      ctx.arc(px, py, 9 * camZoom, 0, Math.PI * 2);
      ctx.fill();

      ctx.fillStyle = '#ffffff';
      ctx.beginPath();
      ctx.arc(px, py, 2.2 * camZoom, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }
}

function drawBursts(now: number): void {
  for (let i = bursts.length - 1; i >= 0; i--) {
    const b = bursts[i];
    const age = (now - b.born) / 900;
    if (age >= 1) {
      bursts.splice(i, 1);
      continue;
    }
    const p = worldToScreen(b.x, b.y);
    const rad = (24 + age * 140) * camZoom;
    ctx.save();
    ctx.globalAlpha = 1 - age;
    ctx.strokeStyle = b.color;
    ctx.lineWidth = 2.5 * (1 - age);
    ctx.beginPath();
    ctx.arc(p.x, p.y, rad, 0, Math.PI * 2);
    ctx.stroke();
    ctx.restore();
  }
}

function drawShipGlyph(n: FleetNode, x: number, y: number, r: number, color: string, t: number): void {
  ctx.save();
  ctx.translate(x, y);

  const aura = ctx.createRadialGradient(0, 0, r * 0.2, 0, 0, r * 2.15);
  aura.addColorStop(0, color + '44');
  aura.addColorStop(1, color + '00');
  ctx.fillStyle = aura;
  ctx.beginPath();
  ctx.arc(0, 0, r * 2.15, 0, Math.PI * 2);
  ctx.fill();

  ctx.fillStyle = 'rgba(5, 10, 22, 0.92)';
  ctx.strokeStyle = color;
  ctx.lineWidth = n.id === selectedId ? 2.8 : 1.6;
  ctx.beginPath();
  ctx.arc(0, 0, r, 0, Math.PI * 2);
  ctx.fill();
  ctx.stroke();

  let frac = 0;
  if (n.budget > 0) frac = Math.min(1, n.tokens / n.budget);
  if (n.role === 5 && snapshot) frac = Math.min(1, snapshot.rsi.queued / Math.max(1, snapshot.rsi.threshold));
  if (frac > 0) {
    ctx.strokeStyle = color;
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.arc(0, 0, r + 5, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * frac);
    ctx.stroke();
  }

  if (n.state === 1 || n.state === 2 || n.state === 3) {
    const rot = t * (n.state === 2 ? 1.8 : 0.9);
    ctx.strokeStyle = color + '88';
    ctx.lineWidth = 1.2;
    ctx.setLineDash([6, 8]);
    ctx.beginPath();
    ctx.arc(0, 0, r + 10, rot, rot + Math.PI * 1.45);
    ctx.stroke();
    ctx.setLineDash([]);
  }

  ctx.fillStyle = color;
  ctx.strokeStyle = '#ffffff';
  ctx.lineWidth = 1;
  if (n.role === 0) {
    ctx.beginPath();
    ctx.moveTo(0, -r * 0.56);
    ctx.lineTo(r * 0.44, r * 0.36);
    ctx.lineTo(0, r * 0.14);
    ctx.lineTo(-r * 0.44, r * 0.36);
    ctx.closePath();
    ctx.fill();
    ctx.stroke();
  } else if (n.role === 1) {
    ctx.beginPath();
    ctx.moveTo(0, -r * 0.48);
    ctx.lineTo(r * 0.38, r * 0.34);
    ctx.lineTo(0, r * 0.16);
    ctx.lineTo(-r * 0.38, r * 0.34);
    ctx.closePath();
    ctx.fill();
  } else if (n.role === 2) {
    ctx.beginPath();
    ctx.moveTo(0, -r * 0.48);
    ctx.lineTo(r * 0.42, 0);
    ctx.lineTo(0, r * 0.48);
    ctx.lineTo(-r * 0.42, 0);
    ctx.closePath();
    ctx.fill();
  } else if (n.role === 3) {
    ctx.beginPath();
    for (let k = 0; k < 6; k++) {
      const a = (Math.PI / 3) * k - Math.PI / 6;
      const px = Math.cos(a) * r * 0.44;
      const py = Math.sin(a) * r * 0.44;
      if (k === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
    }
    ctx.closePath();
    ctx.fill();
  } else if (n.role === 5) {
    ctx.strokeStyle = color;
    ctx.lineWidth = 2.2;
    ctx.beginPath();
    ctx.arc(-r * 0.16, 0, r * 0.28, 0, Math.PI * 2);
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(r * 0.16, 0, r * 0.28, 0, Math.PI * 2);
    ctx.stroke();
  } else {
    ctx.beginPath();
    ctx.arc(0, 0, r * 0.30, 0, Math.PI * 2);
    ctx.fill();
  }

  ctx.fillStyle = '#f2f7ff';
  ctx.font = `700 ${Math.max(10, Math.round(11.5 * camZoom))}px "SF Mono", Menlo, monospace`;
  ctx.textAlign = 'center';
  ctx.fillText(n.name, 0, r + 22 * camZoom);

  ctx.fillStyle = '#869ec4';
  ctx.font = `500 ${Math.max(8.5, Math.round(9.5 * camZoom))}px "SF Mono", Menlo, monospace`;
  const sub = n.role === 5 && snapshot
    ? `${RSI_NAMES[snapshot.rsi.state] || 'IDLE'} • ${snapshot.rsi.queued}/${snapshot.rsi.threshold}`
    : `${STATE_NAMES[n.state] || 'IDLE'} • ${n.host === 1 ? 'MAC' : 'SPARK'}`;
  ctx.fillText(sub, 0, r + 35 * camZoom);
  ctx.restore();
}

function drawMinimap(): void {
  const mw = miniCanvas.width;
  const mh = miniCanvas.height;
  miniCtx.clearRect(0, 0, mw, mh);
  if (!snapshot) return;

  const sx = mw / 1600;
  const sy = mh / 1000;
  for (const n of snapshot.nodes) {
    miniCtx.fillStyle = nodeColor(n);
    miniCtx.beginPath();
    miniCtx.arc(n.x * sx, n.y * sy, n.id === selectedId ? 4 : 2.6, 0, Math.PI * 2);
    miniCtx.fill();
  }

  const topL = screenToWorld(0, 0);
  const botR = screenToWorld(window.innerWidth, window.innerHeight);
  miniCtx.strokeStyle = 'rgba(56, 232, 255, 0.55)';
  miniCtx.lineWidth = 1;
  miniCtx.strokeRect(topL.x * sx, topL.y * sy, (botR.x - topL.x) * sx, (botR.y - topL.y) * sy);
}

function render(ms: number): void {
  const t = ms * 0.001;
  drawNebulaAndStars(t);
  drawConstellationsAndGrid(t);
  drawConduits(t);
  drawBursts(ms);

  if (snapshot) {
    for (const n of snapshot.nodes) {
      const wp = nodePos(n, t);
      const p = worldToScreen(wp.wx, wp.wy);
      const baseR = n.role === 0 ? 34 : (n.role >= 4 ? 26 : 23);
      const r = baseR * camZoom * (n.id === hoveredId ? 1.09 : 1);
      drawShipGlyph(n, p.x, p.y, r, nodeColor(n), t);
    }
  }
  drawMinimap();
  requestAnimationFrame(render);
}

function hitTest(sx: number, sy: number): FleetNode | null {
  if (!snapshot) return null;
  const w = screenToWorld(sx, sy);
  for (let i = snapshot.nodes.length - 1; i >= 0; i--) {
    const n = snapshot.nodes[i];
    const r = n.role === 0 ? 44 : 34;
    const dx = w.x - n.x;
    const dy = w.y - n.y;
    if (dx * dx + dy * dy <= r * r) return n;
  }
  return null;
}

function showToast(msg: string, danger = false): void {
  const el = document.getElementById('toast')!;
  el.textContent = msg;
  el.className = danger ? 'toast show danger' : 'toast show';
  const live = document.getElementById('hud-live-status');
  if (live) live.textContent = msg;
  window.setTimeout(() => { el.className = danger ? 'toast danger' : 'toast'; }, 2600);
}

function syncHud(): void {
  if (!snapshot) return;
  if (lastGuardBlocks >= 0 && snapshot.guard_blocks > lastGuardBlocks) {
    triggerRedAlert();
  }
  lastGuardBlocks = snapshot.guard_blocks;

  const q36Dot = document.querySelector('#pill-q36 .dot')!;
  const q36Val = document.getElementById('val-q36')!;
  const cas = snapshot.cascade;
  if (cas && cas.router_up) {
    q36Dot.classList.add('online');
    q36Val.textContent = `T2 :${cas.router_port}`;
  } else if (cas && cas.cpu_up) {
    q36Dot.classList.add('online');
    q36Val.textContent = `T1 CPU :${cas.cpu_port}`;
  } else if (snapshot.q36_online) {
    q36Dot.classList.add('online');
    q36Val.textContent = 'ONLINE :18090';
  } else {
    q36Dot.classList.remove('online');
    q36Val.textContent = `T0 PATROL (${cas ? cas.patrols : 0})`;
  }

  const macDot = document.getElementById('dot-mac')!;
  const macVal = document.getElementById('val-mac')!;
  if (snapshot.mac_online) {
    macDot.classList.add('online');
    macVal.textContent = 'ONLINE';
  } else {
    macDot.classList.remove('online');
    macVal.textContent = 'STANDBY';
  }

  const active = snapshot.nodes.filter((n) => n.state === 1 || n.state === 2).length;
  document.getElementById('val-active')!.textContent = `${active} / ${snapshot.nodes.length}`;
  if (cas) {
    document.getElementById('val-disk')!.textContent = `${cas.mail_drafts} / ${cas.mail_inbox} inbox`;
    document.getElementById('val-rsi')!.textContent = `${cas.dna_crystals} • G${snapshot.rsi.gen} • P${cas.patrols}`;
  } else {
    const kb = Math.round(snapshot.store.raw_bytes / 1024);
    const maxMb = Math.round(snapshot.store.max_bytes / (1024 * 1024));
    document.getElementById('val-disk')!.textContent = `${kb} KB / ${maxMb} MB`;
    document.getElementById('val-rsi')!.textContent =
      `${snapshot.rsi.queued}/${snapshot.rsi.threshold} • G${snapshot.rsi.gen} • ${RSI_NAMES[snapshot.rsi.state] || 'IDLE'}`;
  }
  document.getElementById('val-receipts')!.textContent = String(snapshot.store.receipts);
  const fsVal = document.getElementById('val-forge-sync');
  const fsDot = document.getElementById('dot-forge-sync');
  const g = snapshot.gitlab;
  if (fsVal && fsDot && g) {
    if (g.valid === 1) {
      const inb = g.gh_inbound_pending ?? 0;
      const relm = g.gh_rel_missing ?? 0;
      if (relm > 0 || inb > 0) {
        fsVal.textContent = `GL ${g.urls_ok}/${g.urls_total} • PR ${g.gh_in_prs}in/${g.gh_out_prs}up • IN ${inb} • REL! ${relm}`;
      } else {
        fsVal.textContent = `GL ${g.urls_ok}/${g.urls_total} • PR ${g.gh_in_prs}in/${g.gh_out_prs}up • M ${g.mirror_in_sync}/${g.mirror_total}`;
      }
      if (g.alert === 0) {
        fsDot.classList.add('online');
      } else {
        fsDot.classList.remove('online');
      }
    } else {
      fsVal.textContent = 'SYNC INIT';
      fsDot.classList.remove('online');
    }
  }

  const commsEl = document.getElementById('comms-list')!;
  const items = snapshot.comms.slice(-5).reverse();
  const byId = new Map<number, string>();
  for (const n of snapshot.nodes) byId.set(n.id, n.name);
  commsEl.innerHTML = items.map((c) => {
    const fn = byId.get(c.from) || `#${c.from}`;
    const tn = byId.get(c.to) || `#${c.to}`;
    return `<li><span class="comms-route">${fn}→${tn}</span>${c.msg.replace(/</g, '&lt;')}</li>`;
  }).join('');

  syncDrawer();
}

function syncDrawer(): void {
  const drawer = document.getElementById('drawer')!;
  if (selectedId === null || !snapshot) {
    drawer.classList.remove('open');
    return;
  }
  const n = snapshot.nodes.find((x) => x.id === selectedId);
  if (!n) {
    drawer.classList.remove('open');
    return;
  }
  drawer.classList.add('open');
  document.getElementById('d-kicker')!.textContent = ROLE_NAMES[n.role] || 'STARFLEET UNIT';
  document.getElementById('d-name')!.textContent = n.name;

  const stEl = document.getElementById('d-status')!;
  stEl.textContent = STATE_NAMES[n.state] || 'IDLE';
  stEl.className = n.state === 5 ? 'badge killed' : n.state === 3 ? 'badge draining' : 'badge';

  document.getElementById('d-host')!.textContent = n.host === 1 ? 'MACBOOK ARM64' : 'SPARK GB10';
  document.getElementById('d-coords')!.textContent = `${n.x}, ${n.y}`;
  document.getElementById('d-task')!.textContent = n.task;
  document.getElementById('d-steps')!.textContent = String(n.steps);
  document.getElementById('d-cron')!.textContent = n.cron_sec > 0 ? `${n.cron_sec}s` : 'MANUAL';

  const budSec = document.getElementById('sec-budget')!;
  if (n.budget > 0) {
    budSec.style.display = 'flex';
    document.getElementById('d-budget-text')!.textContent = `${n.tokens.toLocaleString()} / ${n.budget.toLocaleString()}`;
    const pct = Math.min(100, Math.round((n.tokens / n.budget) * 100));
    (document.getElementById('d-budget-bar') as HTMLElement).style.width = `${pct}%`;
  } else {
    budSec.style.display = 'none';
  }

  document.getElementById('d-trace-box')!.textContent = n.trace || '(awaiting execution trace...)';
  document.getElementById('d-diff-box')!.textContent = n.diff || '(no worktree diff recorded yet)';

  const rcEl = document.getElementById('receipts-list')!;
  if (!snapshot.receipts_list.length) {
    rcEl.innerHTML = '<div class="small">No SHA-256 receipts yet. Run a guarded worktree command or dispatch a mission.</div>';
  } else {
    rcEl.innerHTML = snapshot.receipts_list.slice().reverse().map((r) => {
      const vTag = r.verdict === 1 ? 'APPROVED → RLVR' : r.verdict === 2 ? 'REJECTED' : 'PENDING';
      return `<div class="receipt-card">
        <div class="section-row"><span class="badge mono">#${r.id} • UNIT ${r.droid}</span><span class="badge">${vTag}</span></div>
        <div class="receipt-sha">SHA-256 ${r.sha256}</div>
        <div class="receipt-sum">${r.summary.replace(/</g, '&lt;')}</div>
        <div class="receipt-actions">
          <button class="btn-ok" data-rc="${r.id}" data-v="1">👍 Harvest to RLVR</button>
          <button class="btn-danger" data-rc="${r.id}" data-v="2">👎 Reject</button>
        </div>
      </div>`;
    }).join('');
    rcEl.querySelectorAll('button[data-rc]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const rid = (btn as HTMLElement).dataset.rc;
        const v = (btn as HTMLElement).dataset.v;
        if (await postText('/api/v1/receipts/verdict', `${rid} ${v}`)) {
          playTone(v === '1' ? 660 : 280, 0.14);
          showToast(v === '1' ? `Receipt #${rid} distilled into Helix RLVR queue` : `Receipt #${rid} rejected`);
        }
      });
    });
  }

  const stagesEl = document.getElementById('rsi-stages')!;
  stagesEl.innerHTML = RSI_NAMES.map((name, idx) =>
    `<div class="rsi-chip ${snapshot!.rsi.state === idx ? 'active' : ''}">${name}</div>`
  ).join('');

  const mrEl = document.getElementById('mrmoe-grid');
  if (mrEl) {
    const mr = snapshot.mrmoe;
    if (!mr) {
      mrEl.innerHTML = '<div class="mrmoe-chip">MR-MoE<strong>STANDBY</strong></div>';
    } else {
      mrEl.innerHTML = [
        `<div class="mrmoe-chip">ASYNC SLICES (0% JITTER)<strong>1:1 ${mr.fast_1_1} · 1:4 ${mr.med_1_4} · 1:16 ${mr.slow_1_16}</strong></div>`,
        `<div class="mrmoe-chip">RG SURPRISE / SUPPRESSED<strong>${mr.rg_fires} fires · ${mr.rg_suppressed} skipped</strong></div>`,
        `<div class="mrmoe-chip">OM4 ROTOR NORM / COMPACT<strong>‖v‖²=${mr.rotor_norm} · ${mr.compacted}/128</strong></div>`,
        `<div class="mrmoe-chip">FEISTEL UNDO (0-DRIFT)<strong>step ${mr.feistel_step} · ${mr.feistel_undos} undo · drift ${mr.feistel_drift}</strong></div>`,
        `<div class="mrmoe-chip">OLLMSP02 .SP2 STRANDS<strong>${mr.strands_sp2} verified crystals</strong></div>`,
        `<div class="mrmoe-chip">TIER-1 :18098 .OMCH6<strong>${mr.cert_18098_up ? 'ONLINE (CERT6)' : 'STANDBY'} · T-002 ${mr.t002_demotes}</strong></div>`,
      ].join('');
    }
  }

  const memEl = document.getElementById('memory-list')!;
  memEl.innerHTML = snapshot.memory.map((m) => `<li>${m.replace(/</g, '&lt;')}</li>`).join('');
}

function applySnapshot(next: FleetSnapshot): void {
  const first = snapshot === null;
  snapshot = next;
  if (first) fitCamera();
  syncHud();
}

async function fetchGraph(): Promise<void> {
  try {
    const res = await fetch('/api/v1/graph');
    if (!res.ok) return;
    applySnapshot((await res.json()) as FleetSnapshot);
  } catch {
    // retry on reconnect
  }
}

function connectSSE(): void {
  const badge = document.getElementById('sse-badge')!;
  const es = new EventSource('/api/v1/events');
  es.onopen = () => { badge.textContent = 'SSE LIVE'; };
  es.onmessage = (ev) => {
    try {
      applySnapshot(JSON.parse(ev.data) as FleetSnapshot);
      badge.textContent = 'SSE LIVE';
    } catch {
      // ignore malformed frame
    }
  };
  es.onerror = () => {
    badge.textContent = 'SSE RETRY';
    es.close();
    window.setTimeout(connectSSE, 3000);
  };
}

async function postText(path: string, body: string): Promise<boolean> {
  const res = await fetch(path, { method: 'POST', body });
  if (res.status === 403) {
    triggerRedAlert();
    showToast('GUARDRAIL BLOCKED — forbidden path, secret, force-push, or unauthorized GPU op', true);
    return false;
  }
  if (res.ok) {
    applySnapshot((await res.json()) as FleetSnapshot);
    return true;
  }
  return false;
}

// Drawer Tabs
document.querySelectorAll('#drawer-tabs .tab-btn').forEach((btn) => {
  btn.addEventListener('click', () => {
    const target = (btn as HTMLElement).dataset.tab!;
    document.querySelectorAll('#drawer-tabs .tab-btn').forEach((b) => b.classList.remove('active'));
    document.querySelectorAll('.tab-pane').forEach((p) => p.classList.remove('active'));
    btn.classList.add('active');
    document.getElementById(`tab-${target}`)!.classList.add('active');
  });
});

// Canvas & Minimap interactions
canvas.addEventListener('mousedown', (e) => {
  dragging = true;
  dragStartX = e.clientX;
  dragStartY = e.clientY;
  camStartX = camX;
  camStartY = camY;
});

window.addEventListener('mousemove', (e) => {
  if (dragging) {
    camX = camStartX - (e.clientX - dragStartX) / camZoom;
    camY = camStartY - (e.clientY - dragStartY) / camZoom;
    return;
  }
  const hit = hitTest(e.clientX, e.clientY);
  hoveredId = hit ? hit.id : null;
  canvas.style.cursor = hit ? 'pointer' : 'grab';
});

window.addEventListener('mouseup', (e) => {
  if (!dragging) return;
  const dist = Math.hypot(e.clientX - dragStartX, e.clientY - dragStartY);
  dragging = false;
  if (dist < 5) {
    const hit = hitTest(e.clientX, e.clientY);
    selectedId = hit ? hit.id : null;
    if (hit) playTone(520, 0.08);
    syncDrawer();
  }
});

canvas.addEventListener('wheel', (e) => {
  e.preventDefault();
  const factor = e.deltaY < 0 ? 1.09 : 0.92;
  camZoom = Math.max(0.45, Math.min(2.2, camZoom * factor));
}, { passive: false });

miniCanvas.addEventListener('click', (e) => {
  const r = miniCanvas.getBoundingClientRect();
  camX = ((e.clientX - r.left) / r.width) * 1600;
  camY = ((e.clientY - r.top) / r.height) * 1000;
});

// HUD & Modals
document.getElementById('btn-close-drawer')!.addEventListener('click', () => { selectedId = null; syncDrawer(); });
document.getElementById('btn-reset-view')!.addEventListener('click', () => fitCamera());
document.getElementById('btn-audio')!.addEventListener('click', (e) => {
  audioEnabled = !audioEnabled;
  const btn = e.currentTarget as HTMLElement;
  btn.setAttribute('aria-pressed', audioEnabled ? 'true' : 'false');
  if (audioEnabled) playTone(587, 0.1);
  showToast(audioEnabled ? 'Soundscape audio enabled' : 'Soundscape audio muted');
});

// Toolbar roving-tabindex fallback when native focusgroup is unsupported
if (!('focusGroup' in HTMLElement.prototype)) {
  const bar = document.querySelector<HTMLElement>('[role="toolbar"]');
  if (bar) {
    const items = Array.from(bar.querySelectorAll<HTMLButtonElement>('button'));
    items.forEach((b, i) => { b.tabIndex = i === 0 ? 0 : -1; });
    bar.addEventListener('focusin', (ev) => {
      const target = ev.target as HTMLButtonElement;
      if (items.includes(target)) {
        items.forEach((b) => { b.tabIndex = b === target ? 0 : -1; });
      }
    });
    bar.addEventListener('keydown', (ev) => {
      const cur = items.indexOf(document.activeElement as HTMLButtonElement);
      if (cur < 0) return;
      const rtl = getComputedStyle(bar).direction === 'rtl';
      let next = -1;
      if (ev.key === 'ArrowRight') next = (cur + (rtl ? -1 : 1) + items.length) % items.length;
      else if (ev.key === 'ArrowLeft') next = (cur + (rtl ? 1 : -1) + items.length) % items.length;
      else if (ev.key === 'Home') next = 0;
      else if (ev.key === 'End') next = items.length - 1;
      if (next >= 0) {
        ev.preventDefault();
        items[next].focus();
      }
    });
  }
}

const launchModal = document.getElementById('launch-modal')!;
document.getElementById('btn-launch-open')!.addEventListener('click', () => launchModal.classList.add('open'));
document.getElementById('btn-launch-close')!.addEventListener('click', () => launchModal.classList.remove('open'));
document.getElementById('btn-launch-cancel')!.addEventListener('click', () => launchModal.classList.remove('open'));

document.getElementById('launch-form')!.addEventListener('submit', async (e) => {
  e.preventDefault();
  const name = (document.getElementById('l-name') as HTMLInputElement).value.trim().replace(/\|/g, '-');
  const role = (document.getElementById('l-role') as HTMLSelectElement).value;
  const host = (document.getElementById('l-host') as HTMLSelectElement).value;
  const cron = (document.getElementById('l-cron') as HTMLSelectElement).value;
  const task = (document.getElementById('l-task') as HTMLInputElement).value.trim();
  const squad = role === '1' ? '1' : role === '2' ? '2' : '3';
  const payload = `${role} ${host} ${squad} 65536 ${cron} ${name}|${task}`;
  if (await postText('/api/v1/droids/spawn', payload)) {
    launchModal.classList.remove('open');
    const newest = snapshot?.nodes[snapshot.nodes.length - 1];
    if (newest) {
      addBurst(newest.x, newest.y, '#38e8ff');
      selectedId = newest.id;
      syncDrawer();
    }
    playTone(740, 0.16);
    showToast(`${name} warped into Starfleet orbit`);
  }
});

// ⌘K Jump Palette
const jumpModal = document.getElementById('jump-modal')!;
const jumpInput = document.getElementById('jump-input') as HTMLInputElement;
const jumpList = document.getElementById('jump-list')!;

function renderJumpList(q: string): void {
  if (!snapshot) return;
  const needle = q.toLowerCase();
  const matches = snapshot.nodes.filter((n) => n.name.toLowerCase().includes(needle) || n.task.toLowerCase().includes(needle));
  jumpList.innerHTML = matches.map((n) =>
    `<li data-jid="${n.id}"><span><strong>${n.name}</strong> — <span class="small">${n.task.slice(0, 46)}</span></span><span class="badge mono">${STATE_NAMES[n.state] || 'IDLE'}</span></li>`
  ).join('');
  jumpList.querySelectorAll('li[data-jid]').forEach((li) => {
    li.addEventListener('click', () => {
      const id = Number((li as HTMLElement).dataset.jid);
      const node = snapshot?.nodes.find((x) => x.id === id);
      if (node) {
        camX = node.x;
        camY = node.y;
        selectedId = node.id;
        addBurst(node.x, node.y, '#ffcb6b');
        syncDrawer();
      }
      jumpModal.classList.remove('open');
    });
  });
}

function openJump(): void {
  jumpModal.classList.add('open');
  jumpInput.value = '';
  renderJumpList('');
  jumpInput.focus();
}

document.getElementById('btn-jump-open')!.addEventListener('click', openJump);
document.getElementById('btn-jump-close')!.addEventListener('click', () => jumpModal.classList.remove('open'));
jumpInput.addEventListener('input', () => renderJumpList(jumpInput.value));

window.addEventListener('keydown', (e) => {
  if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
    e.preventDefault();
    openJump();
  } else if (e.key === 'Escape') {
    launchModal.classList.remove('open');
    jumpModal.classList.remove('open');
  }
});

document.getElementById('btn-mrmoe-cycle')?.addEventListener('click', async () => {
  if (await postText('/api/v1/droids/mrmoe-cycle', '1')) {
    playTone(680, 0.12);
    const c = snapshot?.mrmoe?.cycles ?? 1;
    showToast(`MR-MoE async 1:1/1:4/1:16 cycle #${c} complete (0% jitter, OM4 rotor + Feistel sealed)`);
  }
});

document.getElementById('btn-feistel-undo')?.addEventListener('click', async () => {
  if (await postText('/api/v1/droids/feistel-undo', '1')) {
    playTone(440, 0.12);
    const u = snapshot?.mrmoe?.feistel_undos ?? 0;
    showToast(`Bit-exact Feistel undo #${u} restored (0 ULP drift)`);
  }
});

document.getElementById('btn-trace-audit')?.addEventListener('click', async () => {
  if (await postText('/api/v1/droids/trace-audit', '1')) {
    playTone(720, 0.12);
    const ta = snapshot?.mrmoe?.trace_audits ?? 1;
    showToast(`omega-trace audit #${ta} passed (pipe_rc4, k=16 shuffle, DROP, MDC & Hall)`);
  }
});

document.getElementById('pill-forge-sync')?.addEventListener('click', async () => {
  const res = await fetch('/api/v1/gitlab/status');
  if (!res.ok) return;
  const g = await res.json();
  showToast(`PID ${g.pipeline_id} | TLS min ${g.tls_min_days}d | x86=${g.x86_ok} aegis=${g.aegis_x86_ok} | PR action=${g.gh_out_action} | Zenodo lag=${g.zenodo_delta}`);
});
document.getElementById('btn-patrol')?.addEventListener('click', async () => {
  if (await postText('/api/v1/droids/patrol', '1')) {
    playTone(580, 0.12);
    showToast('Autonomous droid patrol executed (Tier-0 deterministic audit)');
  }
});

document.getElementById('btn-mail-triage')?.addEventListener('click', async () => {
  if (await postText('/api/v1/droids/mail-triage', '1')) {
    playTone(620, 0.12);
    showToast('spark-mail inbox triaged → safe reply drafts written locally');
  }
});

document.getElementById('btn-harvest')!.addEventListener('click', async () => {
  if (await postText('/api/v1/rsi/harvest', '1')) {
    playTone(640, 0.12);
    showToast('Verified trajectory harvested → Helix RLVR queue updated');
  }
});

document.getElementById('btn-rsi-step')!.addEventListener('click', async () => {
  if (await postText('/api/v1/droids/crystallize', '1')) {
    playTone(480, 0.14);
    showToast(`Closed-loop DNA crystal advanced → G${snapshot?.rsi.gen ?? 1}`);
  }
});

document.getElementById('btn-kill')!.addEventListener('click', async () => {
  if (selectedId === null) return;
  if (await postText('/api/v1/droids/kill', String(selectedId))) {
    showToast(`Unit #${selectedId} halted`);
  }
});

document.getElementById('btn-resume')!.addEventListener('click', async () => {
  if (selectedId === null) return;
  if (await postText('/api/v1/droids/resume', String(selectedId))) {
    showToast(`Unit #${selectedId} resumed`);
  }
});

document.getElementById('steer-form')!.addEventListener('submit', async (e) => {
  e.preventDefault();
  if (selectedId === null) return;
  const input = document.getElementById('steer-input') as HTMLInputElement;
  const text = input.value.trim();
  if (!text) return;
  if (await postText('/api/v1/droids/steer', `${selectedId} ${text}`)) {
    input.value = '';
    const n = snapshot?.nodes.find((x) => x.id === selectedId);
    if (n) addBurst(n.x, n.y, '#38e8ff');
    showToast(`Mid-flight directive transmitted to Unit #${selectedId}`);
  }
});

document.getElementById('exec-form')!.addEventListener('submit', async (e) => {
  e.preventDefault();
  if (selectedId === null) return;
  const input = document.getElementById('exec-input') as HTMLInputElement;
  const cmd = input.value.trim();
  if (!cmd) return;
  if (await postText('/api/v1/droids/exec', `${selectedId} ${cmd}`)) {
    input.value = '';
    playTone(540, 0.12);
    showToast(`Guarded worktree exec completed + SHA-256 receipt recorded`);
  }
});

document.getElementById('mission-form')!.addEventListener('submit', async (e) => {
  e.preventDefault();
  const input = document.getElementById('mission-input') as HTMLInputElement;
  const text = input.value.trim();
  if (!text) return;
  if (await postText('/api/v1/missions', text)) {
    input.value = '';
    addBurst(800, 500, '#38e8ff');
    playTone(620, 0.14);
    showToast('Directive dispatched to VANGUARD-0 & Alpha Squadron');
  }
});

window.addEventListener('resize', resize);
resize();
fetchGraph();
connectSSE();
requestAnimationFrame(render);
