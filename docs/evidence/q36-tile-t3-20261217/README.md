# Q36 Tile T3 registry

GPU verdict=NOT_RUN for this host-only registry check.

The [graphs](graphs.tsv) cover 27 of the 65 SM121 [images](images.tsv). The twelve [T2 graphs](../q36-tile-t2-20261217/graphs.tsv) and all 65 T2 instruction streams are unchanged. The first seven graph fields give slot, stage count, rows of tokens per tile, the first stage's N dimension, threads per block, packet words and shared bytes. The last field is the OXIR1 digest. The host guard separately checks dependencies, stage counts, register bounds, grid sizes and packet widths.

| Slots | Decode or prefill work |
| --- | --- |
| 9, 21 | Update the causal convolution, normalize Q and K, update the FP32 gated delta state and apply the output gate. |
| 30–33 | Carry the convolution tail through the batch, prepare coefficients, advance the recurrent state in token order and pack the gated result. |
| 14, 43 | Normalize K and Q, rotate the first 64 of 256 channels, append the key and unrotated value and retain a float query. |
| 34, 42 | Perform the batched rotation and cache update and pack queries to BF16. |
| 44, 45 | Accumulate 48 decode partitions and combine the partial softmax statistics before gating. The optional integer-cache path also uses the reducer with eight partitions. |
| 35, 58, 59 | Run regular tensor-core attention or the 16-part short-batch path and its reducer. The unsplit short control remains valid. |

The FP8 runtime accepts a nonempty prefill of at most 512 tokens. The final legal position is 131071. The span check subtracts the start from capacity before checking length to avoid wraparound. Async decode validates the **next** expected position, so 131072 is valid as a completion counter only.

The tables pin host emission. They do not establish device execution, cross-precision agreement or model quality. The original experiments retain their original binaries and table pins.
