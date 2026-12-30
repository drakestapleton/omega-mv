#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
"""Signed inbox lines that use the generation 3 words (ocb3). The lines are signed here with Python's own HMAC, and the
expected answers come from the table and the rules in README.md, not from the program.
BIN and CBIN default to build/trit/trit and build/codebook/codebook. Every case has its own folder."""
import hashlib, hmac, os, random, secrets, subprocess, sys, tempfile
from pathlib import Path

R = Path(__file__).resolve().parents[2]
BIN = Path(os.environ.get('BIN', R / 'build/trit/trit')).resolve()
CBIN = Path(os.environ.get('CBIN', R / 'build/codebook/codebook')).resolve()
TMP = tempfile.TemporaryDirectory(prefix='trit-gen3-')
W = Path(TMP.name)
T3, T2 = (R / 'tools/words/gen3.tsv').read_bytes(), (R / 'tools/codebook/codebook.tsv').read_bytes()
ID3, ID2 = hashlib.sha256(T3).hexdigest(), hashlib.sha256(T2).hexdigest()
ROWS = [l.split('\t') for l in T3.decode().splitlines() if l and l[0] != '#']
CODE = {name: code for code, fam, name in ROWS}
FAM = {code: fam for code, fam, name in ROWS}
ok = bad = n = 0

def chk(name, got, want):
    global ok, bad
    if got == want: ok += 1
    else: bad += 1; print('FAIL', name, 'got', got, 'want', want)

def box(gen3=True, gen2=True):
    global n
    n += 1; d = W / str(n)
    (d / 'inbox').mkdir(parents=True); (d / 'codebook').mkdir()
    if gen3: (d / 'codebook/gen3.tsv').write_bytes(T3)
    if gen2: (d / 'codebook/codebook.tsv').write_bytes(T2)
    k = d / 'codebook/key'; k.write_bytes(secrets.token_bytes(32)); k.chmod(0o600)
    for b in ('alice', 'bob'): (d / f'inbox/{b}.md').touch()
    return d

def line(d, digits, tag='task', text='work', ref='r1', counter=1, lane='n', wire='ocb3', tid=None, ts='2026-12-01T10:00', to='bob', signas=None):
    f = '|'.join((ts, 'alice', to, tag, text, ref)); tid = tid or (ID3 if wire == 'ocb3' else ID2)
    m = hmac.new((d / 'codebook/key').read_bytes(), f'{signas or wire}|{tid}|{counter}|{lane}|{f}|{digits}'.encode(), hashlib.sha256).hexdigest()
    return f'{f}|{wire}:{tid}:{counter}:{digits}:{m}\n'

def ask(d, *a):
    r = subprocess.run([BIN, d, *a], capture_output=True, text=True, timeout=20)
    return r.stdout.split(' ')[1] if r.returncode == 0 and r.stdout else ('-' if r.returncode == 1 else f'exit {r.returncode}')

def three(d): return ask(d, 'bob') + ask(d, '--inspect', 'bob') + ask(d, '--signal', 'bob')

def put(d, s, lane='n'): (d / ('inbox/bob.md' if lane == 'n' else 'inbox/bob.emergency.md')).write_text(s)

# every row of the table alone: the old read says 2 for a stop or an emergency, the daily modes never do
for code, fam, name in ROWS:
    d = box(); put(d, line(d, code))
    chk(f'row {name}', three(d), ('2' if fam in ('stop', 'emerg') else '1') + '11')
# help: 0 only with a help word (or the call word), the tag help, a reason and a reference
for word in ('help',) + tuple(r[2] for r in ROWS if r[1] == 'call'):
    d = box(); put(d, line(d, CODE[word], tag='help', text='stuck on disk')); chk(f'{word} is help', three(d), '110')
d = box(); put(d, line(d, CODE['help'], tag='task')); chk('help word, other tag', three(d), '111')
d = box(); put(d, line(d, CODE['task'], tag='help')); chk('help tag, no help word', three(d), '111')
d = box(); put(d, line(d, CODE['help'], tag='help', ref='-')); chk('help without reference', three(d), '111')
d = box(); put(d, line(d, CODE['help'] + CODE['stop'], tag='help')); chk('stop beats help', three(d), '211')
# sentences
d = box(); put(d, line(d, CODE['task'] + CODE['goal'] + CODE['ok'])); chk('three words', three(d), '111')
# refused lines wake 1, whatever they ask for
stop = CODE['stop']
def refused(name, s, d): put(d, s); chk(name, three(d), '111')
d = box(); refused('no table in the folder', line(d, stop), box(gen3=False))
d = box(gen3=False); refused('no table, right key', line(d, stop), d)
d = box(); refused('wrong table id', line(d, stop, tid=ID2), d)
d = box(); refused('signed as ocb2', line(d, stop, signas='ocb2'), d)
d = box(); refused('ocb2 line signed as ocb3', line(d, '300', wire='ocb2', signas='ocb3'), d)
d = box(); refused('ocb2 digits 000 are padding, not stop', line(d, '000', wire='ocb2'), d)
d = box(); refused('other bot', line(d, stop, to='alice'), d)
d = box(); refused('other lane', line(d, stop, lane='e'), d)
d = box(); s = line(d, stop); refused('changed text', s.replace('work', 'wort'), d)
d = box(); refused('empty digits', line(d, ''), d)
# both generations in one folder; the counter is shared, so a line of one cannot be repeated through the other
d = box(); put(d, line(d, '300', wire='ocb2')); chk('ocb2 still works', three(d), '211')
d = box(gen2=False); put(d, line(d, stop)); chk('gen3 alone', three(d), '211')
d = box(gen2=False); put(d, line(d, '300', wire='ocb2')); chk('no codebook: ocb2 refused', three(d), '111')
d = box(); a = line(d, CODE['task'], counter=5); b = line(d, '300', wire='ocb2', counter=5, ts='2026-12-01T10:01')
put(d, a + b); chk('same counter in the other generation is stale', three(d), '111')
b = line(d, '300', wire='ocb2', counter=6, ts='2026-12-01T10:01'); put(d, a + b); chk('next counter is fine', three(d), '211')
d = box(); put(d, line(d, CODE['security'], lane='e'), 'e'); chk('emergency lane', three(d), '211')
# read, consume, then quiet; and the same line again is stale
d = box(); s = line(d, stop); put(d, s)
tok = subprocess.run([BIN, d, '--inspect', 'bob'], capture_output=True, text=True).stdout.split()[2]
r = subprocess.run([BIN, d, '--consume', 'bob', tok], capture_output=True, text=True); chk('consume', (r.returncode, r.stdout), (0, ''))
chk('quiet after consume', three(d), '---'); put(d, s + s); chk('repeated line is stale', three(d), '111')
# damage: one changed digit in a signed line never gives a stop or help, even when the sender signs the damaged digits
rnd = random.Random(3); names = [r[2] for r in ROWS if r[1] != 'call']; seen = 0
for i in range(60):
    good = ''.join(CODE[rnd.choice(names)] for _ in range(rnd.randint(1, 3))); p = rnd.randrange(len(good))
    hurt = good[:p] + rnd.choice([c for c in '012' if c != good[p]]) + good[p + 1:]
    d = box(); put(d, line(d, hurt, tag='help')); chk(f'damaged {good} {hurt}', three(d), '111'); seen += 1
# the signer: same line as Python's, and it refuses damaged or unknown digits
d = box(); k = d / 'codebook/key'; t = R / 'tools/words/gen3.tsv'
def sign(dg): return subprocess.run([CBIN, 'sign3', t, k], input=f'n|2026-12-01T10:00|alice|bob|task|work|r1|1|{dg}\n', capture_output=True, text=True).stdout
for w in ('stop', 'help', 'goal', 'data-loss'): chk(f'sign3 {w}', sign(CODE[w]), line(d, CODE[w]).rsplit('|', 1)[1])
for dg in ('001', '00', '', '0x0', '012'): chk(f'sign3 refuses {dg!r}', sign(dg)[:3], 'ERR')
st = d / 'state'; st.mkdir()
def ver(s, *a): return subprocess.run([CBIN, a[0] if a else 'verify3', t if not a else R / 'tools/codebook/codebook.tsv', k, st], input=s, capture_output=True, text=True).stdout.strip()
chk('verify3 stop', ver(line(d, stop)), 'ok 2'); chk('verify3 again', ver(line(d, stop)), 'stale 1')
chk('verify3 of ocb2', ver(line(d, '300', wire='ocb2', counter=9)), 'badcb 1')
chk('verify of ocb3', ver(line(d, stop, counter=9), 'verify'), 'unsigned 1')
chk('verify3 damaged', ver(line(d, '001', counter=9)), 'badesc 1')
print(f'TOTAL pass={ok} fail={bad} skip=0')
sys.exit(1 if bad else 0)
