<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Oracle run

Kernel: Wolfram 15.0.1 for Linux x86 (64-bit) (July 2, 2026), reached through the Wolfram Language
evaluator MCP tool on 2026-11-16. Paclets from the paclet server: Wolfram/TensorNetworks 1.3.0,
Wolfram/Arrays 1.5.0. `oracle/oracle.wl` at sha256 ed9270f713d45a6eb0fcad3d5606169107f30d411b39b09005eaad1330536136.

Each case was evaluated in a fresh kernel call as

    Quiet[PacletInstall["Wolfram/Arrays"]; PacletInstall["Wolfram/TensorNetworks"]; Needs["Wolfram`TensorNetworks`"]];
    <oracle/oracle.wl>
    With[{o = tnOracle[<input text>]}, {o[[2]], o[[3]], Hash[<input text>, "SHA256", "HexString"], o[[1]]}]

and returned the sha256 of the expected text, the paclet column, the sha256 of the input and the
text itself. The hand-written inputs are the files in `tests/cases/`; the random ones came from
`tnRandom` (same kernel, same oracle file; regenerating `rand1` and `rand8` gave the same sha256 again):

| case | call |
|---|---|
| rand1 | `tnRandom[11,4,5,3,3,9,2]` |
| rand2 | `tnRandom[12,5,6,3,3,99,3]` |
| rand3 | `tnRandom[13,6,6,2,4,1000,2]` |
| rand4 | `tnRandom[14,3,4,4,3,9,0]` |
| rand5 | `tnRandom[15,7,8,2,3,50,3]` |
| rand6 | `tnRandom[16,5,5,3,4,30,4]` |
| rand7 | `tnRandom[17,6,7,3,3,99,3]` |
| rand8 | `tnRandom[18,8,9,2,4,9,4]` |

No call returned "DISAGREE". The results, as `tests/oracle.sha256` holds them (input sha256, output
sha256, paclet, name):

    dc32c8ae80f78161c32426c27a8bdc6208384bfc59aa8fb95f5996600524b34c b26bb50d3658167a05da8970e82960ae8bd441ed133b17814954877f36ea19d9 agrees matmul
    6aaa0127439ace1988d387eb9b34070350d1238b800df016808d910302b089cd ea06f0f75d3057b5bbe695f1d2eeff4a6df9f441fe452d28e91bd9d574453de7 agrees hyper
    1036e3e7d6df82260845be6e6d4c05fa3f7a2da625a5a2c4f201865e00973a8a b6389159960d2522854674449b0124aa3b2302556663a40cf47c7225c47f71ca agrees trace
    dd23aba5b58edd5cc3bcf9b8962b2d7a3e03d1213440672eb8881a6e37fb98bf 65171710dc15bc09413d332df0357cc65410faacadc1f4d12f6462d30fcbaab3 differs:a4bf1f26ca03b15a49ee0f954dcbfbf8b40f149da8dfd1105c778e167fd5da1a diagkeep
    9e3acc015c52f96cd00501497ec5137c4dfdef5b67a1f88cc86aefd34b0954f9 88de4dd6348de68cdceb633c53085868003f3faf7985ce5d574f1ebd2b42348f agrees outer
    cdce135992741cf70da016ff2dd4fdd7392265f8383cb7cf70b02504123aa6fa f4903a15832baf2d309e13f8cfc67ace9aa3f2cba78e0e992633c65ef1730510 agrees scalars
    6aead0737e59ee390bbec13f0f092dde971a53324275d41a4e0838fc074e7349 e994d12512e1321fe49cd5aa283fa04d2d8f64065c947a1b82a5d62f56d9aeb6 agrees elementwise
    8b132324f18794c43445c6cf00b46d721f37bc236854af5cac3207ebee8e6d89 90dfbd57c7c7ba1e794b967cda91c746d9788a93cefde2ff71086fe9e8b1996d agrees big
    35f9fa9ab76eb86e7380908371329b9adee6b37067f650f95f64d2e7dec46e03 4bc3c8824fd5df5b8f3460fa7b4d244ec84f962e0a3daabe2ecee0d5b4c7b214 agrees shareddiag
    bccca5611ab0524255a309a2ac1c563c641f117394369498e6c89fce60e30da2 3e47cbb8577e558bb38b39c8f652a6d8fd2211ebdad0a5b511c5089e801de33b differs:2eff58f812eaff633686c49ddc02416ae33cd0d6f7eeb77fb90975d26e5d7080 rand1
    8c506b819006cb798571451f3218b9c054f7f146a04d48150b1db091822cfc64 c3709dd7d6b41a29ec3c31baf754684692aebef1d4e08af4f1015d48cc09fab3 agrees rand2
    1a3ad182dbfab80afb8ae45e2af3b1161734524c435b18290ee694e0e77e0326 d8b94ee9632c5f7788ab4dcba045cd1f54bb7ba132c07b6ce917d1a16cd43535 agrees rand3
    91a5d4e276a74beff891312e115d78468f04503a3212c34dbf25004ec6caf2a3 b0813f5c093c785952db844f7539f1ba37df9198225901383710c5a0ca0a3dfa agrees rand4
    25ac222e8f662fc4898b0d3c8ad07aa97fe0b29b3da076392d39a3a10226f62a 6ca7c0a4d9204aea77223ebfe7b8822743a02839023260e137c17da17cfc79ea agrees rand5
    379c0021e1b1991b2593877d333ecd07493f1b42526fcf8434ac241cb053ef5c 1b6e2c90d6b4fd1ada9d014918473320d9c3cc16dc5e6f0236152806f11b6ad7 differs:b3bf923524d96645f76e8acf3f88741b3ca5e8dcde82f45b3a6e2676f85ad99b rand6
    a456d893b33dc9aa7bdfbda8d9caa0db0aa506ddbef9f249bbe71b703901aafc c83e98fa5e89f296f6757dd74cf8e257422fdb4b37368bfe86acb828ba55b24a agrees rand7
    c9c529359aca49f0898778185935e806dcb8793cfb8993e282f556680262440e 0b7ea7f42929ff70825bc2c92872686f213491f44e7b3a2c0f47ab70d6c4136f agrees rand8

The three "differs" cases are the paclet's handling of a label repeated on one tensor and also kept
in out (README, "Repeated labels"); the second sha256 is the paclet's own answer written as tnc
writes its output. tnc's output matched the oracle's text byte for byte on all 17 cases.

## The paclet's answers on the "differs" cases

For diagkeep and rand1 the paclet's answer is the sum in which each second occurrence of an out label
on a tensor is a fresh label of its own, summed over (the row sum of README, "Repeated labels"); the
independent review of 24ca7b37 reproduced both recorded hashes from that model. For rand6 it is not.
A second run of the same kernel on rand6 (2026-11-16, the committed `oracle.wl`) gave the recorded hash
again, b3bf923524d96645f76e8acf3f88741b3ca5e8dcde82f45b3a6e2676f85ad99b, while that model gives
c58ea822e4ab2838621821e3c429c14626fa06d6f4acdd479d16b2000a7f0476. rand6 repeats out labels 3 and 2
on several tensors (legs {2,3,1,3}, {5,5,4,3}, {3,3,2,2}, {3,4,1,3}, {4,1,4,4}; out {5,3,1,2}). The
paclet's rule for that shape has not been found; its answer is recorded, not explained.

The same run checked that the paclet agrees with the independent sum (`tnSum[n] === tnPaclet[n]`)
when a label is three times on one tensor and not in out, alone (a 2x2x2 tensor, out empty) and
shared with a vector, and on rand6 with out {5, 1} (label 5 repeated, dimension 1). It disagrees on
a 2x2x2 tensor with legs {1,1,2} and a 2x2 tensor with legs {2,2}, out {2}.
