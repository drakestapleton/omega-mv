<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# HTTP TDM Reservation Header Configuration (SRCL-1.3 Section 13(d))

This file provides standalone, ready-to-apply HTTP response header snippets
emitting `TDM-Reservation: 1` and serving `/.well-known/tdmrep.json` with
`application/json` for first-party resources across `aienos.com`,
`interplane.io`, and `drakestapleton.com`.

> **Important (Section 13(d) & live safety):** Do **not** apply
> `TDM-Reservation: 1` to separately licensed third-party material or mirrors
> (for example, external repositories or vendored dependencies). Scope rules to
> first-party SRCL-1.3 routes and verify responses with `curl -sI`. Live server
> configurations were **not** modified by generating this template.

## Machine-Readable Policy Endpoint (`/.well-known/tdmrep.json`)

Committed at `.well-known/tdmrep.json`:

```json
{
  "tdm-reservation": 1,
  "license": "LicenseRef-SRCL-1.3",
  "aiTraining": "conditional",
  "releaseDeadlineDays": 30
}
```

## 1. Cloudflare Transform Rules (Modify Response Header)

Apply per zone (`aienos.com`, `interplane.io`, `drakestapleton.com`):

- **Rule name:** `SRCL-1.3 TDM-Reservation`
- **Match expression (first-party scope):**
  ```text
  (http.host in {"aienos.com" "www.aienos.com" "interplane.io" "drakestapleton.com" "www.drakestapleton.com"})
  and not starts_with(http.request.uri.path, "/drakestapleton/cJSON")
  and not starts_with(http.request.uri.path, "/drakestapleton/ggml")
  and not starts_with(http.request.uri.path, "/drakestapleton/git")
  and not starts_with(http.request.uri.path, "/drakestapleton/klib")
  and not starts_with(http.request.uri.path, "/drakestapleton/lua")
  and not starts_with(http.request.uri.path, "/drakestapleton/lz4")
  and not starts_with(http.request.uri.path, "/drakestapleton/sqlite")
  and not starts_with(http.request.uri.path, "/drakestapleton/zlib")
  and not starts_with(http.request.uri.path, "/drakestapleton/zstd")
  and not starts_with(http.request.uri.path, "/drakestapleton/MojoLlama")
  and not starts_with(http.request.uri.path, "/drakestapleton/encounter")
  and not starts_with(http.request.uri.path, "/drakestapleton/hive-not-swarm")
  ```
- **Action:** Set static response header
  - Header name: `TDM-Reservation`
  - Value: `1`

Verify after enabling:
```sh
curl -sI https://aienos.com/ | grep -i tdm-reservation
curl -sI https://interplane.io/drakestapleton/omega-mv | grep -i tdm-reservation
curl -sI https://drakestapleton.com/ | grep -i tdm-reservation
```

## 2. Nginx

Include inside each first-party `server { ... }` block (`aienos.com`,
`interplane.io`, `drakestapleton.com`):

```nginx
# Serve machine-readable SRCL-1.3 TDM policy
location = /.well-known/tdmrep.json {
    default_type application/json;
    add_header TDM-Reservation "1" always;
    add_header Cache-Control "public, max-age=3600" always;
    try_files $uri =404;
}

# Emit TDM-Reservation on first-party HTML, raw source, archive, and doc paths
add_header TDM-Reservation "1" always;
```

If an Nginx vhost also proxies third-party mirrored paths, add explicit
`location` blocks for those paths without `add_header TDM-Reservation "1"`
(note Nginx only inherits parent `add_header` directives when a `location`
declares none of its own; explicitly setting an unrelated header or using a
`map $uri $tdm_val` variable avoids reserving rights in third-party material):

```nginx
map $uri $srcl_tdm_reservation {
    default "1";
    ~^/drakestapleton/(cJSON|ggml|git|klib|lua|lz4|sqlite|zlib|zstd|MojoLlama|encounter|hive-not-swarm)(/|$) "";
}
# Inside server {}:
add_header TDM-Reservation $srcl_tdm_reservation always;
```

## 3. Forgejo / Reverse Proxy

Forgejo serves repository HTML and raw files over HTTP without a built-in
`TDM-Reservation` toggle, so attach the header in the fronting reverse proxy
(Nginx snippet above, Caddy, or `omega-edge`) scoped to first-party owner
routes:

**Caddy example (if used in front of Forgejo):**
```caddyfile
@first_party {
    host interplane.io aienos.com drakestapleton.com
    not path_regexp third_party ^/drakestapleton/(cJSON|ggml|git|klib|lua|lz4|sqlite|zlib|zstd|MojoLlama|encounter|hive-not-swarm)(/|$)
}
header @first_party TDM-Reservation "1"
```

**Note on `omega-edge`:** On hosts running pure-Omega `omega-edge` on `:443`,
add the `TDM-Reservation: 1` header directly in the first-party response
header writer (skipping excluded mirror slugs) rather than editing unrelated
edge routing rules.
