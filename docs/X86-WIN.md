<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# x86-64 Windows backend (`target x86win`)

Status (2026-12-30): **IMPLEMENTED; EXERCISED under Wine 9 (EMULATED); NOT_RUN on Windows itself.** Wine is a
separate implementation of Windows' functions. A pass there shows that the program is well formed and asks
for the right things. It does not show that it works on Windows.

    omc --target x86win --out hello.exe < hello.om

`windows` is another spelling of `x86win`. No assembler, linker, C library or Windows kit is involved: the
compiler writes the file itself, and the part that talks to Windows is Omega source, `seed/x86win/winrt.om`.

## How it works

| Piece | Where | What it does |
|---|---|---|
| Code | `seed/omc/omc.om`, the x86linux emitter with `xwin` set | The same instructions as `target x86linux`, except that every address is relative to the code, so Windows may load the program anywhere |
| Gate | `xwgates`, `xwgate` in `omc.om` | Each Linux `syscall` instruction becomes a call to one gate at the start of the code. It saves every register and the vector state (XSAVE, or FXSAVE where XSAVE is absent), moves to a stack of its own and runs `w32_sys`. Like the kernel, it gives back every register but RAX, RCX and R11 |
| Runtime | `seed/x86win/winrt.om` | `w32_sys` gives each Linux call its meaning in Win32 calls and turns Windows' errors into Linux error numbers. `w32_go` prepares the standard handles, arguments and environment before `main` |
| Second gate | `xwin_b` | Calls a Windows function on the thread's real stack, which Windows requires |
| Image | `xwimp`, `xwfix`, `xweof` | PE32+ console image: `.text`, `.rdata` (56 functions from KERNEL32.dll, nothing else), `.reloc`, `.bss` |

The runtime follows the program in the same source (`seed/omc/uni/uni_win.om`), after its last line, so line
numbers in errors are the program's own. An unfinished last function is reported on the program's last line.
The runtime uses five raw words that exist only under this target: `w32call`, `w32ld`, `w32st`, `w32env` and
`w32adr`. Names that begin with `w32_` belong to it.

The image asks for address randomization, 64-bit addresses and no-execute data. No section is both writable
and executable. It needs Windows 8 or Server 2012 or later (`GetSystemTimePreciseAsFileTime`).

## What a program sees

- **Same as on Linux:** the host words of OMEGESE section 10, their results, Linux error numbers and flags,
  traps (exit status `100 + code`), pools, clocks, pipes, `pollfds`, TCP and UDP, locks,
  and `getdnts` and `stat` records.
- **Text is UTF-8** in paths, arguments, the environment and the console.
- **Paths** may use `/` or `\`. `cwd` gives a path that begins with a drive, such as `C:/work`. `/dev/null`
  works; `/proc` and other Linux paths do not exist.
- **Permissions:** Windows has only read-only here, so `chmod` keeps that one bit, and `stat` reports 0644 or
  0444, owner 1000.
- **`renames`** with flag 1 refuses to replace, as on Linux. **`unlink`** of a file that is still open works where
  the file system allows it.
- **Symbolic links** need Windows' Developer Mode or an administrator. Without either, `symlnk` gives -1.
- **Sockets:** IPv4 is tested; IPv6 is written but NOT_RUN; Unix sockets are not offered. `SO_REUSEADDR` on a stream socket succeeds and does nothing, since
  Windows gives that option another, unsafe meaning.
- **Refused at compile time (error 25):** words that Windows has no meaning for. `tests/x86win/refused.txt`
  lists them: processes (`fork`, `execprog`, `execenv`, `waitpid`, `killpid`), groups and sessions, `getppid`,
  `chown`, `memfd`, `syncfs`, `prlimit`, scheduling and `peercred`. Device, GPU and VFIO words are refused too.

A crash (an invalid address) ends the program with Windows' own status, 0xC0000005, not a trap.

## The compiler as omc.exe

    omc --target x86linux --out compose < seed/omc/uni/omc_compose.om && chmod +x compose
    ./compose --manifest seed/omc/uni/omc-uni.units --target x86win > omc-win.om
    omc < omc-win.om > omc.exe

`omc.exe < omc-win.om > omc2.exe` must give the same bytes again.

## Checks

`sh tests/x86win/run.sh [OMC]`, with Wine 9.0 on Ubuntu 24.04. Set `X86WIN_SELF=omc-win.om` for the compiler
checks. On Windows, `tests\x86win\check.cmd` runs the same programs with no other tool installed.

| Check | Result (2026-12-30, Wine) |
|---|---|
| `host.om`: 17 parts, from files and directories to TCP, locks and 128 MiB pools; same lines from the Linux build | PASS |
| Arguments, environment, binary standard input and output, exit status, trap status | PASS |
| The program loaded at three other addresses, as randomization does | PASS |
| `pe.om`: the loader's rules on alignment, sizes, sections, imports and relocations; two broken images refused | PASS |
| 303 of the repository's own programs against their x86linux builds; 28 more use refused words | PASS |
| `omc.exe` rebuilds itself byte for byte, and writes the same Linux program as the Linux compiler | PASS |
| 8 programs that differ, each for a reason in `tests/x86win/differs.txt` | see there |
| Windows 10, Windows 11, Windows Server; a real console window; symbolic links; antivirus | **NOT_RUN** |

The x86-64 compiler with this backend still grows from the 328-byte seed and rebuilds itself byte for byte.
