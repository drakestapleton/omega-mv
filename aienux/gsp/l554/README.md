# L554 offline resource manager

This is a pure Omega resource manager running on a host or simulated RV64
CPU. It manages a single address space with 256 slots, ownership, pin
counts, release and handle exhaustion. A queued service accepts commands
from a test peer built with Aienux's existing message routines.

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
The other programs must exit 0 with `trap_illegal=0`.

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
  checks force handle exhaustion without wrapping.
* `replay` processes a 13-request example and a 535-request capacity test.
  `trace.host --stress --expect` generates the expected replies without
  calling the manager.
* `queue` exercises both rings with 222 requests. It checks backpressure,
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

`replay` takes `op owner a b` and returns `status handle`. Operations 0
and 4 reserve address `a` with size `b` using the default or uncached
request flag. Operations 1, 2 and 3 pin, unpin or release handle `a` and
require `b = 0`. Failed operations return a zero handle. The owner is
supplied by the test. No device pages or cache policies are changed.

The implementation calls [Aienux allocation policy](../../gpu/units/memchk.om),
then checks each live extent with `ranges`. Release moves the tail slot
with its handle, owner and pin count. Issued IDs never repeat. Codes
1000020 through 1000025 identify invalid owner, pin limit, unpin at zero,
still pinned, handle exhaustion and unknown handle respectively. Invalid
operations return 1000099.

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
