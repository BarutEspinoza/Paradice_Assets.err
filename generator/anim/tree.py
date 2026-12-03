# © 2026 Byleem Codex.
"""Animador de oscilación (viento) y estático. Cada hueso con 'sway': {amp, lag} oscila con retardo de fase."""
import math
from ..skeleton import Pose
from .common import Animator, ClipDef


class Sway(Animator):
    def sway_pose(self, phi):
        p = Pose()
        for bone, s in self.skel.sway.items():
            A, lag = s.get("amp", 2.0), s.get("lag", 0.0)
            a = 2 * math.pi * (phi - lag)
            p.r(bone, x=0.55 * A * math.sin(a + 1.1) + 0.12 * A * math.sin(2 * a),
                z=A * math.sin(a) + 0.22 * A * math.sin(2 * a - 1.7))
        return p

    def clips(self, frames=None):
        n = (frames or {}).get("idle", 8)
        fps = self.cfg.get("fps", 6)
        return {"idle": ClipDef("idle", n, fps, True, self.sway_pose, "idle")}


class Static(Animator):
    def clips(self, frames=None):
        return {"idle": ClipDef("idle", 1, 1, False, lambda ph: Pose(), "static")}
