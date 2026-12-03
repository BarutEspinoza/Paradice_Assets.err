# © 2026 Byleem Codex.
"""Ray casting vectorizado a resolución supersampleada: buffers de profundidad, material, parte y luz."""
import numpy as np
from .primitives import SHAPES

T0 = 8.0


def cast(parts_world, cam, light_w):
    """parts_world: lista de (part, R, t). Devuelve depth, mat, partid, lam (H*ss, W*ss)."""
    S = cam.ss
    W = H = cam.size * S
    depth = np.full((H, W), np.inf)
    mat = np.full((H, W), -1, np.int16)
    pid = np.full((H, W), -1, np.int16)
    lam = np.zeros((H, W), np.float32)
    ax, ay = cam.anchor
    d = cam.d
    for k, (part, R, t) in enumerate(parts_world):
        cx, cy = cam.project(t)
        r = part.bound * cam.ppu + 1.0
        x0 = max(0, int(np.floor((cx - r) * S)))
        x1 = min(W, int(np.ceil((cx + r) * S)))
        y0 = max(0, int(np.floor((cy - r) * S)))
        y1 = min(H, int(np.ceil((cy + r) * S)))
        if x1 <= x0 or y1 <= y0:
            continue
        xs = ((np.arange(x0, x1) + 0.5) / S - ax) / cam.ppu
        ys = (ay - (np.arange(y0, y1) + 0.5) / S) / cam.ppu
        gx, gy = np.meshgrid(xs, ys)
        o = (gx[..., None] * cam.right + gy[..., None] * cam.up - cam.d * T0).reshape(-1, 3)
        ol = (o - t) @ R
        dl = d @ R
        tt, nl = SHAPES[part.kind](ol, dl, part.p)
        tt = tt.reshape(y1 - y0, x1 - x0)
        sub = depth[y0:y1, x0:x1]
        m = tt < sub
        if not m.any():
            continue
        nw = (nl @ R.T).reshape(y1 - y0, x1 - x0, 3)
        l = np.maximum(nw @ light_w, 0.0)
        sub[m] = tt[m]
        mat[y0:y1, x0:x1][m] = part.mat
        pid[y0:y1, x0:x1][m] = k
        lam[y0:y1, x0:x1][m] = l[m]
    return depth, mat, pid, lam
