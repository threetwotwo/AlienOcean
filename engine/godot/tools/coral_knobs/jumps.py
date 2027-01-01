# What jumps from one picture of a walk to the next? Each picture is laid over the one before by its flow; what is left over in a 24-pixel square, beyond twice its usual rest, is a jump. python3 jumps.py <folder> [<folder> ...]
import sys, glob, cv2, numpy as np
for d in sys.argv[1:]:
    v = [cv2.imread(f) for f in sorted(glob.glob(d + "/walk_*.png"))]; R = []
    H, W = v[0].shape[:2]; y, x = np.mgrid[0:H, 0:W].astype("f4")
    for a, b in zip(v, v[1:]):
        f = cv2.calcOpticalFlowFarneback(cv2.cvtColor(b, 6), cv2.cvtColor(a, 6), None, .5, 5, 25, 3, 7, 1.5, 0)
        w = cv2.remap(a.astype("f4"), x + f[..., 0], y + f[..., 1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
        e = np.abs(b - w).mean(2); R.append(e[:H // 24 * 24].reshape(H // 24, 24, W // 24, 24).mean((1, 3)))
    R = np.array(R); e = R - 2 * np.array([np.median(R[max(0, k - 5):k + 6], 0) for k in range(len(R))]); e = e[:, 1:-1, 1:-1]
    top = np.sort(e.ravel())[::-1]; k = np.unravel_index(np.argsort(-e.ravel())[:8], e.shape)
    print(f"{d}: {len(v)} pictures, mean rest {R.mean():.2f}, strongest jump {top[0]:.1f}, squares over 8: {(e > 8).sum()}, over 15: {(e > 15).sum()}; where:", [(int(a) + 1, int(c + 1) * 24, int(b + 1) * 24, round(float(e[a, b, c]), 1)) for a, b, c in zip(*k)])
