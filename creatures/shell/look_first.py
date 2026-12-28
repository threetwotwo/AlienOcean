"""Where does the eye land first? Edges and colour against their surroundings, in three sizes: how strong the face is beside the legs.
    python3 look_first.py picture.png FACE LEGS [LEGS ...] [--thumb out.png]
FACE and LEGS are boxes x0,y0,x1,y1 as shares of the picture (0 to 1); a leg box gives way to the face. Aim over 1.9 (boxer crab from the front, 28 Dec: 1.78 in the game, 1.97 with its new legs; same boxes for both).
--thumb writes the picture as it reads at a glance, 60 pixels wide: the face must still be the first thing in it."""
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as soft
from skimage.color import rgb2lab


def pull(im):
    lab = rgb2lab(np.asarray(im.resize((800, round(800 * im.height / im.width)), 1), float) / 255)
    return sum(np.sqrt(sum((soft(lab[..., c], a) - soft(lab[..., c], b)) ** 2 for c in range(3))) for a, b in ((2, 8), (4, 16), (8, 32)))


def inside(shape, box):
    y, x = np.mgrid[:shape[0], :shape[1]]
    x0, y0, x1, y1 = (float(v) for v in box.split(','))
    return (x >= x0 * shape[1]) & (x < x1 * shape[1]) & (y >= y0 * shape[0]) & (y < y1 * shape[0])


if __name__ == '__main__':
    args = sys.argv[1:]
    out = args.pop(args.index('--thumb') + 1) if '--thumb' in args else None
    args = [a for a in args if a != '--thumb']
    im = Image.open(args[0]).convert('RGB'); s = pull(im); face = inside(s.shape, args[1])
    legs = np.any([inside(s.shape, b) for b in args[2:]], axis=0) & ~face
    print('face %.1f  legs %.1f  face over legs %.2f' % (s[face].mean(), s[legs].mean(), s[face].mean() / s[legs].mean()))
    if out:
        im.resize((60, round(60 * im.height / im.width)), 1).resize((600, round(600 * im.height / im.width)), 3).save(out)
