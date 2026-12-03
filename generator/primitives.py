# © 2026 Byleem Codex.
"""Intersección analítica rayo-primitiva (rayos paralelos: cámara ortográfica).

Todas las funciones trabajan en el espacio local de la parte:
  o: (N,3) orígenes, d: (3,) dirección unitaria común.
Devuelven (t, n): distancia (inf si falla) y normal local (N,3).
"""
import numpy as np

INF = np.inf


def _unit(n):
    return n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-12)


def ellipsoid(o, d, p):
    s = p["size"]
    oo, dd = o / s, d / s
    a = dd @ dd
    b = oo @ dd
    c = (oo * oo).sum(-1) - 1.0
    disc = b * b - a * c
    hit = disc > 0
    t = np.where(hit, (-b - np.sqrt(np.where(hit, disc, 0.0))) / a, INF)
    ts = np.where(hit, t, 0.0)
    n = (oo + ts[:, None] * dd) / s
    return t, _unit(n)


def capsule(o, d, p):
    r, h = p["radius"], p["half"]
    best = np.full(len(o), INF)
    ox, oy, oz = o[:, 0], o[:, 1], o[:, 2]
    a = d[0] ** 2 + d[2] ** 2
    if a > 1e-10:
        b = ox * d[0] + oz * d[2]
        c = ox * ox + oz * oz - r * r
        disc = b * b - a * c
        sq = np.sqrt(np.maximum(disc, 0))
        for sg in (-1, 1):
            t = (-b + sg * sq) / a
            y = oy + t * d[1]
            ok = (disc > 0) & (np.abs(y) <= h)
            best = np.minimum(best, np.where(ok, t, INF))
    for cy in (-h, h):
        oc = o - np.array([0.0, cy, 0.0])
        b = oc @ d
        c = (oc * oc).sum(-1) - r * r
        disc = b * b - c
        sq = np.sqrt(np.maximum(disc, 0))
        for sg in (-1, 1):
            t = -b + sg * sq
            y = oy + t * d[1]
            ok = (disc > 0) & ((y >= h) if cy > 0 else (y <= -h))
            best = np.minimum(best, np.where(ok, t, INF))
    ts = np.where(np.isfinite(best), best, 0.0)
    pl = o + ts[:, None] * d
    n = pl.copy()
    n[:, 1] -= np.clip(pl[:, 1], -h, h)
    return best, _unit(n)


def frustum(o, d, p):
    """Cilindro/cono/tronco con eje Y. r0 en y=-h, r1 en y=+h, escala elíptica (sx,sz)."""
    r0, r1, h = p["r0"], p["r1"], p["half"]
    sx, sz = p["scale"]
    k = (r1 - r0) / (2 * h)
    ox, oy, oz = o[:, 0] / sx, o[:, 1], o[:, 2] / sz
    dx, dy, dz = d[0] / sx, d[1], d[2] / sz
    rho0 = r0 + k * (oy + h)
    rho1 = k * dy
    a = dx * dx + dz * dz - rho1 * rho1
    b = ox * dx + oz * dz - rho0 * rho1
    c = ox * ox + oz * oz - rho0 * rho0
    best = np.full(len(o), INF)
    if abs(a) > 1e-9:
        disc = b * b - a * c
        sq = np.sqrt(np.maximum(disc, 0))
        for sg in (-1, 1):
            t = (-b + sg * sq) / a
            y = oy + t * dy
            rho = rho0 + rho1 * t
            ok = (disc > 0) & (np.abs(y) <= h) & (rho >= 0)
            best = np.minimum(best, np.where(ok, t, INF))
    else:
        with np.errstate(divide="ignore", invalid="ignore"):
            t = -c / (2 * b)
        y = oy + t * dy
        rho = rho0 + rho1 * t
        ok = np.isfinite(t) & (np.abs(y) <= h) & (rho >= 0)
        best = np.minimum(best, np.where(ok, t, INF))
    cap = np.zeros(len(o), bool)
    if abs(d[1]) > 1e-9:
        for yy, rr in ((-h, r0), (h, r1)):
            t = (yy - o[:, 1]) / d[1]
            x = ox + t * dx
            z = oz + t * dz
            ok = (x * x + z * z <= rr * rr) & (rr > 0)
            better = ok & (t < best)
            best = np.where(better, t, best)
            cap = np.where(better, True, cap)
    ts = np.where(np.isfinite(best), best, 0.0)
    pl = o + ts[:, None] * d
    rho = r0 + k * (pl[:, 1] + h)
    n = np.stack([pl[:, 0] / (sx * sx), -rho * k, pl[:, 2] / (sz * sz)], -1)
    # tapas
    capn = np.zeros_like(n)
    capn[:, 1] = np.where(pl[:, 1] > 0, 1.0, -1.0)
    n = np.where(cap[:, None], capn, n)
    return best, _unit(n)


def box(o, d, p):
    h = p["size"]
    r = p.get("round", 0.0)
    dd = np.where(np.abs(d) < 1e-12, 1e-12, d)
    t1 = (-h - o) / dd
    t2 = (h - o) / dd
    tmin = np.minimum(t1, t2)
    tmax = np.maximum(t1, t2)
    tn = tmin.max(-1)
    tf = tmax.min(-1)
    hit = tn <= tf
    if r <= 0:
        ax = tmin.argmax(-1)
        n = np.zeros((len(o), 3))
        n[np.arange(len(o)), ax] = -np.sign(dd[ax])
        return np.where(hit, tn, INF), n
    # caja redondeada: sphere tracing desde la entrada de la caja envolvente
    t = np.where(hit, tn, 0.0)
    ok = np.zeros(len(o), bool)
    hh = h - r
    for _ in range(28):
        pt = o + t[:, None] * d
        q = np.abs(pt) - hh
        sdf = np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
        done = hit & (sdf < 1e-4)
        ok |= done
        t = np.where(hit & ~done, t + np.maximum(sdf, 1e-5), t)
    hit = ok & (t <= tf + 1e-3)
    pt = o + t[:, None] * d
    q = np.abs(pt) - hh
    m = np.maximum(q, 0)
    inside = m.sum(-1) <= 1e-12
    onehot = (q == q.max(-1, keepdims=True)).astype(float)
    n = np.where(inside[:, None], onehot, m) * np.sign(pt)
    return np.where(hit, t, INF), _unit(n)


SHAPES = {"ellipsoid": ellipsoid, "capsule": capsule, "frustum": frustum, "box": box}
