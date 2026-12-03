# © 2026 Byleem Codex.
"""Arquetipos: distribuciones estadísticas de parámetros + constructores de assets (dict serializable).

Cada arquetipo expone  sample(rng) -> params  y  build(params) -> asset (dict/JSON).
La semilla controla todo: misma semilla -> mismo asset."""
from .palette import FAMILIES

_REG = {}


def register(name):
    def deco(cls):
        _REG[name] = cls
        return cls
    return deco


def names():
    return sorted(_REG)


M64 = (1 << 64) - 1


class PCG32:
    """PCG32 (XSH-RR, O'Neill) implementado a mano para poder reproducirlo bit a bit en C++.
    random() = next_u32 / 2^32 (double); uniform(a,b) = a + (b-a)*random();
    choice(lista) = lista[floor(random()*len)]."""

    def __init__(self, seed, stream=0):
        self.state = 0
        self.inc = ((stream << 1) | 1) & M64
        self.next_u32()
        self.state = (self.state + seed) & M64
        self.next_u32()

    def next_u32(self):
        old = self.state
        self.state = (old * 6364136223846793005 + self.inc) & M64
        xs = (((old >> 18) ^ old) >> 27) & 0xFFFFFFFF
        rot = old >> 59
        return ((xs >> rot) | (xs << ((-rot) & 31))) & 0xFFFFFFFF

    def random(self):
        return self.next_u32() / 4294967296.0

    def uniform(self, a, b):
        return a + (b - a) * self.random()

    def choice(self, seq):
        return seq[int(self.random() * len(seq))]


def fnv1a64(text):
    h = 0xCBF29CE484222325
    for b in text.encode("utf-8"):
        h = ((h ^ b) * 0x100000001B3) & M64
    return h


def sample(name, seed):
    """PCG32 con seed = semilla (uint64), stream = FNV-1a64(nombre) y 8 salidas descartadas."""
    rng = PCG32(int(seed) & M64, fnv1a64(name))
    for _ in range(8):      # calentamiento: descarta 8 salidas (semillas cercanas dan primeras salidas parecidas)
        rng.next_u32()
    return _REG[name].sample(rng)


def build(name, params=None):
    cls = _REG[name]
    p = dict(cls.defaults)
    p.update(params or {})
    return cls.build(p)


def _cap(name, bone, pos, size, mat):
    return {"name": name, "bone": bone, "shape": "ellipsoid", "pos": pos, "size": size, "material": mat}


def _legs(side, x, b, L1, L2, ah, mat_pants, mat_shoe):
    s = side
    bones = {
        f"thigh_{s}": {"parent": "pelvis", "pos": [x, 0, 0]},
        f"shin_{s}": {"parent": f"thigh_{s}", "pos": [0, -L1, 0]},
        f"foot_{s}": {"parent": f"shin_{s}", "pos": [0, -L2, 0]},
    }
    parts = [
        {"name": f"thigh_{s}", "bone": f"thigh_{s}", "shape": "capsule", "from": [0, 0.02, 0],
         "to": [0, -L1, 0], "radius": 0.058 * b, "material": mat_pants},
        {"name": f"shin_{s}", "bone": f"shin_{s}", "shape": "capsule", "from": [0, 0, 0],
         "to": [0, -L2 + 0.01, 0], "radius": 0.048 * b, "material": mat_pants},
        {"name": f"foot_{s}", "bone": f"foot_{s}", "shape": "box", "pos": [0, -0.012, 0.035],
         "size": [0.05 * b, 0.032, 0.075], "round": 0.02, "material": mat_shoe},
    ]
    return bones, parts


@register("humanoid")
class Humanoid:
    defaults = dict(height=1.0, head=1.15, build=1.0, legs=1.0, skin="skin_1", hair="hair_brown",
                    hair_style="short", shirt="cloth_blue", pants="pants_brown", shoes="leather",
                    hat="none", hat_color="cloth_ochre", backpack=False, beard=False)

    @staticmethod
    def sample(rng):
        c = rng.choice
        hat = c(["none", "none", "cap", "straw", "hood"])
        return dict(
            height=round(rng.uniform(0.9, 1.1), 3), head=round(rng.uniform(1.0, 1.25), 3),
            build=round(rng.uniform(0.85, 1.3), 3), legs=round(rng.uniform(0.85, 1.15), 3),
            skin=c(FAMILIES["skin"]), hair=c(FAMILIES["hair"]),
            hair_style=c(["short", "short", "long", "bald", "tuft"]),
            shirt=c(FAMILIES["cloth"]), pants=c(FAMILIES["pants"]), shoes=c(["leather", "pants_grey"]),
            hat=hat, hat_color=c(FAMILIES["cloth"]), backpack=rng.random() < 0.3,
            beard=rng.random() < 0.2)

    @staticmethod
    def build(p):
        h, hd, b, lg = p["height"], p["head"], p["build"], p["legs"]
        L1, L2, ah = 0.14 * lg * h, 0.12 * lg * h, 0.04
        hipy = ah + L1 + L2
        hx = 0.075 * b
        bones = {"root": {"parent": None}, "pelvis": {"parent": "root", "pos": [0, hipy, 0]},
                 "spine": {"parent": "pelvis", "pos": [0, 0.02, 0]},
                 "head": {"parent": "spine", "pos": [0, 0.30 * h, 0]}}
        parts = []
        for s, sg in (("l", 1), ("r", -1)):
            bb, pp = _legs(s, sg * hx, b, L1, L2, ah, "pants", "shoes")
            bones.update(bb)
            parts += pp
            sh = sg * (0.14 * b + 0.045)
            bones[f"arm_{s}"] = {"parent": "spine", "pos": [sh, 0.25 * h, 0]}
            bones[f"forearm_{s}"] = {"parent": f"arm_{s}", "pos": [0, -0.13 * h, 0]}
            parts += [
                {"name": f"arm_{s}", "bone": f"arm_{s}", "shape": "capsule", "from": [0, 0.01, 0],
                 "to": [0, -0.13 * h, 0], "radius": 0.046 * b, "material": "shirt"},
                {"name": f"forearm_{s}", "bone": f"forearm_{s}", "shape": "capsule", "from": [0, 0, 0],
                 "to": [0, -0.10 * h, 0], "radius": 0.042 * b, "material": "skin"},
                _cap(f"hand_{s}", f"forearm_{s}", [0, -0.125 * h, 0], [0.043, 0.043, 0.043], "skin"),
            ]
        parts += [
            _cap("pelvis", "pelvis", [0, 0.0, 0], [0.135 * b, 0.065, 0.095 * b], "pants"),
            _cap("torso", "spine", [0, 0.13 * h, 0], [0.145 * b, 0.155 * h, 0.105 * b], "shirt"),
            _cap("head", "head", [0, 0.13 * hd, 0], [0.15 * hd, 0.15 * hd, 0.14 * hd], "skin"),
            _cap("eye_l", "head", [0.055 * hd, 0.115 * hd, 0.128 * hd], [0.024, 0.03, 0.02], "eye"),
            _cap("eye_r", "head", [-0.055 * hd, 0.115 * hd, 0.128 * hd], [0.024, 0.03, 0.02], "eye"),
        ]
        mats = {"skin": p["skin"], "shirt": p["shirt"], "pants": p["pants"], "shoes": p["shoes"],
                "eye": {"ramp": "eye", "keep": True}}
        hs = p["hair_style"]
        if hs != "bald":
            mats["hair"] = p["hair"]
            hp = [0, 0.165 * hd, -0.03 * hd]
            parts.append(_cap("hair", "head", hp, [0.158 * hd, 0.135 * hd, 0.15 * hd], "hair"))
            if hs == "long":
                parts.append(_cap("hair_back", "head", [0, 0.07 * hd, -0.07 * hd],
                                  [0.155 * hd, 0.17 * hd, 0.10 * hd], "hair"))
            if hs == "tuft":
                parts.append(_cap("tuft", "head", [0, 0.29 * hd, 0.02], [0.05, 0.05, 0.05], "hair"))
        hat = p["hat"]
        if hat != "none":
            mats["hat"] = p["hat_color"]
            if hat == "cap":
                parts.append(_cap("cap", "head", [0, 0.2 * hd, -0.005], [0.16 * hd, 0.115 * hd, 0.155 * hd], "hat"))
                parts.append({"name": "visor", "bone": "head", "shape": "box", "pos": [0, 0.185 * hd, 0.15 * hd],
                              "size": [0.08, 0.012, 0.06], "round": 0.008, "material": "hat"})
            elif hat == "straw":
                parts.append({"name": "brim", "bone": "head", "shape": "cylinder", "pos": [0, 0.235 * hd, 0],
                              "radius": 0.24 * hd, "half": 0.012, "material": "hat"})
                parts.append({"name": "crown", "bone": "head", "shape": "cylinder", "pos": [0, 0.285 * hd, 0],
                              "radius": 0.12 * hd, "half": 0.045, "material": "hat"})
            elif hat == "hood":
                parts.append(_cap("hood", "head", [0, 0.15 * hd, -0.03], [0.175 * hd, 0.17 * hd, 0.17 * hd], "hat"))
                parts[-1]["size"] = [0.17 * hd, 0.165 * hd, 0.155 * hd]
        if p["beard"]:
            mats.setdefault("hair", p["hair"])
            parts.append(_cap("beard", "head", [0, 0.045 * hd, 0.075 * hd], [0.1 * hd, 0.075 * hd, 0.075 * hd], "hair"))
        if p["backpack"]:
            mats["pack"] = "leather"
            parts.append({"name": "pack", "bone": "spine", "shape": "box", "pos": [0, 0.12 * h, -0.125 * b],
                          "size": [0.09 * b, 0.1, 0.045], "round": 0.02, "material": "pack"})
        return {
            "name": "humanoid", "fit": 1.0 * max(h, 1.0) + 0.06, "bones": bones, "parts": parts, "materials": mats,
            "shadow": {"rx": 0.17, "rz": 0.14},
            "animator": {"type": "biped", "pelvis": "pelvis", "chest": "spine", "head": "head",
                         "legs": [{"upper": "thigh_l", "lower": "shin_l", "foot": "foot_l", "side": "l"},
                                  {"upper": "thigh_r", "lower": "shin_r", "foot": "foot_r", "side": "r"}],
                         "arms": [{"upper": "arm_l", "lower": "forearm_l", "side": "l"},
                                  {"upper": "arm_r", "lower": "forearm_r", "side": "r"}],
                         "build": b},
        }


# ---------------------------------------------------------------- cuadrúpedos
def _quad(p, d):
    """Constructor genérico de cuadrúpedo. d = dict de proporciones."""
    s = p["size"]
    L1, L2, ah = d["L1"] * s, d["L2"] * s, d["ah"] * s
    hipy = ah + L1 + L2
    bx, by, bz = d["body"][0] * s * p["fat"], d["body"][1] * s * p["fat"], d["body"][2] * s
    wx, zf = d["wx"] * s * p["fat"], d["zf"] * s
    hs = d["head"] * s
    bones = {"root": {"parent": None}, "body": {"parent": "root", "pos": [0, hipy, 0]},
             "neck": {"parent": "body", "pos": [0, d["neck_y"] * s, d["neck_z"] * s]},
             "head": {"parent": "neck", "pos": [0, 0.0, 0.03 * s]},
             "tail": {"parent": "body", "pos": [0, d["tail_y"] * s, -bz * 0.95]}}
    parts = [_cap("body", "body", [0, by * 0.6, 0], [bx, by, bz], "coat")]
    legs = []
    for n, x, z, front in (("lf", 1, zf, True), ("rf", -1, zf, True), ("lh", 1, -zf, False), ("rh", -1, -zf, False)):
        up, lo, ft = f"{n}_up", f"{n}_lo", f"{n}_ft"
        bones[up] = {"parent": "body", "pos": [x * wx, 0, z]}
        bones[lo] = {"parent": up, "pos": [0, -L1, 0]}
        bones[ft] = {"parent": lo, "pos": [0, -L2, 0]}
        parts += [
            {"name": up, "bone": up, "shape": "capsule", "from": [0, 0.03 * s, 0], "to": [0, -L1, 0],
             "radius": d["r1"] * s * p["fat"], "material": "coat"},
            {"name": lo, "bone": lo, "shape": "capsule", "from": [0, 0, 0], "to": [0, -L2 + 0.005, 0],
             "radius": d["r2"] * s * p["fat"], "material": "coat"},
            {"name": ft, "bone": ft, "shape": "box", "pos": [0, -0.008 * s, 0.012 * s],
             "size": [d["r2"] * s * 1.05, 0.03 * s, 0.04 * s], "round": 0.012 * s, "material": d["foot_mat"]},
        ]
        legs.append({"name": n, "upper": up, "lower": lo, "foot": ft, "front": front})
    parts.append(_cap("head", "head", [0, 0, 0.04 * s], [hs, hs * 0.95, hs * 1.05], "coat"))
    sn = d["snout"]
    parts.append({"name": "snout", "bone": "head", "shape": "cylinder", "from": [0, -0.012 * s, 0.07 * s],
                  "to": [0, -0.012 * s, (0.07 + sn[0]) * s], "radius": sn[1] * s, "material": sn[2]})
    ex, ey, ez = hs * 0.52, hs * 0.2, hs * 0.86
    mats = {"coat": p["coat"], "eye": {"ramp": "eye", "keep": True}, "hoof": "pig_dark", "snoutm": "snout"}
    if sn[2] == "coat":
        pass
    parts += [_cap("eye_l", "head", [ex, ey, ez * 0.9 + 0.04 * s], [0.017 * s, 0.022 * s, 0.015 * s], "eye"),
              _cap("eye_r", "head", [-ex, ey, ez * 0.9 + 0.04 * s], [0.017 * s, 0.022 * s, 0.015 * s], "eye")]
    if d.get("nose"):
        parts.append(_cap("nose", "head", [0, 0.0, (0.07 + sn[0]) * s + 0.015 * s], [0.02 * s, 0.015 * s, 0.012 * s], "eye"))
    if d.get("nostrils"):
        for sg in (1, -1):
            parts.append(_cap(f"nostril{sg}", "head", [sg * 0.02 * s, -0.012 * s, (0.07 + sn[0]) * s + 0.008 * s],
                              [0.011 * s, 0.014 * s, 0.01 * s], "eye"))
    ear = p["ears"]
    for sg in (1, -1):
        if ear == "pointed":
            parts.append({"name": f"ear{sg}", "bone": "head", "shape": "cone", "from": [sg * 0.06 * s, 0.07 * s, 0.0],
                          "to": [sg * 0.075 * s, 0.17 * s, -0.01 * s], "radius": 0.038 * s, "material": "coat"})
        elif ear == "floppy":
            parts.append({"name": f"ear{sg}", "bone": "head", "shape": "ellipsoid", "pos": [sg * hs * 0.9, hs * 0.35, 0.0],
                          "rot": [0, 0, sg * 18], "size": [0.026 * s, 0.065 * s, 0.045 * s], "material": "ear"})
            mats["ear"] = p.get("ear_color", p["coat"])
        else:  # cerca/pequeña (cerdo)
            parts.append({"name": f"ear{sg}", "bone": "head", "shape": "ellipsoid", "pos": [sg * hs * 0.68, hs * 0.78, 0.0],
                          "rot": [25, 0, sg * -25], "size": [0.05 * s, 0.014 * s, 0.05 * s], "material": "coat"})
    tl = d["tail"]
    parts.append({"name": "tail", "bone": "tail", "shape": "capsule", "from": [0, 0, 0], "to": [0, tl[0] * s, -tl[1] * s],
                  "radius": tl[2] * s, "material": "coat"})
    mats["hoof"] = "pig_dark" if d["foot_mat"] == "hoof" else "coat"
    if d["foot_mat"] == "coat":
        mats.pop("hoof")
    return {"name": d["name"], "fit": d["fit"] * s, "bones": bones, "parts": parts, "materials": mats,
            "shadow": {"rx": bx * 1.05, "rz": bz * 1.15},
            "animator": {"type": "quadruped", "body": "body", "head": "head", "neck": "neck", "tail": "tail",
                         "legs": legs, "build": p["fat"]}}


@register("pig")
class Pig:
    defaults = dict(size=1.0, fat=1.0, coat="pig_pink", ears="small")
    D = dict(name="pig", L1=0.085, L2=0.075, ah=0.03, body=(0.14, 0.12, 0.26), wx=0.08, zf=0.15, head=0.11,
             neck_y=0.05, neck_z=0.24, tail_y=0.09, r1=0.048, r2=0.036, foot_mat="hoof", snout=(0.06, 0.058, "snoutm"),
             nostrils=True, tail=(0.05, 0.05, 0.016), fit=0.95)

    @staticmethod
    def sample(rng):
        return dict(size=round(rng.uniform(0.85, 1.1), 3), fat=round(rng.uniform(0.85, 1.3), 3),
                    coat=rng.choice(FAMILIES["pig"]), ears=rng.choice(["small", "small", "floppy"]))

    @staticmethod
    def build(p):
        return _quad(p, Pig.D)


@register("dog")
class Dog:
    defaults = dict(size=1.0, fat=1.0, coat="fur_brown", ears="floppy", ear_color="fur_black")
    D = dict(name="dog", L1=0.12, L2=0.11, ah=0.035, body=(0.085, 0.095, 0.2), wx=0.06, zf=0.15, head=0.085,
             neck_y=0.09, neck_z=0.18, tail_y=0.08, r1=0.038, r2=0.028, foot_mat="coat", snout=(0.06, 0.04, "coat"),
             nose=True, tail=(0.1, 0.07, 0.022), fit=0.95)

    @staticmethod
    def sample(rng):
        return dict(size=round(rng.uniform(0.8, 1.15), 3), fat=round(rng.uniform(0.85, 1.25), 3),
                    coat=rng.choice(FAMILIES["fur"]), ears=rng.choice(["floppy", "pointed"]),
                    ear_color=rng.choice(["fur_black", "fur_brown", "fur_grey"]))

    @staticmethod
    def build(p):
        return _quad(p, Dog.D)


@register("cat")
class Cat:
    defaults = dict(size=1.0, fat=1.0, coat="fur_orange", ears="pointed")
    D = dict(name="cat", L1=0.1, L2=0.09, ah=0.03, body=(0.07, 0.08, 0.17), wx=0.05, zf=0.12, head=0.075,
             neck_y=0.07, neck_z=0.15, tail_y=0.07, r1=0.03, r2=0.023, foot_mat="coat", snout=(0.035, 0.03, "coat"),
             nose=True, tail=(0.15, 0.1, 0.02), fit=0.8)

    @staticmethod
    def sample(rng):
        return dict(size=round(rng.uniform(0.85, 1.1), 3), fat=round(rng.uniform(0.85, 1.2), 3),
                    coat=rng.choice(FAMILIES["fur"]), ears="pointed")

    @staticmethod
    def build(p):
        return _quad(p, Cat.D)


# ---------------------------------------------------------------- árbol
@register("tree")
class Tree:
    defaults = dict(height=1.0, trunk="bark", leaves="leaf_green", leaves2="leaf_dark", blobs=4, width=1.0, wind=1.0)

    @staticmethod
    def sample(rng):
        lf = rng.choice(FAMILIES["leaf"])
        return dict(height=round(rng.uniform(0.8, 1.2), 3), trunk=rng.choice(["bark", "wood"]), leaves=lf,
                    leaves2=rng.choice([x for x in FAMILIES["leaf"] if x != lf]), blobs=rng.choice([3, 4, 5]),
                    width=round(rng.uniform(0.85, 1.2), 3), wind=round(rng.uniform(0.8, 1.3), 3))

    @staticmethod
    def build(p):
        h, w, wd = p["height"], p["width"], p["wind"]
        bones = {"root": {"parent": None},
                 "trunk": {"parent": "root", "pos": [0, 0, 0], "sway": {"amp": 0.8 * wd, "lag": 0.0}},
                 "trunk2": {"parent": "trunk", "pos": [0, 0.45 * h, 0], "sway": {"amp": 1.8 * wd, "lag": 0.05}},
                 "top": {"parent": "trunk2", "pos": [0, 0.4 * h, 0], "sway": {"amp": 3.0 * wd, "lag": 0.11}},
                 "br_l": {"parent": "trunk2", "pos": [0.05, 0.12 * h, 0], "sway": {"amp": 3.5 * wd, "lag": 0.15}},
                 "br_r": {"parent": "trunk2", "pos": [-0.05, 0.2 * h, 0], "sway": {"amp": 3.5 * wd, "lag": 0.19}}}
        parts = [
            {"name": "trunk", "bone": "trunk", "shape": "frustum", "from": [0, 0, 0], "to": [0, 0.47 * h, 0],
             "radius": 0.1, "radius2": 0.075, "material": "trunk"},
            {"name": "trunk2", "bone": "trunk2", "shape": "frustum", "from": [0, 0, 0], "to": [0, 0.42 * h, 0],
             "radius": 0.075, "radius2": 0.05, "material": "trunk"},
            {"name": "flare", "bone": "trunk", "shape": "cone", "from": [0, 0, 0], "to": [0, 0.12, 0],
             "radius": 0.15, "material": "trunk"},
            {"name": "br_l", "bone": "br_l", "shape": "capsule", "from": [0, 0, 0], "to": [0.16, 0.16, 0.0],
             "radius": 0.03, "material": "trunk"},
            {"name": "br_r", "bone": "br_r", "shape": "capsule", "from": [0, 0, 0], "to": [-0.15, 0.14, 0.02],
             "radius": 0.03, "material": "trunk"},
            _cap("canopy", "top", [0, 0.2 * h, 0], [0.36 * w, 0.3 * h, 0.34 * w], "leaf"),
            _cap("canopy_l", "br_l", [0.2 * w, 0.2, 0.02], [0.24 * w, 0.2, 0.22 * w], "leaf2"),
            _cap("canopy_r", "br_r", [-0.2 * w, 0.18, 0.03], [0.23 * w, 0.19, 0.21 * w], "leaf2"),
        ]
        if p["blobs"] >= 4:
            parts.append(_cap("canopy_t", "top", [0.04, 0.42 * h, 0.0], [0.24 * w, 0.18 * h, 0.22 * w], "leaf"))
        if p["blobs"] >= 5:
            parts.append(_cap("canopy_f", "top", [0, 0.12 * h, 0.2 * w], [0.2 * w, 0.17 * h, 0.14 * w], "leaf2"))
        return {"name": "tree", "fit": 1.55 * h + 0.2, "bones": bones, "parts": parts,
                "materials": {"trunk": p["trunk"], "leaf": p["leaves"], "leaf2": p["leaves2"]},
                "shadow": {"rx": 0.34 * w, "rz": 0.3 * w},
                "animator": {"type": "sway", "fps": 6}}


# ---------------------------------------------------------------- silla (prop estático)
@register("chair")
class Chair:
    defaults = dict(wood="wood", cushion="cushion", width=1.0, back=1.0)

    @staticmethod
    def sample(rng):
        return dict(wood=rng.choice(["wood", "wood_light", "bark"]), cushion=rng.choice(FAMILIES["cloth"]),
                    width=round(rng.uniform(0.85, 1.2), 3), back=round(rng.uniform(0.8, 1.3), 3))

    @staticmethod
    def build(p):
        w, bk = 0.15 * p["width"], p["back"]
        parts = [{"name": "seat", "bone": "root", "shape": "box", "pos": [0, 0.21, 0], "size": [w, 0.022, 0.15],
                  "round": 0.008, "material": "wood"},
                 {"name": "cushion", "bone": "root", "shape": "box", "pos": [0, 0.25, 0.005], "size": [w - 0.02, 0.022, 0.13],
                  "round": 0.015, "material": "cushion"},
                 {"name": "back", "bone": "root", "shape": "box", "pos": [0, 0.21 + 0.02 + 0.17 * bk, -0.14],
                  "size": [w, 0.17 * bk, 0.018], "round": 0.006, "material": "wood"}]
        for i, (x, z) in enumerate(((w - 0.02, 0.12), (-w + 0.02, 0.12), (w - 0.02, -0.12), (-w + 0.02, -0.12))):
            parts.append({"name": f"leg{i}", "bone": "root", "shape": "box", "pos": [x, 0.095, z],
                          "size": [0.018, 0.095, 0.018], "material": "wood"})
        return {"name": "chair", "fit": 0.62, "bones": {"root": {"parent": None}}, "parts": parts,
                "materials": {"wood": p["wood"], "cushion": p["cushion"]}, "shadow": {"rx": 0.17 * p["width"], "rz": 0.17},
                "animator": {"type": "static"}}
