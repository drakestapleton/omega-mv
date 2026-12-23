// cockpit/ui/panels.mjs
// Omega Studio Everyday Driver panels: Live Agent Trace, Droids & Fleet,
// Train & Helix, Omega Loom & Mind4D, and Cortex & Models.
// Pure vanilla ESM, zero dependencies, zero trackers, zero external CDNs.

import { esc } from "/tasks.mjs";

// ---------------- Shared safe helpers ----------------

export function formatElapsed(ms) {
  const total = Math.max(0, Math.floor((Number(ms) || 0) / 1000));
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${String(m).padStart(2, "0")}:${String(s).padStart(2, "0")}`;
}

export function formatNum(v) {
  const n = Number(v);
  if (!Number.isFinite(n)) return String(v ?? "0");
  if (Math.abs(n) >= 1_000_000) return `${(n / 1_000_000).toFixed(2)}M`;
  if (Math.abs(n) >= 10_000) return `${(n / 1_000).toFixed(1)}K`;
  return n.toLocaleString("en-US");
}

export function formatCtx(tokens) {
  const n = Number(tokens) || 0;
  if (n >= 1024) return `${Math.round(n / 1024)}K ctx`;
  return n > 0 ? `${n} ctx` : "ctx ?";
}

export function formatBytes(bytes) {
  const b = Number(bytes) || 0;
  if (b >= 1_048_576) return `${(b / 1_048_576).toFixed(1)} MB`;
  if (b >= 1024) return `${(b / 1024).toFixed(1)} KB`;
  return `${b} B`;
}

export function shortPath(p) {
  const s = String(p || "");
  if (!s) return "";
  const home = s.replace(/^\/(?:Users|home)\/[^/]+/, "~");
  return home.length > 44 ? "..." + home.slice(-41) : home;
}

export function toolCategory(toolName) {
  const n = String(toolName || "").toLowerCase();
  if (/web|fetch|search_web|url|http|duck|browse/.test(n)) return { key: "web", label: "Web" };
  if (/read|write|edit|file|patch|ls|dir|stat|cat|create|mkdir|rm/.test(n)) return { key: "files", label: "Files" };
  if (/grep|find|search|glob|index|symbol|cortex/.test(n)) return { key: "search", label: "Search" };
  if (/git|diff|commit|branch|status|log|worktree/.test(n)) return { key: "git", label: "Git" };
  if (/omc|omega|inspector|evp|omev|seed|lean|verify|audit/.test(n)) return { key: "omega", label: "Omega" };
  if (/train|helix|loom|artisan|spcryst|spweval|rsi|strand|crystallize/.test(n)) return { key: "train", label: "Train/Loom" };
  if (/sh|bash|exec|cmd|shell|run|proc|test/.test(n)) return { key: "shell", label: "Shell" };
  return { key: "shell", label: "Tool" };
}

export function modelBadgeInfo(m) {
  if (!m) return { label: "GPU", cls: "chip-info" };
  const target = String(m.target || "").toLowerCase();
  const owned = String(m.owned_by || "").toLowerCase();
  const id = String(m.id || "").toLowerCase();
  const isCpu = target === "cpu" || owned.includes("cpu") || id.includes("15.8m");
  if (isCpu) return { label: "CPU", cls: "chip-tier0" };
  if (m.warm === true || m.loaded === true || m.active === true) return { label: "GPU warm", cls: "chip-ok" };
  return { label: "GPU", cls: "chip-qwen4" };
}

export function normalizeModelsList(payload) {
  if (!payload) return [];
  if (Array.isArray(payload.models)) return payload.models;
  if (Array.isArray(payload.data)) return payload.data;
  if (Array.isArray(payload)) return payload;
  return [];
}

// Lightweight safe markdown renderer: ALWAYS escapes HTML first, zero raw HTML injection.
export function safeMarkdown(raw) {
  const src = String(raw ?? "");
  if (!src) return "";
  const parts = src.split(/```/);
  let out = "";
  for (let i = 0; i < parts.length; i++) {
    if (i % 2 === 1) {
      const block = parts[i];
      const nl = block.indexOf("\n");
      const lang = nl >= 0 ? block.slice(0, nl).trim().slice(0, 24) : "";
      const code = nl >= 0 ? block.slice(nl + 1) : block;
      out += `<pre class="md-pre">${lang ? `<span class="md-lang">${esc(lang)}</span>` : ""}<code>${esc(code.replace(/\n$/, ""))}</code></pre>`;
    } else {
      const lines = parts[i].split("\n");
      let inList = false;
      for (const line of lines) {
        const bullet = line.match(/^\s*[-*]\s+(.*)$/);
        if (bullet) {
          if (!inList) { out += `<ul class="md-list">`; inList = true; }
          out += `<li>${inlineMd(bullet[1])}</li>`;
          continue;
        }
        if (inList) { out += `</ul>`; inList = false; }
        const h = line.match(/^(#{1,3})\s+(.*)$/);
        if (h) {
          out += `<div class="md-h md-h${h[1].length}">${inlineMd(h[2])}</div>`;
        } else if (!line.trim()) {
          out += `<div class="md-gap"></div>`;
        } else {
          out += `<p class="md-p">${inlineMd(line)}</p>`;
        }
      }
      if (inList) out += `</ul>`;
    }
  }
  return out;
}

function inlineMd(s) {
  let out = esc(s);
  out = out.replace(/`([^`\n]+)`/g, (_, c) => `<code class="md-code">${c}</code>`);
  out = out.replace(/\*\*([^*\n]+)\*\*/g, (_, b) => `<strong>${b}</strong>`);
  return out;
}

function parseTraceEvents(events) {
  const res = { start: null, turns: 0, steps: [], tools: [], thinks: [], logs: [], answer: "", done: null };
  const openTools = new Map();
  const list = Array.isArray(events) ? events : [];
  for (let i = 0; i < list.length; i++) {
    const ev = list[i];
    if (!ev || typeof ev !== "object") continue;
    const type = String(ev.ev || "");
    if (type === "start") res.start = ev;
    else if (type === "turn") res.turns = Math.max(res.turns, Number(ev.n) || res.turns + 1);
    else if (type === "steps" && Array.isArray(ev.items)) res.steps = ev.items;
    else if (type === "think") res.thinks.push({ n: ev.n || 0, text: String(ev.text || "") });
    else if (type === "log") res.logs.push(String(ev.text || ""));
    else if (type === "answer") res.answer = String(ev.text || "");
    else if (type === "done") res.done = ev;
    else if (type === "tool_start") {
      const idx = res.tools.length;
      const entry = { idx, key: `${idx}:${ev.n || 0}:${ev.tool || "tool"}`, n: Number(ev.n) || 0, tool: String(ev.tool || "tool"), args: String(ev.args || ""), out: "", ms: null, ok: null, finished: false };
      res.tools.push(entry);
      const qKey = `${ev.n || 0}:${entry.tool}`;
      if (!openTools.has(qKey)) openTools.set(qKey, []);
      openTools.get(qKey).push(entry);
    } else if (type === "tool_end") {
      const tName = String(ev.tool || "tool");
      const qKey = `${ev.n || 0}:${tName}`;
      const q = openTools.get(qKey);
      let entry = q && q.length ? q.shift() : null;
      if (!entry) {
        for (let j = res.tools.length - 1; j >= 0; j--) {
          if (!res.tools[j].finished && res.tools[j].tool === tName) { entry = res.tools[j]; break; }
        }
      }
      if (!entry) {
        entry = { idx: res.tools.length, key: `${res.tools.length}:${ev.n || 0}:${tName}`, n: Number(ev.n) || 0, tool: tName, args: "", out: "", ms: null, ok: null, finished: false };
        res.tools.push(entry);
      }
      entry.ok = ev.ok === 1 || ev.ok === true;
      entry.ms = ev.ms != null ? Number(ev.ms) : null;
      entry.out = String(ev.out || "");
      entry.finished = true;
    }
  }
  return res;
}

// ---------------- View 1: Live Agent Stage ----------------

export class AgentTracePanel {
  constructor(hostEl, { onCancel, onReply, onNewPrompt }) {
    this.hostEl = hostEl;
    this.onCancel = onCancel;
    this.onReply = onReply;
    this.onNewPrompt = onNewPrompt;
    this.task = null;
    this.trace = null;
    this.openTools = new Set();
    this.thinkOpen = false;
    this.userScrolledUp = false;
    this.startMs = 0;
    this.timer = 0;
    this.lastSig = "";
    this.hostEl.innerHTML = "";
  }

  setTask(task, trace) {
    const switched = this.task?.id !== task?.id;
    this.task = task || null;
    this.trace = trace || null;
    if (switched) {
      this.openTools.clear();
      this.thinkOpen = false;
      this.userScrolledUp = false;
      this.lastSig = "";
      const parsed = parseTraceEvents(trace?.events);
      this.startMs = Number(parsed.start?.ts) || (trace?.running ? Date.now() : 0);
    } else if (!this.startMs) {
      const parsed = parseTraceEvents(trace?.events);
      if (parsed.start?.ts) this.startMs = Number(parsed.start.ts);
    }
    this._syncTimer();
    this.render();
  }

  _syncTimer() {
    const running = Boolean(this.trace?.running);
    if (running && !this.timer) {
      if (!this.startMs) this.startMs = Date.now();
      this.timer = setInterval(() => {
        const el = this.hostEl.querySelector("#ag-elapsed");
        if (el) el.textContent = formatElapsed(Date.now() - this.startMs);
      }, 1000);
    } else if (!running && this.timer) {
      clearInterval(this.timer);
      this.timer = 0;
    }
  }

  destroy() {
    if (this.timer) { clearInterval(this.timer); this.timer = 0; }
  }

  render() {
    if (!this.task) {
      this.hostEl.innerHTML = `
        <div class="panel-wrap agent-empty">
          <div class="agent-empty-card">
            <div class="agent-empty-kicker">Everyday Driver</div>
            <h2>Ask the agent, run a train job, or inspect Loom live</h2>
            <p>Type a prompt in the composer below or add a task on the right. Every file read, shell command, web fetch, log line, and final answer streams straight onto this stage.</p>
            <div class="agent-empty-actions">
              <button type="button" class="btn btn-primary" data-quick="Summarize the current repo status and list recent commits">Check repo status</button>
              <button type="button" class="btn btn-quiet" data-quick="Search the web for latest DGX Spark GB10 specifications">Try live web search</button>
              <button type="button" class="btn btn-quiet" data-quick="Read README.md and explain what this repository unlocks">Read README</button>
            </div>
          </div>
        </div>`;
      this.hostEl.querySelectorAll("[data-quick]").forEach((btn) => {
        btn.onclick = () => this.onNewPrompt?.(btn.dataset.quick);
      });
      return;
    }

    const t = this.task;
    const tr = this.trace || { events: [], running: false, pid: 0 };
    const evs = Array.isArray(tr.events) ? tr.events : [];
    const parsed = parseTraceEvents(evs);
    const running = Boolean(tr.running);
    const kind = String(parsed.start?.kind || t.kind || "agent").toLowerCase();
    const model = String(parsed.start?.model || t.model || "qwen4-35b-a3b-nvfp4");
    const cwd = String(parsed.start?.cwd || t.cwd || "");
    const webOn = parsed.start ? (parsed.start.web === 1 || parsed.start.web === true) : (t.web_enabled !== false);
    const mode = String(parsed.start?.mode || t.mode || "yolo");
    const elapsedText = this.startMs
      ? formatElapsed((running ? Date.now() : (Number(parsed.done?.ts) || Date.now())) - this.startMs)
      : "00:00";

    const sig = JSON.stringify({
      id: t.id, title: t.title, running, n: evs.length, kind, model, cwd, webOn, mode,
      done: parsed.done, ansLen: parsed.answer.length, logLen: parsed.logs.length
    });
    if (sig === this.lastSig && this.hostEl.querySelector(".agent-shell")) return;
    this.lastSig = sig;

    const scrollHost = this.hostEl.querySelector("#ag-scroll");
    const prevTop = scrollHost ? scrollHost.scrollTop : 0;
    const replyEl = this.hostEl.querySelector("#ag-reply-input");
    const keepReply = replyEl ? { v: replyEl.value, f: document.activeElement === replyEl } : null;

    const stepsHtml = parsed.steps.length ? `
      <section class="ag-card">
        <div class="ag-card-head"><span>Steps</span><span class="tnum">${parsed.steps.filter((s) => s.status === "done").length}/${parsed.steps.length}</span></div>
        <ol class="ag-steps">
          ${parsed.steps.map((s) => {
            const st = String(s.status || "pending").toLowerCase();
            const icon = st === "done" ? "OK" : st === "failed" ? "!" : st === "in_progress" ? "..." : st === "skipped" ? "-" : "";
            return `<li class="ag-step st-${esc(st)}"><span class="ag-step-dot">${icon}</span><span>${esc(s.title || "")}</span><span class="ag-step-tag">${esc(st.replaceAll("_", " "))}</span></li>`;
          }).join("")}
        </ol>
      </section>` : "";

    const thinkHtml = parsed.thinks.length ? `
      <section class="ag-card">
        <button type="button" class="ag-collapse-btn" id="ag-think-toggle" aria-expanded="${this.thinkOpen}">
          <span class="ag-chev">${this.thinkOpen ? "v" : ">"}</span>
          <span>Thinking</span>
          <span class="chip chip-muted tnum">${parsed.thinks.length}</span>
        </button>
        <div class="ag-think-body${this.thinkOpen ? "" : " hidden"}" id="ag-think-body">
          ${parsed.thinks.map((th) => `<div class="ag-think-item"><span class="mono ag-turn">T${esc(th.n)}</span><pre>${esc(th.text)}</pre></div>`).join("")}
        </div>
      </section>` : "";

    const toolsHtml = parsed.tools.length ? `
      <section class="ag-tools">
        <div class="ag-section-label">Tool calls <span class="tnum">${parsed.tools.length}</span></div>
        ${parsed.tools.map((tc) => {
          const cat = toolCategory(tc.tool);
          const isOpen = this.openTools.has(tc.key) || (!tc.finished && running);
          const statusChip = !tc.finished
            ? `<span class="chip chip-info">running</span>`
            : tc.ok ? `<span class="chip chip-ok">ok</span>` : `<span class="chip chip-err">failed</span>`;
          const msChip = tc.ms != null ? `<span class="ag-ms tnum">${esc(tc.ms)} ms</span>` : "";
          return `
            <div class="ag-tool${isOpen ? " is-open" : ""}" data-tool-key="${esc(tc.key)}">
              <button type="button" class="ag-tool-head" data-toggle-tool="${esc(tc.key)}" aria-expanded="${isOpen}">
                <span class="ag-chev">${isOpen ? "v" : ">"}</span>
                <span class="cat-badge cat-${esc(cat.key)}">${esc(cat.label)}</span>
                <span class="ag-tool-name mono">${esc(tc.tool)}</span>
                <span class="ag-tool-preview mono">${esc(tc.args.slice(0, 80))}</span>
                ${msChip}
                ${statusChip}
              </button>
              <div class="ag-tool-body${isOpen ? "" : " hidden"}">
                ${tc.args ? `<div class="ag-tool-block"><div class="ag-sub-k">Arguments</div><pre class="ag-pre">${esc(tc.args)}</pre></div>` : ""}
                ${tc.finished || tc.out ? `<div class="ag-tool-block"><div class="ag-sub-k">Output</div><pre class="ag-pre">${esc(tc.out || "(empty)")}</pre></div>` : `<div class="ag-tool-block ag-muted">Waiting for tool result...</div>`}
              </div>
            </div>`;
        }).join("")}
      </section>` : "";

    const logsHtml = parsed.logs.length ? `
      <section class="ag-card">
        <div class="ag-card-head"><span>Live output log</span><span class="tnum">${parsed.logs.length} lines</span></div>
        <pre class="ag-log" id="ag-log-box">${esc(parsed.logs.join("\n"))}</pre>
      </section>` : "";

    const answerHtml = parsed.answer ? `
      <section class="ag-card ag-answer">
        <div class="ag-card-head"><span>Final answer</span>${parsed.turns ? `<span class="chip chip-muted tnum">${parsed.turns} turn${parsed.turns === 1 ? "" : "s"}</span>` : ""}</div>
        <div class="ag-md">${safeMarkdown(parsed.answer)}</div>
      </section>` : "";

    let statusBanner = "";
    if (running) {
      statusBanner = `<div class="ag-banner is-running"><span class="dot dot-live"></span><span>Streaming live trace...</span><span class="tnum">PID ${esc(tr.pid || "?")}</span></div>`;
    } else if (parsed.done) {
      const ok = parsed.done.ok === 1 || parsed.done.ok === true;
      const reason = String(parsed.done.reason || (ok ? "completed" : "error"));
      statusBanner = `<div class="ag-banner ${ok ? "is-ok" : "is-err"}"><span>${ok ? "Completed" : "Stopped"}: ${esc(reason)}</span><span class="tnum">${esc(parsed.done.turns ?? parsed.turns)} turn${Number(parsed.done.turns ?? parsed.turns) === 1 ? "" : "s"}</span></div>`;
    } else if (!evs.length) {
      statusBanner = `<div class="ag-banner is-idle"><span>Waiting for first trace event...</span></div>`;
    }

    const kindCls = kind === "train" ? "chip-qwen4" : kind === "loom" ? "chip-tier0" : "chip-droid";

    this.hostEl.innerHTML = `
      <div class="agent-shell">
        <header class="ag-head">
          <div class="ag-head-top">
            <span class="chip ${kindCls}">${esc(kind)}</span>
            <h2 class="ag-title" title="${esc(t.title)}">${esc(t.title || `Task #${t.id}`)}</h2>
            <span class="ag-elapsed mono tnum" id="ag-elapsed">${elapsedText}</span>
            ${running ? `<button type="button" class="btn btn-danger" id="ag-cancel">Stop</button>` : ""}
          </div>
          <div class="ag-meta">
            <span class="chip chip-muted mono" title="Model">${esc(model)}</span>
            ${cwd ? `<span class="chip chip-muted mono" title="${esc(cwd)}">${esc(shortPath(cwd))}</span>` : ""}
            <span class="chip ${webOn ? "chip-ok" : "chip-muted"}">Web ${webOn ? "ON" : "OFF"}</span>
            <span class="chip chip-muted">${esc(mode)}</span>
            <span class="chip chip-muted tnum">#${esc(t.id)}</span>
          </div>
        </header>
        <div class="ag-scroll" id="ag-scroll">
          ${statusBanner}${stepsHtml}${thinkHtml}${toolsHtml}${logsHtml}${answerHtml}
        </div>
        <form class="ag-followup" id="ag-followup" autocomplete="off">
          <input id="ag-reply-input" class="ag-reply-input" type="text" placeholder="Send a follow-up to continue session #${esc(t.id)}" spellcheck="false" />
          <button type="submit" class="btn btn-primary">Send</button>
        </form>
      </div>`;

    const sc = this.hostEl.querySelector("#ag-scroll");
    if (sc) {
      sc.addEventListener("scroll", () => {
        this.userScrolledUp = (sc.scrollHeight - sc.scrollTop - sc.clientHeight) > 64;
      });
      sc.scrollTop = (running && !this.userScrolledUp) ? sc.scrollHeight : prevTop;
    }
    const logBox = this.hostEl.querySelector("#ag-log-box");
    if (logBox && running && !this.userScrolledUp) logBox.scrollTop = logBox.scrollHeight;

    const cancelBtn = this.hostEl.querySelector("#ag-cancel");
    if (cancelBtn) cancelBtn.onclick = () => { cancelBtn.disabled = true; cancelBtn.textContent = "Stopping..."; this.onCancel?.(t.id); };

    const thinkBtn = this.hostEl.querySelector("#ag-think-toggle");
    if (thinkBtn) thinkBtn.onclick = () => {
      this.thinkOpen = !this.thinkOpen;
      thinkBtn.setAttribute("aria-expanded", String(this.thinkOpen));
      thinkBtn.querySelector(".ag-chev").textContent = this.thinkOpen ? "v" : ">";
      this.hostEl.querySelector("#ag-think-body")?.classList.toggle("hidden", !this.thinkOpen);
    };

    this.hostEl.querySelectorAll("[data-toggle-tool]").forEach((btn) => {
      btn.onclick = () => {
        const k = btn.dataset.toggleTool;
        const card = btn.closest(".ag-tool");
        if (this.openTools.has(k)) this.openTools.delete(k); else this.openTools.add(k);
        const open = this.openTools.has(k);
        btn.setAttribute("aria-expanded", String(open));
        btn.querySelector(".ag-chev").textContent = open ? "v" : ">";
        card?.classList.toggle("is-open", open);
        card?.querySelector(".ag-tool-body")?.classList.toggle("hidden", !open);
      };
    });

    const repInput = this.hostEl.querySelector("#ag-reply-input");
    if (keepReply && repInput) { repInput.value = keepReply.v; if (keepReply.f) repInput.focus(); }
    this.hostEl.querySelector("#ag-followup")?.addEventListener("submit", (e) => {
      e.preventDefault();
      const v = repInput?.value.trim();
      if (!v) return;
      repInput.value = "";
      this.userScrolledUp = false;
      this.onReply?.(t.id, v);
    });
  }
}

// ---------------- View 2: Droids & Fleet ----------------

const DROID_STATES = {
  0: { label: "Idle", cls: "chip-muted" },
  1: { label: "Ready", cls: "chip-ok" },
  2: { label: "Working", cls: "chip-info" },
  3: { label: "Waiting", cls: "chip-warn" },
  4: { label: "Halted", cls: "chip-err" },
  5: { label: "Error", cls: "chip-err" }
};
const DROID_ROLES = { 0: "Command", 1: "Builder", 2: "Research", 3: "Verifier", 4: "Patrol" };

export class DroidsPanel {
  constructor(hostEl, { postJson, onNotice }) {
    this.hostEl = hostEl;
    this.postJson = postJson;
    this.onNotice = onNotice;
    this.graph = null;
    this.loading = false;
    this.error = "";
    this.lastOut = "";
    this.steerOpen = new Set();
  }

  async refresh() {
    this.loading = true;
    this.error = "";
    this.render();
    try {
      const r = await fetch("/api/v1/fleet/graph");
      const data = await r.json().catch(() => ({}));
      if (!r.ok) throw new Error(data.error || `HTTP ${r.status}`);
      this.graph = data;
    } catch (err) {
      this.error = err.message || "fleetd unavailable";
    } finally {
      this.loading = false;
      this.render();
    }
  }

  async runAction(action, arg = "") {
    this.onNotice?.(`Running fleet action: ${action}...`, "Droids");
    const r = await this.postJson("/api/v1/fleet/action", { action, arg });
    if (r.ok || (r._status >= 200 && r._status < 300)) {
      this.lastOut = `${action}: ${JSON.stringify(r).slice(0, 600)}`;
      this.onNotice?.(`Fleet ${action} completed`, "Droids");
      await this.refresh();
    } else {
      this.lastOut = `${action} FAILED (HTTP ${r._status}): ${r.error || JSON.stringify(r).slice(0, 300)}`;
      this.onNotice?.(`Fleet ${action} failed: ${r.error || r._status}`, "Droids");
      this.render();
    }
  }

  render() {
    const g = this.graph || {};
    const nodes = Array.isArray(g.nodes) ? g.nodes : (Array.isArray(g.droids) ? g.droids : []);
    const store = g.store || {};
    const rsi = g.rsi || {};
    const alerts = Array.isArray(g.alerts) ? g.alerts : [];
    const manager = g.manager || null;

    const kpis = `
      <div class="kpi-row">
        <div class="kpi"><span class="kpi-k">Droids</span><span class="kpi-v tnum">${nodes.length}</span></div>
        <div class="kpi"><span class="kpi-k">Tick</span><span class="kpi-v tnum">${esc(g.tick ?? "-")}</span></div>
        <div class="kpi"><span class="kpi-k">Qwen4</span><span class="kpi-v ${g.q36_online ? "ok" : "muted"}">${g.q36_online ? "Online" : "Standby"}</span></div>
        <div class="kpi"><span class="kpi-k">Store</span><span class="kpi-v tnum">${store.receipts != null ? `${esc(store.receipts)} rcpt` : formatBytes(store.raw_bytes || 0)}</span></div>
        <div class="kpi"><span class="kpi-k">RSI</span><span class="kpi-v tnum">gen ${esc(rsi.gen ?? 0)} (${esc(rsi.queued ?? 0)}/${esc(rsi.threshold ?? 16)})</span></div>
        <div class="kpi"><span class="kpi-k">Guards</span><span class="kpi-v tnum">${esc(g.guard_blocks ?? 0)} blk</span></div>
      </div>`;

    const managerHtml = manager ? `
      <div class="panel-banner">
        <strong>Manager Droid</strong>
        <span>${esc(manager.status || (manager.ok ? "healthy" : "standby"))}</span>
        ${manager.runs != null ? `<span class="tnum">${esc(manager.runs)} runs</span>` : ""}
        ${manager.alerts != null ? `<span class="tnum">${esc(manager.alerts)} alerts</span>` : ""}
        ${manager.summary ? `<span class="muted">${esc(manager.summary)}</span>` : ""}
      </div>` : "";

    const alertsHtml = alerts.length ? `
      <div class="panel-section">
        <div class="panel-label">AEGIS-4 &amp; GitLab Alerts</div>
        <div class="alert-list">
          ${alerts.map((a) => `<div class="alert-item"><span class="chip chip-warn">${esc(a.kind || a.source || "alert")}</span><span>${esc(a.message || a.title || JSON.stringify(a))}</span></div>`).join("")}
        </div>
      </div>` : "";

    const cardsHtml = nodes.length ? `
      <div class="droid-grid">
        ${nodes.map((d) => {
          const stKey = d.state;
          const st = typeof stKey === "string"
            ? { label: stKey, cls: /work|run/i.test(stKey) ? "chip-info" : /halt|err|fail/i.test(stKey) ? "chip-err" : /ready|ok|idle/i.test(stKey) ? "chip-ok" : "chip-muted" }
            : (DROID_STATES[stKey] || { label: String(stKey ?? "Idle"), cls: "chip-muted" });
          const role = typeof d.role === "string" ? d.role : (DROID_ROLES[d.role] || `Role ${d.role ?? 0}`);
          const host = d.host === 1 ? "MacBook" : d.host === 0 ? "Spark" : String(d.host || "Spark");
          const tok = Number(d.tokens) || 0;
          const bud = Math.max(1, Number(d.budget) || 65536);
          const pct = Math.min(100, Math.round((tok * 100) / bud));
          const idKey = String(d.id ?? d.name ?? "");
          const steering = this.steerOpen.has(idKey);
          return `
            <div class="droid-card" data-droid-id="${esc(idKey)}">
              <div class="droid-head">
                <strong class="mono">${esc(d.name || `DROID-${idKey}`)}</strong>
                <span class="chip chip-muted">${esc(host)}</span>
                <span class="chip chip-muted">${esc(role)}</span>
                <span class="chip ${st.cls}">${esc(st.label)}</span>
              </div>
              <div class="droid-task">${esc(d.task || "Standing by")}</div>
              <div class="droid-meter">
                <div class="meter-bar"><i style="width:${pct}%"></i></div>
                <span class="tnum mono">${formatNum(tok)} / ${formatNum(bud)} tok · ${esc(d.steps ?? 0)} steps</span>
              </div>
              ${d.trace ? `<pre class="mini-pre">${esc(String(d.trace).slice(-280))}</pre>` : ""}
              <div class="droid-actions">
                <button type="button" class="btn btn-quiet btn-sm" data-toggle-steer="${esc(idKey)}">Steer</button>
                <button type="button" class="btn btn-quiet btn-sm" data-droid-act="kill" data-droid-arg="${esc(idKey)}">Halt</button>
                <button type="button" class="btn btn-quiet btn-sm" data-droid-act="resume" data-droid-arg="${esc(idKey)}">Resume</button>
              </div>
              ${steering ? `
                <form class="steer-form" data-steer-form="${esc(idKey)}">
                  <input type="text" class="panel-input" placeholder="Steering instruction for ${esc(d.name || idKey)}" />
                  <button type="submit" class="btn btn-primary btn-sm">Send</button>
                </form>` : ""}
            </div>`;
        }).join("")}
      </div>` : `<div class="empty-note">${this.loading ? "Loading fleet graph..." : this.error ? esc(this.error) : "No droids reported by fleetd."}</div>`;

    this.hostEl.innerHTML = `
      <div class="panel-wrap">
        <div class="panel-head">
          <div><h2>Droids &amp; Fleet</h2><p class="panel-sub">Spark fleetd telemetry, Manager Droid controls, and per-droid steering.</p></div>
          <div class="panel-actions">
            <button type="button" class="btn btn-quiet" data-fleet-act="patrol">Patrol</button>
            <button type="button" class="btn btn-quiet" data-fleet-act="mail_triage">Mail Triage</button>
            <button type="button" class="btn btn-quiet" data-fleet-act="manager_run">Manager Sweep</button>
            <button type="button" class="btn btn-quiet" data-fleet-act="manager_brief">Manager Brief</button>
            <button type="button" class="btn btn-quiet" id="dr-refresh">Refresh</button>
          </div>
        </div>
        ${this.error ? `<div class="ag-banner is-err">${esc(this.error)}</div>` : ""}
        ${kpis}${managerHtml}
        <form class="inline-bar" id="dr-spawn-form" autocomplete="off">
          <input type="text" id="dr-spawn-input" class="panel-input" placeholder="Task or specialty to spawn a new droid (e.g. Audit omega-mv docs)" />
          <button type="submit" class="btn btn-primary">Spawn Droid</button>
        </form>
        ${alertsHtml}${cardsHtml}
        ${this.lastOut ? `<pre class="cmd-out">${esc(this.lastOut)}</pre>` : ""}
      </div>`;

    this.hostEl.querySelector("#dr-refresh")?.addEventListener("click", () => this.refresh());
    this.hostEl.querySelectorAll("[data-fleet-act]").forEach((b) => { b.onclick = () => this.runAction(b.dataset.fleetAct, ""); });
    this.hostEl.querySelectorAll("[data-droid-act]").forEach((b) => { b.onclick = () => this.runAction(b.dataset.droidAct, b.dataset.droidArg || ""); });
    this.hostEl.querySelectorAll("[data-toggle-steer]").forEach((b) => {
      b.onclick = () => {
        const k = b.dataset.toggleSteer;
        if (this.steerOpen.has(k)) this.steerOpen.delete(k); else this.steerOpen.add(k);
        this.render();
      };
    });
    this.hostEl.querySelectorAll("[data-steer-form]").forEach((f) => {
      f.onsubmit = (e) => {
        e.preventDefault();
        const val = f.querySelector("input")?.value.trim();
        if (val) this.runAction("steer", `${f.dataset.steerForm}:${val}`);
      };
    });
    this.hostEl.querySelector("#dr-spawn-form")?.addEventListener("submit", (e) => {
      e.preventDefault();
      const inp = this.hostEl.querySelector("#dr-spawn-input");
      const val = inp?.value.trim() || "";
      if (inp) inp.value = "";
      this.runAction("spawn", val);
    });
  }
}

// ---------------- View 3: Train & Helix ----------------

export class HelixPanel {
  constructor(hostEl, { postJson, onLaunchTrace, onNotice }) {
    this.hostEl = hostEl;
    this.postJson = postJson;
    this.onLaunchTrace = onLaunchTrace;
    this.onNotice = onNotice;
    this.inv = null;
    this.rsi = null;
    this.loading = false;
    this.error = "";
    this.lastOut = "";
    this.form = { kind: "spcryst", source: "", strand: "" };
  }

  async refresh() {
    this.loading = true;
    this.error = "";
    this.render();
    const [invRes, graphRes] = await Promise.allSettled([
      fetch("/api/v1/helix/inventory").then(async (r) => ({ ok: r.ok, status: r.status, data: await r.json().catch(() => ({})) })),
      fetch("/api/v1/fleet/graph").then(async (r) => ({ ok: r.ok, status: r.status, data: await r.json().catch(() => ({})) }))
    ]);
    if (invRes.status === "fulfilled" && invRes.value.ok) {
      this.inv = invRes.value.data;
    } else {
      this.error = invRes.status === "fulfilled" ? (invRes.value.data?.error || `inventory HTTP ${invRes.value.status}`) : String(invRes.reason?.message || invRes.reason);
    }
    if (graphRes.status === "fulfilled" && graphRes.value.ok) this.rsi = graphRes.value.data?.rsi || null;
    this.loading = false;
    this.render();
  }

  async runFleet(action) {
    this.onNotice?.(`Running ${action}...`, "Helix");
    const r = await this.postJson("/api/v1/fleet/action", { action, arg: "" });
    this.lastOut = `${action}: ${JSON.stringify(r).slice(0, 600)}`;
    this.onNotice?.(r.ok ? `${action} done` : `${action} failed (${r._status})`, "Helix");
    await this.refresh();
  }

  async launchTrain(e) {
    e.preventDefault();
    const payload = { kind: this.form.kind, source: this.form.source.trim(), strand: this.form.strand.trim() };
    this.onNotice?.(`Launching ${payload.kind}...`, "Train");
    const r = await this.postJson("/api/v1/helix/train", payload);
    if (r.ok && r.id) {
      this.onLaunchTrace?.(r.id, `${payload.kind} ${payload.strand || payload.source}`.trim());
    } else if (r.ok) {
      this.lastOut = `${payload.kind}: ${JSON.stringify(r).slice(0, 600)}`;
      this.onNotice?.(`Launched ${payload.kind}`, "Train");
      await this.refresh();
    } else {
      this.error = `Launch refused (HTTP ${r._status}): ${r.error || JSON.stringify(r).slice(0, 240)}`;
      this.onNotice?.(this.error, "Train");
      this.render();
    }
  }

  render() {
    const inv = this.inv || {};
    const cks = Array.isArray(inv.checkpoints) ? inv.checkpoints : [];
    const strands = Array.isArray(inv.strands) ? inv.strands : [];
    const bins = Array.isArray(inv.binaries) ? inv.binaries : [];
    const claimed = inv.board_claimed === 1 || inv.board_claimed === true || this.rsi?.gb10_lock === 1;
    const rsi = this.rsi || {};

    const renderList = (items, empty) => items.length
      ? `<ul class="inv-list">${items.map((x) => {
          const name = typeof x === "string" ? x : (x.name || x.path || JSON.stringify(x));
          const meta = typeof x === "object" && x.size != null ? formatBytes(x.size) : "";
          return `<li class="mono"><span>${esc(shortPath(name))}</span>${meta ? `<span class="muted tnum">${esc(meta)}</span>` : ""}</li>`;
        }).join("")}</ul>`
      : `<div class="empty-note">${esc(empty)}</div>`;

    this.hostEl.innerHTML = `
      <div class="panel-wrap">
        <div class="panel-head">
          <div><h2>Train &amp; Helix</h2><p class="panel-sub">Checkpoints, crystallized .sp2 strands, RSI loop, and live training runs.</p></div>
          <div class="panel-actions">
            <button type="button" class="btn btn-quiet" data-hx-act="rsi_harvest">Harvest Trajectory</button>
            <button type="button" class="btn btn-quiet" data-hx-act="rsi_step">Step RSI</button>
            <button type="button" class="btn btn-quiet" data-hx-act="crystallize">Crystallize Strand</button>
            <button type="button" class="btn btn-quiet" id="hx-refresh">Refresh</button>
          </div>
        </div>
        ${this.error ? `<div class="ag-banner is-err">${esc(this.error)}</div>` : ""}
        <div class="kpi-row">
          <div class="kpi"><span class="kpi-k">GB10 Lock</span><span class="kpi-v ${claimed ? "warn" : "ok"}">${claimed ? "CLAIMED" : "OPEN"}</span></div>
          <div class="kpi"><span class="kpi-k">RSI Gen</span><span class="kpi-v tnum">${esc(rsi.gen ?? 0)}</span></div>
          <div class="kpi"><span class="kpi-k">Queued</span><span class="kpi-v tnum">${esc(rsi.queued ?? 0)}/${esc(rsi.threshold ?? 16)}</span></div>
          <div class="kpi"><span class="kpi-k">Checkpoints</span><span class="kpi-v tnum">${cks.length}</span></div>
          <div class="kpi"><span class="kpi-k">Strands</span><span class="kpi-v tnum">${strands.length}</span></div>
          <div class="kpi"><span class="kpi-k">Binaries</span><span class="kpi-v tnum">${bins.length}</span></div>
        </div>
        <form class="ag-card train-form" id="hx-train-form" autocomplete="off">
          <div class="ag-card-head"><span>Launch Training / Eval</span><span class="chip ${claimed ? "chip-warn" : "chip-ok"}">${claimed ? "GPU jobs blocked while claimed" : "Streams to Live Stage"}</span></div>
          <div class="form-grid">
            <label class="form-field"><span>Kind</span>
              <select id="hx-kind" class="panel-select">
                <option value="spcryst" ${this.form.kind === "spcryst" ? "selected" : ""}>spcryst (crystallize)</option>
                <option value="spweval" ${this.form.kind === "spweval" ? "selected" : ""}>spweval (evaluate)</option>
                <option value="rsi_step" ${this.form.kind === "rsi_step" ? "selected" : ""}>rsi_step</option>
                <option value="crystallize" ${this.form.kind === "crystallize" ? "selected" : ""}>crystallize</option>
              </select>
            </label>
            <label class="form-field"><span>Source / Checkpoint</span>
              <input id="hx-source" class="panel-input" type="text" value="${esc(this.form.source)}" placeholder="e.g. ~/.local/opt/ollm/base.ck" />
            </label>
            <label class="form-field"><span>Strand Name</span>
              <input id="hx-strand" class="panel-input" type="text" value="${esc(this.form.strand)}" placeholder="e.g. repair_v1.sp2" />
            </label>
            <div class="form-submit"><button type="submit" class="btn btn-primary">Launch Run</button></div>
          </div>
        </form>
        <div class="inv-grid">
          <section class="ag-card"><div class="ag-card-head"><span>Checkpoints (.ck)</span><span class="tnum">${cks.length}</span></div>${renderList(cks, this.loading ? "Loading..." : "None found")}</section>
          <section class="ag-card"><div class="ag-card-head"><span>Strands (.sp2)</span><span class="tnum">${strands.length}</span></div>${renderList(strands, this.loading ? "Loading..." : "None found")}</section>
          <section class="ag-card"><div class="ag-card-head"><span>Helix Binaries</span><span class="tnum">${bins.length}</span></div>${renderList(bins, this.loading ? "Loading..." : "None found")}</section>
        </div>
        ${this.lastOut ? `<pre class="cmd-out">${esc(this.lastOut)}</pre>` : ""}
      </div>`;

    this.hostEl.querySelector("#hx-refresh")?.addEventListener("click", () => this.refresh());
    this.hostEl.querySelectorAll("[data-hx-act]").forEach((b) => { b.onclick = () => this.runFleet(b.dataset.hxAct); });
    this.hostEl.querySelector("#hx-kind")?.addEventListener("change", (e) => { this.form.kind = e.target.value; });
    this.hostEl.querySelector("#hx-source")?.addEventListener("input", (e) => { this.form.source = e.target.value; });
    this.hostEl.querySelector("#hx-strand")?.addEventListener("input", (e) => { this.form.strand = e.target.value; });
    this.hostEl.querySelector("#hx-train-form")?.addEventListener("submit", (e) => this.launchTrain(e));
  }
}

// ---------------- View 4: Omega Loom & Mind4D ----------------

function surfacePhaseKey(pt) {
  if (!pt || pt.measured === false) return "unmeasured";
  const raw = String(pt.phase || pt.class || pt.regime || pt.status || "").toLowerCase();
  if (!raw || raw.includes("unmeas") || raw.includes("not_run")) return "unmeasured";
  if (raw.includes("coop")) return "cooperative";
  if (raw.includes("interfer") || raw.includes("conflict")) return "interference";
  if (raw.includes("mixed")) return "mixed";
  if (raw.includes("base")) return "baseline";
  return "unmeasured";
}

export class LoomPanel {
  constructor(hostEl, { postJson, onLaunchTrace, onNotice }) {
    this.hostEl = hostEl;
    this.postJson = postJson;
    this.onLaunchTrace = onLaunchTrace;
    this.onNotice = onNotice;
    this.health = null;
    this.surface = null;
    this.scale = "GB10_156M";
    this.selectedId = null;
    this.loading = false;
    this.error = "";
  }

  async refresh() {
    this.loading = true;
    this.error = "";
    this.render();
    const [hRes, sRes] = await Promise.allSettled([
      fetch("/api/v1/loom/health").then(async (r) => ({ ok: r.ok, status: r.status, data: await r.json().catch(() => ({})) })),
      fetch("/api/v1/loom/surface").then(async (r) => ({ ok: r.ok, status: r.status, data: await r.json().catch(() => ({})) }))
    ]);
    if (hRes.status === "fulfilled" && hRes.value.ok) this.health = hRes.value.data;
    else this.error = hRes.status === "fulfilled" ? (hRes.value.data?.error || `loom health HTTP ${hRes.value.status}`) : String(hRes.reason?.message || hRes.reason);
    if (sRes.status === "fulfilled" && sRes.value.ok) {
      this.surface = sRes.value.data;
      const scales = Object.keys(this.surface?.scales || {});
      if (scales.length && !scales.includes(this.scale)) this.scale = scales[0];
    }
    this.loading = false;
    this.render();
  }

  async runTool(tool) {
    this.onNotice?.(`Running Loom tool: ${tool}...`, "Loom");
    const r = await this.postJson("/api/v1/loom/run", { tool });
    if (r.ok && r.id) this.onLaunchTrace?.(r.id, `Loom ${tool}`);
    else if (r.ok) this.onNotice?.(`Loom ${tool} completed`, "Loom");
    else {
      this.error = `Loom ${tool} failed (HTTP ${r._status}): ${r.error || ""}`;
      this.onNotice?.(this.error, "Loom");
      this.render();
    }
  }

  render() {
    const h = this.health || {};
    const scalesObj = this.surface?.scales || {};
    const scaleNames = Object.keys(scalesObj);
    const activeScale = scalesObj[this.scale] || null;
    const pts = Array.isArray(activeScale?.points) ? activeScale.points : [];
    const selected = this.selectedId != null ? pts.find((p) => p.id === this.selectedId) : null;
    let unmeasuredCount = 0;
    for (const p of pts) if (surfacePhaseKey(p) === "unmeasured") unmeasuredCount++;

    const countsHtml = activeScale ? `
      <div class="surf-counts">
        <span class="chip chip-ok tnum">Cooperative ${esc(activeScale.cooperative_count ?? 0)}</span>
        <span class="chip chip-warn tnum">Mixed ${esc(activeScale.mixed_count ?? 0)}</span>
        <span class="chip chip-err tnum">Interference ${esc(activeScale.interference_count ?? 0)}</span>
        <span class="chip chip-tier0 tnum">Baseline ${esc(activeScale.baseline_count ?? 0)}</span>
        <span class="chip chip-notrun tnum">UNMEASURED ${unmeasuredCount}</span>
        ${activeScale.scope ? `<span class="chip chip-muted mono">${esc(activeScale.scope)}</span>` : ""}
      </div>` : "";

    const gridHtml = pts.length ? `
      <div class="surf-grid" role="grid" aria-label="OMLS01 composition surface">
        ${pts.map((p) => {
          const ph = surfacePhaseKey(p);
          const sel = this.selectedId === p.id ? " is-selected" : "";
          const tip = ph === "unmeasured" ? `#${p.id} UNMEASURED` : `#${p.id} ${p.family || ""} (${p.phase || ph}) dCE=${p.delta_ce ?? "?"}`;
          return `<button type="button" class="surf-cell phase-${esc(ph)}${sel}" data-pt-id="${esc(p.id)}" title="${esc(tip)}">
            <span class="sc-id tnum">${esc(p.id)}</span>
            <span class="sc-val tnum">${ph === "unmeasured" ? "U" : (p.delta_ce != null ? Number(p.delta_ce).toFixed(3) : "-")}</span>
          </button>`;
        }).join("")}
      </div>` : `<div class="empty-note">${this.loading ? "Loading OMLS01 surface..." : "UNMEASURED: no surface data returned for this scale (never interpolated)."}</div>`;

    const detailHtml = selected ? `
      <div class="ag-card surf-detail">
        <div class="ag-card-head">
          <span>Point #${esc(selected.id)} · ${esc(selected.family || "point")}</span>
          <span class="chip ${surfacePhaseKey(selected) === "unmeasured" ? "chip-notrun" : "chip-muted"}">${esc(selected.phase || "UNMEASURED")}</span>
        </div>
        <div class="detail-kv mono">
          <span>order: <b>${esc(selected.order ?? "-")}</b></span>
          <span>target: <b>${esc(selected.target_dom ?? "-")}</b></span>
          <span>scope: <b>${esc(selected.scope ?? "UNMEASURED")}</b></span>
          <span>ce_target: <b>${esc(selected.ce_target ?? "-")}</b></span>
          <span>delta_ce: <b>${esc(selected.delta_ce ?? "-")}</b></span>
          <span>indiv_pass_4: <b>${esc(selected.indiv_pass_4 ?? "-")}</b></span>
          <span>w_phys: <b>${esc(selected.w_phys ?? 0)}</b></span>
          <span>w_math: <b>${esc(selected.w_math ?? 0)}</b></span>
          <span>w_verify: <b>${esc(selected.w_verify ?? 0)}</b></span>
          <span>w_bio: <b>${esc(selected.w_bio ?? 0)}</b></span>
          <span>w_adv: <b>${esc(selected.w_adv ?? 0)}</b></span>
          <span>worst_prot: <b>${esc(selected.worst_prot ?? "-")}</b></span>
        </div>
      </div>` : "";

    this.hostEl.innerHTML = `
      <div class="panel-wrap">
        <div class="panel-head">
          <div><h2>Omega Loom &amp; Mind4D</h2><p class="panel-sub">OM4D02 telemetry and Artisan OMLS01 75-point composition surface (explicit UNMEASURED, zero interpolation).</p></div>
          <div class="panel-actions">
            <button type="button" class="btn btn-quiet" data-loom-tool="inventory">Inventory</button>
            <button type="button" class="btn btn-quiet" data-loom-tool="landscape">Landscape</button>
            <button type="button" class="btn btn-quiet" data-loom-tool="weave">Artisan Weave</button>
            <button type="button" class="btn btn-quiet" data-loom-tool="forge">Artisan Forge</button>
            <button type="button" class="btn btn-quiet" data-loom-tool="council">Council</button>
            <button type="button" class="btn btn-quiet" id="lm-refresh">Refresh</button>
          </div>
        </div>
        ${this.error ? `<div class="ag-banner is-err">${esc(this.error)}</div>` : ""}
        <div class="kpi-row">
          <div class="kpi"><span class="kpi-k">Format</span><span class="kpi-v mono">${esc(h.format || "OM4D02")}</span></div>
          <div class="kpi"><span class="kpi-k">Nodes</span><span class="kpi-v tnum">${formatNum(h.node_count ?? 0)}</span></div>
          <div class="kpi"><span class="kpi-k">Edges</span><span class="kpi-v tnum">${formatNum(h.edge_count ?? 0)}</span></div>
          <div class="kpi"><span class="kpi-k">Hyperedges</span><span class="kpi-v tnum">${formatNum(h.hyperedge_count ?? 0)}</span></div>
          <div class="kpi"><span class="kpi-k">Holonomy</span><span class="kpi-v tnum">${formatNum(h.holonomy_loops ?? 0)}</span></div>
          <div class="kpi"><span class="kpi-k">CRC</span><span class="kpi-v ${h.crc_ok ? "ok" : "muted"}">${h.crc_ok ? "OK" : (h.status || "-")}</span></div>
        </div>
        <section class="ag-card">
          <div class="surf-head">
            <div><strong>Artisan OMLS01 Surface</strong> <span class="chip chip-notrun">UNMEASURED explicit</span></div>
            <div class="scale-pills">
              ${(scaleNames.length ? scaleNames : ["GB10_156M", "CPU_15.8M"]).map((sc) =>
                `<button type="button" class="scale-pill${sc === this.scale ? " is-active" : ""}" data-scale="${esc(sc)}">${esc(sc)}</button>`
              ).join("")}
            </div>
          </div>
          ${countsHtml}${gridHtml}${detailHtml}
        </section>
      </div>`;

    this.hostEl.querySelector("#lm-refresh")?.addEventListener("click", () => this.refresh());
    this.hostEl.querySelectorAll("[data-loom-tool]").forEach((b) => { b.onclick = () => this.runTool(b.dataset.loomTool); });
    this.hostEl.querySelectorAll("[data-scale]").forEach((b) => {
      b.onclick = () => { this.scale = b.dataset.scale; this.selectedId = null; this.render(); };
    });
    this.hostEl.querySelectorAll("[data-pt-id]").forEach((b) => {
      b.onclick = () => { const id = Number(b.dataset.ptId); this.selectedId = this.selectedId === id ? null : id; this.render(); };
    });
  }
}

// ---------------- View 5: Cortex & Models ----------------

export class CortexPanel {
  constructor(hostEl, { postJson, getActiveModel, onSelectModel, onNotice }) {
    this.hostEl = hostEl;
    this.postJson = postJson;
    this.getActiveModel = getActiveModel;
    this.onSelectModel = onSelectModel;
    this.onNotice = onNotice;
    this.models = [];
    this.gpuPhase = "";
    this.health = null;
    this.query = "";
    this.limit = 10;
    this.results = null;
    this.searching = false;
    this.error = "";
  }

  async refresh() {
    this.error = "";
    const [mRes, hRes] = await Promise.allSettled([
      fetch("/api/v1/models").then(async (r) => ({ ok: r.ok, data: await r.json().catch(() => ({})) })),
      fetch("/api/v1/cortex/health").then(async (r) => ({ ok: r.ok, data: await r.json().catch(() => ({})) }))
    ]);
    if (mRes.status === "fulfilled" && mRes.value.ok) {
      this.models = normalizeModelsList(mRes.value.data);
      this.gpuPhase = String(mRes.value.data?.gpu_phase || "");
    }
    if (hRes.status === "fulfilled" && hRes.value.ok) this.health = hRes.value.data;
    else if (hRes.status === "fulfilled") this.error = hRes.value.data?.error || "Cortex health unavailable";
    this.render();
  }

  async search(queryText) {
    const q = String(queryText || "").trim();
    this.query = q;
    if (!q) return;
    this.searching = true;
    this.error = "";
    this.render();
    const r = await this.postJson("/api/v1/cortex/search", { query: q, limit: this.limit });
    this.searching = false;
    if (r._status >= 400) {
      this.error = r.error || `Search HTTP ${r._status}`;
      this.results = [];
    } else {
      this.results = Array.isArray(r.results) ? r.results
        : Array.isArray(r.notes) ? r.notes
        : Array.isArray(r.items) ? r.items
        : Array.isArray(r.hits) ? r.hits
        : Array.isArray(r.data) ? r.data : [];
    }
    this.render();
  }

  render() {
    const active = this.getActiveModel?.() || "";
    const h = this.health || {};
    const cortexOk = h.status === "ok" || h.ok === true;

    const modelsHtml = this.models.length ? `
      <div class="model-grid">
        ${this.models.map((m) => {
          const badge = modelBadgeInfo(m);
          const isCur = m.id === active;
          return `
            <div class="model-card${isCur ? " is-active" : ""}">
              <div class="model-top">
                <strong class="mono">${esc(m.id)}</strong>
                <span class="chip ${badge.cls}">${esc(badge.label)}</span>
              </div>
              <div class="model-meta">
                <span>${esc(m.owned_by || "omega-router")}</span>
                <span class="tnum">${esc(formatCtx(m.context_window))}</span>
              </div>
              <div class="model-foot">
                ${isCur ? `<span class="chip chip-ok">Active model</span>`
                  : `<button type="button" class="btn btn-quiet btn-sm" data-set-model="${esc(m.id)}">Set Active Model</button>`}
              </div>
            </div>`;
        }).join("")}
      </div>` : `<div class="empty-note">Router models unavailable.</div>`;

    let resultsHtml = "";
    if (this.searching) {
      resultsHtml = `<div class="empty-note">Searching Cortex memory...</div>`;
    } else if (Array.isArray(this.results)) {
      resultsHtml = this.results.length ? `
        <div class="cortex-results">
          ${this.results.map((it, idx) => {
            const title = it.title || it.key || it.id || `Note ${idx + 1}`;
            const body = it.text || it.content || it.snippet || it.body || it.summary || "";
            const space = it.space || it.namespace || "";
            const score = it.score != null ? Number(it.score).toFixed(3) : "";
            return `
              <article class="cortex-note">
                <div class="cn-head">
                  <strong>${esc(title)}</strong>
                  ${space ? `<span class="chip chip-muted">${esc(space)}</span>` : ""}
                  ${score ? `<span class="chip chip-tier0 tnum">${esc(score)}</span>` : ""}
                </div>
                <p>${esc(String(body).slice(0, 600))}</p>
              </article>`;
          }).join("")}
        </div>` : `<div class="empty-note">No matching notes found.</div>`;
    }

    this.hostEl.innerHTML = `
      <div class="panel-wrap">
        <div class="panel-head">
          <div><h2>Cortex &amp; Models</h2><p class="panel-sub">Spark omega-router model switcher and Pure-OM-2 Cortex semantic memory.</p></div>
          <div class="panel-actions">
            ${this.gpuPhase ? `<span class="chip chip-muted mono">${esc(this.gpuPhase)}</span>` : ""}
            <button type="button" class="btn btn-quiet" id="cx-refresh">Refresh</button>
          </div>
        </div>
        ${this.error ? `<div class="ag-banner is-err">${esc(this.error)}</div>` : ""}
        <div class="panel-section">
          <div class="panel-label">Router Models (${this.models.length})</div>
          ${modelsHtml}
        </div>
        <div class="panel-section">
          <div class="panel-label">Cortex Memory</div>
          <div class="kpi-row">
            <div class="kpi"><span class="kpi-k">Status</span><span class="kpi-v ${cortexOk ? "ok" : "muted"}">${cortexOk ? "OK" : "Standby"}</span></div>
            <div class="kpi"><span class="kpi-k">Service</span><span class="kpi-v mono">${esc(h.service || "cortex-rs")}</span></div>
            <div class="kpi"><span class="kpi-k">Realizer</span><span class="kpi-v mono">${esc(h.unifiedRealizer || "OMRZ01")}</span></div>
            <div class="kpi"><span class="kpi-k">Space</span><span class="kpi-v mono">${esc(h.space || "atlas-memory")}</span></div>
            <div class="kpi"><span class="kpi-k">Embedder</span><span class="kpi-v ${h.embed_ok === true ? "ok" : "muted"}">${h.embed_ok === true ? "Online" : h.embed_ok === false ? "Standby" : "-"}</span></div>
          </div>
          <form class="inline-bar" id="cx-search-form" autocomplete="off">
            <input type="text" id="cx-search-input" class="panel-input" value="${esc(this.query)}" placeholder="Search Cortex semantic memory..." />
            <select id="cx-limit" class="panel-select sm" aria-label="Result limit">
              ${[5, 10, 20].map((n) => `<option value="${n}" ${this.limit === n ? "selected" : ""}>Top ${n}</option>`).join("")}
            </select>
            <button type="submit" class="btn btn-primary">Search</button>
          </form>
          ${resultsHtml}
        </div>
      </div>`;

    this.hostEl.querySelector("#cx-refresh")?.addEventListener("click", () => this.refresh());
    this.hostEl.querySelectorAll("[data-set-model]").forEach((b) => { b.onclick = () => this.onSelectModel?.(b.dataset.setModel); });
    this.hostEl.querySelector("#cx-limit")?.addEventListener("change", (e) => { this.limit = Number(e.target.value) || 10; });
    this.hostEl.querySelector("#cx-search-form")?.addEventListener("submit", (e) => {
      e.preventDefault();
      this.search(this.hostEl.querySelector("#cx-search-input")?.value || "");
    });
  }
}
