// cockpit/ui/tasks.mjs
// Right rail: tasks & approvals. Keyed DOM reconciliation (no flashing on SSE updates),
// tactile ring check-off, multi-stage progress, live thumbnails, in-place detail with rapid-fire stepper.
// Pure vanilla ESM. Owned by ui-craft.

export const STAGES = ["Queued", "Omegese Dispatched", "Droid Working", "Built omc", "Verified", "Ready for review"];

export function esc(str) {
  return String(str ?? "")
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

export function attrKey(attr) {
  // Order matters: "Qwen4 · checked by droids" is Qwen4's work, verified by droids, so it must stay gold.
  const k = String(attr || "").toLowerCase();
  if (k.includes("qwen")) return "qwen4";
  if (k.includes("tier")) return "tier0";
  if (k.includes("droid")) return "droid";
  return "qwen4";
}

export function taskStatus(t) {
  if (t.tab === "resolved") return { key: "resolved", label: "Resolved" };
  if (t.stage >= 6) return { key: "ready", label: "Ready for review" };
  if (t.stage <= 1) return { key: "queued", label: t.tab === "scheduled" ? "Scheduled" : t.tab === "suggested" ? "Suggested" : "Queued" };
  return { key: "working", label: "Working" };
}

// step_text arrives fixed-width padded ("Ready for review     0 hazards"); drop the redundant status word.
export function cleanStep(t) {
  const parts = String(t.step_text || "").split(/\s{2,}/).map((s) => s.trim()).filter(Boolean);
  const redundant = new Set(["ready for review", "resolved", "queued", "working", String(t.stage_label || "").toLowerCase()]);
  if (parts.length > 1 && redundant.has(parts[0].toLowerCase())) parts.shift();
  return parts.join(" · ");
}

const CHEV = `<svg class="g-chev" width="10" height="10" viewBox="0 0 10 10" aria-hidden="true"><path d="M2 3.5 5 6.5 8 3.5" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>`;

function ringSvg() {
  return `<svg viewBox="0 0 20 20" aria-hidden="true"><circle class="ring-fill" cx="10" cy="10" r="9"/><circle class="ring-track" cx="10" cy="10" r="8.6"/><path class="ring-check" d="M6.2 10.3 8.8 12.8 13.9 7.6"/></svg>`;
}

function ringHtml(status, id, interactive = true) {
  const cls = `ring r-${status.key}`;
  if (interactive && status.key === "ready") {
    return `<button class="${cls}" data-act="approve" data-id="${id}" type="button" title="Approve &amp; mark as done" aria-label="Approve and mark as done">${ringSvg()}</button>`;
  }
  if (interactive && status.key === "resolved") {
    return `<button class="${cls}" data-act="undo" data-id="${id}" type="button" title="Undo (OMBTJ01): reopen" aria-label="Undo and reopen">${ringSvg()}</button>`;
  }
  return `<span class="${cls}" title="${esc(status.label)}">${ringSvg()}</span>`;
}

export function stagesHtml(stage, { lg = false, resolved = false } = {}) {
  let html = `<div class="stages${lg ? " lg" : ""}${stage >= 6 ? " is-complete" : ""}${resolved ? " is-resolved" : ""}" role="progressbar" aria-valuemin="0" aria-valuemax="6" aria-valuenow="${stage}">`;
  for (let i = 1; i <= 6; i++) {
    const cls = i < stage || (i === stage && stage >= 6) ? "is-done" : i === stage ? "is-active" : "";
    html += `<div class="seg ${cls}" title="${i}. ${STAGES[i - 1]}"><i></i></div>`;
  }
  return html + "</div>";
}

// Honest fallback thumbnails (used until figures.mjs provides renderTaskThumbnail).
export function fallbackThumbSvg(task) {
  const f = task.figure;
  const vb = `viewBox="0 0 88 56" preserveAspectRatio="xMidYMid meet" width="100%" height="100%"`;
  if (f === "diff") {
    return `<svg ${vb} aria-hidden="true"><rect x="6" y="8" width="34" height="4" rx="2" fill="var(--err)" opacity=".8"/><rect x="6" y="17" width="28" height="4" rx="2" fill="var(--ink-3)"/><rect x="6" y="26" width="31" height="4" rx="2" fill="var(--ink-3)"/><line x1="44" y1="6" x2="44" y2="50" stroke="var(--line-strong)"/><rect x="48" y="8" width="34" height="4" rx="2" fill="var(--ok)"/><rect x="48" y="17" width="30" height="4" rx="2" fill="var(--ok)" opacity=".75"/><rect x="48" y="26" width="24" height="4" rx="2" fill="var(--ink-3)"/><rect x="48" y="35" width="28" height="4" rx="2" fill="var(--ink-3)"/></svg>`;
  }
  if (f === "lean") {
    return `<svg ${vb} aria-hidden="true"><path d="M44 8 58 13.5V25c0 9-6.5 15-14 18-7.5-3-14-9-14-18V13.5Z" fill="var(--tier0-soft)" stroke="var(--tier0)" stroke-width="1.4"/><path d="M38 25.5 42.5 30 51 21" fill="none" stroke="var(--ok)" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>`;
  }
  if (f === "preview") {
    return `<svg ${vb} aria-hidden="true"><rect x="8" y="7" width="72" height="42" rx="4" fill="none" stroke="var(--line-strong)" stroke-width="1.2"/><line x1="8" y1="15" x2="80" y2="15" stroke="var(--line-strong)"/><circle cx="13" cy="11" r="1.4" fill="var(--ink-3)"/><circle cx="18" cy="11" r="1.4" fill="var(--ink-3)"/><rect x="14" y="21" width="24" height="20" rx="3" fill="var(--accent-soft)" stroke="var(--accent)" stroke-width="1"/><rect x="44" y="22" width="28" height="4" rx="2" fill="var(--ink-2)"/><rect x="44" y="30" width="20" height="4" rx="2" fill="var(--ink-3)"/></svg>`;
  }
  // chart: axes only + NOT_RUN until a measured series exists (no fabricated curve)
  const done = Math.max(0, Math.min(6, task.stage || 0));
  let bars = "";
  for (let i = 0; i < 6; i++) bars += `<rect x="${14 + i * 11}" y="40" width="7" height="3" rx="1.5" fill="${i < done ? "var(--info)" : "var(--line-strong)"}"/>`;
  return `<svg ${vb} aria-hidden="true"><line x1="10" y1="8" x2="10" y2="46" stroke="var(--line-strong)"/><line x1="10" y1="46" x2="82" y2="46" stroke="var(--line-strong)"/><line x1="12" y1="30" x2="80" y2="30" stroke="var(--ink-3)" stroke-dasharray="2 3"/><text x="46" y="24" text-anchor="middle" font-family="ui-monospace, SF Mono, monospace" font-size="7" fill="var(--ink-2)">NOT_RUN</text>${bars}</svg>`;
}

function taskSig(t) {
  return [
    t.tab, t.stage, t.stage_label, t.attribution, t.title, t.step_text, t.undo_id,
    t.reply, t.safety, t.wire, t.auto_dispatch, t.file_path, t.omc_rc, t.inspector_rc,
    t.has_patch, t.applied, t.undo_sha, t.omc_error, t.inspector_output,
    t.kind, t.model, t.running, t.pid,
    (t.before_lines || []).length, (t.after_lines || []).length
  ].join("\u0001");
}

export class TaskRail {
  constructor({ listEl, detailEl, tabsEl, tabInkEl, counts, toastEl, renderThumb, onSelectTask, onBackToList, onApprove, onApply, onUndo, onAdvance, onReply }) {
    Object.assign(this, { listEl, detailEl, tabsEl, tabInkEl, counts, toastEl, renderThumb, onSelectTask, onBackToList, onApprove, onApply, onUndo, onAdvance, onReply });
    this.tasks = [];
    this.byId = new Map();
    this.activeTab = "all";
    this.selectedId = null;
    this.ladderOpen = false;
    this.collapsed = { important: false, resolved: false };
    this.rowEls = new Map(); // id -> { wrap, sig, group }
    this.structureKey = "";
    this.firstPaint = true;
    this.checking = new Set();
    this.order = [];
    this.detailSig = "";
    this.toastTimer = 0;

    this.tabsEl.addEventListener("click", (e) => {
      const btn = e.target.closest(".tab");
      if (!btn) return;
      this.setTab(btn.dataset.tab);
    });
    this.listEl.addEventListener("click", (e) => this._onListClick(e));
    this.listEl.addEventListener("keydown", (e) => {
      if ((e.key === "Enter" || e.key === " ") && e.target.classList?.contains("task-row")) {
        e.preventDefault();
        this.openTaskById(Number(e.target.dataset.id));
      }
    });
    window.addEventListener("resize", () => this._syncInk());
  }

  // ---------- data ----------
  setTasks(tasks) {
    this.tasks = Array.isArray(tasks) ? tasks : [];
    this.byId = new Map(this.tasks.map((t) => [t.id, t]));
    const n = (tab) => this.tasks.filter((t) => t.tab === tab).length;
    const sug = n("suggested");
    const sch = n("scheduled");
    if (this.counts.all) this.counts.all.textContent = String(n("important") + n("resolved"));
    this._setCount(this.counts.suggested, sug);
    this._setCount(this.counts.scheduled, sch);
    this.render();
  }

  _setCount(el, v) {
    if (!el) return;
    if (el.textContent !== String(v)) {
      el.textContent = String(v);
      el.animate?.([{ transform: "scale(1.35)" }, { transform: "scale(1)" }], { duration: 360, easing: "cubic-bezier(.34,1.56,.64,1)" });
    }
    el.classList.toggle("is-zero", v === 0);
  }

  setTab(tab) {
    if (!tab || tab === this.activeTab) {
      if (this.selectedId != null) this.closeDetail();
      return;
    }
    this.activeTab = tab;
    this.tabsEl.querySelectorAll(".tab").forEach((b) => b.classList.toggle("is-active", b.dataset.tab === tab));
    this._syncInk();
    const wasDetail = this.selectedId != null;
    this.selectedId = null;
    this.structureKey = "";
    this.render();
    if (wasDetail) this.onBackToList?.();
  }

  _syncInk() {
    const active = this.tabsEl.querySelector(".tab.is-active");
    if (!active || !this.tabInkEl) return;
    this.tabInkEl.style.left = `${active.offsetLeft}px`;
    this.tabInkEl.style.width = `${active.offsetWidth}px`;
  }

  _groups() {
    const by = (tab) => this.tasks.filter((t) => t.tab === tab);
    if (this.activeTab === "suggested") return [{ key: "suggested", label: "Suggested", meta: "click to preview", items: by("suggested"), empty: "No suggestions right now." }];
    if (this.activeTab === "scheduled") return [{ key: "scheduled", label: "Scheduled", meta: "Tier-0 patrols", items: by("scheduled"), empty: "Nothing scheduled." }];
    return [
      { key: "important", label: "Important", meta: "live", items: by("important"), empty: "All clear. Add a task above to queue it for the droids." },
      { key: "resolved", label: "Resolved", meta: "OMBTJ01 undo", items: by("resolved"), empty: "Approved tasks land here, each one undoable." }
    ];
  }

  visibleOrder() {
    return this._groups().flatMap((g) => g.items);
  }

  // ---------- render ----------
  render() {
    if (this.selectedId != null) {
      const task = this.byId.get(this.selectedId);
      if (task) {
        this.listEl.classList.add("hidden");
        this.detailEl.classList.remove("hidden");
        this._renderDetail(task);
        return;
      }
      this.selectedId = null;
    }
    const wasHidden = this.listEl.classList.contains("hidden");
    this.detailEl.classList.add("hidden");
    this.listEl.classList.remove("hidden");
    if (wasHidden) {
      this.listEl.classList.remove("slide-back");
      void this.listEl.offsetWidth;
      this.listEl.classList.add("slide-back");
    }
    this._renderList();
    requestAnimationFrame(() => this._syncInk());
  }

  _renderList() {
    const groups = this._groups();
    const key = this.activeTab + ":" + groups.map((g) => g.key).join(",");
    if (key !== this.structureKey) {
      this.structureKey = key;
      this.rowEls.clear();
      this.listEl.innerHTML = groups
        .map(
          (g) => `
        <section class="group" data-group="${g.key}">
          <button class="group-hdr" type="button" data-act="toggle-group" data-group="${g.key}" aria-expanded="${!this.collapsed[g.key]}">
            <span>${g.label}</span><span class="g-count tnum">· <span data-count>0</span></span>${CHEV}
            <span class="g-meta">${esc(g.meta)}</span>
          </button>
          <div class="group-body${this.collapsed[g.key] ? " is-collapsed" : ""}"><div class="group-inner" data-inner></div></div>
        </section>`
        )
        .join("");
    }
    let stagger = 0;
    for (const g of groups) {
      const sec = this.listEl.querySelector(`.group[data-group="${g.key}"]`);
      const inner = sec.querySelector("[data-inner]");
      sec.querySelector("[data-count]").textContent = String(g.items.length);
      const want = new Set(g.items.map((t) => t.id));

      // leave
      for (const [id, rec] of this.rowEls) {
        if (rec.group === g.key && !want.has(id)) {
          this.rowEls.delete(id);
          this._leave(rec.wrap);
        }
      }
      // enter / update / order
      let prev = null;
      for (const t of g.items) {
        let rec = this.rowEls.get(t.id);
        const sig = taskSig(t) + (this.selectedId === t.id ? "\u0002sel" : "");
        if (!rec) {
          const wrap = document.createElement("div");
          wrap.className = "row-wrap";
          wrap.dataset.id = String(t.id);
          wrap.innerHTML = this._rowHtml(t);
          this._mountThumb(wrap, t);
          rec = { wrap, sig, group: g.key };
          this.rowEls.set(t.id, rec);
          if (this.firstPaint) {
            wrap.style.animationDelay = `${stagger * 40}ms`;
            stagger++;
          }
          wrap.classList.add("is-entering");
          wrap.addEventListener("animationend", () => { wrap.classList.remove("is-entering"); wrap.style.animationDelay = ""; }, { once: true });
        } else if (rec.sig !== sig && !this.checking.has(t.id)) {
          rec.wrap.innerHTML = this._rowHtml(t);
          this._mountThumb(rec.wrap, t);
          rec.sig = sig;
        }
        const anchor = prev ? prev.nextSibling : inner.firstChild;
        if (rec.wrap !== anchor) inner.insertBefore(rec.wrap, anchor);
        prev = rec.wrap;
      }
      let empty = inner.querySelector(".empty-note");
      if (!g.items.length && !empty) {
        empty = document.createElement("div");
        empty.className = "empty-note";
        empty.textContent = g.empty;
        inner.appendChild(empty);
      } else if (g.items.length && empty) {
        empty.remove();
      }
    }
    this.firstPaint = false;
  }

  _leave(wrap) {
    if (!wrap.isConnected) return;
    wrap.classList.add("is-leaving");
    const done = () => wrap.remove();
    wrap.addEventListener("transitionend", done, { once: true });
    setTimeout(done, 600);
  }

  _rowHtml(t) {
    const st = t.running ? { key: "working", label: "Running" } : taskStatus(t);
    const step = cleanStep(t);
    const working = st.key === "working";
    const kindChip = t.kind && (t.kind === "agent" || t.kind === "train" || t.kind === "loom")
      ? `<span class="chip ${t.kind === "train" ? "chip-qwen4" : t.kind === "loom" ? "chip-tier0" : "chip-droid"}">${esc(t.kind)}</span>`
      : "";
    return `
      <div class="task-row${this.selectedId === t.id ? " is-selected" : ""}" data-id="${t.id}" role="listitem" tabindex="0" aria-label="${esc(t.title)}, ${esc(st.label)}">
        ${ringHtml(st, t.id)}
        <div class="r-main">
          <div class="r-top">
            <span class="r-title">${esc(t.title)}</span>
            <span class="r-meta">${working || st.key === "queued" ? `${t.stage}/6` : `#${t.id}`}</span>
          </div>
          <div class="r-sub">
            <span class="r-status s-${st.key}">${esc(st.label)}</span>
            ${kindChip}
            ${step ? `<span class="r-step">${esc(step)}</span>` : `<span class="r-step" style="visibility:hidden">.</span>`}
            <span class="r-attr chip chip-${attrKey(t.attribution)}">${esc(t.attribution)}</span>
          </div>
          ${working ? `
          <div class="r-thumb-strip">
            <div class="thumb-slot" data-thumb></div>
            <div class="r-progress">
              <div class="r-progress-cap"><b>${esc(STAGES[t.stage - 1] || t.stage_label)}</b><span>stage ${t.stage} of 6</span></div>
              ${stagesHtml(t.stage)}
              <div class="r-progress-cap"><span class="mono">${esc(String(t.wire || "").split(" ").slice(0, 2).join(" "))}</span><span>${esc(t.safety || "")}</span></div>
            </div>
          </div>` : ""}
        </div>
      </div>`;
  }

  _mountThumb(wrap, t) {
    const slot = wrap.querySelector("[data-thumb]");
    if (!slot) return;
    try {
      if (this.renderThumb) this.renderThumb(slot, t);
      else slot.innerHTML = fallbackThumbSvg(t);
    } catch (_) {
      slot.innerHTML = fallbackThumbSvg(t);
    }
  }

  _onListClick(e) {
    const actEl = e.target.closest("[data-act]");
    if (actEl) {
      const act = actEl.dataset.act;
      if (act === "toggle-group") {
        const g = actEl.dataset.group;
        this.collapsed[g] = !this.collapsed[g];
        actEl.setAttribute("aria-expanded", String(!this.collapsed[g]));
        actEl.nextElementSibling.classList.toggle("is-collapsed", this.collapsed[g]);
        return;
      }
      e.stopPropagation();
      const id = Number(actEl.dataset.id);
      if (act === "approve") return this.checkOff(id);
      if (act === "undo") return this.onUndo?.(id);
    }
    const row = e.target.closest(".task-row");
    if (row) this.openTaskById(Number(row.dataset.id));
  }

  // ---------- tactile check-off ----------
  async checkOff(id) {
    if (this.checking.has(id)) return;
    const t = this.byId.get(id);
    if (!t) return;
    this.checking.add(id);
    const row = this.rowEls.get(id)?.wrap.querySelector(".task-row");
    if (row) {
      row.classList.add("is-checking");
      const burst = document.createElement("span");
      burst.className = "burst";
      burst.innerHTML = Array.from({ length: 8 }, (_, i) => `<i style="--a:${i * 45 + 12}deg;animation-delay:${80 + (i % 2) * 40}ms"></i>`).join("");
      const halo = document.createElement("span");
      halo.className = "ring-halo";
      row.append(burst, halo);
    }
    await new Promise((r) => setTimeout(r, 560));
    try {
      if (t.has_patch && !t.applied && this.onApply) {
        const res = await this.onApply(id);
        if (res && res.ok) this.toast(t, "Patch applied (OMBTJ01 undoable)");
      } else {
        await this.onApprove?.(id);
        this.toast(t);
      }
    } finally {
      this.checking.delete(id);
    }
  }

  toast(t, label = "Marked done") {
    if (!this.toastEl) return;
    clearTimeout(this.toastTimer);
    this.toastEl.innerHTML = `
      <span class="t-check"><svg width="14" height="14" viewBox="0 0 16 16"><path d="M3.5 8.4 6.6 11.4 12.6 5" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg></span>
      <span class="t-msg">${esc(label)} <span>· ${esc(t.title)}</span></span>
      <button type="button" data-undo="${t.id}">Undo</button>`;
    this.toastEl.querySelector("button").onclick = () => {
      this.hideToast();
      this.onUndo?.(t.id);
    };
    this.toastEl.classList.add("is-on");
    this.toastTimer = setTimeout(() => this.hideToast(), 6500);
  }

  hideToast() {
    this.toastEl?.classList.remove("is-on");
  }

  // ---------- detail ----------
  openTaskById(id, dir = 0) {
    const t = this.byId.get(id);
    if (!t) return;
    // Pull the task's tab into view if it lives elsewhere (e.g. created into Important while on Suggested).
    const tabFor = t.tab === "important" || t.tab === "resolved" ? "all" : t.tab;
    if (tabFor !== this.activeTab) {
      this.activeTab = tabFor;
      this.tabsEl.querySelectorAll(".tab").forEach((b) => b.classList.toggle("is-active", b.dataset.tab === tabFor));
      this.structureKey = "";
      this._syncInk();
    }
    const fresh = this.selectedId == null;
    this.selectedId = id;
    this.ladderOpen = false;
    this.detailSig = "";
    this._swapDir = fresh ? 0 : dir;
    if (fresh) {
      this.detailEl.style.animation = "none";
      void this.detailEl.offsetWidth;
      this.detailEl.style.animation = "";
    }
    this.render();
    this.onSelectTask?.(t);
  }

  closeDetail() {
    if (this.selectedId == null) return;
    this.selectedId = null;
    this.structureKey = "";
    this.render();
    this.onBackToList?.();
  }

  step(delta) {
    if (this.selectedId == null) return;
    const order = this.visibleOrder();
    if (!order.length) return;
    const pos = Math.max(0, order.findIndex((t) => t.id === this.selectedId));
    const next = order[(pos + delta + order.length) % order.length];
    if (next) this.openTaskById(next.id, delta);
  }

  async applyFromDetail(id) {
    const btn = this.detailEl.querySelector("#d-apply");
    const t = this.byId.get(id);
    if (btn) {
      btn.disabled = true;
      btn.textContent = "Applying & verifying…";
    }
    const res = await this.onApply?.(id);
    if (res && res.ok) {
      if (t) this.toast(t, "Patch applied (OMBTJ01 undoable)");
    } else if (btn) {
      btn.disabled = false;
      btn.textContent = "Approve & Apply Patch";
    }
  }

  async approveFromDetail(id) {
    const order = this.visibleOrder();
    const pos = order.findIndex((t) => t.id === id);
    const nextReview = order.slice(pos + 1).concat(order.slice(0, Math.max(0, pos))).find((t) => t.id !== id && taskStatus(t).key === "ready");
    const btn = this.detailEl.querySelector("#d-approve");
    const ring = this.detailEl.querySelector(".d-quick .ring");
    if (btn) {
      btn.classList.add("is-done");
      btn.innerHTML = `<svg class="btn-check" viewBox="0 0 16 16"><path d="M3.5 8.4 6.6 11.4 12.6 5" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg> Done`;
      btn.animate?.([{ transform: "scale(.96)" }, { transform: "scale(1.03)" }, { transform: "scale(1)" }], { duration: 420, easing: "cubic-bezier(.34,1.56,.64,1)" });
    }
    if (ring) ring.closest(".d-quick").classList.add("is-checking");
    const t = this.byId.get(id);
    await new Promise((r) => setTimeout(r, 600));
    await this.onApprove?.(id);
    if (t) this.toast(t);
    if (nextReview && this.byId.get(nextReview.id)) this.openTaskById(nextReview.id, 1);
    else this.closeDetail();
  }

  _renderDetail(task) {
    const order = this.visibleOrder();
    const pos = Math.max(0, order.findIndex((t) => t.id === task.id));
    const total = Math.max(1, order.length);
    const st = taskStatus(task);
    const resolved = st.key === "resolved";
    const sig = taskSig(task) + `|${pos}/${total}|${this.ladderOpen}`;
    if (sig === this.detailSig) return;
    const sameTask = this.detailEl.dataset.id === String(task.id);
    this.detailSig = sig;

    const earlier = Math.max(0, Math.min(task.stage, 6) - 1);
    const ladder = STAGES.map((label, i) => {
      const n = i + 1;
      const cls = n < task.stage || (resolved && n <= task.stage) ? "is-done" : n === task.stage ? `is-current${task.stage >= 6 ? " is-final" : ""}` : "";
      return `<li class="${cls}"><span class="lm"></span><span class="ln">${n}</span><span>${label}</span></li>`;
    }).join("");
    const names = STAGES.map((l, i) => `<span class="${i + 1 < task.stage ? "is-done" : i + 1 === task.stage ? "is-current" : ""}">${l.replace("Omegese ", "")}</span>`).join("");

    const reply = this.detailEl.querySelector("#d-reply-input");
    const keep = sameTask && reply ? { v: reply.value, f: document.activeElement === reply } : null;
    const swap = this._swapDir > 0 ? " is-swapping" : this._swapDir < 0 ? " is-swapping-back" : "";
    this._swapDir = 0;

    this.detailEl.dataset.id = String(task.id);
    this.detailEl.innerHTML = `
      <div class="d-top">
        <button class="d-back" id="d-back" type="button" title="Back to all tasks (Esc)">
          <svg width="14" height="14" viewBox="0 0 16 16" aria-hidden="true"><path d="M10 3.5 5.5 8 10 12.5" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>Tasks
        </button>
        <div class="stepper" aria-label="Task ${pos + 1} of ${total}">
          <span class="stepper-pos"><b>${pos + 1}</b> of ${total}</span>
          <button class="step-btn" id="d-prev" type="button" title="Previous task (←)" aria-label="Previous task"><svg width="12" height="12" viewBox="0 0 16 16"><path d="M10 3.5 5.5 8 10 12.5" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg></button>
          <button class="step-btn" id="d-next" type="button" title="Next task (→)" aria-label="Next task"><svg width="12" height="12" viewBox="0 0 16 16"><path d="M6 3.5 10.5 8 6 12.5" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg></button>
        </div>
        <span class="d-quick">${ringHtml(st, task.id)}</span>
      </div>
      <div class="d-body${swap}">
        <h2 class="d-title">${esc(task.title)}</h2>
        <div class="d-badges">
          <span class="chip chip-${attrKey(task.attribution)}" title="Who actually did this work">${esc(task.attribution)}</span>
          <span class="chip chip-muted" title="Write guardrail">${esc(task.safety || "OMCG01")}</span>
          <span class="chip chip-undo" title="Undo journal">OMBTJ01 ${task.undo_sha ? esc(task.undo_sha) : task.undo_id ? `#${task.undo_id} undoable` : "armed"}</span>
          ${task.omc_rc != null ? `<span class="chip chip-${task.omc_rc === 0 ? "ok" : "muted"}">omc rc=${task.omc_rc}</span>` : ""}
          ${task.inspector_rc != null ? `<span class="chip chip-${task.inspector_rc === 0 ? "ok" : "muted"}">${task.inspector_rc === 0 ? "inspector CLEAN" : `inspector rc=${task.inspector_rc}`}</span>` : ""}
          <span class="chip chip-${st.key === "ready" ? "ok" : st.key === "working" ? "info" : "muted"}">${esc(st.label)}</span>
        </div>
        <div class="d-progress">
          <div class="d-progress-cap"><span>Stage <b class="tnum">${task.stage}</b> of 6 · ${esc(task.stage_label)}</span><span class="tnum">${Math.round((Math.min(task.stage, 6) / 6) * 100)}%</span></div>
          ${stagesHtml(task.stage, { lg: true, resolved })}
          <div class="d-stage-names">${names}</div>
        </div>
        <div class="receipt">
          <div class="receipt-k"><span>Latest step</span><span class="tnum">#${task.id} · stage ${task.stage}/6</span></div>
          ${task.file_path ? `<div class="receipt-wire">${esc(task.file_path)}</div>` : ""}
          <div class="receipt-v">${esc(cleanStep(task) || task.reply || "No receipt yet.")}</div>
          ${task.reply && task.reply !== cleanStep(task) ? `<div class="receipt-note"><span>Note</span>${esc(task.reply)}</div>` : ""}
          <div class="receipt-wire">${esc(task.wire || "")}</div>
        </div>
        <div class="d-cta">
          ${resolved || task.applied
            ? `<button class="btn btn-undo" id="d-undo" type="button">Undo (OMBTJ01)${task.applied ? " · restore original file" : " · reopen task"}</button>`
            : task.has_patch
            ? `<button class="btn btn-primary btn-approve" id="d-apply" type="button"><svg class="btn-check" viewBox="0 0 16 16" aria-hidden="true"><path d="M3.5 8.4 6.6 11.4 12.6 5" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>Approve &amp; Apply Patch</button>`
            : task.auto_dispatch && task.stage < 6
            ? `<span class="chip chip-info">Auto-dispatching via pure-OM worker…</span>`
            : `<button class="btn btn-primary btn-approve" id="d-approve" type="button"><svg class="btn-check" viewBox="0 0 16 16" aria-hidden="true"><path d="M3.5 8.4 6.6 11.4 12.6 5" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>Approve &amp; Mark as Done</button>`}
          ${!resolved && !task.auto_dispatch && task.stage < 6 ? `<button class="btn btn-quiet" id="d-advance" type="button" title="Manually move to the next stage. This does not run omc or omega-inspector.">Advance (manual)</button>` : ""}
        </div>
        <div>
          <button class="ladder-btn" id="d-ladder-btn" type="button" aria-expanded="${this.ladderOpen}">${CHEV}<span class="tnum">${earlier} earlier step${earlier === 1 ? "" : "s"}</span></button>
          <div class="ladder${this.ladderOpen ? " is-open" : ""}"><div><ol>${ladder}</ol></div></div>
        </div>
        <div class="d-thumb" id="d-thumb" title="Project on the stage" data-thumb></div>
      </div>
      <form class="reply-bar" id="d-reply" autocomplete="off">
        <div class="reply-field">
          <input class="reply-input" id="d-reply-input" type="text" placeholder="Reply to task" spellcheck="false" />
          <button class="reply-send" type="submit" title="Send reply" aria-label="Send reply"><svg width="14" height="14" viewBox="0 0 16 16"><path d="M8 13V3M3.5 7.5 8 3l4.5 4.5" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg></button>
        </div>
      </form>`;

    const $ = (s) => this.detailEl.querySelector(s);
    this._mountThumb(this.detailEl, task);
    $("#d-back").onclick = () => this.closeDetail();
    $("#d-prev").onclick = () => this.step(-1);
    $("#d-next").onclick = () => this.step(1);
    $("#d-thumb").onclick = () => this.onSelectTask?.(task);
    $("#d-ladder-btn").onclick = () => {
      this.ladderOpen = !this.ladderOpen;
      $("#d-ladder-btn").setAttribute("aria-expanded", String(this.ladderOpen));
      $(".ladder").classList.toggle("is-open", this.ladderOpen);
      this.detailSig = taskSig(task) + `|${pos}/${total}|${this.ladderOpen}`;
    };
    const quick = $(".d-quick [data-act]");
    if (quick) quick.onclick = () => (quick.dataset.act === "approve" ? (task.has_patch && !task.applied ? this.applyFromDetail(task.id) : this.approveFromDetail(task.id)) : this.onUndo?.(task.id));
    const appBtn = $("#d-apply");
    if (appBtn) appBtn.onclick = () => this.applyFromDetail(task.id);
    const ap = $("#d-approve");
    if (ap) ap.onclick = () => this.approveFromDetail(task.id);
    const un = $("#d-undo");
    if (un) un.onclick = () => this.onUndo?.(task.id);
    const adv = $("#d-advance");
    if (adv) adv.onclick = () => this.onAdvance?.(task.id);
    const input = $("#d-reply-input");
    if (keep) {
      input.value = keep.v;
      if (keep.f) input.focus();
    }
    $("#d-reply").onsubmit = (e) => {
      e.preventDefault();
      const v = input.value.trim();
      if (!v) return;
      input.value = "";
      this.onReply?.(task.id, v);
    };
  }

  handleKey(e) {
    if (this.selectedId == null) return false;
    if (e.key === "ArrowLeft") { this.step(-1); return true; }
    if (e.key === "ArrowRight") { this.step(1); return true; }
    if (e.key === "Escape") { this.closeDetail(); return true; }
    return false;
  }

  flash(id) {
    const row = this.rowEls.get(id)?.wrap.querySelector(".task-row");
    if (!row) return;
    row.classList.remove("is-flash");
    void row.offsetWidth;
    row.classList.add("is-flash");
  }
}
