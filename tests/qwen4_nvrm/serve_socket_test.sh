#!/bin/sh
# SPDX-License-Identifier: MIT
# Socket lifecycle, half-close preservation, short-request interleaving,
# 1k/4k/16k/40k prompt speed, and 20-prompt token-parity test suite for qwen4-35b-nvrm.
set -eu

BIN="${1:-${TMPDIR:-/tmp}/qserve/mock_qwen4_serve}"
PORT="${2:-18291}"
MODE="${3:-all}"
REF_FILE="${4:-${TMPDIR:-/tmp}/qserve/ref20.json}"

[ -x "$BIN" ] || { echo "FAIL: server binary missing at $BIN"; exit 2; }

exec python3 - "$BIN" "$PORT" "$MODE" "$REF_FILE" <<'PY'
import json
import os
import signal
import socket
import subprocess
import sys
import threading
import time

BIN, PORT_S, MODE, REF_FILE = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
PORT = int(PORT_S)

def start_server(chunk_us=4000, step_us=3000, quad_ns=0, max_pieces=0):
    args = [BIN, str(PORT), str(chunk_us), str(step_us), str(quad_ns)]
    if max_pieces > 0:
        args.append(str(max_pieces))
    proc = subprocess.Popen(
        args,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    deadline = time.monotonic() + 5.0
    while time.monotonic() < deadline:
        try:
            s = socket.create_connection(("127.0.0.1", PORT), timeout=0.5)
            s.sendall(b"GET /health HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: close\r\n\r\n")
            data = b""
            while True:
                c = s.recv(4096)
                if not c:
                    break
                data += c
            s.close()
            if b'"status":"ok"' in data:
                return proc
        except OSError:
            time.sleep(0.05)
    proc.kill()
    out, err = proc.communicate(timeout=2)
    raise RuntimeError(f"server failed to start: stdout={out!r} stderr={err!r}")

def stop_server(proc):
    if proc.poll() is None:
        proc.terminate()
        try:
            proc.wait(timeout=2)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait(timeout=2)

def make_prompt_text(approx_toks, tag="P"):
    # Mock tokenizer packs 4 bytes per token. Keep deterministic unique content per tag.
    unit = f"{tag}0123456789abcdef"
    need_bytes = max(16, approx_toks * 4)
    reps = (need_bytes + len(unit) - 1) // len(unit)
    return (unit * reps)[:need_bytes]

def build_http_post(messages, max_tokens=8, stream=False):
    body = json.dumps({
        "model": "qwen4_moe_text_mock",
        "messages": messages,
        "max_tokens": max_tokens,
        "stream": stream,
    }).encode("utf-8")
    hdr = (
        f"POST /v1/chat/completions HTTP/1.1\r\n"
        f"Host: 127.0.0.1:{PORT}\r\n"
        f"Content-Type: application/json\r\n"
        f"Content-Length: {len(body)}\r\n"
        f"Connection: close\r\n\r\n"
    ).encode("utf-8")
    return hdr + body

def parse_http_response(raw):
    idx = raw.find(b"\r\n\r\n")
    if idx < 0:
        raise ValueError(f"malformed HTTP response (no header end): {raw[:200]!r}")
    hdr_bytes = raw[:idx].decode("utf-8", errors="replace")
    body_bytes = raw[idx + 4:]
    lines = hdr_bytes.split("\r\n")
    status_line = lines[0]
    parts = status_line.split(" ", 2)
    status = int(parts[1]) if len(parts) >= 2 else 0
    headers = {}
    for ln in lines[1:]:
        if ":" in ln:
            k, v = ln.split(":", 1)
            headers[k.strip().lower()] = v.strip()
    return status, headers, body_bytes

def parse_sse_text(body_bytes):
    text = []
    done = False
    for line in body_bytes.decode("utf-8", errors="replace").splitlines():
        if not line or line.startswith(":"):
            continue
        if line.startswith("data: "):
            payload = line[6:].strip()
            if payload == "[DONE]":
                done = True
                continue
            obj = json.loads(payload)
            delta = obj["choices"][0].get("delta", {})
            if "content" in delta and delta["content"]:
                text.append(delta["content"])
    return "".join(text), done

def http_call(messages, max_tokens=8, stream=False, half_close=False, timeout=10.0):
    t0 = time.monotonic()
    s = socket.create_connection(("127.0.0.1", PORT), timeout=timeout)
    s.settimeout(timeout)
    s.sendall(build_http_post(messages, max_tokens=max_tokens, stream=stream))
    if half_close:
        s.shutdown(socket.SHUT_WR)
    chunks = []
    while True:
        c = s.recv(65536)
        if not c:
            break
        chunks.append(c)
    s.close()
    dt = time.monotonic() - t0
    raw = b"".join(chunks)
    status, headers, body = parse_http_response(raw)
    if status != 200:
        return status, headers, body.decode("utf-8", errors="replace"), dt
    if stream:
        txt, done = parse_sse_text(body)
        return status, headers, {"content": txt, "done": done}, dt
    if "content-length" in headers:
        cl = int(headers["content-length"])
        if len(body) != cl:
            raise ValueError(f"Content-Length mismatch: hdr={cl} actual={len(body)}")
    return status, headers, json.loads(body.decode("utf-8")), dt

def count_close_wait(pid):
    out = subprocess.check_output(["ss", "-tnp"], text=True, stderr=subprocess.DEVNULL)
    cnt = 0
    for ln in out.splitlines():
        if "CLOSE-WAIT" in ln and f":{PORT}" in ln and f"pid={pid}," in ln:
            cnt += 1
    return cnt

def get_health(timeout=2.0):
    t0 = time.monotonic()
    s = socket.create_connection(("127.0.0.1", PORT), timeout=timeout)
    s.settimeout(timeout)
    s.sendall(b"GET /health HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: close\r\n\r\n")
    raw = b""
    while True:
        c = s.recv(4096)
        if not c:
            break
        raw += c
    s.close()
    dt = time.monotonic() - t0
    st, _, body = parse_http_response(raw)
    return st, json.loads(body.decode("utf-8")), dt

failures = []

def record(name, ok, detail):
    tag = "PASS" if ok else "FAIL"
    print(f"[{tag}] {name}: {detail}", flush=True)
    if not ok:
        failures.append((name, detail))

def run_socket_suite():
    # Each case uses its own fresh server so baseline failures are measured cleanly without cross-test contamination.
    short_msg = [{"role": "user", "content": make_prompt_text(32, "SHORT")}]
    hc_msg = [{"role": "user", "content": make_prompt_text(400, "HALFCL")}]

    # Reference outputs on a clean idle server
    proc0 = start_server(chunk_us=4000, step_us=4000, quad_ns=0)
    try:
        st_ref, _, j_ref, _ = http_call(short_msg, max_tokens=8, stream=False)
        assert st_ref == 200, f"ref failed: {st_ref}"
        ref_sha = j_ref["token_sha256"]
        st_hc_ref, _, j_hc_ref, _ = http_call(hc_msg, max_tokens=32, stream=False)
        assert st_hc_ref == 200
        hc_ref_sha = j_hc_ref["token_sha256"]
        hc_ref_txt = j_hc_ref["choices"][0]["message"]["content"]
    finally:
        stop_server(proc0)

    # --- TEST 1: Client closes while QUEUED (burst of 9 closed clients + 1 normal behind them) ---
    proc = start_server(chunk_us=4000, step_us=4000, quad_ns=0)
    try:
        blocker_msg = [{"role": "user", "content": make_prompt_text(600, "BLK")}]
        blk_res = {}
        def run_blk():
            try:
                blk_res["r"] = http_call(blocker_msg, max_tokens=16, stream=False, timeout=10.0)
            except Exception as e:
                blk_res["err"] = repr(e)
        t_blk = threading.Thread(target=run_blk)
        t_blk.start()
        time.sleep(0.05)  # blocker is now occupying the server

        heavy_q = build_http_post([{"role": "user", "content": make_prompt_text(2400, "QDEAD")}], max_tokens=200, stream=False)
        for _ in range(9):
            cs = socket.create_connection(("127.0.0.1", PORT), timeout=2.0)
            cs.sendall(heavy_q)
            cs.close()
        time.sleep(0.03)

        t0 = time.monotonic()
        try:
            st1, _, j1, dt1 = http_call(short_msg, max_tokens=8, stream=False, timeout=3.0)
        except Exception as e:
            st1, j1, dt1 = 0, str(e), time.monotonic() - t0
        t_blk.join(timeout=5.0)
        time.sleep(0.1)
        cw1 = count_close_wait(proc.pid)
        ok1 = (
            st1 == 200
            and isinstance(j1, dict)
            and j1.get("token_sha256") == ref_sha
            and dt1 < 1.5
            and cw1 == 0
        )
        record("T1_close_while_queued", ok1, f"status={st1} dt={dt1:.3f}s cw={cw1} sha_ok={isinstance(j1,dict) and j1.get('token_sha256')==ref_sha}")
    finally:
        stop_server(proc)

    # --- TEST 2: Client closes while PROMPT IS READ (prefill) - non-streaming AND streaming ---
    for is_stream in (False, True):
        proc = start_server(chunk_us=4000, step_us=4000, quad_ns=0)
        try:
            tag = "T2_close_during_prefill_sse" if is_stream else "T2_close_during_prefill_json"
            long_p = build_http_post([{"role": "user", "content": make_prompt_text(3200, f"PDEAD{int(is_stream)}")}], max_tokens=200, stream=is_stream)
            s_ab = socket.create_connection(("127.0.0.1", PORT), timeout=2.0)
            s_ab.sendall(long_p)
            time.sleep(0.08)
            s_ab.close()
            time.sleep(0.12)
            # First prove the dead prefill aborted on its own (no short-request preemption needed!)
            h2_st, h2_j, h2_dt = get_health(timeout=2.5)
            act2 = h2_j.get("active_streams", -1) if isinstance(h2_j, dict) else -1
            cw2_pre = count_close_wait(proc.pid)
            t0 = time.monotonic()
            try:
                st2, _, j2, dt2 = http_call(short_msg, max_tokens=8, stream=False, timeout=3.5)
            except Exception as e:
                st2, j2, dt2 = 0, str(e), time.monotonic() - t0
            time.sleep(0.08)
            cw2 = count_close_wait(proc.pid)
            ok2 = (
                h2_st == 200 and act2 == 0 and cw2_pre == 0
                and st2 == 200
                and isinstance(j2, dict)
                and j2.get("token_sha256") == ref_sha
                and dt2 < 0.50
                and cw2 == 0
            )
            record(tag, ok2, f"health_act={act2} cw_pre={cw2_pre} status={st2} next_dt={dt2:.3f}s cw={cw2}")
        finally:
            stop_server(proc)

    # --- TEST 3: Client closes while TOKENS ARE GENERATED (non-streaming AND streaming) ---
    for is_stream in (False, True):
        proc = start_server(chunk_us=4000, step_us=4000, quad_ns=0)
        try:
            tag = "T3_close_during_decode_sse" if is_stream else "T3_close_during_decode_json"
            dec_p = build_http_post([{"role": "user", "content": make_prompt_text(32, f"DDEAD{int(is_stream)}")}], max_tokens=400, stream=is_stream)
            s_ab = socket.create_connection(("127.0.0.1", PORT), timeout=2.0)
            s_ab.sendall(dec_p)
            time.sleep(0.10)
            s_ab.close()
            t0 = time.monotonic()
            try:
                st3, _, j3, dt3 = http_call(short_msg, max_tokens=8, stream=False, timeout=3.5)
            except Exception as e:
                st3, j3, dt3 = 0, str(e), time.monotonic() - t0
            time.sleep(0.08)
            cw3 = count_close_wait(proc.pid)
            ok3 = (
                st3 == 200
                and isinstance(j3, dict)
                and j3.get("token_sha256") == ref_sha
                and dt3 < 0.50
                and cw3 == 0
            )
            record(tag, ok3, f"status={st3} next_dt={dt3:.3f}s cw={cw3}")
        finally:
            stop_server(proc)

    # --- TEST 4 & 4b: HALF-CLOSED clients (shutdown(SHUT_WR)) MUST NOT BE DROPPED ---
    proc = start_server(chunk_us=4000, step_us=4000, quad_ns=0)
    try:
        try:
            st4j, hdr4j, j4j, dt4j = http_call(hc_msg, max_tokens=32, stream=False, half_close=True, timeout=5.0)
            ok4j = (st4j == 200 and isinstance(j4j, dict) and j4j.get("token_sha256") == hc_ref_sha and j4j["choices"][0]["message"]["content"] == hc_ref_txt)
        except Exception as e:
            st4j, j4j, dt4j, ok4j = 0, repr(e), 0.0, False
        record("T4_half_closed_json_kept", ok4j, f"status={st4j} dt={dt4j:.3f}s exact={ok4j}")

        try:
            st4s, hdr4s, j4s, dt4s = http_call(hc_msg, max_tokens=32, stream=True, half_close=True, timeout=5.0)
            ok4s = (st4s == 200 and isinstance(j4s, dict) and j4s.get("done") is True and j4s.get("content") == hc_ref_txt)
        except Exception as e:
            st4s, j4s, dt4s, ok4s = 0, repr(e), 0.0, False
        record("T4_half_closed_sse_kept", ok4s, f"status={st4s} dt={dt4s:.3f}s exact={ok4s}")

        hc_drop_p = build_http_post([{"role": "user", "content": make_prompt_text(32, "HCDROP")}], max_tokens=400, stream=False)
        s_hcd = socket.create_connection(("127.0.0.1", PORT), timeout=2.0)
        s_hcd.sendall(hc_drop_p)
        s_hcd.shutdown(socket.SHUT_WR)
        s_hcd.settimeout(0.5)
        try:
            _ = s_hcd.recv(64)
        except socket.timeout:
            pass
        time.sleep(0.06)
        s_hcd.close()
        t0 = time.monotonic()
        try:
            st4b, _, j4b, dt4b = http_call(short_msg, max_tokens=8, stream=False, timeout=3.5)
        except Exception as e:
            st4b, j4b, dt4b = 0, str(e), time.monotonic() - t0
        cw4b = count_close_wait(proc.pid)
        ok4b = (st4b == 200 and isinstance(j4b, dict) and j4b.get("token_sha256") == ref_sha and dt4b < 0.55 and cw4b == 0)
        record("T4b_half_closed_then_abandoned", ok4b, f"status={st4b} next_dt={dt4b:.3f}s cw={cw4b}")
    finally:
        stop_server(proc)

    # --- TEST 5: Mixed storm (3 abandoned + 1 half-closed + 2 normal simultaneously) ---
    proc = start_server(chunk_us=4000, step_us=4000, quad_ns=0)
    try:
        storm_res = {}
        def storm_worker(k, msgs, max_tok, half_close=False):
            try:
                storm_res[k] = http_call(msgs, max_tokens=max_tok, stream=False, half_close=half_close, timeout=6.0)
            except Exception as e:
                storm_res[k] = (0, {}, repr(e), 0.0)
        for i in range(3):
            cs = socket.create_connection(("127.0.0.1", PORT), timeout=2.0)
            cs.sendall(build_http_post([{"role": "user", "content": make_prompt_text(2400, f"STORM{i}")}], max_tokens=300, stream=False))
            time.sleep(0.02)
            cs.close()
        threads = [
            threading.Thread(target=storm_worker, args=("hc", hc_msg, 32, True)),
            threading.Thread(target=storm_worker, args=("n1", short_msg, 8, False)),
            threading.Thread(target=storm_worker, args=("n2", short_msg, 8, False)),
        ]
        for th in threads:
            th.start()
        for th in threads:
            th.join(timeout=6.0)
        time.sleep(0.1)
        cw5 = count_close_wait(proc.pid)
        ok5 = (
            len(storm_res) == 3
            and storm_res["n1"][0] == 200 and isinstance(storm_res["n1"][2], dict) and storm_res["n1"][2].get("token_sha256") == ref_sha
            and storm_res["n2"][0] == 200 and isinstance(storm_res["n2"][2], dict) and storm_res["n2"][2].get("token_sha256") == ref_sha
            and storm_res["hc"][0] == 200 and isinstance(storm_res["hc"][2], dict) and storm_res["hc"][2].get("token_sha256") == hc_ref_sha
            and cw5 == 0
        )
        record("T5_mixed_storm_normal_and_halfclosed", ok5, f"n1={storm_res.get('n1',(0,))[0]} n2={storm_res.get('n2',(0,))[0]} hc={storm_res.get('hc',(0,))[0]} cw={cw5}")
    finally:
        stop_server(proc)

    # --- TEST 6: Short request interleaving between chunks of a long prompt (zero output change!) ---
    proc = start_server(chunk_us=4000, step_us=4000, quad_ns=0)
    try:
        long_msg2 = [{"role": "user", "content": make_prompt_text(4000, "LONGINT2")}]
        st_lref2, _, j_lref2, _ = http_call(long_msg2, max_tokens=8, stream=False, timeout=10.0)
        assert st_lref2 == 200
        long_ref2_sha = j_lref2["token_sha256"]
        long_ref2_txt = j_lref2["choices"][0]["message"]["content"]
        http_call([{"role": "user", "content": make_prompt_text(24, "FLUSH")}], max_tokens=4, stream=False, timeout=5.0)

        long_out = {}
        def run_long():
            try:
                r = http_call(long_msg2, max_tokens=8, stream=False, timeout=10.0)
                long_out["r"] = r
                long_out["done_t"] = time.monotonic()
            except Exception as e:
                long_out["err"] = repr(e)
        t_long = threading.Thread(target=run_long)
        t_long.start()
        time.sleep(0.10)

        st_s, _, j_s, dt_s = http_call(short_msg, max_tokens=8, stream=False, timeout=5.0)
        short_done_t = time.monotonic()
        h_st, h_j, h_dt = get_health(timeout=2.0)
        t_long.join(timeout=10.0)
        st_l, _, j_l, dt_l = long_out.get("r", (0, {}, long_out.get("err"), 0.0))
        long_done_t = long_out.get("done_t", 0.0)
        lead = long_done_t - short_done_t
        ok6 = (
            h_st == 200 and h_dt < 0.35
            and st_s == 200 and isinstance(j_s, dict) and j_s.get("token_sha256") == ref_sha
            and dt_s < 0.70 and lead > 0.50
            and st_l == 200 and isinstance(j_l, dict) and j_l.get("token_sha256") == long_ref2_sha
            and j_l["choices"][0]["message"]["content"] == long_ref2_txt
        )
        record(
            "T6_short_interleave_during_long_prefill",
            ok6,
            f"health_dt={h_dt:.3f}s short_dt={dt_s:.3f}s long_dt={dt_l:.3f}s lead={lead:.3f}s short_exact={isinstance(j_s,dict) and j_s.get('token_sha256')==ref_sha} long_exact={isinstance(j_l,dict) and j_l.get('token_sha256')==long_ref2_sha}"
        )
    finally:
        stop_server(proc)

def run_bench_and_parity():
    # Fast timing with realistic quadratic FA cost per chunk:
    # chunk_us=200 (0.2ms base) + quad_ns=50 (0.05us * pos -> at 40k = 2.0ms/chunk -> ~5.5s for 40k)
    proc = start_server(chunk_us=200, step_us=200, quad_ns=50)
    try:
        print("=== PROMPT READING SPEED (1k, 4k, 16k, 40k) ===", flush=True)
        for ntok in (1000, 4000, 16000, 40000):
            # Flush prefix cache before each cold measurement
            http_call([{"role": "user", "content": make_prompt_text(20, f"FL{ntok}")}], max_tokens=2, stream=False, timeout=5.0)
            msg = [{"role": "user", "content": make_prompt_text(ntok, f"B{ntok}")}]
            st, _, j, dt = http_call(msg, max_tokens=4, stream=False, timeout=30.0)
            pms = j["timings"]["prefill_ms"]
            pt = j["usage"]["prompt_tokens"]
            cached = j["usage"].get("prompt_tokens_details", {}).get("cached_tokens", 0)
            tps = pt / max(dt, 1e-6)
            # Immediate retry of exact same prompt (tests prefix cache reuse at 1k, 4k, 16k, 40k!)
            st2, _, j2, dt2 = http_call(msg, max_tokens=4, stream=False, timeout=30.0)
            pms2 = j2["timings"]["prefill_ms"]
            cached2 = j2["usage"].get("prompt_tokens_details", {}).get("cached_tokens", 0)
            tps2 = pt / max(dt2, 1e-6)
            exact_retry = (j["token_sha256"] == j2["token_sha256"])
            print(
                f"BENCH ntok={pt} cold_ms={pms} cold_wall={dt*1000:.1f}ms ({tps:.0f} tok/s) "
                f"retry_ms={pms2} retry_wall={dt2*1000:.1f}ms cached={cached2} ({tps2:.0f} tok/s) exact={exact_retry}",
                flush=True,
            )

        # Retry-after-abort test at 40k tokens: abort halfway (~50%) then retry!
        http_call([{"role": "user", "content": make_prompt_text(20, "FLAB40K")}], max_tokens=2, stream=False, timeout=5.0)
        msg40 = [{"role": "user", "content": make_prompt_text(40000, "AB40K")}]
        # First measure cold baseline for msg40? No, do abort first on fresh prompt!
        s_ab = socket.create_connection(("127.0.0.1", PORT), timeout=2.0)
        s_ab.sendall(build_http_post(msg40, max_tokens=4, stream=False))
        time.sleep(0.50)  # let it prefill part of 40k
        s_ab.close()
        time.sleep(0.10)
        st_r, _, j_r, dt_r = http_call(msg40, max_tokens=4, stream=False, timeout=30.0)
        cached_r = j_r["usage"].get("prompt_tokens_details", {}).get("cached_tokens", 0)
        print(
            f"BENCH_RETRY_AFTER_ABORT_40K status={st_r} retry_prefill_ms={j_r['timings']['prefill_ms']} "
            f"retry_wall={dt_r*1000:.1f}ms cached_after_abort={cached_r}",
            flush=True,
        )
        ok_pfx40 = (cached2 >= 39000 and exact_retry)
        record("T7_prefix_cache_40k", ok_pfx40, f"40k_retry_cached={cached2} exact={exact_retry} abort_resume_cached={cached_r}")

        # --- 20-PROMPT EXACT TOKEN PARITY ---
        prompts = []
        for i in range(20):
            if i < 5:
                msgs = [{"role": "user", "content": make_prompt_text(20 + i * 17, f"P{i}")}]
            elif i < 10:
                msgs = [
                    {"role": "system", "content": make_prompt_text(120, "SYSCOMMON")},
                    {"role": "user", "content": make_prompt_text(60 + i * 31, f"P{i}")},
                ]
            elif i < 15:
                msgs = [
                    {"role": "system", "content": make_prompt_text(120, "SYSCOMMON")},
                    {"role": "user", "content": make_prompt_text(80, f"U{i}")},
                    {"role": "assistant", "content": make_prompt_text(40, f"A{i}")},
                    {"role": "user", "content": make_prompt_text(200 + i * 53, f"P{i}")},
                ]
            else:
                # Longer prompts (1k, 2k, 4k, 8k, 17k -> crosses old 16384 prefix boundary!)
                lens = [1024, 2048, 4096, 8192, 17000]
                msgs = [{"role": "user", "content": make_prompt_text(lens[i - 15], f"PLONG{i}")}]
            prompts.append((i, msgs))

        got = {}
        for i, msgs in prompts:
            half = (i % 4 == 1)
            stream = (i % 5 == 2)
            st, _, j, _ = http_call(msgs, max_tokens=16, stream=stream, half_close=half, timeout=20.0)
            assert st == 200, f"prompt {i} status={st}"
            if stream:
                got[str(i)] = {"content": j["content"], "sha": ""}
            else:
                got[str(i)] = {"content": j["choices"][0]["message"]["content"], "sha": j["token_sha256"]}

        if MODE == "record-ref":
            with open(REF_FILE, "w") as f:
                json.dump(got, f, indent=2)
            print(f"RECORDED_REF_20 -> {REF_FILE}", flush=True)
        elif os.path.exists(REF_FILE):
            with open(REF_FILE) as f:
                ref = json.load(f)
            mismatches = 0
            for k in sorted(ref.keys(), key=int):
                if ref[k]["content"] != got[k]["content"] or (ref[k]["sha"] and ref[k]["sha"] != got[k]["sha"]):
                    mismatches += 1
                    print(f"  PARITY MISMATCH prompt {k}: ref={ref[k]} got={got[k]}", flush=True)
            record("T8_parity_20_prompts", mismatches == 0, f"matched={20 - mismatches}/20")
    finally:
        stop_server(proc)

def run_kv_pressure_suite():
    # T9: Demand growth (>16k boundary) and immediate release when idle prefix is replaced
    proc = start_server(chunk_us=200, step_us=200, quad_ns=0, max_pieces=0)
    try:
        _, h0, _ = get_health()
        p0 = h0.get("kv_pieces", -1) if isinstance(h0, dict) else -1
        long_msgs = [{"role": "user", "content": make_prompt_text(17000, "KVGROW17K")}]
        st1, _, j1, _ = http_call(long_msgs, max_tokens=4, stream=False, timeout=20.0)
        _, h1, _ = get_health()
        p1 = h1.get("kv_pieces", -1) if isinstance(h1, dict) else -1
        short_msgs = [{"role": "user", "content": make_prompt_text(120, "KVSHORT")}]
        st2, _, j2, _ = http_call(short_msgs, max_tokens=4, stream=False, timeout=10.0)
        _, h2, _ = get_health()
        p2 = h2.get("kv_pieces", -1) if isinstance(h2, dict) else -1
        ok9 = (p0 == 0 and st1 == 200 and p1 == 5 and st2 == 200 and p2 == 1)
        record("T9_kv_demand_grow_and_idle_release", ok9,
               f"p_idle={p0} p_after_17k={p1} p_after_short={p2} st1={st1} st2={st2}")
    finally:
        stop_server(proc)

    # T10: Tight memory (only 5 pieces total):
    #   (a) Idle 17k saved prefix (5 pieces) is dropped FIRST when newcomer arrives
    #   (b) When 17k prompt actively holds all 5 pieces, newcomer WAITS in WAIT_MEM (never dies / never 503)
    #       and succeeds with HTTP 200 once the active 17k prompt finishes!
    proc = start_server(chunk_us=1200, step_us=1200, quad_ns=0, max_pieces=5)
    try:
        long_a = [{"role": "user", "content": make_prompt_text(17000, "MEMPRESSA")}]
        stA, _, _, _ = http_call(long_a, max_tokens=4, stream=False, timeout=30.0)
        _, hA, _ = get_health()
        pA = hA.get("kv_pieces", -1) if isinstance(hA, dict) else -1

        short_b = [{"role": "user", "content": make_prompt_text(120, "MEMPRESSB")}]
        stB, _, _, _ = http_call(short_b, max_tokens=4, stream=False, timeout=15.0)
        _, hB, _ = get_health()
        evB = hB.get("kv_evicts", 0) if isinstance(hB, dict) else 0

        # Now run a 17k prompt C (needs all 5 pieces -> 0 pieces left while running!)
        # and mid-prefill send newcomer D -> D must wait in WAIT_MEM and then get HTTP 200!
        long_c = [{"role": "user", "content": make_prompt_text(17000, "MEMPRESSC")}]
        short_d = [{"role": "user", "content": make_prompt_text(120, "MEMPRESSD")}]
        res_c = {}
        res_d = {}
        def run_c():
            res_c["r"] = http_call(long_c, max_tokens=4, stream=False, timeout=30.0)
        def run_d():
            res_d["r"] = http_call(short_d, max_tokens=4, stream=False, timeout=30.0)
        tc = threading.Thread(target=run_c)
        tc.start()
        # Wait until C has committed all 5 pieces (0 free pieces left)
        deadline = time.monotonic() + 10.0
        while time.monotonic() < deadline:
            _, hm, _ = get_health()
            if isinstance(hm, dict) and hm.get("kv_pieces", 0) >= 5:
                break
            time.sleep(0.05)
        td = threading.Thread(target=run_d)
        td.start()
        tc.join(timeout=30.0)
        td.join(timeout=30.0)
        _, hEnd, _ = get_health()
        waits_end = hEnd.get("kv_waits", 0) if isinstance(hEnd, dict) else 0
        stC = res_c.get("r", (0,))[0]
        stD = res_d.get("r", (0,))[0]
        ok10 = (stA == 200 and pA == 5 and stB == 200 and evB >= 1 and stC == 200 and stD == 200 and waits_end >= 1 and proc.poll() is None)
        record("T10_mem_pressure_evict_prefix_and_wait_mem", ok10,
               f"stA={stA} pA={pA} stB={stB} evB={evB} stC={stC} stD={stD} waits={waits_end} alive={proc.poll() is None}")
    finally:
        stop_server(proc)

    # T11: Dead client in slot 0 while slot 1 runs a 6048-token prompt on B1 (must NOT release slot 0 KV!)
    proc = start_server(chunk_us=4000, step_us=4000, quad_ns=0, max_pieces=0)
    try:
        long6k = [{"role": "user", "content": make_prompt_text(6048, "LONG6KD0")}]
        st_ref, _, j_ref, _ = http_call(long6k, max_tokens=8, stream=False, timeout=15.0)
        assert st_ref == 200
        ref6k_sha = j_ref["token_sha256"]
        http_call([{"role": "user", "content": make_prompt_text(24, "FLUSH6K")}], max_tokens=4, stream=False, timeout=5.0)

        # Send slot 0 (to be dropped mid-flight) and slot 1 (6048 tokens) at the same moment -> ecB8ChunkOneSlot(1, 0) uses B1 (KV slot 0)!
        body0 = json.dumps({"model": "qwen4-35b-a3b-nvfp4", "messages": [{"role": "user", "content": make_prompt_text(6048, "DEAD0")}], "max_tokens": 8, "temperature": 0}).encode()
        s0 = socket.create_connection(("127.0.0.1", PORT), timeout=5.0)
        s0.sendall(b"POST /v1/chat/completions HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n" % len(body0) + body0)
        res1 = {}
        def run_slot1():
            res1["r"] = http_call(long6k, max_tokens=8, stream=False, timeout=20.0)
        t1 = threading.Thread(target=run_slot1)
        t1.start()
        # Wait until slot 1 has crossed 4096 (piece 1 committed!) before closing slot 0!
        deadline = time.monotonic() + 10.0
        while time.monotonic() < deadline:
            _, hm, _ = get_health()
            if isinstance(hm, dict) and hm.get("kv_pieces", 0) >= 2:
                break
            time.sleep(0.05)
        time.sleep(0.25)
        s0.close()
        t1.join(timeout=20.0)
        st1, _, j1, _ = res1.get("r", (0, {}, {}, 0.0))
        ok11 = (st1 == 200 and isinstance(j1, dict) and j1.get("token_sha256") == ref6k_sha and proc.poll() is None)
        record("T11_dead_slot0_while_slot1_uses_b1_6048", ok11,
               f"st1={st1} sha_ok={isinstance(j1, dict) and j1.get('token_sha256') == ref6k_sha} alive={proc.poll() is None}")
    finally:
        stop_server(proc)

    # T12: Interleave 6048-token prompt when slots 1..4 are busy -> saveB=6 (prefix slot 1!)
    proc = start_server(chunk_us=4000, step_us=2000, quad_ns=0, max_pieces=0)
    try:
        long6k = [{"role": "user", "content": make_prompt_text(6048, "LONG6KS6")}]
        st_ref, _, j_ref, _ = http_call(long6k, max_tokens=8, stream=False, timeout=15.0)
        assert st_ref == 200
        ref6k_sha = j_ref["token_sha256"]
        http_call([{"role": "user", "content": make_prompt_text(24, "FLUSHS6A")}], max_tokens=4, stream=False, timeout=5.0)
        http_call([{"role": "user", "content": make_prompt_text(24, "FLUSHS6B")}], max_tokens=4, stream=False, timeout=5.0)

        res_main = {}
        def run_main():
            res_main["r"] = http_call(long6k, max_tokens=8, stream=False, timeout=30.0)
        tm = threading.Thread(target=run_main)
        tm.start()
        time.sleep(0.08)
        # Fill slots 1, 2, 3, 4 with long (>2048) requests so saveB MUST be >= 5 (slot 6!)
        extra_socks = []
        for idx in range(4):
            eb = json.dumps({"model": "qwen4-35b-a3b-nvfp4", "messages": [{"role": "user", "content": make_prompt_text(2500, f"FILL{idx}")}], "max_tokens": 2, "temperature": 0}).encode()
            es = socket.create_connection(("127.0.0.1", PORT), timeout=5.0)
            es.sendall(b"POST /v1/chat/completions HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n" % len(eb) + eb)
            extra_socks.append(es)
        # Wait until long6k crosses 4096 (kv_pieces >= 2)
        deadline = time.monotonic() + 10.0
        while time.monotonic() < deadline:
            _, hm, _ = get_health()
            if isinstance(hm, dict) and hm.get("kv_pieces", 0) >= 2:
                break
            time.sleep(0.05)
        st_s, _, j_s, _ = http_call([{"role": "user", "content": make_prompt_text(24, "SHORTS6")}], max_tokens=4, stream=False, timeout=10.0)
        tm.join(timeout=30.0)
        for es in extra_socks:
            es.close()
        st_m, _, j_m, _ = res_main.get("r", (0, {}, {}, 0.0))
        ok12 = (st_s == 200 and st_m == 200 and isinstance(j_m, dict) and j_m.get("token_sha256") == ref6k_sha and proc.poll() is None)
        record("T12_interleave_6048_save_slot6_pfx_clobber", ok12,
               f"st_s={st_s} st_m={st_m} sha_ok={isinstance(j_m, dict) and j_m.get('token_sha256') == ref6k_sha} alive={proc.poll() is None}")
    finally:
        stop_server(proc)

    # T13: New prompt read into slot 0 while slot 1 is actively decoding (must reset B8 slot 0 GDN/PLE state!)
    proc = start_server(chunk_us=4000, step_us=25000, quad_ns=0, max_pieces=0)
    try:
        msg_c = [{"role": "user", "content": make_prompt_text(32, "SLOT0C")}]
        st_rc, _, j_rc, _ = http_call(msg_c, max_tokens=8, stream=False, timeout=10.0)
        assert st_rc == 200
        ref_c_sha = j_rc["token_sha256"]

        msg_a = [{"role": "user", "content": make_prompt_text(32, "SLOT0A")}]
        msg_b = [{"role": "user", "content": make_prompt_text(24, "SLOT1B")}]
        res_a, res_b = {}, {}
        def run_a():
            res_a["r"] = http_call(msg_a, max_tokens=2, stream=False, timeout=10.0)
        def run_b():
            res_b["r"] = http_call(msg_b, max_tokens=80, stream=False, timeout=20.0)
        ta = threading.Thread(target=run_a)
        tb = threading.Thread(target=run_b)
        ta.start()
        time.sleep(0.002)
        tb.start()
        ta.join(timeout=10.0)
        # Slot 0 just finished A (dirty B8 slot 0 state) while slot 1 is still decoding B!
        st_c, _, j_c, _ = http_call(msg_c, max_tokens=8, stream=False, timeout=15.0)
        tb.join(timeout=20.0)
        st_a = res_a.get("r", (0,))[0]
        st_b = res_b.get("r", (0,))[0]
        ok13 = (st_a == 200 and st_b == 200 and st_c == 200 and isinstance(j_c, dict) and j_c.get("token_sha256") == ref_c_sha and proc.poll() is None)
        record("T13_slot0_read_while_slot1_decodes", ok13,
               f"st_a={st_a} st_b={st_b} st_c={st_c} sha_ok={isinstance(j_c, dict) and j_c.get('token_sha256') == ref_c_sha} alive={proc.poll() is None}")
    finally:
        stop_server(proc)

    # T14: Dead long client during ecPrefillTryInterleave must NOT poison prefix cache with short's B1 state
    proc = start_server(chunk_us=15000, step_us=30000, quad_ns=0, max_pieces=0)
    try:
        long_p = [{"role": "user", "content": make_prompt_text(200, "POISONLONG")}]
        st_ref, _, j_ref, _ = http_call(long_p, max_tokens=8, stream=False, timeout=15.0)
        assert st_ref == 200
        ref_p_sha = j_ref["token_sha256"]
        # Overwrite both conv prefix slots (1 & 2) with unrelated prompts so long_p is not cached
        http_call([{"role": "user", "content": make_prompt_text(100, "FLUSHPOISON1")}], max_tokens=4, stream=False, timeout=10.0)
        http_call([{"role": "user", "content": make_prompt_text(100, "FLUSHPOISON2")}], max_tokens=4, stream=False, timeout=10.0)

        eb = json.dumps({"model": "qwen4-35b-a3b-nvfp4", "messages": long_p, "max_tokens": 8, "temperature": 0}).encode()
        s_long = socket.create_connection(("127.0.0.1", PORT), timeout=5.0)
        s_long.sendall(b"POST /v1/chat/completions HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n" % len(eb) + eb)
        # Wait until long_p has prefilled >= 64 tokens (about 8 chunks * 15ms = 120ms -> wait 180ms)
        time.sleep(0.18)
        res_s = {}
        def run_short():
            res_s["r"] = http_call([{"role": "user", "content": make_prompt_text(24, "SHORTPOISON")}], max_tokens=6, stream=False, timeout=15.0)
        ts = threading.Thread(target=run_short)
        ts.start()
        # Close long client while short is actively running inside ecPrefillTryInterleave
        time.sleep(0.06)
        s_long.close()
        ts.join(timeout=15.0)
        st_s = res_s.get("r", (0,))[0]
        # Now resend long_p: must NOT hit a poisoned prefix containing SHORT's B1 state!
        st_ag, _, j_ag, _ = http_call(long_p, max_tokens=8, stream=False, timeout=15.0)
        ok14 = (st_s == 200 and st_ag == 200 and isinstance(j_ag, dict) and j_ag.get("token_sha256") == ref_p_sha and proc.poll() is None)
        record("T14_interleave_dead_long_no_poisoned_prefix", ok14,
               f"st_s={st_s} st_ag={st_ag} sha_ok={isinstance(j_ag, dict) and j_ag.get('token_sha256') == ref_p_sha} alive={proc.poll() is None}")
    finally:
        stop_server(proc)

    # T15: With >= 2 active requests, streamed tool call SSE must equal single-request stream
    proc = start_server(chunk_us=4000, step_us=20000, quad_ns=0, max_pieces=0)
    try:
        tools_def = [{"type": "function", "function": {"name": "get_weather", "parameters": {"type": "object", "properties": {"city": {"type": "string"}}}}}]
        def call_stream_tools(prompt_txt):
            body = json.dumps({
                "model": "qwen4-35b-a3b-nvfp4",
                "messages": [{"role": "user", "content": prompt_txt}],
                "tools": tools_def,
                "max_tokens": 16,
                "temperature": 0,
                "stream": True,
            }).encode()
            s = socket.create_connection(("127.0.0.1", PORT), timeout=10.0)
            s.sendall(b"POST /v1/chat/completions HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
            raw = b""
            s.settimeout(15.0)
            while True:
                c = s.recv(65536)
                if not c:
                    break
                raw += c
            s.close()
            _, _, payload = raw.partition(b"\r\n\r\n")
            events = []
            for line in payload.decode("utf-8", errors="replace").splitlines():
                if line.startswith("data: ") and line != "data: [DONE]":
                    events.append(json.loads(line[6:]))
            return events

        tc_p = "MOCKTOOLCALL " + make_prompt_text(20, "TCTOOLS1")
        ev_single = call_stream_tools(tc_p)
        res_t1, res_t2 = {}, {}
        def run_t1():
            res_t1["ev"] = call_stream_tools(tc_p)
        def run_t2():
            res_t2["r"] = http_call([{"role": "user", "content": make_prompt_text(24, "TCTOOLS2")}], max_tokens=10, stream=False, timeout=15.0)
        th1 = threading.Thread(target=run_t1)
        th2 = threading.Thread(target=run_t2)
        th1.start()
        th2.start()
        th1.join(timeout=15.0)
        th2.join(timeout=15.0)
        ev_b8 = res_t1.get("ev", [])
        def norm_ev(evs):
            return [e.get("choices") for e in evs]
        c_single = norm_ev(ev_single)
        c_b8 = norm_ev(ev_b8)
        has_tc = any(ch and ch[0].get("delta", {}).get("tool_calls") for ch in c_b8)
        fin_tc = bool(c_b8) and c_b8[-1][0].get("finish_reason") == "tool_calls"
        ok15 = (len(c_single) > 0 and c_b8 == c_single and has_tc and fin_tc and proc.poll() is None)
        record("T15_b8_stream_tool_call_matches_single", ok15,
               f"eq={c_b8 == c_single} has_tc={has_tc} fin_tc={fin_tc} single_n={len(c_single)} b8_n={len(c_b8)}")
    finally:
        stop_server(proc)

    # T16: Shared path (<=4 active slots) keeps untouched saved prefixes; invalidates whenever slot 0 KV or B8 slots 5..7 are touched
    proc = start_server(chunk_us=4000, step_us=15000, quad_ns=0, max_pieces=0)
    try:
        turn1 = [{"role": "user", "content": make_prompt_text(320, "AGENTPFX")}]
        turn2 = [
            {"role": "user", "content": make_prompt_text(320, "AGENTPFX")},
            {"role": "assistant", "content": "ok"},
            {"role": "user", "content": "next turn question alpha beta gamma delta epsilon zeta eta theta iota kappa lambda mu"},
        ]
        turn3 = turn2 + [
            {"role": "assistant", "content": "answer2"},
            {"role": "user", "content": "third turn followup"},
        ]
        # References with cold cache
        st_r2, _, j_r2, _ = http_call(turn2, max_tokens=6, stream=False, timeout=15.0)
        st_r3, _, j_r3, _ = http_call(turn3, max_tokens=6, stream=False, timeout=15.0)
        assert st_r2 == 200 and st_r3 == 200
        ref_t2_sha = j_r2["token_sha256"]
        ref_t3_sha = j_r3["token_sha256"]
        # Flush with unrelated prompt, then warm cache with Turn 1
        http_call([{"role": "user", "content": make_prompt_text(100, "FLUSHPFX16A")}], max_tokens=4, stream=False, timeout=10.0)
        st_t1, _, j_t1, _ = http_call(turn1, max_tokens=4, stream=False, timeout=15.0)
        assert st_t1 == 200
        # Subtest 1: Turn 2 arrives CONCURRENTLY with a peer agent (B<=4): Turn 2 MUST hit Turn 1's prefix and match!
        # And while Turn 2 decodes at pos >= 342 alongside the peer in slot 1, Turn 1's prefix stays UNTOUCHED!
        r_c1, r_c2 = {}, {}
        def run_c1():
            r_c1["r"] = http_call(turn2, max_tokens=6, stream=False, timeout=15.0)
        def run_c2():
            r_c2["r"] = http_call([{"role": "user", "content": make_prompt_text(40, "SHAREPFX3")}], max_tokens=8, stream=False, timeout=15.0)
        tc1 = threading.Thread(target=run_c1)
        tc2 = threading.Thread(target=run_c2)
        tc1.start()
        time.sleep(0.002)
        tc2.start()
        tc1.join(timeout=15.0)
        tc2.join(timeout=15.0)
        st_c1, _, j_c1, _ = r_c1.get("r", (0, {}, {}, 0.0))
        ct_shared = (j_c1.get("usage", {}).get("prompt_tokens_details", {}) or {}).get("cached_tokens", 0) if isinstance(j_c1, dict) else 0
        sha_shared = isinstance(j_c1, dict) and j_c1.get("token_sha256") == ref_t2_sha

        # Subtest 2: Turn 3 arrives AFTER the concurrent B<=4 Turn 2 + peer finished: prefix from Turn 1/2 MUST STILL BE CACHED and EXACT!
        st_t3, _, j_t3, _ = http_call(turn3, max_tokens=6, stream=False, timeout=15.0)
        ct_t3 = (j_t3.get("usage", {}).get("prompt_tokens_details", {}) or {}).get("cached_tokens", 0) if isinstance(j_t3, dict) else 0
        sha_t3 = isinstance(j_t3, dict) and j_t3.get("token_sha256") == ref_t3_sha

        # Negative control 1: Two UNRELATED requests overwrite slot 0 KV [0..40] -> Turn 2 afterwards MUST invalidate & recompute EXACTLY (no stale KV corruption!)
        r_b1, r_b2 = {}, {}
        def run_b1():
            r_b1["r"] = http_call([{"role": "user", "content": make_prompt_text(40, "SHAREPFX1")}], max_tokens=8, stream=False, timeout=15.0)
        def run_b2():
            r_b2["r"] = http_call([{"role": "user", "content": make_prompt_text(40, "SHAREPFX2")}], max_tokens=8, stream=False, timeout=15.0)
        tb1 = threading.Thread(target=run_b1)
        tb2 = threading.Thread(target=run_b2)
        tb1.start()
        tb2.start()
        tb1.join(timeout=15.0)
        tb2.join(timeout=15.0)
        st_inv, _, j_inv, _ = http_call(turn2, max_tokens=6, stream=False, timeout=15.0)
        ct_inv = (j_inv.get("usage", {}).get("prompt_tokens_details", {}) or {}).get("cached_tokens", 0) if isinstance(j_inv, dict) else 0
        sha_inv = isinstance(j_inv, dict) and j_inv.get("token_sha256") == ref_t2_sha

        # Negative control 2: 6 concurrent requests touch slot 5 / B=8 -> Turn 2 afterwards must invalidate & recompute EXACTLY!
        six_res = [None] * 6
        def run_six(idx):
            six_res[idx] = http_call([{"role": "user", "content": make_prompt_text(32, f"SIX{idx}")}], max_tokens=6, stream=False, timeout=20.0)
        ths = [threading.Thread(target=run_six, args=(i,)) for i in range(6)]
        for th in ths: th.start()
        for th in ths: th.join(timeout=20.0)
        st_after6, _, j_after6, _ = http_call(turn2, max_tokens=6, stream=False, timeout=15.0)
        sha_after6 = isinstance(j_after6, dict) and j_after6.get("token_sha256") == ref_t2_sha

        ok16 = (st_c1 == 200 and ct_shared >= 250 and sha_shared and
                st_t3 == 200 and ct_t3 >= 250 and sha_t3 and
                st_inv == 200 and ct_inv < 64 and sha_inv and
                st_after6 == 200 and sha_after6 and proc.poll() is None)
        record("T16_shared_path_keeps_untouched_prefixes", ok16,
               f"ct_shared={ct_shared} sha_sh={sha_shared} ct_t3={ct_t3} sha_t3={sha_t3} ct_inv={ct_inv} sha_inv={sha_inv} sha_after6={sha_after6}")
    finally:
        stop_server(proc)

    # T17: A failed step must fail ONLY that one request (HTTP 500 / SSE error, never fake 200), keeping peer & server alive
    proc = start_server(chunk_us=4000, step_us=15000, quad_ns=0, max_pieces=0)
    try:
        good_msg = [{"role": "user", "content": make_prompt_text(24, "GOODPEER17")}]
        st_ref, _, j_ref, _ = http_call(good_msg, max_tokens=8, stream=False, timeout=10.0)
        assert st_ref == 200
        ref_g_sha = j_ref["token_sha256"]

        # Subtest 1: Single-request JSON step failure -> HTTP 500 + server survives
        bad_msg = [{"role": "user", "content": "FAILSTEP trigger step failure"}]
        st_b1, _, _, _ = http_call(bad_msg, max_tokens=6, stream=False, timeout=10.0)
        st_after1, _, j_after1, _ = http_call(good_msg, max_tokens=8, stream=False, timeout=10.0)
        ok_sub1 = (st_b1 == 500 and st_after1 == 200 and isinstance(j_after1, dict) and j_after1.get("token_sha256") == ref_g_sha)

        # Subtest 2: Concurrent B8 -> failing slot gets HTTP 500, innocent peer gets HTTP 200 exact!
        res_good, res_bad = {}, {}
        def run_g():
            res_good["r"] = http_call(good_msg, max_tokens=8, stream=False, timeout=15.0)
        def run_b():
            res_bad["r"] = http_call(bad_msg, max_tokens=6, stream=False, timeout=15.0)
        tg = threading.Thread(target=run_g)
        tb = threading.Thread(target=run_b)
        tg.start()
        tb.start()
        tg.join(timeout=15.0)
        tb.join(timeout=15.0)
        st_g, _, j_g, _ = res_good.get("r", (0, {}, {}, 0.0))
        st_b2, _, _, _ = res_bad.get("r", (0, {}, {}, 0.0))
        ok_sub2 = (st_b2 == 500 and st_g == 200 and isinstance(j_g, dict) and j_g.get("token_sha256") == ref_g_sha)

        # Subtest 3: Streaming step failure must NOT emit fake finish_reason=stop, and server stays alive
        s_body = json.dumps({"model": "qwen4-35b-a3b-nvfp4", "messages": bad_msg, "max_tokens": 6, "temperature": 0, "stream": True}).encode()
        ss = socket.create_connection(("127.0.0.1", PORT), timeout=10.0)
        ss.sendall(b"POST /v1/chat/completions HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n" % len(s_body) + s_body)
        raw_s = b""
        ss.settimeout(10.0)
        while True:
            ch = ss.recv(65536)
            if not ch:
                break
            raw_s += ch
        ss.close()
        txt_s = raw_s.decode("utf-8", errors="replace")
        ok_sub3 = ('"finish_reason":"stop"' not in txt_s) and ('"error"' in txt_s or "500 Internal" in txt_s)
        st_after3, _, j_after3, _ = http_call(good_msg, max_tokens=8, stream=False, timeout=10.0)
        ok_alive = (st_after3 == 200 and isinstance(j_after3, dict) and j_after3.get("token_sha256") == ref_g_sha and proc.poll() is None)

        ok17 = (ok_sub1 and ok_sub2 and ok_sub3 and ok_alive)
        record("T17_failed_step_fails_one_request_server_stays_alive", ok17,
               f"sub1={ok_sub1}(st={st_b1}) sub2={ok_sub2}(st_b={st_b2},st_g={st_g}) sub3={ok_sub3} alive={ok_alive}")
    finally:
        stop_server(proc)

if MODE == "record-ref":
    run_bench_and_parity()
elif MODE == "socket":
    run_socket_suite()
    run_kv_pressure_suite()
elif MODE == "kv":
    run_kv_pressure_suite()
elif MODE == "bench":
    run_bench_and_parity()
else:
    run_socket_suite()
    run_kv_pressure_suite()
    run_bench_and_parity()

if failures:
    print(f"SUMMARY: {len(failures)} FAILED", flush=True)
    sys.exit(1)
print("SUMMARY: ALL PASS", flush=True)
PY
