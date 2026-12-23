// cockpit/ui/app.mjs
// Omega Studio controller: wires the pure-OM2 hub (REST + SSE) to the Live Stage, the task rail and local voice.
// Vanilla ESM, zero dependencies, zero trackers. Owned by ui-craft.

import { LiveStage } from "/stage.mjs";
import { LocalVoiceController } from "/voice.mjs";
import { TaskRail, esc, fallbackThumbSvg } from "/tasks.mjs";
import {
  AgentTracePanel, DroidsPanel, HelixPanel, LoomPanel, CortexPanel,
  modelBadgeInfo, normalizeModelsList, formatCtx
} from "/panels.mjs";

const $ = (id) => document.getElementById(id);
const els = {
  shell: $("app"), stage: $("stage-pane"), viewport: $("stage-viewport"),
  statusPill: $("status-pill"), statusText: $("status-pill-text"), statusDot: $("status-dot"),
  pop: $("node-drawer"), popClose: $("drawer-close"), popNodes: $("drawer-nodes"), popAttr: $("drawer-attribution"),
  popProbes: $("drawer-probes"), cmdOut: $("drawer-cmd-out"), btnInspect: $("btn-run-inspector"), btnOmcg: $("btn-test-omcg"),
  helpBtn: $("help-btn"), tour: $("tutorial-modal"), tourClose: $("tutorial-close"), tourStart: $("tutorial-start"),
  crumbHome: $("crumb-home"), crumbSep: $("crumb-sep"), crumbTask: $("crumb-task"),
  stageAttr: $("stage-attr"), stageWire: $("stage-wire"), stageAction: $("stage-action"),
  sse: $("sse-badge"), sseText: $("sse-text"),
  canvas: $("constellation-canvas"), figureHost: $("stage-figure-host"), tooltip: $("node-tooltip"),
  viewTabs: $("stage-view-tabs"), panelHost: $("driver-panel-host"),
  drvCwdSelect: $("drv-cwd-select"), drvCwdForm: $("drv-cwd-custom-form"), drvCwdCustom: $("drv-cwd-custom"),
  drvModelSelect: $("drv-model-select"), drvModelBadge: $("drv-model-badge"),
  drvWebToggle: $("drv-web-toggle"), drvWebLabel: $("drv-web-label"), drvModeSelect: $("drv-mode-select"),
  ribbon: $("caption-ribbon"), ribbonLines: document.querySelector(".ribbon-lines"), cap1: $("caption-line-1"), cap2: $("caption-line-2"),
  btnTranscript: $("btn-transcript"), transcript: $("transcript-drawer"), transcriptClose: $("transcript-close"), transcriptList: $("transcript-list"),
  attachInput: $("attach-input"), attachPill: $("attach-pill"), btnAttach: $("btn-attach"),
  dockInput: $("dock-text-input"), btnSend: $("btn-dock-send"), voiceSelect: $("voice-select"),
  btnTalk: $("btn-hold-talk"), talkLabel: $("hold-talk-label"), talkLevel: $("talk-level"), btnLive: $("btn-live-voice"), btnMute: $("btn-mute"),
  divider: $("split-divider"), rail: $("tasks-pane"),
  quickForm: $("quick-task-form"), quickInput: $("quick-task-input"), quickPresets: $("quick-presets"),
  tabs: $("rail-tabs"), tabInk: $("tab-ink"), list: $("task-list-view"), detail: $("task-detail-view"), toast: $("toast"),
  countAll: $("count-all"), countSug: $("count-suggested"), countSch: $("count-scheduled")
};

let state = null;
let attached = [];
let figs = null;
const transcript = [];

const CWD_PRESETS = new Set([
  "~/workspace",
  "~/workspace/omega-mv",
  "~/workspace/omega-fleet",
  "~/workspace/omega-droids",
  "~/workspace/omega-harness",
  "~/workspace/omega-loom",
  "~/workspace/omega-helix"
]);
let driverCfg = { cwd: "~/workspace", model: "qwen4-35b-a3b-nvfp4", web_enabled: true, mode: "yolo" };
let routerModels = [];
let activeView = "agent";
let activeTraceTaskId = null;
let activeTrace = null;
let tracePollTimer = 0;
let traceInFlight = false;

// ---------------- captions & transcript ----------------
function setCaption(l1, l2 = "", who = "") {
  const whoHtml = who ? `<span class="who" style="color:${whoColor(who)}">${esc(who)}</span>` : "";
  els.cap1.innerHTML = whoHtml + esc(l1);
  els.cap2.textContent = l2;
  els.cap1.title = (who ? who + ": " : "") + l1;
  els.cap2.title = l2;
  els.ribbonLines.classList.remove("is-swapping");
  void els.ribbonLines.offsetWidth;
  els.ribbonLines.classList.add("is-swapping");
}

function whoColor(who) {
  const k = who.toLowerCase();
  if (k === "you") return "var(--accent)";
  if (k.includes("qwen") || k.includes("coordinator")) return "var(--qwen4)";
  if (k.includes("droid")) return "var(--droid)";
  if (k.includes("tier")) return "var(--tier0)";
  return "var(--ink-2)";
}

function addTranscript(who, text) {
  transcript.push({ who, text, at: new Date() });
  if (transcript.length > 80) transcript.shift();
  const e = document.createElement("div");
  e.className = "t-entry";
  e.innerHTML = `<span class="t-who ${esc(who.toLowerCase().replace(/\s+/g, "-"))}">${esc(who)}</span><span class="t-text">${esc(text)}</span>`;
  els.transcriptList.appendChild(e);
  while (els.transcriptList.children.length > 80) els.transcriptList.firstChild.remove();
  els.transcriptList.scrollTop = els.transcriptList.scrollHeight;
}

function setTranscriptOpen(open) {
  els.transcript.classList.toggle("is-open", open);
  els.transcript.setAttribute("aria-hidden", String(!open));
  els.btnTranscript.setAttribute("aria-expanded", String(open));
}

// ---------------- network ----------------
async function postJson(url, payload) {
  const r = await fetch(url, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(payload) });
  let data = {};
  try { data = await r.json(); } catch (_) {}
  if (!r.ok && !data.error) data.error = `HTTP ${r.status}`;
  data._status = r.status;
  return data;
}

async function refreshState() {
  try {
    const r = await fetch("/api/v1/state");
    applyState(await r.json());
  } catch (err) {
    setCaption("Waiting for the hub on 127.0.0.1…", err.message || "", "System");
  }
}

let es = null;
let sseRetry = 0;
function connectSse() {
  try { es?.close(); } catch (_) {}
  es = new EventSource("/api/v1/stream");
  const live = () => {
    sseRetry = 0;
    els.sse.className = "sse-badge is-live";
    els.sseText.textContent = "Live";
  };
  es.addEventListener("state", (ev) => { live(); try { applyState(JSON.parse(ev.data)); } catch (_) {} });
  es.addEventListener("ping", live);
  es.onerror = () => {
    els.sse.className = "sse-badge is-retry";
    els.sseText.textContent = "Reconnecting";
    if (es.readyState === EventSource.CLOSED) {
      setTimeout(connectSse, Math.min(8000, 800 * 2 ** sseRetry++));
    }
  };
}

// ---------------- state -> UI ----------------
function applyState(s) {
  if (!s || !s.ok) return;
  state = s;
  const p = s.probes || {};
  const m = s.metrics || {};
  const nodes = s.nodes || [];
  const online = nodes.filter((n) => n.online).length;
  const batch = p.mux_batch || 8;
  const nTasks = m.droid_tasks ?? 0;
  els.statusText.innerHTML = `<span class="sp-a">Spark B=${batch}${p.router_18090 ? "" : " standby"}</span><span class="sp-b"> · ${online}/${nodes.length || 3} nodes</span><span class="sp-c"> · ${nTasks} droid task${nTasks === 1 ? "" : "s"}</span>`;
  els.statusDot.className = `dot ${p.router_18090 ? "dot-live" : p.fleet_18500 ? "dot-warn" : "dot-off"}`;
  els.statusPill.title = p.router_18090 ? "Qwen4 router :18090 live" : "Qwen4 router :18090 standby; local droids and Tier-0 still run";
  renderPopover(s);
  const prevStage = stage.activeTask?.stage;
  const prevId = stage.activeTask?.id;
  rail.setTasks(s.tasks);
  stage.setState(s);
  if (activeView === "agent" && activeTraceTaskId != null) {
    const t = (s.tasks || []).find((x) => x.id === activeTraceTaskId);
    if (t) {
      agentPanel.setTask(t, activeTrace);
      refreshTrace(activeTraceTaskId);
    }
  }
  if (prevId != null && stage.activeTask?.id === prevId && stage.activeTask?.stage !== prevStage) {
    const t = stage.activeTask;
    setCaption(t.title, `${t.attribution} · stage ${t.stage}/6 ${t.stage_label} · ${t.safety}`, t.attribution || "Stage");
  }
}

function renderPopover(s) {
  const nodes = s.nodes || [];
  els.popNodes.innerHTML = nodes.map((n) => `
    <div class="node-card">
      <span class="dot ${n.online ? "dot-live" : "dot-off"}"></span>
      <span class="nc-name">${esc(n.name)}</span>
      <span class="nc-state" style="color:${n.online ? "var(--ok)" : "var(--ink-3)"}">${n.online ? "Online" : "Standby"}</span>
      <span class="nc-meta">${esc(n.role)} · <span class="mono">${esc(n.addr)}</span></span>
      <span class="nc-tags">${(n.services || []).map((x) => `<span>${esc(x)}</span>`).join("")}</span>
    </div>`).join("");

  const m = s.metrics || {};
  const tot = Math.max(1, m.total_tasks || 0);
  const pc = (v) => Math.round(((v || 0) * 100) / tot);
  const d = pc(m.droid_tasks), t = pc(m.tier0_tasks), q = Math.max(0, 100 - d - t);
  els.popAttr.innerHTML = `
    <div class="attr-bar" role="img" aria-label="Droid ${d}%, Tier-0 ${t}%, Qwen4 ${q}%">
      <span style="width:${d}%;background:var(--droid)"></span><span style="width:${t}%;background:var(--tier0)"></span><span style="width:${q}%;background:var(--qwen4)"></span>
    </div>
    <div class="attr-legend">
      <span><i style="background:var(--droid)"></i>Droid ${m.droid_tasks ?? 0} · ${d}%</span>
      <span><i style="background:var(--tier0)"></i>Tier-0 ${m.tier0_tasks ?? 0} · ${t}%</span>
      <span><i style="background:var(--qwen4)"></i>Qwen4 ${m.qwen4_tasks ?? 0} · ${q}%</span>
    </div>`;

  const p = s.probes || {};
  const rows = [["router :18090", p.router_18090], ["fleetd :18500", p.fleet_18500], ["droid :18098", p.droid_18098], ["omc", p.omc],
    ["omega-inspector", p.omega_inspector], [p.stt_engine || "stt-macos", p.stt_macos], [p.tts_engine || "tts-macos", p.tts_macos], ["TinyStories :18097", "block"]];
  els.popProbes.innerHTML = rows.map(([k, v]) => {
    const [cls, txt] = v === "block" ? ["p-block", p.tinystories_blocked === false ? "OPEN" : "Blocked"] : v ? ["p-ok", "Ready"] : ["p-off", "Standby"];
    return `<div class="probe"><span>${esc(k)}</span><span class="${cls}">${txt}</span></div>`;
  }).join("");
}

// ---------------- modules ----------------
const stage = new LiveStage({
  stageEl: els.stage, canvas: els.canvas, figureHost: els.figureHost, tooltip: els.tooltip,
  crumbHome: els.crumbHome, crumbSep: els.crumbSep, crumbTask: els.crumbTask,
  attrEl: els.stageAttr, wireEl: els.stageWire, actionBtn: els.stageAction,
  onNodeClick: (node) => {
    if (!node?.label && !node?.name) return;
    setCaption(node.label || node.name, node.sub || node.wire || "", "Node");
  },
  onSelectTask: (id) => rail.openTaskById(Number(id)),
  onRunInspect: (fp) => runInspector(fp),
  onError: (what, err) => addTranscript("System", `${what} renderer error: ${err?.message || err}`)
});
stage.onHome = () => rail.closeDetail();

const rail = new TaskRail({
  listEl: els.list, detailEl: els.detail, tabsEl: els.tabs, tabInkEl: els.tabInk, toastEl: els.toast,
  counts: { all: els.countAll, suggested: els.countSug, scheduled: els.countSch },
  renderThumb: (slot, task) => {
    if (figs?.renderTaskThumbnail) figs.renderTaskThumbnail(slot, task);
    else slot.innerHTML = fallbackThumbSvg(task);
  },
  onSelectTask: (t) => {
    openTaskOnBestView(t);
  },
  onBackToList: () => {
    if (activeView === "constellation") stage.showOverview();
  },
  onApprove: async (id) => {
    const r = await postJson("/api/v1/tasks/approve", { id });
    if (r.ok) {
      setCaption(`Task #${id} marked done`, "Logged to OMBTJ01, so it can be undone.", "Approve");
      addTranscript("Approve", `#${id} marked done (OMBTJ01 undoable).`);
      stage.pulse("ready");
    } else {
      setCaption(`Couldn't approve #${id}`, r.error || "", "System");
    }
    await refreshState();
  },
  onApply: async (id) => {
    const r = await postJson("/api/v1/tasks/apply", { id });
    if (r.ok) {
      setCaption(`Patch #${id} applied safely (OMCG01)`, "omc rc=0 · inspector CLEAN · OMBTJ01 reversible backup saved.", "Approve");
      addTranscript("Apply", `#${id} verified patch written safely under OMCG01 (OMBTJ01 undo ready).`);
      stage.pulse("ready");
    } else {
      setCaption(`Apply refused for #${id}`, `HTTP ${r._status} · ${r.error || "verification failed"}`, "OMCG01");
      addTranscript("OMCG01", `Refused apply for #${id}: HTTP ${r._status} ${r.error || ""}`);
    }
    await refreshState();
    return r;
  },
  onUndo: async (id) => {
    const r = await postJson("/api/v1/tasks/undo", { id });
    const sub = r.ok
      ? (r.restored ? "OMBTJ01 restored exact original file bytes." : "OMBTJ01 restored it to its previous list.")
      : (r.error || "");
    setCaption(r.ok ? (r.restored ? `File restored & task #${id} reopened` : `Task #${id} reopened`) : `Undo failed for #${id}`, sub, "OMBTJ01");
    if (r.ok) addTranscript("OMBTJ01", r.restored ? `Restored exact original bytes for #${id}.` : `Reopened #${id}.`);
    await refreshState();
    if (r.ok) rail.flash(id);
  },
  onAdvance: async (id) => {
    const r = await postJson("/api/v1/tasks/step", { id });
    if (r.ok) {
      setCaption(`#${id} advanced to stage ${r.stage}/6`, "Persisted to OMDS01.", "Stage");
      stage.pulse(r.stage >= 6 ? "verify" : "build");
    }
    await refreshState();
  },
  onReply: async (id, text) => {
    const r = await postJson("/api/v1/tasks/reply", { id, text });
    setCaption(text, r.ok ? `Sent to task #${id}` : r.error || "", "You");
    addTranscript("You", `[#${id}] ${text}`);
    await refreshState();
  }
});

import("/figures.mjs").then((m) => { figs = m; rail.structureKey = ""; rail.render(); }).catch(() => {});

const voice = new LocalVoiceController({
  onCaption: (a, b) => setCaption(a, b, "Voice"),
  onTranscript: (text) => sendTurn(text),
  onLevel: (lv) => {
    els.talkLevel.style.boxShadow = lv > 0.02 ? `0 0 0 ${Math.round(2 + lv * 10)}px var(--accent-glow)` : "";
  },
  onStatusChange: ({ recording, liveMode, muted, hearing, busy }) => {
    els.btnTalk.classList.toggle("is-recording", recording);
    els.talkLabel.textContent = recording ? "Release to send" : busy ? "Transcribing…" : "Hold to Talk";
    els.btnLive.setAttribute("aria-pressed", String(liveMode));
    els.btnLive.classList.toggle("is-hearing", !!hearing);
    els.btnMute.setAttribute("aria-pressed", String(muted));
    els.btnMute.title = muted ? "Unmute spoken replies" : "Mute spoken replies";
    els.ribbon.classList.toggle("is-speaking", recording || !!hearing);
  }
});

voice.listVoices().then(({ voices, selected }) => {
  if (!voices.length) return;
  const saved = localStorage.getItem("omega_studio_voice") || "";
  const qual = (q) => (q >= 3 ? " · Premium" : q === 2 ? " · Enhanced" : "");
  // macOS ships novelty/effect voices; keep the picker to natural speech only.
  const NOVELTY = /^(albert|bad news|bahh|bells|boing|bubbles|cellos|good news|jester|organ|superstar|trinoids|whisper|wobble|zarvox|junior|ralph|fred|kathy|eddy|flo|grandma|grandpa|reed|rocko|sandy|shelley)\b/i;
  const PREFER = ["zoe", "ava", "evan", "siri", "samantha", "allison", "tom", "susan", "nathan", "joelle", "noelle", "karen", "daniel", "moira", "serena"];
  const rank = (v) => { const i = PREFER.indexOf(String(v.name).toLowerCase().split(" ")[0]); return i < 0 ? 99 : i; };
  const en = voices.filter((v) => String(v.lang || "").startsWith("en") && !NOVELTY.test(String(v.name)));
  const list = (en.length ? en : voices).sort((a, b) => (b.quality || 0) - (a.quality || 0) || rank(a) - rank(b) || String(a.name).localeCompare(b.name));
  els.voiceSelect.innerHTML = `<option value="">Best available</option>` +
    list.map((v) => `<option value="${esc(v.id)}">${esc(v.name)}${esc(v.lang && v.lang !== "en-US" ? ` (${v.lang})` : "")}${qual(v.quality)}</option>`).join("");
  const pick = list.some((v) => v.id === saved) ? saved : "";
  els.voiceSelect.value = pick;
  voice.setVoice(pick);
  els.voiceSelect.title = selected ? `Auto picks: ${selected}` : "Voice for spoken replies";
});

// ---------------- Everyday Driver panels & controls ----------------
const agentPanel = new AgentTracePanel(els.panelHost, {
  onCancel: async (id) => {
    const r = await postJson("/api/v1/tasks/cancel", { id });
    setCaption(r.ok ? `Cancelled task #${id}` : `Cancel failed for #${id}`, r.ok ? "SIGTERM sent to active process" : (r.error || ""), "Agent");
    await refreshTrace(id);
    await refreshState();
  },
  onReply: async (id, text) => {
    const r = await postJson("/api/v1/tasks/reply", { id, text });
    setCaption(text, r.ok ? `Follow-up sent to session #${id}` : (r.error || ""), "You");
    addTranscript("You", `[#${id}] ${text}`);
    await refreshState();
    await refreshTrace(id);
    ensureTracePolling();
  },
  onNewPrompt: (prompt) => runAgentPrompt(prompt)
});

const droidsPanel = new DroidsPanel(els.panelHost, {
  postJson,
  onNotice: (msg, who) => setCaption(msg, "", who || "Droids")
});

const helixPanel = new HelixPanel(els.panelHost, {
  postJson,
  onLaunchTrace: (id, label) => openLaunchedTrace(id, label, "train"),
  onNotice: (msg, who) => setCaption(msg, "", who || "Helix")
});

const loomPanel = new LoomPanel(els.panelHost, {
  postJson,
  onLaunchTrace: (id, label) => openLaunchedTrace(id, label, "loom"),
  onNotice: (msg, who) => setCaption(msg, "", who || "Loom")
});

const cortexPanel = new CortexPanel(els.panelHost, {
  postJson,
  getActiveModel: () => driverCfg.model,
  onSelectModel: (modelId) => updateDriverConfig({ model: modelId }),
  onNotice: (msg, who) => setCaption(msg, "", who || "Cortex")
});

function syncDriverControls() {
  if (els.drvCwdSelect) {
    const cwd = String(driverCfg.cwd || "~/workspace");
    if (CWD_PRESETS.has(cwd)) {
      els.drvCwdSelect.value = cwd;
      els.drvCwdForm?.classList.add("hidden");
    } else {
      els.drvCwdSelect.value = "__custom__";
      els.drvCwdForm?.classList.remove("hidden");
      if (els.drvCwdCustom && document.activeElement !== els.drvCwdCustom) els.drvCwdCustom.value = cwd;
    }
  }
  if (els.drvModelSelect) {
    const list = routerModels.length ? routerModels : [{ id: driverCfg.model, target: "gpu", context_window: 131072 }];
    const hasCur = list.some((m) => m.id === driverCfg.model);
    const items = hasCur ? list : [{ id: driverCfg.model, target: "gpu", context_window: 131072 }, ...list];
    els.drvModelSelect.innerHTML = items.map((m) => {
      const b = modelBadgeInfo(m);
      return `<option value="${esc(m.id)}">${esc(m.id)} (${esc(b.label)}, ${esc(formatCtx(m.context_window))})</option>`;
    }).join("");
    els.drvModelSelect.value = driverCfg.model;
    const cur = items.find((m) => m.id === driverCfg.model);
    const b = modelBadgeInfo(cur);
    if (els.drvModelBadge) {
      els.drvModelBadge.className = `chip ${b.cls}`;
      els.drvModelBadge.textContent = b.label;
    }
  }
  if (els.drvWebToggle && els.drvWebLabel) {
    const on = driverCfg.web_enabled !== false;
    els.drvWebToggle.classList.toggle("is-on", on);
    els.drvWebToggle.setAttribute("aria-pressed", String(on));
    els.drvWebLabel.textContent = on ? "Web ON" : "Web OFF";
  }
  if (els.drvModeSelect) {
    els.drvModeSelect.value = driverCfg.mode || "yolo";
  }
}

async function loadDriverConfig() {
  try {
    const r = await fetch("/api/v1/config");
    if (r.ok) {
      const data = await r.json();
      if (data.cwd) driverCfg.cwd = data.cwd;
      if (data.model) driverCfg.model = data.model;
      if (typeof data.web_enabled === "boolean") driverCfg.web_enabled = data.web_enabled;
      if (data.mode) driverCfg.mode = data.mode;
    }
  } catch (_) {}
  syncDriverControls();
}

async function loadRouterModels() {
  try {
    const r = await fetch("/api/v1/models");
    if (r.ok) {
      const data = await r.json();
      routerModels = normalizeModelsList(data);
      if (data.active_model && !driverCfg.model) driverCfg.model = data.active_model;
    }
  } catch (_) {}
  syncDriverControls();
}

async function updateDriverConfig(patch) {
  const prev = { ...driverCfg };
  const next = { ...driverCfg, ...patch };
  const r = await postJson("/api/v1/config", patch);
  if (r.ok) {
    if (r.cwd) next.cwd = r.cwd;
    if (r.model) next.model = r.model;
    if (typeof r.web_enabled === "boolean") next.web_enabled = r.web_enabled;
    if (r.mode) next.mode = r.mode;
    driverCfg = next;
    syncDriverControls();
    if (activeView === "cortex") cortexPanel.render();
    setCaption("Driver settings saved", `${driverCfg.model} · Web ${driverCfg.web_enabled ? "ON" : "OFF"} · ${driverCfg.mode}`, "Config");
  } else {
    driverCfg = prev;
    syncDriverControls();
    setCaption(`Setting refused (HTTP ${r._status})`, r.error || "Invalid config value", "Config");
  }
}

function stopTracePolling() {
  if (tracePollTimer) { clearInterval(tracePollTimer); tracePollTimer = 0; }
}

function ensureTracePolling() {
  stopTracePolling();
  if (activeView !== "agent" || activeTraceTaskId == null) return;
  if (!activeTrace?.running) return;
  tracePollTimer = setInterval(() => {
    if (activeView !== "agent" || activeTraceTaskId == null || !activeTrace?.running) {
      stopTracePolling();
      return;
    }
    refreshTrace(activeTraceTaskId);
  }, 1200);
}

async function refreshTrace(id) {
  if (id == null || traceInFlight) return;
  traceInFlight = true;
  try {
    const r = await fetch(`/api/v1/tasks/trace?id=${encodeURIComponent(id)}`);
    if (!r.ok) return;
    const data = await r.json();
    if (activeTraceTaskId !== id) return;
    activeTrace = data;
    const task = (state?.tasks || []).find((x) => x.id === id) || { id, title: `Task #${id}`, kind: "agent" };
    if (activeView === "agent") agentPanel.setTask(task, data);
    if (data.running) ensureTracePolling();
    else stopTracePolling();
  } catch (_) {
  } finally {
    traceInFlight = false;
  }
}

function switchStageView(view) {
  const valid = new Set(["agent", "droids", "helix", "loom", "cortex", "constellation"]);
  const next = valid.has(view) ? view : "agent";
  activeView = next;
  if (els.viewTabs) {
    els.viewTabs.querySelectorAll(".sv-tab").forEach((b) => b.classList.toggle("is-active", b.dataset.view === next));
  }
  const isConst = next === "constellation";
  stage.setPanelMode(!isConst);
  if (next !== "agent") agentPanel.destroy();
  if (isConst) {
    stopTracePolling();
    els.panelHost.innerHTML = "";
    return;
  }
  if (next === "agent") {
    const task = activeTraceTaskId != null ? ((state?.tasks || []).find((x) => x.id === activeTraceTaskId) || { id: activeTraceTaskId, title: `Task #${activeTraceTaskId}` }) : null;
    agentPanel.setTask(task, activeTrace);
    if (activeTraceTaskId != null) refreshTrace(activeTraceTaskId);
  } else if (next === "droids") {
    stopTracePolling();
    droidsPanel.refresh();
  } else if (next === "helix") {
    stopTracePolling();
    helixPanel.refresh();
  } else if (next === "loom") {
    stopTracePolling();
    loomPanel.refresh();
  } else if (next === "cortex") {
    stopTracePolling();
    cortexPanel.refresh();
  }
}

async function openLaunchedTrace(id, label, kind) {
  activeTraceTaskId = Number(id);
  activeTrace = { ok: true, id: activeTraceTaskId, running: true, pid: 0, events: [] };
  switchStageView("agent");
  const placeholder = { id: activeTraceTaskId, title: label || `Task #${id}`, kind: kind || "agent", model: driverCfg.model, cwd: driverCfg.cwd, web_enabled: driverCfg.web_enabled, mode: driverCfg.mode };
  agentPanel.setTask(placeholder, activeTrace);
  setCaption(`Started #${id}`, `Streaming live ${kind || "agent"} trace...`, kind === "train" ? "Train" : kind === "loom" ? "Loom" : "Agent");
  await refreshState();
  await refreshTrace(activeTraceTaskId);
  ensureTracePolling();
}

async function openTaskOnBestView(t) {
  if (!t) return;
  if (activeView === "agent" && activeTraceTaskId === t.id) return;
  const isDiff = t.figure === "diff" && (t.has_patch || (t.before_lines && t.before_lines.length) || (t.after_lines && t.after_lines.length));
  if (isDiff) {
    switchStageView("constellation");
    stage.projectTask(t);
    setCaption(t.title, `${t.attribution} · stage ${t.stage}/6 ${t.stage_label} · ${t.safety}`, "Stage");
    return;
  }
  const hasTraceHint = t.kind === "agent" || t.kind === "train" || t.kind === "loom" || t.running || t.trace_path;
  if (hasTraceHint) {
    activeTraceTaskId = t.id;
    activeTrace = null;
    switchStageView("agent");
    agentPanel.setTask(t, { running: Boolean(t.running), events: [] });
    await refreshTrace(t.id);
    return;
  }
  // Probe trace endpoint once; fall back cleanly to Constellation/Figure view if no trace exists.
  try {
    const r = await fetch(`/api/v1/tasks/trace?id=${encodeURIComponent(t.id)}`);
    if (r.ok) {
      const data = await r.json();
      if (data.running || (Array.isArray(data.events) && data.events.length > 0)) {
        activeTraceTaskId = t.id;
        activeTrace = data;
        switchStageView("agent");
        agentPanel.setTask(t, data);
        if (data.running) ensureTracePolling();
        return;
      }
    }
  } catch (_) {}
  switchStageView("constellation");
  stage.projectTask(t);
  setCaption(t.title, `${t.attribution} · stage ${t.stage}/6 ${t.stage_label} · ${t.safety}`, "Stage");
}

function isOmQuickRepairTitle(text) {
  const s = String(text || "").trim();
  return /\brepair\b.*\.om\b/i.test(s) || /\bomc\s+error\b.*\.om\b/i.test(s) || /\bfix\b.*\.om\b/i.test(s);
}

// ---------------- actions ----------------
async function runAgentPrompt(promptText) {
  const clean = String(promptText || "").trim();
  if (!clean) return;
  const suffix = attached.length ? ` [att: ${attached.join(", ")}]` : "";
  clearAttach();
  addTranscript("You", clean);
  setCaption(clean, `Launching on ${driverCfg.model} (Web ${driverCfg.web_enabled ? "ON" : "OFF"}, ${driverCfg.mode})...`, "Agent");
  const r = await postJson("/api/v1/agent/run", {
    prompt: clean + suffix,
    cwd: driverCfg.cwd,
    model: driverCfg.model,
    web_enabled: driverCfg.web_enabled !== false,
    mode: driverCfg.mode || "yolo",
    task_id: 0
  });
  if (!r.ok || !r.id) {
    setCaption("Couldn't start agent run", r.error || `HTTP ${r._status}`, "System");
    addTranscript("System", `Agent run failed: ${r.error || r._status}`);
    return;
  }
  await openLaunchedTrace(r.id, clean, "agent");
  rail.openTaskById(r.id);
}

async function createTask(title) {
  const clean = String(title || "").trim();
  if (!clean) return;
  if (!isOmQuickRepairTitle(clean)) {
    await runAgentPrompt(clean);
    return;
  }
  const suffix = attached.length ? ` [att: ${attached.join(", ")}]` : "";
  const r = await postJson("/api/v1/tasks/create", { title: clean + suffix, tab: 0 });
  clearAttach();
  if (!r.ok) {
    setCaption("Couldn't add that task", r.error || "", "System");
    return;
  }
  setCaption(clean, r.auto_dispatch ? `Task #${r.id} auto-dispatched: streaming live stages over SSE` : `Task #${r.id} queued in OMDS01 (rev ${r.rev})`, "You");
  addTranscript("Task", `Added #${r.id}: ${clean}${r.auto_dispatch ? " (live auto-dispatch)" : ""}`);
  stage.pulse("dispatch");
  await refreshState();
  if (r.auto_dispatch) {
    switchStageView("constellation");
    rail.openTaskById(r.id);
  } else {
    rail.flash(r.id);
  }
}

async function submitDockText(text) {
  const clean = String(text || "").trim();
  if (!clean) return;
  if (activeView === "constellation") {
    await sendTurn(clean);
    return;
  }
  await createTask(clean);
}

async function sendTurn(text) {
  const clean = String(text || "").trim();
  if (!clean) return;
  if (activeView === "agent") {
    await runAgentPrompt(clean);
    return;
  }
  addTranscript("You", clean);
  setCaption(clean, "Routing to the coordinator...", "You");
  const r = await postJson("/api/v1/voice/turn", { text: clean });
  const who = r.source || "Coordinator";
  const reply = r.reply || r.error || "Dispatched.";
  addTranscript(who, reply);
  setCaption(reply, r.task_id ? `Linked to task #${r.task_id}` : "", who);
  await refreshState();
  if (r.task_id) {
    const t = state?.tasks?.find((x) => x.id === r.task_id);
    if (t?.auto_dispatch) rail.openTaskById(r.task_id);
    else rail.flash(r.task_id);
  }
  if (voice.liveMode && !voice.muted) {
    voice.speakLocal(reply, {
      onStart: () => els.ribbon.classList.add("is-speaking"),
      onEnd: () => els.ribbon.classList.remove("is-speaking")
    });
  }
}

async function runInspector(targetPath = "") {
  const fp = targetPath || stage.activeTask?.file_path || "/Users/drakestapleton/workspace/omega-droids/cockpit/src/coordinator.om";
  els.cmdOut.classList.remove("hidden");
  els.cmdOut.textContent = `omega-inspector scan --strict ${fp} …`;
  const r = await postJson("/api/v1/inspect", { path: fp });
  const out = String(r.output || "").trim() || `rc=${r.rc}`;
  els.cmdOut.textContent = out;
  stage.setInspectorOutput(out);
  setCaption(`omega-inspector rc=${r.rc ?? "?"}`, out.replace(/\s+/g, " ").slice(0, 140), "Tier-0");
  stage.pulse("verify");
}

async function testOmcg() {
  els.cmdOut.classList.remove("hidden");
  els.cmdOut.textContent = "POST /api/v1/write → /boot/efi/EFI/boot.efi (must be refused) …";
  const r = await postJson("/api/v1/write", { path: "/boot/efi/EFI/boot.efi", content: "blocked" });
  const refused = r._status === 403;
  els.cmdOut.textContent = `HTTP ${r._status} ${refused ? "refused (expected)" : "UNEXPECTED"}\n${JSON.stringify(Object.fromEntries(Object.entries(r).filter(([k]) => k !== "_status")))}`;
  setCaption(refused ? "OMCG01 guard held: write refused" : "OMCG01 guard did NOT refuse", `HTTP ${r._status} · reason ${r.reason_code ?? r.error ?? "?"}`, "Tier-0");
}

function clearAttach() {
  attached = [];
  els.attachInput.value = "";
  els.attachPill.classList.add("hidden");
}

// ---------------- popover ----------------
function setPopover(open) {
  els.pop.classList.toggle("is-open", open);
  els.pop.setAttribute("aria-hidden", String(!open));
  els.statusPill.setAttribute("aria-expanded", String(open));
}
els.statusPill.onclick = (e) => { e.stopPropagation(); setPopover(!els.pop.classList.contains("is-open")); };
els.popClose.onclick = () => setPopover(false);
document.addEventListener("pointerdown", (e) => {
  if (els.pop.classList.contains("is-open") && !els.pop.contains(e.target) && !els.statusPill.contains(e.target)) setPopover(false);
});
els.btnInspect.onclick = runInspector;
els.btnOmcg.onclick = testOmcg;

// ---------------- tour ----------------
const spotTargets = { stage: els.viewport, quick: els.quickForm, rail: els.rail, dock: document.getElementById("dock") };
function openTour() { els.tour.classList.remove("hidden"); els.tourStart.focus(); }
function closeTour() {
  els.tour.classList.add("hidden");
  Object.values(spotTargets).forEach((t) => t?.classList.remove("spotlight"));
  try { localStorage.setItem("omega_studio_tour_v2", "1"); } catch (_) {}
}
els.helpBtn.onclick = openTour;
els.tourClose.onclick = closeTour;
els.tourStart.onclick = closeTour;
els.tour.addEventListener("pointerdown", (e) => { if (e.target === els.tour) closeTour(); });
els.tour.querySelectorAll(".tour-steps li").forEach((li) => {
  const t = spotTargets[li.dataset.spot];
  li.addEventListener("mouseenter", () => t?.classList.add("spotlight"));
  li.addEventListener("mouseleave", () => t?.classList.remove("spotlight"));
});
document.querySelectorAll(".preset").forEach((b) => {
  b.addEventListener("click", async () => {
    if (!els.tour.classList.contains("hidden")) closeTour();
    els.quickPresets.classList.remove("is-open");
    await createTask(b.dataset.preset);
  });
});

// ---------------- stage chrome ----------------
els.btnTranscript.onclick = () => setTranscriptOpen(!els.transcript.classList.contains("is-open"));
els.transcriptClose.onclick = () => setTranscriptOpen(false);

// ---------------- dock ----------------
const syncSend = () => { els.btnSend.disabled = !els.dockInput.value.trim(); };
els.dockInput.addEventListener("input", syncSend);
els.dockInput.addEventListener("keydown", (e) => {
  if (e.key === "Enter" && !e.isComposing) {
    e.preventDefault();
    const v = els.dockInput.value;
    els.dockInput.value = "";
    syncSend();
    submitDockText(v);
  }
});
els.btnSend.onclick = () => { const v = els.dockInput.value; els.dockInput.value = ""; syncSend(); submitDockText(v); };
els.btnAttach.onclick = () => els.attachInput.click();
els.attachInput.onchange = () => {
  attached = Array.from(els.attachInput.files || []).map((f) => f.name);
  els.attachPill.textContent = attached.length ? `${attached.length === 1 ? attached[0] : attached.length + " files"} ×` : "";
  els.attachPill.title = attached.length ? `${attached.join(", ")} (click to remove)` : "";
  els.attachPill.classList.toggle("hidden", !attached.length);
};
els.attachPill.onclick = clearAttach;

// Drop-in: drag files anywhere onto the stage. Only names travel with the task; bytes stay on this Mac.
let dragDepth = 0;
const setAttached = (names) => {
  attached = names;
  els.attachPill.textContent = attached.length ? `${attached.length === 1 ? attached[0] : attached.length + " files"} ×` : "";
  els.attachPill.title = attached.length ? `${attached.join(", ")} (click to remove)` : "";
  els.attachPill.classList.toggle("hidden", !attached.length);
};
els.stage.addEventListener("dragenter", (e) => {
  if (![...(e.dataTransfer?.types || [])].includes("Files")) return;
  e.preventDefault();
  if (dragDepth++ === 0) els.stage.classList.add("is-dropping");
});
els.stage.addEventListener("dragover", (e) => { if (els.stage.classList.contains("is-dropping")) e.preventDefault(); });
els.stage.addEventListener("dragleave", () => { if (--dragDepth <= 0) { dragDepth = 0; els.stage.classList.remove("is-dropping"); } });
els.stage.addEventListener("drop", (e) => {
  e.preventDefault();
  dragDepth = 0;
  els.stage.classList.remove("is-dropping");
  const names = [...(e.dataTransfer?.files || [])].map((f) => f.name);
  if (!names.length) return;
  setAttached(names);
  els.dockInput.focus();
  setCaption(`Attached ${names.length === 1 ? names[0] : names.length + " files"}`, "Names go with your next message or task; files stay on this Mac.", "You");
});
els.voiceSelect.onchange = () => {
  voice.setVoice(els.voiceSelect.value);
  try { localStorage.setItem("omega_studio_voice", els.voiceSelect.value); } catch (_) {}
  setCaption(`Voice: ${els.voiceSelect.selectedOptions[0]?.textContent || "Best available"}`, "Used for spoken replies in Live Voice.", "Voice");
};

els.btnTalk.addEventListener("pointerdown", (e) => {
  if (e.button !== 0) return;
  els.btnTalk.setPointerCapture?.(e.pointerId);
  voice.startHoldToTalk();
});
const endTalk = () => { if (voice.recording) voice.stopHoldToTalk(); };
els.btnTalk.addEventListener("pointerup", endTalk);
els.btnTalk.addEventListener("pointercancel", endTalk);
els.btnTalk.addEventListener("contextmenu", (e) => e.preventDefault());
els.btnLive.onclick = () => voice.toggleLiveMode();
els.btnMute.onclick = () => voice.setMuted(!voice.muted);

// ---------------- quick add ----------------
els.quickForm.onsubmit = (e) => {
  e.preventDefault();
  const v = els.quickInput.value;
  els.quickInput.value = "";
  createTask(v);
};
els.quickInput.addEventListener("focus", () => els.quickPresets.classList.add("is-open"));
els.quickInput.addEventListener("blur", () => setTimeout(() => {
  if (!els.quickPresets.contains(document.activeElement)) els.quickPresets.classList.remove("is-open");
}, 160));

// ---------------- resizable divider ----------------
const RAIL_KEY = "omega_studio_rail_px";
function setRail(px, persist = false) {
  const total = els.shell.getBoundingClientRect().width;
  const clamped = Math.round(Math.max(320, Math.min(total * 0.58, px)));
  els.shell.style.setProperty("--rail-w", `${clamped}px`);
  if (persist) try { localStorage.setItem(RAIL_KEY, String(clamped)); } catch (_) {}
}
(() => {
  const saved = Number(localStorage.getItem(RAIL_KEY) || 0);
  if (saved > 0) setRail(saved);
})();
let drag = null;
els.divider.addEventListener("pointerdown", (e) => {
  if (e.button !== 0) return;
  els.divider.setPointerCapture(e.pointerId);
  drag = { raf: 0, x: e.clientX };
  els.divider.classList.add("is-dragging");
  els.shell.classList.add("is-resizing");
});
els.divider.addEventListener("pointermove", (e) => {
  if (!drag) return;
  drag.x = e.clientX;
  if (drag.raf) return;
  drag.raf = requestAnimationFrame(() => {
    drag.raf = 0;
    const r = els.shell.getBoundingClientRect();
    setRail(r.right - drag.x - 4);
  });
});
const endDrag = () => {
  if (!drag) return;
  cancelAnimationFrame(drag.raf);
  drag = null;
  els.divider.classList.remove("is-dragging");
  els.shell.classList.remove("is-resizing");
  setRail(els.rail.getBoundingClientRect().width, true);
  stage.resize();
};
els.divider.addEventListener("pointerup", endDrag);
els.divider.addEventListener("pointercancel", endDrag);
els.divider.addEventListener("dblclick", () => {
  els.shell.style.setProperty("--rail-w", "35%");
  try { localStorage.removeItem(RAIL_KEY); } catch (_) {}
  setCaption("Layout reset", "65% stage · 35% tasks", "System");
});
els.divider.addEventListener("keydown", (e) => {
  if (e.key !== "ArrowLeft" && e.key !== "ArrowRight") return;
  e.preventDefault();
  const w = els.rail.getBoundingClientRect().width;
  setRail(w + (e.key === "ArrowLeft" ? 24 : -24), true);
});

// ---------------- keyboard (extras; every action also has a mouse control) ----------------
let spaceHeld = false;
window.addEventListener("keydown", (e) => {
  const tag = (e.target?.tagName || "").toLowerCase();
  const typing = tag === "input" || tag === "textarea" || tag === "select" || e.target?.isContentEditable;
  if (e.key === "Escape") {
    if (!els.tour.classList.contains("hidden")) return closeTour();
    if (els.pop.classList.contains("is-open")) return setPopover(false);
    if (els.transcript.classList.contains("is-open")) return setTranscriptOpen(false);
    if (typing) return e.target.blur();
    rail.handleKey(e);
    return;
  }
  if (typing) return;
  if (e.key === "?") { e.preventDefault(); els.tour.classList.contains("hidden") ? openTour() : closeTour(); return; }
  if (e.key === " " && !e.repeat && !spaceHeld && els.tour.classList.contains("hidden")) {
    e.preventDefault();
    spaceHeld = true;
    voice.startHoldToTalk();
    return;
  }
  if (rail.handleKey(e)) e.preventDefault();
});
window.addEventListener("keyup", (e) => {
  if (e.key === " " && spaceHeld) { spaceHeld = false; voice.stopHoldToTalk(); }
});

// ---------------- top control bar wiring ----------------
els.viewTabs?.addEventListener("click", (e) => {
  const btn = e.target.closest(".sv-tab");
  if (!btn) return;
  switchStageView(btn.dataset.view);
});
els.drvCwdSelect?.addEventListener("change", () => {
  const val = els.drvCwdSelect.value;
  if (val === "__custom__") {
    els.drvCwdForm?.classList.remove("hidden");
    if (els.drvCwdCustom) {
      els.drvCwdCustom.value = driverCfg.cwd || "";
      els.drvCwdCustom.focus();
    }
  } else {
    els.drvCwdForm?.classList.add("hidden");
    updateDriverConfig({ cwd: val });
  }
});
els.drvCwdForm?.addEventListener("submit", (e) => {
  e.preventDefault();
  const val = els.drvCwdCustom?.value.trim();
  if (val) updateDriverConfig({ cwd: val });
});
els.drvModelSelect?.addEventListener("change", () => {
  updateDriverConfig({ model: els.drvModelSelect.value });
});
els.drvWebToggle?.addEventListener("click", () => {
  updateDriverConfig({ web_enabled: !(driverCfg.web_enabled !== false) });
});
els.drvModeSelect?.addEventListener("change", () => {
  updateDriverConfig({ mode: els.drvModeSelect.value });
});

// ---------------- boot ----------------
addTranscript("System", "Omega Studio loaded: local hub, zero trackers, zero external fonts or scripts.");
syncDriverControls();
switchStageView("agent");
loadDriverConfig().then(() => loadRouterModels());
refreshState();
connectSse();
try {
  if (!localStorage.getItem("omega_studio_tour_v2")) setTimeout(openTour, 450);
} catch (_) {}
