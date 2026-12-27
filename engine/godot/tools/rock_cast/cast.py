#!/usr/bin/env python3
"""cast.py 0.1.0 (rock cast, 27 Dec 2026): grows one rock of cast.json from its record and finishes it for the game: <piece>.glb (body, far levels, the light skin a hand meets) and T_<piece>_{RC,N,ORM}4.png.
usage: cast.py <piece> <out folder> [--cell m]        about 3 minutes on 4 cores, 10 for a rock as big as an island; put it in the game with ../reef_rock/install.py cast.json <out folder>
A changed record is a new growth: give it a new name, a store piece is never overwritten.
"""
import argparse, importlib, json, os, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); REEF = os.path.join(HERE, '..', 'reef_rock'); sys.path[:0] = [REEF, HERE]


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('piece'); ap.add_argument('out'); ap.add_argument('--cell', type=float); a = ap.parse_args()
    w = {r['piece']: r for r in json.load(open(os.path.join(HERE, 'cast.json')))}[a.piece]; os.makedirs(a.out, exist_ok=True); g = importlib.import_module(w['by'][:-3]).grow(w['grow'], a.cell or w['cell'])
    g['young'] = np.zeros(g['d'].shape, np.float32); g['owner'] = np.zeros(g['d'].shape, np.int16)      # finish_head.py's fields for a rock that carries colonies: none here
    f, r = os.path.join(a.out, a.piece + '_field.npz'), os.path.join(a.out, a.piece + '_finish.json'); np.savez(f, **g); json.dump(w['finish'], open(r, 'w'))
    subprocess.run([sys.executable, os.path.join(REEF, 'finish_head.py'), f, r, a.piece, a.out, '--tris', str(w['tris']), '--res', str(w['res'])], check=True); os.remove(f); os.remove(r)
    if w.get('block'): subprocess.run([sys.executable, os.path.join(HERE, 'rock_field.py'), os.path.join(a.out, a.piece + '.glb')], check=True)      # its block of distances (.sdf): the tools bury it by that, the game joins it to another rock


if __name__ == '__main__': main()
