# © 2026 Byleem Codex.
"""Carga y normalización de assets (dict/JSON): esqueleto + partes + materiales."""
import json
import math
import numpy as np
from .skeleton import Skeleton
from .mathutil import align_y, euler_deg
from .palette import ramp_colors, outline_of, hex_color


class Part:
    def __init__(self, d, idx):
        self.name = d.get("name", f"part{idx}")
        self.bone = d["bone"]
        self.material = d["material"]
        shape = d["shape"]
        pos = np.asarray(d.get("pos", [0, 0, 0]), float)
        R = euler_deg(d.get("rot", [0, 0, 0]))
        if "from" in d:  # capsule/cilindro/cono definidos por extremos
            a = np.asarray(d["from"], float)
            b = np.asarray(d["to"], float)
            pos = (a + b) / 2
            R = align_y(b - a)
            half = float(np.linalg.norm(b - a)) / 2
        else:
            half = float(d.get("half", 0.1))
        if shape == "ellipsoid":
            self.kind, self.p = "ellipsoid", {"size": np.asarray(d["size"], float)}
            self.bound = float(max(self.p["size"]))
        elif shape == "box":
            s = np.asarray(d["size"], float)
            self.kind, self.p = "box", {"size": s, "round": float(d.get("round", 0.0))}
            self.bound = float(np.linalg.norm(s))
        elif shape == "capsule":
            r = float(d["radius"])
            self.kind, self.p = "capsule", {"radius": r, "half": max(half, 1e-4)}
            self.bound = half + r
        elif shape in ("cylinder", "cone", "frustum"):
            r0 = float(d.get("radius", 0.1))
            r1 = float(d.get("radius2", r0 if shape != "cone" else 0.0))
            if shape == "cone":
                r1 = 0.0
            sc = d.get("scale", [1, 1])
            self.kind = "frustum"
            self.p = {"r0": r0, "r1": r1, "half": max(half, 1e-4), "scale": (float(sc[0]), float(sc[1]))}
            self.bound = math.hypot(half, max(r0, r1) * max(sc))
        else:
            raise ValueError(f"forma desconocida: {shape}")
        self.R, self.t = R, pos


class Material:
    def __init__(self, name, spec):
        if isinstance(spec, (str, list)):
            spec = {"ramp": spec}
        self.name = name
        self.ramp = ramp_colors(spec["ramp"])
        self.keep = bool(spec.get("keep", False))
        o = spec.get("outline", "auto")
        self.outline = outline_of(self.ramp) if o in ("auto", None) else (None if o is False else hex_color(o))


class Asset:
    def __init__(self, data):
        self.data = data
        self.name = data.get("name", "asset")
        self.skeleton = Skeleton(data["bones"])
        self.mat_names = list(data["materials"])
        self.materials = [Material(n, data["materials"][n]) for n in self.mat_names]
        mid = {n: i for i, n in enumerate(self.mat_names)}
        self.parts = []
        for i, pd in enumerate(data["parts"]):
            pd = dict(pd)
            if pd["bone"] not in self.skeleton.parent:
                raise ValueError(f"parte '{pd.get('name')}': hueso inexistente {pd['bone']}")
            self.parts.append(Part(pd, i))
            self.parts[-1].mat = mid[pd["material"]]
        self.fit = float(data.get("fit", 1.0))
        self.shadow = data.get("shadow", {"rx": 0.2, "rz": 0.2})
        self.animator = data.get("animator", {"type": "static"})
        self.icon_roll = float(data.get("icon_roll", 0.0))

    def palette(self):
        cols = set()
        for m in self.materials:
            cols.update(m.ramp)
            if m.outline:
                cols.add(m.outline)
        return cols


def build_asset(src):
    """src: ruta .json, dict de asset, o dict {"archetype": nombre, "params": {...}}."""
    if isinstance(src, (str, bytes)) or hasattr(src, "__fspath__"):
        with open(src, "r", encoding="utf-8") as f:
            src = json.load(f)
    if "archetype" in src:
        from . import archetypes
        src = archetypes.build(src["archetype"], src.get("params", {}))
    return Asset(src)
