#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Tests for aien-pick and the Mac wrapper. Every model call is a fake: PATH holds only the fakes and
# /usr/bin:/bin, and HOME is a scratch folder, so the real claude and omp cannot be reached.
# Usage: test-aien-pick.sh PATH-TO-aien-pick [PATH-TO-mac-wrapper]   (Linux: GNU date, stat, touch, flock)
set -u
P=$(readlink -f "$1")
M=${2:-$(dirname "$P")/mac/aien-pick}; M=$(readlink -f "$M")
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p "$W/bin" "$W/home"
export HOME=$W/home AIEN_PICK_STATE=$W/st AIEN_EFFORT=$W/effort PATH=$W/bin:/usr/bin:/bin
ST=$W/st; mkdir -p "$ST"
pass=0 fail=0
ok() { echo "PASS $1"; pass=$((pass+1)); }
no() { echo "FAIL $1"; fail=$((fail+1)); }

# fakes. omp/claude: a classification request answers the contents of $W/classify.out (no file: fail);
# a probe answers $W/probe.<model with / as _> if present, else OK; anything else prints its arguments
# and its stdin. Every call is logged to $W/calls.
cat > "$W/bin/omp" <<EOF
#!/bin/bash
in=\$(cat)
m=; prev=; for a in "\$@"; do [ "\$prev" = --model ] && m=\$a; prev=\$a; done
echo "omp \$m" >> "$W/calls"
case \$in in
  "Classify the task"*) echo "classify \$m" >> "$W/calls"; [ -r "$W/classify.out" ] || exit 1; echo Working...; cat "$W/classify.out" ;;
  "Reply with just OK") echo "probe \$m" >> "$W/calls"; f="$W/probe.\${m//\//_}"; [ -r "\$f" ] && { cat "\$f"; exit \$(cat "\$f.rc" 2>/dev/null || echo 1); }; sleep \$(cat "$W/probe.sleep" 2>/dev/null || echo 0); echo Working...; echo OK ;;
  *) for a in "\$@"; do printf '[%s]' "\$a"; done; echo; printf 'STDIN[%s]\n' "\$in" ;;
esac
EOF
sed 's/^echo "omp /echo "claude /' "$W/bin/omp" > "$W/bin/claude"
printf '#!/bin/sh\n[ -r "%s/local.out" ] && exec cat "%s/local.out"\nexit 7\n' "$W" "$W" > "$W/bin/curl"
chmod +x "$W/bin/"*
effort() { printf '%s\n' "$1" > "$W/effort.out"; printf '#!/bin/sh\ncat >/dev/null\ncat "%s"\n' "$W/effort.out" > "$W/effort"; chmod +x "$W/effort"; }
board() { # seat=STATE ... ; every line checked now
  { printf 'seat\tmodel\tstate\tchecked_utc\tnote\n'
    for s in claude-sonnet:claude-sonnet-5-5 claude-opus:claude-opus-5-5 claude-fable:claude-fable-5-1 \
             omp-sonnet:anthropic/claude-sonnet-5-5 omp-opus:anthropic/claude-opus-5-5 omp-fable:anthropic/claude-fable-5-1 \
             omp-luna56:openai-codex/gpt-5.6-luna omp-luna6:openai-codex/gpt-6-luna; do
      n=${s%%:*} st=UP
      for d in "$@"; do [ "${d%%=*}" = "$n" ] && st=${d#*=}; done
      printf '%s\t%s\t%s\t%s\tfake\n' "$n" "${s#*:}" "$st" "$(date -u +%FT%TZ)"
    done; } > "$ST/board.tsv"
}
field() { printf '%s\n' "$1" | awk -F'\t' -v k="$2" '$1==k{print substr($0, length(k)+2)}'; }
age() { # SEAT-REGEX WHEN: set the checked time (4th field) of the matching seats; any year
  awk -F'\t' -v OFS='\t' -v s="^($1)\$" -v t="$(date -u -d "$2" +%FT%TZ)" 'NR>1 && $1~s{$4=t}1' "$ST/board.tsv" > "$ST/board.age" &&
    mv "$ST/board.age" "$ST/board.tsv"; }
calls() { [ -r "$W/calls" ] || { echo 0; return; }; grep -c "$1" "$W/calls"; }
expect_pick() { # name seat effort-or-empty kind-or-empty -- args...
  local name=$1 seat=$2 eff=$3 kind=$4; shift 5
  local out s e k; out=$("$P" task "$@" 2>&1)
  s=$(field "$out" SEAT); e=$(field "$out" EFFORT); k=$(field "$out" WHY); k=${k%% *}
  if [ -n "$s" ] && [ "$s" = "$seat" ] && { [ -z "$eff" ] || [ "$e" = "$eff" ]; } && { [ -z "$kind" ] || [ "$k" = "$kind" ]; }; then
    ok "$name -> $s $e $k"; else no "$name: got seat=$s effort=$e kind=$k, want $seat $eff $kind"; fi
}

board; effort $'medium\tbase=work'; rm -f "$W/calls"

# --kind: the caller's reading is used at once, no model is asked
expect_pick "--kind review"  claude-opus medium review -- --kind review "anything at all"
expect_pick "--kind small"   omp-luna56 "" small     -- --kind small "anything at all"
expect_pick "--kind hard"    claude-fable "" hard    -- --kind hard "anything at all"
[ "$(calls classify)" = 0 ] && ok "--kind asks no model" || no "--kind asked a model"
"$P" task --kind bogus "x" >/dev/null 2>&1; [ $? = 2 ] && ok "--kind bogus refused" || no "--kind bogus accepted"

# a model reads the task: Luna when the local model is down
echo review > "$W/classify.out"
out=$("$P" task "Please do a code review of PR 12, but do not review the vendored tests")
[ "$(field "$out" SEAT)" = claude-opus ] && case $(field "$out" WHY) in *"read by Luna"*) true ;; *) false ;; esac && ok "Luna reads the task" || no "Luna classify: $out"
grep -q '^classify openai-codex/gpt-5.6-luna$' "$W/calls" && ok "classifier is Luna 5.6" || no "classifier model"
# the local model first, when it answers
printf '{"choices":[{"message":{"content":"Hard"}}]}' > "$W/local.out"; rm -f "$W/calls"
out=$("$P" task "fix the data race in the queue")
[ "$(field "$out" SEAT)" = claude-fable ] && case $(field "$out" WHY) in *"local model"*) true ;; *) false ;; esac && ok "local model reads the task" || no "local classify: $out"
[ "$(calls classify)" = 0 ] && ok "local model answered, Luna not asked" || no "Luna asked although local answered"
rm -f "$W/local.out"
# a classifier answer outside the four kinds is not trusted
echo "fable" > "$W/classify.out"
out=$("$P" task "add a json flag to the ledger"); case $(field "$out" WHY) in *"word rules"*) ok "bad classifier answer -> word rules" ;; *) no "bad classifier answer used: $out" ;; esac
echo "hard; rm -rf /" > "$W/classify.out"
expect_pick "classifier extra text -> first word" claude-fable "" hard -- "x"
# Luna down -> word rules; same table as the reviewer's misroutes
rm -f "$W/classify.out"
expect_pick "words: code review of PR"      claude-opus medium review -- "Please do a code review of PR 12"
expect_pick "words: review my changes"      claude-opus medium review -- "can you review my changes on branch foo"
expect_pick "words: partial negation"       claude-opus medium review -- "review this diff, but do not review the vendored tests"
expect_pick "words: preview is not review"  claude-sonnet "" work -- "add a preview pane to the clipboard screen"
expect_pick "words: data race"              claude-fable "" hard -- "fix the data race in the queue"
expect_pick "words: segfault"               claude-fable "" hard -- "debug the segfault in omc codegen"
expect_pick "words: plural deadlocks"      claude-fable "" hard -- "the worker pool deadlocks under load"
expect_pick "words: race condition"        claude-fable "" hard -- "find the race condition in the scheduler"
expect_pick "words: crashes"               claude-fable "" hard -- "the server crashes on start"
expect_pick "words: hangs"                 claude-fable "" hard -- "omc hangs on this input"
expect_pick "words: corrupts"              claude-fable "" hard -- "the cache corrupts entries"
expect_pick "words: horse races is work"   claude-sonnet "" work -- "update the horse races page"
expect_pick "words: scheduler invites"      claude-sonnet "" work -- "the meeting scheduler fails to send invites"
expect_pick "words: gpu stats colors"       claude-sonnet "" work -- "the gpu stats page shows wrong colors"
expect_pick "words: auth bypass is work"    claude-sonnet "" work -- "fix the auth bypass in the login status check"
expect_pick "words: status column is work"  claude-sonnet "" work -- "add a status column to the users table"
expect_pick "words: watch out is work"      claude-sonnet "" work -- "watch out, the payment flow double-charges users"
expect_pick "words: monitor is small"       omp-luna56 "" small -- "monitor the iMac CI run and report when it ends"
expect_pick "words: typo is small"          omp-luna56 "" small -- "fix the typo in the README"
expect_pick "words: monitoring service"     claude-sonnet "" work -- "Implement the new monitoring service with alerting"
# names in the text are not obeyed; --model is
expect_pick "text 'use fable' ignored"      claude-sonnet "" work -- "use fable to add a flag"
expect_pick "text 'do not use grok' fine"   claude-sonnet "" work -- "do not use grok, implement the parser"
expect_pick "--model fable"                 claude-fable "" "" -- --model fable "add a flag"
expect_pick "--model sonnet on a review"    claude-sonnet "" review -- --model sonnet --kind review "review this"
"$P" task --model grok "x" >/dev/null 2>&1; [ $? = 2 ] && ok "--model grok refused" || no "--model grok accepted"
# effort
effort $'xhigh\tbase=work'
expect_pick "work at xhigh stays Sonnet"    claude-sonnet xhigh work -- --kind work "add the cache layer"
expect_pick "review at xhigh stays medium"  claude-opus medium review -- --kind review "review this"
effort $'high\tfallback=exit127'
out=$("$P" task --kind work "x"); [ "$(field "$out" EFFORT)" = medium ] && case $(field "$out" WHY) in *"aien-effort gave no level"*) true ;; *) false ;; esac && ok "effort fallback= -> medium, said" || no "effort fallback: $out"
effort $'medium;touch '"$W"$'/PWNED;\tx'
out=$("$P" task --kind work "x"); [ "$(field "$out" EFFORT)" = medium ] && [ ! -e "$W/PWNED" ] && ok "bad effort text -> medium" || no "bad effort text"
mv "$W/effort" "$W/effort.off"
out=$("$P" task --kind work "x"); case $(field "$out" WHY) in *"aien-effort missing"*) ok "missing aien-effort said" ;; *) no "missing effort: $out" ;; esac
mv "$W/effort.off" "$W/effort"; effort $'medium\tbase=work'
# run: argv only, the brief on stdin, nothing evaluated, leading dash harmless
out=$("$P" run --kind work -- '-c $(touch '"$W"'/PWNED3)' | tail -2)
case $out in *"[-p][--model][claude-sonnet-5-5]"*"STDIN[-c \$(touch $W/PWNED3)]") ok "run: brief on stdin, argv fixed" ;; *) no "run: $out" ;; esac
[ ! -e "$W/PWNED3" ] && ok "run: nothing evaluated" || no "run evaluated the task"
out=$(printf 'review this diff' | "$P" run --kind review - | tail -1); [ "$out" = "STDIN[review this diff]" ] && ok "run - reads the task from stdin" || no "run -: $out"
big=$(head -c 300000 /dev/zero | tr '\0' a)
out=$(printf '%s' "$big" | "$P" run --kind work - | tail -1); [ "${#out}" -gt 300000 ] && ok "run: 300 KB task passes" || no "run: big task failed"
out=$("$P" task --kind work "x y"); c=$(field "$out" CMD); case $c in "claude -p --model claude-sonnet-5-5 "*" < "*"/briefs/"*.txt) ok "CMD feeds the brief on stdin" ;; *) no "CMD: $c" ;; esac
# DOWN seats: same-maker fallback only
board claude-sonnet=DOWN; expect_pick "sonnet cli down -> omp sonnet" omp-sonnet "" work -- --kind work "x"
board omp-luna56=DOWN;    expect_pick "luna56 down -> luna6"           omp-luna6 "" small -- --kind small "x"
# NONE: wanted seats checked just now -> no wait, no probe
board omp-luna56=DOWN omp-luna6=DOWN; rm -f "$W/calls"
out=$("$P" task --kind small "x"); case $out in NONE*) ok "no luna up -> NONE, no other maker" ;; *) no "luna down: $out" ;; esac
[ "$(calls probe)" = 0 ] && ok "fresh DOWN seats are not re-checked while picking" || no "re-checked fresh DOWN seats"
# NONE path with old checks: only the wanted seats are re-checked, then picked when they come back
age 'omp-luna56|omp-luna6' '5 min ago'; rm -f "$W/calls"
out=$("$P" task --kind small "x"); [ "$(field "$out" SEAT)" = omp-luna56 ] && ok "old DOWN wanted seats re-checked, then picked" || no "re-check then pick: $out"
[ "$(calls probe)" = 2 ] && ok "only the 2 wanted seats probed" || no "probes in NONE path: $(calls probe)"
# background: a DOWN seat older than 15 min is re-checked alone, the pick does not wait
board omp-luna6=DOWN; age omp-luna6 '20 min ago'; rm -f "$W/calls"
echo 2 > "$W/probe.sleep"
t0=$(date +%s%N); "$P" task --kind work "x" >/dev/null; t1=$(date +%s%N)
[ $(( (t1-t0)/1000000 )) -lt 1500 ] && ok "pick does not wait for a background re-check" || no "pick waited $(( (t1-t0)/1000000 )) ms"
sleep 4; [ "$(calls probe)" = 1 ] && grep -q '^omp-luna6	.*	UP	' "$ST/board.tsv" && ok "only the old DOWN seat re-checked in background" || no "background DOWN re-check: $(calls probe) probes"
# refresh while a partial background re-check holds the lock: it waits, then re-checks the seats that one skipped
board omp-luna6=DOWN; age omp-luna6 '20 min ago'; age 'claude-.*|omp-sonnet|omp-opus|omp-fable|omp-luna56' '10 min ago'; rm -f "$W/calls"
"$P" task --kind work "x" >/dev/null
for i in $(seq 100); do flock -n "$ST/refresh.lock" true || break; sleep 0.05; done   # the background re-check holds the lock
held=$i; "$P" refresh >/dev/null
[ "$held" -lt 100 ] && [ "$(calls 'probe openai-codex/gpt-6-luna')" = 1 ] && [ "$(calls probe)" = 8 ] &&
  [ "$(awk -F'\t' -v t="$(date -u -d '1 min ago' +%FT%TZ)" 'NR>1 && $4<t' "$ST/board.tsv" | wc -l)" = 0 ] &&
  ok "refresh after a partial re-check checks every seat once" || no "refresh behind a partial re-check: $(calls probe) probes, lock seen held: $held"
# stale board: every seat re-checked once in the background, however many callers, even when a partial
# re-check rewrote the file a moment ago (the age is the oldest seat check, not the file time)
board omp-luna6=DOWN; age '.*' '2 hours ago'; age omp-luna6 '20 min ago'; touch "$ST/board.tsv"; rm -f "$W/calls"
out=$("$P" task --kind work "x"); case $(field "$out" WHY) in *"re-checking every seat in the background"*) ok "stale board said" ;; *) no "stale note: $out" ;; esac
"$P" task --kind work "y" >/dev/null; "$P" task --kind work "z" >/dev/null
sleep 4; [ "$(calls probe)" = 8 ] && ok "3 callers, one re-check of 8 seats" || no "stale re-check probes: $(calls probe)"
ls "$ST" | grep -q 'board.tsv.tmp' && no "re-check left temporary files" || ok "no temporary files left"
rm -f "$W/probe.sleep"
# probes: the answer must be exactly OK; notes carry no control characters
printf 'BROKEN TOKEN\n' > "$W/probe.claude-sonnet-5-5"; echo 0 > "$W/probe.claude-sonnet-5-5.rc"
printf '\033[31mCredit balance\r is too low\033[0m\n' > "$W/probe.claude-opus-5-5"
"$P" refresh >/dev/null
grep -q '^claude-sonnet	.*	DOWN	' "$ST/board.tsv" && ok "'BROKEN TOKEN' is DOWN" || no "BROKEN TOKEN counted UP"
grep -q '^omp-sonnet	.*	UP	' "$ST/board.tsv" && ok "'Working... OK' is UP" || no "OK not UP"
grep -q '^claude-opus	.*	DOWN	.*Credit balance' "$ST/board.tsv" && ! grep -qP '\x1b|\r' "$ST/board.tsv" && ok "notes kept, control characters removed" || no "notes"
rm -f "$W"/probe.claude-*
# log, usage
awk -F'\t' 'NF!=7{bad=1} END{exit bad}' "$ST/decisions.tsv" && head -1 "$ST/decisions.tsv" | grep -q '^utc	kind' && ok "decisions log: header, 7 columns" || no "decisions log"
"$P" task "   " >/dev/null 2>&1; [ $? = 2 ] && ok "empty task refused" || no "empty task accepted"
"$P" board extra >/dev/null 2>&1; [ $? = 2 ] && ok "board with a task refused" || no "board with a task accepted"
"$P" --help | grep -q 'same maker' && "$P" --help | grep -q 'kept 7 days' && ok "help shows the whole header" || no "help truncated"
touch -d '9 days ago' "$ST/briefs/old.txt"; "$P" task --kind work "x" >/dev/null; [ ! -e "$ST/briefs/old.txt" ] && ok "briefs older than 7 days removed" || no "old brief kept"
b=$ST/briefs/$(printf '%s' "monitor the ci" | sha256sum | cut -c1-64).txt
"$P" task --kind small "monitor the ci" >/dev/null; touch -d '9 days ago' "$b"; out=$("$P" task --kind small "monitor the ci")
[ "$(field "$out" BRIEF)" = "$b" ] && [ "$(cat "$b" 2>/dev/null)" = "monitor the ci" ] && ok "a task repeated after 7 days keeps its brief" || no "repeated task brief missing"
# Mac wrapper, with a fake ssh that runs the remote command here
if [ -r "$M" ]; then
  mkdir -p "$W/spark"; ln -sf "$P" "$W/spark/aien-pick"
  printf '#!/bin/bash\n[ "$1" = -t ] && shift\nshift\nPATH=%s:$PATH exec bash -c "$*"\n' "$W/spark" > "$W/bin/ssh"; chmod +x "$W/bin/ssh"
  board; rm -f "$W/calls"
  out=$(sh "$M" --kind review 'review $(touch '"$W"'/PWNED4) this')
  [ "$(field "$out" SEAT)" = claude-opus ] && [ "$(field "$out" WHERE)" = "Spark, home folder" ] && ok "Mac: pick shown with WHERE" || no "Mac pick: $out"
  case $(field "$out" CMD) in "ssh -t spark 'claude -p "*" < "*"'") ok "Mac: CMD runs on the Spark" ;; *) no "Mac CMD: $(field "$out" CMD)" ;; esac
  [ ! -e "$W/PWNED4" ] && ok "Mac: task text not parsed by a shell" || no "Mac: task text evaluated"
  out=$(sh "$M" run --kind work 'say -x "hi"' | tail -1); [ "$out" = 'STDIN[say -x "hi"]' ] && ok "Mac: run reaches the worker" || no "Mac run: $out"
  sh "$M" --kind nope "x" >/dev/null 2>&1; [ $? = 2 ] && ok "Mac: bad --kind refused" || no "Mac: bad --kind accepted"
else no "Mac wrapper not found at $M"; fi
echo "TESTS pass=$pass fail=$fail"
[ "$fail" = 0 ]
