# © 2026 Byleem Codex.
"""Pipeline de render de un frame: FK -> ray casting -> toon -> reducción -> limpieza -> contorno -> sombra."""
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


def resolve(asset, cfg: RenderConfig):
    """Fija ppu y pivote (constantes para todas las animaciones/direcciones del asset)."""
    ppu = cfg.ppu or cfg.size * cfg.fill / asset.fit
    if cfg.anchor is not None:
        anchor = tuple(cfg.anchor)
    elif cfg.pitch >= 75:  # vista cenital: centrar la huella
        anchor = (cfg.size / 2, cfg.size / 2)
    else:
        anchor = (cfg.size / 2, round(cfg.size * 0.84))
    return replace(cfg, ppu=ppu, anchor=anchor)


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
        return Camera(azimuth + c.yaw_offset, c.pitch, c.ppu, c.size, c.anchor, c.ss)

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
