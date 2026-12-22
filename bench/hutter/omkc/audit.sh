#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -eu
sed -e '/^global CRT/r audit_globals.om' -e '/^fn emit_tmp /e cat audit_functions.om' -e '/^  put tmpbuf p uchar b$/a\  ph = get audit_ctl 0\n  a = uint get audit_ctl 1\n  if eq ph 1\n    put pos_xml p a\n  end\n  if eq ph 2\n    put pos_case p get pos_xml ulong a\n  end\n  if eq ph 3\n    put pos_final p get pos_case ulong a\n  end' \
-e '/^fn xform_xml_enc/,/^end$/ {
  /^    tok = try_xml_tok/i\    put audit_ctl 1 i
  /^          emit_dec_tmp delta/i\          put audit_ctl 1 i
}' -e '/^fn xform_case_enc/,/^end$/ {
  /^    b = ulong get inbuf i/i\    put audit_ctl 1 i
  /^            emit_tmp add ulong get inbuf i 32/i\            put audit_ctl 1 i
}' -e '/^  note Pass 2: encode stream/,/^end$/ {
  /^  i = ulong 0/a\  put audit_ctl 5 get x_pos 0\n  put audit_ctl 0 3
  /^    b = ulong get inbuf i/i\    put audit_ctl 1 i
  /^            emit_tmp ulong get inbuf add st j/i\            put audit_ctl 1 add st j
}' -e '/^      ac_enc_bit y p/a\      prob = p\n      if eq y 0\n        prob = sub 65536 p\n      end\n      put audit_ctl 6 add get audit_ctl 6 get loss prob' \
-e '/^  orig_n = slurp_inbuf/a\  audit_init orig_n\n  put audit_ctl 0 1' \
-e '/^    cur_n = xform_xml_enc cur_n/a\    put audit_ctl 3 cur_n\n    put audit_ctl 0 2' \
-e '/^    cur_n = xform_case_enc cur_n/a\    put audit_ctl 4 cur_n\n    put audit_ctl 0 0' \
-e '/^    unused = code_byte ulong get tmpbuf i false/a\    audit_symbol i ulong get tmpbuf i' \
-e '/^  ac_finish_enc$/i\  put audit_ctl 8 get ac_pend 0' \
-e '/^  ac_finish_enc$/a\  audit_finish cur_n orig_n' "$1.om" >"meter_$1.om"
bash compile.sh "meter_$1"
