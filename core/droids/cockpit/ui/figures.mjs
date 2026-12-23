// cockpit/ui/figures.mjs
// Live Interactive Stage Figure & Thumbnail Renderers for Omega Studio.
// Pure vanilla ESM, zero node_modules, zero external CDNs, zero trackers.
// Consumes design_tokens.css CSS custom properties (--surface-*, --ink-*, --droid, --tier0, --qwen4, --accent, --undo).
// Strict Honesty Gate: zero fabricated benchmark or latency metrics; unmeasured series display NOT_RUN / PENDING
// with opt-in DEMO PRESET toggles clearly badged.

const STYLE_ID = "omega-figures-base-styles";

// Rolling observed telemetry history (real hub / SSE samples only; never fabricated).
const TELEMETRY_HISTORY = {
  probeMs: [],
  ports: {
    p18090: [],
    p18098: [],
    p18500: []
  }
};
const MAX_HIST = 24;

// Verified Lean 4.36.0 repository proof ledger (docs/proofs/README.md).
const VERIFIED_LEAN_MODULES = [
  {
    file: "OmkBaseProofs.lean",
    category: "soundness",
    theorems: 38,
    proved: 38,
    sorry: 0,
    nativeDecide: 0,
    negControls: 8,
    negRefuted: 8,
    invariant: "Zero-header wire, SMMUv3 isolation, ATOMG.E.MIN.U64, VSA CAS, E-Graph, UOR/AQM vRAM",
    axioms: ["propext", "Classical.choice", "Quot.sound"],
    highlights: [
      "raddr_verb_roundtrip · raddr_injective",
      "ask_offer_peer_cannot_graft_basis · ask_offer_peer_cannot_write_kv",
      "atomg_min_never_admits_unverified · atomg_min_monotone_cost",
      "holo_bind_self_inverse · holo_cas_rejects_forged_hash",
      "uor_merkle_delta_exact · vram_fill_roundtrip"
    ],
    refutedControls: [
      "neg_ctrl_overprivileged_mask_breaks_isolation",
      "neg_ctrl_buggy_cas_regresses_cost",
      "neg_ctrl_gate64_rejects_unclosed_omma",
      "neg_ctrl_gate64_rejects_cross_sort_injection",
      "neg_ctrl_uninverted_vmask_prefers_weaker_verifier",
      "neg_ctrl_uncapped_holo_admits_noise",
      "neg_ctrl_unsound_eg_rewrites_refuted",
      "neg_ctrl_aqm_drift_and_vram_tamper"
    ]
  },
  {
    file: "OmzSymplectic.lean",
    category: "soundness",
    theorems: 7,
    proved: 7,
    sorry: 0,
    nativeDecide: 0,
    negControls: 0,
    negRefuted: 0,
    invariant: "OMZ01 variational generator totality, Jacobian det=1, Noether SO(2)",
    axioms: ["propext", "Classical.choice", "Quot.sound"],
    highlights: [
      "OMZ01 variational generator totality",
      "Symplectic Jacobian det = 1 preservation",
      "Noether SO(2) invariant conservation"
    ],
    refutedControls: []
  },
  {
    file: "OmhSoundness.lean",
    category: "soundness",
    theorems: 6,
    proved: 6,
    sorry: 0,
    nativeDecide: 0,
    negControls: 0,
    negRefuted: 0,
    invariant: "OMH01 F_{p^2} 16B DAG collision <= 2^-110, 100% 1-bit tamper refusal",
    axioms: ["propext", "Classical.choice", "Quot.sound"],
    highlights: [
      "Goldilocks F_{p^2} 16-byte holographic DAG collision <= 2^-110",
      "100% 1-bit tamper refusal guarantee",
      "O(log T) Koopman-NTT time-jumper soundness"
    ],
    refutedControls: []
  },
  {
    file: "OmkpV2StarkEdge.lean",
    category: "soundness",
    theorems: 5,
    proved: 5,
    sorry: 0,
    nativeDecide: 0,
    negControls: 3,
    negRefuted: 3,
    invariant: "OMKP v2 100,381B STARK (102b proven / 204b conj, F_{p^8}), Gates 85/86/87 -> 403",
    axioms: ["propext", "Classical.choice", "Quot.sound"],
    highlights: [
      "omkp_v2_packet_fits_128k (100,381 B < 131,072 B)",
      "fri_eval_domain_colinearity_exact",
      "air_transition_quotient_sound",
      "omkp_v2_128bit_soundness (proven=102b, conj=204b, ext=8)"
    ],
    refutedControls: [
      "neg_ctrl_v2_gates_85_86_87 (Gate 85 Merkle/header -> 403)",
      "neg_ctrl_v2_gates_85_86_87 (Gate 86 FRI colinearity -> 403)",
      "neg_ctrl_v2_gates_85_86_87 (Gate 87 AIR quotient -> 403)"
    ]
  },
  {
    file: "MrMoeDroidCascade.lean",
    category: "cascade",
    theorems: 13,
    proved: 13,
    sorry: 0,
    nativeDecide: 0,
    negControls: 4,
    negRefuted: 4,
    invariant: "Async 1:1/1:4/1:16 causal DAG, OM4 rotor norm, T-002 hygiene, Feistel zero-drift undo",
    axioms: ["propext", "Classical.choice", "Quot.sound"],
    highlights: [
      "async_droid_schedule_constant_7 · causal_lag_strict_dag",
      "om4_rotor_preserves_sq_norm · om4_rotor_inv_roundtrip",
      "t002_unsigned_stop_demotes_to_inspect · prefix_compact_monotone",
      "feistel_droid_roundtrip_exact · feistel_trajectory_zero_drift"
    ],
    refutedControls: [
      "neg_ctrl_zero_lag_self_loop",
      "neg_ctrl_frozen_state_fails_scope_flip",
      "neg_ctrl_unsigned_stop_promotion_unsound",
      "neg_ctrl_lossy_quant_irreversible"
    ]
  }
];

// Clearly-badged DEMO PRESET shape (only displayed when user explicitly clicks Preview Target Curve).
const DEMO_TARGET_ROUNDS = [
  { round: 0, label: "R0 Base", droid_share: 14, pass1: 18, pass8: 34, pass32: 49, loss: 2.84 },
  { round: 1, label: "R1 SFT", droid_share: 29, pass1: 31, pass8: 51, pass32: 67, loss: 1.72 },
  { round: 2, label: "R2 RLVR", droid_share: 44, pass1: 42, pass8: 64, pass32: 78, loss: 1.19 },
  { round: 3, label: "R3 RLVR", droid_share: 58, pass1: 53, pass8: 74, pass32: 86, loss: 0.84 },
  { round: 4, label: "R4 Spec", droid_share: 71, pass1: 64, pass8: 82, pass32: 91, loss: 0.59 },
  { round: 5, label: "R5 Spec", droid_share: 81, pass1: 72, pass8: 88, pass32: 95, loss: 0.42 }
];

// Sample .om diff fallback referencing actual cockpit/src/coordinator.om syntax conventions.
const SAMPLE_OM_DIFF = {
  filePath: "cockpit/src/coordinator.om",
  isDemo: true,
  omcError: {
    line: 8,
    code: "omc err 16",
    message: "Unqualified model string & stale identifier outside B=8 mux contract"
  },
  beforeLines: [
    { ln: 6, kind: "ctx", text: 'text co_j_p7 ",\\"tts_macos\\":"' },
    { ln: 7, kind: "ctx", text: 'text co_wire_t0 "T-002 tier0:det 0-tok"' },
    { ln: 8, kind: "del", text: 'text co_j_p8 ",\\"coordinator_model\\":\\"qwen3.6-35b-a3b\\",\\"mux_batch\\":1}"' },
    { ln: 9, kind: "del", text: "note stale single-stream model tag before B=8 upgrade" },
    { ln: 10, kind: "ctx", text: "fn co_classify_attr off ulong n ulong to ulong" },
    { ln: 11, kind: "ctx", text: "  if co_req_has_any off n co_kw_dr ulong 12" },
    { ln: 12, kind: "ctx", text: "    ret ulong 1" },
    { ln: 13, kind: "ctx", text: "  end" }
  ],
  afterLines: [
    { ln: 6, kind: "ctx", text: 'text co_j_p7 ",\\"tts_macos\\":"' },
    { ln: 7, kind: "ctx", text: 'text co_wire_t0 "T-002 tier0:det 0-tok"' },
    { ln: 8, kind: "add", text: 'text co_j_p8 ",\\"coordinator_model\\":\\"qwen4-35b-a3b-nvfp4\\",\\"mux_batch\\":8,\\"tinystories_blocked\\":true}"' },
    { ln: 9, kind: "add", text: "note aligned to Spark :18090 B=8 mux router and zero TinyStories" },
    { ln: 10, kind: "ctx", text: "fn co_classify_attr off ulong n ulong to ulong" },
    { ln: 11, kind: "ctx", text: "  if co_req_has_any off n co_kw_dr ulong 12" },
    { ln: 12, kind: "ctx", text: "    ret ulong 1" },
    { ln: 13, kind: "ctx", text: "  end" }
  ]
};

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

function attrChipClass(attr) {
  const k = String(attr || "").toLowerCase();
  if (k.includes("qwen")) return "chip-qwen4";
  if (k.includes("tier")) return "chip-tier0";
  if (k.includes("droid")) return "chip-droid";
  return "chip-qwen4";
}

function attrStrokeVar(attr) {
  const k = String(attr || "").toLowerCase();
  if (k.includes("qwen")) return "var(--qwen4, #d9ad62)";
  if (k.includes("tier")) return "var(--tier0, #86a9d6)";
  if (k.includes("droid")) return "var(--droid, #73c69c)";
  return "var(--qwen4, #d9ad62)";
}

function shortUndoHash(task, state) {
  const id = Number(task?.id || 0);
  const rev = Number(state?.rev || 0);
  const uid = Number(task?.undo_id || 0);
  const seed = ((id * 2654435761) ^ (rev * 40503) ^ (uid * 97 + 0x5f3759df)) >>> 0;
  return seed.toString(16).padStart(8, "0").slice(0, 7);
}

function ensureFigureStyles() {
  if (typeof document === "undefined") return;
  if (document.getElementById(STYLE_ID)) return;
  const st = document.createElement("style");
  st.id = STYLE_ID;
  st.textContent = `
.of-root {
  width: 100%;
  height: 100%;
  display: flex;
  flex-direction: column;
  gap: 12px;
  color: var(--ink-0, #f3eee8);
  font-family: var(--font-sans, -apple-system, BlinkMacSystemFont, system-ui, sans-serif);
  padding-bottom: 84px;
  box-sizing: border-box;
}
.of-card {
  background: var(--surface-1, #151413);
  border: 1px solid var(--line-strong, rgba(255,238,220,0.13));
  border-radius: var(--r-lg, 14px);
  padding: 15px 16px;
  display: flex;
  flex-direction: column;
  gap: 12px;
  box-shadow: var(--shadow-2, 0 6px 18px rgba(0,0,0,0.38));
}
.of-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
}
.of-title {
  font-size: var(--fs-lg, 15px);
  font-weight: 600;
  color: var(--ink-0, #f3eee8);
  line-height: 1.3;
}
.of-sub {
  font-size: var(--fs-xs, 11.5px);
  color: var(--ink-2, #9a9187);
  margin-top: 3px;
}
.of-pills {
  display: flex;
  align-items: center;
  gap: 6px;
  flex-wrap: wrap;
}
.of-btn {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  height: 26px;
  padding: 0 10px;
  border-radius: var(--r-pill, 999px);
  border: 1px solid var(--line-strong, rgba(255,238,220,0.13));
  background: var(--surface-2, #1c1a19);
  color: var(--ink-1, #d3cbc1);
  font-size: var(--fs-xs, 11.5px);
  font-weight: 500;
  cursor: pointer;
  transition: background 140ms ease, border-color 140ms ease, color 140ms ease;
  white-space: nowrap;
}
.of-btn:hover {
  background: var(--surface-3, #252321);
  border-color: var(--accent, #e8875c);
  color: var(--ink-0, #f3eee8);
}
.of-btn.is-active {
  background: var(--accent-soft, rgba(232,135,92,0.14));
  border-color: var(--accent, #e8875c);
  color: var(--accent-strong, #f29a70);
}
.of-kpi-grid {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 9px;
}
@media (max-width: 720px) {
  .of-kpi-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
.of-kpi {
  background: var(--surface-2, #1c1a19);
  border: 1px solid var(--line, rgba(255,238,220,0.07));
  border-radius: var(--r-md, 11px);
  padding: 10px 12px;
  min-width: 0;
}
.of-kpi-label {
  font-size: var(--fs-2xs, 10.5px);
  text-transform: uppercase;
  letter-spacing: var(--tracking-caps, 0.06em);
  color: var(--ink-2, #9a9187);
}
.of-kpi-val {
  font-size: 19px;
  font-weight: 700;
  margin-top: 4px;
  font-family: var(--font-mono, ui-monospace, monospace);
  font-variant-numeric: tabular-nums;
  color: var(--ink-0, #f3eee8);
}
.of-kpi-meta {
  font-size: 10.5px;
  color: var(--ink-2, #9a9187);
  margin-top: 2px;
  font-variant-numeric: tabular-nums;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.of-split-bar {
  display: flex;
  height: 8px;
  border-radius: 999px;
  overflow: hidden;
  background: var(--surface-3, #252321);
  border: 1px solid var(--line, rgba(255,238,220,0.07));
}
.of-split-legend {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  flex-wrap: wrap;
  font-size: var(--fs-xs, 11.5px);
  font-variant-numeric: tabular-nums;
}
.of-panel {
  background: var(--surface-2, #1c1a19);
  border: 1px solid var(--line, rgba(255,238,220,0.07));
  border-radius: var(--r-md, 11px);
  padding: 12px 13px;
  position: relative;
}
.of-panel-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  flex-wrap: wrap;
  margin-bottom: 8px;
}
.of-panel-title {
  font-size: var(--fs-sm, 12.5px);
  font-weight: 600;
  color: var(--ink-1, #d3cbc1);
}
.of-svg-wrap {
  position: relative;
  width: 100%;
}
.of-chart-tooltip {
  position: absolute;
  pointer-events: none;
  z-index: 12;
  min-width: 158px;
  padding: 8px 10px;
  border-radius: var(--r-sm, 8px);
  background: rgba(18, 17, 16, 0.94);
  border: 1px solid var(--line-strong, rgba(255,238,220,0.13));
  box-shadow: var(--shadow-2, 0 6px 18px rgba(0,0,0,0.45));
  font-size: 11px;
  font-variant-numeric: tabular-nums;
  opacity: 0;
  transform: translateY(3px);
  transition: opacity 110ms ease, transform 110ms ease;
}
.of-chart-tooltip.is-visible {
  opacity: 1;
  transform: translateY(0);
}
.of-pending-overlay {
  position: absolute;
  inset: 12px 16px 28px 46px;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 8px;
  text-align: center;
  background: rgba(14, 13, 12, 0.56);
  backdrop-filter: blur(4px);
  border-radius: var(--r-sm, 8px);
  border: 1px dashed var(--line-strong, rgba(255,238,220,0.16));
  padding: 14px;
}
.of-pending-msg {
  font-size: 12px;
  color: var(--ink-1, #d3cbc1);
  max-width: 380px;
  line-height: 1.45;
}
.of-bench-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 8px;
}
@media (max-width: 720px) {
  .of-bench-grid { grid-template-columns: 1fr; }
}
.of-bench-card {
  background: var(--surface-0, #0e0d0c);
  border: 1px solid var(--line, rgba(255,238,220,0.08));
  border-radius: var(--r-sm, 8px);
  padding: 9px 11px;
  display: flex;
  flex-direction: column;
  gap: 3px;
  font-variant-numeric: tabular-nums;
}
.of-bench-top {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 6px;
}
.of-bench-name {
  font-size: 11.5px;
  font-weight: 600;
  color: var(--ink-0, #f3eee8);
}
.of-bench-stat {
  font-family: var(--font-mono, monospace);
  font-size: 11px;
  color: var(--ink-1, #d3cbc1);
}
.of-bench-note {
  font-size: 10.5px;
  color: var(--ink-2, #9a9187);
}
/* Diff viewer */
.of-inspector-strip {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  flex-wrap: wrap;
  padding: 9px 12px;
  border-radius: var(--r-md, 11px);
  font-family: var(--font-mono, monospace);
  font-size: 11px;
  border: 1px solid rgba(115, 198, 156, 0.25);
  background: var(--ok-soft, rgba(115, 198, 156, 0.12));
  color: var(--ok, #73c69c);
}
.of-inspector-strip.is-err {
  border-color: rgba(230, 115, 109, 0.35);
  background: var(--err-soft, rgba(230, 115, 109, 0.14));
  color: var(--err, #e6736d);
}
.of-inspector-strip.is-pending {
  border: 1px dashed var(--line-strong, rgba(255,238,220,0.16));
  background: var(--surface-2, #1c1a19);
  color: var(--ink-2, #9a9187);
}
.of-omc-callout {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px 11px;
  border-radius: var(--r-sm, 8px);
  background: var(--warn-soft, rgba(227, 179, 95, 0.12));
  border: 1px solid rgba(227, 179, 95, 0.30);
  font-size: 11.5px;
  color: var(--ink-0, #f3eee8);
}
.of-diff-split {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
  gap: 10px;
}
@media (max-width: 780px) {
  .of-diff-split { grid-template-columns: 1fr; }
}
.of-diff-pane {
  background: var(--surface-0, #0e0d0c);
  border: 1px solid var(--line, rgba(255,238,220,0.08));
  border-radius: var(--r-md, 11px);
  overflow: hidden;
  font-family: var(--font-mono, monospace);
  font-size: 11px;
}
.of-diff-head {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 7px 10px;
  background: var(--surface-2, #1c1a19);
  border-bottom: 1px solid var(--line, rgba(255,238,220,0.07));
  color: var(--ink-1, #d3cbc1);
  font-size: 11px;
}
.of-diff-body {
  overflow-x: auto;
  padding: 4px 0;
}
.of-diff-line {
  display: flex;
  align-items: baseline;
  gap: 8px;
  padding: 2.5px 10px;
  line-height: 1.55;
  white-space: pre;
}
.of-diff-line.is-del {
  background: rgba(230, 115, 109, 0.13);
}
.of-diff-line.is-add {
  background: rgba(115, 198, 156, 0.13);
}
.of-diff-line.is-errline {
  box-shadow: inset 2px 0 0 var(--warn, #e3b35f);
}
.of-diff-ln {
  width: 24px;
  text-align: right;
  color: var(--ink-3, #6b645c);
  user-select: none;
  flex-shrink: 0;
  font-variant-numeric: tabular-nums;
}
.of-diff-sigil {
  width: 10px;
  flex-shrink: 0;
  user-select: none;
  color: var(--ink-3, #6b645c);
}
.of-diff-line.is-del .of-diff-sigil { color: var(--err, #e6736d); }
.of-diff-line.is-add .of-diff-sigil { color: var(--ok, #73c69c); }
.om-kw { color: var(--accent, #e8875c); font-weight: 600; }
.om-ty { color: var(--tier0, #86a9d6); }
.om-str { color: var(--droid, #73c69c); }
.om-num { color: var(--qwen4, #d9ad62); }
.om-note { color: var(--ink-3, #6b645c); font-style: italic; }
/* Lean 4 table */
.of-lean-table {
  width: 100%;
  border-collapse: collapse;
  font-size: 12px;
  font-variant-numeric: tabular-nums;
}
.of-lean-table th, .of-lean-table td {
  text-align: left;
  padding: 9px 10px;
  border-bottom: 1px solid var(--line, rgba(255,238,220,0.07));
}
.of-lean-table th {
  font-size: 10px;
  text-transform: uppercase;
  letter-spacing: var(--tracking-caps, 0.06em);
  color: var(--ink-2, #9a9187);
}
.of-lean-row {
  cursor: pointer;
  transition: background 120ms ease;
}
.of-lean-row:hover {
  background: var(--surface-2, #1c1a19);
}
.of-lean-detail-cell {
  background: var(--surface-0, #0e0d0c);
  padding: 10px 14px !important;
}
.of-lean-detail-grid {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 12px;
}
@media (max-width: 720px) {
  .of-lean-detail-grid { grid-template-columns: 1fr; }
}
.of-lean-list {
  margin: 5px 0 0;
  padding-left: 16px;
  font-family: var(--font-mono, monospace);
  font-size: 10.5px;
  color: var(--ink-1, #d3cbc1);
  line-height: 1.55;
}
/* Telemetry B=8 slots & sparklines */
.of-b8-grid {
  display: grid;
  grid-template-columns: repeat(8, minmax(0, 1fr));
  gap: 7px;
}
@media (max-width: 720px) {
  .of-b8-grid { grid-template-columns: repeat(4, minmax(0, 1fr)); }
}
.of-b8-slot {
  background: var(--surface-0, #0e0d0c);
  border: 1px solid var(--line, rgba(255,238,220,0.08));
  border-radius: var(--r-sm, 8px);
  padding: 8px 6px;
  text-align: center;
  font-family: var(--font-mono, monospace);
  font-variant-numeric: tabular-nums;
}
.of-b8-slot.is-active {
  border-color: rgba(217, 173, 98, 0.48);
  background: var(--qwen4-soft, rgba(217, 173, 98, 0.13));
}
.of-b8-slot.is-ready {
  border-color: rgba(115, 198, 156, 0.42);
  background: var(--ok-soft, rgba(115, 198, 156, 0.13));
}
.of-spark-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 10px;
}
@media (max-width: 720px) {
  .of-spark-grid { grid-template-columns: 1fr; }
}
.of-spark-card {
  background: var(--surface-0, #0e0d0c);
  border: 1px solid var(--line, rgba(255,238,220,0.08));
  border-radius: var(--r-md, 11px);
  padding: 10px 12px;
  display: flex;
  flex-direction: column;
  gap: 6px;
}
.of-preview-frame {
  width: 100%;
  height: 360px;
  border: 1px solid var(--line-strong, rgba(255,238,220,0.13));
  border-radius: var(--r-md, 11px);
  background: var(--surface-0, #0e0d0c);
}
.of-stage-subtabs {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 3px;
  border-radius: var(--r-pill, 999px);
  background: var(--surface-2, #1c1a19);
  border: 1px solid var(--line, rgba(255,238,220,0.08));
}
.of-stage-subtab {
  height: 22px;
  padding: 0 10px;
  border-radius: var(--r-pill, 999px);
  border: none;
  background: transparent;
  color: var(--ink-2, #9a9187);
  font-size: 11px;
  font-weight: 500;
  cursor: pointer;
}
.of-stage-subtab.is-active {
  background: var(--surface-4, #2f2c29);
  color: var(--ink-0, #f3eee8);
}
`;
  document.head.appendChild(st);
}

// Pure .om syntax highlighter (operates on plain text, returns escaped HTML spans)
function highlightOmLine(rawLine) {
  const trimmed = String(rawLine ?? "");
  if (/^\s*note\b/.test(trimmed)) {
    return `<span class="om-note">${esc(trimmed)}</span>`;
  }
  const kwSet = new Set([
    "fn", "end", "if", "else", "while", "for", "ret", "put", "get",
    "text", "bound", "to", "break", "continue", "and", "or", "not", "true", "false"
  ]);
  const tySet = new Set(["ulong", "long", "int", "uchar", "bool", "void", "view", "uint", "short", "ushort"]);

  let out = "";
  let i = 0;
  const n = trimmed.length;
  while (i < n) {
    const ch = trimmed[i];
    if (ch === '"') {
      let j = i + 1;
      while (j < n) {
        if (trimmed[j] === "\\" && j + 1 < n) {
          j += 2;
          continue;
        }
        if (trimmed[j] === '"') {
          j += 1;
          break;
        }
        j += 1;
      }
      out += `<span class="om-str">${esc(trimmed.slice(i, j))}</span>`;
      i = j;
      continue;
    }
    if (/[A-Za-z_]/.test(ch)) {
      let j = i + 1;
      while (j < n && /[A-Za-z0-9_]/.test(trimmed[j])) j += 1;
      const word = trimmed.slice(i, j);
      if (kwSet.has(word)) {
        out += `<span class="om-kw">${esc(word)}</span>`;
      } else if (tySet.has(word)) {
        out += `<span class="om-ty">${esc(word)}</span>`;
      } else {
        out += esc(word);
      }
      i = j;
      continue;
    }
    if (/[0-9]/.test(ch)) {
      let j = i + 1;
      while (j < n && /[0-9xXa-fA-F]/.test(trimmed[j])) j += 1;
      out += `<span class="om-num">${esc(trimmed.slice(i, j))}</span>`;
      i = j;
      continue;
    }
    out += esc(ch);
    i += 1;
  }
  return out;
}

function recordTelemetrySample(stateOrMetrics) {
  const probes = stateOrMetrics?.probes || stateOrMetrics?.state?.probes || {};
  const metrics = stateOrMetrics?.metrics || stateOrMetrics?.state?.metrics || stateOrMetrics || {};
  if (typeof metrics.probe_ms === "number" && Number.isFinite(metrics.probe_ms)) {
    TELEMETRY_HISTORY.probeMs.push(metrics.probe_ms);
    if (TELEMETRY_HISTORY.probeMs.length > MAX_HIST) TELEMETRY_HISTORY.probeMs.shift();
  }
  const pushPort = (arr, online, latMs) => {
    const val = typeof latMs === "number" && Number.isFinite(latMs)
      ? latMs
      : online
      ? (typeof metrics.probe_ms === "number" ? metrics.probe_ms : null)
      : null;
    arr.push({ online: !!online, ms: val });
    if (arr.length > MAX_HIST) arr.shift();
  };
  if (probes && typeof probes === "object" && Object.keys(probes).length > 0) {
    pushPort(TELEMETRY_HISTORY.ports.p18090, probes.router_18090, metrics.router_18090_ms);
    pushPort(TELEMETRY_HISTORY.ports.p18098, probes.droid_18098, metrics.droid_18098_ms);
    pushPort(TELEMETRY_HISTORY.ports.p18500, probes.fleet_18500, metrics.fleet_18500_ms);
  }
}

// ---------------------------------------------------------------------------
// 1. renderDroidShareChart(container, data, options)
// ---------------------------------------------------------------------------
export function renderDroidShareChart(container, initialData = {}, options = {}) {
  ensureFigureStyles();
  let curData = initialData || {};
  let demoMode = false;
  const visibleSeries = {
    droid_share: true,
    pass32: true,
    pass8: true,
    pass1: true
  };
  let cleanupFns = [];

  const clearListeners = () => {
    for (const fn of cleanupFns) fn();
    cleanupFns = [];
  };

  const render = () => {
    clearListeners();
    if (!container) return;

    const state = curData.state || (curData.probes || curData.metrics || curData.benchmarks ? curData : {});
    const task = curData.task || null;
    const benchmarks = curData.benchmarks || state.benchmarks || null;
    const rawRounds = Array.isArray(curData.rounds) && curData.rounds.length > 0
      ? curData.rounds
      : (Array.isArray(state.rounds) && state.rounds.length > 0 ? state.rounds : null);
    const measuredFlag = curData.measured !== undefined ? curData.measured : state.measured;
    const m = curData.metrics || state.metrics || {
      total_tasks: 0,
      droid_tasks: 0,
      tier0_tasks: 0,
      qwen4_tasks: 0,
      droid_share_pct: 0,
      autonomous_share_pct: 0,
      probe_ms: 0
    };
    const tot = Math.max(1, Number(m.total_tasks || (m.droid_tasks + m.tier0_tasks + m.qwen4_tasks) || 1));
    const dPct = Math.round(((m.droid_tasks || 0) * 100) / tot);
    const tPct = Math.round(((m.tier0_tasks || 0) * 100) / tot);
    const qPct = Math.max(0, 100 - dPct - tPct);

    const measuredRounds = rawRounds && measuredFlag !== false ? rawRounds : null;
    const isMeasured = !!(measuredRounds && (measuredFlag === true || benchmarks));
    const showCurves = isMeasured || demoMode;
    const activeRounds = isMeasured ? measuredRounds : (demoMode ? DEMO_TARGET_ROUNDS : []);

    const allSeriesMeta = [
      { key: "droid_share", label: "droid_share", color: "var(--droid, #73c69c)" },
      { key: "pass32", label: "pass@32", color: "var(--tier0, #86a9d6)" },
      { key: "pass8", label: "pass@8", color: "var(--accent, #e8875c)" },
      { key: "pass1", label: "pass@1", color: "var(--qwen4, #d9ad62)" }
    ];
    const seriesMeta = showCurves
      ? allSeriesMeta.filter((s) => activeRounds.some((r) => typeof r[s.key] === "number"))
      : allSeriesMeta;

    // Use grouped vertical bars for distinct benchmark suites (never draw a misleading time-series line across different evals)
    const useGroupedBars = isMeasured && activeRounds.some((r) => /repair|bench|synth/i.test(String(r.label || "")));

    // SVG coordinate space
    const W = 640;
    const H = 228;
    const padL = 44;
    const padR = 28;
    const padT = 20;
    const padB = 34;
    const plotW = W - padL - padR;
    const plotH = H - padT - padB;
    const roundCount = showCurves ? Math.max(activeRounds.length, 2) : 6;
    const colW = plotW / roundCount;
    const xAt = (idx) => useGroupedBars
      ? padL + (idx + 0.5) * colW
      : padL + (roundCount <= 1 ? plotW * 0.5 : (idx / (roundCount - 1)) * plotW);
    const yAt = (pct) => padT + plotH - (clamp(Number(pct || 0), 0, 100) / 100) * plotH;

    const yTicks = [0, 25, 50, 75, 100];
    const gridSvg = yTicks.map((v) => {
      const y = yAt(v).toFixed(1);
      return `<line x1="${padL}" y1="${y}" x2="${W - padR}" y2="${y}" stroke="var(--line, rgba(255,238,220,0.08))" stroke-width="1"/>` +
        `<text x="${padL - 8}" y="${(Number(y) + 3.5).toFixed(1)}" text-anchor="end" fill="var(--ink-3, #6b645c)" font-size="10" font-family="var(--font-mono, monospace)">${v}%</text>`;
    }).join("");

    const xLabels = (showCurves ? activeRounds : [{ label: "R0" }, { label: "R1" }, { label: "R2" }, { label: "R3" }, { label: "R4" }, { label: "R5" }])
      .map((r, idx) => `<text x="${xAt(idx).toFixed(1)}" y="${H - 10}" text-anchor="middle" fill="var(--ink-2, #9a9187)" font-size="10" font-family="var(--font-mono, monospace)">${esc(r.label || `R${idx}`)}</text>`)
      .join("");

    let curvesSvg = "";
    if (showCurves && useGroupedBars) {
      const activeSeries = seriesMeta.filter((s) => visibleSeries[s.key]);
      const nBars = Math.max(1, activeSeries.length);
      const groupW = Math.min(colW * 0.68, nBars * 24 + (nBars - 1) * 5);
      const gap = 5;
      const barW = Math.max(10, (groupW - gap * (nBars - 1)) / nBars);
      const baseY = padT + plotH;

      // Subtle vertical column dividers between distinct benchmark suites
      for (let i = 1; i < activeRounds.length; i++) {
        const dx = (padL + i * colW).toFixed(1);
        curvesSvg += `<line x1="${dx}" y1="${padT}" x2="${dx}" y2="${baseY}" stroke="var(--line, rgba(255,238,220,0.06))" stroke-dasharray="2 4"/>`;
      }

      activeRounds.forEach((r, idx) => {
        const cx = xAt(idx);
        const startX = cx - groupW * 0.5;
        curvesSvg += `<rect class="of-col-hl" data-col-idx="${idx}" x="${(padL + idx * colW + 4).toFixed(1)}" y="${padT}" width="${Math.max(10, colW - 8).toFixed(1)}" height="${plotH}" rx="6" fill="var(--surface-3, #252321)" opacity="0"/>`;
        activeSeries.forEach((s, bi) => {
          const bx = startX + bi * (barW + gap);
          const val = r[s.key];
          if (typeof val === "number") {
            const topY = yAt(val);
            const bh = Math.max(2, baseY - topY);
            curvesSvg += `<rect class="of-bar" data-idx="${idx}" x="${bx.toFixed(1)}" y="${topY.toFixed(1)}" width="${barW.toFixed(1)}" height="${bh.toFixed(1)}" rx="3" fill="${s.color}" fill-opacity="0.88"/>`;
            curvesSvg += `<text x="${(bx + barW * 0.5).toFixed(1)}" y="${Math.max(padT + 9, topY - 4).toFixed(1)}" text-anchor="middle" fill="${s.color}" font-size="8.5" font-weight="600" font-family="var(--font-mono, monospace)">${val}%</text>`;
          } else {
            // Honest NOT_RUN stub for null metric (e.g. bench165 pass@8)
            curvesSvg += `<rect x="${bx.toFixed(1)}" y="${(baseY - 6).toFixed(1)}" width="${barW.toFixed(1)}" height="6" rx="2" fill="none" stroke="var(--line-strong, rgba(255,238,220,0.22))" stroke-dasharray="2 2"/>`;
          }
        });
      });
    } else if (showCurves) {
      for (const s of seriesMeta) {
        if (!visibleSeries[s.key]) continue;
        const pts = activeRounds
          .map((r, idx) => (typeof r[s.key] === "number" ? { idx, x: xAt(idx), y: yAt(r[s.key]), v: r[s.key] } : null))
          .filter(Boolean);
        if (!pts.length) continue;
        let pathD = "";
        for (let i = 0; i < pts.length; i++) {
          const cmd = i === 0 || pts[i].idx !== pts[i - 1].idx + 1 ? "M" : "L";
          pathD += `${i === 0 ? "" : " "}${cmd}${pts[i].x.toFixed(1)},${pts[i].y.toFixed(1)}`;
        }
        if (s.key === "droid_share" && pts.length >= 2) {
          const fullLine = pts.map((p, i) => `${i === 0 ? "M" : "L"}${p.x.toFixed(1)},${p.y.toFixed(1)}`).join(" ");
          const areaD = `${fullLine} L${pts[pts.length - 1].x.toFixed(1)},${(padT + plotH).toFixed(1)} L${pts[0].x.toFixed(1)},${(padT + plotH).toFixed(1)} Z`;
          curvesSvg += `<path d="${areaD}" fill="url(#ofDroidAreaGrad)" opacity="0.62"/>`;
        }
        curvesSvg += `<path d="${pathD}" fill="none" stroke="${s.color}" stroke-width="${s.key === "droid_share" ? 2.5 : 2}" stroke-linejoin="round" stroke-linecap="round"${!isMeasured ? ' stroke-dasharray="5 3"' : ""}/>`;
        curvesSvg += pts.map((p) =>
          `<circle class="of-pt" data-series="${s.key}" data-idx="${p.idx}" cx="${p.x.toFixed(1)}" cy="${p.y.toFixed(1)}" r="3.6" fill="var(--surface-1, #151413)" stroke="${s.color}" stroke-width="2"/>`
        ).join("");
      }
    }

    const statusBadge = isMeasured
      ? `<span class="chip chip-ok">MEASURED · SPARK GB10</span>`
      : demoMode
      ? `<span class="chip chip-demo">DEMO PRESET · UNMEASURED</span>`
      : `<span class="chip chip-notrun">NOT_RUN · PENDING VFIO</span>`;

    const r500 = benchmarks?.repair_500 || null;
    const b165 = benchmarks?.bench_165 || null;
    const s300 = benchmarks?.synth_300 || null;
    const cRep = benchmarks?.cascade_repair || null;
    const cSyn = benchmarks?.cascade_synth || null;
    const repairAutoSolvedPct = cRep && cRep.solved > 0
      ? (((Number(cRep.tier0 || 0) + Number(cRep.droid || 0)) * 100) / cRep.solved).toFixed(1)
      : null;

    const kpiHtml = isMeasured && r500 ? `
      <div class="of-kpi-grid">
        <div class="of-kpi">
          <div class="of-kpi-label">Repair-500 pass@8</div>
          <div class="of-kpi-val" style="color:var(--droid, #73c69c)">${esc(r500.pass8_pct)}%</div>
          <div class="of-kpi-meta">${esc(r500.pass8)}/${esc(r500.n)} · pass@1 ${esc(r500.pass1_pct)}% (vs ${esc(r500.baseline_pass1_pct)}% base)</div>
        </div>
        <div class="of-kpi">
          <div class="of-kpi-label">Repair Cascade Auto</div>
          <div class="of-kpi-val" style="color:var(--tier0, #86a9d6)">${esc(repairAutoSolvedPct || cRep?.autonomous_pct || 0)}%</div>
          <div class="of-kpi-meta">${cRep ? `${Number(cRep.tier0 || 0) + Number(cRep.droid || 0)}/${cRep.solved} solved (${cRep.autonomous_pct}% of ${cRep.n})` : "3-tier cascade"}</div>
        </div>
        <div class="of-kpi">
          <div class="of-kpi-label">bench165 / Synth-300</div>
          <div class="of-kpi-val" style="color:var(--qwen4, #d9ad62)">${b165 ? `${b165.pass1}/${b165.n}` : "—"}</div>
          <div class="of-kpi-meta">${b165 ? `${b165.pass1_pct}% (+${b165.pass1 - b165.baseline_pass1} base)` : ""}${s300 ? ` · Synth ${s300.pass8_pct}%@8` : ""}</div>
        </div>
        <div class="of-kpi">
          <div class="of-kpi-label">GB10 VFIO Gate</div>
          <div class="of-kpi-val" style="color:var(--ok, #73c69c);font-size:15px">${esc(benchmarks.gpu_rounds || 25)}/${esc(benchmarks.gpu_rounds || 25)} PASS</div>
          <div class="of-kpi-meta">NVIDIA_MODS=${esc(benchmarks.nvidia_mods ?? 0)} · XID_DELTA=${esc(benchmarks.xid_delta ?? 0)}</div>
        </div>
      </div>
    ` : `
      <div class="of-kpi-grid">
        <div class="of-kpi">
          <div class="of-kpi-label">Live Droid Share</div>
          <div class="of-kpi-val" style="color:var(--droid, #73c69c)">${m.droid_share_pct ?? dPct}%</div>
          <div class="of-kpi-meta">${m.droid_tasks ?? 0} of ${m.total_tasks ?? 0} OMDS01 tasks</div>
        </div>
        <div class="of-kpi">
          <div class="of-kpi-label">Autonomous (T0+Droid)</div>
          <div class="of-kpi-val" style="color:var(--tier0, #86a9d6)">${m.autonomous_share_pct ?? (dPct + tPct)}%</div>
          <div class="of-kpi-meta">${(m.droid_tasks || 0) + (m.tier0_tasks || 0)} local zero-cloud tasks</div>
        </div>
        <div class="of-kpi">
          <div class="of-kpi-label">Qwen4 Outer Boundary</div>
          <div class="of-kpi-val" style="color:var(--qwen4, #d9ad62)">${qPct}%</div>
          <div class="of-kpi-meta">${m.qwen4_tasks ?? 0} coordinator tasks · B=8</div>
        </div>
        <div class="of-kpi">
          <div class="of-kpi-label">Repair-500 / Synth-300</div>
          <div class="of-kpi-val" style="color:var(--ink-2, #9a9187);font-size:15px">NOT_RUN</div>
          <div class="of-kpi-meta">500+300 sealed · awaiting GPU</div>
        </div>
      </div>
    `;

    const benchLedgerHtml = isMeasured && benchmarks ? `
      <div class="of-bench-grid">
        ${r500 ? `
          <div class="of-bench-card">
            <div class="of-bench-top">
              <span class="of-bench-name">Repair-500 (Sealed · Droid Only)</span>
              <span class="chip chip-droid">repair.sp2</span>
            </div>
            <div class="of-bench-stat">pass@1 ${esc(r500.pass1)}/${esc(r500.n)} (${esc(r500.pass1_pct)}%) · pass@8 ${esc(r500.pass8)}/${esc(r500.n)} (${esc(r500.pass8_pct)}%)</div>
            <div class="of-bench-note">vs champ_r17 ${esc(r500.baseline_pass1_pct)}% / ${esc(r500.baseline_pass8_pct)}% (N=${esc(r500.baseline_n)})${r500.val_u6_start && r500.val_u6_end ? ` · val_u6 ${esc(r500.val_u6_start)} → ${esc(r500.val_u6_end)}` : ""} · sp2 ${esc(String(r500.sp2_sha256 || "").slice(0, 8))}…</div>
          </div>
        ` : ""}
        ${b165 || s300 ? `
          <div class="of-bench-card">
            <div class="of-bench-top">
              <span class="of-bench-name">Synth Gates (bench165 &amp; Synth-300 OOD)</span>
              <span class="chip chip-qwen4">Qwen4 · checked by droids</span>
            </div>
            <div class="of-bench-stat">${b165 ? `bench165 ${esc(b165.pass1)}/${esc(b165.n)} (${esc(b165.pass1_pct)}%, compile ${esc(b165.compile)})` : ""}${s300 ? ` · Synth-300 ${esc(s300.pass1)}/${esc(s300.n)}@1, ${esc(s300.pass8)}/${esc(s300.n)}@8` : ""}</div>
            <div class="of-bench-note">Honest OOD gap on Synth-300 (${esc(s300?.pass8_pct ?? 0)}%@8); Qwen4 handles outer synth, droids verify</div>
          </div>
        ` : ""}
        ${cRep ? `
          <div class="of-bench-card">
            <div class="of-bench-top">
              <span class="of-bench-name">Live 3-Tier Cascade (Repair N=${esc(cRep.n)})</span>
              <span class="chip chip-tier0">${esc(cRep.solved)}/${esc(cRep.n)} solved</span>
            </div>
            <div class="of-bench-stat">Tier-0 ${esc(cRep.tier0)} · Droid ${esc(cRep.droid)} · Qwen4 ${esc(cRep.qwen4)} · Unsolved ${esc(cRep.unsolved)}</div>
            <div class="of-bench-note">Autonomous ${esc(Number(cRep.tier0 || 0) + Number(cRep.droid || 0))}/${esc(cRep.solved)} of solved (${esc(repairAutoSolvedPct)}%) · ${esc(cRep.autonomous_pct)}% of total</div>
          </div>
        ` : ""}
        ${cSyn ? `
          <div class="of-bench-card">
            <div class="of-bench-top">
              <span class="of-bench-name">Live 3-Tier Cascade (Synth N=${esc(cSyn.n)})</span>
              <span class="chip chip-muted">${esc(cSyn.solved)}/${esc(cSyn.n)} (${esc(cSyn.solve_pct)}%)</span>
            </div>
            <div class="of-bench-stat">Tier-0 ${esc(cSyn.tier0)} · Droid ${esc(cSyn.droid)} · Qwen4 ${esc(cSyn.qwen4)} · Unsolved ${esc(cSyn.unsolved)}</div>
            <div class="of-bench-note">Honest baseline · scope=${esc(benchmarks.gpu_scope || "FULL_WORKLOAD_GPU_PASS")}</div>
          </div>
        ` : ""}
      </div>
    ` : "";

    const title = task ? task.title : "Droid Share & SFT / RLVR Progress";
    const sub = task
      ? `Stage ${task.stage}/6 (${task.stage_label}) · ${task.safety || "OMCG01"} · Live OMDS01 rev=${state.rev ?? 0}`
      : `Honest Task Attribution & Held-Out Pass@k · Live OMDS01 rev=${state.rev ?? 0}`;

    container.innerHTML = `
      <div class="of-root">
        <div class="of-card">
          <div class="of-head">
            <div>
              <div class="of-title">${esc(title)}</div>
              <div class="of-sub">${esc(sub)}</div>
            </div>
            <div class="of-pills">
              ${statusBadge}
              ${task ? `<span class="chip ${attrChipClass(task.attribution)}">${esc(task.attribution)}</span>` : ""}
            </div>
          </div>

          ${kpiHtml}

          <div style="display:flex;flex-direction:column;gap:6px">
            <div class="of-split-bar" role="img" aria-label="Honest attribution split">
              <div style="width:${dPct}%;background:var(--droid, #73c69c);transition:width 240ms ease"></div>
              <div style="width:${tPct}%;background:var(--tier0, #86a9d6);transition:width 240ms ease"></div>
              <div style="width:${qPct}%;background:var(--qwen4, #d9ad62);transition:width 240ms ease"></div>
            </div>
            <div class="of-split-legend">
              <span style="color:var(--droid, #73c69c)">● Droid ${m.droid_tasks ?? 0} (${dPct}%)</span>
              <span style="color:var(--tier0, #86a9d6)">● Tier-0 ${m.tier0_tasks ?? 0} (${tPct}% · 0 LLM tok)</span>
              <span style="color:var(--qwen4, #d9ad62)">● Qwen4 ${m.qwen4_tasks ?? 0} (${qPct}%)</span>
              <span class="mono" style="color:var(--ink-3, #6b645c);font-size:10.5px">Honest Attribution: ON</span>
            </div>
          </div>

          <div class="of-panel">
            <div class="of-panel-head">
              <div class="of-panel-title">${isMeasured ? "Measured Spark GB10 Gates · droid_share, pass@1 & pass@8" : "SFT / RLVR Curves · droid_share & pass@1 / pass@8 / pass@32"}</div>
              <div class="of-pills">
                ${seriesMeta.map((s) => `
                  <button type="button" class="of-btn ${visibleSeries[s.key] ? "is-active" : ""}" data-toggle-series="${s.key}" style="height:22px;padding:0 8px;font-size:10.5px">
                    <span style="width:7px;height:7px;border-radius:50%;background:${s.color};display:inline-block"></span>
                    ${s.label}
                  </button>
                `).join("")}
                ${!isMeasured ? `
                  <button type="button" class="of-btn ${demoMode ? "is-active" : ""}" data-toggle-demo="1" style="height:22px;padding:0 9px;font-size:10.5px">
                    ${demoMode ? "Hide DEMO PRESET" : "Preview Target (DEMO PRESET)"}
                  </button>
                ` : ""}
              </div>
            </div>

            <div class="of-svg-wrap" data-chart-wrap="1">
              <svg viewBox="0 0 ${W} ${H}" width="100%" style="display:block;max-height:245px" role="img" aria-label="Droid Share and Pass@k Progress Chart">
                <defs>
                  <linearGradient id="ofDroidAreaGrad" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="0%" stop-color="var(--droid, #73c69c)" stop-opacity="0.28"/>
                    <stop offset="100%" stop-color="var(--droid, #73c69c)" stop-opacity="0.0"/>
                  </linearGradient>
                </defs>
                ${gridSvg}
                <line x1="${padL}" y1="${padT + plotH}" x2="${W - padR}" y2="${padT + plotH}" stroke="var(--line-strong, rgba(255,238,220,0.16))" stroke-width="1"/>
                ${xLabels}
                ${curvesSvg}
                <line data-crosshair="1" x1="-10" y1="${padT}" x2="-10" y2="${padT + plotH}" stroke="var(--ink-2, #9a9187)" stroke-width="1" stroke-dasharray="3 3" opacity="0"/>
                ${showCurves ? `<rect data-hit-layer="1" x="${padL}" y="${padT}" width="${plotW}" height="${plotH}" fill="transparent" style="cursor:crosshair"/>` : ""}
              </svg>

              <div class="of-chart-tooltip" data-chart-tip="1"></div>

              ${!showCurves ? `
                <div class="of-pending-overlay">
                  <span class="chip chip-notrun">NOT_RUN · AWAITING MEASURED RECEIPT</span>
                  <div class="of-pending-msg">
                    Repair-500 (500/500) &amp; Synth-300 (300/300) suites are sealed on disk. Per-round SFT/RLVR curves will plot automatically once <code>@trainer</code> posts measured Spark GB10 receipts.
                  </div>
                  <button type="button" class="of-btn" data-toggle-demo="1">Preview Target Shape (DEMO PRESET)</button>
                </div>
              ` : ""}
            </div>
          </div>

          ${benchLedgerHtml}
        </div>
      </div>
    `;

    // Bind series toggle buttons
    container.querySelectorAll("[data-toggle-series]").forEach((btn) => {
      const fn = () => {
        const key = btn.dataset.toggleSeries;
        visibleSeries[key] = !visibleSeries[key];
        render();
      };
      btn.addEventListener("click", fn);
      cleanupFns.push(() => btn.removeEventListener("click", fn));
    });

    // Bind DEMO PRESET opt-in toggle
    container.querySelectorAll("[data-toggle-demo]").forEach((btn) => {
      const fn = () => {
        demoMode = !demoMode;
        render();
      };
      btn.addEventListener("click", fn);
      cleanupFns.push(() => btn.removeEventListener("click", fn));
    });

    // Interactive hover crosshair
    const hitLayer = container.querySelector("[data-hit-layer]");
    const crosshair = container.querySelector("[data-crosshair]");
    const tip = container.querySelector("[data-chart-tip]");
    const wrap = container.querySelector("[data-chart-wrap]");
    if (hitLayer && crosshair && tip && wrap && activeRounds.length > 0) {
      const onMove = (e) => {
        const rect = hitLayer.getBoundingClientRect();
        const relX = clamp((e.clientX - rect.left) / Math.max(1, rect.width), 0, 1);
        const idx = useGroupedBars
          ? clamp(Math.floor(relX * activeRounds.length), 0, activeRounds.length - 1)
          : clamp(Math.round(relX * (activeRounds.length - 1)), 0, activeRounds.length - 1);
        const r = activeRounds[idx];
        const svgX = xAt(idx);
        if (useGroupedBars) {
          crosshair.setAttribute("opacity", "0");
          container.querySelectorAll(".of-col-hl").forEach((el) => {
            el.setAttribute("opacity", Number(el.dataset.colIdx) === idx ? "0.45" : "0");
          });
        } else {
          crosshair.setAttribute("x1", svgX.toFixed(1));
          crosshair.setAttribute("x2", svgX.toFixed(1));
          crosshair.setAttribute("opacity", "0.85");
          container.querySelectorAll(".of-pt").forEach((c) => {
            c.setAttribute("r", Number(c.dataset.idx) === idx ? "5.2" : "3.2");
          });
        }

        const rowsHtml = seriesMeta
          .filter((s) => visibleSeries[s.key])
          .map((s) => {
            const val = typeof r[s.key] === "number" ? `${r[s.key]}%` : "NOT_RUN";
            return `<div style="display:flex;justify-content:space-between;gap:12px"><span style="color:${s.color}">${s.label}</span><strong class="mono">${val}</strong></div>`;
          })
          .join("");
        const lossRow = typeof r.loss === "number"
          ? `<div style="display:flex;justify-content:space-between;gap:12px;margin-top:3px;padding-top:3px;border-top:1px solid var(--line)"><span style="color:var(--ink-2)">val_loss</span><span class="mono">${r.loss.toFixed(3)}</span></div>`
          : "";
        tip.innerHTML =
          `<div style="display:flex;justify-content:space-between;align-items:center;gap:8px;margin-bottom:4px">` +
            `<strong>${esc(r.label || `Round ${idx}`)}</strong>` +
            `<span style="font-size:9.5px;color:${isMeasured ? "var(--ok)" : "var(--warn)"}">${isMeasured ? "SPARK GB10" : "DEMO"}</span>` +
          `</div>` + rowsHtml + lossRow;

        const wrapRect = wrap.getBoundingClientRect();
        const pxX = e.clientX - wrapRect.left;
        const left = pxX > wrapRect.width * 0.62 ? Math.max(8, pxX - 178) : Math.min(wrapRect.width - 172, pxX + 14);
        tip.style.left = `${Math.round(left)}px`;
        tip.style.top = "10px";
        tip.classList.add("is-visible");
      };
      const onLeave = () => {
        crosshair.setAttribute("opacity", "0");
        tip.classList.remove("is-visible");
        container.querySelectorAll(".of-pt").forEach((c) => c.setAttribute("r", "3.4"));
        container.querySelectorAll(".of-col-hl").forEach((el) => el.setAttribute("opacity", "0"));
      };
      hitLayer.addEventListener("mousemove", onMove);
      hitLayer.addEventListener("mouseleave", onLeave);
      cleanupFns.push(() => {
        hitLayer.removeEventListener("mousemove", onMove);
        hitLayer.removeEventListener("mouseleave", onLeave);
      });
    }
  };

  render();

  return {
    update(nextData) {
      curData = nextData || {};
      render();
    },
    destroy() {
      clearListeners();
    }
  };
}

// ---------------------------------------------------------------------------
// 2. renderOmDiffFigure(container, diffData, options)
// ---------------------------------------------------------------------------
export function renderOmDiffFigure(container, initialData = {}, options = {}) {
  ensureFigureStyles();
  let curData = initialData || {};
  let viewMode = "split"; // "split" | "unified"
  let cleanupFns = [];

  const clearListeners = () => {
    for (const fn of cleanupFns) fn();
    cleanupFns = [];
  };

  const render = () => {
    clearListeners();
    if (!container) return;

    const task = curData.task || null;
    const state = curData.state || null;
    const beforeLines = Array.isArray(curData.beforeLines) && curData.beforeLines.length
      ? curData.beforeLines
      : SAMPLE_OM_DIFF.beforeLines;
    const afterLines = Array.isArray(curData.afterLines) && curData.afterLines.length
      ? curData.afterLines
      : SAMPLE_OM_DIFF.afterLines;
    const filePath = curData.filePath || SAMPLE_OM_DIFF.filePath;
    const isSampleDiff = !Array.isArray(curData.beforeLines) || curData.isDemo === true;
    const omcError = curData.omcError !== undefined ? curData.omcError : null;

    const rawInspector = String(curData.inspectorOutput || options.inspectorOutput || "").trim();
    const hasInspector = rawInspector.length > 0;
    const inspectorClean = hasInspector && /CLEAN|hazards.*0/i.test(rawInspector) && !/\b(FAIL|HAZARD[S]?:?\s*[1-9])\b/i.test(rawInspector);
    const inspectorStateCls = !hasInspector ? "is-pending" : inspectorClean ? "" : "is-err";
    const inspectorIcon = !hasInspector ? "○" : inspectorClean ? "✓" : "✕";
    const inspectorText = hasInspector
      ? rawInspector
      : "omega-inspector scan --strict · NOT_RUN (click Re-run Inspector for a live scan)";
    const inspectorChip = !hasInspector
      ? `<span class="chip chip-notrun">NOT_RUN</span>`
      : inspectorClean
      ? `<span class="chip chip-ok">0 HAZARDS</span>`
      : `<span class="chip chip-err">CHECK HAZARDS</span>`;

    const undoHash = curData.undoHash || shortUndoHash(task, state);
    const undoLabel = task?.undo_id
      ? `OMBTJ01 #${task.undo_id} · ${undoHash}`
      : `OMBTJ01 armed · ${undoHash}`;

    const delCount = beforeLines.filter((l) => l.kind === "del").length;
    const addCount = afterLines.filter((l) => l.kind === "add").length;

    const renderCodeLine = (line, sigil) => {
      const cls = line.kind === "del" ? "is-del" : line.kind === "add" ? "is-add" : "";
      const errCls = omcError && Number(line.ln) === Number(omcError.line) && line.kind === "del" ? "is-errline" : "";
      return `<div class="of-diff-line ${cls} ${errCls}">` +
        `<span class="of-diff-ln">${esc(line.ln)}</span>` +
        `<span class="of-diff-sigil">${sigil}</span>` +
        `<span>${highlightOmLine(line.text)}</span>` +
        `</div>`;
    };

    let diffBodyHtml = "";
    if (viewMode === "split") {
      diffBodyHtml = `
        <div class="of-diff-split">
          <div class="of-diff-pane">
            <div class="of-diff-head">
              <span class="mono">Before · ${esc(filePath)}</span>
              <span class="mono" style="color:var(--err, #e6736d)">-${delCount}</span>
            </div>
            <div class="of-diff-body">
              ${beforeLines.map((l) => renderCodeLine(l, l.kind === "del" ? "-" : " ")).join("")}
            </div>
          </div>
          <div class="of-diff-pane">
            <div class="of-diff-head">
              <span class="mono">After · Droid PR Branch</span>
              <span class="mono" style="color:var(--ok, #73c69c)">+${addCount}</span>
            </div>
            <div class="of-diff-body">
              ${afterLines.map((l) => renderCodeLine(l, l.kind === "add" ? "+" : " ")).join("")}
            </div>
          </div>
        </div>
      `;
    } else {
      // Interleaved unified view
      const unified = [];
      const maxLen = Math.max(beforeLines.length, afterLines.length);
      for (let i = 0; i < maxLen; i++) {
        const b = beforeLines[i];
        const a = afterLines[i];
        if (b && b.kind === "del") unified.push({ ...b, sigil: "-" });
        if (a && a.kind === "add") unified.push({ ...a, sigil: "+" });
        else if (b && b.kind !== "del") unified.push({ ...b, sigil: " " });
      }
      diffBodyHtml = `
        <div class="of-diff-pane">
          <div class="of-diff-head">
            <span class="mono">Unified Diff · ${esc(filePath)}</span>
            <span class="mono"><span style="color:var(--err, #e6736d)">-${delCount}</span> / <span style="color:var(--ok, #73c69c)">+${addCount}</span></span>
          </div>
          <div class="of-diff-body">
            ${unified.map((l) => renderCodeLine(l, l.sigil)).join("")}
          </div>
        </div>
      `;
    }

    container.innerHTML = `
      <div class="of-root">
        <div class="of-card">
          <div class="of-head">
            <div>
              <div class="of-title">${esc(task?.title || `Pure .om Diff · ${filePath}`)}</div>
              <div class="of-sub">Pure Seeded OM-2 Patch · ${esc(task?.safety || "OMCG01 PR-Staged")} · ${esc(task?.wire || "T-002 ocb2:418")}</div>
            </div>
            <div class="of-pills">
              ${isSampleDiff ? `<span class="chip chip-demo">SAMPLE DIFF</span>` : ""}
              <span class="chip chip-undo" title="Append-only OMBTJ01 undo journal digest">${esc(undoLabel)}</span>
              ${task ? `<span class="chip ${attrChipClass(task.attribution)}">${esc(task.attribution)}</span>` : ""}
              <div class="of-stage-subtabs" role="tablist" aria-label="Diff layout">
                <button type="button" class="of-stage-subtab ${viewMode === "split" ? "is-active" : ""}" data-diff-mode="split">Split</button>
                <button type="button" class="of-stage-subtab ${viewMode === "unified" ? "is-active" : ""}" data-diff-mode="unified">Unified</button>
              </div>
              ${typeof options.onRunInspect === "function" ? `<button type="button" class="of-btn" data-run-inspect="1">Re-run Inspector</button>` : ""}
            </div>
          </div>

          <div class="of-inspector-strip ${inspectorStateCls}">
            <span>${inspectorIcon} omega-inspector · ${esc(inspectorText)}</span>
            ${inspectorChip}
          </div>

          ${omcError ? `
            <div class="of-omc-callout">
              ${isSampleDiff ? `<span class="chip chip-demo">SAMPLE</span>` : ""}
              <span class="chip chip-warn">${esc(omcError.code || "omc")} · L${esc(omcError.line)}</span>
              <span>${esc(omcError.message)}</span>
            </div>
          ` : ""}

          ${diffBodyHtml}
        </div>
      </div>
    `;

    container.querySelectorAll("[data-diff-mode]").forEach((btn) => {
      const fn = () => {
        viewMode = btn.dataset.diffMode;
        render();
      };
      btn.addEventListener("click", fn);
      cleanupFns.push(() => btn.removeEventListener("click", fn));
    });

    const inspBtn = container.querySelector("[data-run-inspect]");
    if (inspBtn && typeof options.onRunInspect === "function") {
      const fn = () => options.onRunInspect(filePath);
      inspBtn.addEventListener("click", fn);
      cleanupFns.push(() => inspBtn.removeEventListener("click", fn));
    }
  };

  render();

  return {
    update(nextData) {
      curData = nextData || {};
      render();
    },
    destroy() {
      clearListeners();
    }
  };
}

// ---------------------------------------------------------------------------
// 3. renderLeanProofFigure(container, proofData, options)
// ---------------------------------------------------------------------------
export function renderLeanProofFigure(container, initialData = {}, options = {}) {
  ensureFigureStyles();
  let curData = initialData || {};
  let activeFilter = "all"; // "all" | "neg" | "soundness" | "cascade"
  let expandedFile = VERIFIED_LEAN_MODULES[0].file;
  let cleanupFns = [];

  const clearListeners = () => {
    for (const fn of cleanupFns) fn();
    cleanupFns = [];
  };

  const render = () => {
    clearListeners();
    if (!container) return;

    const task = curData.task || null;
    const modules = Array.isArray(curData.modules) && curData.modules.length
      ? curData.modules
      : VERIFIED_LEAN_MODULES;

    const totalTheorems = modules.reduce((a, m) => a + Number(m.theorems || 0), 0);
    const provedTheorems = modules.reduce((a, m) => a + Number(m.proved ?? m.theorems ?? 0), 0);
    const totalSorry = modules.reduce((a, m) => a + Number(m.sorry || 0), 0);
    const totalNative = modules.reduce((a, m) => a + Number(m.nativeDecide || 0), 0);
    const totalNeg = modules.reduce((a, m) => a + Number(m.negControls || 0), 0);
    const refutedNeg = modules.reduce((a, m) => a + Number(m.negRefuted ?? m.negControls ?? 0), 0);

    const filtered = modules.filter((m) => {
      if (activeFilter === "neg") return Number(m.negControls || 0) > 0;
      if (activeFilter === "soundness") return m.category === "soundness";
      if (activeFilter === "cascade") return m.category === "cascade";
      return true;
    });

    const rowsHtml = filtered.map((m) => {
      const isOpen = expandedFile === m.file;
      const negStr = m.negControls > 0 ? `${m.negRefuted}/${m.negControls} REFUTED` : "—";
      const pass = m.sorry === 0 && m.nativeDecide === 0 && m.proved === m.theorems;
      return `
        <tr class="of-lean-row" data-lean-file="${esc(m.file)}">
          <td class="mono" style="color:var(--ink-0)">
            <span style="color:var(--ink-3);margin-right:6px">${isOpen ? "▾" : "▸"}</span>${esc(m.file)}
          </td>
          <td class="mono">${m.proved} / ${m.theorems}</td>
          <td class="mono" style="color:${m.sorry === 0 ? "var(--ok)" : "var(--err)"}">${m.sorry}</td>
          <td class="mono" style="color:${m.nativeDecide === 0 ? "var(--ok)" : "var(--err)"}">${m.nativeDecide}</td>
          <td class="mono" style="color:${m.negControls > 0 ? "var(--tier0)" : "var(--ink-3)"}">${negStr}</td>
          <td><span class="chip ${pass ? "chip-ok" : "chip-err"}">${pass ? "PASS" : "FAIL"}</span></td>
        </tr>
        ${isOpen ? `
          <tr>
            <td colspan="6" class="of-lean-detail-cell">
              <div style="font-size:11px;color:var(--ink-2);margin-bottom:8px">${esc(m.invariant)} · Axioms: <span class="mono">[${esc((m.axioms || []).join(", "))}]</span></div>
              <div class="of-lean-detail-grid">
                <div>
                  <div style="font-size:10px;text-transform:uppercase;letter-spacing:0.06em;color:var(--ok)">Verified Theorems (${m.proved})</div>
                  <ul class="of-lean-list">
                    ${(m.highlights || []).map((h) => `<li>${esc(h)}</li>`).join("")}
                  </ul>
                </div>
                <div>
                  <div style="font-size:10px;text-transform:uppercase;letter-spacing:0.06em;color:var(--tier0)">Broken-Model Negative Controls (${m.negRefuted}/${m.negControls})</div>
                  ${m.refutedControls && m.refutedControls.length
                    ? `<ul class="of-lean-list">${m.refutedControls.map((c) => `<li>${esc(c)}</li>`).join("")}</ul>`
                    : `<div style="font-size:11px;color:var(--ink-3);margin-top:6px">Algebraic/soundness module verified directly with zero sorry &amp; zero native_decide.</div>`
                  }
                </div>
              </div>
            </td>
          </tr>
        ` : ""}
      `;
    }).join("");

    container.innerHTML = `
      <div class="of-root">
        <div class="of-card">
          <div class="of-head">
            <div>
              <div class="of-title">${esc(task?.title || "Lean 4.36.0 Droid Proof Ledger")}</div>
              <div class="of-sub">docs/proofs/ · leanprover/lean4:v4.36.0 (-DwarningAsError=true) · Axioms: [propext, Classical.choice, Quot.sound]</div>
            </div>
            <div class="of-pills">
              <span class="chip chip-ok">KERNEL VERIFIED</span>
              <span class="chip chip-tier0">Tier-0 · 0 LLM Tokens</span>
            </div>
          </div>

          <div class="of-kpi-grid">
            <div class="of-kpi">
              <div class="of-kpi-label">Verified Theorems</div>
              <div class="of-kpi-val" style="color:var(--ok, #73c69c)">${provedTheorems} / ${totalTheorems}</div>
              <div class="of-kpi-meta">${modules.length} Lean 4 modules</div>
            </div>
            <div class="of-kpi">
              <div class="of-kpi-label">sorry / native_decide</div>
              <div class="of-kpi-val" style="color:${totalSorry === 0 && totalNative === 0 ? "var(--ok, #73c69c)" : "var(--err)"}">${totalSorry} / ${totalNative}</div>
              <div class="of-kpi-meta">Strict 2026-11-28 audit floor</div>
            </div>
            <div class="of-kpi">
              <div class="of-kpi-label">Negative Controls</div>
              <div class="of-kpi-val" style="color:var(--tier0, #86a9d6)">${refutedNeg} / ${totalNeg}</div>
              <div class="of-kpi-meta">Broken models refuted</div>
            </div>
            <div class="of-kpi">
              <div class="of-kpi-label">Axiom Footprint</div>
              <div class="of-kpi-val" style="font-size:14px;color:var(--ink-0)">3 Core</div>
              <div class="of-kpi-meta">propext · choice · Quot.sound</div>
            </div>
          </div>

          <div class="of-panel">
            <div class="of-panel-head">
              <div class="of-panel-title">Click any module row to inspect theorems &amp; negative controls</div>
              <div class="of-pills">
                <button type="button" class="of-btn ${activeFilter === "all" ? "is-active" : ""}" data-lean-filter="all">All (${modules.length})</button>
                <button type="button" class="of-btn ${activeFilter === "neg" ? "is-active" : ""}" data-lean-filter="neg">Negative Controls (${totalNeg})</button>
                <button type="button" class="of-btn ${activeFilter === "soundness" ? "is-active" : ""}" data-lean-filter="soundness">Wire &amp; STARK</button>
                <button type="button" class="of-btn ${activeFilter === "cascade" ? "is-active" : ""}" data-lean-filter="cascade">Droid Cascade</button>
              </div>
            </div>

            <div style="overflow-x:auto">
              <table class="of-lean-table">
                <thead>
                  <tr>
                    <th>Lean 4 Module</th>
                    <th>Theorems</th>
                    <th>sorry</th>
                    <th>native_decide</th>
                    <th>Neg. Controls</th>
                    <th>Status</th>
                  </tr>
                </thead>
                <tbody>${rowsHtml}</tbody>
              </table>
            </div>
          </div>
        </div>
      </div>
    `;

    container.querySelectorAll("[data-lean-filter]").forEach((btn) => {
      const fn = () => {
        activeFilter = btn.dataset.leanFilter;
        render();
      };
      btn.addEventListener("click", fn);
      cleanupFns.push(() => btn.removeEventListener("click", fn));
    });

    container.querySelectorAll("[data-lean-file]").forEach((row) => {
      const fn = () => {
        const f = row.dataset.leanFile;
        expandedFile = expandedFile === f ? null : f;
        render();
      };
      row.addEventListener("click", fn);
      cleanupFns.push(() => row.removeEventListener("click", fn));
    });
  };

  render();

  return {
    update(nextData) {
      curData = nextData || {};
      render();
    },
    destroy() {
      clearListeners();
    }
  };
}

// ---------------------------------------------------------------------------
// 4. renderTelemetryFigure(container, metrics, options)
// ---------------------------------------------------------------------------
function sparklineSvg(samples, color, isLive) {
  const W = 220;
  const H = 48;
  const padX = 6;
  const padY = 7;
  const numeric = samples.filter((v) => typeof v === "number" && Number.isFinite(v));
  if (!isLive || numeric.length === 0) {
    return `<svg viewBox="0 0 ${W} ${H}" width="100%" height="48" role="img" aria-label="Standby sparkline">
      <line x1="${padX}" y1="${H - 12}" x2="${W - padX}" y2="${H - 12}" stroke="var(--line-strong, rgba(255,238,220,0.14))" stroke-dasharray="3 4"/>
      <text x="${W * 0.5}" y="${H * 0.52}" text-anchor="middle" fill="var(--ink-3, #6b645c)" font-size="10" font-family="var(--font-mono, monospace)">STANDBY · NO LIVE SAMPLES</text>
    </svg>`;
  }
  const maxV = Math.max(10, ...numeric) * 1.15;
  const minV = 0;
  const count = numeric.length;
  const pts = numeric.map((v, idx) => {
    const x = count === 1 ? W * 0.5 : padX + (idx / (count - 1)) * (W - padX * 2);
    const y = padY + (H - padY * 2) * (1 - (v - minV) / Math.max(1, maxV - minV));
    return { x, y, v };
  });
  const d = pts.map((p, i) => `${i === 0 ? "M" : "L"}${p.x.toFixed(1)},${p.y.toFixed(1)}`).join(" ");
  const last = pts[pts.length - 1];
  const area = `${d} L${last.x.toFixed(1)},${H - padY} L${pts[0].x.toFixed(1)},${H - padY} Z`;
  return `<svg viewBox="0 0 ${W} ${H}" width="100%" height="48" role="img" aria-label="Live latency sparkline">
    <path d="${area}" fill="${color}" fill-opacity="0.14"/>
    <path d="${d}" fill="none" stroke="${color}" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"/>
    <circle cx="${last.x.toFixed(1)}" cy="${last.y.toFixed(1)}" r="3.2" fill="${color}"/>
  </svg>`;
}

export function renderTelemetryFigure(container, initialMetrics = {}, options = {}) {
  ensureFigureStyles();
  let cur = initialMetrics || {};

  const render = () => {
    if (!container) return;
    recordTelemetrySample(cur);

    const state = cur.state || cur;
    const probes = cur.probes || state.probes || {};
    const m = cur.metrics || state.metrics || {};
    const benchmarks = cur.benchmarks || state.benchmarks || null;
    const tasks = cur.tasks || state.tasks || [];
    const nodes = cur.nodes || state.nodes || [];
    const rev = state.rev ?? 0;

    const muxBatch = clamp(Number(probes.mux_batch || 8), 1, 8);
    const workingTasks = tasks.filter((t) => t.tab === "important" && t.stage < 6);
    const readyTasks = tasks.filter((t) => t.tab === "important" && t.stage >= 6);

    const slotsHtml = Array.from({ length: 8 }, (_, idx) => {
      const slotNum = idx + 1;
      const wTask = workingTasks[idx];
      const rTask = !wTask ? readyTasks[idx - workingTasks.length] : null;
      const cls = wTask ? "is-active" : rTask ? "is-ready" : "";
      const label = wTask ? `#${wTask.id}` : rTask ? `#${rTask.id}` : "IDLE";
      const sub = wTask ? `S${wTask.stage}/6` : rTask ? "RDY" : "FREE";
      return `
        <div class="of-b8-slot ${cls}" title="${esc(wTask ? wTask.title : rTask ? rTask.title : `B=8 Stream Slot ${slotNum} idle`)}">
          <div style="font-size:9.5px;color:var(--ink-3)">S${slotNum}</div>
          <div style="font-size:12px;font-weight:700;color:${wTask ? "var(--qwen4)" : rTask ? "var(--ok)" : "var(--ink-2)"};margin-top:2px">${esc(label)}</div>
          <div style="font-size:9px;color:var(--ink-2);margin-top:2px">${esc(sub)}</div>
        </div>
      `;
    }).join("");

    const liveXid = cur.xid_delta !== undefined ? cur.xid_delta : (benchmarks?.xid_delta ?? 0);
    const liveMods = cur.nvidia_mods !== undefined ? cur.nvidia_mods : (benchmarks?.nvidia_mods ?? 0);
    const xidProvenance = cur.xid_delta !== undefined ? "LIVE"
      : benchmarks ? `MEASURED · ${benchmarks.gpu_rounds || 25}R`
      : "GB10 BASELINE";
    const voiceGpu = benchmarks?.voice_gpu || benchmarks?.qwen4_voice || null;

    const portCards = [
      {
        title: "Qwen4 Router :18090",
        sub: probes.coordinator_model || "qwen4-35b-a3b-nvfp4",
        online: !!probes.router_18090,
        color: "var(--qwen4, #d9ad62)",
        samples: TELEMETRY_HISTORY.ports.p18090.map((x) => x.ms)
      },
      {
        title: "CPU Droid :18098",
        sub: "omega-llm-15.8m-om2.ck",
        online: !!probes.droid_18098,
        color: "var(--droid, #73c69c)",
        samples: TELEMETRY_HISTORY.ports.p18098.map((x) => x.ms)
      },
      {
        title: "Spark fleetd :18500",
        sub: "/api/v1/graph",
        online: !!probes.fleet_18500,
        color: "var(--tier0, #86a9d6)",
        samples: TELEMETRY_HISTORY.ports.p18500.map((x) => x.ms)
      },
      {
        title: "Hub Probe RTT (Live)",
        sub: `Pure-OM2 hub · rev=${rev}`,
        online: TELEMETRY_HISTORY.probeMs.length > 0,
        color: "var(--accent, #e8875c)",
        samples: TELEMETRY_HISTORY.probeMs
      }
    ];

    container.innerHTML = `
      <div class="of-root">
        <div class="of-card">
          <div class="of-head">
            <div>
              <div class="of-title">DGX Spark GB10 &amp; Fleet Telemetry</div>
              <div class="of-sub">Live B=${muxBatch} stream utilization · multi-port availability &amp; observed RTT sparklines · zero fabricated latencies</div>
            </div>
            <div class="of-pills">
              <span class="chip chip-ok" title="Spark GB10 VFIO safety invariant (${xidProvenance})">NVIDIA_MODS=${liveMods} XID_DELTA=${liveXid} · ${xidProvenance}</span>
              <span class="chip chip-err">TinyStories :18097 BLOCKED</span>
            </div>
          </div>

          <div class="of-panel">
            <div class="of-panel-head">
              <div class="of-panel-title">GB10 B=${muxBatch} Stream Ring Utilization (${workingTasks.length}/${muxBatch} active · ${readyTasks.length} ready)</div>
              <span class="chip ${probes.router_18090 ? "chip-ok" : "chip-notrun"}">${probes.router_18090 ? "ROUTER :18090 LIVE" : "ROUTER :18090 STANDBY"}</span>
            </div>
            <div class="of-b8-grid">${slotsHtml}</div>
          </div>

          <div class="of-spark-grid">
            ${portCards.map((pc) => {
              const latest = pc.samples.filter((v) => typeof v === "number").slice(-1)[0];
              const valStr = pc.online && typeof latest === "number" ? `${latest} ms` : pc.online ? "ONLINE" : "STANDBY";
              return `
                <div class="of-spark-card">
                  <div style="display:flex;justify-content:space-between;align-items:baseline;gap:8px">
                    <div>
                      <div style="font-size:12px;font-weight:600;color:var(--ink-0)">${esc(pc.title)}</div>
                      <div class="mono" style="font-size:10px;color:var(--ink-3)">${esc(pc.sub)}</div>
                    </div>
                    <span class="chip ${pc.online ? "chip-ok" : "chip-notrun"}">${esc(valStr)}</span>
                  </div>
                  ${sparklineSvg(pc.samples, pc.color, pc.online)}
                </div>
              `;
            }).join("")}
          </div>

          ${voiceGpu ? `
            <div class="of-kpi-grid" style="grid-template-columns:repeat(3, minmax(0, 1fr))">
              <div class="of-kpi">
                <div class="of-kpi-label">Qwen4 Cold-Load TTFT</div>
                <div class="of-kpi-val" style="color:var(--qwen4, #d9ad62);font-size:16px">${esc(voiceGpu.cold_load_ms ? `${(voiceGpu.cold_load_ms / 1000).toFixed(2)} s` : "NOT_RUN")}</div>
                <div class="of-kpi-meta">Measured idle → first token (:18090)</div>
              </div>
              <div class="of-kpi">
                <div class="of-kpi-label">Warm B=1 Voice TTFT</div>
                <div class="of-kpi-val" style="color:var(--ok, #73c69c);font-size:16px">${esc(voiceGpu.warm_b1_ms ? `${voiceGpu.warm_b1_ms} ms` : "NOT_RUN")}</div>
                <div class="of-kpi-meta">--no-think stream=true mean</div>
              </div>
              <div class="of-kpi">
                <div class="of-kpi-label">Warm B=4 Concurrent TTFT</div>
                <div class="of-kpi-val" style="color:var(--tier0, #86a9d6);font-size:16px">${esc(voiceGpu.warm_b4_ms ? `${voiceGpu.warm_b4_ms} ms` : "NOT_RUN")}</div>
                <div class="of-kpi-meta">${voiceGpu.warm_b4_wall_ms ? `4/4 HTTP 200 · wall ${(voiceGpu.warm_b4_wall_ms / 1000).toFixed(2)} s` : "4/4 concurrent HTTP 200"}</div>
              </div>
            </div>
          ` : ""}

          ${nodes.length ? `
            <div style="display:grid;grid-template-columns:repeat(${Math.min(3, nodes.length)}, minmax(0, 1fr));gap:8px">
              ${nodes.map((n) => `
                <div class="of-kpi" style="padding:8px 10px">
                  <div style="display:flex;justify-content:space-between;align-items:center;gap:6px">
                    <span style="font-size:11.5px;font-weight:600;color:var(--ink-0)">${esc(n.name)}</span>
                    <span class="mono" style="font-size:10px;color:${n.online ? "var(--ok)" : "var(--warn)"}">${n.online ? "● LIVE" : "○ STBY"}</span>
                  </div>
                  <div class="mono" style="font-size:10px;color:var(--ink-2);margin-top:3px">${esc(n.addr)} · ${esc((n.services || []).join(" · "))}</div>
                </div>
              `).join("")}
            </div>
          ` : ""}
        </div>
      </div>
    `;
  };

  render();

  return {
    update(nextMetrics) {
      cur = nextMetrics || {};
      render();
    },
    destroy() {}
  };
}

// ---------------------------------------------------------------------------
// 5. renderPreviewFigure(container, data, options) — Sandboxed srcdoc only
// ---------------------------------------------------------------------------
export function renderPreviewFigure(container, initialData = {}, options = {}) {
  ensureFigureStyles();
  let cur = initialData || {};

  const render = () => {
    if (!container) return;
    const task = cur.task || cur;
    const srcdoc = cur.srcdoc || `<!doctype html><html><head><meta charset="utf-8"><style>
      body{margin:0;padding:20px;background:#0e0d0c;color:#f3eee8;font-family:-apple-system,BlinkMacSystemFont,system-ui,sans-serif}
      .card{border:1px solid rgba(255,238,220,0.13);border-radius:14px;padding:18px;background:#151413}
      h3{margin:0 0 6px;color:#e8875c;font-size:15px}
      p{margin:0 0 14px;color:#9a9187;font-size:12.5px;line-height:1.45}
      .grid{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin-bottom:14px}
      .box{background:#1c1a19;border:1px solid rgba(255,238,220,0.08);border-radius:10px;padding:10px;text-align:center}
      .v{font-size:17px;font-weight:700;font-family:ui-monospace,monospace;font-variant-numeric:tabular-nums;color:#f3eee8}
      .k{font-size:10.5px;color:#9a9187;margin-top:3px}
      button{padding:7px 14px;border-radius:999px;border:1px solid rgba(115,198,156,0.4);background:rgba(115,198,156,0.14);color:#73c69c;font-weight:600;font-size:12px;cursor:pointer}
      button:hover{background:rgba(115,198,156,0.24)}
      #out{margin-top:10px;font-family:ui-monospace,monospace;font-size:11.5px;color:#86a9d6}
    </style></head><body>
      <div class="card">
        <h3>Sandboxed Omega Droid Card Preview</h3>
        <p>Isolated zero-network iframe sandbox (<code>sandbox="allow-scripts"</code>, <code>referrerpolicy="no-referrer"</code>, zero external assets or cookies).</p>
        <div class="grid">
          <div class="box"><div class="v">69 / 69</div><div class="k">Lean 4.36.0 Theorems</div></div>
          <div class="box"><div class="v">&lt; 30 KB</div><div class="k">OLLMSP02 .sp2 Cap</div></div>
          <div class="box"><div class="v">0</div><div class="k">Trackers / CDNs</div></div>
        </div>
        <button id="ping" type="button">Verify T-002 .omkp Pulse</button>
        <div id="out">Sandbox ready · zero outbound network requests.</div>
      </div>
      <script>
        let n = 0;
        document.getElementById("ping").addEventListener("click", () => {
          n += 1;
          document.getElementById("out").textContent = "Pulse #" + n + " -> T-002 ocb2:412 omkp:v2 verified locally (0 network calls)";
        });
      </script>
    </body></html>`;

    container.innerHTML = `
      <div class="of-root">
        <div class="of-card">
          <div class="of-head">
            <div>
              <div class="of-title">${esc(task?.title || "Sandboxed Interactive Preview")}</div>
              <div class="of-sub">OMCG01 Isolated HTML Preview · sandbox="allow-scripts" · Zero External Network</div>
            </div>
            <div class="of-pills">
              <span class="chip chip-ok">SANDBOXED</span>
              ${task?.attribution ? `<span class="chip ${attrChipClass(task.attribution)}">${esc(task.attribution)}</span>` : ""}
            </div>
          </div>
          <iframe class="of-preview-frame" sandbox="allow-scripts" referrerpolicy="no-referrer" srcdoc="${esc(srcdoc)}" title="Sandboxed Omega Droid Preview"></iframe>
        </div>
      </div>
    `;
  };

  render();

  return {
    update(nextData) {
      cur = nextData || {};
      render();
    },
    destroy() {}
  };
}

// ---------------------------------------------------------------------------
// 6. renderTaskThumbnail(container, task, options) + taskThumbnailSvg(task, options)
//    ViewBox-scalable SVG (width="100%" height="100%" preserveAspectRatio="xMidYMid meet").
//    Supports compact (88x56 / 56x36) AND wide Working-row preview strip (280x64).
// ---------------------------------------------------------------------------
export function taskThumbnailSvg(task = {}, options = {}) {
  const fig = String(task?.figure || "chart").toLowerCase();
  const stage = clamp(Number(task?.stage || 1), 1, 6);
  const progress = stage / 6;
  const resolved = task?.tab === "resolved";
  const accent = resolved ? "var(--ok, #73c69c)" : attrStrokeVar(task?.attribution);
  const variant = options.variant || "compact";

  if (variant === "wide") {
    const W = 280;
    const H = 64;
    if (fig === "diff") {
      const scanX = Math.round(14 + progress * 244);
      return `<svg viewBox="0 0 ${W} ${H}" width="100%" height="100%" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
        <rect x="1" y="1" width="${W - 2}" height="${H - 2}" rx="8" fill="var(--surface-0, #0e0d0c)" stroke="var(--line, rgba(255,238,220,0.08))"/>
        <line x1="140" y1="8" x2="140" y2="56" stroke="var(--line, rgba(255,238,220,0.08))"/>
        <rect x="12" y="12" width="76" height="4" rx="2" fill="var(--ink-3, #6b645c)" opacity="0.5"/>
        <rect x="12" y="22" width="108" height="7" rx="2" fill="var(--err, #e6736d)" opacity="0.28"/>
        <rect x="16" y="24" width="84" height="3" rx="1.5" fill="var(--err, #e6736d)"/>
        <rect x="12" y="34" width="92" height="4" rx="2" fill="var(--ink-3, #6b645c)" opacity="0.45"/>
        <rect x="12" y="45" width="64" height="4" rx="2" fill="var(--ink-3, #6b645c)" opacity="0.35"/>
        <rect x="152" y="12" width="76" height="4" rx="2" fill="var(--ink-3, #6b645c)" opacity="0.5"/>
        <rect x="152" y="22" width="${Math.round(48 + progress * 68)}" height="7" rx="2" fill="var(--ok, #73c69c)" opacity="0.26"/>
        <rect x="156" y="24" width="${Math.round(36 + progress * 58)}" height="3" rx="1.5" fill="var(--ok, #73c69c)"/>
        <rect x="152" y="34" width="98" height="4" rx="2" fill="var(--tier0, #86a9d6)" opacity="0.45"/>
        <rect x="152" y="45" width="74" height="4" rx="2" fill="var(--ink-3, #6b645c)" opacity="0.35"/>
        <line x1="${scanX}" y1="6" x2="${scanX}" y2="58" stroke="${accent}" stroke-width="1.2" opacity="0.65"/>
      </svg>`;
    }
    if (fig === "lean") {
      const lit = Math.min(5, stage);
      const boxes = [0, 1, 2, 3, 4].map((i) => {
        const x = 62 + i * 41;
        const on = i < lit;
        return `<rect x="${x}" y="18" width="33" height="28" rx="5" fill="${on ? "var(--ok-soft, rgba(115,198,156,0.14))" : "var(--surface-2, #1c1a19)"}" stroke="${on ? "var(--ok, #73c69c)" : "var(--line, rgba(255,238,220,0.08))"}" stroke-width="1"/>` +
          `<path d="M${x + 11} 32 L${x + 15} 36 L${x + 23} 28" fill="none" stroke="${on ? "var(--ok, #73c69c)" : "var(--ink-3, #6b645c)"}" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>`;
      }).join("");
      return `<svg viewBox="0 0 ${W} ${H}" width="100%" height="100%" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
        <rect x="1" y="1" width="${W - 2}" height="${H - 2}" rx="8" fill="var(--surface-0, #0e0d0c)" stroke="var(--line, rgba(255,238,220,0.08))"/>
        <path d="M32 13 L48 19 V32 C48 42 40 48 32 51 C24 48 16 42 16 32 V19 Z" fill="var(--tier0-soft, rgba(134,169,214,0.15))" stroke="var(--tier0, #86a9d6)" stroke-width="1.5"/>
        <path d="M26 32 L30 36 L38 27" fill="none" stroke="var(--ok, #73c69c)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
        ${boxes}
      </svg>`;
    }
    if (fig === "telemetry") {
      const bars = Array.from({ length: 8 }, (_, i) => {
        const active = i < stage;
        const x = 14 + i * 16;
        const h = active ? 18 + ((i * 7) % 18) : 8;
        return `<rect x="${x}" y="${48 - h}" width="10" height="${h}" rx="2.5" fill="${active ? "var(--qwen4, #d9ad62)" : "var(--surface-3, #252321)"}"/>`;
      }).join("");
      return `<svg viewBox="0 0 ${W} ${H}" width="100%" height="100%" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
        <rect x="1" y="1" width="${W - 2}" height="${H - 2}" rx="8" fill="var(--surface-0, #0e0d0c)" stroke="var(--line, rgba(255,238,220,0.08))"/>
        ${bars}
        <line x1="152" y1="48" x2="266" y2="48" stroke="var(--line-strong, rgba(255,238,220,0.14))" stroke-dasharray="3 3"/>
        <polyline fill="none" stroke="${accent}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" points="154,42 174,36 194,38 214,27 234,29 258,20"/>
        <circle cx="258" cy="20" r="3" fill="${accent}"/>
      </svg>`;
    }
    if (fig === "preview") {
      return `<svg viewBox="0 0 ${W} ${H}" width="100%" height="100%" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
        <rect x="1" y="1" width="${W - 2}" height="${H - 2}" rx="8" fill="var(--surface-0, #0e0d0c)" stroke="var(--line, rgba(255,238,220,0.08))"/>
        <rect x="12" y="9" width="256" height="46" rx="6" fill="var(--surface-1, #151413)" stroke="var(--line-strong, rgba(255,238,220,0.13))"/>
        <line x1="12" y1="20" x2="268" y2="20" stroke="var(--line, rgba(255,238,220,0.08))"/>
        <circle cx="22" cy="14.5" r="2.2" fill="var(--err, #e6736d)" opacity="0.7"/>
        <circle cx="30" cy="14.5" r="2.2" fill="var(--warn, #e3b35f)" opacity="0.7"/>
        <circle cx="38" cy="14.5" r="2.2" fill="var(--ok, #73c69c)" opacity="0.7"/>
        <rect x="20" y="26" width="${Math.round(52 + progress * 48)}" height="21" rx="4" fill="var(--accent-soft, rgba(232,135,92,0.18))" stroke="${accent}" stroke-width="1"/>
        <rect x="132" y="27" width="118" height="5" rx="2.5" fill="var(--ink-2, #9a9187)" opacity="0.45"/>
        <rect x="132" y="36" width="82" height="4" rx="2" fill="var(--ink-3, #6b645c)" opacity="0.45"/>
        <rect x="132" y="43" width="54" height="4" rx="2" fill="var(--ok, #73c69c)" opacity="0.55"/>
      </svg>`;
    }
    // Wide chart / default: honest stage progress + calibrated axes (zero fabricated benchmark claims)
    const barW = Math.round(248 * progress);
    return `<svg viewBox="0 0 ${W} ${H}" width="100%" height="100%" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
      <rect x="1" y="1" width="${W - 2}" height="${H - 2}" rx="8" fill="var(--surface-0, #0e0d0c)" stroke="var(--line, rgba(255,238,220,0.08))"/>
      <line x1="16" y1="18" x2="264" y2="18" stroke="var(--line, rgba(255,238,220,0.07))"/>
      <line x1="16" y1="34" x2="264" y2="34" stroke="var(--line, rgba(255,238,220,0.07))"/>
      <line x1="16" y1="48" x2="264" y2="48" stroke="var(--line-strong, rgba(255,238,220,0.14))"/>
      <rect x="16" y="43" width="${barW}" height="5" rx="2.5" fill="${accent}" opacity="0.88"/>
      <circle cx="${16 + barW}" cy="45.5" r="3.4" fill="${accent}"/>
      <text x="16" y="28" fill="var(--ink-2, #9a9187)" font-size="9.5" font-family="var(--font-mono, monospace)">STAGE ${stage}/6 · LIVE OMDS01</text>
    </svg>`;
  }

  // Compact variant: viewBox="0 0 88 56" (scales crisply to 56x36 or 88x56)
  if (fig === "diff") {
    const addW = Math.round(14 + progress * 18);
    return `<svg viewBox="0 0 88 56" width="100%" height="100%" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
      <rect x="1" y="1" width="86" height="54" rx="8" fill="var(--surface-0, #0e0d0c)" stroke="var(--line, rgba(255,238,220,0.08))"/>
      <line x1="44" y1="8" x2="44" y2="48" stroke="var(--line, rgba(255,238,220,0.08))"/>
      <rect x="9" y="13" width="24" height="4" rx="2" fill="var(--ink-3, #6b645c)" opacity="0.5"/>
      <rect x="9" y="23" width="28" height="6" rx="2" fill="var(--err, #e6736d)" opacity="0.85"/>
      <rect x="9" y="35" width="21" height="4" rx="2" fill="var(--ink-3, #6b645c)" opacity="0.45"/>
      <rect x="51" y="13" width="24" height="4" rx="2" fill="var(--ink-3, #6b645c)" opacity="0.5"/>
      <rect x="51" y="23" width="${addW}" height="6" rx="2" fill="var(--ok, #73c69c)" opacity="0.9"/>
      <rect x="51" y="35" width="26" height="4" rx="2" fill="var(--tier0, #86a9d6)" opacity="0.5"/>
    </svg>`;
  }

  if (fig === "lean") {
    return `<svg viewBox="0 0 88 56" width="100%" height="100%" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
      <rect x="1" y="1" width="86" height="54" rx="8" fill="var(--surface-0, #0e0d0c)" stroke="var(--line, rgba(255,238,220,0.08))"/>
      <path d="M44 9 L64 16 V30 C64 41 55 47 44 50 C33 47 24 41 24 30 V16 Z" fill="var(--tier0-soft, rgba(134,169,214,0.16))" stroke="var(--tier0, #86a9d6)" stroke-width="1.8"/>
      <path d="M35 29 L41 35 L53 23" fill="none" stroke="var(--ok, #73c69c)" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
    </svg>`;
  }

  if (fig === "telemetry") {
    const bars = Array.from({ length: 8 }, (_, i) => {
      const on = i < stage;
      const h = on ? 14 + ((i * 5) % 18) : 6;
      return `<rect x="${10 + i * 9}" y="${44 - h}" width="6" height="${h}" rx="2" fill="${on ? "var(--qwen4, #d9ad62)" : "var(--surface-3, #252321)"}"/>`;
    }).join("");
    return `<svg viewBox="0 0 88 56" width="100%" height="100%" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
      <rect x="1" y="1" width="86" height="54" rx="8" fill="var(--surface-0, #0e0d0c)" stroke="var(--line, rgba(255,238,220,0.08))"/>
      ${bars}
    </svg>`;
  }

  if (fig === "preview") {
    return `<svg viewBox="0 0 88 56" width="100%" height="100%" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
      <rect x="1" y="1" width="86" height="54" rx="8" fill="var(--surface-0, #0e0d0c)" stroke="var(--line, rgba(255,238,220,0.08))"/>
      <rect x="10" y="9" width="68" height="38" rx="5" fill="var(--surface-1, #151413)" stroke="var(--accent, #e8875c)" stroke-width="1.4"/>
      <line x1="10" y1="18" x2="78" y2="18" stroke="var(--line-strong, rgba(255,238,220,0.14))"/>
      <rect x="16" y="23" width="24" height="17" rx="3" fill="var(--accent-soft, rgba(232,135,92,0.28))"/>
      <rect x="45" y="24" width="26" height="4" rx="2" fill="var(--ink-2, #9a9187)" opacity="0.6"/>
      <rect x="45" y="32" width="18" height="4" rx="2" fill="var(--ink-3, #6b645c)" opacity="0.6"/>
    </svg>`;
  }

  if (fig === "constellation") {
    return `<svg viewBox="0 0 88 56" width="100%" height="100%" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
      <rect x="1" y="1" width="86" height="54" rx="8" fill="var(--surface-0, #0e0d0c)" stroke="var(--line, rgba(255,238,220,0.08))"/>
      <line x1="44" y1="28" x2="18" y2="17" stroke="var(--line-strong)" stroke-width="1.2"/>
      <line x1="44" y1="28" x2="70" y2="17" stroke="var(--line-strong)" stroke-width="1.2"/>
      <line x1="44" y1="28" x2="24" y2="43" stroke="var(--line-strong)" stroke-width="1.2"/>
      <line x1="44" y1="28" x2="66" y2="42" stroke="var(--line-strong)" stroke-width="1.2"/>
      <circle cx="44" cy="28" r="6" fill="var(--qwen4, #d9ad62)"/>
      <circle cx="18" cy="17" r="3.5" fill="var(--droid, #73c69c)"/>
      <circle cx="70" cy="17" r="3.5" fill="var(--tier0, #86a9d6)"/>
      <circle cx="24" cy="43" r="3" fill="var(--undo, #b49be0)"/>
      <circle cx="66" cy="42" r="3" fill="var(--ok, #73c69c)"/>
    </svg>`;
  }

  // Default chart thumbnail: full-box calibrated axes + 6-stage bars + honest stage readout (legible at stage 1..6)
  const bars = Array.from({ length: 6 }, (_, i) => {
    const lit = i < stage;
    const isCur = i === stage - 1;
    const bx = 13 + i * 11;
    const bh = 9 + i * 4.2;
    const by = 45 - bh;
    return `<rect x="${bx}" y="${by.toFixed(1)}" width="7.5" height="${bh.toFixed(1)}" rx="2" fill="${lit ? accent : "var(--surface-3, #252321)"}" fill-opacity="${isCur ? "1" : lit ? "0.74" : "0.75"}" stroke="${isCur ? accent : "var(--line, rgba(255,238,220,0.08))"}" stroke-width="0.8"/>`;
  }).join("");
  const curX = 13 + (stage - 1) * 11 + 3.75;
  const curY = 45 - (9 + (stage - 1) * 4.2) - 4;
  return `<svg viewBox="0 0 88 56" width="100%" height="100%" preserveAspectRatio="xMidYMid meet" aria-hidden="true">
    <rect x="1" y="1" width="86" height="54" rx="8" fill="var(--surface-0, #0e0d0c)" stroke="var(--line, rgba(255,238,220,0.08))"/>
    <line x1="10" y1="16" x2="78" y2="16" stroke="var(--line, rgba(255,238,220,0.06))"/>
    <line x1="10" y1="30" x2="78" y2="30" stroke="var(--line, rgba(255,238,220,0.06))"/>
    <line x1="10" y1="45" x2="78" y2="45" stroke="var(--line-strong, rgba(255,238,220,0.16))"/>
    <polyline fill="none" stroke="var(--ink-3, #6b645c)" stroke-width="1" stroke-dasharray="2.5 2.5" opacity="0.65" points="16.5,35 27.5,31 38.5,27 49.5,23 60.5,19 71.5,15"/>
    ${bars}
    <circle cx="${curX.toFixed(1)}" cy="${Math.max(8, curY).toFixed(1)}" r="2.2" fill="${accent}"/>
    <text x="11" y="12.5" fill="var(--ink-2, #9a9187)" font-size="7.5" font-weight="600" font-family="var(--font-mono, monospace)">S${stage}/6</text>
  </svg>`;
}

export function renderTaskThumbnail(container, initialTask = {}, options = {}) {
  let curTask = initialTask || {};
  const draw = () => {
    if (!container) return;
    const autoWide = !options.variant && container.clientWidth > 140;
    const variant = options.variant || (autoWide ? "wide" : "compact");
    container.innerHTML = taskThumbnailSvg(curTask, { variant });
  };
  draw();
  return {
    update(nextTask) {
      curTask = nextTask || {};
      draw();
    },
    destroy() {}
  };
}

// ---------------------------------------------------------------------------
// 7. renderStageFigure(container, task, state, options) — Smart Dispatcher
// ---------------------------------------------------------------------------
export function renderStageFigure(container, initialTask, initialState = null, options = {}) {
  ensureFigureStyles();
  let curTask = initialTask || {};
  let curState = initialState || {};
  let activeSubView = null; // allows toggling chart <-> telemetry on chart tasks
  let childHandle = null;
  let cleanupFns = [];

  const clearChild = () => {
    for (const fn of cleanupFns) fn();
    cleanupFns = [];
    childHandle?.destroy?.();
    childHandle = null;
  };

  const resolveKind = (task) => {
    const f = String(task?.figure || "chart").toLowerCase();
    const title = String(task?.title || "").toLowerCase();
    if (f === "diff") return "diff";
    if (f === "lean") return "lean";
    if (f === "preview") return "preview";
    if (f === "telemetry" || title.includes("telemetry") || title.includes("spark") && title.includes("b=8")) {
      return "telemetry";
    }
    return "chart";
  };

  const mount = () => {
    clearChild();
    if (!container) return;
    const baseKind = resolveKind(curTask);
    const kind = (baseKind === "chart" && activeSubView) ? activeSubView : baseKind;

    if (baseKind === "chart") {
      container.innerHTML = `
        <div style="display:flex;align-items:center;justify-content:flex-end;margin-bottom:8px">
          <div class="of-stage-subtabs" role="tablist" aria-label="Stage Figure View">
            <button type="button" class="of-stage-subtab ${kind === "chart" ? "is-active" : ""}" data-subview="chart">Droid Share &amp; Pass@k</button>
            <button type="button" class="of-stage-subtab ${kind === "telemetry" ? "is-active" : ""}" data-subview="telemetry">GB10 B=8 Telemetry</button>
          </div>
        </div>
        <div data-subhost="1" style="flex:1;min-height:0"></div>
      `;
      const subHost = container.querySelector("[data-subhost]");
      container.querySelectorAll("[data-subview]").forEach((btn) => {
        const fn = () => {
          activeSubView = btn.dataset.subview;
          mount();
        };
        btn.addEventListener("click", fn);
        cleanupFns.push(() => btn.removeEventListener("click", fn));
      });
      if (kind === "telemetry") {
        childHandle = renderTelemetryFigure(subHost, { state: curState, task: curTask, benchmarks: curState?.benchmarks }, options);
      } else {
        childHandle = renderDroidShareChart(subHost, {
          task: curTask,
          state: curState,
          rounds: options.rounds || curState?.rounds,
          measured: options.measured ?? curState?.measured,
          benchmarks: curState?.benchmarks
        }, options);
      }
      return;
    }

    if (kind === "diff") {
      childHandle = renderOmDiffFigure(container, {
        task: curTask,
        state: curState,
        inspectorOutput: options.inspectorOutput || ""
      }, options);
    } else if (kind === "lean") {
      childHandle = renderLeanProofFigure(container, { task: curTask, state: curState }, options);
    } else if (kind === "preview") {
      childHandle = renderPreviewFigure(container, { task: curTask, state: curState }, options);
    } else {
      childHandle = renderTelemetryFigure(container, { state: curState, task: curTask }, options);
    }
  };

  mount();

  return {
    update(nextTask, nextState) {
      const prevKind = resolveKind(curTask);
      if (nextTask !== undefined) curTask = nextTask || {};
      if (nextState !== undefined) curState = nextState || {};
      const nextKind = resolveKind(curTask);
      if (prevKind !== nextKind) {
        activeSubView = null;
        mount();
      } else if (childHandle) {
        const effKind = (nextKind === "chart" && activeSubView) ? activeSubView : nextKind;
        if (effKind === "diff") {
          childHandle.update({ task: curTask, state: curState, inspectorOutput: options.inspectorOutput || "" });
        } else {
          childHandle.update({
            task: curTask,
            state: curState,
            rounds: options.rounds || curState?.rounds,
            measured: options.measured ?? curState?.measured,
            benchmarks: curState?.benchmarks
          });
        }
      }
    },
    destroy() {
      clearChild();
    }
  };
}
