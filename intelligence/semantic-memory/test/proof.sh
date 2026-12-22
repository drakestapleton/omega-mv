# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Sourced by check.sh. Pin the arithmetic foundation and the expected theorem.
(
  mkdir proof
  cd proof
  {
    sed -n '1,2p;6,24p;34,41p;59,72p' "$root/proofs/word_replay/m3_word_replay.evp"
    cat "$root/intelligence/lab/crystal/compose/arithmetic.evp"
  } >law.evp
  echo 'ac2a68f87de7344bc0edcb81c198c0c15d76c38a0b5bc94d1de534736ea0f68f  law.evp' | sha256sum --quiet -c -
  cat law.evp "$testdir/../observe.evp" >observed.evp
  sed 's/(f (WordReplay.add x x))/(f (WordReplay.add x Message.one))/' observed.evp >wrong.evp
  for case_name in observed wrong; do
    timeout 12 "$store" author "$case_name.evp" "$case_name.omev2" >"$case_name.author" 2>&1
    "$codec" pack "$case_name.omev2" >"$case_name.omk"
    ../forge forge-pack-strand "$case_name.omk" "$case_name.omg"
    ../forge forge-verify-strand "$case_name.omg" "$case_name.checked"
    cmp "$case_name.omk" "$case_name.checked"
    "$codec" unpack "$case_name.checked" >"$case_name.restored"
    cmp "$case_name.omev2" "$case_name.restored"
  done
  echo '9dde1cd6fb184bf77284c9400109e697be9e045bad3a734bb7acb8e073e7436f  observed.restored' | sha256sum --quiet -c -
  expected=3269e4ad8340a3a7043bce4ad89dbe7559bfd154dc343333f240eac9ed596d8c
  timeout 12 "$kernel" --verify-v2 observed.restored --no-axioms --require-root "$expected" >verified.log 2>&1
  grep -Fq 'OMEV02_KERNEL_V2_PASS profile=1 decls=16' verified.log
  grep -Fq "slab_merkle_root=$expected" verified.log
  grep -Fq 'axiom_mask=0 declared_axioms=NONE' verified.log
  # No root constraint on the false statement. The kernel must reject its proof.
  rc=0
  timeout 12 "$kernel" --verify-v2 wrong.restored --no-axioms >wrong.log 2>&1 || rc=$?
  [[ $rc == 76 ]]
  grep -Fq 'OMEV02_KERNEL_V2_REJECT rc=76' wrong.log
  # The historical law's root cannot stand in for the extended theorem.
  parent=e1bfbe91f9974f53e3f04e467f681259ca98eccf4f4b0e7f68c7b7ec1ceacec7
  rc=0
  timeout 12 "$kernel" --verify-v2 observed.restored --no-axioms --require-root "$parent" >root.log 2>&1 || rc=$?
  [[ $rc == 74 ]]
  grep -Fq 'OMEV02_KERNEL_V2_REJECT rc=74' root.log
  echo 'PASS OMEV02 after OMK01 and Forge, zero axioms, false theorem and wrong root refused'
)
