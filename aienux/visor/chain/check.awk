# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# check.awk RULES TEXT: the rules of editA0.hex, written separately, for the Linux side of chain.sh. A rule that is never
# used is an error here.
FNR==NR { if (done) next; c=substr($0,1,1)
  if (c=="=") { done=1; next }
  if (c=="-") { if (last!="-") { nr++; nm[nr]=0; np[nr]=0 } m[nr,++nm[nr]]=substr($0,2) }
  if (c=="+" && (last=="-"||last=="+")) p[nr,++np[nr]]=substr($0,2)
  last=c; next }
{ t[++n]=$0 }
END { i=1; while (i<=n) { hit=0
    for (r=1;r<=nr&&!hit;r++) { ok=1; for (k=1;k<=nm[r]&&ok;k++) if (i+k-1>n || (t[i+k-1] "")!=(m[r,k] "")) ok=0
      if (ok) { hit=r } }
    if (hit) { used[hit]++; for (k=1;k<=np[hit];k++) print p[hit,k]; i+=nm[hit] } else print t[i++] }
  for (r=1;r<=nr;r++) if (!used[r]) { print "edit: rule never used: " m[r,1] > "/dev/stderr"; bad=1 }; exit bad }
