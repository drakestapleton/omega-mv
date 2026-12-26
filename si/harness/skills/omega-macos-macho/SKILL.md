---
name: omega-macos-macho
description: "Cross-compile pure Omega (.om) programs to native Apple Silicon ARM64 Mach-O binaries using Omega NG, AppKit/Foundation, and ad-hoc codesign."
---

# Pure Omega on macOS ARM64 (`@ng a64 macho`)

## 1. Build Pipeline (Spark AArch64 → MacBook ARM64)
1. **Build `ng` once on Spark** from `seed/ng/ng.units` (note: `seed/ng/src/ir.om` already begins with `om2`: do not prepend a second `om2`):
   ```sh
   : > /tmp/ng.om
   while read -r _ p; do cat ~/canon/omega-mv/"$p" >> /tmp/ng.om; done < ~/canon/omega-mv/seed/ng/ng.units
   ~/canon/omega-mv/seed/out/omc < /tmp/ng.om > bin/ng && chmod +x bin/ng
   ```
2. **3-stage Mach-O cross-compile on Spark**:
   ```sh
   { printf '@ng front-ir\n'; cat prog.om; } | ./bin/ng > /tmp/prog.ir
   { printf '@ng opt\n'; cat /tmp/prog.ir; } | ./bin/ng > /tmp/prog.opt.ir
   { printf '@ng a64 macho\n'; cat /tmp/prog.opt.ir; } | ./bin/ng > bin/prog
   ```
3. **Copy to MacBook and ad-hoc sign** (required on arm64 macOS):
   ```sh
   scp spark:~/.../bin/prog bin/prog
   chmod +x bin/prog && codesign --force --sign - bin/prog
   file bin/prog   # expects: Mach-O 64-bit executable arm64
   ```

## 1b. Local Offline MacBook Build Pipeline (Zero Spark SSH)
When `~/workspace/omega-mv/seed/ng/ng.units` and locked `~/.local/bin/omc` (`target a64macos`) are present locally on Apple Silicon:
1. Build `ng` once locally:
   ```sh
   { printf 'target a64macos\n'; while read -r _ p; do cat ~/workspace/omega-mv/"$p"; done < ~/workspace/omega-mv/seed/ng/ng.units; } | ~/.local/bin/omc > /tmp/ng-macos
   chmod +x /tmp/ng-macos && codesign -s - -f /tmp/ng-macos
   ```
2. Run the same 3-stage pipeline (`@ng front-ir` -> `@ng opt` -> `@ng a64 macho`) directly on macOS and ad-hoc sign with `codesign --force --sign -`.

## 2. `target macos` Rules & Pitfalls
- **Header**: Start with `target macos` on line 1 and `om2` on line 2.
- **`dlopen` / `dlsym` via `libfn`**:
  - `libfn 0` = `dlopen(path, RTLD_NOW=2)`
  - `libfn 1` = `dlsym(RTLD_DEFAULT=18446744073709551614, name)`
  - Pass a 128-byte register buffer `rg` (`x0..x7` at offsets `0..56`, `d0..d3` floats at offsets `64..95` via `bitcast ulong f64val`).
- **`libcall` returns `long`**: Always cast `ulong libcall ...` when returning or storing into a `ulong` (omitting the cast triggers `error 7`).
- **No Linux `x18` entry stack (`argcnt`/`argread`)**: Use `dlsym("getenv")` (e.g. `FLEET_MAC_CHECK=1`) for headless check modes and configuration instead of `argcnt`/`argread`.
- **No `\r` in `text "..."` literals** (`error 22`): Only `\n \t \\ \"` are valid escapes. Emit HTTP CRLFs explicitly with `uchar 13` and `uchar 10`.
- **Darwin `sockaddr_in` layout (16 bytes)**: byte 0 = `sin_len` (`16`), byte 1 = `AF_INET` (`2`), bytes 2..3 = big-endian port, bytes 4..7 = IPv4 octets.
- **Statement vs value**: Functions called as bare statements must return `void`; keep live locals well under 16 registers (`error 12`).
- **`libback` 5-slot callback cap & single-dispatcher AppKit pattern:** Seeded `omc` supports at most 5 `libback` callback trampolines per binary. For multi-control AppKit UIs (tabs, toolbar buttons, menus, shortcuts), bind all controls to one consolidated `onAction:` `libback` slot and dispatch on `[sender tag]`, reserving the remaining 4 slots for delegates/timers (e.g., link click, 60 Hz `NSTimer` tick, window close, app terminate).
- **Helper parameter limit & declaration order:** Keep helper functions at `<= 6` parameters (exceeding 7 trips `omc` param limits) and define shared UI styling helpers before their callers.

### 2b. AppKit Mouse, Titlebar, Cursor & Timer Traps (2026-11-28)
- **Hoist all `libcall` helpers before `d0..d3` loads:** Never evaluate `usl`/`ucl`/`nsstr`/`mkcolor` inside `umsg*` arguments after `p64 ulong 64`, `urect`, or `usize2`: `libcall` writes return FP registers (`d0 = 0.0`) back into shared `g_rg[64..95]`, causing `CFRunLoopTimer interval 0` `SIGTRAP` crashes or zeroed `NSRect`/`NSSize` arguments.
- **Keep interactive controls clear of the macOS titlebar drag band:** Under `NSWindowStyleMaskFullSizeContentView` (`32783`) + `setTitlebarAppearsTransparent:YES`, place clickable `NSTextField` and `NSButton` controls strictly below the top `28-38px` titlebar/traffic-light drag strip (`y <= height - 42`) so mouse clicks never fight window dragging.
- **Attach `pointingHandCursor` independently of underline style:** Never gate `NSCursor pointingHandCursor` on `underline != 0` when styling clickable `NSTextView` links.
- **Demand-only `NSTimer` (`0 Hz` idle):** Start the `0.016s` poll timer only while an async socket is active, and `[tmr invalidate]` immediately once all active fetches finish (`0.0%` CPU when idle).
- **Top-level `new` arrays only:** Declare local `new` arrays at the top level of a function, never inside `if` blocks (`omc error 9`).
- **`target a64macos` on line 1 (before `om2`):** When piping `.om` code directly to `~/.local/bin/omc`, prepend `target a64macos` above `om2`; placing `target a64macos` on line 2 after `om2` fails with `error 16`.
- **Multi-pane `NSTextView` clicks & small helpers (`error 12`):** In `libback` `textView:clickedOnLink:atIndex:`, parameter `c` is the clicked `NSTextView`: compare `c` to secondary pane `tv2` so split clicks navigate the companion tab without clobbering the active left pane (and trigger companion re-renders in `async_finish_tab`). Split multi-button builders and UI checks into `<= 8`-local helpers to stay under the 16-register pool (`error 12`).

## 3. Verification
Include a headless `getenv` check mode (e.g., `MY_CHECK=1 ./bin/prog`) that verifies `dlopen` of `AppKit`/`Foundation`, `objc_getClass` resolution, guardrails, and `popen`, printing a clear `PASS` line and exiting `0`.

## 4. macOS Telemetry & Network Agent Pitfalls
- **Real APFS disk usage:** Never measure macOS disk utilization with `df -k /` (reads only the small sealed OS snapshot and masks a `98.8%` full SSD as `72%`). Query `df -k /System/Volumes/Data` and compute `(total - avail) / total`.
- **`kern.boottime` parsing:** `sysctl -n kern.boottime` emits `{ sec = 1795618997, usec = 280234 } ...`: a greedy `sed 's/.*sec = ...'` matches `usec =` and produces ~57-year epoch uptime. Extract field 4 explicitly (`awk '{gsub(/,/,"",$4); print $4}'`) and sanity-check `boottime < now`.
- **Direct `libSystem` I/O & fast failover:** Read env vars and key files directly via `dlsym` (`getenv`, `fopen`/`fread`/`fclose`) instead of spawning `sh -c` `popen`, and set `TCP_CONNECTIONTIMEOUT`, `SO_SNDTIMEO`/`SO_RCVTIMEO`, and `SO_NOSIGPIPE` via `setsockopt` so unreachable primary LAN IPs fail over to Tailscale in `~3-4 s` instead of hanging `75+ s`.
