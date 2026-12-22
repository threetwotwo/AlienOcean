#!/usr/bin/env python3
"""batch.py 0.1.0 (reef rock, 22 Dec 2026): grows every head of a list, from its place in the layout to the finished piece.
The list (heads_lagoon.json) holds one row per place: item (its number in the layout), piece (new versioned name), seed, and what it needs on
screen: tris, res (map size), cell (m). A row with "rec" uses that hand-made record instead of compose.py.
usage: batch.py <list.json> <layout.json> <pieces folder> <work dir> [--only 23,26]
The seeds and forms in the list were picked with choose.py.
"""
import argparse, json, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))


def run(*a, log):
    with open(log, 'a') as f: subprocess.run([sys.executable, *map(str, a)], stdout=f, stderr=f, check=False)


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('list', 'layout', 'pieces', 'work')]; ap.add_argument('--only', default=''); a = ap.parse_args()
    items = json.load(open(a.layout))['items']; rows = json.load(open(a.list)); only = {int(q) for q in a.only.split(',') if q}; os.makedirs(a.work, exist_ok=True); P = lambda n: os.path.join(HERE, n)
    for w in rows:
        if only and w['item'] not in only: continue
        site = os.path.join(a.work, 'site_%d.json' % w['item'])
        if not w.get('rec') and not os.path.exists(site): run(P('site.py'), a.layout, a.pieces, w['item'], '--name', w['piece'], '--out', site, log=os.path.join(a.work, 'site.log'))
        seed = w.get('seed', 1)
        t = os.path.join(a.work, '%s_%d' % (w['piece'], seed)); rec = t + '.json'; log = t + '.log'; open(log, 'w').close()
        if w.get('rec'): rec = w['rec']
        else: run(P('compose.py'), site, seed, '--rot', items[w['item']].get('rot', 0), *(['--form', w['form']] if w.get('form') else []), '--out', rec, log=log)
        run(P('grow_head.py'), rec, t + '.npz', '--cell', w['cell'], '--seed', seed, log=log)
        glb = os.path.join(a.work, w['piece'] + '.glb')
        if os.path.exists(glb): os.remove(glb)   # a run that fails must not be checked on the last one's piece
        run(P('finish_head.py'), t + '.npz', rec, w['piece'], a.work, '--tris', w['tris'], '--res', w['res'], log=log)
        run(P('check_head.py'), glb, rec, log=log); os.remove(t + '.npz')
        L = open(log).read().splitlines(); bad = [q for q in L if ' FAIL ' in q]; print(w['item'], w['piece'], 'seed', seed, 'ALL PASS' if 'ALL PASS' in L else '; '.join(' '.join(q.split()) for q in bad)[:260] or 'no result: ' + log, flush=True)


if __name__ == '__main__': main()
