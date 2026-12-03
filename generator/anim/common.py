# © 2026 Byleem Codex.
"""Base de animación: ClipDef, IK de 2 huesos, marcha por fases (compartida por bípedos y cuadrúpedos)."""
from dataclasses import dataclass, field
import math
import numpy as np
from ..skeleton import Pose


@dataclass
class ClipDef:
    name: str
    frames: int
    fps: float
    loop: bool
    fn: object                      # fn(fase 0..1) -> Pose   (se evalúa en fase = i/frames)
    kind: str = "idle"              # idle | gait | static | transition
    events: list = field(default_factory=list)
    meta: dict = field(default_factory=dict)

    def phases(self):
        return [i / self.frames for i in range(self.frames)]

    def poses(self):
        return [self.fn(p) for p in self.phases()]


class Animator:
    """Interfaz: clips() -> {nombre: ClipDef}."""

    def __init__(self, asset, upp):
        self.asset, self.skel, self.upp = asset, asset.skeleton, upp
        self.cfg = asset.animator

    def clips(self, frames=None):
        raise NotImplementedError


class Leg:
    def __init__(self, skel, upper, lower, foot, phase, bend=1.0, name=""):
        self.upper, self.lower, self.foot, self.phase, self.bend, self.name = upper, lower, foot, phase, bend, name
        self.L1 = float(np.linalg.norm(skel.pos[lower]))
        self.L2 = float(np.linalg.norm(skel.pos[foot]))
        self.skel = skel
        self.z0 = float(skel.fk()[upper][1][2])   # z de reposo de la cadera (marco del personaje)

    def solve(self, pose, fk, ty, tz, foot_deg=0.0):
        """Coloca el tobillo en (ty,tz) del mundo (plano sagital) por IK de 2 huesos.
        Escribe rotaciones x en pose. Devuelve error de alcance (0 = alcanzable)."""
        Rp, tp = fk[self.skel.parent[self.upper]]
        hip = Rp @ self.skel.pos[self.upper] + tp
        ap = math.atan2(Rp[2, 1], Rp[1, 1])
        tz = tz + self.z0
        dy, dz = ty - hip[1], tz - hip[2]
        d_real = math.hypot(dy, dz)
        d = min(max(d_real, abs(self.L1 - self.L2) + 1e-4), (self.L1 + self.L2) * 0.9995)
        b0 = math.atan2(-dz, -dy)
        cosA = (self.L1 ** 2 + d ** 2 - self.L2 ** 2) / (2 * self.L1 * d)
        A = math.acos(min(1.0, max(-1.0, cosA)))
        a1 = b0 - self.bend * A
        ky, kz = hip[1] - self.L1 * math.cos(a1), hip[2] - self.L1 * math.sin(a1)
        a2 = math.atan2(-(tz - kz), -(ty - ky))
        pose.r(self.upper, x=math.degrees(a1 - ap))
        pose.r(self.lower, x=math.degrees(a2 - a1))
        pose.r(self.foot, x=foot_deg - math.degrees(a2))
        return abs(d_real - d)


def ease(u):
    return 0.5 - 0.5 * math.cos(math.pi * u)


@dataclass
class Gait:
    beta: float          # fracción del ciclo con el pie en el suelo
    stride: float        # distancia recorrida por ciclo (unidades)
    lift: float          # altura de paso
    y_ref: float         # altura de cadera en mitad de apoyo
    y_amp: float         # amplitud de rebote
    bounce: int          # -1 = péndulo invertido (marcha), +1 = rebote (carrera)

    def hip_y(self, phi):
        k = 0.5 - 0.5 * math.cos(4 * math.pi * (phi - self.beta / 2))
        return self.y_ref + self.bounce * self.y_amp * k

    def foot(self, phi, ah):
        """(z, y, ángulo_pie_deg) del tobillo en el marco del personaje para la fase del pie."""
        phi %= 1.0
        b, S = self.beta, self.stride
        if phi < b:  # apoyo: el pie retrocede a la velocidad del cuerpo -> sin deslizamiento
            return b * S / 2 - S * phi, ah, 0.0
        u = (phi - b) / (1 - b)
        z = -b * S / 2 + b * S * ease(u)
        y = ah + self.lift * math.sin(math.pi * u)
        s = min(1.0, u / 0.4)
        ang = 25.0 * (1 - s * s * (3 - 2 * s)) - 10.0 * math.sin(math.pi * max(0.0, (u - 0.5) / 0.5))
        return z, y, ang


def fit_stride(gait: Gait, L, ah, margin=0.985):
    """Reduce la zancada hasta que todas las posiciones de apoyo sean alcanzables por la pierna."""
    for _ in range(80):
        ok = True
        for i in range(0, 41):
            phi = gait.beta * i / 40
            z, y, _ = gait.foot(phi, ah)
            if math.hypot(z, gait.hip_y(phi) - ah) > margin * L:
                ok = False
                break
        if ok:
            return gait
        gait.stride *= 0.97
    return gait


def foot_events(legs, frames, name="footstep"):
    ev = []
    for lg in legs:
        ev.append({"frame": int(round(lg.phase * frames)) % frames, "name": name, "foot": lg.name})
    return sorted(ev, key=lambda e: e["frame"])
