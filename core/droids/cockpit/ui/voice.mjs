// cockpit/ui/voice.mjs
// On-device voice only: WebAudio mic PCM -> 16 kHz mono WAV -> POST /api/v1/voice/stt (pure-OM stt-macos),
// replies via POST /api/v1/voice/tts (pure-OM tts-macos). No browser cloud speech engines, no remote audio.
// Live Voice = hands-free turns using a local energy VAD (speech start -> 850 ms of silence -> send).
// Owned by ui-craft.

function encodeWav16kMono(samples, inRate) {
  const outRate = 16000;
  const ratio = inRate / outRate;
  const n = Math.max(1, Math.floor(samples.length / ratio));
  const pcm = new Int16Array(n);
  for (let i = 0; i < n; i++) {
    // box-filter decimation (cheap anti-alias) instead of nearest-sample picking
    const a = Math.floor(i * ratio);
    const b = Math.min(samples.length, Math.floor((i + 1) * ratio));
    let acc = 0;
    for (let j = a; j < b; j++) acc += samples[j];
    const s = Math.max(-1, Math.min(1, acc / Math.max(1, b - a)));
    pcm[i] = s < 0 ? s * 0x8000 : s * 0x7fff;
  }
  const buf = new ArrayBuffer(44 + pcm.length * 2);
  const v = new DataView(buf);
  const w = (o, s) => { for (let i = 0; i < s.length; i++) v.setUint8(o + i, s.charCodeAt(i)); };
  w(0, "RIFF"); v.setUint32(4, 36 + pcm.length * 2, true); w(8, "WAVE"); w(12, "fmt ");
  v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, 1, true);
  v.setUint32(24, outRate, true); v.setUint32(28, outRate * 2, true); v.setUint16(32, 2, true); v.setUint16(34, 16, true);
  w(36, "data"); v.setUint32(40, pcm.length * 2, true);
  new Int16Array(buf, 44).set(pcm);
  return new Blob([buf], { type: "audio/wav" });
}

const VAD_ON = 0.022;      // RMS to open a turn
const VAD_OFF = 0.012;     // RMS considered silence
const VAD_HANG_MS = 850;   // silence before closing a turn
const MIN_TURN_MS = 350;

export class LocalVoiceController {
  constructor({ onCaption, onTranscript, onStatusChange, onLevel }) {
    Object.assign(this, { onCaption, onTranscript, onStatusChange, onLevel });
    this.muted = false;
    this.liveMode = false;
    this.recording = false;   // hold-to-talk capture
    this.hearing = false;     // live-mode VAD has an open turn
    this.busy = false;        // STT request in flight
    this.voiceId = "";
    this.ctx = null; this.stream = null; this.src = null; this.proc = null;
    this.chunks = []; this.rate = 48000;
    this._silenceAt = 0; this._turnStart = 0;
  }

  _emit() {
    this.onStatusChange?.({ recording: this.recording, liveMode: this.liveMode, muted: this.muted, hearing: this.hearing, busy: this.busy });
  }

  setMuted(m) { this.muted = !!m; this._emit(); }
  setVoice(id) { this.voiceId = id || ""; }

  async listVoices() {
    try {
      const r = await fetch("/api/v1/voice/voices");
      if (!r.ok) return { voices: [], selected: "" };
      const d = await r.json();
      return { voices: Array.isArray(d.voices) ? d.voices : [], selected: d.selected || "" };
    } catch (_) {
      return { voices: [], selected: "" };
    }
  }

  async _openMic() {
    if (this.ctx) return true;
    if (!navigator.mediaDevices?.getUserMedia) {
      this.onCaption?.("Microphone isn't available here", "Type in the dock instead, or open Omega Studio on 127.0.0.1.");
      return false;
    }
    try {
      this.stream = await navigator.mediaDevices.getUserMedia({ audio: { channelCount: 1, echoCancellation: true, noiseSuppression: true, autoGainControl: true } });
    } catch (err) {
      this.onCaption?.("Microphone permission needed", `${err.message || "Denied"}. You can still type or use the presets.`);
      return false;
    }
    this.ctx = new AudioContext();
    this.rate = this.ctx.sampleRate || 48000;
    this.src = this.ctx.createMediaStreamSource(this.stream);
    const mute = this.ctx.createGain();
    mute.gain.value = 0; // keep the graph pulling without echoing the mic to speakers
    try {
      // AudioWorklet from an in-memory module: frames arrive off the main thread, no network fetch.
      const code = `registerProcessor("omega-tap", class extends AudioWorkletProcessor {
        constructor() { super(); this.buf = new Float32Array(2048); this.n = 0; }
        process(inputs) {
          const ch = inputs[0] && inputs[0][0];
          if (ch) for (let i = 0; i < ch.length; i++) {
            this.buf[this.n++] = ch[i];
            if (this.n === this.buf.length) { this.port.postMessage(this.buf.slice(0)); this.n = 0; }
          }
          return true;
        }
      });`;
      const url = URL.createObjectURL(new Blob([code], { type: "text/javascript" }));
      await this.ctx.audioWorklet.addModule(url);
      URL.revokeObjectURL(url);
      this.proc = new AudioWorkletNode(this.ctx, "omega-tap", { numberOfInputs: 1, numberOfOutputs: 1, channelCount: 1 });
      this.proc.port.onmessage = (ev) => this._onAudio(ev.data);
    } catch (_) {
      this.proc = this.ctx.createScriptProcessor(2048, 1, 1); // older engines
      this.proc.onaudioprocess = (ev) => this._onAudio(ev.inputBuffer.getChannelData(0));
    }
    this.src.connect(this.proc);
    this.proc.connect(mute);
    mute.connect(this.ctx.destination);
    return true;
  }

  async _closeMic() {
    try {
      this.proc?.port && (this.proc.port.onmessage = null);
      this.proc?.disconnect(); this.src?.disconnect();
      this.stream?.getTracks().forEach((t) => t.stop());
      await this.ctx?.close();
    } catch (_) {}
    this.ctx = this.stream = this.src = this.proc = null;
    this.onLevel?.(0);
  }

  _onAudio(ch) {
    let sum = 0;
    for (let i = 0; i < ch.length; i++) sum += ch[i] * ch[i];
    const rms = Math.sqrt(sum / ch.length);
    this.onLevel?.(Math.min(1, rms * 9));

    if (this.recording) { this.chunks.push(new Float32Array(ch)); return; }
    if (!this.liveMode || this.busy || this.speaking) return; // never transcribe our own TTS

    const now = performance.now();
    if (!this.hearing) {
      if (rms > VAD_ON) {
        this.hearing = true; this._turnStart = now; this._silenceAt = 0;
        this.chunks = [new Float32Array(ch)];
        this._emit();
        this.onCaption?.("Listening…", "Live Voice: pause when you're done and I'll send it.");
      }
      return;
    }
    this.chunks.push(new Float32Array(ch));
    if (rms < VAD_OFF) {
      if (!this._silenceAt) this._silenceAt = now;
      if (now - this._silenceAt > VAD_HANG_MS) {
        this.hearing = false; this._emit();
        if (now - this._turnStart > MIN_TURN_MS + VAD_HANG_MS) this._send();
        else this.chunks = [];
      }
    } else {
      this._silenceAt = 0;
    }
  }

  async toggleLiveMode() {
    if (this.liveMode) {
      this.liveMode = false; this.hearing = false;
      if (!this.recording) await this._closeMic();
      this._emit();
      this.onCaption?.("Live Voice off", "Hold to Talk still works anytime.");
      return false;
    }
    if (!(await this._openMic())) return false;
    this.liveMode = true;
    this._emit();
    this.onCaption?.("Live Voice on: just talk", this.muted ? "Replies stay silent while muted." : "Replies are spoken on this Mac with tts-macos.");
    return true;
  }

  async startHoldToTalk() {
    if (this.recording) return;
    if (!(await this._openMic())) return;
    this.chunks = [];
    this.hearing = false;
    this.recording = true;
    this._emit();
    this.onCaption?.("Listening…", "Release to send. Audio stays on this Mac.");
  }

  async stopHoldToTalk() {
    if (!this.recording) return;
    this.recording = false;
    this._emit();
    if (!this.liveMode) await this._closeMic();
    await this._send();
  }

  async _send() {
    const chunks = this.chunks;
    this.chunks = [];
    const total = chunks.reduce((n, c) => n + c.length, 0);
    if (total < this.rate * 0.25) {
      this.onCaption?.("Too short to hear", "Hold a little longer while you speak.");
      return;
    }
    const merged = new Float32Array(total);
    let off = 0;
    for (const c of chunks) { merged.set(c, off); off += c.length; }
    const wav = encodeWav16kMono(merged, this.rate);
    this.busy = true; this._emit();
    this.onCaption?.("Transcribing on this Mac…", `${(total / this.rate).toFixed(1)} s → stt-macos`);
    try {
      const r = await fetch("/api/v1/voice/stt", { method: "POST", headers: { "Content-Type": "audio/wav" }, body: wav });
      const d = await r.json();
      const text = String(d.transcript || "").trim();
      if (d.ok && text) await this.onTranscript?.(text);
      else if (d.rc === 4) this.onCaption?.("macOS needs Speech Recognition permission (rc=4)", "System Settings → Privacy & Security → Speech Recognition. Typing works meanwhile.");
      else this.onCaption?.(`Didn't catch that (stt rc=${d.rc ?? "?"})`, "Nothing is sent to the cloud as a fallback.");
    } catch (err) {
      this.onCaption?.("Local voice bridge unreachable", err.message || "Is omega-studio-hub running?");
    } finally {
      this.busy = false; this._emit();
    }
  }

  async speakLocal(text, { onStart, onEnd } = {}) {
    if (this.muted || !text) return;
    onStart?.();
    this.speaking = true;
    try {
      const body = { text: String(text).slice(0, 320) };
      if (this.voiceId) body.voice = this.voiceId;
      await fetch("/api/v1/voice/tts", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
    } catch (_) {
      // tts-macos absent (e.g. Linux hub): stay silent
    } finally {
      this.speaking = false;
      onEnd?.();
    }
  }
}
