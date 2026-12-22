<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# omega-mcp-http: the Omega MCP server as a claude.ai connector (DRA-945)

`si/mcp/` is a stdio MCP server: a program (Claude Code over ssh, for example) starts it and
talks to it on stdin and stdout. claude.ai can't do that. It needs a web address that speaks MCP
over HTTPS and asks it to sign in. `omega-mcp-http` is that web front, written in `.om` like the
rest of the stack.

```
claude.ai ──HTTPS──> nginx (interplane.io, TLS) ──HTTP, loopback──> omega-mcp-http :18494
                                                                         │ one message
                                                                         ▼
                                                     omega-mcp (stdio, bwrap + prlimit per tool call)
```

- **Sign-in.** Every call to `/mcp` needs a bearer token. Without one the answer is
  `401` with a `WWW-Authenticate` header that tells claude.ai where to sign in. The server is its
  own small OAuth 2.1 sign-in service for exactly one client: claude.ai, with a client ID and
  client secret that you type into the connector dialog. When you connect, your browser shows a
  page that asks for your passphrase. Codes need PKCE (S256), work once and last 5 minutes.
  Access tokens last an hour, refresh tokens 30 days. Tokens are signed with a random key made at
  start-up and never saved, so restarting the server signs claude.ai out. It then asks you to
  sign in again.
- **No secrets on disk.** The config holds only SHA-256 hashes of the client secret and the
  passphrase.
- **Limits.** At most `max_conn` connections at once (more get `503`). One shared request budget
  (`rate_per_min`, `burst`; over it, `429` with `Retry-After`). Wrong passphrases are counted:
  after `signin_fail_max` in `signin_window_s`, sign-in is closed (`429`) for the rest of that
  window. Each message gets a fresh `omega-mcp` process, killed after `mcp_timeout_s` (`504`). The
  stdio server keeps its own bwrap and prlimit sandbox for every compile and run, unchanged.
- **MCP over HTTP.** `POST /mcp` carries one JSON-RPC message and gets `application/json` back,
  or `202` for a notification. `GET` and `DELETE /mcp` are `405`: there is no server-sent event
  stream and no session id, which the MCP spec allows. A request with an `Origin` header must come
  from `https://claude.ai`, `https://claude.com` or the server's own address.

Files: `server.om` (the program), `omega-mcp-http.conf.example`, `tests/check.py` (the host check),
`tests/standin.om` (a fake stdio MCP child that only the tests use).

## Build and check

From the repository root on the Spark (AArch64, so no emulator):

```sh
{ printf 'om2\n'; cat om/tls/sha2.om om/tls/hkdf.om seed/net/http.om seed/net/notls.om \
  si/mcp/http/server.om; } | seed/out/omc > omega-mcp-http
chmod +x omega-mcp-http
python3 si/mcp/http/tests/check.py
```

`check.py` builds both programs, starts the server on kernel-chosen loopback ports and plays
claude.ai's part. It ends with `OMEGA-MCP-HTTP PASS rows=45 failed=0`. It includes a negative
control: a copy of the server with the bearer check removed must fail the "unauthenticated
request is refused" row. On an x86 machine, add `--runner qemu-aarch64-static`.

## Deploy on the Spark (your steps)

These steps change the Spark, nginx and claude.ai, so they're yours to run.

1. **Build it.** Use the build step above and copy `omega-mcp-http` to
   `~/.local/bin/`. Build the stdio `omega-mcp` as before. Its `build.sh` and `data/` stayed in
   the upstream repository on interplane.io.
2. **Make the client secret and passphrase, and keep only their hashes.**
   ```sh
   head -c 32 /dev/urandom | base64 | tr -d '+/=' ; echo   # the client secret: save it in your password manager
   read -rs s; printf '%s' "$s" | sha256sum                 # paste the secret, Enter -> client_secret_sha256
   read -rs p; printf '%s' "$p" | sha256sum                 # type a passphrase, Enter -> passphrase_sha256
   unset s p
   ```
3. **Write the config.** Copy `omega-mcp-http.conf.example` to
   `~/.config/omega-mcp-http.conf`, put the two hashes in, and check the `mcp_exec` and
   `mcp_arg` paths. `chmod 600` it.
4. **Start it** the same way as the other loopback daemons (no systemd):
   ```sh
   mkdir -p ~/.local/share/omega-mcp-http
   setsid -f ~/.local/bin/omega-mcp-http ~/.config/omega-mcp-http.conf \
     >/tmp/omega-mcp-http.log 2>&1 </dev/null
   curl -s http://127.0.0.1:18494/health        # {"ok":true}
   ```
5. **Route it through nginx.** Add these lines to the `interplane.io` server block in
   `/etc/nginx/sites-enabled/interplane.io`, then `sudo nginx -t && sudo systemctl reload nginx`
   (or however you reload it now). First make sure the site doesn't already use these paths.
   ```nginx
       # omega-mcp-http (pure .om, 127.0.0.1:18494): Claude connector
       location = /mcp                                     { proxy_pass http://127.0.0.1:18494; include /etc/nginx/omega-mcp-http.inc; }
       location = /authorize                               { proxy_pass http://127.0.0.1:18494; include /etc/nginx/omega-mcp-http.inc; }
       location = /token                                   { proxy_pass http://127.0.0.1:18494; include /etc/nginx/omega-mcp-http.inc; }
       location ^~ /.well-known/oauth-protected-resource   { proxy_pass http://127.0.0.1:18494; include /etc/nginx/omega-mcp-http.inc; }
       location = /.well-known/oauth-authorization-server  { proxy_pass http://127.0.0.1:18494; include /etc/nginx/omega-mcp-http.inc; }
   ```
   with `/etc/nginx/omega-mcp-http.inc`:
   ```nginx
   client_max_body_size 1m;
   proxy_http_version 1.1;
   proxy_set_header Host $host;
   proxy_set_header Connection "";
   proxy_buffering off;
   proxy_connect_timeout 5s;
   proxy_send_timeout 60s;
   proxy_read_timeout 240s;
   ```
   Then check from outside: `curl -si https://interplane.io/mcp -d '{}'` must answer
   `401` with a `WWW-Authenticate: Bearer resource_metadata=...` header.
6. **Add the connector in claude.ai.** Go to Settings > Connectors > Add custom connector.
   Name it Omega MCP and set the URL to `https://interplane.io/mcp`. Under Advanced settings,
   enter the client ID (`claude-omega-mcp`) and the client secret from step 2. Press Connect.
   Your browser opens the Omega MCP page. Enter the passphrase and press Allow. claude.ai should
   then list the tools `compile`, `run`, `explain_error` and `lookup`.

If you'd rather give the connector its own name such as `mcp.interplane.io`, set `public_url` to
it, proxy the whole host to `127.0.0.1:18494`, and use `https://mcp.interplane.io/mcp` in step 6.

## What it does not do yet

- No server-sent event stream and no MCP sessions. Each message is answered on its own, which
  is enough for the four tools.
- One client and one passphrase. There is no dynamic client registration, so claude.ai needs
  the client ID and secret typed in.
- Refresh tokens are signed, not stored. A new one is issued on each refresh, but the old one
  keeps working until it expires or the server restarts.
- No request log. The stdio server's own log lines go to the same stderr.
