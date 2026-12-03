# © 2026 Byleem Codex.
"""Reducción a resolución nativa (voto mayoritario), bandas de toon, limpieza pixel-art, contorno y sombra."""
import numpy as np

THRESH = {1: [], 2: [0.4], 3: [0.18, 0.62], 4: [0.12, 0.5, 0.82]}


def bands_from_lam(mat, lam, nbands):
    band = np.zeros(mat.shape, np.int8)
    for m, nb in enumerate(nbands):
        sel = mat == m
        if sel.any() and nb > 1:
            band[sel] = np.searchsorted(np.array(THRESH[nb], np.float32), lam[sel], side="right")
    return band


def downsample(depth, mat, pid, band, S, nmat, keep, coverage=0.5):
    """Voto mayoritario por bloque SxS. Devuelve M, B, D, P nativos (M=-1 vacío)."""
    h, w = depth.shape[0] // S, depth.shape[1] // S

    def blocks(a):
        return a.reshape(h, S, w, S).transpose(0, 2, 1, 3).reshape(h, w, S * S)

    bm, bd, bp, bb = blocks(mat), blocks(depth), blocks(pid), blocks(band)
    score = np.zeros((h, w, nmat), np.float32)
    for m in range(nmat):
        score[..., m] = (bm == m).sum(-1) * (2.0 if keep[m] else 1.0)
    M = score.argmax(-1).astype(np.int16)
    best = score.max(-1)
    M[best < coverage * S * S] = -1
    sel = bm == M[..., None]
    dd = np.where(sel, bd, np.inf)
    amin = dd.argmin(-1)[..., None]
    D = np.take_along_axis(dd, amin, -1)[..., 0]
    P = np.take_along_axis(bp, amin, -1)[..., 0]
    B = np.zeros((h, w), np.int8)
    bestc = np.full((h, w), -1)
    for b in range(4):
        c = ((bb == b) & sel).sum(-1)
        upd = c > bestc
        B[upd] = b
        bestc[upd] = c[upd]
    return M, B, D, P


def _sh(a, dy, dx, fill):
    out = np.full_like(a, fill)
    h, w = a.shape
    ys, yd = (slice(dy, h), slice(0, h - dy)) if dy >= 0 else (slice(0, h + dy), slice(-dy, h))
    xs, xd = (slice(dx, w), slice(0, w - dx)) if dx >= 0 else (slice(0, w + dx), slice(-dx, w))
    out[yd, xd] = a[ys, xs]
    return out


NB4 = [(-1, 0), (1, 0), (0, -1), (0, 1)]


def cleanup(M, B, D, P, keep):
    """Limpieza pixel-art: rellena agujeros de 1px, quita píxeles huérfanos y ruido de bandas."""
    M, B, D, P = M.copy(), B.copy(), D.copy(), P.copy()
    keep = np.array(list(keep) + [False])
    for _ in range(2):
        op = M >= 0
        cnt = sum(_sh(op, dy, dx, False).astype(int) for dy, dx in NB4)
        # agujeros de 1px (>=3 vecinos opacos)
        hole = (~op) & (cnt >= 3)
        if hole.any():
            nbm = [_sh(M, dy, dx, -1) for dy, dx in NB4]
            nbd = [_sh(D, dy, dx, np.inf) for dy, dx in NB4]
            nbb = [_sh(B, dy, dx, 0) for dy, dx in NB4]
            nbp = [_sh(P, dy, dx, -1) for dy, dx in NB4]
            bi = np.argmin(np.stack(nbd), 0)
            for arr, nb in ((M, nbm), (D, nbd), (B, nbb), (P, nbp)):
                pick = np.take_along_axis(np.stack(nb), bi[None], 0)[0]
                arr[hole] = pick[hole]
        # huérfanos (sin vecinos 4-conectados), salvo materiales de detalle
        op = M >= 0
        cnt = sum(_sh(op, dy, dx, False).astype(int) for dy, dx in NB4)
        kp = keep[M]
        orphan = op & (cnt == 0) & ~kp
        M[orphan] = -1
    # ruido de bandas: píxel cuya banda difiere de >=3 vecinos del mismo material que coinciden
    nbm = [_sh(M, dy, dx, -2) for dy, dx in NB4]
    nbb = [_sh(B, dy, dx, 9) for dy, dx in NB4]
    B2 = B.copy()
    for b in range(4):
        c = sum(((nm == M) & (nb == b)).astype(int) for nm, nb in zip(nbm, nbb))
        fix = (M >= 0) & (c >= 3) & (B != b)
        B2[fix] = b
    B = B2
    # ruido de material (no 'keep'): >=3 vecinos de otro material coincidente
    nbm = [_sh(M, dy, dx, -2) for dy, dx in NB4]
    for m in np.unique(M[M >= 0]):
        c = sum((nm == m).astype(int) for nm in nbm)
        fix = (M >= 0) & (M != m) & (c >= 3) & ~keep[M]
        M[fix] = m
    return M, B, D, P


def render_rgba(M, B, D, P, colors, outlines, cfg_outline, global_outline, inner, inner_thr):
    """Aplica contorno y devuelve imagen RGBA uint8 (sin sombra).

    colors: (nmat,4,3); outlines: (nmat,3) con -1 si el material no genera contorno.
    cfg_outline: 'selective' | 'global' | 'none'."""
    h, w = M.shape
    op = M >= 0
    img = np.zeros((h, w, 4), np.uint8)
    Bc = np.clip(B, 0, 3)
    Mc = np.clip(M, 0, None)
    img[..., :3] = colors[Mc, Bc]
    img[..., 3] = np.where(op, 255, 0)
    img[~op] = 0
    if cfg_outline == "none":
        return img
    # contorno interior por salto de profundidad (separa miembros del cuerpo)
    if inner:
        ink = np.zeros((h, w), bool)
        for dy, dx in NB4:
            nm = _sh(M, dy, dx, -1)
            nd = _sh(D, dy, dx, np.inf)
            npid = _sh(P, dy, dx, -1)
            with np.errstate(invalid="ignore"):
                ink |= op & (nm >= 0) & (npid != P) & (D - nd > inner_thr)
        for_mat = outlines[Mc]
        colr = np.where((for_mat[..., 0:1] < 0), colors[Mc, 0], for_mat)
        if cfg_outline == "global":
            colr = np.broadcast_to(np.array(global_outline), (h, w, 3))
        img[ink, :3] = colr[ink]
    # contorno exterior 4-conectado (sin esquinas dobles)
    cnt = sum(_sh(op, dy, dx, False).astype(int) for dy, dx in NB4)
    out = (~op) & (cnt > 0)
    nbd = np.stack([_sh(D, dy, dx, np.inf) for dy, dx in NB4])
    nbm = np.stack([_sh(M, dy, dx, -1) for dy, dx in NB4])
    bi = np.argmin(nbd, 0)
    mm = np.take_along_axis(nbm, bi[None], 0)[0]
    mm = np.clip(mm, 0, None)
    colr = outlines[mm]
    colr = np.where(colr[..., 0:1] < 0, colors[mm, 0], colr)
    if cfg_outline == "global":
        colr = np.broadcast_to(np.array(global_outline), (h, w, 3))
    img[out, :3] = colr[out]
    img[out, 3] = 255
    return img


def shadow_layer(cam, rx, rz, size, core, edge, offset=(0.0, 0.0)):
    """Elipse de sombra en el suelo (plano y=0) proyectada con la cámara. Devuelve RGBA nativo."""
    # base del suelo (x,z) -> pantalla (px/py)
    A = np.array([[cam.right[0], cam.right[2]], [cam.up[0], cam.up[2]]]) * cam.ppu  # (sx,sy)=A@(gx,gz)
    A = A * np.array([[1.0], [-1.0]])  # y de imagen hacia abajo
    Mx = A @ np.diag([rx, rz])
    U, s, Vt = np.linalg.svd(Mx)
    s = np.maximum(s, [0.5, 1.3])  # grosor mínimo vertical con vista lateral
    h = w = size
    ys, xs = np.mgrid[0:h, 0:w]
    u = np.stack([xs + 0.5 - cam.anchor[0] - offset[0], ys + 0.5 - cam.anchor[1] - offset[1]], -1)
    q = (u @ U) / s
    r2 = (q * q).sum(-1)
    img = np.zeros((h, w, 4), np.uint8)
    img[r2 <= 1.0] = edge
    img[r2 <= 0.5] = core
    return img


def composite(under, over):
    out = under.copy()
    m = over[..., 3] > 0
    out[m] = over[m]
    return out
