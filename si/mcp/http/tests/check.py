#!/usr/bin/env python3
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
"""si/mcp/http/tests/check.py -- host check of omega-mcp-http (si/mcp/http/server.om, DRA-945).

Python is only the referee: it builds the server and a stand-in stdio MCP child from .om with
the pinned compiler, starts the server on 127.0.0.1 with kernel-chosen ports, and drives it with
http.client the way claude.ai would (metadata discovery, the sign-in page, PKCE S256, the token
endpoint, bearer calls to /mcp). Every byte under test is compiled .om.

Usage:  python3 si/mcp/http/tests/check.py [--omc PATH] [--runner CMD] [--keep DIR]
  --runner: a program that runs AArch64 binaries on another host (qemu-aarch64-static); empty on
  the Spark. The stand-in is then started as `RUNNER standin` by the server.
Rows (each prints PASS or FAIL): unauthenticated refusal (+ a negative control: a mutant server
that skips the bearer check must fail that row), metadata, authorization request checks, the
sign-in page, wrong passphrase, foreign Origin, the code redirect, client authentication (post and
Basic), PKCE, one-use codes, /mcp through the stand-in (answer, notification 202, 405s, 413),
refresh rotation, token kinds not interchangeable, tampering, restart revokes tokens, sign-in
lockout, rate limit, concurrency limit, MCP timeout.
Exit 0 = PASS, 1 = FAIL, 3 = NOT_RUN (the compiler or the runner is missing).
"""
import argparse
import base64
import hashlib
import http.client
import json
import os
import re
import secrets
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
HTTPD = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HTTPD)))
UNITS = ["om/tls/sha2.om", "om/tls/hkdf.om", "seed/net/http.om", "seed/net/notls.om",
         "si/mcp/http/server.om"]
STANDIN_UNITS = ["seed/net/http.om", "seed/net/notls.om", "si/mcp/http/tests/standin.om"]

PUB = "https://omega.test"
CID = "claude-connector"
SECRET = "s3cret-" + "x" * 32
PASS = "correct horse battery staple"
RED = "https://claude.ai/api/mcp/auth_callback"

RESULTS = []


def log(s):
    print(s, flush=True)


def row(name, ok, detail=""):
    RESULTS.append((name, ok))
    log("%s %s%s" % ("PASS" if ok else "FAIL", name, (" -- " + detail) if (detail and not ok) else ""))
    return ok


def build(omc, runner, units, out, src_override=None):
    data = b"om2\n"
    for u in units:
        p = os.path.join(ROOT, u)
        if src_override and u in src_override:
            data += src_override[u].encode()
        else:
            with open(p, "rb") as f:
                data += f.read()
    cmd = (runner + [omc]) if runner else [omc]
    r = subprocess.run(cmd, input=data, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode != 0:
        raise RuntimeError("build failed: %s rc=%d %s" % (out, r.returncode, r.stderr.decode(errors="replace")))
    with open(out, "wb") as f:
        f.write(r.stdout)
    os.chmod(out, 0o755)


class Server:
    def __init__(self, ctx, binary, **over):
        self.ctx = ctx
        d = tempfile.mkdtemp(dir=ctx.tmp)
        cfg = {
            "port": "0",
            "public_url": PUB,
            "client_id": CID,
            "client_secret_sha256": hashlib.sha256(SECRET.encode()).hexdigest(),
            "passphrase_sha256": hashlib.sha256(PASS.encode()).hexdigest(),
            "state_file": os.path.join(d, "state"),
            "rate_per_min": "6000",
            "burst": "1000",
        }
        for k, v in over.items():
            cfg[k] = str(v)
        lines = ["# check.py"] + ["%s %s" % (k, v) for k, v in cfg.items()]
        if ctx.runner:
            lines += ["mcp_exec %s" % ctx.runner[0]] + ["mcp_arg %s" % a for a in ctx.runner[1:]]
            lines += ["mcp_arg %s" % ctx.standin]
        else:
            lines += ["mcp_exec %s" % ctx.standin]
        self.cfgpath = os.path.join(d, "conf")
        with open(self.cfgpath, "w") as f:
            f.write("\n".join(lines) + "\n")
        self.err = open(os.path.join(d, "stderr"), "wb")
        self.p = subprocess.Popen(ctx.runner + [binary, self.cfgpath], stdout=subprocess.PIPE,
                                  stderr=self.err)
        line = self.p.stdout.readline().decode()
        m = re.match(r"PORT (\d+)", line)
        if not m:
            self.stop()
            raise RuntimeError("server did not start: %r" % line)
        self.port = int(m.group(1))

    def stop(self):
        try:
            self.p.kill()
        except Exception:
            pass
        self.p.wait()
        self.err.close()

    def req(self, method, path, body=None, headers=None, timeout=30):
        c = http.client.HTTPConnection("127.0.0.1", self.port, timeout=timeout)
        h = dict(headers or {})
        if isinstance(body, dict):
            body = urllib.parse.urlencode(body)
            h.setdefault("Content-Type", "application/x-www-form-urlencoded")
        if isinstance(body, str):
            body = body.encode()
        c.request(method, path, body=body, headers=h)
        r = c.getresponse()
        data = r.read()
        hd = {k.lower(): v for k, v in r.getheaders()}
        c.close()
        return r.status, hd, data


def pkce():
    v = secrets.token_urlsafe(48)
    ch = base64.urlsafe_b64encode(hashlib.sha256(v.encode()).digest()).rstrip(b"=").decode()
    return v, ch


def authq(ch, state="st-1", **over):
    q = {"response_type": "code", "client_id": CID, "redirect_uri": RED, "code_challenge": ch,
         "code_challenge_method": "S256", "state": state, "scope": "omega",
         "resource": PUB + "/mcp"}
    for k, v in over.items():
        if v is None:
            q.pop(k, None)
        else:
            q[k] = v
    return urllib.parse.urlencode(q)


def signin(s, ch, state="st-1", pw=PASS, origin=None):
    q = authq(ch, state)
    h = {"Origin": origin} if origin else {}
    return s.req("POST", "/authorize", {"q": q, "pw": pw}, h)


def getcode(s, state="st-1"):
    v, ch = pkce()
    st, hd, _ = signin(s, ch, state)
    if st != 302:
        raise RuntimeError("sign-in gave %d" % st)
    loc = urllib.parse.urlsplit(hd["location"])
    qs = urllib.parse.parse_qs(loc.query)
    return v, qs["code"][0], hd["location"]


def tokens(s, basic=False):
    v, code, _ = getcode(s)
    form = {"grant_type": "authorization_code", "code": code, "code_verifier": v, "redirect_uri": RED}
    h = {}
    if basic:
        h["Authorization"] = "Basic " + base64.b64encode(("%s:%s" % (CID, SECRET)).encode()).decode()
    else:
        form["client_id"] = CID
        form["client_secret"] = SECRET
    st, hd, b = s.req("POST", "/token", form, h)
    if st != 200:
        raise RuntimeError("token gave %d %r" % (st, b))
    return json.loads(b), hd


def mcp(s, tok, body, extra=None):
    h = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
    if tok is not None:
        h["Authorization"] = "Bearer " + tok
    h.update(extra or {})
    return s.req("POST", "/mcp", body, h)


INIT = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"check","version":"1"}}}'


def unauth_rows(s, label=""):
    st, hd, b = mcp(s, None, INIT)
    w = hd.get("www-authenticate", "")
    ok = (st == 401 and w == 'Bearer resource_metadata="%s/.well-known/oauth-protected-resource"' % PUB
          and b"standin" not in b)
    return ok, "status=%d www-authenticate=%r body=%r" % (st, w, b[:80])


def run_main(ctx):
    s = Server(ctx, ctx.server)
    try:
        ok, d = unauth_rows(s)
        row("unauthenticated POST /mcp is refused with 401 and the metadata pointer", ok, d)
        st, hd, _ = s.req("GET", "/mcp")
        row("unauthenticated GET /mcp is 401 too", st == 401, str(st))
        st, hd, _ = mcp(s, "not-a-token", INIT)
        row("a made-up bearer token is 401 invalid_token",
            st == 401 and 'error="invalid_token"' in hd.get("www-authenticate", ""), "%d %r" % (st, hd))

        for path in ("/.well-known/oauth-protected-resource", "/.well-known/oauth-protected-resource/mcp"):
            st, hd, b = s.req("GET", path)
            j = json.loads(b) if st == 200 else {}
            row("protected-resource metadata at %s" % path,
                j.get("resource") == PUB + "/mcp" and j.get("authorization_servers") == [PUB], repr(b))
        st, hd, b = s.req("GET", "/.well-known/oauth-authorization-server")
        j = json.loads(b) if st == 200 else {}
        row("authorization-server metadata (issuer, endpoints, S256)",
            j.get("issuer") == PUB and j.get("authorization_endpoint") == PUB + "/authorize"
            and j.get("token_endpoint") == PUB + "/token"
            and j.get("code_challenge_methods_supported") == ["S256"]
            and "refresh_token" in j.get("grant_types_supported", []), repr(b))

        v, ch = pkce()
        bad = {"wrong client_id": authq(ch, client_id="someone-else"),
               "wrong redirect_uri": authq(ch, redirect_uri="https://evil.example/cb"),
               "plain PKCE": authq(ch, code_challenge_method="plain"),
               "no PKCE": authq(ch, code_challenge=None, code_challenge_method=None),
               "wrong resource": authq(ch, resource="https://other.example/mcp"),
               "token response_type": authq(ch, response_type="token"),
               "client_id twice": authq(ch) + "&client_id=" + CID}
        for name, q in bad.items():
            st, _, _ = s.req("GET", "/authorize?" + q)
            row("authorize refuses %s" % name, st == 400, str(st))

        q = authq(ch, state="a'b\"c<d>&e f")
        st, hd, b = s.req("GET", "/authorize?" + q)
        page = b.decode(errors="replace")
        m = re.search(r'name="q" value="([^"]*)"', page)
        import html as _html
        row("sign-in page: form, escaped request, no framing, no caching",
            st == 200 and m is not None and _html.unescape(m.group(1)) == q
            and hd.get("x-frame-options") == "DENY" and "frame-ancestors 'none'" in hd.get("content-security-policy", "")
            and hd.get("cache-control") == "no-store" and 'type="password"' in page, "%d %r" % (st, hd))

        st, hd, b = signin(s, ch, pw="wrong")
        row("a wrong passphrase gets the page again, no code", st == 200 and b"not right" in b and "location" not in hd, str(st))
        st, hd, b = signin(s, ch, origin="https://evil.example")
        row("POST /authorize from a foreign Origin is 403", st == 403, str(st))
        st, hd, b = signin(s, ch, state="a'b\"c<d>&e f", origin=PUB)
        loc = hd.get("location", "")
        sp = urllib.parse.urlsplit(loc)
        qs = urllib.parse.parse_qs(sp.query)
        row("the right passphrase redirects to the callback with a code and the state",
            st == 302 and loc.startswith(RED + "?code=") and qs.get("state") == ["a'b\"c<d>&e f"], loc)
        code = qs.get("code", [""])[0]

        form = {"grant_type": "authorization_code", "code": code, "code_verifier": v,
                "redirect_uri": RED, "client_id": CID, "client_secret": "wrong"}
        st, hd, b = s.req("POST", "/token", form)
        row("token: a wrong client secret is 401 invalid_client", st == 401 and b"invalid_client" in b, "%d %r" % (st, b))
        h = {"Authorization": "Basic " + base64.b64encode(("%s:nope" % CID).encode()).decode()}
        f2 = dict(form)
        del f2["client_id"], f2["client_secret"]
        st, hd, b = s.req("POST", "/token", f2, h)
        row("token: wrong Basic credentials are 401 with WWW-Authenticate Basic",
            st == 401 and hd.get("www-authenticate", "").startswith("Basic"), "%d %r" % (st, hd))
        form["client_secret"] = SECRET
        f3 = dict(form)
        f3["code_verifier"] = pkce()[0]
        st, hd, b = s.req("POST", "/token", f3)
        row("token: a wrong PKCE verifier is invalid_grant", st == 400 and b"invalid_grant" in b, "%d %r" % (st, b))
        st, hd, b = s.req("POST", "/token", form)
        j = json.loads(b) if st == 200 else {}
        row("token: the code + verifier give an access and a refresh token, not cached",
            st == 200 and j.get("token_type") == "Bearer" and j.get("access_token", "").startswith("a")
            and j.get("refresh_token", "").startswith("r") and hd.get("cache-control") == "no-store", "%d %r" % (st, b))
        st2, _, b2 = s.req("POST", "/token", form)
        row("token: a code works only once", st2 == 400 and b"invalid_grant" in b2, "%d %r" % (st2, b2))
        at, rt = j.get("access_token", ""), j.get("refresh_token", "")

        jb, _ = tokens(s, basic=True)
        row("token: client_secret_basic works too", jb.get("access_token", "").startswith("a"), repr(jb))

        st, hd, b = mcp(s, at, INIT)
        ok = st == 200 and hd.get("content-type") == "application/json"
        try:
            ans = json.loads(b)
            ok = ok and ans["result"]["standin"] is True and ans["result"]["seen"]["method"] == "initialize"
        except Exception:
            ok = False
        row("signed in: /mcp forwards the message to the MCP child and returns its answer", ok, "%d %r" % (st, b[:200]))
        st, hd, b = mcp(s, at, '{"jsonrpc":"2.0","method":"notifications/initialized"}')
        row("signed in: a notification is 202 with no body", st == 202 and b == b"", "%d %r" % (st, b))
        st, hd, b = mcp(s, at, '{"jsonrpc":"2.0","id":2,\n"method":"tools/list"}')
        row("signed in: a body with newlines still reaches the child as one line", st == 200 and b"tools/list" in b, "%d %r" % (st, b[:120]))
        st, hd, _ = s.req("GET", "/mcp", headers={"Authorization": "Bearer " + at})
        row("signed in: GET /mcp is 405 Allow: POST", st == 405 and hd.get("allow") == "POST", "%d %r" % (st, hd))
        st, hd, _ = s.req("DELETE", "/mcp", headers={"Authorization": "Bearer " + at})
        row("signed in: DELETE /mcp is 405", st == 405, str(st))
        st, hd, _ = mcp(s, at, "x" * (1048576 + 10))
        row("signed in: a body over 1 MiB is 413", st == 413, str(st))
        st, hd, _ = mcp(s, at, INIT, {"Origin": "https://evil.example"})
        row("signed in: a foreign Origin on /mcp is 403", st == 403, str(st))
        st, hd, _ = mcp(s, at, INIT, {"Origin": "https://claude.ai"})
        row("signed in: Origin https://claude.ai is allowed", st == 200, str(st))

        tamper = at[:-1] + ("0" if at[-1] != "0" else "1")
        st, _, _ = mcp(s, tamper, INIT)
        row("a tampered access token is 401", st == 401, str(st))
        st, _, _ = mcp(s, rt, INIT)
        row("a refresh token is not accepted as an access token", st == 401, str(st))
        rform = {"grant_type": "refresh_token", "refresh_token": rt, "client_id": CID, "client_secret": SECRET}
        st, hd, b = s.req("POST", "/token", rform)
        j2 = json.loads(b) if st == 200 else {}
        row("refresh: a refresh token gives a new access and a new refresh token",
            st == 200 and j2.get("access_token") not in (None, at) and j2.get("refresh_token") not in (None, rt), "%d %r" % (st, b))
        st, _, _ = mcp(s, j2.get("access_token", ""), INIT)
        row("refresh: the new access token works", st == 200, str(st))
        st, hd, b = s.req("POST", "/token", dict(rform, refresh_token=at))
        row("refresh: an access token is not accepted as a refresh token", st == 400 and b"invalid_grant" in b, "%d %r" % (st, b))
        st, hd, b = s.req("POST", "/token", dict(rform, grant_type="password"))
        row("token: other grant types are unsupported_grant_type", st == 400 and b"unsupported_grant_type" in b, "%d %r" % (st, b))
        st, _, _ = s.req("GET", "/health")
        row("health", st == 200, str(st))
    finally:
        s.stop()

    s2 = Server(ctx, ctx.server)
    try:
        st, _, _ = mcp(s2, at, INIT)
        row("a restart signs everyone out (old access token is 401)", st == 401, str(st))
    finally:
        s2.stop()

    s3 = Server(ctx, ctx.server, signin_fail_max=3)
    try:
        v, ch = pkce()
        codes = [signin(s3, ch, pw="nope%d" % i)[0] for i in range(3)]
        st, hd, b = signin(s3, ch)
        row("lockout: after 3 wrong passphrases even the right one is 429", codes[:2] == [200, 200] and st == 429, "%r %d" % (codes, st))
    finally:
        s3.stop()

    s4 = Server(ctx, ctx.server, rate_per_min=1, burst=5)
    try:
        sts = [s4.req("GET", "/health")[0] for _ in range(5)]
        st, hd, _ = s4.req("GET", "/health")
        row("rate limit: request 6 of a burst of 5 is 429 with Retry-After",
            sts == [200] * 5 and st == 429 and hd.get("retry-after", "").isdigit(), "%r %d %r" % (sts, st, hd))
    finally:
        s4.stop()

    s5 = Server(ctx, ctx.server, max_conn=1)
    try:
        hold = socket.create_connection(("127.0.0.1", s5.port))
        time.sleep(1.5)
        st, hd, _ = s5.req("GET", "/health")
        hold.close()
        row("concurrency: with max_conn 1 and one connection open, another is 503", st == 503, str(st))
        ok = False
        for _ in range(20):
            time.sleep(0.5)
            if s5.req("GET", "/health")[0] == 200:
                ok = True
                break
        row("concurrency: once that connection closes, requests are served again", ok)
    finally:
        s5.stop()

    s6 = Server(ctx, ctx.server, mcp_timeout_s=2)
    try:
        j, _ = tokens(s6)
        t0 = time.time()
        st, _, _ = mcp(s6, j["access_token"], '{"jsonrpc":"2.0","id":9,"method":"slowpoke"}')
        el = time.time() - t0
        row("timeout: an MCP child that runs past mcp_timeout_s is killed and the answer is 504", st == 504 and el < 15, "%d %.1fs" % (st, el))
    finally:
        s6.stop()


def negative_control(ctx):
    src = open(os.path.join(ROOT, "si/mcp/http/server.om")).read()
    gate = "b = bearer cs io\nif ne b 1\nret r401 cs io eq b 2\nend\n"
    if gate not in src:
        return row("negative control: the bearer gate is where the mutant expects it", False)
    mut = src.replace(gate, "b = bearer cs io\n")
    out = os.path.join(ctx.tmp, "omega-mcp-http.nogate")
    build(ctx.omc, ctx.runner, UNITS, out, {"si/mcp/http/server.om": mut})
    s = Server(ctx, out)
    try:
        ok, d = unauth_rows(s)
    finally:
        s.stop()
    return row("negative control: a mutant without the bearer check fails the unauthenticated row", not ok, d)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--omc", default=os.path.join(ROOT, "seed/out/omc"))
    ap.add_argument("--runner", default="")
    ap.add_argument("--keep", default="")
    a = ap.parse_args()
    runner = a.runner.split() if a.runner else []
    if not os.path.exists(a.omc) or (runner and not shutil.which(runner[0])):
        log("OMEGA-MCP-HTTP NOT_RUN compiler or runner missing")
        return 3

    class Ctx:
        pass
    ctx = Ctx()
    ctx.omc = a.omc
    ctx.runner = [shutil.which(runner[0])] + runner[1:] if runner else []
    ctx.tmp = a.keep or tempfile.mkdtemp(prefix="omega-mcp-http-")
    os.makedirs(ctx.tmp, exist_ok=True)
    ctx.server = os.path.join(ctx.tmp, "omega-mcp-http")
    ctx.standin = os.path.join(ctx.tmp, "standin")
    try:
        build(ctx.omc, ctx.runner, UNITS, ctx.server)
        build(ctx.omc, ctx.runner, STANDIN_UNITS, ctx.standin)
        log("built %s sha256 %s" % (os.path.basename(ctx.server),
                                    hashlib.sha256(open(ctx.server, "rb").read()).hexdigest()))
        run_main(ctx)
        negative_control(ctx)
    except Exception as e:
        row("harness", False, repr(e))
    finally:
        if not a.keep:
            shutil.rmtree(ctx.tmp, ignore_errors=True)
    bad = [n for n, ok in RESULTS if not ok]
    log("OMEGA-MCP-HTTP %s rows=%d failed=%d" % ("PASS" if not bad else "FAIL", len(RESULTS), len(bad)))
    return 0 if not bad else 1


if __name__ == "__main__":
    sys.exit(main())
