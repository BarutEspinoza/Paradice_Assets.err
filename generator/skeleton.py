# © 2026 Byleem Codex.
"""Esqueleto (jerarquía de huesos), pose y cinemática directa (FK)."""
import numpy as np
from .mathutil import euler_deg


class Pose:
    """Pose = rotaciones (grados, euler xyz) y desplazamientos por hueso, relativos al reposo."""

    def __init__(self):
        self.rot = {}
        self.off = {}

    def r(self, bone, x=0.0, y=0.0, z=0.0):
        v = self.rot.setdefault(bone, np.zeros(3))
        v += (x, y, z)
        return self

    def o(self, bone, x=0.0, y=0.0, z=0.0):
        v = self.off.setdefault(bone, np.zeros(3))
        v += (x, y, z)
        return self

    def copy(self):
        p = Pose()
        p.rot = {k: v.copy() for k, v in self.rot.items()}
        p.off = {k: v.copy() for k, v in self.off.items()}
        return p


def blend(a: Pose, b: Pose, w: float) -> Pose:
    """Mezcla lineal de dos poses (w=0 -> a, w=1 -> b)."""
    out = Pose()
    for k in set(a.rot) | set(b.rot):
        out.rot[k] = a.rot.get(k, np.zeros(3)) * (1 - w) + b.rot.get(k, np.zeros(3)) * w
    for k in set(a.off) | set(b.off):
        out.off[k] = a.off.get(k, np.zeros(3)) * (1 - w) + b.off.get(k, np.zeros(3)) * w
    return out


class Skeleton:
    def __init__(self, bones: dict):
        self.names = list(bones)
        self.parent = {}
        self.pos = {}
        self.rest_R = {}
        for n, b in bones.items():
            p = b.get("parent")
            if p is not None and p not in self.parent:
                raise ValueError(f"hueso '{n}': el padre '{p}' debe declararse antes")
            self.parent[n] = p
            self.pos[n] = np.asarray(b.get("pos", [0, 0, 0]), float)
            self.rest_R[n] = euler_deg(b.get("rot", [0, 0, 0]))
        self.sway = {n: b["sway"] for n, b in bones.items() if "sway" in b}

    def fk(self, pose: Pose = None):
        """Devuelve {hueso: (R 3x3, t 3)} en coordenadas de personaje."""
        pose = pose or Pose()
        out = {}
        for n in self.names:
            off = pose.off.get(n)
            local_t = self.pos[n] + (off if off is not None else 0.0)
            rv = pose.rot.get(n)
            R = self.rest_R[n] @ (euler_deg(rv) if rv is not None else np.eye(3))
            p = self.parent[n]
            if p is None:
                out[n] = (R, local_t.copy())
            else:
                Rp, tp = out[p]
                out[n] = (Rp @ R, Rp @ local_t + tp)
        return out
