import os, sys
sys.path[:0] = [os.path.join(os.path.dirname(__file__), '..'), os.path.join(os.path.dirname(__file__), '..', '..', 'maker')]
import numpy as np
from PIL import Image, ImageDraw
from species_tracer import one_photo as O


def test_a_photo_comes_square_whichever_way_the_fish_looks(tmp_path):
    for snout, tail, back in (((100, 300), (500, 200), (276, 152)), ((500, 300), (100, 200), (324, 152))):      # (back: a red dot 0.2 of the length over the middle of the fish)
        d = np.subtract(tail, snout) / 1.0; mid = np.add(snout, d / 2); n = np.array([d[1], -d[0]]) if d[0] > 0 else np.array([-d[1], d[0]]); dot = mid + 0.2 * n
        im = Image.new('RGB', (640, 480), (0, 0, 255)); ImageDraw.Draw(im).ellipse((dot[0] - 12, dot[1] - 12, dot[0] + 12, dot[1] + 12), fill=(255, 0, 0)); p = str(tmp_path / 'f.png'); im.save(p)
        q, L = O.square(p, snout, tail, 400); assert abs(L - np.hypot(*d)) < 1e-6
        a = np.argwhere(np.asarray(q)[..., 0] > 200).mean(0); assert abs(a[1] / 400 + O.FRAME[0] - 0.5) < 0.01 and abs(O.FRAME[3] - a[0] / 400 - 0.2) < 0.01      # y is up both ways
        assert O.lab(q, 0.5, 0.2)[1] > 60 and O.lab(q, 0.5, -0.2)[2] < -60
        assert O.crop(q, 0.2, 0.6, 0.0, 0.3, 2.0).size == (320, 240)


def test_stripes_and_patches():
    a = np.array(O.line([(0, 0), (.5, 0), (1, 0)], [.02, .06])); assert np.isclose(np.ptp(a[:, 1]), .06) and np.isclose(a[0, 1] - a[-1, 1], .02)
    p = np.array(O.patch([[0, 0], [1, 0], [1, 1], [0, 1]], [1, 2, 3])); assert np.allclose([p.min(), p.max()], [0, 1]); s = np.array(O.spot(.3, .1, .01)); assert np.allclose(s.mean(0), [.3, .1], atol=1e-3)
