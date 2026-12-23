"""close-up fins (fins.margin, fins.spiny_edge, cage/near_fins.py), with planted faults."""
import numpy as np
import pytest
from creature_maker import fins
from creature_maker.cage import near_fins as N


def card(nr=9, M=17, R=6, spines=0):
    u, t = np.meshgrid(np.linspace(0, 1, M), np.linspace(0, 1, R)); V = np.stack([u * 0.4, 0.15 * t * (1 - 0.4 * u), 0 * u], -1).reshape(-1, 3)
    F = [[r * M + i, r * M + i + 1, (r + 1) * M + i + 1, (r + 1) * M + i] for r in range(R - 1) for i in range(M - 1)]
    return dict(V=V, F=F, UV=np.stack([u, t], -1).reshape(-1, 2), T=t.ravel(), rays=nr, median=dict(cols=M, rows=R, spines=spines))


def test_web_hangs_between_rods_and_the_weights_follow_the_card():
    f = card(); a = N.refine(f, 'anal'); assert 0.08 < N.slack(a, 9) < 0.2
    assert N.slack(N.refine(f, 'anal', flat=True), 9) < 0.03                      # planted: a flat sheet
    assert abs(a['S'].sum(1) - 1).max() < 1e-9 and np.abs(a['S'] @ f['V'] - a['V']).max() < 0.5 * 0.4 / 8      # each point within half a gap of where the card's own points put it
    n = a['cols'] * a['rows']; assert len(a['V']) > n and len(a['F']) and max(max(q) for q in a['F']) < len(a['V'])      # sheet and rods


def test_a_spines_point_stands_clear_and_a_soft_ray_forks_twice():
    f = card(spines=9); st = fins.ray_strands(dict(f, lens=np.ones(17)), 9, 9, near=True); assert len(st) == 9 and all(s['a'][-1] < 0.25 * s['a'][0] for s in st)
    fine = N.refine(card(), 'anal'); nc = fine['cols']; G = fine['V'][:nc * fine['rows']]; fd = dict(V=G, T=fine['T'][:len(G)], lens=np.ones(nc))
    assert len(fins.ray_strands(fd, 9, 0, near=True)) == 2 + 7 * 7 and len(fins.ray_strands(fd, 9, 0)) == 2 + 7 * 3      # stem, 2 branches, 4 twigs; the far fish's fork once


def test_web_drops_behind_each_spine_to_the_front_of_the_next():
    ph = np.linspace(2, 3, 101)[:-1]; e = fins.spiny_edge(ph, 0.3); assert e[1] > 0.93 and e[85] < 0.74 and np.all(np.diff(e[10:88]) <= 1e-9) and fins.spiny_edge(np.array([3.0]), 0.3)[0] > 0.96


def test_margin_rests_on_the_spines_tips():
    x = np.linspace(0, 0.5, 201); tip = 0.1 + 0.05 * np.sin(np.pi * x / 0.5); saw = tip - 0.03 * np.abs(np.sin(np.pi * x / 0.05)) * (x > 0.02) * (x < 0.48)
    m = fins.margin(np.c_[x, saw], lambda q: 0 * q, 1, (0, 0.5), 11, 11); d = np.abs(np.interp(x, m[:, 0], m[:, 1]) - np.maximum(tip - 0.0, saw))[30:-30]; assert d.max() < 0.012
    soft = fins.margin(np.c_[x, saw], lambda q: 0 * q, 1, (0, 0.5), 11, 0); assert np.abs(np.interp(x, soft[:, 0], soft[:, 1]) - tip)[30:-30].max() > 0.012      # planted: read as a soft fin it sags into the webs
