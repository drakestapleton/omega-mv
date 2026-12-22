<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# OMK-L reference

All numbers below are unsigned and little endian except where stated. These are experimental formats. Keep the paired sources for reproducibility.

## Source language

One statement per line. An unquoted `#` starts a comment. An identifier starts with A to Z, a to z or underscore, followed by those characters or digits, up to 63 bytes. Bindings are unique. The source forms are

| Statement | Effect |
| --- | --- |
| `let word "Art"` | Define a zero-argument byte sequence |
| `def pair 2 $1 "=" $2 "\n"` | Define a rule with two required slots |
| `say pair "type" word` | Emit one call with two arguments |
| `say pair "type" +2 "A" "rt"` | Supply two terms as one argument |
| `say @256 @10` | Use definition 256, then byte 10 if definition 256 has no slots |
| `ask page indexRow` | Request each call of one form rendered with another of the same arity |

A call consumes the next N terms in prefix order. A rule can call earlier rules, reuse an argument or reorder arguments. It must use every declared slot at least once. A string is a sequence of bytes with escapes `\\`, `\"`, `\n`, `\r`, `\t` and `\xHH`. Use `""` for an empty value. A declaration cannot follow a message. An `ask` is the sole message in `send` or `speak`. Names are discarded when compiled. `source` writes canonical names and numeric references.

## Programs and packets

OMKL01 has a 16-byte header. Bytes 0 to 5 contain the ASCII magic. Offset 6 is a u16 definition count. Offset 8 is a u32 complete program length. Offset 12 is a u32 FNV-1a checksum over bytes 0 to 11 and the entire body. Each definition starts with the shortest unsigned LEB128 encoding of `9 * body_bytes + arity` followed by its nonempty body. Arity ranges from 0 to 8. The remaining bytes are the main sequence. An empty main sequence is a basis.

| First byte | Meaning |
| --- | --- |
| 0 to 127 | Call definition 256 plus this byte |
| 128 to 191 | Call definition `384 + 256 * (byte - 128) + next_byte` |
| 192 to 222 | Copy the next `byte - 191` literal bytes |
| 223 | Copy a u32 length of 32 or more, followed by those bytes |
| 224 to 231 | Slot 1 to 8 |
| 232 | Empty string |
| 233 to 254 | Group the next 2 to 23 terms |
| 255 | Group a u16 count of 24 to 65,535 terms |

OMKS01 replaces the fourth byte of the program header with S and omits all definitions. The length and checksum describe the original OMKL01 including the basis. Concatenate the basis and packet before `join`. A matching number of definitions alone is insufficient.

## Operations

`omkl` reads stdin and writes stdout. All errors have a nonzero status.

| Command | Input and result |
| --- | --- |
| `build`, `teach`, `send` | Compile source to a program, just its basis, or a packet |
| `basis`, `packet` | Split an existing program |
| `speak`, `extend` | Compiled basis followed by source. Use numeric IDs for previous definitions. Produce a packet or an extended program |
| `join` | Compiled basis followed by a packet or reply, producing a checked program |
| `source`, `stats`, `lex` | Disassemble, report sizes, or show expansions of short constant definitions |
| `run`, `size`, `slice START LENGTH`, `count PATTERN` | Render, get expanded length, read a zero-based byte interval, or count overlapping byte matches |
| `calls ID`, `only ID`, `field ID SLOT` | Count or retain top-level calls, or retain one one-based argument per matching call |
| `rewrite A B` | Replace each top-level call to A with a call to B of equal arity |
| `prune`, `local` | Remove unreachable definitions or resolve stored content into the flat receiver subset |
| `parse`, `record` | Read a basis followed by arbitrary bytes. Emit an exactly reversible program |
| `learn LIMIT` | Learn up to LIMIT ordered Re-Pair motifs from raw input |
| `lift`, `lower` | Import or export original OMK01 |
| `lift2`, `lower2` | Import or export one experimental OMK02 member |
| `pack`, `unpack`, `sections` | Build an indexed OMKL02, recover OMKL01, or inspect its directory |
| `pick ID` | Use seekable OMKL02 stdin to extract calls to a nonconstant definition |
| `answer REQUEST` | Use a shared basis and an OMKQ01 request file to return an OMKR01 packet |
| `respond FORMS` | Match a two-rule basis file against a seekable archive. Produce an independent OMKL01 program with the second rule and literal values |

`parse` uses dynamic programming to reduce instruction size for the candidate literals, dictionary words and recognized flat forms. `record` prefers recognized records and then encodes values within their slots. An inverse rule uses the first exact following delimiter. This is a bounded search. Neither the parser nor greedy Re-Pair claims a global optimum for the entropy-coded result.

Legacy exports preserve the rendered bytes within their limits. A legacy pair grammar cannot preserve parameterized rules as such. OMK01 has no checksum. The importer can reject structural errors but cannot recognize every valid change in content.

## Indexed archives

OMKL02 begins with a copy of the original program header with the last magic byte set to 2. Then four u32 fields hold archive length, directory entry count, archive checksum and directory checksum. Each 24-byte entry holds a u16 section ID, a u16 method, then u32 count, plain length, stored length, plain checksum and stored checksum. Payloads follow in order. Method 0 is literal and method 1 is arithmetic coded. The archive uses a larger context mixer than the small receiver.

Section 0 is the basis body. Section 1 holds the main sequence with the arguments of top-level nonconstant calls removed. Section `2 + (ID - 256)` holds those arguments in order. Selective operations check the directory and selected data. They do not vouch for unread sections. Use `unpack` for whole-archive verification.

The shared-basis request is 20 bytes. It carries OMKQ01, the definition count, the basis-body fingerprint, its own checksum, and two u16 public IDs. The OMKR01 reply adds four u32 fields for call count, original argument bytes, stored bytes and original argument checksum, then the original payload. A portable request uses an ordinary OMKL01 basis of exactly two nonconstant, flat, equally parameterized definitions, at most 4,096 bytes total. The archive must have exactly one byte-for-byte match for the first body at that arity. The second body can be new.

## Bounded receiver

`small pack [KiB]` wraps a regular file as a literal program. `small send [KiB]` accepts a flat OMKL01. Both write OMKL03. Use 32, 64, 128 or 256 KiB. The default is 64. `run` executes, `unpack` emits OMKL01, `check` verifies without rendering to stdout, and `stats` accounts for decoded program bytes. All four accept either a direct flat OMKL01 or an OMKL03 frame.

OMKL03 stores the rule count in byte 6 and the base-2 logarithm of the history size in byte 7. Its checksum equals the OMKL01 checksum XOR the low 32 bits of `byte7 * 2654435761`. Its length is the reconstructed program length. The range coder represents literals or backward copies with positive distance and length of at least three. Overlap is allowed. A copy is relative to earlier instruction bytes, including framing within the program body, not to rendered text. The 16-byte header itself never enters the history. Encoding chooses a path per 16 KiB block using estimated costs, a bounded candidate search and a shortcut for long matches. All adaptive counters start at zero for each message.

A flat program carries at most 32 definitions with at most 2,048 total body bytes. Definition bodies contain only literals and slots. Each of eight value buffers holds at most 4,096 bytes. Calls may take literals, references to flat constants or one group of these. A direct frame uses no history. For streaming decode the adaptive counters occupy 27,136 bytes, the two I/O buffers 8,192 bytes, and slot scratch 32,768 bytes. These are separate from history, code, control variables, the 2,048 rule bytes and the seeded runtime's stack reservation. The sender alone builds the search index and path arrays. The full `omkl` compiler and indexed reader have substantially larger scratch arrays.

## Limits and failure modes

The editable program and archive limit is 16 MiB. Text source may be up to 128 MiB. The full interpreter has 128 call frames including the root, a bounded node arena and work budget. It can represent lengths below 2^60. Rendering a single result is capped at 64 MiB. The `large.omkl` example tests size, slices and counts symbolically on a 1 TiB expansion. A full render is deliberately refused.

`learn` accepts 1 to 12,000,000 bytes and 1 to 16,384 rules. The legacy OMK01 bridge accepts at most 512 pairs and 1 MiB expanded. OMK02 accepts at most 16,384 pairs and 12,000,000 expanded bytes per member. Inputs can also hit the implementation's memory, match, term, or arithmetic-coder bounds. Use only a successful result. No decoder here is qualified to handle adversarial data.
