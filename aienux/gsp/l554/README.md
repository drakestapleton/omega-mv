<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# L554 offline resource manager

This is a pure Omega resource manager running on a host or simulated RV64
CPU. It manages a single address space with 256 slots and 128 simulated
channels. The console and the queue share the same manager, including
Aienux's memory checks and channel allocator. The queued service accepts
commands from a test peer built with Aienux's existing message routines.

Everything runs offline. The freestanding image targets the **QEMU virt**
machine. The memory image targets the **Omega Immortal RTL testbench**.
Neither image belongs on a GPU. No test here accesses a physical device,
loads a GPU driver, changes boot state or qualifies firmware admission.

## Run from omega-mv

On Apple Silicon use the local seeded compiler at `~/.local/bin/omc`.
On AArch64 Linux the makefile defaults to `seed/out/omc`. The host checks
need no GPU and no network.

```sh
make -f gpu/tile/omgc.mk OUT_DIR=build/offline check-l554
d=build/offline/l554
"$d/sim.host" "$d/console.elf" --replay
```

Type the following commands, one per line. Numbers are unsigned decimal.

```text
alloc 7 0 12288
bind 7 1 512
free 7 1
unbind 7 1 128
bind 7 1 8
unbind 7 1 128
inspect 7 1
quit
```

The first allocation returns handle 1 for owner 7. Binding keeps the
allocation live, so the first free returns 1000023. The next binding
reuses slot 0 with key 256. Trying the old key 128 returns 1000044.
`inspect` shows the current key. Each invocation starts a fresh session.
The console accepts up to 4,096 lines with LF, CR or CRLF endings.
It rejects malformed commands and lines over 96 bytes. A line without
a newline in the first 4,096 bytes
hits the input bound. The interpreter's instruction budget still applies.

For binary replay, run the following from the same checkout.

```sh
d=build/offline/l554
"$d/sim.host" "$d/replay.elf" --replay < "$d/example.bin" > "$d/replies"
od -An -tu8 -v "$d/replies"
```

The first reply should be `0 1` for a successful reservation. The next
is `1000006 0` for an overlap. Run the complete Aienux loopback as follows.

```sh
"$d/trace.host" --queued > "$d/commands"
"$d/loopback.host" --send < "$d/commands" > "$d/frames"
"$d/sim.host" "$d/wire.elf" --replay < "$d/frames" > "$d/responses"
"$d/loopback.host" --recv < "$d/responses" > "$d/decoded"
cmp "$d/decoded" "$d/queue.expected"
```

## Aienux Stage C

```sh
make -f gpu/tile/omgc.mk OUT_DIR=build/offline check-l554-rpc
d=build/offline/l554
"$d/rpc_peer.host" --send > "$d/session"
"$d/sim.host" "$d/rpc.elf" --replay < "$d/session" > "$d/answers"
"$d/rpc_peer.host" --recv < "$d/answers"
```

The peer drives all 17 operations from Aienux's `rm`, `rmchan` and
`rmctl` builders through the actual seal and queue functions. It starts
at slot 62, wraps and drains one slot at a time. The receiver checks the
63 replies with `agpu_mq_get` and all nine `agpu_rm_check` operations.
An exit code from 1 through 63 identifies the first unexpected reply.

The server accepts one 4,096-byte element per request, at most 256 per
stream. A fresh sequence starts at one and continues across guest unload.
Version negotiation precedes static configuration. The six discovery
queries describe a synthetic, host-driven runlist and placeholder internal
handles 101 through 103. The 64 object slots are keyed by client and
handle. Parent, address space, group and context references stay live
until their dependants are gone. A channel gets a real reservation and
generation key from the same local manager as the console. An enabled
group needs promoted channels with compute children. Removing a compute
child or channel clears the schedule. Unload requires an empty table,
empty extent ledger and no occupied channel bits.

These operations model lifecycle and validation. Descriptor addresses are
numbers only. The service checks symbolic page ranges and relationships
without touching page tables, submitting compute or programming hardware.
The local profile requires user privilege, separate page-aligned backing
descriptors and 4 KiB fault buffers. The queue XOR covers the declared
length. ALLOC arguments beyond it receive structural checks, including
reserved fields. The protocol offers no authentication. Keep it local.

The tests include a bad checksum, nonzero tail, replay, truncation,
bad parent, duplicate handle, wrong owner, overlapping reservation,
premature schedule, busy unload, teardown and reuse. They also change an
ALLOC field outside the XOR and check the specific refusal.

## Two-way serial session

Run the Aienux peer and the freestanding service together on the local
QEMU virt machine. This target also exercises the console.

```sh
make -f gpu/tile/omgc.mk OUT_DIR=build/offline check-l554-uart
```

The peer's `--live` mode sends a single request on stdout. It reads and
validates one reply on stdin, copies the accepted bytes to file descriptor
2 and only then builds the next request. Redirect all three descriptors.
The test connects the peer to QEMU with two local named pipes. It checks
each side's exit code, compares the transcript with the host service and
passes it back through the receive checker. When the thirteenth reply
is wrong, the peer must send exactly thirteen requests and keep only
twelve replies.

The guest now reads the serial port. The QEMU loader supplies only a
little-endian byte budget between 0 and 1 MiB at `0x81fffff8`. Each
read waits for its requested bytes up to the remaining budget. At
zero the guest gets EOF. A silent peer can leave the guest waiting,
so keep an external timeout. To start an interactive console after
the test, run this from the repository root.

```sh
timeout --foreground 90 qemu-system-riscv64 -machine virt -cpu rv64 \
  -m 128M -smp 1 -nodefaults -nic none -nographic -bios none \
  -monitor none -serial stdio -no-reboot -kernel build/offline/l554/console.serial \
  -device loader,addr=0x81fffff8,data=1048576,data-len=8
```

Type `help`, press Return and try the commands above. QEMU may suppress
local echo. Type `quit` and press Return to stop. This UART is part of
the simulated computer. The test uses no physical serial port or GPU.

## Independent simulation

For the independent board and processor checks use the installed
`qemu-system-riscv64`, `timeout`, Verilator and a local Omega Immortal
checkout. Verilator builds the existing Verilog testbench as an independent
oracle. All firmware-side code comes from the same Omega sources.

```sh
make -f gpu/tile/omgc.mk OUT_DIR=build/offline check-l554-virt
make -f gpu/tile/omgc.mk OUT_DIR=build/offline \
  IMMORTAL="$HOME/workspace/omega-immortal" check-l554-rtl
```

The RTL reference is Omega Immortal
`f9a86aa09e94c07d081880ce596b25daeaf9d649`, files `rtl/rv64_om_core.v`
and `rtl/tb_rv64_om_core.v`. Check each guest's `.meta` file as well as
the simulator process status. The deliberate adjacency mutant must exit 11.
The duplicate request test must exit 5 after one valid reply. All other
programs must exit 0. Every run must have `trap_illegal=0`.

### Run the freestanding service

```sh
d=build/offline/l554
bytes=$(wc -c < "$d/wire.bin" | tr -d ' ')
timeout 15 qemu-system-riscv64 -machine virt -cpu rv64 -m 128M -smp 1 \
  -nodefaults -nic none -nographic -bios none -monitor none -serial stdio \
  -no-reboot -kernel "$d/wire.virt" \
  -device loader,file="$d/wire.bin",addr=0x82000000,force-raw=on \
  -device loader,addr=0x81fffff8,data="$bytes",data-len=8 \
  </dev/null > "$d/virt-replies"
cmp "$d/virt-replies" "$d/wire.expected"
```

The board reads a finite request buffer and writes replies on its emulated
UART. The executable segment starts at the base of guest RAM. In the RTL
testbench the CPU resets at zero, reads a buffer packed into the memory
image and uses the existing testbench write and exit calls. The QEMU and
interpreter input limit is 1 MiB. The RTL input limit is 256 KiB. Without
`--replay`, the Omega interpreter refuses stdin and keeps its original
five-million-step limit. Replay permits up to 100 million steps and checks
each read destination against guest stack memory.

## What the tests establish

* `scalar` compares the original range predicate with a distance calculation
  on 4,096 combinations of small and near-maximum unsigned integers. It
  also checks owner and pin policy. The Linux ELF must match the pinned
  compiler's scalar output.
* `manager` runs the same self-test on all four paths. It compares valid
  allocations against Aienux's independent `overlap` routine. The final
  checks force handle and channel generation exhaustion without wrapping.
* `replay` processes a 13-request example and a 1,054-request capacity test.
  `trace.host --stress --expect` generates the expected replies without
  calling the manager. The test fills both channel bitmap words, frees
  slot 64, reuses it, rejects the old key and drains every live object.
* `console` reads commands and prints replies in the RV64 guest. Its entire
  transcript must match `trace.host --prompt --expect`.
* `queue` exercises both rings with 329 requests. It checks backpressure,
  ordering, duplicate refusal, cross-owner operations and drain-before-reset.
* `wire` runs the same queue through the Aienux frame codec. The host uses
  `agpu_rpc_seal`, `agpu_mq_put` and `agpu_mq_get`. It starts at slot 62 of
  a 63-slot queue so the first record crosses the wrap point. The peer
  drains each external slot immediately. The separate internal rings are
  deliberately filled. Changed frames and replayed sequence numbers fail.

The tests compare bytes and exit codes. They do not prove universal
equivalence, authenticate a caller or model GPU execution.

## Interfaces

Records are little-endian unsigned 64-bit words. The flat streams accept
up to 2,097,152 records. Process exit 2 signals a partial record, 3 an I/O
error and 4 excess input. Previously emitted replies remain available.

### Address space

`ranges` takes `startA lengthA startB lengthB` and returns one word.
An empty range yields 0 even if the other endpoint overflows. Otherwise
an overflowing endpoint yields 1. Two nonempty half-open ranges intersect
only when they share a byte.

`replay` takes `op owner a b` and returns `status value`. Operations 0
and 4 reserve address `a` with size `b` using the default or uncached
request flag. Operations 1, 2 and 3 pin, unpin or release handle `a` and
require `b = 0`. Failed operations return a zero value. The owner is
supplied by the test. No device pages or cache policies are changed.

The implementation calls [Aienux allocation policy](../../gpu/units/memchk.om),
then checks each live extent with `ranges`. Release moves the tail slot
with its handle, owner, pin count and channel binding. Memory handles never repeat. Codes
1000020 through 1000025 identify invalid owner, pin limit, unpin at zero,
still pinned, handle exhaustion and unknown handle respectively. Invalid
operations return 1000099.

### Channel lifetime

* Operation 5 binds memory handle `a` to a channel with `b` ring entries.
  The [Aienux channel routines](../../gpu/units/rmarg.om) validate the
  parameters and choose the lowest available ID. The local profile allows
  128 channels and one binding per extent. The ring needs eight bytes
  per entry, rounded up to a 4 KiB boundary, then two 4 KiB pages for
  USERD and error state. Entry counts are powers of two from 8 to 65,536.
* The low seven bits of a nonzero key contain the channel ID. The upper
  bits hold a monotonically increasing generation. Operation 6 takes
  handle `a` and the full key `b`. It releases the channel while leaving
  explicit pins alone. Operation 7 takes the handle and zero. It returns
  the current key or zero for an unbound handle.
* Codes 1000040 through 1000046 report an existing binding, invalid channel
  parameters, insufficient space, full bitmap, stale key, exhausted
  generation and inconsistent release respectively. The bitmap changes
  only on success.

The resource manager tracks these relationships in memory. The console
never maps pages, rings a doorbell or launches GPU work.

### Channel key check

`make -f gpu/tile/omgc.mk OUT_DIR=build/offline check-l554-proof` rebuilds
the [Evidentia proof](../../../proofs/l554/channel.evp) and compares it
with the checked-in OMEV02 bytes. It uses the local `evidentia_store` and
`evidentia_kernel_v2` with the [induction and arithmetic sources](../../../proofs/evidentia/specs/native)
in this checkout. Set `L5_EV_DIR` to select another Evidentia checkout.
The build checks both declaration roots, the final theorem's type and
the zero-axiom requirement with either source.

`L554.distinctChannelKeys` proves that a key in one generation differs
from every key at or beyond the next generation's base over natural
numbers. For this manager, `base` is the current generation times 128,
`stride` is 128, and `room` is 127 minus the current channel ID.
`later` includes any skipped generations and the later slot. The proof
requires the slot to be strictly below the stride. The kernel rejects a
weaker premise allowing equality. In the executable, `claim_channel`
checks that the ID fits seven bits and refuses to increment the last
representable generation. The RV64 test catches a weakened overflow
guard at exit 35. The natural-number proof does not verify the compiler,
the bit operations or the entire manager.

### Queued commands

`queue` takes `tag owner a b` and returns `status ticket value`. The
simulation serializes all operations. Each of the two 32-entry rings
uses monotonically increasing counters. Only completed records advance
their counters.

* `250 1 0 0` starts protocol version 1 or resets it when both rings and
  the address space are empty. It returns the last submitted ticket and
  new epoch. Tickets and handles remain monotonic across resets.
* For a submission, pack a consecutive ticket starting at 1 in the
  upper 56 bits of `tag` and a replay operation in the low byte.
* `251 0 0 0` returns the last submitted ticket and live object count.
* `252 0 0 0` executes one command only when completion space is available.
* `253 0 0 0` collects the oldest result, including operation errors.

Codes 1000030 through 1000037 denote startup required, out-of-order ticket,
command ring full, no record, completion ring full, busy reset, exhausted
epoch and inconsistent completion ticket.

### Aienux loopback

`wire` accepts only the local four-byte function label `L554`. A record is
an 80-byte Aienux envelope and a 32-byte queue request or 24-byte reply.
Only occupied bytes cross the pipe. The host reconstructs the ring slots.
Frame sequence numbers start at 1 and include controls. The service checks
the shape, checksum, tag and both sequence fields before dispatch. A bad
request exits 5. The limit is 8,192 frames. The checksum detects transmission
errors and provides no authentication. These exchanges use synthetic local
commands and establish no NVIDIA RPC or boot compatibility.

## Provenance

The body of `ranges` is unchanged from Aienux
`5ff3b30a5b0cec7010702a036461cdf5e8646db4`, path
`spikes/gsp-L554-offline/ranges.om`. The original experiment reconstructed
one routine at offset 0x28. Its startup trace stopped at an unresolved
device read. No simulated register value is supplied for that read.
The memory manager, queue and test protocol are independent designs.
See [the unit ledger](../../units.tsv) and [compiler notes](../../../gpu/tile/OMGC.md).
