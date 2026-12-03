# © 2026 Byleem Codex.
"""Animador de cuadrúpedos: idle, walk (paso diagonal con retardo entre pares) y run (trote con suspensión)."""
import math
from ..skeleton import Pose
from .common import Animator, ClipDef, Leg, Gait, fit_stride

# fases de apoyo por pata: (walk, run). LF+RH forman un par diagonal, RF+LH el otro.
PHASES = {"lf": (0.0, 0.0), "rh": (0.9, 0.0), "rf": (0.5, 0.5), "lh": (0.4, 0.5)}


class Quadruped(Animator):
    def __init__(self, asset, upp):
        super().__init__(asset, upp)
        c = self.cfg
        self.body, self.head, self.neck, self.tail = c["body"], c.get("head"), c.get("neck"), c.get("tail")
        self.tail2 = c.get("tail2")
        self.build = float(c.get("build", 1.0))
        fk = self.skel.fk()
        self.legs_def = c["legs"]
        self.legs = {}
        for k, lg in enumerate(self.legs_def):
            n = lg["name"]
            self.legs[n] = (Leg(self.skel, lg["upper"], lg["lower"], lg["foot"], PHASES[n][0],
                                lg.get("bend", -1.0 if lg.get("front") else 1.0), n),
                            Leg(self.skel, lg["upper"], lg["lower"], lg["foot"], PHASES[n][1],
                                lg.get("bend", -1.0 if lg.get("front") else 1.0), n))
        any_leg = next(iter(self.legs.values()))[0]
        self.ah = fk[any_leg.foot][1][1]
        self.L = min(l[0].L1 + l[0].L2 for l in self.legs.values())
        self.hip_rest = fk[self.body][1][1]
        self.sf = min(1.2, max(0.7, (self.L / asset.fit) / 0.2)) / math.sqrt(self.build)
        L, ah, u, b = self.L, self.ah, self.upp, self.build
        bob = 0.7 + 0.3 * b          # más rebote cuanto más gordo
        self.gaits = {
            "walk": fit_stride(Gait(0.66, 1.7 * L * self.sf, max(0.14 * L, 1.2 * u), ah + 0.95 * L,
                                    min(max(0.03 * L * b, 0.7 * u), 0.1 * L) * bob, -1, 10.0, 25.0), L, ah, 0.97),
            "run": fit_stride(Gait(0.42, 3.0 * L * self.sf, max(0.3 * L, 1.8 * u), ah + 0.76 * L,
                                   min(max(0.1 * L * b, 1.0 * u), 0.2 * L) * (0.8 + 0.2 * b), +1, 10.0, 25.0), L, ah, 0.97),
        }

    def idle_pose(self, phi):
        p = Pose()
        s1 = math.sin(2 * math.pi * (phi - 0.1))
        br = 0.5 - 0.5 * math.cos(2 * math.pi * phi)
        p.o(self.body, y=0.7 * self.upp * br - 0.35 * self.upp)
        p.r(self.body, x=0.6 * s1)
        if self.neck:
            p.r(self.neck, x=2.5 * s1)
        if self.head:
            p.r(self.head, x=-2.0 * s1, y=4.0 * math.sin(2 * math.pi * phi))
        if self.tail:
            p.r(self.tail, y=14 * math.sin(2 * math.pi * phi), x=4)
        if self.tail2:
            p.r(self.tail2, y=20 * math.sin(2 * math.pi * (phi - 0.15)))
        return p

    def gait_pose(self, kind, phi):
        g = self.gaits[kind]
        i = 0 if kind == "walk" else 1
        run = kind == "run"
        p = Pose()
        p.o(self.body, y=g.hip_y(phi) - self.hip_rest)
        a2 = 4 * math.pi * (phi - g.beta / 2)
        p.r(self.body, x=(3.5 if run else 1.6) * math.sin(a2))
        if self.neck:                       # cabeceo: cuello y cabeza compensan el pitch del cuerpo con retardo
            p.r(self.neck, x=(7.0 if run else 4.0) * math.sin(a2 + 1.0))
        if self.head:
            p.r(self.head, x=-(6.0 if run else 3.0) * math.sin(a2 + 1.0))
        sw = 2 * math.pi * phi
        if self.tail:
            p.r(self.tail, y=(22 if run else 12) * math.sin(sw), x=(12 if run else 4))
        if self.tail2:                      # continuación de la cola: más amplitud y retardo (follow-through)
            p.r(self.tail2, y=(34 if run else 22) * math.sin(sw - 0.9), x=(8 if run else 3))
        fk = self.skel.fk(p)
        for n, lgs in self.legs.items():
            lg = lgs[i]
            z, y, ang = g.foot((phi + lg.phase) % 1.0, self.ah)
            lg.solve(p, fk, y, z, ang * 0.6)
        return p

    def clips(self, frames=None):
        fr = {"idle": 4, "walk": 8, "run": 8}
        fr.update(frames or {})
        fps = {"idle": 4, "walk": 10, "run": 14}
        out = {"idle": ClipDef("idle", fr["idle"], fps["idle"], True, self.idle_pose, "idle")}
        for k, i in (("walk", 0), ("run", 1)):
            g = self.gaits[k]
            ev = [{"frame": int(round(l[i].phase * fr[k])) % fr[k], "name": "footstep", "foot": n}
                  for n, l in self.legs.items()]
            out[k] = ClipDef(k, fr[k], fps[k], True, (lambda ph, k=k: self.gait_pose(k, ph)), "gait",
                             sorted(ev, key=lambda e: e["frame"]),
                             {"stride": g.stride, "beta": g.beta, "speed": g.stride * fps[k] / fr[k],
                              "phase_dirs": list(self.legs)})
        return out
