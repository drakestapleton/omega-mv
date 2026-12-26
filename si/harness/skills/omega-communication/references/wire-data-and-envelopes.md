# Omega Communication: Semantic Needs, Envelopes & Wire Data (2026-10-28 to 2026-11-19)

## Semantic needs and wire data

When designing state communication, follow the canonical contract in `spec/semantic-communication.md` at the chosen omega-mv revision. The receiver declares the operation, relevant objects/types/time and required evidence/uncertainty. The projection carries values and provenance, not write authority. A delta must reconstruct the same state as the fresh projection, and invalidation is required after scope/authority changes. Do not generalize host-only or in-process evidence into network, kernel or GPU support beyond what that specification claims.

Every serialized format needs field order, width, signedness, endianness, ranges, versioning, canonicalization and rejection behavior. Test boundaries and malformed or truncated input.

### Neuralese envelopes and decoded proposals

Keep Omega's name. The Neuralese supplement from omega-mv #919 is on main: it was
merged by train r1 [#971](https://github.com/aien-dev/omega-mv/pull/971) as
`f56a372aec4909f0601bb4f74ce07b066dd54cf2` (head `9a173940` unchanged).
`neuralese/README.md` distinguishes the PROPOSED learned envelope/experiment
from the IMPLEMENTED / EXERCISED host-only fixed codebook.

- Require immutable producer model/artifact and decoder identities, compatible
  representation layer/version, dimension/shape, dtype, canonical byte encoding,
  byte order, framing bound and checksum. A non-model fixture must identify
  itself as non-model. Same shape does not make models or decoders interchangeable.
- A checksum authenticates nobody and conveys no execution authority. Keep task
  context bindings where applicable; unknown identity pairs or malformed data
  must be refused before any output is executed.
- Retain envelope bytes, the exact decoded explicit Omega artifact, compiler
  identity and receiver policy/acceptance evidence. Decoded output re-enters the
  ordinary checked path with normal contracts, effects and capabilities; it gets
  no privileged execution. The current pure codebook is not a general native
  capability sandbox or effectful executor.
- Report bounded validator/codebook results separately from learned-producer
  results. No model was run for this supplement; learned reasoning, compression
  benefits, model interoperability, GPU qualification and deployment are not
  established by the host codebook's passing cases.

For the canonical LTP0/NL4 lanes (all source dependencies merged), distinguish
the following explicitly:

- LTP0 structural/template conformance, merged as
  [protocols #71](https://github.com/aien-dev/aien-protocols-mv/pull/71) squash
  `703eb1b2fdf72cc03ef9851957d70054957e01fe` (its `specs/latent-payload/validator.om`
  is byte-identical to the reviewed source `6fb728a14781eb4e5262ffbdc9c2e6be64974f36`,
  sha256 `e85d1748...b003`), is not a signed producer MJR1 output/consumer CONTENT
  admission, atomic durable reservation or capability. Its SPEC status stays
  PROPOSED for endpoint adoption and model communication.
  Field101 is a producer-node effect class, never receiver authorization.
- NL4 source `09b1394fe68287eaa10b0d90cf07a9dd00e6cb60` (omega-mv #922, merged by
  train #971 squash `f56a372aec4909f0601bb4f74ce07b066dd54cf2`) executes only closed
  pure uint increment/double/identity after receiver-owned typed expectation.
  The actual result is HOST_SYNTHETIC:63/63 native cases, including 24 positive
  executions, 27 refusals, 9 killed mutants, two ordinary contract traps and one
  independent sixteen-payload codec oracle. Inherited #919 cases separately 54/54.
  Rerun 2026-10-31 at omega-mv main `91c83438daec0bdb88bf5c077cae10f3d15d365d`
  with omc sha256 `2aec185d4ed6d7a6a5779ed656b4e56904742bde5551b02893fb5f73916ad8d5`:
  `OM2GATE PASS cases=63 pass=63`; an appended byte in the `f32-double0`
  expected fixture gives `OM2GATE FAIL cases=63 pass=62 fail=1` (exit 1).
- Preserve raw frame/context/request, exact source/compiler hashes, result channel
  and exit. `NL4R1 decision op lhs rhs rank dim0 dim1 elements effects result`
  has decision0 only for an executed success on stdout. A nonzero refusal is
  stderr, stdout empty, every other numeric field zero. Do not count that as an
  executed task success or an authorized production receipt.
- A local expected capability reference or SHA256 checksum grants nothing.
  Actual native gateway/reservation bindings remain owner proposals AEGIS #79
  and protocols #70; production authority, durable replay, signed MJB/MJR relation
  and effectful execution are NOT_RUN.
- The independent experiment preregistration is design freeze
  `8ee0a494bf73230c9d37647eb3caea792298fa8d`, published by
  [benchmarks #56](https://github.com/aien-dev/benchmarks-mv/pull/56), merged as
  `b1cefe485099f8c7092055274b1844edcb02726f`. Public sixteen-case toy/
  deterministic codec controls are not the secret held-out campaign and are
  not independent statistical trials. Preserve failures and refusal channels.
  Use NL6's independent request/result replay; producer-reported scores are not
  acceptance evidence. Never tune on a held-out result then call it preregistered.
  At that merge, `native/neuralese/nl4-independent.json` records an independent
  rebuild of NL4 source 09b1394 and actual success/refusal replay: exact raw
  channels match, success exit 0 with result 3 recomputed by `score.om`,
  foreign-tenant exit 20 with empty stdout and zero-residue refusal on stderr;
  both checker exits 0. These are HOST_SYNTHETIC boundary checks, not a learned
  campaign (NOT_RUN) or physical GB10 qualification (BLOCKED).

### Omegese Wire and Trinary Doctrine (2026-11-19)

For agent wake signaling, signed codebook frames, compact R45 lexical messages,
and bot-wire wake hygiene, load `skills/omegese-wire/SKILL.md`. Keep these four
wire tracks distinct on the claim ladder and never conflate them with Neuralese
(`LTP0`/`NL4`) above:

- **T-002 Trinary Wake (`omega-mv` `tools/trit/`) and Layered Codebook v1
  (`omega-mv` `tools/codebook/`)**: `MERGED` on `omega-mv` main (inspected at
  `e703c1b78d85034931904b657bece99e4bc2935e`) and host-`VERIFIED` via
  `tests/gates/omega-trinary.gate`. Trit semantics follow Trinary Doctrine v1.0
  (silence = quiet, `1` = task/inspect, `2` = authorized stop request, `0` =
  help; never forward legacy `--ack` `0` receipts as help). `ocb2:` lines carry
  full-line HMAC-SHA256 over the 6-field inbox record, lane, `codebook.tsv`
  SHA-256 (`d2942e9f3c014781f38bc33054e117fef70c52941ad11beeb6f68c89cdac21fb`,
  50 data rows), and strictly increasing per-sender counter. `TritSignal.lean`
  proves legacy read/ack and `CodebookProof.lean` proves v1 prefix-free/demotion
  invariants; daily `--inspect`/`--consume` are host-tested (`test-daily.py`,
  `mutate-daily.py`), not Lean-proved. Separate the landed v1 `codebook.tsv`
  from the unlanded r8/r9 review candidate (`EXERCISED`, not `MERGED`).
- **R45 Omegese Wire (`aien-train` `docs/omegese45/`)**: `IMPLEMENTED` and
  `EXERCISED` on Grace CPU (`vocab.tsv` SHA-256
  `c1d7e15466e6585a776314c5c05f35466b2697d9631ad2e11c7918a434a4c18d`, 41 rows;
  frames `G`/`A`/`R`/`P`; deterministic `.om` translator `en2goal`/`goal2en`/
  `rep2en`). Distinct from Trinary Doctrine's durable-record + 1-trit wake flow.
- **Neuralese (`LTP0`/`NL4`, above)**: latent/model-bound envelopes decoded into
  checked Omega operations; separate from Omegese Wire signaling and R45 frames.
- **Open `PROPOSED` tracks**: R45 `inst` slots `041-099` (DRA-504, canceled for
  internal bots on 2026-11-10 in favor of Trinary Doctrine) and the Gen 3
  error-resistant ternary codebook (5-digit `{00000,11111,22222}` vs 3-digit
  `{000,111,222}` Hamming bounds). Neither is implemented or landed.

### Native GPU realization records (2026-10-28)

The canonical consumer integration is [CUDApp #169](https://github.com/aien-dev/CUDApp/pull/169),
merged as `c6977b4906229fe83f41103b7eff65b64a0986d6` from reviewed
`7a354dbda9eddd405610fdcabf4fc4e24c1a0f47`. Its
[host acceptance receipt](https://github.com/aien-dev/CUDApp/pull/169#issuecomment-6476381404)
records 52 host targets, 23 runtime controls, byte-identical regeneration of 37
production roots and the direct-hardware GPU gate. This is source integration and host evidence,
not GPU execution, independently accepted candidate qualification or full-model evidence.
Production native resolution remains `NULL` with record count zero.
Its records have different roles:

- **Quant semantic declaration vs physical preparation request:** [QSCHEMA-1 source
  `fe25929ce71b11703eafa72395df2dd495aa61f2`](https://github.com/aien-dev/CUDApp/blob/fe25929ce71b11703eafa72395df2dd495aa61f2/docs/models/QUANT.md)
  separates these identities. Successful parsing does not establish executable repack
  capability: execution must call `quant_check` (`om/quant/quant.om`), and host repack success
  still neither admits nor qualifies a GPU realization. The FNV values are lookup indexes, not
  content digests or authentication; compare canonical fieldwise bytes, never raw struct padding,
  and bind actual weight/scale content independently by SHA-256. A physical arithmetic contract
  such as the folded E4M3 scale (word 40, layout 3 only) leaves the semantic prefix unchanged and
  cannot redefine the original tensor's semantic contract.
- **Realization identity vs qualification:** [component source
  `8bfc7083cb2a90506816f92f6854c829e5bf20ac`](https://github.com/aien-dev/CUDApp/blob/8bfc7083cb2a90506816f92f6854c829e5bf20ac/om/components/README.md)
  binds semantic, compiler, encoder, instruction-specification, code, launch and lineage
  identities. Compatibility matching is not qualification inheritance. Launch digests
  must bind the actual admitted parameter ABI, constant-bank and address-free QMD
  templates, not an independently valid but unrelated manifest.
- **Portable artifact vs resident object:** [cache production source
  `693464cfcff678a9278fe4586f8a24b07ce45fb2`](https://github.com/aien-dev/CUDApp/tree/693464cfcff678a9278fe4586f8a24b07ce45fb2/om/cache)
  separates content identity from session generation, residency and live references.
  A device address is not a portable cache key. A timeout is not evidence that a
  recorded or in-flight reference can be freed.
- **Kernel vs complete operation:** [selector #57](https://github.com/aien-dev/CUDApp/issues/57)
  and [indexed MoE #159](https://github.com/aien-dev/CUDApp/issues/159) require the
  complete workload and routing contract. Matching two kernel hashes does not bind
  router, gather/scatter, shared-expert or reduction-order semantics. An opaque digest
  is useful only when its canonical preimage and validator are specified.

An ordinary record containing `qualified=true`, a descriptive qualification string,
or nonzero digest fields is not an independently accepted receipt. Keep synthetic host
fixtures out of production admission. Record implementation, host execution, consumer
binding, chip qualification and complete-model qualification separately; production
selection stays refused or on the qualified incumbent when any required proof is absent.
The individual source pins above identify their measured contract revisions; their
pending wording must not override the merged integration status of #169. Conversely,
merged source must not promote synthetic host evidence into hardware qualification.
The [capacity repair #173](https://github.com/aien-dev/CUDApp/pull/173) and
[command-lifetime repair #174](https://github.com/aien-dev/CUDApp/pull/174) landed on
CUDApp main as separate commits rather than through their own PRs (both closed
2026-10-29): `8717565d5936b1631a07b6a89d480577edc9b4a3` (command-list lifetime race
and host-acceptance repair, [#179](https://github.com/aien-dev/CUDApp/pull/179)) and
its child `a25fb9f1129bf2d49baba19fa71646a784569d5d` (capacity defects and
clean-output build). Checked 2026-10-30 with `git diff`: across the 14 files #173
changed from `c6977b49`, `a25fb9f1` matches #173's final head
`ca441c5a92f5a951a67de00aeddae0e077f10216` except
`tests/test_omega_gpu_session_platform.c`, whose only difference is #179's change;
`a25fb9f1` adds further capacity and clean-output fixes. #173's host contract stands:
instruction-slot exhaustion must refuse with result 2 instead of reaching a
branch-patch or tail-store bounds trap (103); actual `nv_staged` recomposition
must refuse without changing caller code. Reset the generated adapter's failure
sentinel before every invocation, including repeated calls and recovery: a prior
success must not mask a later omitted status write. Missing-status call-one,
call-two and recovery mutants each fail with status 1. Landing on main is source
integration with host evidence, not device or full-model qualification.
The independent [consumer recovery #924](https://github.com/aien-dev/omega-mv/pull/924)
preserves the original staged source/index and remains a draft. Its host acceptance
at `cafb7be0` retains canonical weak-identity archive members in Visor machine tests
and stages before tensor mutation runners. Numeric CPU/GB10-host models, program
FP32/realization/identity, tensor/store/ASan/mutants and Visor host controls pass
against the reviewed #169 source `7a354dbda9eddd405610fdcabf4fc4e24c1a0f47`.
Manifest provenance/refusal mutants also pass on the synthetic chip-run seam.
This is exercised old-pin consumer compatibility, not acceptance of the main
`a25fb9f1` consumer or a physical inference run.

The existing 35B Core consumer follow-through is tracked in
[Core MV #797](https://github.com/aien-dev/aien-sovereign-core-mv/issues/797).
Its canonical GPU identity must describe `libcudapp.a` and the authenticated
CUDApp source; `libomega_gpu.a` is a separately authenticated Omega CPU/evidence
companion with ABI status `none`, never a fabricated GPU ABI pass. Require
independent source/target/compiler digest records for both link inputs, the
canonical archive alone to satisfy GPU layout/symbol checks, and refusal of
GPU API symbols supplied by the companion.

Authenticate the source checker's commit, root tree, tools tree and blob before
executing a private copy. A checker that only validates itself after execution
does not authenticate its bootstrap. Corrupt-object controls must refuse before
the poisoned checker writes its marker. Rehash private link snapshots against
the admitted independent digests; regenerated stage checksum files alone must
not bless a substituted archive.

Optional FP8/MoE/prefill callers
must derive availability from the admitted canonical archive, not retired
Omega-local header presence or a prebuilt override. Persistent KV namespaces
must bind both actual archives, both sources, both targets and the clean engine
commit using length-framed, domain-separated hashing. Keep the existing bounded
KV format: the explicit `v2:` identity must reject old single-archive namespaces,
not extend the field limit to fit concatenated hashes. Host ABI/refusal, tiny
host-engine HTTP, and persistence controls remain host evidence, not a physical
35B candidate qualification.
The engine build stamp must invalidate on tracked source and outside-crate changes,
not only HEAD/index changes. Use read-only Git status, require an actually Fresh
no-op Cargo build, and make a watcher-removed private mutant reproduce stale-clean
metadata. Accidental always-rerunning build scripts do not prove source tracking.

The canonical archive must be compiled from the authenticated CUDApp tree only.
A parent `make PHYSICS_DIR=<physics>` reaches a nested CUDApp make through
`MAKEFLAGS` and overrides `PHYSICS_DIR ?= .`, silently compiling physics'
`nvrm.c`, `nvrm.h` and `m16_native.c` into an archive attributed to the CUDApp
revision. At CUDApp `7a354dbd` the clean stage is `353b1131…`; the inherited
variant is `cf95a6a7…`, the digest first recorded for #924/#798, which is
therefore not CUDApp's archive. Build the stage under a cleared environment with
`PHYSICS_DIR=.`, and keep a control that stages under a hostile inherited
`PHYSICS_DIR`, `CFLAGS` and `CUDAPP_ENCODER` and requires identical bytes.
Compare a consumer-built archive against an independent restage before
recording any lock line.

Status vocabulary for the 35B consumer chain: capacity
[#173](https://github.com/aien-dev/CUDApp/pull/173), command-lifetime
[#174](https://github.com/aien-dev/CUDApp/pull/174) and shape/MoE runner
[#175](https://github.com/aien-dev/CUDApp/pull/175) are on CUDApp main
(`8717565d` via #179, then `a25fb9f1`): merged source with host evidence, not
device-qualified. Historical: before 2026-10-29 they were `EXERCISED_HOST_UNMERGED`
and a local merge of their heads was recorded as a separate combined host candidate;
cite main commits now, not that candidate. The x86 dependency has landed (below);
[#924](https://github.com/aien-dev/omega-mv/pull/924),
[CUDApp #97](https://github.com/aien-dev/CUDApp/pull/97) and
[Core MV #797](https://github.com/aien-dev/aien-sovereign-core-mv/issues/797) remain pending.

Shape-aware selection and grouped MoE acceptance must cover the actual recorded owner,
not just a selector fixture. The complete ordered operation binds every relevant
router, gather, expert, shared-expert, activation and combine occurrence, including
all chunks before any queue commit. Version2 nested code/launch series belong to the
single existing [MoE closure owner at `4aef070`](https://github.com/aien-dev/CUDApp/blob/4aef070f207f849e1672103e9edd0be21600e1a3/native/learn53/moe-closure.om),
not a second qualification registry. Observe the mode-final emitted QMD, active
argument/driver-bank bytes and resolved options consumed unchanged by submission;
raw retained QMD storage before mode preparation is insufficient. Refusal resets
the unsubmitted list without fallback. The approved joint qualification subject
is distinct from the live operation-instance digest. Actual-owner host controls,
protected evaluator execution, independent numerical/model-quality/full-cost results,
physical paired large-M/grouped runs and full-model qualification are separate claims.
Absent physical evidence remains NOT_RUN.
The standalone grouped host runner compatibility repair was
[draft #175 at `491da3c`](https://github.com/aien-dev/CUDApp/pull/175); #175 was closed
because the runner repair is on main in #179 (`8717565d`).
It compiles the included incumbent graph with the production GNU11 dialect while
retaining strict C11 for the generated native caller. Its reproduced strict-C11
`strnlen` build failure and repaired index/admission/refusal/mutant PASS are host
runner evidence only, not a new runtime implementation or device result.

For the existing Q36 35B candidate, freeze Core/Omega/CUDApp source and executable
identities, generated-unit/archive hashes, model/config/tokenizer/weight/scale
content identities, workload and exact command/environment. Reliability repairs
#173 and #174 (now on main, above) precede candidate qualification. Require correctness, memory, speed,
reliability, recovery and neighboring-process evidence against that same manifest.
NVIDIA kernel-driver replacement is policy (Drake, 2026-10-30; CUDApp#200 merged `e7cc7d69`):
Aien's own driver replaces `nvidia.ko`/`nvidia-uvm.ko` (aien-gpu `ec9d6d76`,
omega-gpu-driver `07781415`, aienux#441 merged `4c25c6ce`; IMPLEMENTED, hardware NOT_RUN). The current path
still uses Linux RM/UVM device nodes, ioctls and mappings through the versioned
580.173.02 interface headers. Record actual kernel-driver and firmware dependencies
separately. No userspace direct-hardware GPU result proves kernel-driver independence or
drop-in compatibility, and a replacement must be qualified before any cutover.
Do not infer that the canonical #169 archive includes an independent-driver
adapter: it does not. The separate Compute ABI 1 adapter is
[CUDApp draft #97](https://github.com/aien-dev/CUDApp/pull/97), whose observed
remote head is `7036170b`; local discovery snapshot `03eb155d` is not that head.
Its tracked UAPI header is `third_party/aien-gpu-abi1/aien_gpu_uapi.h`, with
`src/omega_gpu_platform_aien.c`. Its `/dev/aien-gpu` selection and simulated
host controls are not hardware qualification or production activation. Keep
the standalone private driver, this adapter branch, and the separate public
Omega driver bootstrap experiments as distinct source/evidence subjects.

The x86 compiler [omega-mv #923](https://github.com/aien-dev/omega-mv/pull/923) merged at
`bf54b19fa590e8ae925c0e80815516dbf41e7326`; the x86 binding landed as
[omega-bridge #40](https://github.com/aien-dev/omega-bridge/pull/40) (`ed420fcb`, superseding
closed #37), and [guide #116](https://github.com/aien-dev/omega-harness/pull/116) merged at
`515f15b1`. omega-mv `docs/X86-LINUX.md` is still DRAFT with native x86 NOT_RUN;
emulated boundary checks are not native x86 execution. None of these changes the
production resolver defaults or authorizes GPU execution or production activation.
Device and full-model execution for this chain remain NOT_RUN.
