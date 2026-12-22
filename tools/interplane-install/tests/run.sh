#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# tests/run.sh SOURCE: the gate. Installs into fresh home folders and checks what a person gets,
# and that each thing that must be refused is refused.
#   SOURCE  a directory holding omega-mv/repo.git and interplane-forge/repo.git (a copy of what
#           interplane.io serves), or an https base such as https://interplane.io/projects (then the
#           piped-install case N takes this installer from there too, as a person would)
# Run it from a clone of this repository whose main is the commit under test. Needs a 64-bit Arm
# Linux host. Ends with "GATE PASS cases=N" or "GATE FAIL ...".
set -u
SRC=${1:?usage: tests/run.sh SOURCE}
HERE=$(cd "$(dirname "$0")/.." && pwd)
[ "$(git -C "$HERE" rev-parse HEAD)" = "$(git -C "$HERE" rev-parse refs/heads/main)" ] || { echo "GATE FAIL: run from a checkout of main" >&2; exit 2; }
# check takes ONE command. `check NAME [ a ] && [ b ]` would test only a, and `check NAME cmd; cmd2`
# would run cmd2 outside the check, so the gate refuses to run while any check line (also an indented
# one, and a kill_check) holds && || or ; outside single quotes (reviews of 175e9ef9 and 69cc9475).
bad=$(grep -E '^[[:space:]]*(kill_)?check ' "$0" | sed "s/'[^']*'//g" | grep -E '&&|\|\||;' || true)
if [ -n "$bad" ]; then printf '%s\n' "$bad"; echo "GATE FAIL: a check line joins two commands; use one command (none_of, not, bash -c)" >&2; exit 2; fi
W=$(mktemp -d "${TMPDIR:-/tmp}/interplane-install-gate.XXXXXX")
trap 'pkill -f "git-daemon.*$W" 2>/dev/null; rm -rf "$W"' 0
# A folder source (a live copy of what interplane.io serves) can move while the gate runs, and a case that
# compares two installs would then see a change that is not the installer's. Take main of each project
# once, and use that for every case.
if [ -d "$SRC/omega-mv/repo.git" ]; then
	for n in omega-mv interplane-forge; do
		mkdir -p "$W/source/$n" && git init -q --bare -b main "$W/source/$n/repo.git" &&
			git --git-dir="$W/source/$n/repo.git" fetch -q --no-tags "$SRC/$n/repo.git" +refs/heads/main:refs/heads/main || { echo "GATE FAIL: could not copy $SRC/$n" >&2; exit 2; }
	done
	SRC=$W/source
fi
exec 8>&1
pass=0 fail=0 killed=0 nmut=0 INV=1 invn=0
: > "$W/names"
ok() { pass=$((pass + 1)); echo "PASS $1" >&8; printf '%s\n' "$1" >> "$W/names"; }
no() { fail=$((fail + 1)); echo "FAIL $1" >&8; }
check() { local n=$1; shift; if "$@" >/dev/null 2>&1; then ok "$n"; else no "$n"; fi; }
# kill_check NAME cmd...: the gate's own mutant check. cmd is a case's check run against an installer
# with one deliberate fault; it must FAIL there, and then the mutant counts as killed.
kill_check() { local n=$1; shift; if "$@" >/dev/null 2>&1; then no "$n (the faulty installer passed it)"; else ok "$n"; killed=$((killed + 1)); fi; }
not() { ! "$@"; }
# home NAME: a fresh, empty home folder; sets H
home() { H=$W/$1; mkdir -p "$H"; }
# inst: the installer, then (after a run that exits 0) the invariants of what the person has
inst() {
	local rc=0 out=$W/.inst.out
	env -i HOME="$H" PATH="$H/.local/bin:${P:-/usr/bin:/bin}" INTERPLANE_SOURCE="${SOURCE:-$SRC}" ${STOP:+IPL_TEST_STOP=$STOP} sh "${INSTALLER:-$HERE}/install.sh" "$@" > "$out" 2>&1 || rc=$?
	cat "$out"
	if [ "$rc" = 0 ] && [ "$INV" = 1 ]; then invariants "$out"; fi
	return "$rc"
}
none_of() { local f; for f; do [ ! -e "$f" ] && [ ! -L "$f" ] || return 1; done; }
empty_store() { [ -z "$(ls -A "$H/$DATA/store/projects" 2>/dev/null)" ]; }
mode_is() { [ "$(stat -c %a "$2")" = "$1" ]; }
commit() { git -C "$1" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$2"; }
store_hash() { cat "$H/$DATA/store/catalog.tsv" "$H"/$DATA/store/projects/*/chain.tsv | sha256sum; }
ipc() { env -i HOME="$H" PATH="$H/.local/bin:/usr/bin:/bin" interplane "$@"; }
OMC_SHA=$(sed -n 's/^OMEGA_RELEASE_OMC_SHA256=//p' "$HERE/install.sh")
DATA=.local/share/interplane
pin_of() { sed -n "s/^$2=//p" "$1/install.sh"; }
inv_ipc() { env -i HOME="$H" PATH=/usr/bin:/bin bash "$H/$DATA/install/bin/interplane" "$@"; }
bin_omc_sha() { sha256sum < "$H/.local/bin/omc" | cut -d' ' -f1; }
store_install_main() { git --git-dir="$H/$DATA/store/projects/interplane-install/repo.git" rev-parse main 2> /dev/null; }
# inv_why LOG: after a run of the installer that exits 0, what the person has must be what the installer
# says and what its pins say, whatever way it was run: the compiler in lib and in bin is the pinned one (or
# bin has a file of theirs that the run said it kept, and that is not one the installer put there), the
# store tool is the pinned commit, the command is the store's installer, the final line names that
# installer, and the store verifies. A promise that the installer's words make about what was installed
# is checked here for every run of every case, not once. Prints what is wrong (nothing when all holds).
inv_why() {
	local log=$1 dir=${INSTALLER:-$HERE} why= want forge store smain
	want=$(pin_of "$dir" OMEGA_RELEASE_OMC_SHA256); forge=$(pin_of "$dir" FORGE_COMMIT)
	[ "$(sha256sum < "$H/$DATA/lib/omc" | cut -d' ' -f1)" = "$want" ] || why="$why lib-omc"
	if [ "$(bin_omc_sha)" != "$want" ]; then
		grep -q '^kept your existing .*/omc' "$log" || why="$why bin-omc-stale"
		if grep -qxF "$(bin_omc_sha)" "$H/$DATA/omc-installed" 2> /dev/null; then why="$why bin-omc-is-ours-and-stale"; fi
	fi
	[ "$(git -C "$H/$DATA/interplane" rev-parse HEAD 2> /dev/null)" = "$forge" ] || why="$why tools-commit"
	store=$(inv_ipc where | sed -n 's/^store  //p')
	smain=$(git --git-dir="$store/projects/interplane-install/repo.git" rev-parse main 2> /dev/null)
	{ [ -n "$smain" ] && [ "$(git -C "$H/$DATA/install" rev-parse HEAD 2> /dev/null)" = "$smain" ]; } || why="$why command-commit"
	grep -qx "Installer:   interplane-install ${smain:0:12}" "$log" || why="$why final-line"
	inv_ipc verify > /dev/null 2>&1 || why="$why verify"
	echo "$why"
}
inv_holds() { [ -z "$(inv_why "$1")" ]; }
invariants() {
	local why
	invn=$((invn + 1)); why=$(inv_why "$1")
	if [ -z "$why" ]; then ok "INV-$invn"; else no "INV-$invn:$why ($1)"; fi
}

# --- cases that the gate also runs against a faulty copy of the installer (the mutants at the end) --
# so each is a function of the installer folder; they use the installed home H.
# src_update_run INSTALLER NAME: the source's omega-mv main has one more commit than the store's
# (made without a checkout); run the installer against it. Sets SU_NEW, SU_LINES, SU_RC.
src_update_run() {
	local s4=$W/src4-$2 g4 t
	rm -rf "$s4"; mkdir -p "$s4/omega-mv" "$s4/interplane-forge"
	git clone -q --bare "$H/$DATA/store/projects/omega-mv/repo.git" "$s4/omega-mv/repo.git"
	git clone -q --bare "$H/$DATA/store/projects/interplane-forge/repo.git" "$s4/interplane-forge/repo.git"
	g4=$s4/omega-mv/repo.git
	t=$(git --git-dir="$g4" rev-parse 'main^{tree}')
	SU_NEW=$(git --git-dir="$g4" -c user.name=t -c user.email=t@t commit-tree "$t" -p "$(git --git-dir="$g4" rev-parse main)" -m newer)
	git --git-dir="$g4" update-ref refs/heads/main "$SU_NEW"
	SU_LINES=$(wc -l < "$H/$DATA/store/projects/omega-mv/chain.tsv")
	INSTALLER=$1 SOURCE=$s4 inst --quick > "$W/su-$2.log" 2>&1; SU_RC=$?
}
su_new_main() { [ "$(git --git-dir="$H/$DATA/store/projects/omega-mv/repo.git" rev-parse main)" = "$SU_NEW" ]; }
su_two_more_lines() { [ "$(wc -l < "$H/$DATA/store/projects/omega-mv/chain.tsv")" = $((SU_LINES + 2)) ]; }
# share_with_stray_mark SCRIPT PROJECT: a stray export mark in the private PROJECT, then `interplane
# share` (SCRIPT) is started and waited for. Sets port; log in $W/share-PROJECT.log.
share_with_stray_mark() {
	port=$((20000 + RANDOM % 20000))
	: > "$H/$DATA/store/projects/$2/repo.git/git-daemon-export-ok"
	env -i HOME="$H" PATH="$H/.local/bin:/usr/bin:/bin" setsid bash "$1" share --port "$port" > "$W/share-$2.log" 2>&1 &
	for _ in $(seq 50); do grep -q '^Read-only' "$W/share-$2.log" && (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null && break; sleep 0.2; done
}
stop_share() { pkill -f "git-daemon.*--port=$port" 2>/dev/null; pkill -f "git daemon.*--port=$port" 2>/dev/null; return 0; }
# The password used in the address cases is made fresh each run, so that no file of any project (this
# gate's own text is installed into the store too) can hold it by accident. It has an @ in it: both
# halves must stay out of everything the installer prints or writes.
PWHEAD=pw$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')
PWTAIL=tail$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')
PWSEC=$PWHEAD@$PWTAIL
# pw_run INSTALLER LOGNAME: a source address with a password in it (rewritten by git to the real source)
pw_run() {
	PW_LOG=$2.log
	printf '[url "%s/"]\n\tinsteadOf = https://tok:%s@example.invalid/\n' "$SRC" "$PWSEC" > "$H/.gitconfig"
	INSTALLER=$1 SOURCE=https://tok:$PWSEC@example.invalid inst --quick > "$W/$PW_LOG" 2>&1; PW_RC=$?
}
pw_clean() { ! grep -rqF -e "$PWHEAD" -e "$PWTAIL" "$H/.local" "$H/.config" "$W/$PW_LOG"; }

# --- A: a full install, with the store tool's own gate --------------------------------------------
home a
inst > "$W/a.log" 2>&1; rc=$?
check A-installs-exit-0 [ "$rc" = 0 ]
check A-store-gate-passed grep -q '^ok: GATE PASS' "$W/a.log"
check A-omc-is-the-release [ "$(sha256sum < "$H/.local/bin/omc" | cut -d' ' -f1)" = "$OMC_SHA" ]
printf 'fn main to int\nret 42\nend\n' > "$W/p.om"
"$H/.local/bin/omc" < "$W/p.om" > "$W/p" 2>/dev/null && chmod +x "$W/p" && "$W/p"; rc=$?
check A-omc-compiles-and-runs [ "$rc" = 42 ]
check A-three-private-projects [ "$(ipc list | awk 'NR > 1 && $2 == "no"' | wc -l)" = 3 ]
check A-verify-all ipc verify
check A-key-private [ "$(stat -c %a "$H/.config/interplane/owner-key")" = 600 ]
check A-pins-private [ "$(stat -c %a "$H/.config/interplane/owner-pins")" = 600 ]
check A-store-only-yours mode_is 700 "$H/$DATA/store"
check A-repo-only-yours mode_is 700 "$H/$DATA/store/projects/omega-mv/repo.git"
check A-chain-only-yours mode_is 600 "$H/$DATA/store/projects/omega-mv/chain.tsv"
check A-omc-runs-for-you mode_is 755 "$H/.local/bin/omc"
sh "$HERE/install.sh" --help > "$W/help.txt" 2>&1; ipc help > "$W/help2.txt" 2>&1
check A-help-is-text-only bash -c '! grep -q "^set \|^umask" "$1" "$2" && grep -q "^What it does" "$1" && grep -q "interplane list" "$2"' _ "$W/help.txt" "$W/help2.txt"

check A-installer-line bash -c 'grep -q "^Installer:   interplane-install [0-9a-f]\{12\}$" "$1"' _ "$W/a.log"
# help is text, also when the file is piped into sh (no file of its own to read it from)
( cd "$W" && env -i HOME="$H" PATH=/usr/bin:/bin sh -s -- --help < "$HERE/install.sh" ) > "$W/phelp.txt" 2>&1; rc=$?
check A-piped-help-exit-0 [ "$rc" = 0 ]
check A-piped-help-has-the-text grep -q '^What it does' "$W/phelp.txt"
sh "$HERE/install.sh" --help > "$W/help3.txt" 2>&1; rc=$?
check A-help-exit-0 [ "$rc" = 0 ]
check A-help-has-the-text grep -q '^What it does' "$W/help3.txt"
check A-help-prints-no-code bash -c '! grep -q "^set \|^umask" "$1" "$2"' _ "$W/phelp.txt" "$W/help3.txt"

# --- B: running it again changes nothing ----------------------------------------------------------
before=$(cat "$H/$DATA/store/catalog.tsv" "$H/$DATA"/store/projects/*/chain.tsv | sha256sum)
inst --quick > "$W/b.log" 2>&1; rc=$?
check B-rerun-exit-0 [ "$rc" = 0 ]
check B-rerun-changes-nothing [ "$(cat "$H/$DATA/store/catalog.tsv" "$H/$DATA"/store/projects/*/chain.tsv | sha256sum)" = "$before" ]

# --- C: a new project, a change, a landing; a rewrite of history is refused -----------------------
( cd "$W" && ipc new notes >/dev/null && ipc get notes "$W/notes" >/dev/null )
check C-new-and-get [ -d "$W/notes/.git" ]
commit "$W/notes" one
check C-land ipc land notes "$W/notes"
commit "$W/notes" two
check C-land-again ipc land notes "$W/notes"
chain=$(sha256sum < "$H/$DATA/store/projects/notes/chain.tsv")
git -C "$W/notes" reset -q --hard HEAD~1
commit "$W/notes" other
ipc land notes "$W/notes" >/dev/null 2>&1; rc=$?
check C-rewrite-refused [ "$rc" != 0 ]
check C-rewrite-left-no-record [ "$(sha256sum < "$H/$DATA/store/projects/notes/chain.tsv")" = "$chain" ]
check C-head-is-two [ "$(git --git-dir="$H/$DATA/store/projects/notes/repo.git" log -1 --format=%s main)" = two ]

# a landing that stops part-way is finished by the same command; a different head first finishes the old one
( cd "$W" && ipc new notes2 >/dev/null && ipc get notes2 "$W/notes2" >/dev/null )
commit "$W/notes2" one
env -i HOME="$H" PATH="$H/.local/bin:/usr/bin:/bin" IPL_TEST_STOP=after-record interplane land notes2 "$W/notes2" > "$W/land1.log" 2>&1; rc=$?
check LAND-stopped-exits-nonzero [ "$rc" != 0 ]
check LAND-stopped-says-how grep -q 'the landing stopped part-way; run the same command again to finish it' "$W/land1.log"
check LAND-stopped-left-its-request test -f "$H/$DATA/records/notes2.land-pending"
check LAND-same-command-finishes-it ipc land notes2 "$W/notes2"
check LAND-finished-verifies ipc verify notes2
check LAND-head-is-the-landed-commit [ "$(git --git-dir="$H/$DATA/store/projects/notes2/repo.git" rev-parse main)" = "$(git -C "$W/notes2" rev-parse HEAD)" ]
check LAND-request-is-gone none_of "$H/$DATA/records/notes2.land-pending"
commit "$W/notes2" two
env -i HOME="$H" PATH="$H/.local/bin:/usr/bin:/bin" IPL_TEST_STOP=after-record interplane land notes2 "$W/notes2" > "$W/land2.log" 2>&1; rc=$?
check LAND-second-stopped [ "$rc" != 0 ]
commit "$W/notes2" three
check LAND-another-head-finishes-the-old-one-first ipc land notes2 "$W/notes2"
check LAND-another-head-verifies ipc verify notes2
check LAND-another-head-is-in [ "$(git --git-dir="$H/$DATA/store/projects/notes2/repo.git" rev-parse main)" = "$(git -C "$W/notes2" rev-parse HEAD)" ]
check LAND-both-landings-recorded [ "$(grep -c "	LAND	" "$H/$DATA/store/projects/notes2/chain.tsv")" = 3 ]
# a new project that stops part-way is finished by the same command
env -i HOME="$H" PATH="$H/.local/bin:/usr/bin:/bin" IPL_TEST_STOP=after-record interplane new halfnew > "$W/new1.log" 2>&1; rc=$?
check NEW-stopped-exits-nonzero [ "$rc" != 0 ]
check NEW-stopped-says-how grep -q 'run the same command again' "$W/new1.log"
check NEW-same-command-finishes-it ipc new halfnew
check NEW-finished-verifies ipc verify halfnew
check NEW-finished-is-listed bash -c 'env -i HOME="$1" PATH="$1/.local/bin:/usr/bin:/bin" interplane list | grep -q "^halfnew "' _ "$H"
# leftovers of killed commands: a folder with only a half-made repository, one with a repository and no chain
mkdir -p "$H/$DATA/store/projects/leftover/repo.git.new" "$H/$DATA/store/projects/leftover2/repo.git"
check NEW-over-a-leftover ipc new leftover2

# --- D: import what you choose; share only what is public -----------------------------------------
git init -q -b main "$W/mine" && commit "$W/mine" mine
check D-import-public ipc import "$W/mine" --public
ipc import "$W/mine" mine >/dev/null 2>&1; rc=$?
check D-import-same-name-refused [ "$rc" = 2 ]
check D-import-private ipc import "$W/mine" secret
# an address with a password in it: the password is not written into the signed evidence
printf '[url "%s"]\n\tinsteadOf = https://tok:%s@example.invalid/mine.git\n' "$W/mine" "$PWSEC" > "$H/.gitconfig"
check D-import-url-with-password ipc import "https://tok:$PWSEC@example.invalid/mine.git" withpw
check D-password-not-recorded bash -c '! grep -rqF -e "$2" -e "$3" "$1" && grep -q "^source https://example.invalid/mine.git$" "$1/withpw.import-evidence"' _ "$H/$DATA/records" "$PWHEAD" "$PWTAIL"
rm -f "$H/.gitconfig"
# an import that stops part-way is finished by the same command, and by nothing else
env -i HOME="$H" PATH="$H/.local/bin:/usr/bin:/bin" IPL_TEST_STOP=after-ref interplane import "$W/mine" halfway > "$W/half.log" 2>&1; rc=$?
check D-import-stopped-says-how bash -c '[ "$1" != 0 ] && grep -q "run the same command again" "$2"' _ "$rc" "$W/half.log"
ipc import "$W/notes" halfway >/dev/null 2>&1; rc=$?
check D-other-source-cannot-finish-it [ "$rc" = 2 ]
check D-same-command-finishes-it ipc import "$W/mine" halfway
check D-finished-import-verifies ipc verify halfway
# the same when it stopped before the first record was signed (inside ipl init), and a leftover folder does not stop an import
env -i HOME="$H" PATH="$H/.local/bin:/usr/bin:/bin" IPL_TEST_STOP=after-record interplane import "$W/mine" halfinit > "$W/half2.log" 2>&1; rc=$?
check D-import-stopped-in-init-says-how bash -c '[ "$1" != 0 ] && grep -q "run the same command again" "$2"' _ "$rc" "$W/half2.log"
check D-import-stopped-in-init-finishes ipc import "$W/mine" halfinit
check D-import-stopped-in-init-verifies ipc verify halfinit
check D-import-over-a-leftover ipc import "$W/mine" leftover
check D-import-over-a-leftover-verifies ipc verify leftover
# a private project that has a stray export mark is not served, and the mark is taken away
share_with_stray_mark "$H/.local/bin/interplane" secret
git clone -q "git://127.0.0.1:$port/mine/repo.git" "$W/got-mine" 2>/dev/null
check D-says-only-this-machine grep -q 'Only this machine can reach it' "$W/share-secret.log"
check D-stray-export-mark-is-removed none_of "$H/$DATA/store/projects/secret/repo.git/git-daemon-export-ok"
check D-public-is-served [ "$(git -C "$W/got-mine" log -1 --format=%s 2>/dev/null)" = mine ]
git clone -q "git://127.0.0.1:$port/secret/repo.git" "$W/got-secret" 2>/dev/null; rc=$?
check D-private-is-not-served [ "$rc" != 0 ]
git clone -q "git://127.0.0.1:$port/omega-mv/repo.git" "$W/got-omega" 2>/dev/null; rc=$?
check D-installed-private-is-not-served [ "$rc" != 0 ]
git push -q "git://127.0.0.1:$port/mine/repo.git" HEAD:refs/heads/x 2>/dev/null; rc=$?
check D-share-is-read-only [ "$rc" != 0 ]
stop_share

# --- E: one altered byte in a signed chain is caught ----------------------------------------------
f=$H/$DATA/store/projects/mine/chain.tsv
cp "$f" "$W/chain.bak"; sed -i '1s/PROJECT/PROJECTX/' "$f"
ipc verify mine >/dev/null 2>&1; rc=$?
check E-tamper-caught [ "$rc" = 3 ]
cp "$W/chain.bak" "$f"
check E-restored-verifies ipc verify mine

# --- M: a run that was killed part-way is finished by the next run ----------------------------------
home m
STOP=after-record inst --quick > "$W/m1.log" 2>&1; rc=$?        # the first record is written, not yet signed
check M-stopped-run-fails [ "$rc" = 3 ]
mkdir -p "$H/$DATA/.stage.dead" "$H/$DATA/store/projects/interplane-forge/repo.git.new" "$H/$DATA/interplane.new" "$H/$DATA/install.new"   # what a kill -9 leaves
printf 'half' > "$H/$DATA/records/omega-mv.import-evidence.new"
inst --quick > "$W/m2.log" 2>&1; rc=$?
check M-next-run-finishes [ "$rc" = 0 ]
check M-leftovers-removed none_of "$H/$DATA/.stage.dead" "$H/$DATA/store/projects/interplane-forge/repo.git.new" "$H/$DATA/interplane.new" "$H/$DATA/install.new" "$H/$DATA/records/omega-mv.import-evidence.new"
check M-verify-all ipc verify
check M-three-projects [ "$(wc -l < "$H/$DATA/store/catalog.tsv")" = 3 ]
home m2
STOP=after-ref inst --quick > "$W/m3.log" 2>&1; rc=$?           # the first import is recorded and signed, then killed
check M2-stopped-run-fails [ "$rc" = 3 ]
inst --quick > "$W/m4.log" 2>&1; rc=$?
check M2-next-run-finishes [ "$rc" = 0 ]
check M2-verify-all ipc verify

# --- F: a machine that cannot run Omega gets a plain no, and nothing is written ---------------------
home f; mkdir -p "$W/fakebin"; printf '#!/bin/sh\n[ "$1" = -m ] && echo x86_64 || /usr/bin/uname "$@"\n' > "$W/fakebin/uname"; chmod +x "$W/fakebin/uname"
P="$W/fakebin:/usr/bin:/bin" inst > "$W/f.log" 2>&1; rc=$?
check F-other-cpu-refused [ "$rc" = 2 ]
check F-says-why grep -q '64-bit Arm Linux' "$W/f.log"
check F-wrote-nothing none_of "$H/.local" "$H/.config"

# --- G: a missing program is named, and nothing is written ------------------------------------------
home g; mkdir -p "$W/nossh"
for t in /usr/bin/* /bin/*; do b=$(basename "$t"); [ "$b" = ssh-keygen ] || [ -e "$W/nossh/$b" ] || ln -s "$t" "$W/nossh/$b"; done
P="$W/nossh" inst > "$W/g.log" 2>&1; rc=$?
check G-missing-tool-refused [ "$rc" = 2 ]
check G-names-it grep -q 'missing: ssh-keygen' "$W/g.log"
check G-wrote-nothing none_of "$H/.local" "$H/.config"

# --- H: an omc that is already there is kept ---------------------------------------------------------
home h; mkdir -p "$H/.local/bin"; printf '#!/bin/sh\necho mine\n' > "$H/.local/bin/omc"; chmod +x "$H/.local/bin/omc"
cp "$H/.local/bin/omc" "$H/.local/bin/interplane"
inst --quick > "$W/h.log" 2>&1; rc=$?
check H-installs-exit-0 [ "$rc" = 0 ]
check H-existing-omc-kept [ "$("$H/.local/bin/omc")" = mine ]
check H-says-so grep -q 'kept your existing .*/omc' "$W/h.log"
check H-existing-interplane-kept [ "$("$H/.local/bin/interplane")" = mine ]
check H-says-that-too grep -q 'kept your existing .*/interplane' "$W/h.log"

# --- I: a source without the pinned commit is refused before anything is built or recorded -----------
home i; mkdir -p "$W/badsrc/omega-mv" "$W/badsrc/interplane-forge"
git init -q -b main "$W/bad" && commit "$W/bad" impostor
git clone -q --bare "$W/bad" "$W/badsrc/omega-mv/repo.git"
git clone -q --bare "$SRC/interplane-forge/repo.git" "$W/badsrc/interplane-forge/repo.git"
env -i HOME="$H" PATH=/usr/bin:/bin INTERPLANE_SOURCE="$W/badsrc" sh "$HERE/install.sh" --quick > "$W/i.log" 2>&1; rc=$?
check I-impostor-source-refused [ "$rc" = 3 ]
check I-says-pinned grep -q 'pinned commit' "$W/i.log"
check I-recorded-nothing empty_store
check I-installed-no-compiler none_of "$H/.local/bin/omc" "$H/$DATA/lib/omc" "$H/$DATA/lib/omc-ipl"
# the same for an impostor Interplane beside the real Omega (the copy home a already holds)
home pp; mkdir -p "$W/badsrc2/omega-mv" "$W/badsrc2/interplane-forge"
git clone -q --bare "$W/a/$DATA/store/projects/omega-mv/repo.git" "$W/badsrc2/omega-mv/repo.git"
git clone -q --bare "$W/bad" "$W/badsrc2/interplane-forge/repo.git"
env -i HOME="$H" PATH=/usr/bin:/bin INTERPLANE_SOURCE="$W/badsrc2" sh "$HERE/install.sh" --quick > "$W/pp.log" 2>&1; rc=$?
check P-impostor-interplane-refused [ "$rc" = 3 ]
check P-says-which grep -q 'interplane-forge .* does not have the pinned commit' "$W/pp.log"
check P-recorded-nothing empty_store
check P-built-nothing none_of "$H/$DATA/interplane" "$H/.local/bin/omc"

# --- S: the source has a newer main of Omega; it is brought up, kept out when it is not a descendant, and an
# unreachable source does no harm (home a again: Omega and Interplane are installed there)
H=$W/a
src_update_run "$HERE" a
check S-newer-source-exit-0 [ "$SU_RC" = 0 ]
check S-store-has-the-new-main su_new_main
check S-two-more-chain-lines su_two_more_lines
check S-says-omega-was-brought-up grep -q "ok: omega-mv brought up to ${SU_NEW:0:12}" "$W/su-a.log"
check S-forge-is-up-to-date grep -q 'ok: interplane-forge is up to date' "$W/su-a.log"
check S-verify-all ipc verify
h0=$(store_hash)
SOURCE=$W/badsrc inst --quick > "$W/s2.log" 2>&1; rc=$?
check S-unrelated-source-exit-0 [ "$rc" = 0 ]
check S-unrelated-source-is-said grep -q 'main of omega-mv at the source does not descend from your copy; using your copy' "$W/s2.log"
check S-unrelated-source-changes-nothing [ "$(store_hash)" = "$h0" ]
check S-unrelated-source-keeps-main su_new_main
SOURCE=/nonexistent-source inst --quick > "$W/s3.log" 2>&1; rc=$?
check S-unreachable-source-exit-0 [ "$rc" = 0 ]
check S-unreachable-source-is-said grep -q 'could not reach /nonexistent-source/omega-mv/repo.git' "$W/s3.log"
check S-unreachable-source-changes-nothing [ "$(store_hash)" = "$h0" ]
check S-verify-all-after ipc verify

# --- T: checkouts that a kill left half-made (the store tool's tree, the command's tree) are made again
rm -rf "$H/$DATA/interplane/ipl" "$H/$DATA/interplane/.git/index" "$H/$DATA/install/bin"
inst --quick > "$W/t.log" 2>&1; rc=$?
check T-killed-checkouts-exit-0 [ "$rc" = 0 ]
check T-says-the-old-ones-are-kept grep -q 'was not as it should be; it is kept as' "$W/t.log"
check T-tool-is-whole test -f "$H/$DATA/interplane/ipl/ipl"
check T-command-is-whole test -f "$H/$DATA/install/bin/interplane"
check T-verify-all ipc verify
check T-list-works ipc list

# --- L: a newer installer brings an existing install up to date (home a again) ----------------------
H=$W/a
git clone -q "$HERE" "$W/up"; printf '# upgraded\n' >> "$W/up/bin/interplane"; git -C "$W/up" -c user.name=t -c user.email=t@t commit -q -am newer
upnew=$(git -C "$W/up" rev-parse HEAD)
lines=$(wc -l < "$H/$DATA/store/projects/interplane-install/chain.tsv")
INSTALLER=$W/up inst --quick > "$W/l.log" 2>&1; rc=$?
check L-upgrade-exit-0 [ "$rc" = 0 ]
check L-store-has-new-head [ "$(git --git-dir="$H/$DATA/store/projects/interplane-install/repo.git" rev-parse main)" = "$upnew" ]
check L-new-head-is-a-signed-landing [ "$(wc -l < "$H/$DATA/store/projects/interplane-install/chain.tsv")" = $((lines + 2)) ]
check L-command-is-the-new-one grep -q '^# upgraded' "$H/$DATA/install/bin/interplane"
check L-others-untouched grep -q 'ok: omega-mv is up to date' "$W/l.log"
check L-final-line-names-the-checkout-head [ "$(grep '^Installer:' "$W/l.log" | tail -n 1)" = "Installer:   interplane-install ${upnew:0:12}" ]
check L-verify-all ipc verify
# an older installer run afterwards is refused, and nothing is changed (it would put its older pins under a newer store)
h1=$(store_hash)
inst --quick > "$W/l2.log" 2>&1; rc=$?
check L-older-installer-refused [ "$rc" = 3 ]
check L-older-installer-says-the-newer-one-is-there grep -q 'your store already has a newer installer' "$W/l2.log"
check L-older-installer-changes-nothing [ "$(store_hash)" = "$h1" ]
check L-older-installer-keeps-new-head [ "$(git --git-dir="$H/$DATA/store/projects/interplane-install/repo.git" rev-parse main)" = "$upnew" ]
# an installer that neither contains nor continues the one in the store: its pins are installed, the store keeps its own installer, and the last lines say so
git clone -q "$HERE" "$W/ldiv"; printf '# sideways\n' >> "$W/ldiv/bin/interplane"; git -C "$W/ldiv" -c user.name=t -c user.email=t@t commit -q -am sideways
INSTALLER=$W/ldiv inst --quick > "$W/l3.log" 2>&1; rc=$?
check L-diverged-installer-exit-0 [ "$rc" = 0 ]
check L-diverged-installer-keeps-the-stores-head [ "$(git --git-dir="$H/$DATA/store/projects/interplane-install/repo.git" rev-parse main)" = "$upnew" ]
check L-diverged-installer-says-whose-pins-were-installed grep -q "^             (this run's compilers and store tool are the pins of installer $(git -C "$W/ldiv" rev-parse HEAD | cut -c1-12)," "$W/l3.log"

# --- J: an owner pin for another key is never overwritten -------------------------------------------
home j; mkdir -p "$H/.config/interplane"; printf '* SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n' > "$H/.config/interplane/owner-pins"
pin=$(sha256sum < "$H/.config/interplane/owner-pins")
inst --quick > "$W/j.log" 2>&1; rc=$?
check J-other-owner-refused [ "$rc" = 3 ]
check J-pin-unchanged [ "$(sha256sum < "$H/.config/interplane/owner-pins")" = "$pin" ]
check J-recorded-nothing empty_store

# --- K: a compiler whose SHA-256 is not the pinned one is refused (mutant of this installer) ---------
home k; git clone -q "$HERE" "$W/mut"
sed -i 's/^OMEGA_RELEASE_OMC_SHA256=.*/OMEGA_RELEASE_OMC_SHA256=0000000000000000000000000000000000000000000000000000000000000000/' "$W/mut/install.sh"
check K-mutant-is-a-mutant bash -c '! cmp -s "$1" "$2"' _ "$HERE/install.sh" "$W/mut/install.sh"
git -C "$W/mut" -c user.name=t -c user.email=t@t commit -q -am mutant
INSTALLER=$W/mut inst --quick > "$W/k.log" 2>&1; rc=$?
check K-wrong-compiler-refused [ "$rc" = 3 ]
check K-says-sha grep -q "SHA-256 is not the pinned one" "$W/k.log"
check K-recorded-nothing empty_store
check K-installed-nothing none_of "$H/.local/bin/omc" "$H/$DATA/lib/omc"

# --- O: the same for the compiler the store tool is built with ---------------------------------------
home o; git clone -q "$HERE" "$W/mut2"
sed -i 's/IPL_OMC_SHA=\$(pin omc-sha256)/IPL_OMC_SHA=00/' "$W/mut2/install.sh"
check O-mutant-is-a-mutant grep -q 'IPL_OMC_SHA=00;' "$W/mut2/install.sh"
git -C "$W/mut2" -c user.name=t -c user.email=t@t commit -q -am mutant
INSTALLER=$W/mut2 inst --quick > "$W/o.log" 2>&1; rc=$?
check O-wrong-store-compiler-refused [ "$rc" = 3 ]
check O-says-which grep -q "store tool's compiler is not the one ipl/PIN names" "$W/o.log"
check O-recorded-nothing empty_store
check O-built-nothing none_of "$H/$DATA/interplane" "$H/$DATA/lib/omc-ipl"

# --- N: the piped form (no clone of this installer on the machine): it fetches itself ----------------
home n
case $SRC in
/*) S3=$W/src3; mkdir -p "$S3/interplane-install"; ln -s "$SRC/omega-mv" "$S3/omega-mv"; ln -s "$SRC/interplane-forge" "$S3/interplane-forge"
	git clone -q --bare "$HERE" "$S3/interplane-install/repo.git" ;;
*) S3=$SRC ;;
esac
( cd "$H" && env -i HOME="$H" PATH=/usr/bin:/bin INTERPLANE_SOURCE="$S3" sh -s -- --quick < "$HERE/install.sh" ) > "$W/n.log" 2>&1; rc=$?
check N-piped-install-exit-0 [ "$rc" = 0 ]
check N-fetched-itself grep -q 'downloading interplane-install' "$W/n.log"
check N-verify-all ipc verify
invariants "$W/n.log"

# --- Q: a store where you say ------------------------------------------------------------------------
home q
inst --quick --store "$H/mystore" > "$W/q.log" 2>&1; rc=$?
check Q-store-option-exit-0 [ "$rc" = 0 ]
check Q-store-is-there [ "$(wc -l < "$H/mystore/catalog.tsv")" = 3 ]
check Q-no-default-store none_of "$H/$DATA/store"
check Q-command-uses-it bash -c '[ "$(env -i HOME="$1" PATH="$1/.local/bin:/usr/bin:/bin" interplane where | sed -n "s/^store  //p")" = "$1/mystore" ]' _ "$H"
inst --quick > "$W/q2.log" 2>&1; rc=$?
check Q-rerun-exit-0 [ "$rc" = 0 ]
check Q-rerun-remembers-it none_of "$H/$DATA/store"
inst --quick --store "$H/other" > "$W/q3.log" 2>&1; rc=$?
check Q-other-store-refused-exit-1 [ "$rc" = 1 ]
check Q-refusal-names-the-store grep -q "your store is already $H/mystore" "$W/q3.log"
check Q-other-store-not-made none_of "$H/other" "$H/$DATA/store"
check Q-config-unchanged [ "$(sed -n 's/^store=//p' "$H/.config/interplane/config")" = "$H/mystore" ]
# an existing folder given as the store is made private, and the run says so
home q2; mkdir -m 755 "$H/shared"
inst --quick --store "$H/shared" > "$W/q4.log" 2>&1; rc=$?
check Q-existing-folder-exit-0 [ "$rc" = 0 ]
check Q-existing-folder-made-private mode_is 700 "$H/shared"
check Q-existing-folder-says-so grep -q "^note: $H/shared already exists and was accessible to other accounts (mode 755)" "$W/q4.log"
# a folder that already has other files is not a store: refused, and left as it was
home q3; mkdir -m 755 "$H/docs"; printf 'mine\n' > "$H/docs/a.txt"
inst --quick --store "$H/docs" > "$W/q5.log" 2>&1; rc=$?
check Q-non-store-folder-refused-exit-1 [ "$rc" = 1 ]
check Q-non-store-folder-says-why grep -q 'already has files in it and is not an Interplane store' "$W/q5.log"
check Q-non-store-folder-unchanged mode_is 755 "$H/docs"
check Q-non-store-folder-gets-nothing none_of "$H/docs/projects" "$H/docs/catalog.tsv" "$H/.local" "$H/.config"

# --- R: a key you already have, even without its public half -----------------------------------------
home r; mkdir -p "$H/.config/interplane"; ssh-keygen -q -t ed25519 -N '' -f "$H/.config/interplane/owner-key"
fp=$(ssh-keygen -lf "$H/.config/interplane/owner-key.pub" | awk '{print $2}'); rm "$H/.config/interplane/owner-key.pub"
inst --quick > "$W/r.log" 2>&1; rc=$?
check R-existing-key-exit-0 [ "$rc" = 0 ]
check R-your-key-is-the-owner grep -qx "\* $fp" "$H/.config/interplane/owner-pins"
check R-verify-all ipc verify

# an owner key whose public half is empty (a kill, or a failed ssh-keygen -y) is made again
home r2; mkdir -p "$H/.config/interplane"; ssh-keygen -q -t ed25519 -N '' -f "$H/.config/interplane/owner-key"
fp=$(ssh-keygen -lf "$H/.config/interplane/owner-key.pub" | awk '{print $2}'); : > "$H/.config/interplane/owner-key.pub"
inst --quick > "$W/r2.log" 2>&1; rc=$?
check R-empty-pub-exit-0 [ "$rc" = 0 ]
check R-empty-pub-is-made-again [ "$(ssh-keygen -lf "$H/.config/interplane/owner-key.pub" | awk '{print $2}')" = "$fp" ]
check R-empty-pub-leaves-no-new-file none_of "$H/.config/interplane/owner-key.pub.new" "$H/.config/interplane/owner-pins.new"

# --- U: the clone form installs exactly the commit that is checked out, not a branch, and says what it leaves out
home u; git clone -q "$HERE" "$W/det"; git -C "$W/det" checkout -q --detach; git -C "$W/det" branch -q -D main
printf '# detached\n' >> "$W/det/bin/interplane"; git -C "$W/det" -c user.name=t -c user.email=t@t commit -q -am detached
printf '# not committed\n' >> "$W/det/README.md"
INSTALLER=$W/det inst --quick > "$W/u.log" 2>&1; rc=$?
dethead=$(git -C "$W/det" rev-parse HEAD)
check U-detached-checkout-exit-0 [ "$rc" = 0 ]
check U-store-has-the-checkout-head [ "$(git --git-dir="$H/$DATA/store/projects/interplane-install/repo.git" rev-parse main)" = "$dethead" ]
check U-command-is-the-checkout-head [ "$(git -C "$H/$DATA/install" rev-parse HEAD)" = "$dethead" ]
check U-says-uncommitted-is-left-out grep -q 'uncommitted changes to tracked files; they are not installed' "$W/u.log"
check U-final-line-names-it [ "$(grep '^Installer:' "$W/u.log" | tail -n 1)" = "Installer:   interplane-install ${dethead:0:12}" ]
check U-uncommitted-is-not-in-the-command bash -c '! grep -q "^# not committed" "$1/README.md"' _ "$H/$DATA/install"

# --- W: a password or token in the source address is never printed or written
home w
pw_run "$HERE" w
check W-password-source-exit-0 [ "$PW_RC" = 0 ]
check W-used-that-source grep -q '^downloading omega-mv from https://example.invalid ' "$W/$PW_LOG"
check W-evidence-holds-the-address-without-it grep -qx 'source https://example.invalid/omega-mv/repo.git' "$H/$DATA/records/omega-mv.import-evidence"
check W-no-password-anywhere pw_clean
check W-verify-all ipc verify

# --- X: the clone form through a symlinked workspace, from a pipe inside a clone, from a copy -----------
# (review 3: a symlinked path turned the clone form into a download without a word)
home x
mkdir -p "$W/xreal" && ln -s "$W/xreal" "$W/xlink" && git clone -q "$HERE" "$W/xreal/inst"
SX=$W/srcx; mkdir -p "$SX/omega-mv" "$SX/interplane-forge" "$SX/interplane-install"
git clone -q --bare "$W/a/$DATA/store/projects/omega-mv/repo.git" "$SX/omega-mv/repo.git"
git clone -q --bare "$W/a/$DATA/store/projects/interplane-forge/repo.git" "$SX/interplane-forge/repo.git"
git clone -q "$HERE" "$W/xother"; printf '# the source serves another installer\n' >> "$W/xother/bin/interplane"
git -C "$W/xother" -c user.name=t -c user.email=t@t commit -q -am other
git clone -q --bare "$W/xother" "$SX/interplane-install/repo.git"
xhead=$(git -C "$W/xreal/inst" rev-parse HEAD); xother=$(git -C "$W/xother" rev-parse HEAD); xphys=$(cd "$W/xreal/inst" && pwd -P)
INSTALLER=$W/xlink/inst SOURCE=$SX inst --quick > "$W/x1.log" 2>&1; rc=$?
check X-symlinked-workspace-exit-0 [ "$rc" = 0 ]
check X-symlinked-workspace-installs-the-checkout [ "$(store_install_main)" = "$xhead" ]
check X-symlinked-workspace-is-the-clone-form grep -q "^ok: this installer is $xphys at ${xhead:0:12}" "$W/x1.log"
check X-symlinked-workspace-does-not-download bash -c '! grep -q "not run from a checkout" "$1"' _ "$W/x1.log"
# the same through a symlink to install.sh itself
home x1b; mkdir -p "$W/xfile"; ln -s "$W/xreal/inst/install.sh" "$W/xfile/install.sh"
INSTALLER=$W/xfile SOURCE=$SX inst --quick > "$W/x1b.log" 2>&1; rc=$?
check X-symlinked-file-exit-0 [ "$rc" = 0 ]
check X-symlinked-file-installs-the-checkout [ "$(store_install_main)" = "$xhead" ]
# piped from a folder that is a clone: the piped form, said so, and the source's installer is the one installed
home x2
( cd "$W/xreal/inst" && env -i HOME="$H" PATH=/usr/bin:/bin INTERPLANE_SOURCE="$SX" sh -s -- --quick < install.sh ) > "$W/x2.log" 2>&1; rc=$?
check X-piped-in-a-clone-exit-0 [ "$rc" = 0 ]
check X-piped-in-a-clone-takes-the-sources-installer [ "$(store_install_main)" = "$xother" ]
check X-piped-in-a-clone-says-so grep -q 'not run from a checkout' "$W/x2.log"
invariants "$W/x2.log"
# a copy of the files with no Git checkout behind it is refused (never replaced by a download), and nothing is written
home x3; mkdir -p "$W/xcopy"; cp -R "$W/xreal/inst/." "$W/xcopy/"; rm -rf "$W/xcopy/.git"
INSTALLER=$W/xcopy SOURCE=$SX inst --quick > "$W/x3.log" 2>&1; rc=$?
check X-a-copy-is-refused [ "$rc" = 3 ]
check X-a-copy-says-why grep -q 'is not a Git checkout of it' "$W/x3.log"
check X-a-copy-does-not-download bash -c '! grep -q "downloading interplane-install" "$1"' _ "$W/x3.log"
check X-a-copy-wrote-nothing none_of "$H/.local" "$H/.config"
# a lone install.sh with no checkout beside it is the piped form: it says so and takes the source's installer
home x4; mkdir -p "$W/xlone"; cp "$W/xreal/inst/install.sh" "$W/xlone/install.sh"
INSTALLER=$W/xlone SOURCE=$SX inst --quick > "$W/x4.log" 2>&1; rc=$?
check X-a-lone-file-exit-0 [ "$rc" = 0 ]
check X-a-lone-file-takes-the-sources-installer [ "$(store_install_main)" = "$xother" ]
check X-a-lone-file-says-so grep -q 'not run from a checkout' "$W/x4.log"

# --- V: an install.sh with changes that are not committed decides what is installed, so it is refused ---
# edited_run BASE NAME: a clone of BASE with one uncommitted line added to install.sh, run in a fresh home (sets EV_RC)
edited_run() { home "$2"; rm -rf "$W/ev-$2"; git clone -q "$1" "$W/ev-$2"; printf '# my note\n' >> "$W/ev-$2/install.sh"; INSTALLER=$W/ev-$2 inst --quick > "$W/ev-$2.log" 2>&1; EV_RC=$?; }
edited_run "$HERE" v
check V-edited-install-is-refused [ "$EV_RC" = 3 ]
check V-says-what-to-do grep -q 'it has changes that are not committed' "$W/ev-v.log"
check V-edited-install-wrote-nothing none_of "$H/.local" "$H/.config"
git -C "$W/ev-v" -c user.name=t -c user.email=t@t commit -q -am note
INSTALLER=$W/ev-v inst --quick > "$W/v2.log" 2>&1; rc=$?
check V-committed-it-installs [ "$rc" = 0 ]
check V-committed-store-has-that-commit [ "$(store_install_main)" = "$(git -C "$W/ev-v" rev-parse HEAD)" ]

# --- Y: the next Omega release (review 3: a changed pin left the first omc in ~/.local/bin for good) -----
# next_release: from the store of the home H, a source that serves the next Omega release (one more omega-mv
# commit whose seed/out/omc is one byte longer) and an installer, a child of this one, pinned to it.
# Sets NEXT_SRC, NEXT_INST, NEXT_COMMIT, NEXT_SHA.
next_release() {
	local sp=$H/$DATA/store/projects g mode blob tree
	NEXT_SRC=$W/srcy; rm -rf "$NEXT_SRC" "$W/ynext" "$W/idx-y"; mkdir -p "$NEXT_SRC/omega-mv" "$NEXT_SRC/interplane-forge"
	git clone -q --bare "$sp/interplane-forge/repo.git" "$NEXT_SRC/interplane-forge/repo.git"
	git clone -q --bare "$sp/omega-mv/repo.git" "$NEXT_SRC/omega-mv/repo.git"
	g=$NEXT_SRC/omega-mv/repo.git
	mode=$(git --git-dir="$g" ls-tree main seed/out/omc | cut -d' ' -f1)
	{ git --git-dir="$g" show main:seed/out/omc; printf x; } > "$W/omc-next"
	NEXT_SHA=$(sha256sum < "$W/omc-next" | cut -d' ' -f1)
	blob=$(git --git-dir="$g" hash-object -w "$W/omc-next")
	GIT_INDEX_FILE=$W/idx-y git --git-dir="$g" read-tree main
	GIT_INDEX_FILE=$W/idx-y git --git-dir="$g" update-index --add --cacheinfo "$mode,$blob,seed/out/omc"
	tree=$(GIT_INDEX_FILE=$W/idx-y git --git-dir="$g" write-tree)
	NEXT_COMMIT=$(git --git-dir="$g" -c user.name=t -c user.email=t@t commit-tree "$tree" -p main -m "next release")
	git --git-dir="$g" update-ref refs/heads/main "$NEXT_COMMIT"
	git clone -q "$HERE" "$W/ynext"
	sed -i -e "s/^OMEGA_RELEASE=.*/OMEGA_RELEASE=$NEXT_COMMIT/" -e "s/^OMEGA_RELEASE_OMC_SHA256=.*/OMEGA_RELEASE_OMC_SHA256=$NEXT_SHA/" "$W/ynext/install.sh"
	git -C "$W/ynext" -c user.name=t -c user.email=t@t commit -q -am "next Omega release"
	NEXT_INST=$W/ynext
}
home y
inst --quick > "$W/y1.log" 2>&1; rc=$?
check Y-first-install-exit-0 [ "$rc" = 0 ]
next_release
INSTALLER=$NEXT_INST SOURCE=$NEXT_SRC inst --quick > "$W/y2.log" 2>&1; rc=$?
check Y-upgrade-exit-0 [ "$rc" = 0 ]
check Y-omc-in-bin-is-the-new-release [ "$(bin_omc_sha)" = "$NEXT_SHA" ]
check Y-says-it-updated grep -q "^updated $H/.local/bin/omc to the compiler of Omega $NEXT_COMMIT" "$W/y2.log"
check Y-final-line-names-the-new-omc grep -q "^Omega:       $H/.local/bin/omc " "$W/y2.log"
check Y-store-has-the-new-omega [ "$(git --git-dir="$H/$DATA/store/projects/omega-mv/repo.git" rev-parse main)" = "$NEXT_COMMIT" ]
# the installer of the old release run again is refused: nothing goes back
h1=$(store_hash)
SOURCE=$NEXT_SRC inst --quick > "$W/y3.log" 2>&1; rc=$?
check Y-older-installer-refused [ "$rc" = 3 ]
check Y-older-installer-left-the-new-omc [ "$(bin_omc_sha)" = "$NEXT_SHA" ]
check Y-older-installer-left-the-new-compiler-in-lib [ "$(sha256sum < "$H/$DATA/lib/omc" | cut -d' ' -f1)" = "$NEXT_SHA" ]
check Y-older-installer-left-the-store [ "$(store_hash)" = "$h1" ]
# an omc of your own is kept through the upgrade: one that was there first, and one you put in place afterwards
home y2; mkdir -p "$H/.local/bin"; printf '#!/bin/sh\necho mine\n' > "$H/.local/bin/omc"; chmod +x "$H/.local/bin/omc"
inst --quick > /dev/null 2>&1
INSTALLER=$NEXT_INST SOURCE=$NEXT_SRC inst --quick > "$W/y4.log" 2>&1; rc=$?
check Y-own-omc-upgrade-exit-0 [ "$rc" = 0 ]
check Y-own-omc-is-kept [ "$("$H/.local/bin/omc")" = mine ]
check Y-own-omc-says-so grep -q '^kept your existing .*/omc' "$W/y4.log"
check Y-own-omc-final-line-says-so grep -q '^Omega:       your own .*/omc is kept' "$W/y4.log"
home y3
inst --quick > /dev/null 2>&1
rm -f "$H/.local/bin/omc"; printf '#!/bin/sh\necho mine\n' > "$H/.local/bin/omc"; chmod +x "$H/.local/bin/omc"
INSTALLER=$NEXT_INST SOURCE=$NEXT_SRC inst --quick > "$W/y5.log" 2>&1; rc=$?
check Y-replaced-omc-upgrade-exit-0 [ "$rc" = 0 ]
check Y-replaced-omc-is-kept [ "$("$H/.local/bin/omc")" = mine ]
# a piped installer whose pins are not the pins of the installer the source serves is refused before anything is built or recorded
mkdir -p "$NEXT_SRC/interplane-install"; git clone -q --bare "$NEXT_INST" "$NEXT_SRC/interplane-install/repo.git"
home y4
( cd "$H" && env -i HOME="$H" PATH=/usr/bin:/bin INTERPLANE_SOURCE="$NEXT_SRC" sh -s -- --quick < "$HERE/install.sh" ) > "$W/y6.log" 2>&1; rc=$?
check Y-piped-with-other-pins-is-refused [ "$rc" = 3 ]
check Y-piped-with-other-pins-says-why grep -q 'is not the one it would put in your store' "$W/y6.log"
check Y-piped-with-other-pins-built-and-recorded-nothing none_of "$H/$DATA/interplane" "$H/.local/bin/omc" "$H/$DATA/lib/omc"
check Y-piped-with-other-pins-recorded-no-project empty_store

# --- GV: a git that is too old is named, and nothing is written -----------------------------------------
home gv; mkdir -p "$W/oldgit"
printf '#!/bin/sh\nif [ "$1" = --version ]; then echo "git version 2.25.1"; else exec /usr/bin/git "$@"; fi\n' > "$W/oldgit/git"; chmod +x "$W/oldgit/git"
P="$W/oldgit:/usr/bin:/bin" inst --quick > "$W/gv.log" 2>&1; rc=$?
check GV-old-git-refused [ "$rc" = 2 ]
check GV-names-the-version grep -q 'git 2.25 is too old: this installer needs git 2.29' "$W/gv.log"
check GV-wrote-nothing none_of "$H/.local" "$H/.config"

# --- GET: a working copy of a private project follows your umask and says when others can read it (home a) ---
H=$W/a
( umask 022 && ipc get secret "$W/got-open" ) > "$W/get1.log" 2>&1
check GET-private-open-says-so grep -q '^note: secret is a private project, and .* is accessible to other accounts' "$W/get1.log"
check GET-private-open-follows-umask mode_is 755 "$W/got-open"
( umask 077 && ipc get secret "$W/got-closed" ) > "$W/get2.log" 2>&1
check GET-private-closed-has-no-note bash -c '! grep -q "^note:" "$1"' _ "$W/get2.log"
check GET-private-closed-follows-umask mode_is 700 "$W/got-closed"
( umask 022 && ipc get mine "$W/got-pub" ) > "$W/get3.log" 2>&1
check GET-public-has-no-note bash -c '! grep -q "^note:" "$1"' _ "$W/get3.log"

# --- mutants: the gate's own cases must fail against an installer with one fault each ---------------
# The invariants are not run on these (they are expected to be wrong).
INV=0
# mutate NAME FILE SED-EXPR: a copy of MUTBASE (this repository unless set) with that one edit, committed on its main (MUT)
MUTBASE=$HERE
mutate() {
	MUT=$W/mut-$1
	git clone -q "$MUTBASE" "$MUT"
	sed -i "$3" "$MUT/$2"
	check "MUT-$1-is-a-mutant" bash -c '! cmp -s "$1" "$2"' _ "$MUTBASE/$2" "$MUT/$2"
	git -C "$MUT" -c user.name=t -c user.email=t@t commit -q -am "mutant $1"
	nmut=$((nmut + 1))
}
# (i) the update of main from the source removed: S must fail
mutate no-source-fetch install.sh 's#--no-write-fetch-head "\$SRC/\$1/repo.git" "+refs/heads/main:refs/heads/source"#--no-write-fetch-head "/nonexistent/\$1.git" "+refs/heads/main:refs/heads/source"#'
home mu1; inst --quick > /dev/null 2>&1
src_update_run "$MUT" mu1
check MUT-no-source-fetch-run-finished [ "$SU_RC" = 0 ]
kill_check MUT-no-source-fetch-fails-S-store-has-the-new-main su_new_main
# (ii) the removal of export marks in share removed: the stray-mark case must fail
mutate no-mark-removal bin/interplane 's#; rm -f "\$d/repo.git/git-daemon-export-ok"##'
home mu2; inst --quick > /dev/null 2>&1; ipc new pub --public > /dev/null 2>&1
share_with_stray_mark "$MUT/bin/interplane" omega-mv
stop_share
kill_check MUT-no-mark-removal-fails-D-stray-export-mark-is-removed none_of "$H/$DATA/store/projects/omega-mv/repo.git/git-daemon-export-ok"
# (iii) the removal of the password from the shown source removed: the password case must fail
mutate no-shown install.sh 's/^SHOWN=.*/SHOWN=$SRC/'
home mu3
pw_run "$MUT" mu3
check MUT-no-shown-run-finished [ "$PW_RC" = 0 ]
kill_check MUT-no-shown-fails-W-no-password-anywhere pw_clean
# (iv) an omc this installer put there earlier is never replaced: the next-release case must fail
MUTBASE=$W/ynext
mutate omc-never-replaced install.sh 's#elif \[ -n "\$OMCCUR" \] \&\& grep -qxF#elif false \&\& grep -qxF#'
MUTBASE=$HERE
home mu4; inst --quick > /dev/null 2>&1
INSTALLER=$MUT SOURCE=$NEXT_SRC inst --quick > "$W/mu4.log" 2>&1; rc=$?
check MUT-omc-never-replaced-run-finished [ "$rc" = 0 ]
kill_check MUT-omc-never-replaced-fails-Y-omc-in-bin-is-the-new-release [ "$(bin_omc_sha)" = "$NEXT_SHA" ]
# the invariants themselves catch it too (this is the tool broken once: they must say what is wrong)
INSTALLER=$MUT check INV-catches-an-omc-of-ours-left-stale not inv_holds "$W/mu4.log"
# (v) the checkout found by its logical path instead of its physical one: the symlinked workspace case must fail
mutate logical-path install.sh 's#ME=\$(dirname "\$(realpath "\$0")")#ME=$(cd "$(dirname "$0")" \&\& pwd)#'
rm -rf "$W/xreal/mutinst"; git clone -q "$MUT" "$W/xreal/mutinst"
home mu5; INSTALLER=$W/xlink/mutinst SOURCE=$SX inst --quick > "$W/mu5.log" 2>&1
kill_check MUT-logical-path-fails-X-symlinked-workspace-installs-the-checkout [ "$(store_install_main)" = "$(git -C "$W/xreal/mutinst" rev-parse HEAD)" ]
# (vi) an edited install.sh accepted: the edited-installer case must fail
mutate allow-edited-install install.sh 's#\[ -n "\$myblob" \] \&\& \[ "\$myblob" = "\$cblob" \] ||#true ||#'
edited_run "$MUT" mu6
kill_check MUT-allow-edited-install-fails-V-edited-install-is-refused [ "$EV_RC" = 3 ]
# (vii) an installer older than the one in the store accepted: the older-installer case must fail
mutate allow-older install.sh 's#if \[ -n "\$have" \] \&\&#if false \&\&#'
rm -rf "$W/mut7up"; git clone -q "$MUT" "$W/mut7up"; printf '# newer\n' >> "$W/mut7up/bin/interplane"; git -C "$W/mut7up" -c user.name=t -c user.email=t@t commit -q -am newer
home mu7; INSTALLER=$W/mut7up inst --quick > /dev/null 2>&1
INSTALLER=$MUT inst --quick > "$W/mu7.log" 2>&1; rc=$?
kill_check MUT-allow-older-fails-L-older-installer-refused [ "$rc" = 3 ]
# (viii) a password with an @ in it cut at the first @: the password case must fail
mutate first-at install.sh 's#\[^/\]\*@#[^/@]*@#'
home mu8
pw_run "$MUT" mu8
check MUT-first-at-run-finished [ "$PW_RC" = 0 ]
kill_check MUT-first-at-fails-W-no-password-anywhere pw_clean
# (ix) the installer that runs and the one recorded may have other pins: the other-pins case must fail
mutate allow-other-pins install.sh 's#\[ "\$STOREPINS" = #true || [ "$STOREPINS" = #'
home mu9
( cd "$H" && env -i HOME="$H" PATH=/usr/bin:/bin INTERPLANE_SOURCE="$NEXT_SRC" sh -s -- --quick < "$MUT/install.sh" ) > "$W/mu9.log" 2>&1; rc=$?
kill_check MUT-allow-other-pins-fails-Y-piped-with-other-pins-is-refused [ "$rc" = 3 ]
echo "host: $(uname -sm), $(git --version), $(ssh -V 2>&1), $(bash --version | head -n 1)"
# every kind of defect in tests/LESSONS.tsv has at least one passing case of each name it lists
while IFS="$(printf '\t')" read -r kind what prefixes; do
	case $kind in '' | '#'*) continue ;; esac
	for p in $(printf '%s' "$prefixes" | tr ',' ' '); do
		if grep -q "^$p" "$W/names"; then ok "LESSON-$kind-has-a-case-$p"; else no "LESSON-$kind-has-no-case-$p"; fi
	done
done < "$HERE/tests/LESSONS.tsv"
if [ "$fail" = 0 ] && [ "$nmut" -gt 0 ] && [ "$killed" = "$nmut" ]; then echo "GATE PASS cases=$pass mutants_killed=$killed"; else echo "GATE FAIL pass=$pass fail=$fail mutants_killed=$killed of $nmut"; for l in "$W"/*.log; do echo "--- $l"; tail -n 5 "$l"; done; exit 1; fi
