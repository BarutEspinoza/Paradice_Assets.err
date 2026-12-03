# © 2026 Byleem Codex.
"""Arquetipos: distribuciones estadísticas de parámetros + constructores de assets (dict serializable).

Cada arquetipo expone  sample(rng) -> params  y  build(params) -> asset (dict/JSON).
La semilla controla todo: misma semilla -> mismo asset."""
import math

from .palette import FAMILIES
from . import schema as _schema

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
    """Asset (dict) de un arquetipo. Los parámetros se completan con los valores por defecto del esquema y se acotan
    a sus rangos (clamp); las claves desconocidas se ignoran."""
    return _REG[name].build(_schema.normalize(name, params))


def defaults(name):
    return _schema.defaults(name)




# ---------------------------------------------------------------- helpers de construcción (se replican 1:1 en C++)
def _ell(name, bone, pos, size, mat, rot=None):
    d = {"name": name, "bone": bone, "shape": "ellipsoid", "pos": pos, "size": size}
    if rot is not None:
        d["rot"] = rot
    d["material"] = mat
    return d


def _box(name, bone, pos, size, rnd, mat):
    d = {"name": name, "bone": bone, "shape": "box", "pos": pos, "size": size}
    if rnd > 0:
        d["round"] = rnd
    d["material"] = mat
    return d


def _caps(name, bone, a, b, r, mat):
    return {"name": name, "bone": bone, "shape": "capsule", "from": a, "to": b, "radius": r, "material": mat}


def _cyl(name, bone, a, b, r, mat, shape="cylinder", r2=None, scale=None):
    d = {"name": name, "bone": bone, "shape": shape, "from": a, "to": b, "radius": r}
    if r2 is not None:
        d["radius2"] = r2
    if scale is not None:
        d["scale"] = scale
    d["material"] = mat
    return d


def _disc(name, bone, pos, r, half, mat):
    """Cilindro de eje Z (moneda, escudo): `pos` centro, grosor 2*half."""
    return _cyl(name, bone, [pos[0], pos[1], pos[2] - half], [pos[0], pos[1], pos[2] + half], r, mat)


def _bone(parent, pos=None, rot=None):
    d = {"parent": parent}
    if pos is not None:
        d["pos"] = pos
    if rot is not None:
        d["rot"] = rot
    return d


def _legs(side, x, lw, L1, L2, ft, mat_pants, mat_shoe):
    s = side
    bones = {
        f"thigh_{s}": _bone("pelvis", [x, 0, 0]),
        f"shin_{s}": _bone(f"thigh_{s}", [0, -L1, 0]),
        f"foot_{s}": _bone(f"shin_{s}", [0, -L2, 0]),
    }
    parts = [
        _caps(f"thigh_{s}", f"thigh_{s}", [0, 0.02, 0], [0, -L1, 0], 0.052 * lw, mat_pants),
        _caps(f"shin_{s}", f"shin_{s}", [0, 0, 0], [0, -L2 + 0.01, 0], 0.044 * lw, mat_pants),
        _box(f"foot_{s}", f"foot_{s}", [0, -0.012, 0.032 * ft], [0.044 * lw, 0.03, 0.07 * ft], 0.02, mat_shoe),
    ]
    return bones, parts


def _sg(v):
    return 1 if v >= 0 else -1


# ---------------------------------------------------------------- humanoide
@register("humanoid")
class Humanoid:
    @staticmethod
    def sample(rng):
        c = rng.choice
        hat = c(["none", "none", "cap", "straw", "hood"])
        p = dict(
            height=round(rng.uniform(0.92, 1.1), 3), head=round(rng.uniform(0.9, 1.15), 3),
            build=round(rng.uniform(0.85, 1.3), 3), legs=round(rng.uniform(0.88, 1.15), 3),
            skin=c(FAMILIES["skin"]), hair=c(FAMILIES["hair"]),
            hair_style=c(["short", "short", "long", "bald", "tuft"]),
            shirt=c(FAMILIES["cloth"]), pants=c(FAMILIES["pants"]), shoes=c(["leather", "pants_grey"]),
            hat=hat, hat_color=c(FAMILIES["cloth"]), backpack=rng.random() < 0.3,
            beard=rng.random() < 0.2)
        p["muscle"] = round(rng.uniform(0.0, 0.6), 3)
        p["belly"] = round(rng.uniform(0.0, 0.5), 3) if rng.random() < 0.4 else 0.0
        p["shoulders"] = round(rng.uniform(0.9, 1.2), 3)
        p["torso_len"] = round(rng.uniform(0.9, 1.15), 3)
        p["arm_len"] = round(rng.uniform(0.9, 1.15), 3)
        p["hand"] = round(rng.uniform(0.85, 1.25), 3)
        p["foot"] = round(rng.uniform(0.85, 1.25), 3)
        p["neck"] = round(rng.uniform(0.0, 0.6), 3)
        return p

    @staticmethod
    def build(p):
        H, hd, b, lg = p["height"], p["head"], p["build"], p["legs"]
        mu, bel, sw, tl = p["muscle"], p["belly"], p["shoulders"], p["torso_len"]
        al, hn, ft, nk = p["arm_len"], p["hand"], p["foot"], p["neck"]
        bw = math.sqrt(b)
        mw = 1.0 + 0.35 * mu
        lw = bw * mw
        L1, L2, ah = 0.13 * lg * H, 0.12 * lg * H, 0.035
        hipy = ah + L1 + L2
        hx = 0.07 * bw
        TL = tl * H
        hdx = 1.02 * hd * (0.85 + 0.15 * H)
        neck_h = 0.05 * nk * H
        head_y = 0.235 * TL + neck_h
        tx = 0.135 * bw * (1.0 + 0.1 * mu) * (0.55 + 0.45 * sw)
        UA, FA = 0.10 * al * H, 0.085 * al * H
        bones = {"root": {"parent": None}, "pelvis": _bone("root", [0, hipy, 0]),
                 "spine": _bone("pelvis", [0, 0.02, 0]),
                 "head": _bone("spine", [0, head_y, 0])}
        parts = []
        for s, sg in (("l", 1), ("r", -1)):
            bb, pp = _legs(s, sg * hx, lw, L1, L2, ft, "pants", "shoes")
            bones.update(bb)
            parts += pp
            shx = sg * (0.135 * bw * sw * (1.0 + 0.1 * mu) + 0.035 * mw)
            bones[f"arm_{s}"] = _bone("spine", [shx, 0.205 * TL, 0])
            bones[f"forearm_{s}"] = _bone(f"arm_{s}", [0, -UA, 0])
            parts += [
                _caps(f"arm_{s}", f"arm_{s}", [0, 0.01, 0], [0, -UA, 0], 0.04 * lw, "shirt"),
                _caps(f"forearm_{s}", f"forearm_{s}", [0, 0, 0], [0, -FA + 0.005, 0], 0.036 * lw, "skin"),
                _ell(f"hand_{s}", f"forearm_{s}", [0, -FA, 0], [0.04 * hn, 0.04 * hn, 0.04 * hn], "skin"),
            ]
        parts += [
            _ell("pelvis", "pelvis", [0, 0.0, 0], [0.12 * bw, 0.06, 0.09 * bw], "pants"),
            _ell("torso", "spine", [0, 0.115 * TL, 0], [tx, 0.135 * TL, 0.1 * bw], "shirt"),
        ]
        if bel > 0.02:
            parts.append(_ell("belly", "spine", [0, 0.07 * TL, 0.05 + 0.03 * bel],
                              [(0.1 + 0.03 * bel) * bw, 0.08 + 0.04 * bel, 0.06 + 0.07 * bel], "shirt"))
        if nk > 0.05:
            parts.append(_cyl("neck", "spine", [0, 0.2 * TL, 0], [0, head_y + 0.02, 0], 0.045 * bw, "skin"))
        parts += [
            _ell("head", "head", [0, 0.13 * hdx, 0], [0.15 * hdx, 0.15 * hdx, 0.14 * hdx], "skin"),
            _ell("eye_l", "head", [0.055 * hdx, 0.115 * hdx, 0.128 * hdx], [0.02 * hdx, 0.026 * hdx, 0.017 * hdx], "eye"),
            _ell("eye_r", "head", [-0.055 * hdx, 0.115 * hdx, 0.128 * hdx], [0.02 * hdx, 0.026 * hdx, 0.017 * hdx], "eye"),
        ]
        mats = {"skin": p["skin"], "shirt": p["shirt"], "pants": p["pants"], "shoes": p["shoes"],
                "eye": {"ramp": "eye", "keep": True}}
        hs = p["hair_style"]
        if hs != "bald":
            mats["hair"] = p["hair"]
            parts.append(_ell("hair", "head", [0, 0.165 * hdx, -0.03 * hdx], [0.158 * hdx, 0.135 * hdx, 0.15 * hdx], "hair"))
            if hs == "long":
                parts.append(_ell("hair_back", "head", [0, 0.07 * hdx, -0.07 * hdx],
                                  [0.155 * hdx, 0.17 * hdx, 0.10 * hdx], "hair"))
            if hs == "tuft":
                parts.append(_ell("tuft", "head", [0, 0.29 * hdx, 0.02], [0.05, 0.05, 0.05], "hair"))
        hat = p["hat"]
        if hat != "none":
            mats["hat"] = p["hat_color"]
            if hat == "cap":
                parts.append(_ell("cap", "head", [0, 0.2 * hdx, -0.005], [0.16 * hdx, 0.115 * hdx, 0.155 * hdx], "hat"))
                parts.append(_box("visor", "head", [0, 0.185 * hdx, 0.15 * hdx], [0.08, 0.012, 0.06], 0.008, "hat"))
            elif hat == "straw":
                parts.append({"name": "brim", "bone": "head", "shape": "cylinder", "pos": [0, 0.235 * hdx, 0],
                              "radius": 0.24 * hdx, "half": 0.012, "material": "hat"})
                parts.append({"name": "crown", "bone": "head", "shape": "cylinder", "pos": [0, 0.285 * hdx, 0],
                              "radius": 0.12 * hdx, "half": 0.045, "material": "hat"})
            elif hat == "hood":
                parts.append(_ell("hood", "head", [0, 0.15 * hdx, -0.03], [0.17 * hdx, 0.165 * hdx, 0.155 * hdx], "hat"))
        if p["beard"]:
            mats.setdefault("hair", p["hair"])
            parts.append(_ell("beard", "head", [0, 0.045 * hdx, 0.075 * hdx], [0.1 * hdx, 0.075 * hdx, 0.075 * hdx], "hair"))
        if p["backpack"]:
            mats["pack"] = "leather"
            parts.append(_box("pack", "spine", [0, 0.12 * TL, -0.12 * bw], [0.09 * bw, 0.1, 0.045], 0.02, "pack"))
        top = hipy + 0.02 + head_y + 0.28 * hdx
        return {
            "name": "humanoid", "fit": top + 0.07, "bones": bones, "parts": parts, "materials": mats,
            "shadow": {"rx": 0.15 * bw + 0.02, "rz": 0.13},
            "animator": {"type": "biped", "pelvis": "pelvis", "chest": "spine", "head": "head",
                         "legs": [{"upper": "thigh_l", "lower": "shin_l", "foot": "foot_l", "side": "l"},
                                  {"upper": "thigh_r", "lower": "shin_r", "foot": "foot_r", "side": "r"}],
                         "arms": [{"upper": "arm_l", "lower": "forearm_l", "side": "l"},
                                  {"upper": "arm_r", "lower": "forearm_r", "side": "r"}],
                         "build": b * (1.0 + 0.25 * bel + 0.1 * mu), "arm_len": al * H, "foot": ft},
        }


# ---------------------------------------------------------------- cuadrúpedos
QUAD = {
    "pig": dict(name="pig", L1=0.05, L2=0.04, ah=0.02, body=(0.14, 0.14, 0.21), wx=0.07, zf=0.12, head=0.135,
                neck_y=0.07, neck_z=0.2, tail_y=0.11, r1=0.046, r2=0.04, foot_mat="hoof",
                snout=(0.14, 0.07, 0.07, 0.07), nostrils=True, nose=False, ear=(0.07, 0.05),
                tail=(0.03, -0.035, 0.04, 0.015, 0.014), fit=0.78),
    "dog": dict(name="dog", L1=0.115, L2=0.105, ah=0.03, body=(0.075, 0.085, 0.2), wx=0.055, zf=0.15, head=0.08,
                neck_y=0.09, neck_z=0.18, tail_y=0.09, r1=0.036, r2=0.026, foot_mat="coat",
                snout=(0.06, 0.1, 0.036, 0.03), nostrils=False, nose=True, ear=(0.1, 0.04),
                tail=(0.07, -0.08, 0.085, -0.03, 0.022), fit=0.95),
    "cat": dict(name="cat", L1=0.095, L2=0.085, ah=0.03, body=(0.062, 0.072, 0.17), wx=0.045, zf=0.12, head=0.075,
                neck_y=0.075, neck_z=0.15, tail_y=0.07, r1=0.028, r2=0.021, foot_mat="coat",
                snout=(0.05, 0.03, 0.03, 0.028), nostrils=False, nose=True, ear=(0.105, 0.045),
                tail=(0.06, -0.1, 0.15, -0.03, 0.02), fit=0.8),
}


def _quad(p, d):
    """Constructor genérico de cuadrúpedo. d = proporciones de la especie, p = parámetros normalizados."""
    s, fat, bl, ll = p["size"], p["fat"], p["body_len"], p["leg_len"]
    hdp, sn, es, tl = p["head"], p["snout_len"], p["ear_size"], p["tail_len"]
    fw = math.sqrt(fat)
    L1, L2, ah = d["L1"] * s * ll, d["L2"] * s * ll, d["ah"] * s
    hipy = ah + L1 + L2
    bx, by, bz = d["body"][0] * s * fw, d["body"][1] * s * fw, d["body"][2] * s * bl
    wx, zf = d["wx"] * s * fw, d["zf"] * s * bl
    hs = d["head"] * s * hdp
    t = d["tail"]
    bones = {"root": {"parent": None}, "body": _bone("root", [0, hipy, 0]),
             "neck": _bone("body", [0, d["neck_y"] * s, d["neck_z"] * s]),
             "head": _bone("neck", [0, 0.0, 0.03 * s]),
             "tail": _bone("body", [0, d["tail_y"] * s, -bz * 0.95]),
             "tail2": _bone("tail", [0, t[0] * s * tl, t[1] * s * tl])}
    parts = [_ell("body", "body", [0, by * 0.6, 0], [bx, by, bz], "coat")]
    legs = []
    for n, x, z, front in (("lf", 1, zf, True), ("rf", -1, zf, True), ("lh", 1, -zf, False), ("rh", -1, -zf, False)):
        up, lo, ft = f"{n}_up", f"{n}_lo", f"{n}_ft"
        bones[up] = _bone("body", [x * wx, 0, z])
        bones[lo] = _bone(up, [0, -L1, 0])
        bones[ft] = _bone(lo, [0, -L2, 0])
        parts += [
            _caps(up, up, [0, 0.03 * s, 0], [0, -L1, 0], d["r1"] * s * fw, "coat"),
            _caps(lo, lo, [0, 0, 0], [0, -L2 + 0.005, 0], d["r2"] * s * fw, "coat"),
            _box(ft, ft, [0, -0.008 * s, 0.012 * s], [d["r2"] * s * 1.05, 0.03 * s, 0.04 * s], 0.012 * s, d["foot_mat"]),
        ]
        legs.append({"name": n, "upper": up, "lower": lo, "foot": ft, "front": front})
    parts.append(_ell("head", "head", [0, 0, 0.04 * s], [hs, hs * 0.95, hs * 1.05], "coat"))
    sa, sl = d["snout"][0] * s, d["snout"][1] * s * sn
    parts.append(_cyl("snout", "head", [0, -0.012 * s, sa], [0, -0.012 * s, sa + sl], d["snout"][2] * s,
                      "snoutm" if d["name"] == "pig" else "coat", r2=d["snout"][3] * s))
    mats = {"coat": p["coat"], "eye": {"ramp": "eye", "keep": True}}
    if d["name"] == "pig":
        mats["snoutm"] = "snout"
    if d["foot_mat"] == "hoof":
        mats["hoof"] = "pig_dark"
    ex, ey, ez = hs * 0.52, hs * 0.2, hs * 0.86
    ers = 0.017 * s
    parts += [_ell("eye_l", "head", [ex, ey, ez * 0.9 + 0.04 * s], [ers, ers * 1.3, ers * 0.9], "eye"),
              _ell("eye_r", "head", [-ex, ey, ez * 0.9 + 0.04 * s], [ers, ers * 1.3, ers * 0.9], "eye")]
    if d["nose"]:
        parts.append(_ell("nose", "head", [0, 0.0, sa + sl + 0.008 * s], [0.02 * s, 0.015 * s, 0.012 * s], "eye"))
    if d["nostrils"]:
        for sg in (1, -1):
            parts.append(_ell(f"nostril{sg}", "head", [sg * 0.024 * s, -0.012 * s, sa + sl + 0.004 * s],
                              [0.012 * s, 0.016 * s, 0.01 * s], "eye"))
    ear, el, er = p["ears"], d["ear"][0] * s * es, d["ear"][1] * s * es
    ecol = p["coat"] if p["ear_color"] == "coat" else p["ear_color"]
    for sg in (1, -1):
        if ear == "pointed":
            parts.append(_cyl(f"ear{sg}", "head", [sg * 0.5 * hs, 0.75 * hs, 0.0],
                              [sg * (0.5 * hs + 0.2 * el), 0.75 * hs + el, -0.01 * s], er, "coat", shape="cone"))
        elif ear == "floppy" and d["name"] == "pig":
            parts.append(_cyl(f"ear{sg}", "head", [sg * 0.5 * hs, 0.8 * hs, 0.0],
                              [sg * (0.5 * hs + 0.9 * el), 0.8 * hs - 0.45 * el, 0.7 * el], er * 1.1, "ear", shape="cone"))
        elif ear == "floppy":
            parts.append(_ell(f"ear{sg}", "head", [sg * hs * 0.9, hs * 0.35, 0.0], [0.026 * s * es, 0.065 * s * es, 0.045 * s * es],
                              "ear", rot=[0, 0, sg * 18]))
        else:  # pequeñas y cercanas a la cabeza
            parts.append(_ell(f"ear{sg}", "head", [sg * hs * 0.68, hs * 0.78, 0.0], [0.05 * s * es, 0.014 * s * es, 0.05 * s * es],
                              "ear", rot=[25, 0, sg * -25]))
    if ear != "pointed":
        mats["ear"] = ecol
    parts.append(_caps("tail", "tail", [0, 0, 0], [0, t[0] * s * tl, t[1] * s * tl], t[4] * s, "coat"))
    parts.append(_caps("tail2", "tail2", [0, 0, 0], [0, t[2] * s * tl, t[3] * s * tl], t[4] * s * 0.85, "coat"))
    return {"name": d["name"], "fit": d["fit"] * s * (0.65 + 0.35 * bl), "bones": bones, "parts": parts, "materials": mats,
            "shadow": {"rx": bx * 1.05, "rz": bz * 1.15},
            "animator": {"type": "quadruped", "body": "body", "head": "head", "neck": "neck", "tail": "tail",
                         "tail2": "tail2", "legs": legs, "build": fat}}


@register("pig")
class Pig:
    @staticmethod
    def sample(rng):
        p = dict(size=round(rng.uniform(0.85, 1.1), 3), fat=round(rng.uniform(0.85, 1.3), 3),
                 coat=rng.choice(FAMILIES["pig"]), ears=rng.choice(["small", "floppy", "floppy"]))
        _extra_quad(rng, p)
        return p

    @staticmethod
    def build(p):
        return _quad(p, QUAD["pig"])


def _extra_quad(rng, p):
    p["body_len"] = round(rng.uniform(0.9, 1.15), 3)
    p["leg_len"] = round(rng.uniform(0.85, 1.2), 3)
    p["head"] = round(rng.uniform(0.9, 1.15), 3)
    p["snout_len"] = round(rng.uniform(0.8, 1.3), 3)
    p["ear_size"] = round(rng.uniform(0.8, 1.3), 3)
    p["tail_len"] = round(rng.uniform(0.7, 1.4), 3)


@register("dog")
class Dog:
    @staticmethod
    def sample(rng):
        p = dict(size=round(rng.uniform(0.8, 1.15), 3), fat=round(rng.uniform(0.85, 1.25), 3),
                 coat=rng.choice(FAMILIES["fur"]), ears=rng.choice(["floppy", "pointed"]),
                 ear_color=rng.choice(["fur_black", "fur_brown", "fur_grey"]))
        _extra_quad(rng, p)
        return p

    @staticmethod
    def build(p):
        return _quad(p, QUAD["dog"])


@register("cat")
class Cat:
    @staticmethod
    def sample(rng):
        p = dict(size=round(rng.uniform(0.85, 1.1), 3), fat=round(rng.uniform(0.85, 1.2), 3),
                 coat=rng.choice(FAMILIES["fur"]), ears="pointed")
        _extra_quad(rng, p)
        return p

    @staticmethod
    def build(p):
        return _quad(p, QUAD["cat"])


# ---------------------------------------------------------------- árbol
@register("tree")
class Tree:
    @staticmethod
    def sample(rng):
        lf = rng.choice(FAMILIES["leaf"])
        p = dict(height=round(rng.uniform(0.8, 1.2), 3), trunk=rng.choice(["bark", "wood"]), leaves=lf,
                 leaves2=rng.choice([x for x in FAMILIES["leaf"] if x != lf]), blobs=rng.choice([3, 4, 5]),
                 canopy=round(rng.uniform(0.85, 1.2), 3), wind=round(rng.uniform(0.8, 1.3), 3))
        p["trunk_width"] = round(rng.uniform(0.8, 1.3), 3)
        p["lean"] = round(rng.uniform(-0.4, 0.4), 3)
        p["canopy_shape"] = rng.choice(["round", "round", "oval", "wide", "cone"])
        return p

    @staticmethod
    def build(p):
        h, cs, wd, tw, lean = p["height"], p["canopy"], p["wind"], p["trunk_width"], p["lean"]
        shape = p["canopy_shape"]
        sx = {"round": 1.0, "oval": 0.8, "wide": 1.25, "cone": 1.0}[shape]
        sy = {"round": 1.0, "oval": 1.3, "wide": 0.78, "cone": 1.0}[shape]
        w = cs * sx
        hv = h * (0.7 + 0.3 * cs) * sy
        bones = {"root": {"parent": None},
                 "trunk": {"parent": "root", "pos": [0, 0, 0], "rot": [0, 0, -4.0 * lean],
                           "sway": {"amp": 0.8 * wd, "lag": 0.0}},
                 "trunk2": {"parent": "trunk", "pos": [0, 0.45 * h, 0], "rot": [0, 0, -8.0 * lean],
                            "sway": {"amp": 1.8 * wd, "lag": 0.05}},
                 "top": {"parent": "trunk2", "pos": [0, 0.4 * h, 0], "sway": {"amp": 3.0 * wd, "lag": 0.11}},
                 "br_l": {"parent": "trunk2", "pos": [0.05, 0.12 * h, 0], "sway": {"amp": 3.5 * wd, "lag": 0.15}},
                 "br_r": {"parent": "trunk2", "pos": [-0.05, 0.2 * h, 0], "sway": {"amp": 3.5 * wd, "lag": 0.19}}}
        parts = [
            _cyl("trunk", "trunk", [0, 0, 0], [0, 0.47 * h, 0], 0.1 * tw, "trunk", shape="frustum", r2=0.075 * tw),
            _cyl("trunk2", "trunk2", [0, 0, 0], [0, 0.42 * h, 0], 0.075 * tw, "trunk", shape="frustum", r2=0.05 * tw),
            _cyl("flare", "trunk", [0, 0, 0], [0, 0.12, 0], 0.15 * tw, "trunk", shape="cone"),
            _caps("br_l", "br_l", [0, 0, 0], [0.16, 0.16, 0.0], 0.03 * tw, "trunk"),
            _caps("br_r", "br_r", [0, 0, 0], [-0.15, 0.14, 0.02], 0.03 * tw, "trunk"),
        ]
        if shape == "cone":
            parts += [
                _cyl("cone_a", "top", [0, -0.12 * h, 0], [0, 0.26 * h, 0], 0.36 * cs, "leaf2", shape="cone"),
                _cyl("cone_b", "top", [0, 0.06 * h, 0], [0, 0.46 * h, 0], 0.28 * cs, "leaf", shape="cone"),
                _cyl("cone_c", "top", [0, 0.24 * h, 0], [0, 0.66 * h, 0], 0.19 * cs, "leaf2", shape="cone"),
            ]
        else:
            parts += [
                _ell("canopy", "top", [0, 0.2 * h, 0], [0.36 * w, 0.3 * hv, 0.34 * w], "leaf"),
                _ell("canopy_l", "br_l", [0.2 * w, 0.2, 0.02], [0.24 * w, 0.2 * (0.7 + 0.3 * sy), 0.22 * w], "leaf2"),
                _ell("canopy_r", "br_r", [-0.2 * w, 0.18, 0.03], [0.23 * w, 0.19 * (0.7 + 0.3 * sy), 0.21 * w], "leaf2"),
            ]
            if p["blobs"] >= 4:
                parts.append(_ell("canopy_t", "top", [0.04, 0.42 * h * sy, 0.0], [0.24 * w, 0.18 * hv, 0.22 * w], "leaf"))
            if p["blobs"] >= 5:
                parts.append(_ell("canopy_f", "top", [0, 0.12 * h, 0.2 * w], [0.2 * w, 0.17 * hv, 0.14 * w], "leaf2"))
        return {"name": "tree", "fit": 1.55 * h + 0.2 + 0.25 * (max(cs, 1.0) - 1.0), "bones": bones, "parts": parts,
                "materials": {"trunk": p["trunk"], "leaf": p["leaves"], "leaf2": p["leaves2"]},
                "shadow": {"rx": 0.34 * w, "rz": 0.3 * w},
                "animator": {"type": "sway", "fps": 6}}


# ---------------------------------------------------------------- silla (prop estático)
@register("chair")
class Chair:
    @staticmethod
    def sample(rng):
        return dict(wood=rng.choice(["wood", "wood_light", "bark"]), cushion=rng.choice(FAMILIES["cloth"]),
                    width=round(rng.uniform(0.85, 1.2), 3), back=round(rng.uniform(0.8, 1.3), 3))

    @staticmethod
    def build(p):
        w, bk = 0.15 * p["width"], p["back"]
        parts = [_box("seat", "root", [0, 0.21, 0], [w, 0.022, 0.15], 0.008, "wood"),
                 _box("cushion", "root", [0, 0.25, 0.005], [w - 0.02, 0.022, 0.13], 0.015, "cushion"),
                 _box("back", "root", [0, 0.21 + 0.02 + 0.17 * bk, -0.14], [w, 0.17 * bk, 0.018], 0.006, "wood")]
        for i, (x, z) in enumerate(((w - 0.02, 0.12), (-w + 0.02, 0.12), (w - 0.02, -0.12), (-w + 0.02, -0.12))):
            parts.append(_box(f"leg{i}", "root", [x, 0.095, z], [0.018, 0.095, 0.018], 0.0, "wood"))
        return {"name": "chair", "fit": 0.62, "bones": {"root": {"parent": None}}, "parts": parts,
                "materials": {"wood": p["wood"], "cushion": p["cushion"]},
                "shadow": {"rx": 0.17 * p["width"], "rz": 0.17}, "animator": {"type": "static"}}


# ---------------------------------------------------------------- objetos (iconos y props pequeños)
ITEM_KINDS = ["sword", "axe", "potion", "chest", "coin", "shield", "bow"]
ITEM_ROLL = {"sword": 45.0, "axe": 40.0, "potion": 0.0, "chest": 0.0, "coin": 0.0, "shield": 0.0, "bow": 40.0}


def _item_sword(p, s, ln, wd, st):
    bl = 0.26 * ln
    gw = (0.07 + 0.02 * (st == 1)) * wd * (1.2 if st == 2 else 1.0)
    bw = 0.028 * wd * (1.3 if st == 2 else 1.0)
    parts = [
        _ell("pommel", "root", [0, 0.022 * s, 0], [0.022 * s, 0.022 * s, 0.022 * s], "trim"),
        _cyl("grip", "root", [0, 0.03 * s, 0], [0, 0.115 * s, 0], 0.015 * s, "accent"),
        _box("guard", "root", [0, 0.125 * s, 0], [gw * s, 0.013 * s, 0.02 * s], 0.006 * s, "trim"),
        _box("blade", "root", [0, (0.138 + 0.5 * bl) * s, 0], [bw * s, 0.5 * bl * s, 0.009 * s], 0.002 * s, "metal"),
        _cyl("tip", "root", [0, (0.138 + bl) * s, 0], [0, (0.138 + bl + 0.06 * wd) * s, 0], bw * s, "metal",
             shape="cone", scale=[1.0, 0.32]),
    ]
    if st == 1:
        parts.append(_ell("gem", "root", [0, 0.125 * s, 0.02 * s], [0.014 * s, 0.014 * s, 0.01 * s], "accent"))
    if st == 2:
        parts.append(_box("fuller", "root", [0, (0.138 + 0.45 * bl) * s, 0.008 * s], [0.007 * s, 0.4 * bl * s, 0.003 * s],
                          0.001 * s, "trim"))
    return parts


def _item_axe(p, s, ln, wd, st):
    hl = 0.3 * ln
    parts = [
        _cyl("handle", "root", [0, 0.0, 0], [0, hl * s, 0], 0.016 * s, "wood"),
        _ell("knob", "root", [0, 0.004 * s, 0], [0.02 * s, 0.014 * s, 0.02 * s], "wood"),
        _box("socket", "root", [0, (hl - 0.045) * s, 0], [0.026 * s, 0.05 * s, 0.026 * s], 0.008 * s, "trim"),
        _box("head", "root", [0.06 * wd * s, (hl - 0.045) * s, 0], [0.055 * wd * s, 0.065 * s, 0.012 * s], 0.004 * s, "metal"),
        _ell("edge", "root", [0.115 * wd * s, (hl - 0.045) * s, 0], [0.03 * wd * s, 0.085 * s, 0.012 * s], "metal"),
    ]
    if st == 1:
        parts.append(_box("head2", "root", [-0.06 * wd * s, (hl - 0.045) * s, 0], [0.055 * wd * s, 0.065 * s, 0.012 * s],
                          0.004 * s, "metal"))
        parts.append(_ell("edge2", "root", [-0.115 * wd * s, (hl - 0.045) * s, 0], [0.03 * wd * s, 0.085 * s, 0.012 * s],
                          "metal"))
    if st == 2:
        parts.append(_cyl("spike", "root", [0, hl * s, 0], [0, (hl + 0.06) * s, 0], 0.014 * s, "metal", shape="cone"))
    return parts


def _item_potion(p, s, ln, wd, st):
    if st == 0:      # matraz redondo
        body = _ell("bottle", "root", [0, 0.07 * s * ln, 0], [0.07 * wd * s, 0.07 * ln * s, 0.07 * wd * s], "accent")
        top = 0.14 * ln
    elif st == 1:    # alto y estrecho
        body = _ell("bottle", "root", [0, 0.085 * s * ln, 0], [0.05 * wd * s, 0.085 * ln * s, 0.05 * wd * s], "accent")
        top = 0.17 * ln
    else:            # frasco cuadrado
        body = _box("bottle", "root", [0, 0.065 * s * ln, 0], [0.06 * wd * s, 0.065 * ln * s, 0.045 * wd * s], 0.02 * s, "accent")
        top = 0.13 * ln
    return [
        body,
        _cyl("neck", "root", [0, (top - 0.015) * s, 0], [0, (top + 0.04) * s, 0], 0.022 * s, "glass"),
        _cyl("cork", "root", [0, (top + 0.04) * s, 0], [0, (top + 0.065) * s, 0], 0.02 * s, "wood"),
        _ell("shine", "root", [-0.03 * wd * s, (top - 0.06) * s, 0.04 * wd * s], [0.012 * s, 0.025 * s, 0.01 * s], "glass"),
    ]


def _item_chest(p, s, ln, wd, st):
    w, d_ = 0.13 * ln * s, 0.09 * wd * s
    parts = [
        _box("base", "root", [0, 0.055 * s, 0], [w, 0.055 * s, d_], 0.008 * s, "wood"),
        _cyl("lid", "root", [-w, 0.11 * s, 0], [w, 0.11 * s, 0], d_ * 0.92, "wood"),
        _box("band_l", "root", [-0.65 * w, 0.055 * s, 0], [0.014 * s, 0.058 * s, d_ + 0.004 * s], 0.003 * s, "trim"),
        _box("band_r", "root", [0.65 * w, 0.055 * s, 0], [0.014 * s, 0.058 * s, d_ + 0.004 * s], 0.003 * s, "trim"),
        _box("lock", "root", [0, 0.1 * s, d_ + 0.004 * s], [0.02 * s, 0.025 * s, 0.01 * s], 0.003 * s, "metal"),
    ]
    if st >= 1:
        parts.append(_cyl("hoop", "root", [-0.02 * s, 0.11 * s, 0], [0.02 * s, 0.11 * s, 0], d_ * 0.96, "trim"))
    if st == 2:
        parts.append(_box("corner_a", "root", [w, 0.01 * s, d_], [0.012 * s, 0.012 * s, 0.012 * s], 0.003 * s, "trim"))
        parts.append(_box("corner_b", "root", [-w, 0.01 * s, d_], [0.012 * s, 0.012 * s, 0.012 * s], 0.003 * s, "trim"))
    return parts


def _item_coin(p, s, ln, wd, st):
    r = 0.075 * s * ln
    parts = [_disc("rim", "root", [0, r, 0], r, 0.009 * s, "trim"),
             _disc("face", "root", [0, r, 0.003 * s], r * 0.78, 0.009 * s, "trim")]
    if st == 0:
        parts.append(_disc("emblem", "root", [0, r, 0.008 * s], r * 0.35, 0.007 * s, "trim"))
    elif st == 1:
        parts.append(_box("emblem", "root", [0, r, 0.011 * s], [r * 0.12, r * 0.45, 0.005 * s], 0.002 * s, "trim"))
        parts.append(_box("emblem2", "root", [0, r, 0.011 * s], [r * 0.45, r * 0.12, 0.005 * s], 0.002 * s, "trim"))
    else:
        parts.append(_ell("emblem", "root", [0, r, 0.011 * s], [r * 0.3, r * 0.4, 0.006 * s], "trim"))
    return parts


def _item_shield(p, s, ln, wd, st):
    if st == 0:      # redondo
        r = 0.13 * s * ln
        return [_disc("rim", "root", [0, r, 0], r, 0.012 * s, "metal"),
                _disc("face", "root", [0, r, 0.004 * s], r * 0.85, 0.012 * s, "wood"),
                _disc("stripe", "root", [0, r, 0.01 * s], r * 0.55, 0.01 * s, "accent"),
                _ell("boss", "root", [0, r, 0.02 * s], [0.035 * s, 0.035 * s, 0.025 * s], "metal")]
    hw, hh = 0.1 * wd * s, 0.075 * ln * s
    parts = [
        _box("top", "root", [0, 0.17 * s * ln, 0], [hw, hh, 0.012 * s], 0.006 * s, "wood"),
        _cyl("point", "root", [0, 0.1 * s * ln, 0], [0, 0.0, 0], hw, "wood", shape="cone", scale=[1.0, 0.12 / wd]),
        _box("band", "root", [0, 0.17 * s * ln, 0.012 * s], [0.025 * wd * s, hh, 0.006 * s], 0.002 * s, "accent"),
        _ell("boss", "root", [0, 0.17 * s * ln, 0.018 * s], [0.03 * s, 0.03 * s, 0.02 * s], "metal"),
    ]
    if st == 2:
        parts.append(_box("bar", "root", [0, 0.2 * s * ln, 0.013 * s], [hw * 0.9, 0.015 * s, 0.005 * s], 0.002 * s, "trim"))
    return parts


def _item_bow(p, s, ln, wd, st):
    L = 0.11 * ln * s
    cx = 0.045 * wd * s
    pts = [(0.0, 0.0), (cx * 0.8, L * 0.5), (cx, L), (cx * 0.8, L * 1.5), (0.0, L * 2.0)]
    pts = [(x, y + 0.02 * s) for x, y in pts]
    parts = []
    for i in range(4):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        parts.append(_caps(f"limb{i}", "root", [x0, y0, 0], [x1, y1, 0], 0.012 * s, "wood"))
    parts.append(_caps("string", "root", [pts[0][0], pts[0][1], 0], [pts[4][0], pts[4][1], 0], 0.004 * s, "string"))
    parts.append(_cyl("grip", "root", [cx * 0.95, L * 0.8 + 0.02 * s, 0], [cx * 0.95, L * 1.2 + 0.02 * s, 0], 0.016 * s, "accent"))
    if st >= 1:
        parts.append(_ell("tip_a", "root", [pts[0][0], pts[0][1], 0], [0.014 * s, 0.014 * s, 0.014 * s], "trim"))
        parts.append(_ell("tip_b", "root", [pts[4][0], pts[4][1], 0], [0.014 * s, 0.014 * s, 0.014 * s], "trim"))
    return parts


_ITEM_FN = {"sword": _item_sword, "axe": _item_axe, "potion": _item_potion, "chest": _item_chest, "coin": _item_coin,
            "shield": _item_shield, "bow": _item_bow}


@register("item")
class Item:
    @staticmethod
    def sample(rng):
        c = rng.choice
        kind = c(ITEM_KINDS)
        p = dict(kind=kind, size=round(rng.uniform(0.9, 1.15), 3), length=round(rng.uniform(0.85, 1.25), 3),
                 width=round(rng.uniform(0.85, 1.25), 3), style=c([0, 1, 2]),
                 metal=c(["metal", "iron"]), trim=c(["gold", "bronze", "metal", "iron"]),
                 wood=c(["wood", "wood_light", "bark"]), accent=c(FAMILIES["cloth"]))
        return p

    @staticmethod
    def build(p):
        kind, s, ln, wd, st = p["kind"], p["size"], p["length"], p["width"], p["style"]
        parts = _ITEM_FN[kind](p, s, ln, wd, st)
        mats = {"metal": p["metal"], "trim": p["trim"], "wood": p["wood"], "accent": p["accent"], "glass": "glass"}
        if kind == "bow":
            mats["string"] = "white"
        used = set(x["material"] for x in parts)
        mats = {k: v for k, v in mats.items() if k in used}
        return {"name": "item", "fit": 0.95, "bones": {"root": {"parent": None}}, "parts": parts, "materials": mats,
                "shadow": {"rx": 0.1 * s, "rz": 0.08 * s}, "icon_roll": ITEM_ROLL[kind],
                "animator": {"type": "static"}}
