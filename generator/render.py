# © 2026 Byleem Codex.
"""Pipeline de render de un frame: FK -> ray casting -> toon -> reducción -> limpieza -> contorno -> sombra."""
import math
from dataclasses import dataclass, field, replace
import numpy as np
from .camera import Camera, view_pitch
from .raster import cast
from . import pixelart as pa
from .palette import DEFAULT_OUTLINE


@dataclass
class RenderConfig:
    size: int = 32
    pitch: float = 40.0
    ppu: float = None            # píxeles por unidad; None = auto desde asset.fit y fill
    fill: float = 0.78           # fracción del frame que ocupa asset.fit
    anchor: tuple = None         # (x,y) del pivote; None = auto
    ss: int = 4
    light: tuple = (-0.5, 0.7, 0.55)   # relativa a la cámara (x der, y arriba, z hacia el espectador)
    outline: str = "selective"   # selective | global | none
    outline_color: tuple = DEFAULT_OUTLINE
    inner_outline: bool = True
    inner_thr: float = 0.07
    coverage: float = 0.5
    shadow: bool = True
    shadow_core: tuple = (52, 48, 60, 96)
    shadow_edge: tuple = (52, 48, 60, 52)
    yaw_offset: float = 0.0
    fit: str = "frame"           # frame: ppu desde asset.fit | bounds: encaja la caja proyectada del modelo (iconos)
    roll: float = None           # giro de cámara (grados); None = asset.icon_roll en modo bounds, 0 si no


def _part_extent(p, Rw, d):
    """Semiextensión de una parte (ya orientada con Rw) a lo largo de la dirección unitaria d (conservadora).
    Aritmética escalar explícita (el mismo orden de sumas que la versión C++)."""
    R = Rw.tolist()
    d0, d1, d2 = float(d[0]), float(d[1]), float(d[2])
    q0 = (R[0][0] * d0 + R[1][0] * d1) + R[2][0] * d2
    q1 = (R[0][1] * d0 + R[1][1] * d1) + R[2][1] * d2
    q2 = (R[0][2] * d0 + R[1][2] * d1) + R[2][2] * d2
    if p.kind == "ellipsoid":
        s = p.p["size"]
        a0, a1, a2 = q0 * float(s[0]), q1 * float(s[1]), q2 * float(s[2])
        return math.sqrt((a0 * a0 + a1 * a1) + a2 * a2)
    if p.kind == "box":
        s = p.p["size"]
        return (abs(q0) * float(s[0]) + abs(q1) * float(s[1])) + abs(q2) * float(s[2])
    if p.kind == "capsule":
        return abs(q1) * p.p["half"] + p.p["radius"]
    sx, sz = p.p["scale"]
    r = max(p.p["r0"], p.p["r1"])
    a0, a2 = sx * q0, sz * q2
    return abs(q1) * p.p["half"] + r * math.sqrt(a0 * a0 + a2 * a2)


def model_bounds(asset, cam):
    """Caja proyectada (xmin, xmax, ymin, ymax) del modelo en reposo, en unidades de pantalla (x der, y arriba)."""
    fk = asset.skeleton.fk()
    x0 = y0 = 1e30
    x1 = y1 = -1e30
    for p in asset.parts:
        Rb, tb = fk[p.bone]
        Rw, c = Rb @ p.R, Rb @ p.t + tb
        cl = c.tolist()
        for d, horiz in ((cam.right, True), (cam.up, False)):
            e = _part_extent(p, Rw, d)
            m = (cl[0] * float(d[0]) + cl[1] * float(d[1])) + cl[2] * float(d[2])
            if horiz:
                x0, x1 = min(x0, m - e), max(x1, m + e)
            else:
                y0, y1 = min(y0, m - e), max(y1, m + e)
    return x0, x1, y0, y1


def resolve(asset, cfg: RenderConfig):
    """Fija ppu y pivote (constantes para todas las animaciones/direcciones del asset)."""
    roll = cfg.roll
    if roll is None:
        roll = asset.icon_roll if cfg.fit == "bounds" else 0.0
    if cfg.fit == "bounds":
        cam = Camera(cfg.yaw_offset, cfg.pitch, 1.0, cfg.size, (0.0, 0.0), 1, roll)
        x0, x1, y0, y1 = model_bounds(asset, cam)
        ppu = cfg.ppu or round(cfg.size * cfg.fill / max(x1 - x0, y1 - y0, 1e-6), 5)
        anchor = (round(cfg.size / 2 - (x0 + x1) / 2 * ppu, 5), round(cfg.size / 2 + (y0 + y1) / 2 * ppu, 5))
        if cfg.anchor is not None:
            anchor = tuple(cfg.anchor)
        return replace(cfg, ppu=ppu, anchor=anchor, roll=roll)
    ppu = cfg.ppu or cfg.size * cfg.fill / asset.fit
    if cfg.anchor is not None:
        anchor = tuple(cfg.anchor)
    elif cfg.pitch >= 75:  # vista cenital: centrar la huella
        anchor = (cfg.size / 2, cfg.size / 2)
    else:
        anchor = (cfg.size / 2, round(cfg.size * 0.84))
    return replace(cfg, ppu=ppu, anchor=anchor, roll=roll)


class Renderer:
    def __init__(self, asset, cfg: RenderConfig):
        self.asset = asset
        self.cfg = resolve(asset, cfg)
        mats = asset.materials
        self.nbands = [len(m.ramp) for m in mats]
        self.keep = [m.keep for m in mats]
        self.colors = np.zeros((len(mats), 4, 3), np.uint8)
        self.outlines = np.full((len(mats), 3), -1, np.int16)
        for i, m in enumerate(mats):
            for b in range(4):
                self.colors[i, b] = m.ramp[min(b, len(m.ramp) - 1)]
            if m.outline is not None:
                self.outlines[i] = m.outline

    def allowed_colors(self):
        """Conjunto cerrado de RGBA que puede aparecer en las salidas."""
        cfg = self.cfg
        s = {(*c, 255) for c in self.asset.palette()}
        s.add((*cfg.outline_color, 255))
        s.add(tuple(cfg.shadow_core))
        s.add(tuple(cfg.shadow_edge))
        s.add((0, 0, 0, 0))
        return s

    def camera(self, azimuth):
        c = self.cfg
        return Camera(azimuth + c.yaw_offset, c.pitch, c.ppu, c.size, c.anchor, c.ss, c.roll)

    def render(self, pose, azimuth, fk=None):
        cfg, asset = self.cfg, self.asset
        fk = fk or asset.skeleton.fk(pose)
        pw = []
        for p in asset.parts:
            Rb, tb = fk[p.bone]
            pw.append((p, Rb @ p.R, Rb @ p.t + tb))
        cam = self.camera(azimuth)
        lw = cam.light_world(cfg.light)
        depth, mat, pid, lam = cast(pw, cam, lw)
        band = pa.bands_from_lam(mat, lam, self.nbands)
        n = len(asset.materials)
        M, B, D, P = pa.downsample(depth, mat, pid, band, cfg.ss, n, self.keep, cfg.coverage)
        M, B, D, P = pa.cleanup(M, B, D, P, self.keep)
        img = pa.render_rgba(M, B, D, P, self.colors, self.outlines, cfg.outline,
                             np.array(cfg.outline_color), cfg.inner_outline, cfg.inner_thr)
        if cfg.outline != "none" and cfg.outline == "global":
            pass
        if cfg.shadow:
            sh = asset.shadow
            lay = pa.shadow_layer(cam, sh.get("rx", 0.2), sh.get("rz", 0.2), cfg.size,
                                  cfg.shadow_core, cfg.shadow_edge, sh.get("off", (0, 0)))
            img = pa.composite(lay, img)
        return img
