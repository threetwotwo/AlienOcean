"""Her boots: a padded gaiter held by webbing round the ankle (buckle on the outer side), a strap each side down to the sole, a rubber toe cap, a stitched heel, a tab to pull them on, a tread."""
import numpy as np
from scipy.ndimage import gaussian_filter1d, map_coordinates
from sheet import *
from grow import soft
from legs import chart, round_, W, LINES

def boot(sd):
    m = ((pid == SUIT) | (pid == SOLES[sd > 0])) & (p[:, 0] * sd > .05) & (p[:, 1] < .14); _, c = chart(sd); P = p[m]; up = pid[m] == SUIT; v, s = hsv(c0[m]); at_ = np.nonzero(m)[0]
    zs = np.linspace(-.19, .05, 13); zz = np.linspace(-.2, .06, 14); mid = np.interp(zz, zs, [(P[k][:, 0].min() + P[k][:, 0].max()) / 2 for k in (np.abs(P[:, 2] - z) < .01 for z in zs)])
    X = lambda Q: (Q[:, 0] - np.interp(Q[:, 2], zz, mid)) * sd      # + = outer side
    u = round_(P, sd, c); bu = np.linspace(-W / 2, W / 2, 73); line = up & (P[:, 1] > .055) & (P[:, 1] < .115) & (s < .45) & (v < .42)      # the line she wears today between gaiter and boot
    e = np.array([np.median(P[k, 1]) if (k := line & (np.abs(u - x) < 5)).sum() > 3 else np.nan for x in bu]); e[np.isnan(e)] = np.nanmedian(e); e = gaussian_filter1d(e[:-1], 1.6, mode="wrap"); e = np.r_[e, e[:1]]
    # mm from each line; the first is measured along the leather, where that lies flat over her instep too
    even = [1.]; topr = lambda Q: (Q[:, 1] - np.interp(round_(Q, sd, c), bu, e)) * 1000; top = lambda Q: topr(Q) / even[0]
    toe = lambda Q: (Q[:, 2] + .158 - 8. * X(Q) ** 2 - .10 * (Q[:, 1] - .05)) * 1000; heel = lambda Q: (Q[:, 2] - .016 - .35 * (Q[:, 1] - .04) - 9 * (Q[:, 1] - .05) ** 2) * 1000
    strap = lambda Q: ((Q[:, 2] + .071) * .93 - (Q[:, 1] - .085) * .30) * 1000; rand = lambda Q: (Q[:, 1] - .020 - .010 * ss(-.12, -.185, Q[:, 2]) - .004 * ss(.02, .05, Q[:, 2])) * 1000
    HW, RC, RW = 11.5, 12.5, 9.; buckle = lambda Q: np.maximum(np.abs(round_(Q, sd, c) * .62 - 34.) - 10., np.abs(topr(Q) - RC) - RW - 1.); tab = lambda Q: np.where(Q[:, 2] > .02, np.maximum(np.abs(X(Q) * 1000) - 8.5, np.abs(top(Q) - 10) - 19), 9.)
    def height(Q):      # mm
        t, o, h, st, r, rg, bk, tb = top(Q), toe(Q), heel(Q), strap(Q), rand(Q), topr(Q) - RC, buckle(Q), ss(.8, -.8, tab(Q)); k = ss(HW + 1, HW - 1, np.abs(st)); ks = ss(RW + 1, RW - 1, np.abs(rg))
        z = cord(t, 3.) * .8 + dip(t + 4.4, 1.8, 1.4) + dip(t - 4.4, 1.8, 1.2); z = z * (1 - ks) + ks * 2.8 + dip(np.abs(rg) - RW - 1.6, 1.6, 1.3) * (t > 3) + ss(.8, -.8, bk) * 2.2 + dip(bk - 1.5, 1.3, .8)
        q = (ss(1.2, -1.2, o) * 1.5 + dip(o - 1.8, 1.6, 1.1) + ss(-1.2, 1.2, h) * 1.2 + dip(h + 1.8, 1.6, 1.)) * (1 - k) + k * 2.6 + dip(np.abs(st) - HW - 1.6, 1.6, 1.2)
        return (z + q * ss(0, -1.5, t) * ss(-.5, 1., r) + cord(r, 1.9) * .9 + dip(np.abs(r) - 3., 1.3, .8)) * (1 - tb) + tb * (3. + dip(t - 10, 3., 1.4))
    whole = np.zeros(len(p), bool); whole[at_] = True; gt = slope(top, whole); gt = np.linalg.norm(gt - n[m] * (gt * n[m]).sum(1)[:, None], axis=1) / 1000
    b = up & (P[:, 1] < .104); mm = np.zeros(len(p), bool); mm[at_[b]] = True; even[0] = np.clip(gt[b], .3, 1.2); G3[mm] += slope(lambda Q: height(Q) * 1e-3, mm); keep[mm] *= .35
    Q = P[b]; x, y = X(Q) * 1000, Q[:, 1] * 1000; t, o, h, st, r, rg, bk, tb, uu = top(Q), toe(Q), heel(Q), strap(Q), rand(Q), topr(Q) - RC, buckle(Q), tab(Q), round_(Q, sd, c); shade = lambda d, w, k: (1 - k * np.exp(-(np.maximum(d, 0) / w) ** 2))[:, None]
    cloud = map_coordinates(soft((400, 400), 14, 71 if sd < 0 else 72), [(Q[:, 2] * 1000 + uu * .5) % 399, (y + uu) % 399], order=1); deep = YEL * np.array([.62, .36, .3])
    new = YEL * np.array([1, .97, .8]) ** np.clip(cloud, -2, 2)[:, None]; new = mix(new, YEL * np.array([.93, .80, .6]), aa(-h)); new = mix(new, CRM * .985, aa(o)); new *= (1 - .10 * ss(16, 0, r) * (1 - aa(o)))[:, None]
    new = mix(new, deep, .75 * np.maximum(thread(o - 4.4, x), thread(o - 7.6, x))); new = mix(new, deep, .75 * np.maximum(thread(h + 4.4, y), thread(h + 7.6, y))); new = mix(new, TEAL, aa(np.abs(o) - 1.6))
    k = aa(np.abs(st) - HW); new = mix(new * shade(np.abs(st) - HW, 3.5, .28), TEAL, k); new = mix(new, TEAL * 2.8, .6 * k * np.maximum(thread(st - HW + 2.6, x + y), thread(st + HW - 2.6, x + y)))
    new = mix(new * shade(np.abs(t) - 2.7, 3., .22), col[mm], aa(-t)); new = mix(new, TEAL, aa(np.abs(t) - 2.7)); new = np.where((t > 0)[:, None], new * shade(np.abs(rg) - RW, 3.5, .25), new)
    k = aa(np.abs(rg) - RW); new = mix(new, TEAL, k); new = mix(new, TEAL * 2.8, .6 * k * np.maximum(thread(rg - RW + 2.4, uu), thread(rg + RW - 2.4, uu))); new = mix(new, CRM, aa(bk)); new = mix(new, TEAL * 1.6, .7 * thread(bk + 2.6, rg + uu))
    k = aa(tb); new = mix(new, TEAL, k); new = mix(new, TEAL * 2.8, .6 * k * thread(tb + 2.4, x + y)); new = np.where((o > 0)[:, None], new * shade(r, 3., .25), new); col[mm] = mix(mix(new, CRM * .97, aa(r)), TEAL, aa(np.abs(r) - 1.5))
    # the tread, notch by notch along the rim of the dark rubber
    M_ = np.zeros(len(p), bool); M_[at_[~up]] = True; Q = p[M_]; ang = lambda Q: np.arctan2(X(Q), -(Q[:, 2] + .07)); q = np.linspace(-np.pi, np.pi, 181); side = np.abs(n[M_][:, 1]) < .55; far = np.hypot(X(Q), Q[:, 2] + .07)
    rr = np.array([np.percentile(far[k], 80) if (k := side & (np.abs(ang(Q) - a) < .04)).sum() > 3 else np.nan for a in q]); rr[np.isnan(rr)] = np.nanmedian(rr); arc = np.r_[0, np.cumsum(np.hypot(np.diff(rr * np.sin(q)), np.diff(rr * np.cos(q))))] * 1000; step = arc[-1] / round(arc[-1] / 15.)
    dark = (c0[M_][:, 2] > c0[M_][:, 0] * 1.2) & side; dark = dark * ss(-1, -3, (Q[:, 1] - np.percentile(Q[dark, 1], 97)) * 1000); notch = lambda Q: np.abs(np.mod(np.interp(ang(Q), q, arc), step) - step / 2)
    G3[M_] += np.where(side[:, None], slope(lambda Q: ss(3.4, 2.2, notch(Q)) * dark * -2.2e-3, M_), 0); col[M_] = np.where(side[:, None], c0[M_] * (1 - .45 * ss(3.6, 2.4, notch(Q)) * dark)[:, None], c0[M_])
