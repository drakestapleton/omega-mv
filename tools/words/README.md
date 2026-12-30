<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# words: the generation 3 codebook

Message words made only of `0`, `1` and `2`, with three fixed anchors: all zeros is **stop**, all ones is **task**, all
twos is **help**. Two tables, one program (`words.om`):

| | `gen3.tsv` (short) | `gen5.tsv` (error-correcting) |
|---|---|---|
| Rows | 75 | 18, the most possible at this distance |
| Digits per word | 3, 6 or 9 | 5 |
| One damaged digit | always noticed, frame refused | corrected |
| Two damaged digits in one word | may read as another word | 180 of 720 refused, 540 read as another word |
| Stop produced by one damaged digit | never | never (nor by two) |

**Off until its table is installed.** The signed inbox uses codebook v1 (`tools/codebook/`), whose `000` is padding, not
stop. To let a folder take the short words too, put `gen3.tsv` beside its key, as `DIR/codebook/gen3.tsv`. A signed line
then carries `ocb3:<table id>:<counter>:<digits>:<mac>` in place of `ocb2:...`, so it always names its table, and the
signature covers the name. Without the file an `ocb3` line counts as unsigned and wakes `1`. Both kinds work side by
side and share the sender's counter. `codebook sign3 TAB KEY` signs and `trit` reads; `python3 tools/trit/test-gen3.py`
tests both. No folder has the file yet, and the 5-digit table is not used in signed lines.

```sh
sh tools/words/build.sh
W=build/words/words
printf 'task budget\n'  | $W 3 enc tools/words/gen3.tsv    # 111012020121
printf '00001\n'        | $W 5 dec tools/words/gen5.tsv    # damaged-stop
printf '00001\n'        | $W 5 wake tools/words/gen5.tsv   # 1
$W 3 check tools/words/gen3.tsv ; $W 5 sweep tools/words/gen5.tsv
python3 tools/words/test.py ; sh tools/words/mutate.sh words
```

## Rules

- **Wake value.** `wake` prints `2` for an undamaged stop or emergency word, `0` for help or the HR call, `1` for
  everything else. A damaged or unknown frame is `1`: go and read the record. `2` asks for an authorized stop; the digits
  carry no authority and nothing here checks a signature.
- **A corrected stop is not a stop.** In the 5-digit table a stop or emergency word that needed correcting reads as
  `damaged-<name>` and wakes `1`.
- **HR call** (`012221001`, or `10022`) is legal only as the whole message.
- **Names are unique**, so a bare word never has two meanings. `fail` is the R45 code word, `tag-fail` the inbox tag
  and `test-fail` the outcome. An unknown name is refused, never guessed.
- Tables are append-only. `check` refuses a moved anchor, a repeated code or name, and a 5-digit word closer than 3
  digits to another.

## How the short table notices damage

Every first word has a digit sum divisible by 3. `012` opens a second word: sum 1 mod 3 is a hot word, sum 2 mod 3 is a
family, and a family is followed by an item of sum 1 mod 3. Changing one digit always changes the sum, so it can never
give a legal frame. `proof/sum.evp` proves the sum fact in Evidentia (`sum.omev2`, no axioms; `sum-broken.evp` is refused).
That the program reads frames by this rule is tested, not proved: `test.py` compares it with a separate reader on every
frame of up to 9 digits, and `sweep` damages every word and every pair of words in every place.

`gen5.om` searches for the 5-digit code: 90 of the 243 five-digit words are 3 or more digits from all three anchors, and 18
words in all is the known maximum, A<sub>3</sub>(5,3) = 18.

## Origin

This is a rebuild, not the original. The r8/r9 review candidate of 2026-11-15 was written on a machine whose files were
not kept; a search of the git stores on the Spark did not find it. The anchors, the layers, the sum rule, the HR call and the damaged-stop
rule come from its surviving design notes. The word list here is new where those notes are silent, so its digits will not
match the candidate's 74 words. The candidate's counts (197 tests, 45 mutants) are not claimed for this code.
