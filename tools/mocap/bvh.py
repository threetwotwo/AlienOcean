"""Minimal BVH reader + forward kinematics (numpy only). Portable: no project names.

read(path) -> Bvh with .names, .parents, .offsets, .frame_time, .world(frames=None) -> (F, J, 3) positions
and .world_rot() -> (F, J, 3, 3) rotations. Channel order is taken from each joint's CHANNELS line.
"""
import numpy as np


class Bvh:
    def __init__(self):
        self.names, self.parents, self.offsets, self.channels = [], [], [], []
        self.frame_time = 1.0 / 120.0
        self.motion = None

    def index(self, name):
        return self.names.index(name)

    def _rot(self, axis, deg):
        a = np.radians(deg)
        c, s = np.cos(a), np.sin(a)
        o, z = np.ones_like(a), np.zeros_like(a)
        if axis == "X":
            m = [[o, z, z], [z, c, -s], [z, s, c]]
        elif axis == "Y":
            m = [[c, z, s], [z, o, z], [-s, z, c]]
        else:
            m = [[c, -s, z], [s, c, z], [z, z, o]]
        return np.moveaxis(np.array(m), [0, 1], [-2, -1])

    def fk(self):
        F = self.motion.shape[0]
        J = len(self.names)
        pos = np.zeros((F, J, 3))
        rot = np.zeros((F, J, 3, 3))
        col = 0
        for j in range(J):
            local_r = np.broadcast_to(np.eye(3), (F, 3, 3)).copy()
            local_t = np.broadcast_to(np.array(self.offsets[j], float), (F, 3)).copy()
            for ch in self.channels[j]:
                v = self.motion[:, col]
                col += 1
                if ch.endswith("position"):
                    local_t[:, "XYZ".index(ch[0])] = v + (0.0 if self.parents[j] >= 0 else 0.0)
                else:
                    local_r = local_r @ self._rot(ch[0], v)
            p = self.parents[j]
            if p < 0:
                rot[:, j] = local_r
                pos[:, j] = local_t
            else:
                rot[:, j] = rot[:, p] @ local_r
                pos[:, j] = pos[:, p] + np.einsum("fij,fj->fi", rot[:, p], local_t)
        return pos, rot


def read(path):
    b = Bvh()
    with open(path) as f:
        toks = f.read().split()
    i = 0
    stack = []
    while i < len(toks):
        t = toks[i]
        if t in ("ROOT", "JOINT"):
            b.names.append(toks[i + 1])
            b.parents.append(stack[-1] if stack else -1)
            b.channels.append([])
            b.offsets.append([0.0, 0.0, 0.0])
            cur = len(b.names) - 1
            i += 2
        elif t == "End":
            # end site: a joint with no channels
            b.names.append(b.names[stack[-1]] + "_end")
            b.parents.append(stack[-1])
            b.channels.append([])
            b.offsets.append([0.0, 0.0, 0.0])
            cur = len(b.names) - 1
            i += 2
        elif t == "{":
            stack.append(cur)
            i += 1
        elif t == "}":
            stack.pop()
            i += 1
        elif t == "OFFSET":
            b.offsets[stack[-1]] = [float(x) for x in toks[i + 1:i + 4]]
            i += 4
        elif t == "CHANNELS":
            n = int(toks[i + 1])
            b.channels[stack[-1]] = toks[i + 2:i + 2 + n]
            i += 2 + n
        elif t == "MOTION":
            nf = int(toks[i + 2])
            b.frame_time = float(toks[i + 5])
            nc = sum(len(c) for c in b.channels)
            vals = np.array(toks[i + 6:i + 6 + nf * nc], float)
            b.motion = vals.reshape(nf, nc)
            break
        else:
            i += 1
    return b
