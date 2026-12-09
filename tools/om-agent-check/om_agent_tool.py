#!/usr/bin/env python3
"""
SPDX-License-Identifier: Apache-2.0
apps/om-agent-check/om_agent_tool.py

Agent-callable interface (CLI, stdio JSON-RPC 2.0 / MCP-compatible, and loopback HTTP)
backed 100% by the pure seeded OM-2 binary `om-agent-check` (`lib_diag.om` + `main.om`).
"""

from __future__ import annotations

import argparse
import hashlib
import http.server
import json
import os
import platform
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any, Dict, Optional

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parent.parent
OM_SRC_DIR = REPO_ROOT / "apps" / "om-agent-check"


def detect_host_target() -> str:
    sysname = platform.system().lower()
    mach = platform.machine().lower()
    if sysname == "darwin" and mach in ("arm64", "aarch64"):
        return "a64macos"
    if sysname == "linux" and mach in ("arm64", "aarch64"):
        return "a64linux"
    if sysname == "linux" and mach in ("x86_64", "amd64"):
        return "x86linux"
    return "a64linux"


def find_omc(explicit: Optional[str] = None) -> str:
    if explicit:
        return explicit
    env_omc = os.environ.get("OMC")
    if env_omc and os.path.isfile(env_omc) and os.access(env_omc, os.X_OK):
        return env_omc
    if detect_host_target() == "a64macos":
        mac_omc = os.path.expanduser("~/.local/bin/omc")
        if os.path.isfile(mac_omc) and os.access(mac_omc, os.X_OK):
            return mac_omc
    repo_omc = REPO_ROOT / "seed" / "out" / "omc"
    if repo_omc.is_file() and os.access(repo_omc, os.X_OK):
        return str(repo_omc)
    found = shutil.which("omc")
    if found:
        return found
    raise FileNotFoundError("Could not find omc binary (set OMC=/path/to/omc)")


def ensure_native_checker(omc_path: Optional[str] = None) -> str:
    """Build or reuse the pure-OM-2 om-agent-check binary for the current host."""
    target = detect_host_target()
    omc = find_omc(omc_path)
    lib_src = (OM_SRC_DIR / "lib_diag.om").read_bytes()
    main_src = (OM_SRC_DIR / "main.om").read_bytes()
    h = hashlib.sha256(target.encode() + b"\0" + lib_src + main_src).hexdigest()[:16]
    bin_path = Path(tempfile.gettempdir()) / f"om-agent-check-{target}-{h}"
    if bin_path.is_file() and os.access(bin_path, os.X_OK):
        return str(bin_path)

    hdr = f"target {target}\nom2\n".encode() if target != "a64linux" else b"om2\n"
    full_src = hdr + lib_src + b"\n" + main_src
    proc = subprocess.run([omc], input=full_src, capture_output=True)
    if proc.returncode != 0 or not proc.stdout:
        raise RuntimeError(
            f"Failed to build om-agent-check ({target}): rc={proc.returncode} err={proc.stderr.decode(errors='replace')}"
        )
    tmp_out = Path(f"{bin_path}.tmp.{os.getpid()}")
    tmp_out.write_bytes(proc.stdout)
    os.chmod(tmp_out, 0o755)
    if target == "a64macos" and shutil.which("codesign"):
        subprocess.run(["codesign", "-s", "-", "-f", str(tmp_out)], capture_output=True)
    os.replace(tmp_out, bin_path)
    return str(bin_path)


def _rewrite_spec_target(spec_text: str, host_target: str) -> str:
    lines = spec_text.splitlines()
    out = []
    has_target = False
    for ln in lines:
        if ln.strip().startswith("target "):
            out.append(f"target {host_target}")
            has_target = True
        else:
            out.append(ln)
    if not has_target and host_target != "a64linux":
        out.insert(1 if out and out[0].strip().startswith("task ") else 0, f"target {host_target}")
    return "\n".join(out) + "\n"


def _run_compiled_binary(bin_path: str, host_target: str, timeout_s: float) -> tuple[int, bytes, bytes]:
    try:
        p = subprocess.run([bin_path], capture_output=True, timeout=timeout_s)
        if p.returncode == -9 and host_target == "a64macos" and shutil.which("codesign"):
            subprocess.run(["codesign", "-s", "-", "-f", bin_path], capture_output=True)
            p = subprocess.run([bin_path], capture_output=True, timeout=timeout_s)
        rc = p.returncode if p.returncode >= 0 else (128 + abs(p.returncode))
        return rc, p.stdout, p.stderr
    except subprocess.TimeoutExpired as exc:
        out = exc.stdout if isinstance(exc.stdout, bytes) else (exc.stdout.encode() if exc.stdout else b"")
        err = exc.stderr if isinstance(exc.stderr, bytes) else (exc.stderr.encode() if exc.stderr else b"")
        return 124, out, err


def apply_patch_native(
    source_text: str,
    patch_text: str,
    omc_path: Optional[str] = None,
) -> str:
    checker = ensure_native_checker(omc_path)
    with tempfile.TemporaryDirectory(prefix="om_patch_") as td:
        td_p = Path(td)
        sub_p = td_p / "sub.om"
        pat_p = td_p / "patch.txt"
        out_p = td_p / "out.om"
        sub_p.write_text(source_text, encoding="utf-8")
        pat_p.write_text(patch_text, encoding="utf-8")
        p = subprocess.run([checker, "patch", str(sub_p), str(pat_p), str(out_p)], capture_output=True)
        if p.returncode != 0:
            raise RuntimeError(f"om-agent-check patch failed: rc={p.returncode} err={p.stderr.decode(errors='replace')}")
        return out_p.read_text(encoding="utf-8")


def check_candidate(
    spec_path: str | Path,
    source_text: str,
    mode: str = "structured",
    timeout_s: float = 2.0,
    patch_text: Optional[str] = None,
    omc_path: Optional[str] = None,
) -> Dict[str, Any]:
    """Run pure-OM-2 wrap -> omc -> execute -> pure-OM-2 diagnose."""
    host_target = detect_host_target()
    omc = find_omc(omc_path)
    checker = ensure_native_checker(omc)

    if patch_text is not None:
        source_text = apply_patch_native(source_text, patch_text, omc)

    spec_raw = Path(spec_path).read_text(encoding="utf-8")
    spec_eff = _rewrite_spec_target(spec_raw, host_target)

    with tempfile.TemporaryDirectory(prefix="om_chk_") as td:
        td_p = Path(td)
        sp_p = td_p / "spec.txt"
        sub_p = td_p / "submitted.om"
        wrap_p = td_p / "wrapped.om"
        map_p = td_p / "map.txt"
        cerr_p = td_p / "omc.err"
        bin_p = td_p / "cand.bin"
        rout_p = td_p / "run.out"
        rerr_p = td_p / "run.err"

        sp_p.write_text(spec_eff, encoding="utf-8")
        sub_p.write_text(source_text, encoding="utf-8")

        wp = subprocess.run(
            [checker, "wrap", str(sp_p), str(sub_p), str(wrap_p), str(map_p)],
            capture_output=True,
        )
        if wp.returncode != 0:
            raise RuntimeError(f"om-agent-check wrap failed: rc={wp.returncode} err={wp.stderr.decode(errors='replace')}")

        env = dict(os.environ)
        if mode == "structured":
            env["OMC_DIAGNOSTICS"] = "2"
        else:
            env.pop("OMC_DIAGNOSTICS", None)
            env.pop("OMC_DIAG", None)

        cp = subprocess.run(
            [omc],
            input=wrap_p.read_bytes(),
            capture_output=True,
            env=env,
            timeout=max(timeout_s, 5.0),
        )
        omc_rc = cp.returncode
        cerr_p.write_bytes(cp.stderr)

        if mode == "raw":
            return {
                "schema": "om2.agent.raw.v1",
                "compiled": omc_rc == 0,
                "omc_rc": omc_rc,
                "stderr": cp.stderr.decode("utf-8", errors="replace").strip(),
            }

        run_rc = 0
        rout_bytes = b""
        rerr_bytes = b""
        if omc_rc == 0:
            bin_p.write_bytes(cp.stdout)
            os.chmod(bin_p, 0o755)
            run_rc, rout_bytes, rerr_bytes = _run_compiled_binary(str(bin_p), host_target, timeout_s)
        rout_p.write_bytes(rout_bytes)
        rerr_p.write_bytes(rerr_bytes)

        dp = subprocess.run(
            [
                checker,
                "diagnose",
                str(sp_p),
                str(sub_p),
                str(map_p),
                str(omc_rc),
                str(cerr_p),
                str(run_rc),
                str(rout_p),
                str(rerr_p),
            ],
            capture_output=True,
        )
        if dp.returncode != 0:
            raise RuntimeError(
                f"om-agent-check diagnose failed: rc={dp.returncode} err={dp.stderr.decode(errors='replace')}"
            )
        raw_json = dp.stdout.decode("utf-8")
        res = json.loads(raw_json)
        if patch_text is not None:
            res["patched_source"] = source_text
        return res


def grade_sealed(
    sealed_spec_path: str | Path,
    source_text: str,
    timeout_s: float = 2.0,
    omc_path: Optional[str] = None,
) -> Dict[str, Any]:
    """Sealed hidden-test grader. NEVER exposed to agents during repair."""
    res = check_candidate(sealed_spec_path, source_text, mode="structured", timeout_s=timeout_s, omc_path=omc_path)
    passed = int(res.get("public_passed", 0))
    total = int(res.get("public_total", 0))
    return {
        "schema": "om2.sealed.grade.v1",
        "task": res.get("task", ""),
        "compiled": bool(res.get("compiled", False)),
        "hidden_passed": passed,
        "hidden_total": total,
        "all_hidden_pass": bool(res.get("status") == "pass" and total > 0 and passed == total),
        "status": res.get("status", "unknown"),
    }


MCP_TOOLS = [
    {
        "name": "om2_check",
        "description": "Compile and check an OM-2 function against public examples, returning line-mapped om2.agent.check.v1 JSON diagnostics or public example mismatches.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "spec_path": {"type": "string", "description": "Path to public task .spec file"},
                "source": {"type": "string", "description": "Submitted OM-2 function source"},
                "mode": {"type": "string", "enum": ["structured", "raw"], "default": "structured"},
            },
            "required": ["spec_path", "source"],
        },
    },
    {
        "name": "om2_patch_and_check",
        "description": "Apply a deterministic REPLACE_LINES or REPLACE_ALL patch to OM-2 source and run om2_check.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "spec_path": {"type": "string"},
                "source": {"type": "string"},
                "patch": {"type": "string"},
                "mode": {"type": "string", "enum": ["structured", "raw"], "default": "structured"},
            },
            "required": ["spec_path", "source", "patch"],
        },
    },
]


def handle_jsonrpc_request(req: Dict[str, Any], omc_path: Optional[str] = None) -> Optional[Dict[str, Any]]:
    req_id = req.get("id")
    method = req.get("method", "")
    params = req.get("params") or {}

    if method == "notifications/initialized":
        return None
    if method == "initialize":
        return {
            "jsonrpc": "2.0",
            "id": req_id,
            "result": {
                "protocolVersion": "2024-11-05",
                "serverInfo": {"name": "om-agent-check", "version": "1.0.0"},
                "capabilities": {"tools": {}},
            },
        }
    if method == "tools/list":
        return {"jsonrpc": "2.0", "id": req_id, "result": {"tools": MCP_TOOLS}}
    if method == "tools/call":
        name = params.get("name", "")
        args = params.get("arguments") or {}
        try:
            if name == "om2_check":
                out = check_candidate(
                    args["spec_path"],
                    args["source"],
                    mode=args.get("mode", "structured"),
                    omc_path=omc_path,
                )
            elif name == "om2_patch_and_check":
                out = check_candidate(
                    args["spec_path"],
                    args["source"],
                    mode=args.get("mode", "structured"),
                    patch_text=args["patch"],
                    omc_path=omc_path,
                )
            else:
                return {"jsonrpc": "2.0", "id": req_id, "error": {"code": -32601, "message": f"Unknown tool: {name}"}}
            return {
                "jsonrpc": "2.0",
                "id": req_id,
                "result": {"content": [{"type": "text", "text": json.dumps(out)}], "structuredContent": out},
            }
        except Exception as exc:
            return {"jsonrpc": "2.0", "id": req_id, "error": {"code": -32000, "message": str(exc)}}
    if method == "om2/check":
        try:
            out = check_candidate(
                params["spec_path"],
                params["source"],
                mode=params.get("mode", "structured"),
                omc_path=omc_path,
            )
            return {"jsonrpc": "2.0", "id": req_id, "result": out}
        except Exception as exc:
            return {"jsonrpc": "2.0", "id": req_id, "error": {"code": -32000, "message": str(exc)}}
    if method == "om2/patch_and_check":
        try:
            out = check_candidate(
                params["spec_path"],
                params["source"],
                mode=params.get("mode", "structured"),
                patch_text=params["patch"],
                omc_path=omc_path,
            )
            return {"jsonrpc": "2.0", "id": req_id, "result": out}
        except Exception as exc:
            return {"jsonrpc": "2.0", "id": req_id, "error": {"code": -32000, "message": str(exc)}}

    return {"jsonrpc": "2.0", "id": req_id, "error": {"code": -32601, "message": f"Method not found: {method}"}}


def run_stdio_server(omc_path: Optional[str] = None) -> int:
    ensure_native_checker(omc_path)
    for raw_line in sys.stdin:
        line = raw_line.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except json.JSONDecodeError as exc:
            resp = {"jsonrpc": "2.0", "id": None, "error": {"code": -32700, "message": str(exc)}}
            sys.stdout.write(json.dumps(resp) + "\n")
            sys.stdout.flush()
            continue
        resp = handle_jsonrpc_request(req, omc_path=omc_path)
        if resp is not None:
            sys.stdout.write(json.dumps(resp) + "\n")
            sys.stdout.flush()
    return 0


def run_http_server(bind_addr: str, omc_path: Optional[str] = None) -> int:
    if ":" not in bind_addr:
        raise ValueError("Expected host:port, e.g. 127.0.0.1:18120")
    host, port_s = bind_addr.rsplit(":", 1)
    if host not in ("127.0.0.1", "localhost", "::1"):
        raise ValueError("Refusing to bind non-loopback address; use 127.0.0.1:<port>")
    port = int(port_s)
    ensure_native_checker(omc_path)

    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, fmt: str, *args: Any) -> None:
            return

        def _send(self, code: int, payload: Dict[str, Any]) -> None:
            body = (json.dumps(payload) + "\n").encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self) -> None:
            if self.path == "/health":
                self._send(200, {"status": "ok", "schema": "om2.agent.check.v1", "target": detect_host_target()})
                return
            self._send(404, {"error": "not_found"})

        def do_POST(self) -> None:
            clen = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(clen) if clen > 0 else b"{}"
            try:
                body = json.loads(raw.decode("utf-8"))
            except Exception as exc:
                self._send(400, {"error": f"bad_json: {exc}"})
                return
            if self.path == "/v1/check":
                try:
                    out = check_candidate(
                        body["spec_path"],
                        body["source"],
                        mode=body.get("mode", "structured"),
                        timeout_s=float(body.get("timeout_s", 2.0)),
                        omc_path=omc_path,
                    )
                    self._send(200, out)
                except Exception as exc:
                    self._send(400, {"error": str(exc)})
                return
            if self.path == "/v1/patch_and_check":
                try:
                    out = check_candidate(
                        body["spec_path"],
                        body["source"],
                        mode=body.get("mode", "structured"),
                        timeout_s=float(body.get("timeout_s", 2.0)),
                        patch_text=body["patch"],
                        omc_path=omc_path,
                    )
                    self._send(200, out)
                except Exception as exc:
                    self._send(400, {"error": str(exc)})
                return
            self._send(404, {"error": "not_found"})

    httpd = http.server.ThreadingHTTPServer((host, port), Handler)
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        httpd.server_close()
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Agent-callable OM-2 compiler diagnostic & check tool")
    ap.add_argument("--omc", default=None, help="Explicit path to omc compiler")
    ap.add_argument("--stdio", action="store_true", help="Run JSON-RPC 2.0 / MCP-compatible server over stdio")
    ap.add_argument("--serve", default=None, help="Run loopback HTTP server (e.g. 127.0.0.1:18120)")
    sub = ap.add_subparsers(dest="cmd")

    p_chk = sub.add_parser("check", help="Check submitted OM-2 source against a public spec")
    p_chk.add_argument("--spec", required=True)
    p_chk.add_argument("--source", required=True, help="Path to .om file or '-' for stdin")
    p_chk.add_argument("--mode", choices=["structured", "raw"], default="structured")
    p_chk.add_argument("--patch", default=None, help="Optional patch file (REPLACE_LINES / REPLACE_ALL)")
    p_chk.add_argument("--timeout", type=float, default=2.0)

    p_grd = sub.add_parser("grade-sealed", help="Grade submitted OM-2 source against a sealed hidden spec")
    p_grd.add_argument("--sealed-spec", required=True)
    p_grd.add_argument("--source", required=True, help="Path to .om file or '-' for stdin")
    p_grd.add_argument("--timeout", type=float, default=2.0)

    args = ap.parse_args()
    if args.stdio:
        return run_stdio_server(omc_path=args.omc)
    if args.serve:
        return run_http_server(args.serve, omc_path=args.omc)
    if args.cmd == "check":
        src = sys.stdin.read() if args.source == "-" else Path(args.source).read_text(encoding="utf-8")
        pat = Path(args.patch).read_text(encoding="utf-8") if args.patch else None
        out = check_candidate(args.spec, src, mode=args.mode, timeout_s=args.timeout, patch_text=pat, omc_path=args.omc)
        print(json.dumps(out, indent=2))
        return 0
    if args.cmd == "grade-sealed":
        src = sys.stdin.read() if args.source == "-" else Path(args.source).read_text(encoding="utf-8")
        out = grade_sealed(args.sealed_spec, src, timeout_s=args.timeout, omc_path=args.omc)
        print(json.dumps(out, indent=2))
        return 0

    ap.print_help()
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
