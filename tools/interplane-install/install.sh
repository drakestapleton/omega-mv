#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# install.sh: put Omega and your own Interplane on this machine, owned by you.
# What it does and what it needs: `sh install.sh --help`. That text is in usage() below, in one
# place, so it also works when this file is piped into sh.
# Exit: 0 done; 1 usage; 2 this machine cannot run it (says why); 3 a download or check failed.
# This file is POSIX shell because it has to run before Omega exists on the machine.
set -eu
umask 077

# The pins: the Omega release whose compiler becomes `omc`, and the Interplane forge commit whose
# store tool (ipl/) is built. The compiler the store tool needs is read from that commit's ipl/PIN.
# Git ids are SHA-1; the compilers are also pinned by SHA-256, and that stays: it is what checks the
# binary that is run, whatever git says about the commit.
OMEGA_RELEASE=3086ed3ca1061b2625a48d175cd5ac990e783655
OMEGA_RELEASE_OMC_SHA256=34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3
FORGE_COMMIT=be780afc754657aba010a2f14e6c0c0b14926bac

say() { printf '%s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }
die() { code=$1; shift; printf 'interplane install: %s\n' "$*" >&2; exit "$code"; }
usage() {
	cat <<'EOF'
install.sh: put Omega and your own Interplane on this machine, owned by you.

  sh install.sh [--store DIR] [--quick] [--help]

What it does, in order. Nothing is sent anywhere; it only downloads.
  1. checks this machine can run Omega's compiler (64-bit Arm Linux today) and has the tools
     Interplane uses (bash, git 2.29 or newer, ssh-keygen, flock and the usual coreutils)
  2. downloads the Omega and Interplane source with plain git from interplane.io (on a later run,
     only what is new since your store's copy). Run by name from a clone of this repository, it
     installs exactly the commit you checked out, and refuses when install.sh itself has changes that
     are not committed; run through a pipe, it takes this installer from the source
  3. takes the Omega compiler out of the source at the release commit pinned in this file and checks
     its SHA-256; takes the compiler Interplane's store tool is pinned to the same way
  4. builds Interplane's store tool from source with that compiler and runs its own test gate
     (81 seconds on a DGX Spark; --quick skips it)
  5. makes your owner key (Ed25519, stays on this machine) unless you already have one
  6. puts Omega, Interplane and this installer in your store as your own private projects, each
     with a signed first record; on a later run, records their newest heads as signed landings
  7. installs `omc` and `interplane` in ~/.local/bin (a file you put there yourself is kept; an omc
     this installer put there earlier is replaced by the new release's)
Running it again finishes what an earlier run left, brings the three projects up to the newest
main the source serves (what is built and installed stays the pinned commits), and changes nothing
else. Your store and everything in ~/.config/interplane are readable only by you. A store is chosen
once: --store with a different folder than the one already configured is refused, and so is a
folder that already has other files in it. An installer older than the one in your store is refused.

Environment: INTERPLANE_SOURCE (where to clone from, default https://interplane.io/projects; a
directory of NAME/repo.git also works; a password or token in it is never printed or written),
XDG_DATA_HOME, XDG_CONFIG_HOME, INTERPLANE_BIN.
Exit: 0 done; 1 usage; 2 this machine cannot run it (says why); 3 a download or check failed.
EOF
}

SRC=${INTERPLANE_SOURCE:-https://interplane.io/projects}
# SRC is only the address git downloads from. Everything printed or written says SHOWN, which has
# any password or token in the address taken out.
SHOWN=$(printf '%s' "$SRC" | sed 's#^\([a-z+]*://\)[^/]*@#\1#')
DATA=${XDG_DATA_HOME:-$HOME/.local/share}/interplane
CONF=${XDG_CONFIG_HOME:-$HOME/.config}/interplane
BIN=${INTERPLANE_BIN:-$HOME/.local/bin}
STORE=
QUICK=0
while [ $# -gt 0 ]; do
	case $1 in
	--store) [ $# -ge 2 ] || die 1 "--store needs a directory"; STORE=$2; shift 2 ;;
	--quick) QUICK=1; shift ;;
	-h | --help) usage; exit 0 ;;
	*) die 1 "unknown option $1 (try --help)" ;;
	esac
done
: "${HOME:?set HOME to your home directory}"

# --- 1. this machine ---------------------------------------------------------------------------
step "Checking this machine"
os=$(uname -s); arch=$(uname -m)
if [ "$os" != Linux ] || { [ "$arch" != aarch64 ] && [ "$arch" != arm64 ]; }; then
	die 2 "Omega's compiler runs on 64-bit Arm Linux today (for example a Raspberry Pi 4 or 5 with a
64-bit system, an NVIDIA DGX Spark, an Arm cloud server, or Linux on an Apple Silicon Mac).
This machine is $os on $arch, so nothing was installed. Support for Macs and for Intel and AMD
processors is being built."
fi
missing=
for t in bash git ssh-keygen flock sha256sum awk sed cmp getconf realpath od mktemp sync env cut tr head tail wc cp mv rm mkdir chmod cat basename dirname readlink date grep ln ls stat; do
	command -v "$t" >/dev/null 2>&1 || missing="$missing $t"
done
[ -z "$missing" ] || die 2 "these programs are missing:$missing
On Debian or Ubuntu: sudo apt install bash git openssh-client util-linux coreutils diffutils gawk sed"
say "ok: $os $arch, $(git --version)"
# git 2.29 is the oldest that has every option used here (init -b, fetch --no-write-fetch-head)
gv=$(git --version | sed -n 's/^git version \([0-9][0-9]*\)\.\([0-9][0-9]*\).*/\1 \2/p')
[ -n "$gv" ] || die 2 "could not read the version of git ($(git --version)); nothing was installed"
if [ "${gv%% *}" -lt 2 ] || { [ "${gv%% *}" -eq 2 ] && [ "${gv##* }" -lt 29 ]; }; then
	die 2 "git ${gv% *}.${gv#* } is too old: this installer needs git 2.29 or newer, so nothing was installed.
On Ubuntu 20.04 or older, get a newer git first, for example: sudo add-apt-repository ppa:git-core/ppa && sudo apt install git"
fi

# --- where things go ---------------------------------------------------------------------------
CONFIGURED=
if [ -f "$CONF/config" ]; then CONFIGURED=$(sed -n 's/^store=//p' "$CONF/config" | head -n 1); fi
if [ -n "$STORE" ]; then
	case $STORE in /*) ;; *) STORE=$(pwd)/$STORE ;; esac
	while [ "${STORE%/}" != "$STORE" ] && [ "$STORE" != / ]; do STORE=${STORE%/}; done
	[ -z "$CONFIGURED" ] || [ "$STORE" = "$CONFIGURED" ] ||
		die 1 "your store is already $CONFIGURED; this install keeps one store, so $STORE was not made and nothing was changed.
To use $STORE, run the installer without --store (it keeps using $CONFIGURED)."
fi
[ -n "$STORE" ] || STORE=$CONFIGURED
[ -n "$STORE" ] || STORE=$DATA/store
case $STORE in /*) ;; *) STORE=$(pwd)/$STORE ;; esac
TOOLS=$DATA/interplane          # Interplane source at FORGE_COMMIT, where ipl is built
LIB=$DATA/lib                   # the compilers, and the two source inputs of the store tool
RECS=$DATA/records              # the evidence and note files the signed records hash
CMD=$DATA/install               # your store's copy of this installer; `interplane` runs from it
KEY=$CONF/owner-key
PINS=$CONF/owner-pins
# --- 1b. which installer this is, and what is in the folder you named ----------------------------
# This file is a checkout's install.sh when it was run by name (sh install.sh, sh ./install.sh, sh
# path/install.sh). A pipe has no file ($0 is then the shell's name), and a file with another name
# is treated like a pipe; both take the installer from the source and say so below.
ME=
MEHEAD=
case $0 in
install.sh | */install.sh) [ ! -f "$0" ] || ME=$(dirname "$(realpath "$0")") || die 3 "cannot find where $0 is" ;;
esac
if [ -n "$ME" ] && [ -f "$ME/bin/interplane" ]; then
	# a folder shaped like a checkout of this repository: it is one (the same physical path, so a
	# symlinked workspace is fine) or nothing is installed from it, and a checkout that cannot be used
	# is never replaced by a download
	top=$(git -C "$ME" rev-parse --show-toplevel 2> /dev/null) || top=
	[ "$top" = "$ME" ] || die 3 "$ME looks like the folder of this installer but is not a Git checkout of it (a copy, an unpacked archive, a folder Git does not trust, or a subfolder), so what it would install cannot be checked. Nothing was installed.
Clone it instead: git clone $SHOWN/interplane-install/repo.git"
	MEHEAD=$(git -C "$ME" rev-parse -q --verify 'HEAD^{commit}' 2> /dev/null) || die 3 "$ME has no commit checked out. Nothing was installed"
	myblob=$(git -C "$ME" hash-object -- "$ME/install.sh" 2> /dev/null) || myblob=
	cblob=$(git -C "$ME" rev-parse -q --verify "$MEHEAD:install.sh" 2> /dev/null) || cblob=
	[ -n "$myblob" ] && [ "$myblob" = "$cblob" ] ||
		die 3 "install.sh in $ME is not the one in the commit that is checked out ($(printf %.12s "$MEHEAD")): it has changes that are not committed, and this file decides which compilers and tools are installed. Nothing was installed.
Commit the change, or put the file back: git -C $ME checkout -- install.sh"
	sg=$STORE/projects/interplane-install/repo.git
	have=$(git --git-dir="$sg" rev-parse -q --verify refs/heads/main 2> /dev/null) || have=
	if [ -n "$have" ] && [ "$have" != "$MEHEAD" ] && git --git-dir="$sg" merge-base --is-ancestor "$MEHEAD" "$have" 2> /dev/null; then
		die 3 "your store already has a newer installer ($(printf %.12s "$have")); this one ($(printf %.12s "$MEHEAD")) is older, and its compilers and tools would replace newer ones. Nothing was changed.
Run the newer one: sh $CMD/install.sh"
	fi
fi
if [ -d "$STORE" ] && [ -n "$(ls -A "$STORE" 2> /dev/null)" ] && [ ! -d "$STORE/projects" ] && [ ! -f "$STORE/catalog.tsv" ]; then
	die 1 "$STORE already has files in it and is not an Interplane store. Nothing was changed (the installer would make it private and add folders to it). Name a new or empty folder with --store"
fi
if [ -d "$STORE" ]; then
	m=$(stat -c %a "$STORE")
	# the last two digits are the group's and everyone else's rights
	case $m in *00) ;; *) say "note: $STORE already exists and was accessible to other accounts (mode $m); it is now readable only by you" ;; esac
fi
mkdir -p "$DATA" "$LIB" "$RECS" "$STORE/projects" "$CONF"
(umask 022 && mkdir -p "$BIN")
chmod 700 "$CONF" "$DATA" "$STORE"
exec 9>> "$DATA/.install.lock"
flock -n 9 || die 3 "another install is running for this user; wait for it to finish"
# what a killed earlier run left behind
rm -rf "$DATA"/.stage.* "$TOOLS.new" "$CMD.new" "$BIN/.omc.new" "$LIB"/*.new "$RECS"/*.new "$CONF/config.new" "$KEY.pub.new" "$PINS.new" "$DATA/omc-installed.new"
for n in omega-mv interplane-forge interplane-install; do rm -rf "$STORE/projects/$n/repo.git.new"; done
STAGE=$(mktemp -d "$DATA/.stage.XXXXXXXX") || die 3 "cannot make a staging folder in $DATA"
trap 'rm -rf "$STAGE"' 0
trap 'exit 3' 1 2 15

sha() { sha256sum < "$1" | cut -d' ' -f1; }
# put FILE: what comes in on stdin becomes FILE whole or not at all (a kill cannot leave half of it)
put() { cat > "$1.new" && mv -f "$1.new" "$1"; }
# srcgit COMMAND...: a git command that talks to the source; if it fails, what git said is shown
# with any password or token taken out of the address
srcgit() {
	"$@" > /dev/null 2> "$STAGE/git.err" && return 0
	sed 's#\([a-z+]*://\)[^/ ]*@#\1#g' "$STAGE/git.err" >&2
	return 1
}

# fetch NAME: main of NAME in the staging folder: your store's copy (if any) moved forward to the
# source's main when that descends from it, or a fresh download from the source
fetch() {
	if [ -d "$STORE/projects/$1/repo.git" ]; then
		git clone -q --bare --single-branch --branch main "$STORE/projects/$1/repo.git" "$STAGE/$1.git" >&2 ||
			die 3 "could not read $1 in your store"
		say "updating $1 from $SHOWN ..." >&2
		if srcgit git --git-dir="$STAGE/$1.git" fetch -q --no-tags --no-write-fetch-head "$SRC/$1/repo.git" "+refs/heads/main:refs/heads/source"; then
			mine=$(git --git-dir="$STAGE/$1.git" rev-parse refs/heads/main)
			theirs=$(git --git-dir="$STAGE/$1.git" rev-parse refs/heads/source)
			if git --git-dir="$STAGE/$1.git" merge-base --is-ancestor "$mine" "$theirs"; then
				git --git-dir="$STAGE/$1.git" update-ref refs/heads/main "$theirs" "$mine"
			elif ! git --git-dir="$STAGE/$1.git" merge-base --is-ancestor "$theirs" "$mine"; then
				say "note: main of $1 at the source does not descend from your copy; using your copy" >&2
			fi
		else
			say "note: could not reach $SHOWN/$1/repo.git (why is above); using your store's copy" >&2
		fi
	else
		say "downloading $1 from $SHOWN (git) ..." >&2
		git init -q --bare "$STAGE/$1.git" && git --git-dir="$STAGE/$1.git" symbolic-ref HEAD refs/heads/main &&
			srcgit git --git-dir="$STAGE/$1.git" fetch -q --no-tags --no-write-fetch-head "$SRC/$1/repo.git" "+refs/heads/main:refs/heads/main" ||
			die 3 "could not download $SHOWN/$1/repo.git"
	fi
	echo "$STAGE/$1.git"
}
# need NAME GITDIR COMMIT: the commit must be on that repository's main
need() {
	[ "$(git --git-dir="$2" cat-file -t "$3" 2>/dev/null)" = commit ] &&
		git --git-dir="$2" merge-base --is-ancestor "$3" refs/heads/main ||
		die 3 "$1 (from $SHOWN or your store) does not have the pinned commit $3 on main; nothing was installed"
}

# --- 2. source ---------------------------------------------------------------------------------
step "Getting the source (Omega and Interplane)"
OMEGA_GIT=$(fetch omega-mv)
FORGE_GIT=$(fetch interplane-forge)
need omega-mv "$OMEGA_GIT" "$OMEGA_RELEASE"
need interplane-forge "$FORGE_GIT" "$FORGE_COMMIT"
# the installer being installed: a checkout (MEHEAD, found and checked above) or the source's copy
if [ -n "$MEHEAD" ]; then
	# the clone form installs exactly the commit that is checked out, whatever branch it is on
	INSTALL_GIT=$STAGE/interplane-install.git
	git clone -q --bare --no-tags "$ME" "$INSTALL_GIT" || die 3 "could not read $ME"
	git --git-dir="$INSTALL_GIT" fetch -q --no-tags --no-write-fetch-head "$ME" HEAD > /dev/null 2>&1 || true
	git --git-dir="$INSTALL_GIT" cat-file -e "$MEHEAD^{commit}" 2>/dev/null || die 3 "could not read commit $MEHEAD of $ME"
	git --git-dir="$INSTALL_GIT" update-ref refs/heads/main "$MEHEAD" && git --git-dir="$INSTALL_GIT" symbolic-ref HEAD refs/heads/main ||
		die 3 "could not read $ME"
	say "ok: this installer is $ME at $(printf %.12s "$MEHEAD")"
	[ -z "$(git -C "$ME" status --porcelain --untracked-files=no 2>/dev/null)" ] ||
		say "note: $ME has uncommitted changes to tracked files; they are not installed (only the commit above is)"
else
	say "note: this installer is not run from a checkout (a pipe, or a file with no checkout beside it), so the installer and the interplane command come from $SHOWN, not from the folder you are in"
	INSTALL_GIT=$(fetch interplane-install)
fi
# What was built and what is recorded must be one installer: the pins of the file that is running
# are the pins in the install.sh of the installer commit that goes into your store.
THIS=$(git --git-dir="$INSTALL_GIT" rev-parse refs/heads/main)
git --git-dir="$INSTALL_GIT" cat-file -e refs/heads/main:install.sh 2> /dev/null || die 3 "no install.sh in the installer commit $THIS"
STOREPINS=$(git --git-dir="$INSTALL_GIT" show refs/heads/main:install.sh | sed -n -e 's/^OMEGA_RELEASE=//p' -e 's/^OMEGA_RELEASE_OMC_SHA256=//p' -e 's/^FORGE_COMMIT=//p')
[ "$STOREPINS" = "$(printf '%s\n' "$OMEGA_RELEASE" "$OMEGA_RELEASE_OMC_SHA256" "$FORGE_COMMIT")" ] ||
	die 3 "the installer you ran is not the one it would put in your store (commit $(printf %.12s "$THIS") has other pins). Nothing was installed. Run the install.sh of that installer from a clone, or run the same one that is on $SHOWN"

# --- 3. compilers ------------------------------------------------------------------------------
step "Checking the Omega compilers"
git --git-dir="$OMEGA_GIT" show "$OMEGA_RELEASE:seed/out/omc" > "$STAGE/omc" || die 3 "no compiler at $OMEGA_RELEASE"
[ "$(sha "$STAGE/omc")" = "$OMEGA_RELEASE_OMC_SHA256" ] || die 3 "the Omega compiler's SHA-256 is not the pinned one; nothing was installed"
chmod 755 "$STAGE/omc"
say "ok: omc from Omega $OMEGA_RELEASE, sha256 $OMEGA_RELEASE_OMC_SHA256"

pin() { git --git-dir="$FORGE_GIT" show "$FORGE_COMMIT:ipl/PIN" | sed -n "s/^$1 //p"; }
IPL_OMEGA=$(pin omega-mv); IPL_OMC_SHA=$(pin omc-sha256); IPL_FORGE=$(pin forge)
[ -n "$IPL_OMEGA" ] && [ -n "$IPL_OMC_SHA" ] && [ -n "$IPL_FORGE" ] || die 3 "ipl/PIN at $FORGE_COMMIT is not readable"
need omega-mv "$OMEGA_GIT" "$IPL_OMEGA"
need interplane-forge "$FORGE_GIT" "$IPL_FORGE"
git --git-dir="$OMEGA_GIT" show "$IPL_OMEGA:seed/out/omc" > "$STAGE/omc-ipl" || die 3 "no compiler at $IPL_OMEGA"
[ "$(sha "$STAGE/omc-ipl")" = "$IPL_OMC_SHA" ] || die 3 "the store tool's compiler is not the one ipl/PIN names; nothing was installed"
chmod 700 "$STAGE/omc-ipl"
git --git-dir="$OMEGA_GIT" show "$IPL_OMEGA:om/tls/sha2.om" > "$STAGE/sha2.om" || die 3 "no om/tls/sha2.om at $IPL_OMEGA"
git --git-dir="$FORGE_GIT" show "$IPL_FORGE:chain/chain.om" > "$STAGE/chain.om" || die 3 "no chain/chain.om at $IPL_FORGE"
# OMCREC lists the sha256 of every omc this installer has put in $BIN (one per line). The omc of the
# previous release in $LIB is added before it is replaced below, so an install made by an older
# installer, or by a run that was killed after this step, is still known as this installer's own.
OMCREC=$DATA/omc-installed
add_seen() { grep -qxF "$1" "$OMCREC" 2> /dev/null || { cat "$OMCREC" 2> /dev/null; echo "$1"; } | put "$OMCREC"; }
if [ -f "$LIB/omc" ]; then add_seen "$(sha "$LIB/omc")"; fi
for f in omc omc-ipl sha2.om chain.om; do cp -p "$STAGE/$f" "$LIB/$f.new" && mv -f "$LIB/$f.new" "$LIB/$f"; done
say "ok: store tool compiler from Omega $IPL_OMEGA, sha256 $IPL_OMC_SHA"

# --- 4. the store tool -------------------------------------------------------------------------
# swap X: the finished tree "$X.new" takes the place of "$X"; what was there is kept as "$X.prev".
# $TOOLS and $CMD are derived (built again from the store's source each run), so each is built whole
# in "$X.new" first; a kill at any point leaves either the old tree or the new one, and the next run
# builds again.
swap() {
	rm -rf "$1.prev"
	if [ -e "$1" ]; then
		mv "$1" "$1.prev"
		if [ -n "$(git -C "$1.prev" status --porcelain --untracked-files=no 2>/dev/null)" ] || ! git -C "$1.prev" rev-parse -q --verify HEAD > /dev/null 2>&1; then
			say "note: the previous $1 was not as it should be; it is kept as $1.prev"
		fi
	fi
	mv "$1.new" "$1"
}
step "Building Interplane's store tool with Omega"
git clone -q --no-checkout "$FORGE_GIT" "$TOOLS.new" || die 3 "could not make $TOOLS.new"
git -C "$TOOLS.new" -c advice.detachedHead=false checkout -q --detach "$FORGE_COMMIT" || die 3 "could not check out $FORGE_COMMIT in $TOOLS.new"
sh "$TOOLS.new/ipl/build.sh" "$LIB/omc-ipl" "$LIB/sha2.om" "$LIB/chain.om" >/dev/null || die 3 "the store tool did not build"
say "ok: built $(cd "$TOOLS.new/ipl/bin" && sha256sum landrec chain | awk '{printf "%s %s  ", $2, substr($1,1,12)}')"
if [ "$QUICK" = 0 ]; then
	say "running the store tool's own test gate (81 seconds on a DGX Spark) ..."
	if bash "$TOOLS.new/ipl/tests/run.sh" "$LIB/omc-ipl" "$LIB/sha2.om" "$LIB/chain.om" > "$DATA/gate.log" 2>&1 && tail -n 1 "$DATA/gate.log" | grep -q '^GATE PASS'; then
		say "ok: $(tail -n 1 "$DATA/gate.log")  (log: $DATA/gate.log)"
	else
		die 3 "the store tool's test gate failed on this machine; nothing was put in your store. Log: $DATA/gate.log"
	fi
else
	say "skipped the test gate (--quick)"
fi
swap "$TOOLS"
IPL=$TOOLS/ipl/ipl

# --- 5. your key -------------------------------------------------------------------------------
step "Your owner key"
if [ -f "$KEY" ]; then
	chmod 600 "$KEY"
	if [ ! -s "$KEY.pub" ]; then
		ssh-keygen -y -f "$KEY" > "$KEY.pub.new" && [ -s "$KEY.pub.new" ] || { rm -f "$KEY.pub.new"; die 3 "$KEY is not a key ssh-keygen can read"; }
		mv -f "$KEY.pub.new" "$KEY.pub"
	fi
	say "ok: using your existing key $KEY"
else
	ssh-keygen -q -t ed25519 -N '' -C "interplane owner" -f "$KEY" || die 3 "could not make a key"
	say "made a new Ed25519 key at $KEY (no passphrase, readable only by you). Keep a copy of it somewhere safe:"
	say "whoever holds it can sign for your projects, and without it you cannot add to them."
fi
chmod 600 "$KEY"
FP=$(ssh-keygen -lf "$KEY.pub" | awk '{print $2}')
case $FP in SHA256:*) ;; *) die 3 "$KEY.pub is not a key ssh-keygen can read" ;; esac
if [ -f "$PINS" ]; then
	if grep -q '^\* ' "$PINS"; then
		grep -qx "\* $FP" "$PINS" || die 3 "$PINS already names another owner key for every project; not changing it"
	else
		{ cat "$PINS" && printf '* %s\n' "$FP"; } | put "$PINS"
	fi
else
	printf '# The owner key of every project in your store. Write it only from your own key.\n* %s\n' "$FP" | put "$PINS"
fi
chmod 600 "$PINS"
say "ok: owner $FP"

# --- 6. your store -----------------------------------------------------------------------------
step "Putting Omega and Interplane in your store at $STORE"
# adopt NAME GITDIR: first time, a private project with a signed first record and an IMPORT of
# main; later, main brought forward as a signed landing when the new main descends from yours
adopt() {
	name=$1 from=$2 p=$STORE/projects/$1
	new=$(git --git-dir="$from" rev-parse refs/heads/main) || die 3 "$name has no main"
	if [ -f "$p/chain.tsv" ] && ok=$(bash "$IPL" verify "$STORE" "$name" 2>/dev/null); then
		rec=$(printf '%s\n' "$ok" | awk '{print $5}')
		if [ "$rec" = "$new" ]; then say "ok: $name is up to date at $(printf %.12s "$new")"; return 0; fi
		if [ "$rec" != none ] && ! git --git-dir="$from" merge-base --is-ancestor "$rec" "$new" 2>/dev/null; then
			say "kept your $name at $(printf %.12s "$rec"): the new main does not descend from it"; return 0
		fi
		rf=$RECS/$name.update-$new.receipt vf=$RECS/$name.update-$new.verdict
		[ -f "$rf" ] || printf 'interplane-install update\nsource %s/%s/repo.git\nbranch main\nold %s\nnew %s\nutc %s\n' \
			"$SHOWN" "$name" "$rec" "$new" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" | put "$rf"
		[ -f "$vf" ] || printf 'no review here: taken as it was downloaded by interplane-install\n' | put "$vf"
		bash "$IPL" land "$STORE" "$name" main "$new" "$from" "$rf" "$vf" "install-$name-$(printf %.12s "$new")" "$KEY" >/dev/null ||
			die 3 "could not record the new head of $name"
		say "ok: $name brought up to $(printf %.12s "$new")"; return 0
	fi
	if [ ! -d "$p/repo.git" ]; then
		mkdir -p "$p"
		git clone -q --bare --single-branch --branch main "$from" "$p/repo.git.new" && mv "$p/repo.git.new" "$p/repo.git" ||
			die 3 "could not put $name in the store"
		git --git-dir="$p/repo.git" remote remove origin 2>/dev/null || true
	fi
	head=$(git --git-dir="$p/repo.git" rev-parse refs/heads/main) || die 3 "$name in your store has no main"
	ev=$RECS/$name.import-evidence
	nt=$RECS/$name.import-note
	[ -f "$ev" ] || printf 'interplane-install import\nsource %s/%s/repo.git\nbranch main\nhead %s\nutc %s\n' \
		"$SHOWN" "$name" "$head" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" | put "$ev"
	[ -f "$nt" ] || printf 'Installed by interplane-install. Taken over as it was downloaded: not gated or reviewed here.\n' | put "$nt"
	# both steps finish an earlier run that stopped part-way, and refuse anything else
	bash "$IPL" init "$STORE" "$name" main private - "$KEY" >/dev/null || die 3 "could not record $name in your store"
	bash "$IPL" verify "$STORE" "$name" 2>/dev/null | awk '{exit $5 != "none"}' || { say "ok: $name verifies"; adopt "$name" "$from"; return 0; }
	bash "$IPL" import "$STORE" "$name" main "$ev" "$nt" "install-$name" "$KEY" >/dev/null || die 3 "could not record the head of $name"
	say "ok: $name (private) at $(printf %.12s "$head")"
	[ "$head" = "$new" ] || adopt "$name" "$from"
}
adopt omega-mv "$OMEGA_GIT"
adopt interplane-forge "$FORGE_GIT"
adopt interplane-install "$INSTALL_GIT"
git -C "$TOOLS" remote set-url origin "$STORE/projects/interplane-forge/repo.git" 2>/dev/null ||
	git -C "$TOOLS" remote add origin "$STORE/projects/interplane-forge/repo.git"

# --- 7. commands -------------------------------------------------------------------------------
step "Installing omc and interplane in $BIN"
# OMC_OURS says whether the omc in $BIN is the compiler of this release (the final line tells it)
OMC_OURS=0
OMCCUR=
if [ -f "$BIN/omc" ] && [ ! -L "$BIN/omc" ]; then OMCCUR=$(sha "$BIN/omc"); fi
if [ -e "$BIN/omc" ] || [ -L "$BIN/omc" ]; then
	if [ -f "$BIN/omc" ] && [ "$(sha "$BIN/omc")" = "$OMEGA_RELEASE_OMC_SHA256" ]; then
		say "ok: $BIN/omc is already this compiler"; OMC_OURS=1
		add_seen "$OMEGA_RELEASE_OMC_SHA256"
	elif [ -n "$OMCCUR" ] && grep -qxF "$OMCCUR" "$OMCREC" 2> /dev/null; then
		# a file this installer put there on an earlier run (by its sha256): the new release replaces it
		cp "$STAGE/omc" "$BIN/.omc.new" && chmod 755 "$BIN/.omc.new" && mv "$BIN/.omc.new" "$BIN/omc"
		add_seen "$OMEGA_RELEASE_OMC_SHA256"
		say "updated $BIN/omc to the compiler of Omega $OMEGA_RELEASE (it was the one an earlier run of this installer put there)"; OMC_OURS=1
	else
		say "kept your existing $BIN/omc (it is a different file, not one this installer put there). This release's compiler is at $LIB/omc"
	fi
else
	cp "$STAGE/omc" "$BIN/.omc.new" && chmod 755 "$BIN/.omc.new" && mv "$BIN/.omc.new" "$BIN/omc"
	add_seen "$OMEGA_RELEASE_OMC_SHA256"
	say "installed $BIN/omc"; OMC_OURS=1
fi
# the interplane command runs from your store's copy of this installer, checked out whole each run
git clone -q "$STORE/projects/interplane-install/repo.git" "$CMD.new" || die 3 "could not check out the interplane command"
swap "$CMD"
printf 'store=%s\ntools=%s\nkey=%s\n' "$STORE" "$TOOLS" "$KEY" | put "$CONF/config"
if [ -L "$BIN/interplane" ] && [ "$(readlink "$BIN/interplane")" = "$CMD/bin/interplane" ]; then
	say "ok: $BIN/interplane"
elif [ -e "$BIN/interplane" ] || [ -L "$BIN/interplane" ]; then
	say "kept your existing $BIN/interplane (it is something else). This command is $CMD/bin/interplane"
else
	ln -s "$CMD/bin/interplane" "$BIN/interplane"
	say "installed $BIN/interplane"
fi

# --- done --------------------------------------------------------------------------------------
bash "$CMD/bin/interplane" verify >/dev/null || die 3 "installed, but your store does not verify; run: interplane verify"
step "Done"
say "Your store:  $STORE"
say "Your key:    $KEY ($FP)"
if [ "$OMC_OURS" = 1 ]; then say "Omega:       $BIN/omc   (source: interplane get omega-mv)"
else say "Omega:       your own $BIN/omc is kept; this release's compiler is $LIB/omc   (source: interplane get omega-mv)"; fi
SHEAD=$(git --git-dir="$STORE/projects/interplane-install/repo.git" rev-parse refs/heads/main)
say "Installer:   interplane-install $(printf %.12s "$SHEAD")"
[ "$SHEAD" = "$THIS" ] || say "             (this run's compilers and store tool are the pins of installer $(printf %.12s "$THIS"), which your store does not have as its installer)"
case :$PATH: in *:"$BIN":*) ;; *) say ""; say "Add $BIN to your PATH, for example: echo 'export PATH=\"$BIN:\$PATH\"' >> ~/.profile" ;; esac
say ""
say "Next:  interplane list          what is in your store"
say "       interplane import URL    bring in a Git repository you choose"
say "       interplane help          everything else"
