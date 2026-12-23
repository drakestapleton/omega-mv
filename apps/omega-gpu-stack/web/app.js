/* SPDX-License-Identifier: LicenseRef-SRCL-1.3 */
/* Copyright (c) 2026 Drake Stapleton <drake@aienos.com> */
(function () {
  "use strict";

  var CAT_NAMES = ["Kernel", "Tile & Dx", "Library", "Runtime"];
  var CLASS_COLORS = [
    "#38bdf8", "#fb7185", "#4ade80", "#facc15", "#a78bfa",
    "#fb923c", "#2dd4bf", "#f472b6", "#818cf8", "#a3e635"
  ];
  var CLASS_LABELS = [
    "C0 T-shirt", "C1 Trouser", "C2 Pullover", "C3 Dress", "C4 Coat",
    "C5 Sandal", "C6 Shirt", "C7 Sneaker", "C8 Bag", "C9 Boot"
  ];

  var state = {
    stack: null,
    filterCat: "all",
    selectedCell: -1,
    inkAuto: false,
    inkTimer: null,
    inkInFlight: false,
    inkPendingSplat: null,
    inkCoastFrames: 0,
    inkRafId: 0,
    inkImgData: null,
    inkSparkBars: null,
    inkMutant: false,
    inkHistory: [],
    inkDragging: false,
    inkLastX: 0,
    inkLastY: 0,
    galaxy: null,
    galaxyBoundsCache: null,
    galaxyAuto: false,
    galaxyInFlight: false,
    galaxyRafId: 0,
    galaxyTimer: null,
    galaxyMutant: false,
    galaxyFilterCls: -1,
    galaxySelected: -1,
    galaxyNeighbors: null
  };

  function el(id) { return document.getElementById(id); }

  function setBanner(msg, kind) {
    var b = el("stackBanner");
    if (!msg) {
      b.className = "banner hidden";
      b.textContent = "";
      return;
    }
    b.className = "banner " + (kind || "");
    b.textContent = msg;
  }

  function statusWord(st) {
    if (st === 1 || st === "PASS") return "PASS";
    if (st === 2 || st === "FAIL") return "FAIL";
    return "NOT_RUN";
  }

  function statusCls(st) {
    var w = statusWord(st);
    if (w === "PASS") return "pass";
    if (w === "FAIL") return "fail";
    return "notrun";
  }

  function fmtNum(v, unit) {
    if (v === undefined || v === null) return "--";
    return String(v) + (unit || "");
  }

  // Tabs
  var tabBtns = document.querySelectorAll(".tab");
  tabBtns.forEach(function (btn) {
    btn.addEventListener("click", function () {
      var target = btn.getAttribute("data-tab");
      tabBtns.forEach(function (b) {
        var on = b === btn;
        b.classList.toggle("active", on);
        b.setAttribute("aria-selected", on ? "true" : "false");
      });
      document.querySelectorAll(".panel").forEach(function (p) {
        p.classList.toggle("active", p.id === "panel-" + target);
      });
      if (target === "ink") fetchInkFrame(false);
      if (target === "galaxy") fetchGalaxyState();
    });
  });

  // Category filters
  document.querySelectorAll("#catFilters .chip").forEach(function (chip) {
    chip.addEventListener("click", function () {
      document.querySelectorAll("#catFilters .chip").forEach(function (c) { c.classList.remove("active"); });
      chip.classList.add("active");
      state.filterCat = chip.getAttribute("data-cat");
      renderStack();
    });
  });

  // Stack API
  function fetchStack() {
    return fetch("/api/stack")
      .then(function (r) { return r.json(); })
      .then(function (data) {
        state.stack = data;
        renderStack();
      })
      .catch(function (err) {
        setBanner("Failed to fetch /api/stack: " + err.message, "error");
      });
  }

  function runStack(params) {
    var q = new URLSearchParams(params || {}).toString();
    var url = "/api/stack/run" + (q ? "?" + q : "");
    return fetch(url)
      .then(function (r) { return r.json(); })
      .then(function (data) {
        state.stack = data;
        renderStack();
        if (data.error) {
          setBanner("Fail-closed error: " + data.error, "error");
        } else if (data.mutant) {
          setBanner("Mutant negative control active: " + data.failed + " of " + data.total + " checks turned FAIL as expected.", "warn");
        } else {
          setBanner("Executed " + data.total + " checks in " + data.mode + " mode (" + data.passed + " passed, " + data.failed + " failed).", data.failed === 0 ? "ok" : "error");
        }
        if (state.selectedCell >= 0) openDrawer(state.selectedCell);
      })
      .catch(function (err) {
        setBanner("Run error: " + err.message, "error");
      });
  }

  function renderStack() {
    var data = state.stack;
    if (!data || !Array.isArray(data.cells)) return;

    var modeBadge = el("modeBadge");
    modeBadge.textContent = data.mutant ? "MUTANT_CONTROL" : (data.mode || "HOST_ORACLE_ONLY");
    modeBadge.className = "pill pill-mode" + (data.mutant ? " mutant" : (data.mode === "GB10_SILICON" ? " live" : ""));

    var scoreBadge = el("scoreBadge");
    scoreBadge.textContent = data.passed + " / " + data.total;
    scoreBadge.className = "pill pill-score " + (data.failed > 0 ? "bad" : (data.passed === data.total ? "ok" : ""));

    el("xidBadge").textContent = data.mode === "GB10_SILICON" ? ("XID_DELTA=" + (data.xid_delta !== undefined ? data.xid_delta : "0")) : "XID: N/A (Host)";
    el("tabStackCount").textContent = data.passed + "/" + data.total;

    el("kpiPass").textContent = data.passed + " / " + data.total;
    el("kpiFail").textContent = data.failed + " failing";
    el("kpiTime").textContent = fmtNum(data.total_time_us, " us");
    el("kpiModeNote").textContent = data.mode === "GB10_SILICON" ? "live GB10 timing" : "host oracle timing";

    var totalSass = 0;
    var mutKilled = 0;
    data.cells.forEach(function (c) {
      totalSass += (c.sass_bytes || 0);
      if (c.mut_killed) mutKilled += 1;
    });
    el("kpiSass").textContent = fmtNum(totalSass, " B");
    el("kpiMutants").textContent = mutKilled + " / " + data.total;

    var grid = el("stackGrid");
    grid.innerHTML = "";
    data.cells.forEach(function (c, idx) {
      var catNum = typeof c.cat === "number" ? c.cat : 0;
      if (state.filterCat !== "all" && String(catNum) !== state.filterCat) return;

      var sc = statusCls(c.status);
      var btn = document.createElement("button");
      btn.type = "button";
      btn.className = "cell-card " + sc;
      btn.innerHTML =
        '<div class="cell-top">' +
          '<span class="cell-id">' + escapeHtml(String(c.idx !== undefined ? (c.idx < 10 ? "0" + c.idx : c.idx) : (idx < 10 ? "0" + idx : idx))) + " " + escapeHtml(c.id || "") + '</span>' +
          '<span class="status-dot ' + sc + '">' + statusWord(c.status) + '</span>' +
        '</div>' +
        '<div class="cell-name">' + escapeHtml(c.name || c.id || "") + '</div>' +
        '<div class="cell-cat">' + escapeHtml(CAT_NAMES[catNum] || "Kernel") + ' &middot; ' + escapeHtml(c.mode === 1 || c.mode === "GB10_SILICON" ? "GB10" : "HOST") + '</div>' +
        '<div class="cell-foot">' +
          '<span>' + fmtNum(c.time_us, " us") + '</span>' +
          '<span>err ' + fmtNum(c.err_ppm, " ppm") + '</span>' +
          '<span>' + fmtNum(c.sass_bytes, "B") + '</span>' +
        '</div>';
      btn.addEventListener("click", function () { openDrawer(c.idx !== undefined ? c.idx : idx); });
      grid.appendChild(btn);
    });
  }

  function escapeHtml(s) {
    return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  }

  // Inspector Drawer
  function openDrawer(idx) {
    if (!state.stack || !state.stack.cells || !state.stack.cells[idx]) return;
    state.selectedCell = idx;
    var c = state.stack.cells[idx];
    var sc = statusCls(c.status);
    el("drawerId").textContent = "CELL " + (idx < 10 ? "0" + idx : idx) + " // " + (c.id || "").toUpperCase();
    el("drawerTitle").textContent = c.name || c.id;
    el("drawerBadges").innerHTML =
      '<span class="status-dot ' + sc + '">' + statusWord(c.status) + '</span>' +
      '<span class="tag">' + escapeHtml(CAT_NAMES[c.cat] || "Kernel") + '</span>' +
      '<span class="tag">' + escapeHtml(c.mode === 1 || c.mode === "GB10_SILICON" ? "GB10_SILICON" : "HOST_ORACLE_ONLY") + '</span>';
    el("drawerDetail").textContent = c.detail || "No extra detail provided.";
    el("drawerMetrics").innerHTML =
      '<div class="dm-box"><span>Latency</span><strong>' + fmtNum(c.time_us, " us") + '</strong></div>' +
      '<div class="dm-box"><span>Error</span><strong>' + fmtNum(c.err_ppm, " ppm") + '</strong></div>' +
      '<div class="dm-box"><span>SM121 SASS</span><strong>' + fmtNum(c.sass_bytes, " bytes") + '</strong></div>' +
      '<div class="dm-box"><span>Mutant Killed</span><strong>' + (c.mut_killed ? "YES" : "NO") + '</strong></div>';
    el("drawerSnippet").textContent = c.snippet || "// Pure seeded OM-2 kernel + independent host oracle";
    el("drawerBackdrop").classList.remove("hidden");
    el("inspectorDrawer").classList.remove("hidden");
  }

  function closeDrawer() {
    el("drawerBackdrop").classList.add("hidden");
    el("inspectorDrawer").classList.add("hidden");
    state.selectedCell = -1;
  }

  el("drawerClose").addEventListener("click", closeDrawer);
  el("drawerBackdrop").addEventListener("click", closeDrawer);
  el("btnRunSingle").addEventListener("click", function () {
    if (state.selectedCell >= 0) runStack({ id: state.selectedCell, mutant: 0 });
  });
  el("btnMutantSingle").addEventListener("click", function () {
    if (state.selectedCell >= 0) runStack({ id: state.selectedCell, mutant: 1 });
  });

  el("btnRunAll").addEventListener("click", function () { runStack({ id: "all", mutant: 0 }); });
  el("btnMutantAll").addEventListener("click", function () { runStack({ id: "all", mutant: 1 }); });
  el("btnProbeGb10").addEventListener("click", function () { runStack({ id: "all", gb10: 1, mutant: 0 }); });
  el("btnRefreshStack").addEventListener("click", fetchStack);

  // =========================================================================
  // SCENE 1: INK FLUID
  // =========================================================================
  var inkCanvas = el("inkCanvas");
  var inkCtx = inkCanvas.getContext("2d");

  function updateInkHud(headers) {
    var divVal = headers.get("X-Ink-Div") || "--";
    var divPre = headers.get("X-Ink-Div-Pre") || "--";
    el("inkDiv").textContent = divVal;
    el("inkDivPre").textContent = divPre;
    el("inkMotionErr").textContent = headers.get("X-Ink-Motion-Err") || "--";
    el("inkStepUs").textContent = headers.get("X-Ink-Step-Us") || "--";
    el("inkBatchUs").textContent = headers.get("X-Ink-Batch-Us") || "--";
    el("inkSteps").textContent = headers.get("X-Ink-Steps") || "--";
    el("inkSass").textContent = (headers.get("X-Ink-Sass-Bytes") || "0") + " B";
    el("inkMode").textContent = headers.get("X-Ink-Mode") || "HOST_ORACLE_ONLY";

    var num = parseFloat(divVal);
    if (!isNaN(num)) {
      state.inkHistory.push(num);
      if (state.inkHistory.length > 36) state.inkHistory.shift();
      renderSpark();
    }
  }

  function renderSpark() {
    var box = el("inkDivSpark");
    if (!state.inkSparkBars) {
      box.innerHTML = "";
      state.inkSparkBars = [];
      for (var k = 0; k < 36; k++) {
        var b = document.createElement("div");
        b.className = "spark-bar";
        b.style.height = "6%";
        box.appendChild(b);
        state.inkSparkBars.push(b);
      }
    }
    var maxv = 0.001;
    var hist = state.inkHistory;
    for (var i = 0; i < hist.length; i++) {
      if (hist[i] > maxv) maxv = hist[i];
    }
    var offset = state.inkSparkBars.length - hist.length;
    for (var j = 0; j < state.inkSparkBars.length; j++) {
      var bar = state.inkSparkBars[j];
      if (j < offset) {
        bar.style.visibility = "hidden";
      } else {
        var v = hist[j - offset];
        var pct = Math.max(6, Math.min(100, (v / maxv) * 100));
        bar.style.visibility = "visible";
        bar.className = v > 0.05 ? "spark-bar high" : "spark-bar";
        bar.style.height = pct + "%";
      }
    }
  }

  function drawInkRgba(buf, w, h) {
    if (inkCanvas.width !== w || inkCanvas.height !== h) {
      inkCanvas.width = w;
      inkCanvas.height = h;
      state.inkImgData = null;
    }
    var src = new Uint8ClampedArray(buf);
    if (src.length !== w * h * 4) return;
    if (!state.inkImgData || state.inkImgData.width !== w || state.inkImgData.height !== h) {
      state.inkImgData = inkCtx.createImageData(w, h);
    }
    state.inkImgData.data.set(src);
    inkCtx.putImageData(state.inkImgData, 0, 0);
  }

  function handleInkResponse(r) {
    var w = parseInt(r.headers.get("X-Ink-Width") || "256", 10);
    var h = parseInt(r.headers.get("X-Ink-Height") || "128", 10);
    updateInkHud(r.headers);
    return r.arrayBuffer().then(function (buf) { drawInkRgba(buf, w, h); });
  }

  function scheduleInkPump() {
    if (state.inkRafId || state.inkInFlight) return;
    state.inkRafId = requestAnimationFrame(function () {
      state.inkRafId = 0;
      pumpInk();
    });
  }

  function pumpInk() {
    if (state.inkInFlight) return;
    var url = null;
    if (state.inkPendingSplat) {
      var sp = state.inkPendingSplat;
      state.inkPendingSplat = null;
      url = "/api/ink/splat?x=" + Math.round(sp.x) + "&y=" + Math.round(sp.y) +
        "&dx=" + Math.round(sp.dx) + "&dy=" + Math.round(sp.dy) +
        "&step=1&fmt=rgba&mutant=" + (state.inkMutant ? "1" : "0");
    } else if (state.inkAuto || state.inkCoastFrames > 0) {
      if (!state.inkAuto && state.inkCoastFrames > 0) {
        state.inkCoastFrames -= 1;
      }
      url = "/api/ink/frame?fmt=rgba&step=1&mutant=" + (state.inkMutant ? "1" : "0");
    } else {
      return;
    }
    state.inkInFlight = true;
    fetch(url)
      .then(handleInkResponse)
      .catch(function () {})
      .finally(function () {
        state.inkInFlight = false;
        if (state.inkPendingSplat || state.inkAuto || state.inkCoastFrames > 0) {
          scheduleInkPump();
        }
      });
  }

  function fetchInkFrame(stepIt) {
    if (state.inkInFlight) {
      if (stepIt && state.inkCoastFrames < 4) state.inkCoastFrames = 4;
      return Promise.resolve();
    }
    var url = "/api/ink/frame?fmt=rgba&step=" + (stepIt ? "1" : "0") + "&mutant=" + (state.inkMutant ? "1" : "0");
    state.inkInFlight = true;
    return fetch(url)
      .then(handleInkResponse)
      .catch(function () {})
      .finally(function () {
        state.inkInFlight = false;
        if (state.inkPendingSplat || state.inkAuto || state.inkCoastFrames > 0) {
          scheduleInkPump();
        }
      });
  }

  function queueInkSplat(x, y, dx, dy) {
    if (state.inkPendingSplat) {
      state.inkPendingSplat.x = x;
      state.inkPendingSplat.y = y;
      state.inkPendingSplat.dx += dx;
      state.inkPendingSplat.dy += dy;
    } else {
      state.inkPendingSplat = { x: x, y: y, dx: dx, dy: dy };
    }
    state.inkCoastFrames = 24;
    scheduleInkPump();
  }

  function sendInkText(txt, clear) {
    var url = "/api/ink/text?t=" + encodeURIComponent(txt) + "&clear=" + (clear ? "1" : "0") + "&fmt=rgba";
    state.inkInFlight = true;
    return fetch(url)
      .then(handleInkResponse)
      .catch(function () {})
      .finally(function () {
        state.inkInFlight = false;
        state.inkCoastFrames = 24;
        scheduleInkPump();
      });
  }

  function inkPos(ev) {
    var rect = inkCanvas.getBoundingClientRect();
    return {
      x: ((ev.clientX - rect.left) / rect.width) * inkCanvas.width,
      y: ((ev.clientY - rect.top) / rect.height) * inkCanvas.height
    };
  }

  inkCanvas.addEventListener("pointerdown", function (ev) {
    state.inkDragging = true;
    var p = inkPos(ev);
    state.inkLastX = p.x;
    state.inkLastY = p.y;
    queueInkSplat(p.x, p.y, 18, -10);
  });
  inkCanvas.addEventListener("pointermove", function (ev) {
    if (!state.inkDragging) return;
    var p = inkPos(ev);
    var dx = (p.x - state.inkLastX) * 4;
    var dy = (p.y - state.inkLastY) * 4;
    state.inkLastX = p.x;
    state.inkLastY = p.y;
    if (Math.abs(dx) + Math.abs(dy) > 2) queueInkSplat(p.x, p.y, dx, dy);
  });
  window.addEventListener("pointerup", function () { state.inkDragging = false; });

  el("btnStirInk").addEventListener("click", function () {
    queueInkSplat(inkCanvas.width * 0.35, inkCanvas.height * 0.5, 28, -18);
    state.inkCoastFrames = 36;
    fetch("/api/ink/splat?x=" + Math.round(inkCanvas.width * 0.65) + "&y=" + Math.round(inkCanvas.height * 0.5) + "&dx=-28&dy=18&mutant=" + (state.inkMutant ? "1" : "0"))
      .catch(function () {});
  });
  el("btnInkOmega").addEventListener("click", function () { sendInkText("OMEGA", true); });
  el("btnInkZero").addEventListener("click", function () { sendInkText("ZERO CUDA", true); });
  el("btnInkStep").addEventListener("click", function () { fetchInkFrame(true); });
  el("btnInkMutant").addEventListener("click", function () {
    state.inkMutant = !state.inkMutant;
    el("btnInkMutant").classList.toggle("active", state.inkMutant);
    fetchInkFrame(true);
  });
  el("btnInkAuto").addEventListener("click", function () {
    state.inkAuto = !state.inkAuto;
    el("btnInkAuto").textContent = state.inkAuto ? "Pause" : "Auto-Play";
    if (state.inkTimer) { clearInterval(state.inkTimer); state.inkTimer = null; }
    if (state.inkAuto) {
      scheduleInkPump();
    }
  });
  el("inkTextForm").addEventListener("submit", function (ev) {
    ev.preventDefault();
    var v = (el("inkTextInput").value || "OMEGA").toUpperCase();
    sendInkText(v, true);
  });

  // =========================================================================
  // SCENE 2: IMAGE MAP / GALAXY
  // =========================================================================
  var galCanvas = el("galaxyCanvas");
  var galCtx = galCanvas.getContext("2d");

  function renderGalaxyLegend() {
    var box = el("galaxyLegend");
    box.innerHTML = "";
    CLASS_LABELS.forEach(function (lbl, cls) {
      var b = document.createElement("button");
      b.type = "button";
      b.className = "legend-pill" + (state.galaxyFilterCls === -1 || state.galaxyFilterCls === cls ? " active" : "");
      b.innerHTML = '<span class="legend-swatch" style="background:' + CLASS_COLORS[cls] + '"></span>' + lbl;
      b.addEventListener("click", function () {
        state.galaxyFilterCls = (state.galaxyFilterCls === cls) ? -1 : cls;
        renderGalaxyLegend();
        drawGalaxy();
      });
      box.appendChild(b);
    });
  }

  function fetchGalaxyState() {
    return fetch("/api/galaxy/state")
      .then(function (r) { return r.json(); })
      .then(function (data) {
        state.galaxy = data;
        state.galaxyBoundsCache = computeGalaxyBounds();
        updateGalaxyHud();
        drawGalaxy();
      })
      .catch(function () {});
  }

  function stepGalaxy(n, reset) {
    if (state.galaxyInFlight && !reset) return Promise.resolve();
    var url = "/api/galaxy/step?steps=" + n + "&mutant=" + (state.galaxyMutant ? "1" : "0") + (reset ? "&reset=1" : "");
    state.galaxyInFlight = true;
    return fetch(url)
      .then(function (r) { return r.json(); })
      .then(function (data) {
        state.galaxy = data;
        state.galaxyBoundsCache = computeGalaxyBounds();
        state.galaxyNeighbors = null;
        if (reset) {
          state.galaxySelected = -1;
          el("neighborContent").classList.add("hidden");
          el("neighborEmpty").classList.remove("hidden");
        }
        updateGalaxyHud();
        drawGalaxy();
      })
      .catch(function () {})
      .finally(function () {
        state.galaxyInFlight = false;
        if (state.galaxyAuto) scheduleGalaxyPump();
      });
  }

  function scheduleGalaxyPump() {
    if (state.galaxyRafId || state.galaxyInFlight || !state.galaxyAuto) return;
    state.galaxyRafId = requestAnimationFrame(function () {
      state.galaxyRafId = 0;
      if (state.galaxyAuto && !state.galaxyInFlight) stepGalaxy(1, false);
    });
  }

  function fetchNeighbors(idx) {
    return fetch("/api/galaxy/neighbors?idx=" + idx)
      .then(function (r) { return r.json(); })
      .then(function (data) {
        state.galaxySelected = idx;
        state.galaxyNeighbors = data;
        renderNeighbors(data);
        drawGalaxy();
      })
      .catch(function () {});
  }

  function galaxyPts() {
    if (!state.galaxy) return [];
    return state.galaxy.pts || state.galaxy.points || [];
  }

  function updateGalaxyHud() {
    var g = state.galaxy;
    if (!g) return;
    el("galOrtho").textContent = g.ortho_err !== undefined ? Number(g.ortho_err).toExponential(2) : "--";
    el("galWeight").textContent = g.weight_err !== undefined ? Number(g.weight_err).toExponential(2) : "--";
    var acc = g.attn_acc !== undefined ? (g.attn_acc * 100).toFixed(1) + "%" : (g.acc_pct !== undefined ? g.acc_pct + "%" : "--");
    el("galAcc").textContent = acc;
    var sep = g.sep_ratio !== undefined ? Number(g.sep_ratio).toFixed(3) : (g.sep !== undefined ? String(g.sep) : "--");
    el("galSep").textContent = sep;
    el("galSteps").textContent = (g.n || 0) + " / " + (g.step || 0);
    el("galSass").textContent = (g.sass_bytes || 0) + " B";
    el("galMode").textContent = g.mode || "HOST_ORACLE_ONLY";
  }

  function drawNbThumb(hex) {
    var c = el("nbThumb");
    if (!c || !hex || hex.length < 1568) return;
    var ctx = c.getContext("2d");
    var img = ctx.createImageData(28, 28);
    for (var i = 0; i < 784; i++) {
      var v = parseInt(hex.substr(i * 2, 2), 16) || 0;
      img.data[i * 4] = v;
      img.data[i * 4 + 1] = Math.min(255, Math.round(v * 1.05));
      img.data[i * 4 + 2] = Math.min(255, Math.round(v * 1.15));
      img.data[i * 4 + 3] = 255;
    }
    ctx.putImageData(img, 0, 0);
  }

  function renderNeighbors(nb) {
    if (!nb) return;
    var list = nb.nbrs || nb.neighbors || [];
    var lbl = nb.label !== undefined ? nb.label : nb.cls;
    el("neighborEmpty").classList.add("hidden");
    el("neighborContent").classList.remove("hidden");
    el("nbSelected").textContent = "#" + nb.idx + " (C" + lbl + ")";
    if (nb.img_hex) drawNbThumb(nb.img_hex);
    var body = el("nbBody");
    body.innerHTML = "";
    list.forEach(function (it) {
      var j = Array.isArray(it) ? it[0] : it.idx;
      var w = Array.isArray(it) ? it[1] : it.w;
      var c = Array.isArray(it) ? it[2] : it.cls;
      var same = c === lbl;
      var tr = document.createElement("tr");
      tr.innerHTML =
        "<td>#" + j + "</td>" +
        '<td class="' + (same ? "nb-match" : "nb-diff") + '">C' + c + "</td>" +
        "<td>" + (typeof w === "number" ? w.toFixed(4) : w) + "</td>";
      body.appendChild(tr);
    });
  }

  function computeGalaxyBounds() {
    var pts = galaxyPts();
    var minX = -1, maxX = 1, minY = -1, maxY = 1;
    if (pts.length > 0) {
      minX = maxX = pts[0][0];
      minY = maxY = pts[0][1];
      pts.forEach(function (p) {
        if (p[0] < minX) minX = p[0];
        if (p[0] > maxX) maxX = p[0];
        if (p[1] < minY) minY = p[1];
        if (p[1] > maxY) maxY = p[1];
      });
    }
    var padX = (maxX - minX) * 0.12 || 1;
    var padY = (maxY - minY) * 0.12 || 1;
    return { minX: minX - padX, maxX: maxX + padX, minY: minY - padY, maxY: maxY + padY };
  }

  function galaxyBounds() {
    return state.galaxyBoundsCache || computeGalaxyBounds();
  }

  function mapPt(x, y, b) {
    var w = galCanvas.width, h = galCanvas.height;
    return {
      cx: ((x - b.minX) / (b.maxX - b.minX)) * w,
      cy: h - ((y - b.minY) / (b.maxY - b.minY)) * h
    };
  }

  function drawGalaxy() {
    var w = galCanvas.width, h = galCanvas.height;
    galCtx.fillStyle = "#06090e";
    galCtx.fillRect(0, 0, w, h);

    // Subtle coordinate grid
    galCtx.strokeStyle = "rgba(36, 48, 65, 0.35)";
    galCtx.lineWidth = 1;
    for (var gx = 1; gx < 6; gx++) {
      galCtx.beginPath(); galCtx.moveTo((w * gx) / 6, 0); galCtx.lineTo((w * gx) / 6, h); galCtx.stroke();
    }
    for (var gy = 1; gy < 4; gy++) {
      galCtx.beginPath(); galCtx.moveTo(0, (h * gy) / 4); galCtx.lineTo(w, (h * gy) / 4); galCtx.stroke();
    }

    var pts = galaxyPts();
    if (pts.length === 0) return;
    var b = galaxyBounds();

    // Draw k-NN lines first
    if (state.galaxySelected >= 0 && state.galaxyNeighbors && pts[state.galaxySelected]) {
      var sp = pts[state.galaxySelected];
      var sxy = mapPt(sp[0], sp[1], b);
      var list = state.galaxyNeighbors.nbrs || state.galaxyNeighbors.neighbors || [];
      list.forEach(function (nb) {
        var j = Array.isArray(nb) ? nb[0] : nb.idx;
        var nc = Array.isArray(nb) ? nb[2] : nb.cls;
        if (!pts[j]) return;
        var tp = pts[j];
        var txy = mapPt(tp[0], tp[1], b);
        galCtx.strokeStyle = nc === sp[2] ? "rgba(56,189,248,0.8)" : "rgba(245,158,11,0.85)";
        galCtx.lineWidth = 1.6;
        galCtx.beginPath();
        galCtx.moveTo(sxy.cx, sxy.cy);
        galCtx.lineTo(txy.cx, txy.cy);
        galCtx.stroke();
      });
    }

    // Draw points
    pts.forEach(function (p, idx) {
      var xy = mapPt(p[0], p[1], b);
      var cls = p[2] % 10;
      var dim = state.galaxyFilterCls !== -1 && state.galaxyFilterCls !== cls;
      galCtx.globalAlpha = dim ? 0.14 : 0.92;
      galCtx.fillStyle = CLASS_COLORS[cls];
      galCtx.beginPath();
      galCtx.arc(xy.cx, xy.cy, idx === state.galaxySelected ? 6.5 : 3.2, 0, Math.PI * 2);
      galCtx.fill();
      if (idx === state.galaxySelected) {
        galCtx.globalAlpha = 1;
        galCtx.strokeStyle = "#fff";
        galCtx.lineWidth = 2;
        galCtx.stroke();
      }
    });
    galCtx.globalAlpha = 1;
  }

  function findNearestPt(ev) {
    var pts = galaxyPts();
    if (pts.length === 0) return -1;
    var rect = galCanvas.getBoundingClientRect();
    var mx = ((ev.clientX - rect.left) / rect.width) * galCanvas.width;
    var my = ((ev.clientY - rect.top) / rect.height) * galCanvas.height;
    var b = galaxyBounds();
    var best = -1, bestD2 = 16 * 16;
    pts.forEach(function (p, idx) {
      var xy = mapPt(p[0], p[1], b);
      var dx = xy.cx - mx, dy = xy.cy - my;
      var d2 = dx * dx + dy * dy;
      if (d2 < bestD2) { bestD2 = d2; best = idx; }
    });
    return best;
  }

  galCanvas.addEventListener("mousemove", function (ev) {
    var idx = findNearestPt(ev);
    var tip = el("galaxyTooltip");
    var pts = galaxyPts();
    if (idx < 0 || !pts[idx]) {
      tip.classList.add("hidden");
      return;
    }
    var p = pts[idx];
    var rect = galCanvas.getBoundingClientRect();
    tip.textContent = "#" + idx + " " + (CLASS_LABELS[p[2] % 10] || ("C" + p[2]));
    tip.style.left = Math.min(rect.width - 120, Math.max(8, ev.clientX - rect.left + 12)) + "px";
    tip.style.top = Math.max(8, ev.clientY - rect.top - 26) + "px";
    tip.classList.remove("hidden");
  });

  galCanvas.addEventListener("mouseleave", function () {
    el("galaxyTooltip").classList.add("hidden");
  });

  galCanvas.addEventListener("click", function (ev) {
    var idx = findNearestPt(ev);
    if (idx >= 0) fetchNeighbors(idx);
  });

  el("btnGalaxyStep1").addEventListener("click", function () { stepGalaxy(1, false); });
  el("btnGalaxyStep5").addEventListener("click", function () { stepGalaxy(5, false); });
  el("btnGalaxyReset").addEventListener("click", function () { stepGalaxy(0, true); });
  el("btnGalaxyMutant").addEventListener("click", function () {
    state.galaxyMutant = !state.galaxyMutant;
    el("btnGalaxyMutant").classList.toggle("active", state.galaxyMutant);
    stepGalaxy(1, false);
  });
  el("btnGalaxyAuto").addEventListener("click", function () {
    state.galaxyAuto = !state.galaxyAuto;
    el("btnGalaxyAuto").textContent = state.galaxyAuto ? "Pause" : "Auto-Step";
    if (state.galaxyTimer) { clearInterval(state.galaxyTimer); state.galaxyTimer = null; }
    if (state.galaxyRafId) { cancelAnimationFrame(state.galaxyRafId); state.galaxyRafId = 0; }
    if (state.galaxyAuto) {
      scheduleGalaxyPump();
    }
  });

  // Init
  renderGalaxyLegend();
  fetchStack();
})();
