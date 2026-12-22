<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# OMAC on the first 10,000,000 bytes of enwik9

The AArch64 Linux codec produced 1,896,304 bytes and restored all 10,000,000 bytes.
the extracted bundle. This is a separate Pure Seeded OM-2 experiment. The live runner
has a 60 second limit. The final shared-host encode took 93.43 s, decode took 84.23 s,
and peak encoder RSS was 2,893,120 KiB. The input limit is 20,000,000 bytes.
Full enwik9 and prize qualification are NOT_RUN.

## Design

The encoder and decoder rebuild Re-Pair phrase state online. They learn from previously
seen symbols. The grammar does not require an extra transmitted phrase table.
Two of 36 contexts combine the current page identity with the recent pair of phrase
IDs or with the current word prefix and last phrase ID. Global phrase histories
are still available across pages. The mixer uses 12 count features, short count
states, a slower history and a 64-lane SIMD update. The model learns 28 separate
corrections to its predictions, using signals such as the phrase state and confidence.
Use the exact paired executable to decode. The archive contains a 24-byte header,
a 512-byte policy, the coded stream and termination. The mixer divisor is fixed at
1400 in this experiment. The legacy learning rate field does not set it.

The earlier model with frozen.pol used 1,930,730 bytes. Substituting article.pol
saved 197 bytes. Changing the count states, mixer and calibration together saved
31,948 more. Switching two contexts to page-specific history saved another 2,281.
These are sequential differences. They do not isolate the individual mixer changes.
The report compares the first and last runs on identical transformed symbols.

## Reproduce on AArch64 Linux

In the source checkout, start in the repository root. In the extracted bundle,
copy the files to an empty scratch directory, supply the matching omc there and
start at the compiler check. Allow room for two 102 MB maps and a 97 MB TSV.
These scripts overwrite scratch files. The shell handles compilation, fixtures
and comparisons. The codec, observer and ledger are Omega programs.

```bash
set -euo pipefail
work=$(mktemp -d)
cp bench/hutter/omkc/* seed/out/omc "$work/"
cd "$work"
echo '1ab34108e7a96436cabbf530e3201349681534dafbeb2e8c68937d44e1221782  omc' | sha256sum -c -
head -c 10000000 "$HOME/datasets/hutter/enwik9" >m10
echo '5985c81c39d927ae0e169625790ca4d9e7d1531270c8b09ad73176a375bb3d97  m10' | sha256sum -c -
bash compile.sh omac ledger
timeout 115s ./omac e article.pol <m10 >m10.omac
timeout 115s ./omac d <m10.omac | cmp - m10
timeout 115s bash check.sh ./omac article.pol
patch -s -o ref.om omac.om <reference.patch
bash audit.sh ref
bash audit.sh omac
timeout 115s ./meter_ref e frozen.pol <m10 >ref.arc 2>ref.map
timeout 115s ./meter_omac e article.pol <m10 >omac.arc 2>omac.map
timeout 115s bash account.sh
```

The bundle includes an AArch64 executable. To recover the input without rebuilding,
verify the files with `sha256sum -c SHA256SUMS`, run
`timeout 115s ./omac d <m10.omac >restored` and verify the restored SHA-256
against the m10 value above. No separate policy file is needed to decode.
Short and long round trips passed. The decoder rejected truncation, appended
data, malformed magic, a CRC change and a policy change. The strict inspector
reported CLEAN with 18 register warnings, 13 spills and 79 eager bound findings
for omac.om. These checks do not establish safety for untrusted archives.

## Reading the ledger

The instrumented builds write binary observations to stderr. The account script
checks both archive hashes, compares the observed candidate archive with the
ordinary one, and compares every output offset and decimal byte against seq
and od. The Omega ledger checks symbol alignment and counts bits when the coder
renormalizes, assigning deferred bits to their originating events. This convention
makes the attribution sum exactly even when one byte contains several categories.

* bytes.tsv has one row per output byte. Positions start at zero. Labels run
  most significant bit first. For offset 11308 use `sed -n '11310p' bytes.tsv`.
  Mixed positions identify transformed symbols. Source positions are group starts.
  The first 29,110 mixed bytes define the dictionary and have a synthetic source
  position of zero. Header, policy and termination have no input positions.
* categories.tsv groups the body by label. Rows 16 through 25 group the same
  body by the starting source megabyte, with spanning tokens assigned by start.
  Row 30 totals the body. Use just one of these three views and add H, P, T and Z
  once. Divide bit counts by 8 for byte equivalents. Divide the Q24 cost sums
  by 134217728 for estimated bytes. The estimates are a separate cross-check.
