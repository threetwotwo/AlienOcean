#!/usr/bin/env python3
"""copies_seen.py 0.1.0 (garden picture thread, 26 Dec 2026): where on her way a place still looks copied, so the next reef is chosen by count and not by feeling.
Every 3 m of a way it looks ahead (42 degrees to each side, 14 m far) and says how much of what she sees there is a copy: a coral with the same mesh within a metre, each weighted by how large it looks.
What stands behind a stone counts too, so look at the place itself (garden_look.py) before you change it.
usage: copies_seen.py <place folder> [scene.json] [--way in]     (0.1 s; under 10 % reads as grown, 30 % and more as copied)"""
import argparse, json, os
import numpy as np


def corals(scene):
    seat, file, size = [], [], []
    for e in scene['reef']:
        if 'light' not in e: continue      # (broken bits and shells)
        for m in e['at']: M = np.array(m, float).reshape(3, 4); seat.append(M[:, 3]); file.append(e['file']); size.append(np.linalg.norm(M[:, 0]))
    return np.array(seat), np.array(file), np.array(size)


def main():
    a = argparse.ArgumentParser(); a.add_argument('place'); a.add_argument('scene', nargs='?'); a.add_argument('--way', default='in'); a = a.parse_args()
    way = np.array(json.load(open(os.path.join(a.place, 'profile.json')))['ways'][a.way], float)[:, :3]
    seat, file, size = corals(json.load(open(a.scene or os.path.join(a.place, 'scene.json'))))
    near = np.linalg.norm(seat[:, None] - seat[None], axis=2) < 1.0; np.fill_diagonal(near, False); copy = (near & (file[:, None] == file[None])).any(1)
    print('%d corals, %.1f %% have a copy within a metre' % (len(seat), 100 * copy.mean()))
    along = np.r_[0, np.cumsum(np.linalg.norm(np.diff(way[:, :2], axis=0), axis=1))]; at = lambda s: np.array([np.interp(s, along, way[:, j]) for j in range(3)])
    for s in np.arange(0, along[-1] - 2, 3.0):
        eye = at(s); ahead = at(s + 3) - eye; ahead[2] = 0; ahead /= max(np.linalg.norm(ahead), 1e-9); to = seat - eye; far = np.linalg.norm(to, axis=1)
        seen = (far > 1) & (far < 14) & (to @ ahead > np.cos(np.radians(42)) * far); big = np.where(seen, (size / np.maximum(far, 1)) ** 2, 0)
        print('%4d m %-24s %3d %% copies of what she sees, %d of %d corals' % (s, np.round(eye, 1).tolist(), 100 * big[copy].sum() / max(big.sum(), 1e-9), (seen & copy).sum(), seen.sum()))


if __name__ == '__main__': main()
