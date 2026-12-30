---
name: omegese-wire
description: "Implement and route Omegese Wire frames, Trinary Doctrine trits, signed 3-digit codebook messages, R45 Omegese, and bot-wire wake hygiene."
---

# Omegese Wire

Protocols, verification boundaries, and wake hygiene for Omega agent signaling and compact wire frames. Keep every status claim on the `omega-communication` claim ladder (`PROPOSED` / `IMPLEMENTED` / `EXERCISED` / `VERIFIED` / `QUALIFIED` / `MERGED` / `DEPLOYED`): host checks and Lean proofs do not establish hardware qualification or live deployment.

## Protocol map (2026-12-29)

| Component | Source path | Claim-ladder status | Scope and limits |
|---|---|---|---|
| T-002 Trinary Wake (`trit`) | `omega-mv` `tools/trit/` | `MERGED`, host-`VERIFIED` | Gate `tests/gates/omega-trinary.gate`. Legacy read/ack is Lean-proved (`TritSignal.lean`) + differential-checked; daily `--inspect`/`--signal`/`--consume` are host-tested (`test-daily.py`, `mutate-daily.py`), not Lean-proved. Not deployed/hardware-qualified. |
| T-002 Layered Codebook v1 | `omega-mv` `tools/codebook/` | `MERGED`, host-`VERIFIED` | Gate `tests/gates/omega-trinary.gate`. 50 data rows in `codebook.tsv`; `CodebookProof.lean` (0 `sorry`, 0 extra axioms) + `test.sh` + `mutate.sh`. |
| T-002 generation 3 words (r8/r9 rebuild) | `omega-mv` `tools/words/` `gen3.tsv` | `MERGED`, host-`VERIFIED` | Anchors `000`/`111`/`222`, 75 rows, one damaged digit always noticed. A rebuild from the design notes, not the lost candidate. `trit` reads signed `ocb3` lines that use these words where `DIR/codebook/gen3.tsv` exists; no folder has it yet, so live wakes use v1. |
| R45 Omegese Wire | `omega-mv` `train/aien-train/docs/omegese45/` | `MERGED`, `EXERCISED` | 41-row lexical vocabulary + deterministic `.om` translator (`en2goal`, `goal2en`, `rep2en`). Contract and translator suites run in `train/aien-train/tests/omegese45/`; Grace CPU receipts stay in `aien-train` `evidence/OMEGESE45/`. |
| Bot-Wire Wake Hygiene | `omega-mv` `si/harness/docs/WIRE.md`, `si/harness/rules/rules.txt` | `MERGED` (policy) | `trit` enforces no wake for `fyi` and, in the daily modes, `result`. The digest, review and pace rules are followed by agents, not enforced. |
| R45 `inst` words (`041-099`) | `omega-mv` `tools/inst/`, `tools/codebook/codebook-v2.tsv` | `MERGED`, host-`VERIFIED` | 50 words, bounded grammar, for outside agents that cannot read the record. Internal agents keep the Trinary Doctrine. |
| Gen 3 error-correcting words | `omega-mv` `tools/words/` `gen5.tsv` | `MERGED`, host-`VERIFIED` | 18 five-digit words at distance 3; one damaged digit is corrected and never yields a stop. Not switched on. |

For latent Neuralese envelopes (`LTP0`/`NL4`), see `skills/omega-communication/SKILL.md`: Neuralese envelopes are separate from Omegese Wire.

## 1. T-002 Trinary Wake (`tools/trit`)

Canonical trit semantics follow Trinary Doctrine v1.0 ([Zenodo 24287768](https://zenodo.org/records/24287768)), `omega-mv` `tools/trit/README.md`, and `omega-harness` `rules/rules.txt` (`rule trinary-daily-flow`):

- **silence**: nothing to do / no task.
- **`1`**: task / read unread work.
- **`2`**: stop (requests an authorized stop and reading its reason).
- **`0`**: **help** (sender needs help while still working; never stop, idle, or acknowledgement).

**Critical receipt distinction:** legacy `trit DIR --ack BOT TOKEN` prints `<bot> 0` as a local read/done receipt. Never forward legacy `--ack` output as help (`0`).

### Daily vs legacy CLI

```sh
# Current daily flow (Trinary Doctrine)
trit DIR --inspect BOT...       # emits "<bot> 1 <token>" for unread work; silence when quiet
trit DIR --signal BOT...        # as --inspect, but verified explicit help prints "<bot> 0 <token>"
trit DIR --consume BOT TOKEN    # advances cursor durably; no stdout, no next wake

# Legacy receipt-era interface (historical callers only)
trit DIR BOT...                 # emits "<bot> <1|2> <token>"
trit DIR --ack BOT TOKEN        # prints local receipt "<bot> 0", then next wake if any
```

- `--inspect` emits only inspection requests (`1`), even for signed stop records. It never grants runtime stop authority.
- In legacy read mode, `2` is emitted **only** for a MAC-verified, counter-valid `3xx` codebook emergency. Everything else that is not `fyi` (including plain `STOP` text, a `stop` tag, unsigned, tampered, wrong-key, wrong-recipient, stale, replayed, or legacy `ocb1:` lines) is demoted to `1`. There is no `--trust-unsigned`.

### Full-line signed format and replay/retarget rejection

`trit` reads `DIR/inbox/<bot>.md` (normal lane `n`) and `DIR/inbox/<bot>.emergency.md` (emergency lane `e`). Content lines begin with `YYYY-MM-DDT`; `fyi` lines never wake, nor do `result` lines in the daily modes.

- **Signed 6-field line:** `ts|from|to|tag|text|ref|ocb2:<cbsha>:<counter>:<digits>:<mac>`
- **MAC preimage:** `HMAC-SHA256(key, "ocb2|cbsha|counter|lane|ts|from|to|tag|text|ref|digits")`
- **Binding and key checks:** `lane` (`n` or `e`) comes from the file being read, never from the line; `to` must equal the receiving bot; key file `DIR/codebook/key` must have mode `& 077 == 0` and no `boards/` path segment; `DIR/codebook/codebook.tsv` must match `<cbsha>`.
- **Replay and ordering rejection:** per-sender counter file `DIR/inbox/<bot>.<sender>.ctr` stores `<counter> <ts>`. Verification requires strictly increasing `counter` (above both the stored counter and any earlier verified line from that sender in the same pass) and monotonic `ts >= last_ts`. Reading never mutates counters; `--ack`/`--consume` locks `DIR/inbox/<bot>.ctr.lock` (`flock LOCK_EX`), writes `.tmp`, `fsync`s, atomically renames (`renameat2`), and `fsync`s the directory.
- **Cursor integrity:** token format is `L<offset>:<sha256 of bytes 0..offset>` (`L` in `{n,e}`). Cursor file `DIR/inbox/<bot>[.emergency].md.cur` stores `<offset> <sha256>`. Any rewrite or truncation before `<offset>`, or a malformed/out-of-bounds token, is refused (exit 3) or resets the file to unread.
- **Emergency lane admission and quota:** sender must be `drake` or a slug with `DIR/inbox/<slug>.md` and a valid timestamp; at most 3 MAC-verified lines per sender per 60 minutes (counted once per `(sender, counter)`; unsigned, forged, or replayed lines consume no quota).
- **Authority limit:** the current shared HMAC key proves key possession, not individual sender identity, and counter ordering does not prove wall-clock freshness. Establish fresh sender identity and existing runtime authorization separately before stopping any process.

### Verification scope

- Build and host suite: `sh tools/trit/build.sh && sh tools/trit/test.sh` (gate: `tests/gates/run.sh trinary`).
- Lean 4 proof: `lean tools/trit/proof/TritSignal.lean` (0 `sorry`, 0 extra axioms) proves the legacy read/ack state machine and mirrors `trit.om` in `TritBin` for differential testing (`sh tools/trit/proof/difftest.sh`).
- Daily interface oracle: `python3 tools/trit/test-daily.py` and `python3 tools/trit/mutate-daily.py` independently sign fixtures and verify refusal of stop promotion, receipt leakage, next-wake leakage, and bypassed consumption. They are external test oracles (not runtime dependencies); the daily entry points are host-tested, not Lean-proved.

## 2. T-002 3-Digit Layered Codebook (`tools/codebook`)

### Landed v1 (`omega-mv` main)

Native OM-2 (`tools/codebook/codebook.om`, compiled directly into `tools/trit` by `tools/trit/build.sh` because OM-2 has no imports).

- **Wire format:** `(9xx)^k t`: `k >= 0` escape groups in `900..999` followed by one terminal group in `000..899`, every group exactly 3 decimal digits (1 tokenizer token each), concatenated with no separator. Fixed 3-digit width makes the encoding prefix-free and recursively extensible.
- **Transport:** rides only in the trailing `ocb2:<cbsha>:<counter>:<digits>:<mac>` field of a 6-field inbox line. Bot DMs stay a single bare trit. Legacy `ocb1:` lines never verify and are capped at trit `1`.
- **Codebook identity:** `tools/codebook/codebook.tsv` (`code<TAB>type<TAB>meaning`, types `r45 inst sig emerg`, `#` comments; 55 lines = 5 comment lines + 50 data rows). Its SHA-256 is the wire `<cbsha>` identity. Append-only evolution is checked by `codebook ext OLD NEW` (exits 0 with `ok <newsha>` if `NEW` is valid and starts with every byte of `OLD`, else `ERR notprefix` exit 6).
- **Landed v1 code ranges:**
  - `000`: `<pad>`
  - `001-040`: R45 lexical tokens (pinned to `aien-train/docs/omegese45/vocab.tsv` SHA-256)
  - `041-099`: reserved for R45 instruction ids
  - `1xx` signals: `100` `read-receipt`, `101` `task-waiting`
  - `3xx` emergencies: `300` `stop-now`, `301` `security`, `302` `data-loss`, `303` `disk-full`, `304` `build-broken`, `310` `power-OB`, `311` `power-LB`
  - `9xx`: recursive escape layers
- **Lean 4 proof:** `tools/codebook/proof/CodebookProof.lean` (0 `sorry`, 0 extra axioms) proves prefix-free encode/decode, `append_preserves`, `unverified_never_two`, `unsigned_demoted`, `stale_demoted`, and `badmac_demoted`.

```sh
sh tools/codebook/build.sh
printf '901.12 345\n' | build/codebook/codebook enc    # 901012345
printf '901012345\n'  | build/codebook/codebook dec    # 901.12 345
build/codebook/codebook sha tools/codebook/codebook.tsv
sh tools/codebook/test.sh && sh tools/codebook/mutate.sh
lean tools/codebook/proof/CodebookProof.lean
```

### Generation 3 words (`tools/words`, off until `DIR/codebook/gen3.tsv` is installed)

`gen3.tsv` (3, 6 or 9 digits, damage noticed) and `gen5.tsv` (5 digits, one damaged digit corrected), read by one program
with the anchors all-zeros stop, all-ones task, all-twos help. Read `tools/words/README.md` before use. Two rules hold in both:

- A damaged stop never reads as a stop. It wakes `1`, so the receiver inspects the durable record.
- Names are unique and unknown names are refused, never guessed.

`000` is padding in v1 and stop in generation 3. Never mix the tables or move live wakes to generation 3 silently.

## 3. R45 Omegese Wire (`train/aien-train/docs/omegese45/`)

R45 is a bounded, DFA-checked 41-row dialect for structured `mm`/`pair` job episodes (`CONTRACT.md`, `vocab.tsv`, `TRANSLATOR.md`). Status: `IMPLEMENTED` and `EXERCISED` on Grace CPU (receipts in `evidence/OMEGESE45/{contract,translator}/`).

- **Vocabulary and bounds:** fixed 41-row `vocab.tsv` (2188 bytes, 6 bits/id via `Ceiling[Log2[41]]`), DFA table `256 x 41 = 10496 B`, longest message `31` ids (`rep ok pair`), longest attained episode `175` ids, `MAXLEN = 176`.
- **Four frame types:**
  - `G` (goal): `goal mm|pair ... end`
  - `A` (action): `act job mm ... end | act refuse bound end`
  - `R` (result): `res ok|refused C'|fail C' end`
  - `P` (report): `rep ok mm|pair ... | rep refused C | rep fail C end`
- **Deterministic `.om` translator edges:** `en2goal`, `goal2en`, `rep2en`. Zero model calls on the translation path; MEASURED `<10 ms` wall time and `192 KB` RSS. Held-out accuracy: `38/45` raw (`84.44%`), `39/45` (`86.67%`, 0 wrong) with erratum. Exit codes: `20-23` (`en2goal`), `30-31` (`goal2en`/`rep2en`), `40-43` (contract).

### Choosing R45 vs Trinary Doctrine

- Use **Trinary Doctrine** (durable record + 1-digit wake) for daily agent coordination, task assignment, reviews, and multi-agent routing. Never strip task scope, authority, or evidence to shorten a signal.
- Use **R45 Omegese** when a bounded `mm`/`pair` pipeline needs deterministic, zero-model, DFA-checked structured frames (`goal`/`act`/`res`/`rep`) pinned to `vocab.tsv`.

## 4. Bot-Wire Wake Hygiene Rules

Active coordination rules from `rules/rules.txt` (`rule trinary-daily-flow`) and `docs/WIRE.md`:

1. **Durable record first, 1-digit wake second:** write task details once in the durable append-only record (sender, recipient, task/turn, bounded scope, authority, source/evidence refs). Send the wake trit only after the record exists. Reading is silent; no ack loops, polling turns, or agent heartbeats. Human communication remains plain, complete prose.
2. **Single shared rules digest (`RULES-DIGEST.md`):** post rule updates once as a no-wake note rather than fanning out inbox broadcasts to every bot (audit MEASURED `322/631 = 51%` of inbox traffic was rule announcements).
3. **Batch review wakes:** wake Reviewer once per finished revision. Re-reviews inspect deltas only. Minor wording edits wake nobody.
4. **Pace-gated non-urgent wakes:** hold non-urgent wakes when usage pace exceeds weekly allowance. Fail open: if the pace line is missing or more than 24 hours stale, wake normally.
5. **Inbox line discipline (`docs/WIRE.md` section 2):** 5-field unsigned lines (`ts|from|tag|text|ref`) or 6-field signed lines (`ts|from|to|tag|text|ref|ocb2:...`), with tags `task|turn|fail|fyi|result`. `fyi` and `result` never wake.

## 5. Instruction words (`tools/inst`, ids `041-099`)

- `inst (verb (object | modifier | number)*)+ end`, at most 31 words, three digits per word. `codebook-v2.tsv` is v1 byte for
  byte plus 50 rows, so its hash differs and v1 signatures are unaffected.
- For an outside agent that cannot read the record. Drake canceled it for internal bots on 2026-11-10; that still holds.
- The 2026-11-09 token measurements (`595 -> 233` over 17 messages) belong to the earlier word list. Do not cite them for this one.

## 6. Revisions

Hashes are not copied here. Read the files on canonical `omega-mv` `main`; `codebook sha FILE`, `words GEN check TAB` and
`inst check CB` print each table's id.
