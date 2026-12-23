// cockpit/ui/stage.mjs
// Live Stage host: idle = DroidConstellation (constellation.mjs), projected = renderStageFigure (figures.mjs).
// Crossfades between the two, keeps breadcrumbs/attribution in sync, and degrades to an honest card
// if a figure module fails to load. Owned by ui-craft; figure internals owned by ui-figures.

import { esc, attrKey, taskStatus, cleanStep, stagesHtml } from "/tasks.mjs";

function parseOmcError(raw) {
  const s = String(raw || "").trim();
  if (!s || /^omc rc=0/i.test(s)) return null;
  const m = s.match(/line\s+(\d+).*?error\s+(\d+)/i);
  if (m) return { code: `omc error ${m[2]}`, line: Number(m[1]), message: s };
  return { code: "omc", line: 1, message: s };
}

function buildLineDiff(beforeArr, afterArr) {
  const b = Array.isArray(beforeArr) ? beforeArr : [];
  const a = Array.isArray(afterArr) ? afterArr : [];
  const m = b.length, n = a.length;
  // Tiny LCS table for accurate line-level ctx/del/add markings (files capped at 120 lines)
  const dp = Array.from({ length: m + 1 }, () => new Uint16Array(n + 1));
  for (let i = m - 1; i >= 0; i--) {
    for (let j = n - 1; j >= 0; j--) {
      dp[i][j] = b[i] === a[j] ? dp[i + 1][j + 1] + 1 : Math.max(dp[i + 1][j], dp[i][j + 1]);
    }
  }
  const beforeLines = [];
  const afterLines = [];
  let i = 0, j = 0;
  while (i < m || j < n) {
    if (i < m && j < n && b[i] === a[j]) {
      beforeLines.push({ ln: i + 1, kind: "ctx", text: b[i] });
      afterLines.push({ ln: j + 1, kind: "ctx", text: a[j] });
      i++; j++;
    } else if (i < m && (j >= n || dp[i + 1][j] >= dp[i][j + 1])) {
      beforeLines.push({ ln: i + 1, kind: "del", text: b[i] });
      i++;
    } else {
      afterLines.push({ ln: j + 1, kind: "add", text: a[j] });
      j++;
    }
  }
  return { beforeLines, afterLines };
}

function hasRealDiff(task) {
  return Boolean(task && ((Array.isArray(task.before_lines) && task.before_lines.length > 0) || (Array.isArray(task.after_lines) && task.after_lines.length > 0)));
}

function buildRealDiffData(task, state, fallbackInspectorOut) {
  const { beforeLines, afterLines } = buildLineDiff(task.before_lines, task.after_lines);
  let insp = String(task.inspector_output || "").trim();
  if (!insp && task.inspector_rc === 0) insp = "CLEAN (0 hazards, rc=0)";
  else if (!insp && task.inspector_rc != null) insp = `omega-inspector rc=${task.inspector_rc}`;
  else if (!insp) insp = String(fallbackInspectorOut || "").trim();
  return {
    task,
    state,
    filePath: task.file_path || "task.om",
    isDemo: false,
    beforeLines,
    afterLines,
    omcError: parseOmcError(task.omc_error),
    inspectorOutput: insp,
    undoHash: task.undo_sha || ""
  };
}

let figuresMod = null;
let constMod = null;
const ready = Promise.allSettled([
  import("/figures.mjs").then((m) => (figuresMod = m)),
  import("/constellation.mjs").then((m) => (constMod = m))
]);

export class LiveStage {
  constructor(o) {
    Object.assign(this, o); // stageEl, canvas, figureHost, tooltip, crumbHome, crumbSep, crumbTask, attrEl, wireEl, actionBtn, onNodeClick, onSelectTask, onRunInspect, onError
    this.state = null;
    this.activeTask = null;
    this.figure = null;
    this.figureKind = "";
    this.inspectorOut = "";
    this.constellation = null;
    this.panelMode = false;
    this.ready = ready.then(() => this._init());
    this.crumbHome.addEventListener("click", () => this.onHome?.());
  }

  setPanelMode(on) {
    this.panelMode = Boolean(on);
    this.stageEl.classList.toggle("is-panel-view", this.panelMode);
    if (this.panelMode) {
      this.tooltip.classList.add("hidden");
      this.tooltip.classList.remove("is-visible");
      this.constellation?.stop?.();
    } else if (!this.activeTask) {
      this.constellation?.start?.();
      this.constellation?.resize?.();
    }
  }

  _init() {
    if (constMod) {
      try {
        const C = constMod.DroidConstellation || constMod.Constellation;
        this.constellation = new C(this.canvas, {
          tooltip: this.tooltip,
          onSelectNode: (id, node) => this.onNodeClick?.(node || { id }),
          onSelectTask: (taskId) => this.onSelectTask?.(taskId)
        });
        if (this.state) this.constellation.setState(this.state);
        if (!this.activeTask && !this.panelMode) this.constellation.start();
      } catch (err) {
        this.onError?.("constellation", err);
        this._drawCanvasFallback(err);
      }
    } else {
      this._drawCanvasFallback(new Error("constellation.mjs failed to load"));
    }
    if (this.activeTask) this.projectTask(this.activeTask, true);
  }

  _drawCanvasFallback(err) {
    const ctx = this.canvas.getContext("2d");
    const r = this.canvas.parentElement.getBoundingClientRect();
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    this.canvas.width = r.width * dpr;
    this.canvas.height = r.height * dpr;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.fillStyle = "#6b645c";
    ctx.font = "12px ui-monospace, SF Mono, monospace";
    ctx.textAlign = "center";
    ctx.fillText(`constellation unavailable: ${err?.message || err}`, r.width / 2, r.height / 2);
  }

  setState(state) {
    this.state = state;
    this.constellation?.setState(state);
    if (this.activeTask) {
      const t = (state.tasks || []).find((x) => x.id === this.activeTask.id);
      if (t) {
        this.activeTask = t;
        this._syncChrome(t);
        if (t.figure === "diff" && hasRealDiff(t) && figuresMod?.renderOmDiffFigure) {
          if (this.figureKind !== "real-diff") {
            this.projectTask(t, true);
          } else if (this.figure?.update) {
            try { this.figure.update(buildRealDiffData(t, state, this.inspectorOut)); } catch (_) {}
          }
          return;
        }
        if (this.figure?.update) {
          try { this.figure.update(t, state); } catch (_) { /* keep last good frame */ }
        } else if (!figuresMod) {
          this._renderFallback(t);
        }
      }
    }
  }

  pulse(kind, target) {
    try { this.constellation?.pulse?.(kind, target); } catch (_) {}
  }

  resize() {
    this.constellation?.resize?.();
  }

  setInspectorOutput(out) {
    this.inspectorOut = out || "";
    if (this.activeTask?.figure === "diff") this.projectTask(this.activeTask, true);
  }

  showOverview() {
    this.activeTask = null;
    this.stageEl.classList.remove("is-projecting");
    this.crumbHome.classList.add("is-current");
    this.crumbSep.classList.add("hidden");
    this.crumbTask.classList.add("hidden");
    this.attrEl.classList.add("hidden");
    this.wireEl.classList.add("hidden");
    this.actionBtn.classList.add("hidden");
    if (!this.panelMode) {
      this.constellation?.start?.();
      this.constellation?.setSelectedNode?.(null);
    }
    // tear the figure down after the crossfade so it doesn't vanish mid-fade
    const fig = this.figure;
    this.figure = null;
    this.figureKind = "";
    setTimeout(() => {
      if (!this.activeTask) {
        try { fig?.destroy?.(); } catch (_) {}
        this.figureHost.innerHTML = "";
      }
    }, 320);
  }

  _syncChrome(t) {
    this.crumbHome.classList.remove("is-current");
    this.crumbSep.classList.remove("hidden");
    this.crumbTask.classList.remove("hidden");
    this.crumbTask.innerHTML = `<span class="tnum">#${t.id}</span>${esc(t.title)}`;
    this.crumbTask.title = t.title;
    this.attrEl.className = `chip chip-${attrKey(t.attribution)}`;
    this.attrEl.textContent = t.attribution;
    this.wireEl.textContent = t.wire || "";
    this.wireEl.title = t.wire || "";
    this.wireEl.classList.toggle("hidden", !t.wire);
  }

  projectTask(task, force = false) {
    const same = this.activeTask?.id === task.id && !force;
    this.activeTask = task;
    this._syncChrome(task);
    this.stageEl.classList.add("is-projecting");
    this.tooltip.classList.add("hidden");
    this.tooltip.classList.remove("is-visible");
    this.constellation?.stop?.();

    if (task.figure === "diff") {
      this.actionBtn.textContent = "Re-run omega-inspector";
      this.actionBtn.onclick = () => this.onRunInspect?.(task.file_path || "");
      this.actionBtn.classList.remove("hidden");
    } else {
      this.actionBtn.classList.add("hidden");
    }
    if (same && this.figure) return;

    try { this.figure?.destroy?.(); } catch (_) {}
    this.figure = null;
    this.figureHost.innerHTML = "";
    // re-trigger the enter transition for task-to-task swaps
    this.figureHost.style.transition = "none";
    this.figureHost.style.opacity = "0";
    this.figureHost.style.transform = "translateY(10px) scale(0.985)";
    void this.figureHost.offsetWidth;
    this.figureHost.style.transition = "";
    this.figureHost.style.opacity = "";
    this.figureHost.style.transform = "";

    if (task.figure === "diff" && hasRealDiff(task) && figuresMod?.renderOmDiffFigure) {
      try {
        this.figure = figuresMod.renderOmDiffFigure(this.figureHost, buildRealDiffData(task, this.state, this.inspectorOut), {
          inspectorOutput: this.inspectorOut,
          onRunInspect: (fp) => this.onRunInspect?.(fp || task.file_path || "")
        });
        this.figureKind = "real-diff";
        return;
      } catch (err) {
        this.onError?.("figures", err);
      }
    }

    if (figuresMod?.renderStageFigure) {
      try {
        this.figure = figuresMod.renderStageFigure(this.figureHost, task, this.state, {
          inspectorOutput: this.inspectorOut,
          onRunInspect: (fp) => this.onRunInspect?.(fp || task.file_path || "")
        });
        this.figureKind = task.figure;
        return;
      } catch (err) {
        this.onError?.("figures", err);
      }
    }
    this._renderFallback(task);
  }

  // Honest summary card: shows only fields the hub actually returned.
  _renderFallback(t) {
    const st = taskStatus(t);
    this.figureHost.innerHTML = `
      <div class="fallback-card">
        <div class="fallback-row"><span class="chip chip-${attrKey(t.attribution)}">${esc(t.attribution)}</span><span class="chip chip-muted">${esc(t.safety)}</span><span class="chip chip-muted">${esc(st.label)}</span></div>
        <h3>${esc(t.title)}</h3>
        <p>${esc(t.reply || cleanStep(t))}</p>
        ${stagesHtml(t.stage, { lg: true })}
        <div class="fallback-empty">figure renderer unavailable · showing hub receipt only</div>
      </div>`;
  }
}
