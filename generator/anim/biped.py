# © 2026 Byleem Codex.
"""Animador de bípedos: idle (respiración), walk (contacto/abajo/paso/arriba) y run (con fase aérea)."""
import math
from ..skeleton import Pose
from .common import Animator, ClipDef, Leg, Gait, fit_stride, foot_events


class Biped(Animator):
    def __init__(self, asset, upp):
        super().__init__(asset, upp)
        c = self.cfg
        self.pelvis, self.chest, self.head = c["pelvis"], c["chest"], c["head"]
        self.build = float(c.get("build", 1.0))
        self.legs = []
        for i, lg in enumerate(c["legs"]):
            self.legs.append(Leg(self.skel, lg["upper"], lg["lower"], lg["foot"], 0.5 * (i % 2),
                                 lg.get("bend", 1.0), lg.get("side", str(i))))
        self.arms = c.get("arms", [])
        fk = self.skel.fk()
        self.ah = fk[self.legs[0].foot][1][1]
        self.L = self.legs[0].L1 + self.legs[0].L2
        self.hip_rest = fk[self.pelvis][1][1]
        leg_ratio = self.L / asset.fit
        self.sf = min(1.2, max(0.7, leg_ratio / 0.25)) / math.sqrt(self.build)
        self.gaits = {"walk": self._gait("walk"), "run": self._gait("run")}

    def _gait(self, kind):
        L, ah, upp, b = self.L, self.ah, self.upp, self.build
        if kind == "walk":
            g = Gait(0.6, 1.6 * L * self.sf, max(0.15 * L, 1.4 * upp), ah + 0.975 * L,
                     max(0.05 * L * b, 1.0 * upp), -1)
        else:
            g = Gait(0.36, 2.8 * L * self.sf, max(0.35 * L, 2.0 * upp), ah + 0.74 * L,
                     min(max(0.12 * L * b, 1.0 * upp), 0.22 * L), +1)
        return fit_stride(g, L, ah)

    # ---- poses ----
    def idle_pose(self, phi):
        p = Pose()
        br = 0.5 - 0.5 * math.cos(2 * math.pi * phi)
        brl = 0.5 - 0.5 * math.cos(2 * math.pi * (phi - 0.12))
        p.o(self.chest, y=-0.9 * self.upp * br * 0 + 0.8 * self.upp * br - 0.4 * self.upp)
        p.o(self.head, y=0.5 * self.upp * (brl - br))
        p.r(self.head, x=1.5 * (brl - 0.5))
        for a in self.arms:
            sgn = 1 if a["side"] == "l" else -1
            p.r(a["upper"], x=2.0 * brl, z=sgn * (1.5 + 2.0 * brl))
            p.r(a["lower"], x=-4 - 3.0 * brl)
        return p

    def gait_pose(self, kind, phi):
        g = self.gaits[kind]
        run = kind == "run"
        p = Pose()
        hy = g.hip_y(phi)
        p.o(self.pelvis, y=hy - self.hip_rest)
        lean = 16.0 if run else 3.0
        twist = (10.0 if run else 5.0)
        c2 = math.cos(2 * math.pi * phi)
        p.r(self.chest, x=lean + (2.0 if run else 0.6) * math.cos(4 * math.pi * (phi - g.beta / 2)) * (1 if run else -1),
            y=twist * c2, z=(1.5 if run else 2.0) * c2)
        p.r(self.head, x=-lean * 0.75, y=-0.55 * twist * c2)
        # brazos: contrafase con la pierna del mismo lado + retardo hombro->codo
        A = 52.0 if run else 26.0
        b0, b1 = (78.0, 14.0) if run else (10.0, 16.0)
        lag = 0.09
        for a in self.arms:
            side = a["side"]
            opp = [lg for lg in self.legs if lg.name != side][0]
            ph = (phi + opp.phase) % 1.0   # fase de la pierna opuesta (0 = adelante)
            fwd = A * math.cos(2 * math.pi * (ph - lag * 0.4))
            bend = b0 + b1 * (0.5 + 0.5 * math.cos(2 * math.pi * (ph - lag)))
            p.r(a["upper"], x=-fwd * 1.0 + (0 if not run else 0), z=(1 if side == "l" else -1) * (3 if not run else 8))
            p.r(a["lower"], x=-bend)
        # piernas por IK con apoyo sin deslizamiento
        fk = self.skel.fk(p)
        for lg in self.legs:
            z, y, ang = g.foot((phi + lg.phase) % 1.0, self.ah)
            lg.solve(p, fk, y, z, ang)
        return p

    def clips(self, frames=None):
        fr = {"idle": 4, "walk": 8, "run": 8}
        fr.update(frames or {})
        fps = {"idle": 4, "walk": 10, "run": 14}
        out = {"idle": ClipDef("idle", fr["idle"], fps["idle"], True, self.idle_pose, "idle")}
        for k in ("walk", "run"):
            g = self.gaits[k]
            out[k] = ClipDef(k, fr[k], fps[k], True, (lambda ph, k=k: self.gait_pose(k, ph)), "gait",
                             foot_events(self.legs, fr[k]),
                             {"stride": g.stride, "beta": g.beta, "speed": g.stride * fps[k] / fr[k],
                              "phase_dirs": [lg.name for lg in self.legs]})
        return out
