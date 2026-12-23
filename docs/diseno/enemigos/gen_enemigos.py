#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Bocetos de enemigos: construye assets JSON (metros), los renderiza con pixmotor-cli
(--scale real --res 48 --style pixel, 24 px/m) y compone las hojas PNG.

Uso (desde la raíz del repo): python3 docs/diseno/enemigos/gen_enemigos.py --cli <pixmotor-cli>
No modifica el motor. Requiere Pillow.
"""
import argparse, json, math, os, random, subprocess, tempfile
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(HERE, "png")
PPM = 24
VIEWS = ("down", "down_right", "right")   # frente, 3/4, lado

# ------------------------------------------------------------------ rampas
def R(*c): return list(c)
MATS = {
    "wolf": R("#3a3842", "#5d5a66", "#85818c", "#b3afb8"), "wolfd": R("#24222c", "#3a3742", "#55515e", "#736f7c"),
    "wolfl": R("#8a8076", "#b4aa9e", "#d6cdc0", "#f0e9de"),
    "boar": R("#2c1d18", "#4a3128", "#6a4a38", "#8c6a50"), "board": R("#1a1210", "#2e201c", "#46322a", "#62483a"),
    "bear": R("#2e190f", "#522e18", "#754522", "#9a6434"), "bearl": R("#6a4426", "#936238", "#b7854e", "#d6a870"),
    "snake": R("#3a3a1c", "#62602a", "#8c863a", "#bab258"), "snaked": R("#201810", "#38281a", "#503a24", "#6a5032"),
    "hy": R("#8a4c08", "#cc7a0c", "#f2a818", "#ffd858"), "hk": R("#140e10", "#241a1a", "#382a28", "#4e3e38"),
    "wing": R("#90a4b8", "#bcd0e0", "#dceaf4", "#f6fcff"),
    "paper": R("#6a5438", "#927650", "#b89a6c", "#dcc090"),
    "tooth": R("#8a806c", "#bcb298", "#e4dcc4", "#fbf7e8"), "mouth": R("#3a0e14", "#66181e", "#8e2a2c", "#b04440"),
    "nose": R("#100c10", "#1e181e", "#302830", "#443a44"), "claw": R("#4a4038", "#76685a", "#a09080", "#c8b8a4"),
    "slg": R("#1f5a34", "#35924a", "#5cc85e", "#b0f090"), "sls": R("#4a7896", "#7ab0cc", "#aedcee", "#e8fbff"),
    "slb": R("#8a6420", "#c49432", "#eac258", "#fff0a8"),
    "cap": R("#6a1a1a", "#a02c24", "#cc4830", "#ee7a48"), "stem": R("#8a745a", "#b8a078", "#dccaa0", "#f4e8c8"),
    "rock": R("#3c3a44", "#5e5c68", "#827f8c", "#aaa7b2"), "rock2": R("#2c2a34", "#464450", "#64616e", "#85828e"),
    "moss": R("#22381c", "#3a5c28", "#5a8a36", "#8cb450"), "bark": R("#2e1c12", "#4a2e1c", "#6a4428", "#8a6038"),
    "leaf": R("#1f3d26", "#2f6030", "#478a3c", "#78b858"), "antler": R("#6a5238", "#957654", "#bc9c74", "#e0c49a"),
    "bone": R("#7c7060", "#aea28a", "#d8ceb2", "#f4eed8"), "rag": R("#1e1c26", "#33303e", "#4a4658", "#676276"),
    "ghoul": R("#35462f", "#55684a", "#788c66", "#a0b488"), "rust": R("#3c2218", "#643824", "#8c5430", "#b47c48"),
    "plate": R("#222430", "#3a3e50", "#5c627a", "#8a90a8"), "cloth_dk": R("#2a0e14", "#4a1620", "#70222e", "#96363e"),
    "spid": R("#14101a", "#251e2e", "#3a3046", "#544864"), "spidm": R("#5a0e14", "#94181c", "#cc2c28", "#f05c40"),
    "bat": R("#1a1222", "#2e2038", "#463250", "#62486c"), "batw": R("#2a1a30", "#452a4a", "#634066", "#845a86"),
    "blight": R("#2a0e3a", "#4c1a64", "#762c92", "#a44cc0"), "blightd": R("#140a1c", "#241230", "#381c48", "#50285e"),
    "crys": R("#5a1a8a", "#9a34cc", "#d262f4", "#f8c0ff"), "crysc": R("#165a78", "#2496b4", "#50d4e0", "#c0fcff"),
    "dead": R("#1c1418", "#322630", "#4a3a44", "#66545c"), "shell": R("#141a34", "#22305a", "#344c86", "#5478b8"),
}
FLAT = {"eye": "#1a1218", "eyered": "#ff4a30", "eyeyel": "#ffd23c", "eyecy": "#8ff8ff", "eyepu": "#ff70ff",
        "white": "#ffffff", "wisp": "#eafffa", "wisp2": "#78e8d8"}


def materials(parts):
    m = {}
    for p in parts:
        n = p["material"]
        m[n] = {"ramp": [FLAT[n]], "keep": True} if n in FLAT else {"ramp": MATS[n]}
    return m


# ------------------------------------------------------------------ constructor
class M:
    def __init__(self, name, shadow=(0.3, 0.3)):
        self.name, self.parts, self.shadow, self.n = name, [], shadow, 0
        self.bones = {"root": {"parent": None}}

    def bone(self, name, parent, pos=(0, 0, 0), rot=(0, 0, 0)):
        self.bones[name] = {"parent": parent, "pos": list(pos), "rot": list(rot)}

    def _add(self, d):
        self.n += 1
        d["name"] = "p%d" % self.n
        self.parts.append(d)

    def E(self, b, pos, size, mat, rot=(0, 0, 0)):
        self._add({"bone": b, "shape": "ellipsoid", "pos": list(pos), "size": list(size), "material": mat, "rot": list(rot)})

    def B(self, b, pos, size, mat, rnd=0.02, rot=(0, 0, 0)):
        self._add({"bone": b, "shape": "box", "pos": list(pos), "size": list(size), "round": rnd, "material": mat, "rot": list(rot)})

    def T(self, b, a, c, r0, r1, mat):
        self._add({"bone": b, "shape": "taper", "from": list(a), "to": list(c), "radius": r0, "radius2": r1, "material": mat})

    def asset(self):
        return {"name": self.name, "fit": 2.0, "bones": self.bones, "parts": self.parts, "materials": materials(self.parts),
                "shadow": {"rx": self.shadow[0], "rz": self.shadow[1]}, "animator": {"type": "static"}}


def both():
    return ((1, "l"), (-1, "r"))


# ------------------------------------------------------------------ cuadrúpedos
def quad(kind, atk, variant=None):
    """kind: wolf | boar | bear. h = alto a la cruz, L = largo sin cola."""
    c = {"wolf": dict(h=.78, hw=.15, hh=.19, z=.34, leg=.075, coat="wolf", dark="wolfd", light="wolfl"),
         "boar": dict(h=.82, hw=.23, hh=.27, z=.36, leg=.075, coat="boar", dark="board", light="boar"),
         "bear": dict(h=1.22, hw=.36, hh=.40, z=.52, leg=.14, coat="bear", dark="bear", light="bearl")}[kind]
    h, hw, hh, z, lr = c["h"], c["hw"], c["hh"], c["z"], c["leg"]
    coat, dark, light = c["coat"], c["dark"], c["light"]
    eye = "eye" if kind != "wolf" else "eyeyel"
    if variant:
        coat, dark, light, eye = "blightd", "blight", "blight", "eyepu"
    m = M("en_%s%s" % (kind, "_c" if variant else ""), (hw * 1.5, z * 1.7))
    rear = kind == "bear" and atk
    cy = h - hh * .9
    m.bone("body", "root", (0, cy, 0))
    if rear:   # de pie sobre las patas traseras: el torso pivota en la cadera
        m.bone("torso", "body", (0, 0, -z), (-68, 0, 0))
    else:
        m.bone("torso", "body", (0, -.03 if atk else 0, -z), (8 if atk and kind == "boar" else (-8 if atk else 0), 0, 0))
    # tronco (relativo a la cadera)
    m.E("torso", (0, 0, z * 1.55), (hw, hh * 1.05, z * .85), coat)
    m.E("torso", (0, -.02, z * .45), (hw * .88, hh * .85, z * .95), coat)
    m.E("torso", (0, hh * .45, z * 1.45), (hw * .7, hh * .65, z * .65), dark if kind != "bear" else coat)
    if kind == "wolf":
        m.E("torso", (0, -hh * .4, z * 1.75), (hw * .8, hh * .65, z * .5), light)
        m.E("torso", (0, hh * .55, z * .7), (hw * .55, hh * .4, z * .9), dark)
    if kind == "bear":
        m.E("torso", (0, hh * .5, z * 1.65), (hw * .75, hh * .6, z * .5), coat)
    nz = z * 2.1
    if kind == "boar":
        m.bone("neck", "torso", (0, 0, nz), (22 if atk else 8, 0, 0))
        m.E("neck", (0, 0, .03), (hw * .78, hh * .75, .2), coat)
        m.bone("head", "neck", (0, -.05, .2), (18 if atk else 10, 0, 0))
        m.E("head", (0, 0, 0), (.15, .17, .17), coat)
        m.T("head", (0, -.02, .05), (0, -.09, .34), .12, .07, dark)
        m.E("head", (0, -.095, .36), (.095, .085, .045), "claw")
        for s, _ in both():
            m.E("head", (s * .025, -.095, .39), (.024, .030, .016), "nose")
            m.T("head", (s * .08, -.13, .26), (s * .19, -.07, .37), .045, .032, "tooth")
            m.T("head", (s * .19, -.07, .37), (s * .18, .09, .36), .032, .010, "tooth")
            m.T("head", (s * .09, .11, -.04), (s * .15, .27, -.07), .055, .008, dark)
            m.E("head", (s * .125, .045, .10), (.028, .030, .028), "eyered" if atk else eye)
        for i in range(9):   # crin erizada
            zz = z * .5 + i * z * .2
            m.T("torso", (0, hh * .8, zz), (0, hh * (1.45 if atk else 1.25), zz - .06), .045, .004, dark)
    else:
        big = kind == "bear"
        m.bone("neck", "torso", (0, hh * .25, nz), (30 if rear else (14 if atk else 0), 0, 0))
        ny, nzz = (.02, .18) if atk else ((.16, .17) if not big else (.04, .25))
        m.T("neck", (0, -.05, -.1), (0, ny, nzz), hh * .72, hh * (.5 if not big else .55), coat)
        if not big:
            m.E("neck", (0, ny * .2 - .08, nzz * .4), (.11, .14, .13), light)
        m.bone("head", "neck", (0, ny + .02, nzz + .03), (-6 if atk else 0, 0, 0))
        k = 1.75 if big else 1.0
        m.E("head", (0, 0, 0), (.125 * k, .12 * k, .13 * k), coat)
        m.T("head", (0, -.02 * k, .06 * k), (0, -.035 * k, .27 * k), .075 * k, .042 * k, light)
        m.E("head", (0, -.012 * k, .285 * k), (.035 * k, .030 * k, .028 * k), "nose")
        m.bone("jaw", "head", (0, -.07 * k, .05 * k), (28 if atk else 0, 0, 0))
        m.T("jaw", (0, 0, 0), (0, -.01 * k, .18 * k), .048 * k, .028 * k, light if not big else coat)
        if atk:
            m.E("jaw", (0, .022 * k, .09 * k), (.040 * k, .014 * k, .085 * k), "mouth")
            for s, _ in both():
                m.T("head", (s * .034 * k, -.05 * k, .22 * k), (s * .034 * k, -.11 * k, .23 * k), .018 * k, .004, "white")
                m.T("jaw", (s * .028 * k, .01 * k, .16 * k), (s * .028 * k, .06 * k, .16 * k), .015 * k, .004, "white")
        for s, _ in both():
            m.E("head", (s * .075 * k, .03 * k, .098 * k), (.022 * k, .024 * k, .022 * k), "eyered" if atk and not variant else eye)
            if big:
                m.E("head", (s * .17, .17, -.03), (.075, .08, .045), coat)
                m.E("head", (s * .17, .17, .005), (.040, .045, .02), dark if variant else "bearl")
            else:
                m.T("head", (s * .07, .07, -.02), (s * (.14 if atk else .11), .20 if atk else .25, -.07 if atk else -.03), .05, .004, dark)
    # patas
    for s, n in both():
        for front in (True, False):
            tag = ("f" if front else "h") + n
            parent = "torso" if front else "body"
            y = -hh * .35
            zz = z * 1.75 if front else -z * .85
            off = (s * hw * .72, y, zz)
            ux = 0
            if atk:
                if rear:
                    ux = (10 if s > 0 else -15) if front else 0
                elif kind == "wolf":
                    ux = -38 if front else 28
                elif kind == "boar":
                    ux = (-25 if s > 0 else 18) if front else 22
            m.bone(tag + "_u", parent, off, (ux, 0, 0))
            total = (cy + y) if not (rear and front) else (cy - hh * .35)
            total = max(total, .2)
            l1, l2 = total * .52, total * .48 - lr * .5
            m.E(tag + "_u", (0, -.02, 0), (lr * 1.35, l1 * .65, lr * 1.8), coat)
            m.T(tag + "_u", (0, 0, 0), (0, -l1, 0 if front else -.05), lr * 1.15, lr * .8, coat)
            m.bone(tag + "_l", tag + "_u", (0, -l1, 0 if front else -.05), (-30 if rear and front else (-ux * .5), 0, 0))
            m.T(tag + "_l", (0, 0, 0), (0, -l2, 0 if front else .05), lr * .8, lr * .65, coat if kind != "boar" else dark)
            fy, fz = -l2, (.0 if front else .05)
            m.B(tag + "_l", (0, fy, fz + lr * .35), (lr * .85, lr * .5, lr * 1.15), "nose" if kind == "boar" else (dark if kind == "wolf" else coat), lr * .35)
            if kind == "bear" or (variant and kind == "wolf"):
                for i in (-1, 0, 1):
                    m.T(tag + "_l", (i * lr * .5, fy - .01, fz + lr * 1.3), (i * lr * .55, fy - .04, fz + lr * 2.0), .022, .003, "tooth")
    # cola
    if kind == "wolf":
        m.bone("tail", "torso", (0, hh * .2, -.08), (25 if atk else -25, 0, 0))
        m.T("tail", (0, 0, 0), (0, -.02, -.28), .06, .10, coat)
        m.T("tail", (0, -.02, -.28), (0, -.02, -.52), .10, .015, dark)
    elif kind == "boar":
        m.T("torso", (0, hh * .3, -.1), (0, 0, -.28), .025, .018, coat)
        m.E("torso", (0, -.03, -.29), (.04, .06, .04), dark)
    else:
        m.E("torso", (0, hh * .1, -.14), (.09, .09, .09), coat)
    rng = random.Random(7)
    if variant == "crystal":
        for i in range(7):
            zz = z * .2 + i * z * .3
            x = rng.uniform(-.7, .7) * hw
            ht = rng.uniform(.18, .34)
            m.T("torso", (x, hh * .6, zz), (x * 1.7, hh * .8 + ht, zz - .12), .06, .004, "crys")
    if variant == "thorn":
        for i in range(34):
            a = rng.uniform(-1.35, 1.35)
            zz = rng.uniform(-.05, z * 2.0)
            bx, by = math.sin(a) * hw * .85, math.cos(a) * hh * .85
            ln = rng.uniform(.14, .24)
            m.T("torso", (bx, by, zz), (bx + math.sin(a) * ln, by + math.cos(a) * ln, zz - .08), .032, .002, "bone" if i % 3 else "crys")
    return m.asset()


# ------------------------------------------------------------------ pequeños y criaturas
def snake(atk):
    m = M("en_snake", (.25, .25))
    rng = random.Random(1)
    pts = []
    for i in range(40):   # cuerpo enroscado
        t = i / 39
        a = t * math.tau * 1.7
        r = .44 - .26 * t
        pts.append((math.cos(a) * r, .06 + .03 * t, math.sin(a) * r))
    neck = [(0, .14, .02), (0, .36, -.06), (0, .54, .02), (0, .54, .20)] if not atk else [(0, .14, .02), (0, .32, .14), (0, .36, .40), (0, .34, .62)]
    pts += neck
    for i in range(len(pts) - 1):
        r = .030 + .030 * min(1, i / 14)
        m.T("root", pts[i], pts[i + 1], r, r, "snaked" if (i // 3) % 2 else "snake")
    hx, hy, hz = pts[-1]
    m.E("root", (0, hy, hz + .06), (.085, .055, .11), "snake")
    for s, _ in both():
        m.E("root", (s * .065, hy + .03, hz + .10), (.022, .022, .022), "eyeyel")
    if atk:
        m.E("root", (0, hy - .055, hz + .08), (.06, .03, .085), "mouth")
        for s, _ in both():
            m.T("root", (s * .035, hy - .02, hz + .15), (s * .035, hy - .09, hz + .16), .016, .003, "white")
    else:
        m.T("root", (0, hy - .02, hz + .16), (0, hy - .03, hz + .28), .012, .008, "eyered")
    return m.asset()


def hornets(atk):
    m = M("en_hornets", (.3, .3))
    rng = random.Random(5)
    # panal de papel colgado de una rama rota en el suelo
    if not atk:
        m.E("root", (0, .34, -.1), (.22, .30, .22), "paper")
        for y in (.20, .31, .42, .50):
            m.E("root", (0, y, -.1), (.235 - abs(y - .34) * .5, .022, .235 - abs(y - .34) * .5), "snaked")
        m.E("root", (0, .26, .12), (.07, .085, .03), "hk")
        m.T("root", (-.3, .62, -.1), (.22, .57, -.1), .04, .03, "bark")
    n = 9 if not atk else 17
    for i in range(n):   # avispones ampliados (~12 cm) para que se lean
        if atk:
            t = i / n
            x, y, z = rng.uniform(-.32, .32) * (1 - t * .5), .9 + rng.uniform(-.35, .35) * (1 - t * .4), -.3 + t * .9
        else:
            a = i / n * math.tau
            x, y, z = math.cos(a) * rng.uniform(.4, .62), rng.uniform(.3, 1.1), math.sin(a) * rng.uniform(.35, .5)
        m.E("root", (x, y, z + .045), (.035, .035, .035), "hk")
        m.E("root", (x, y, z - .010), (.045, .045, .040), "hy")
        m.E("root", (x, y - .005, z - .058), (.034, .034, .030), "hk")
        m.E("root", (x, y - .010, z - .090), (.022, .022, .026), "hy")
        for s, _ in both():
            m.E("root", (x + s * .055, y + .05, z), (.045, .010, .026), "wing", (0, 0, s * 28))
    return m.asset()


def slime(atk, mat, biome):
    m = M("en_slime_" + biome, (.34, .34))
    sy, sz = (.21, .34) if not atk else (.34, .30)
    lift = 0 if not atk else .16
    fz = 0 if not atk else .12
    m.E("root", (0, sy + lift, fz), (.34 if not atk else .28, sy, sz), mat)
    m.E("root", (0, .07 + lift * .3, 0), (.38 if not atk else .24, .07 + (.04 if atk else 0), .36 if not atk else .22), mat)
    m.E("root", (-.12, sy * 1.65 + lift, fz + sz * .3), (.07, .05, .06), "white")
    ey = sy * 1.35 + lift
    for s, _ in both():
        m.E("root", (s * .11, ey, fz + sz * .9), (.055, .085 if not atk else .040, .040), "eye")
    m.E("root", (0, ey - .10, fz + sz * .93), (.055, .02 if not atk else .05, .03), "nose")
    if biome == "forest":
        m.T("root", (.02, sy * 1.9 + lift, fz), (.06, sy * 2 + .14 + lift, fz), .016, .010, "leaf")
        m.E("root", (.12, sy * 2 + .14 + lift, fz), (.09, .018, .05), "leaf")
    if biome == "snow":
        for x, z, h in ((-.1, -.05, .16), (.08, -.1, .22), (.16, .06, .12)):
            m.T("root", (x, sy * 1.7 + lift, z + fz), (x * 1.5, sy * 1.8 + h + lift, z + fz), .045, .003, "wing")
    if biome == "beach":
        for i in range(5):
            a = i * math.tau / 5
            m.T("root", (.1, sy * 1.95 + lift, fz), (.1 + math.cos(a) * .12, sy * 1.95 + lift + .02, fz + math.sin(a) * .12), .04, .008, "cap")
    return m.asset()


def mushroom(atk):
    m = M("en_mushroom", (.34, .34))
    for s, _ in both():
        m.E("root", (s * .14, .07, .03), (.10, .07, .14), "stem")
    m.bone("trunk", "root", (0, .08, 0), (22 if atk else 0, 0, 0))
    m.T("trunk", (0, 0, 0), (0, .68, 0), .22, .17, "stem")
    for s, _ in both():
        m.bone("arm%d" % s, "trunk", (s * .19, .34, 0), (-95 if atk else 0, 0, s * (10 if atk else 28)))
        m.T("arm%d" % s, (0, 0, 0), (0, -.28, 0), .055, .04, "stem")
        m.E("arm%d" % s, (0, -.30, 0), (.07, .07, .07), "stem")
        m.E("trunk", (s * .08, .37, .18), (.048, .068, .032), "eyered" if atk else "eye")
    m.E("trunk", (0, .25, .19), (.075, .030 if not atk else .07, .03), "nose")
    m.bone("cap", "trunk", (0, .70, -.04), (-12 if atk else -18, 0, 0))
    m.E("cap", (0, .12, 0), (.50, .24, .50), "cap")
    m.E("cap", (0, .02, 0), (.44, .07, .44), "stem")
    for x, z in ((-.25, .2), (.2, .28), (.05, -.05), (-.1, -.3), (.32, -.08), (-.36, -.08), (.0, .38)):
        y = .12 + .24 * math.sqrt(max(0, 1 - (x * x + z * z) / .25))
        m.E("cap", (x, y - .01, z), (.070, .030, .070), "white")
    if atk:   # nube de esporas
        rng = random.Random(3)
        for i in range(16):
            x, y, z = rng.uniform(-.55, .55), rng.uniform(.2, 1.0), rng.uniform(.35, .75)
            r = rng.uniform(.018, .034)
            m.E("root", (x, y, z), (r, r, r), "moss")
    return m.asset()


def wisp(atk):
    m = M("en_wisp", (.14, .14))
    y = 1.15
    r = 1.0 if not atk else 1.35
    m.E("root", (0, y, 0), (.14 * r, .15 * r, .14 * r), "wisp2")
    m.E("root", (0, y - .01, .08 * r), (.085 * r, .095 * r, .085 * r), "wisp")
    for s, _ in both():
        m.E("root", (s * .045, y + .02, .17 * r), (.022, .034, .02), "eye")
    m.T("root", (0, y + .1 * r, 0), (.06, y + .40 * r, -.08), .09 * r, .004, "wisp2")
    for i, (dx, dy, dz) in enumerate(((-.28, -.2, 0), (.3, .12, -.05), (-.2, .3, .05), (.18, -.32, 0), (.02, -.55, .0))):
        if atk:
            dz, dx, dy = .25 + i * .13, dx * .6, dy * .4
        m.E("root", (dx, y + dy, dz), (.045, .05, .045), "wisp2")
    return m.asset()


def golem(atk):
    m = M("en_golem", (.62, .5))
    for s, _ in both():
        m.B("root", (s * .30, .16, .05), (.19, .16, .24), "rock2", .07)
        m.B("root", (s * .28, .52, 0), (.17, .27, .18), "rock", .08)
    m.bone("torso", "root", (0, .75, 0), (18 if atk else 6, 0, 0))
    m.B("torso", (0, .14, 0), (.30, .18, .24), "rock2", .09)
    m.B("torso", (0, .68, 0), (.54, .40, .36), "rock", .18)
    m.E("torso", (.05, 1.04, -.08), (.50, .17, .34), "moss")
    m.E("torso", (-.34, .98, .06), (.22, .10, .22), "moss")
    m.E("torso", (0, .66, .36), (.09, .11, .04), "eyecy")
    m.bone("head", "torso", (0, 1.05, .24), (0, 0, 0))
    m.B("head", (0, .06, 0), (.21, .18, .18), "rock", .07)
    m.B("head", (0, .15, .05), (.23, .05, .17), "rock2", .02)
    for s, _ in both():
        m.E("head", (s * .085, .06, .185), (.040, .034, .02), "eyecy")
        m.bone("arm%d" % s, "torso", (s * .66, .86, 0), (-145 if atk else -4, 0, s * (6 if atk else 6)))
        m.E("arm%d" % s, (0, 0, 0), (.24, .23, .24), "rock2")
        m.B("arm%d" % s, (s * .05, -.36, 0), (.14, .28, .15), "rock", .07)
        m.B("arm%d" % s, (s * .07, -.90, .05), (.23, .28, .24), "rock", .11)
    m.E("arm1", (.02, .12, 0), (.18, .09, .18), "moss")
    return m.asset()


def spirit(atk):
    m = M("en_spirit", (.45, .45))
    hover = .18
    m.bone("body", "root", (0, hover, 0), (10 if atk else 0, 0, 0))
    m.T("body", (0, .05, 0), (0, .9, 0), .07, .24, "leaf")
    m.T("body", (0, .55, 0), (0, 1.35, 0), .28, .20, "moss")
    m.E("body", (0, 1.34, 0), (.34, .17, .22), "leaf")
    for i in range(7):
        a = i * math.tau / 7
        m.T("body", (math.cos(a) * .15, .8, math.sin(a) * .15), (math.cos(a) * .34, .28 + .1 * (i % 2), math.sin(a) * .28), .07, .006, "leaf" if i % 2 else "moss")
    m.bone("head", "body", (0, 1.62, .04), (0, 0, 0))
    m.E("head", (0, 0, 0), (.16, .20, .15), "stem")
    for s, _ in both():
        m.E("head", (s * .068, .02, .14), (.034, .044, .022), "eyeyel" if not atk else "eyered")
        pts = [(s * .09, .15, 0), (s * .27, .34, -.02), (s * .44, .42, .0)]
        m.T("head", pts[0], pts[1], .046, .032, "antler")
        m.T("head", pts[1], pts[2], .032, .010, "antler")
        m.T("head", pts[1], (s * .24, .56, -.02), .028, .008, "antler")
        m.E("head", (s * .45, .43, 0), (.07, .05, .05), "leaf")
        m.bone("arm%d" % s, "body", (s * .30, 1.30, 0), (-100 if atk else -8, 0, s * (35 if atk else 14)))
        m.T("arm%d" % s, (0, 0, 0), (0, -.42, 0), .065, .040, "bark")
        m.T("arm%d" % s, (0, -.42, 0), (0, -.80, .06), .040, .028, "bark")
        for dx in (-.07, 0, .07):
            m.T("arm%d" % s, (0, -.80, .06), (dx, -.99, .10), .022, .004, "bark")
    if atk:   # raíces que brotan
        for x, z in ((-.55, .55), (.1, .75), (.6, .45), (-.2, .95)):
            m.T("root", (x, 0, z), (x * .9, .45, z + .06), .07, .005, "bark")
    return m.asset()


def spider(atk):
    m = M("en_spider", (.75, .65))
    cy = .42
    m.bone("body", "root", (0, cy, 0), (-28 if atk else 0, 0, 0))
    m.E("body", (0, .10, -.38), (.30, .26, .38), "spid")
    m.E("body", (0, .33, -.36), (.075, .04, .17), "spidm")
    m.E("body", (0, 0, .08), (.21, .16, .24), "spid")
    for s, _ in both():
        m.E("body", (s * .065, .08, .30), (.040, .040, .028), "eyered")
        m.E("body", (s * .135, .11, .24), (.025, .025, .02), "eyered")
        m.T("body", (s * .07, -.05, .28), (s * .06, -.22, .37), .045, .006, "claw" if not atk else "white")
        for i in range(4):
            zz = .20 - i * .12
            ang = (50, 18, -14, -48)[i]
            ux, uz = math.cos(math.radians(ang)), math.sin(math.radians(ang))
            raised = atk and i == 0
            knee = (s * ux * .42, .38, uz * .42) if not raised else (s * .34, .52, .25)
            foot = (s * ux * .88, -cy + .02, uz * .95) if not raised else (s * .42, .50, .72)
            base = (s * .17, 0, zz)
            k = (base[0] + knee[0], knee[1], base[2] + knee[2])
            f = (base[0] + foot[0], foot[1], base[2] + foot[2])
            par = "body" if raised else "root"
            if par == "root":
                base, k, f = [(p[0], p[1] + cy, p[2]) for p in (base, k, f)]
            m.T(par, base, k, .060, .042, "spid")
            m.T(par, k, f, .042, .016, "spid")
            m.E(par, k, (.055, .055, .055), "spidm" if i % 3 == 0 else "spid")
    return m.asset()


def bats(atk):
    m = M("en_bats", (.3, .3))
    flock = [(0, 1.45, .05, 1.0), (-.62, 1.05, -.25, .6), (.60, 1.80, -.2, .6)]
    for k, (x, y, z, s0) in enumerate(flock):
        if atk:
            y, z = y - .45 + (.1 if k else 0), z + .3
        b = "b%d" % k
        m.bone(b, "root", (x, y, z), (22 if atk else 0, 0, 0))
        m.E(b, (0, 0, 0), (.11 * s0, .13 * s0, .10 * s0), "bat")
        m.E(b, (0, .12 * s0, .06 * s0), (.09 * s0, .085 * s0, .08 * s0), "bat")
        for s, _ in both():
            m.T(b, (s * .05 * s0, .17 * s0, .05 * s0), (s * .11 * s0, .32 * s0, .03 * s0), .04 * s0, .003, "bat")
            m.E(b, (s * .038 * s0, .13 * s0, .135 * s0), (.022 * s0, .022 * s0, .016), "eyered")
            w = "%s_w%d" % (b, s)
            m.bone(w, b, (s * .08 * s0, .03 * s0, 0), (22, s * 28, s * (-34 if atk else 30)))
            m.T(w, (0, 0, 0), (s * .30 * s0, .08 * s0, 0), .03 * s0, .022 * s0, "bat")
            m.T(w, (s * .30 * s0, .08 * s0, 0), (s * .55 * s0, -.04 * s0, 0), .022 * s0, .006, "bat")
            m.E(w, (s * .17 * s0, -.02 * s0, 0), (.17 * s0, .12 * s0, .05 * s0), "batw")
            m.E(w, (s * .38 * s0, -.02 * s0, 0), (.14 * s0, .09 * s0, .04 * s0), "batw", (0, 0, s * -18))
        if atk:
            for s, _ in both():
                m.T(b, (s * .02, .07 * s0, .14 * s0), (s * .02, .0, .15 * s0), .014, .003, "white")
    return m.asset()


def beetle(atk):
    m = M("en_beetle", (.45, .55))
    m.bone("body", "root", (0, .30, 0), (-16 if atk else 0, 0, 0))
    m.E("body", (0, .08, -.14), (.32, .24, .40), "shell")
    m.B("body", (0, .31, -.14), (.012, .012, .33), "nose", .004)
    m.E("body", (0, .02, .28), (.21, .16, .17), "shell")
    m.E("body", (0, -.04, .46), (.13, .11, .11), "blightd")
    for s, _ in both():
        m.E("body", (s * .09, 0, .53), (.038, .038, .03), "eyecy")
        m.T("body", (s * .05, -.07, .52), (s * (.20 if atk else .12), -.08, .70), .035, .022, "tooth")
        m.T("body", (s * (.20 if atk else .12), -.08, .70), (s * .03, -.07, .80), .022, .004, "tooth")
        for i, zz in enumerate((.26, .02, -.28)):
            dz = (.22, .02, -.22)[i]
            m.T("root", (s * .18, .26, zz), (s * .46, .34, zz + dz * .5), .040, .032, "nose")
            m.T("root", (s * .46, .34, zz + dz * .5), (s * .58, .02, zz + dz), .032, .016, "nose")
    for x, y, z, tx, h in ((0, .27, -.20, 0, .40), (-.15, .22, -.02, -.12, .25), (.16, .22, -.30, .14, .28), (.13, .24, .02, .08, .18), (-.14, .22, -.38, -.10, .20)):
        m.T("body", (x, y, z), (x + tx, y + h * (1.2 if atk else 1), z - .1), .075, .004, "crysc")
    return m.asset()


def blob(atk):
    m = M("en_blob", (.7, .65))
    rng = random.Random(11)
    m.E("root", (0, .08, 0), (.72, .09, .65), "blightd")
    m.E("root", (0, .36 if not atk else .5, 0), (.48, .40 if not atk else .54, .44), "blight")
    for i in range(10):
        a = i * math.tau / 10 + .3
        r = rng.uniform(.3, .55)
        s = rng.uniform(.11, .22)
        m.E("root", (math.cos(a) * r, s * .9, math.sin(a) * r), (s, s, s), "blight" if i % 2 else "blightd")
    for x, y, z, s in ((-.16, .52, .38, .085), (.18, .40, .42, .06), (.05, .70, .30, .045), (.33, .60, .20, .035)):
        if atk:
            y *= 1.3
        m.E("root", (x, y, z), (s, s, s * .6), "eyepu")
        m.E("root", (x, y, z + s * .55), (s * .35, s * .55, s * .3), "eye")
    for x, z, h in ((-.34, -.1, .35), (.3, -.2, .45), (.0, -.3, .5)):
        m.T("root", (x, .5, z), (x * 1.4, .5 + h, z - .1), .075, .004, "crys")
    if atk:
        for s, _ in both():
            pts = [(s * .38, .55, .1), (s * .75, .95, .25), (s * .62, .65, .72)]
            m.T("root", pts[0], pts[1], .12, .075, "blight")
            m.T("root", pts[1], pts[2], .075, .035, "blight")
            m.E("root", pts[2], (.08, .08, .08), "blightd")
    return m.asset()


def ctree(atk):
    m = M("en_tree", (1.0, .9))
    m.bone("trunk", "root", (0, 0, 0), (12 if atk else 0, 0, 0))
    m.T("trunk", (0, .1, 0), (.06, 1.2, 0), .38, .27, "dead")
    m.T("trunk", (.06, 1.2, 0), (-.06, 2.25, -.04), .27, .17, "dead")
    m.T("trunk", (-.06, 2.25, -.04), (.05, 3.0, -.08), .17, .05, "dead")
    for i, a in enumerate((20, 80, 150, 215, 290)):
        x, z = math.cos(math.radians(a)), math.sin(math.radians(a))
        m.T("root", (x * .15, .34, z * .15), (x * .95, .03, z * .85), .15, .025, "dead")
    for s, _ in both():
        m.bone("br%d" % s, "trunk", (s * .2, 1.75, 0), (-62 if atk else 0, 0, s * (-8 if atk else 0)))
        b = "br%d" % s
        m.T(b, (0, 0, 0), (s * .60, .28, .05), .14, .09, "dead")
        m.T(b, (s * .60, .28, .05), (s * 1.00, .10 if atk else .72, .12), .09, .045, "dead")
        for dx, dy in ((.18, .22), (.24, -.05), (.05, -.22)):
            m.T(b, (s * 1.00, .10 if atk else .72, .12), (s * (1.0 + dx), (.10 if atk else .72) + dy, .2), .040, .004, "dead")
        m.T(b, (s * .45, .2, .03), (s * .55, .72, -.1), .06, .005, "dead")
        m.E("trunk", (s * .13, 1.62, .215), (.085, .065, .06), "eyepu")
    m.E("trunk", (0, 1.25, .25), (.15, .09 if not atk else .19, .09), "nose")
    for i in (-1, 0, 1):
        m.T("trunk", (i * .08, 1.34 if not atk else 1.44, .32), (i * .085, 1.24, .34), .030, .003, "bone")
    for x, y, z, h in ((-.3, .7, .18, .3), (.26, 2.1, .08, .34), (-.2, 2.55, 0, .28), (.34, .55, .1, .24), (-.62, 2.0, .05, .22)):
        m.T("trunk", (x * .7, y, z), (x * .7 + math.copysign(h * .7, x), y + h, z + .1), .085, .004, "crys")
    for x, y, z, r in ((-.55, 2.75, -.1, .22), (.62, 2.65, -.15, .18), (.05, 3.02, -.1, .2)):
        m.E("trunk", (x, y, z), (r, r * .6, r * .8), "blight")
    return m.asset()


# ------------------------------------------------------------------ humanoides (base: arquetipo persona)
ARMS = ("arm_r", "forearm_r", "arm_l", "forearm_l")


def persona(cli, tmp, seed, **kw):
    f = os.path.join(tmp, "p.json")
    args = [cli, "export-asset", "persona", "--seed", str(seed), "--out", f, "--param", "lectura=media"]
    for k, v in kw.items():
        args += ["--param", "%s=%s" % (k, v)]
    subprocess.run(args, check=True, stdout=subprocess.DEVNULL)
    a = json.load(open(f))
    a["animator"] = {"type": "static"}
    a.pop("reading_variant", None)
    a["real_scale"] = 1.0 / a["meta"]["units_per_m"]   # el arquetipo no está en metros
    return a


def pose(a, rots):
    for b, r in rots.items():
        if b in a["bones"]:
            a["bones"][b]["rot"] = r
    return a


def face(a):
    """(x del ojo, y del ojo, z de la cara) a partir de la cabeza."""
    head = next(p for p in a["parts"] if p["name"].startswith("head_"))
    (cx, cy, cz), (rx, ry, rz) = head["pos"], head["size"]
    return rx * .40, cy - ry * .02, cz + rz * .92


def attach(a, m):
    a["parts"] += [dict(p, name="x" + p["name"]) for p in m.parts]
    for k, v in materials(m.parts).items():
        a["materials"].setdefault(k, v)
    return a


ATK = {"spine": [16, 0, 0], "arm_r": [-115, 0, -8], "forearm_r": [-25, 0, 0], "arm_l": [-45, 0, 14], "forearm_l": [-35, 0, 0],
       "thigh_l": [-30, 0, 0], "shin_l": [30, 0, 0], "thigh_r": [20, 0, 0]}


def bandit(cli, tmp, atk):
    a = persona(cli, tmp, 21, role="ninguno", top="vest", bottom="trousers", footwear="boots", hat="hood", cloak="short",
                belt="yes", scarf="yes", gloves="yes", held="sword", hair_style="short", facial_hair="none", bag="satchel",
                glasses="no", apron="no", top_color="c_leather", bottom_color="c_charcoal", trim_color="c_maroon",
                hat_color="c_maroon")
    mask = M("x")
    ex, ey, ez = face(a)
    mask.B("head", (0, ey - .085, ez * .55), (abs(ex) + .065, .058, ez * .62), "cloth_dk", .04)   # pañuelo sobre nariz y boca
    attach(a, mask)
    return pose(a, ATK) if atk else a


def skeleton(cli, tmp, atk):
    a = persona(cli, tmp, 8, role="ninguno", held="sword", top="tank", hat="none", cloak="none", hair_style="bald",
                facial_hair="none", bag="none", belt="no", scarf="no", gloves="no", apron="no", glasses="no", footwear="bare")
    held = [p for p in a["parts"] if p["material"] in ("metal", "wood", "gold") and p["bone"] == "forearm_r"]
    head = next(p for p in a["parts"] if p["name"].startswith("head_"))
    hp, hs = head["pos"], head["size"]
    B = a["bones"]
    m = M("x")
    def limb(b, child):
        e = B[child]["pos"]
        m.T(b, (0, 0, 0), e, .028, .022, "bone")
        m.E(b, e, (.038, .038, .038), "bone")
    for n in "lr":
        limb("thigh_" + n, "shin_" + n)
        limb("shin_" + n, "foot_" + n)
        limb("arm_" + n, "forearm_" + n)
        m.T("forearm_" + n, (0, 0, 0), (0, -.24, 0), .030, .024, "bone")
        m.E("forearm_" + n, (0, -.28, 0), (.045, .055, .035), "bone")
        m.B("foot_" + n, (0, -.03, .05), (.055, .028, .11), "bone", .02)
        m.E("arm_" + n, (0, 0, 0), (.065, .055, .055), "bone")
    neck_y = B["head"]["pos"][1]
    m.E("pelvis", (0, 0, 0), (.14, .075, .09), "bone")
    m.T("spine", (0, -.03, -.03), (0, neck_y + .06, -.03), .038, .032, "bone")
    for i, w in enumerate((.165, .175, .16, .13)):
        y = neck_y - .09 - i * .085
        m.B("spine", (0, y, .03), (w * .88, .012, .072), "bone", .01)
    m.B("spine", (0, neck_y - .03, 0), (.19, .025, .055), "bone", .02)
    m.B("spine", (0, neck_y - .21, .02), (.12, .19, .055), "nose", .02)   # hueco del tórax
    cx, cy, cz = hp
    rx, ry, rz = hs
    m.E("head", (cx, cy + ry * .12, cz), (rx * 1.04, ry * .9, rz), "bone")
    m.B("head", (cx, cy - ry * .72, cz + rz * .25), (rx * .62, ry * .24, rz * .62), "bone", .03)
    for s, _ in both():
        m.E("head", (s * rx * .40, cy - ry * .02, cz + rz * .90), (rx * .27, ry * .24, .030), "eye")
        m.E("head", (s * rx * .40, cy - ry * .02, cz + rz * .90 + .030), (.018, .018, .012), "eyecy")
    m.E("head", (0, cy - ry * .36, cz + rz * .95), (.018, .026, .02), "eye")
    for n, s in (("l", 1), ("r", -1)):   # piernas y brazos separados del tronco
        B["thigh_" + n]["pos"][0] *= 1.45
        a["bones"]["arm_" + n]["rot"] = [0, 0, s * 17]
    blade = [dict(p, material="rust") if p["material"] in ("metal", "gold") else p for p in held]
    a["parts"] = blade
    a.pop("pixel_details", None)
    a["materials"]["rust"] = {"ramp": MATS["rust"]}
    attach(a, m)
    return pose(a, ATK) if atk else a


def ghoul(cli, tmp, atk):
    a = persona(cli, tmp, 33, role="ninguno", held="none", top="tank", bottom="shorts", footwear="bare", hat="none",
                cloak="none", hair_style="bald", facial_hair="none", bag="none", belt="no", scarf="no", gloves="no",
                apron="no", glasses="no", build=0.0, muscle=0.0)
    a["materials"]["skin"] = {"ramp": MATS["ghoul"]}
    for k in ("shirt", "shirt2", "trim", "jacket"):
        if k in a["materials"]:
            a["materials"][k] = {"ramp": MATS["rag"]}
    a["materials"]["pants"] = {"ramp": MATS["rag"]}
    a.pop("pixel_details", None)
    a["materials"]["eyeyel"] = {"ramp": [FLAT["eyeyel"]], "keep": True}
    m = M("x")
    for n, s in (("l", 1), ("r", -1)):
        for dx in (-.035, 0, .035):
            m.T("forearm_" + n, (dx, -.29, .02), (dx * 1.6, -.37, .06), .010, .002, "tooth")
        m.T("head", (s * .10, .16, -.02), (s * .24, .25, -.05), .035, .003, "skin")
    m.MATS = None
    mouth = M("x")
    ex, ey, ez = face(a)
    for s, _ in both():
        mouth.E("head", (s * ex, ey, ez), (.030, .026, .022), "eyeyel")
    mouth.E("head", (0, ey - .10, ez), (.050, .022 if not atk else .045, .03), "mouth")
    for s, _ in both():
        mouth.T("head", (s * .025, ey - .085, ez + .02), (s * .025, ey - .12, ez + .025), .011, .002, "white")
    ex_parts = [p for p in m.parts if p["material"] != "skin"]
    skin_parts = [p for p in m.parts if p["material"] == "skin"]
    m.parts = ex_parts
    attach(a, m)
    a["parts"] += [dict(p, name="s" + p["name"]) for p in skin_parts]
    attach(a, mouth)
    idle = {"spine": [34, 0, 0], "head": [-28, 0, 0], "arm_l": [-22, 0, 10], "arm_r": [-28, 0, -10], "forearm_l": [-22, 0, 0],
            "forearm_r": [-18, 0, 0], "thigh_l": [-28, 0, 4], "shin_l": [46, 0, 0], "thigh_r": [-14, 0, -4], "shin_r": [32, 0, 0]}
    att = dict(idle, spine=[46, 0, 0], head=[-40, 0, 0], arm_l=[-118, 0, 20], arm_r=[-105, 0, -20], forearm_l=[-20, 0, 0], forearm_r=[-28, 0, 0])
    return pose(a, att if atk else idle)


def armor(cli, tmp, atk):
    a = persona(cli, tmp, 8, role="guardia", held="sword", cloak="long", hat="helmet", footwear="boots", gloves="yes",
                facial_hair="none", bag="none", scarf="no", build=1.0, muscle=1.0, shoulders=1.2, height=1.1,
                top="jacket", bottom="trousers", glasses="no")
    for k in list(a["materials"]):
        if k in ("skin", "hair"):
            a["materials"][k] = {"ramp": MATS["blightd"]}
        elif k in ("shirt", "pants", "jacket", "shoes", "gloves", "hat", "metal"):
            a["materials"][k] = {"ramp": MATS["plate"]}
        elif k in ("shirt2", "trim", "hat2") or k.startswith("cape") or k.startswith("cloak"):
            a["materials"][k] = {"ramp": MATS["cloth_dk"]}
        elif k in ("belt", "gold"):
            a["materials"][k] = {"ramp": MATS["rust"]}
    m = M("x")
    ex, ey, ez = face(a)
    a.pop("pixel_details", None)
    m.B("head", (0, ey - .025, ez * .6), (.135, .125, ez * .55), "plate", .05)      # yelmo cerrado
    m.B("head", (0, ey, ez * .62 + ez * .50), (.105, .020, .03), "nose", .008)      # visera
    for s, _ in both():
        m.E("head", (s * abs(ex), ey, ez * 1.18), (.028, .020, .02), "eyecy")
    for n, s in (("l", 1), ("r", -1)):
        m.E("arm_" + n, (s * .04, .02, 0), (.13, .10, .12), "plate")
        m.T("arm_" + n, (s * .09, .07, 0), (s * .18, .20, 0), .045, .003, "plate")
    attach(a, m)
    return pose(a, dict(ATK, arm_r=[-150, 0, -10])) if atk else a


# ------------------------------------------------------------------ catálogo
# (id, nombre, función(cli,tmp,atk), medida real, comportamiento, nivel)
def f(fn, *extra):
    return lambda cli, tmp, atk: fn(atk, *extra)


DIRS = [
    ("a", "A · Natural / realista", (104, 140, 78), [
        ("lobo", "Lobo", lambda c, t, k: quad("wolf", k), "0,78 m cruz · 1,3 m", "agresivo en manada, noche", 2),
        ("jabali", "Jabalí", lambda c, t, k: quad("boar", k), "0,82 m · 1,4 m", "neutral, embiste", 2),
        ("oso", "Oso pardo", lambda c, t, k: quad("bear", k), "1,22 m · de pie 2,4 m", "territorial", 4),
        ("vibora", "Víbora", f(snake), "1,0 m (grosor ampliado)", "pasiva; muerde si se pisa", 1),
        ("avispones", "Enjambre de avispones", f(hornets), "insecto de 4 cm, ampliado", "neutral, defiende el nido", 2),
        ("bandido", "Bandido", bandit, "1,7 m", "agresivo, roba", 3)]),
    ("b", "B · Folclore / fantasía suave", (116, 156, 104), [
        ("limo_bosque", "Limo de bosque", f(slime, "slg", "forest"), "0,4 m", "pasivo / neutral", 1),
        ("limo_nieve", "Limo de nieve", f(slime, "sls", "snow"), "0,4 m", "neutral, enfría", 1),
        ("limo_playa", "Limo de playa", f(slime, "slb", "beach"), "0,4 m", "pasivo, pegajoso", 1),
        ("hongo", "Hongo andante", f(mushroom), "1,1 m", "neutral, esporas", 2),
        ("fatuo", "Fuego fatuo", f(wisp), "0,3 m · flota a 1,1 m", "esquivo, desorienta", 2),
        ("golem", "Gólem de piedra", f(golem), "2,2 m", "duerme; neutral", 4),
        ("espiritu", "Espíritu del bosque", f(spirit), "2,1 m", "protector, reacciona a la tala", 5)]),
    ("c", "C · Oscuro / nocturno", (70, 82, 98), [
        ("esqueleto", "Esqueleto", skeleton, "1,7 m", "agresivo, noche y cuevas", 2),
        ("ghoul", "Ghoul", ghoul, "1,5 m encorvado", "agresivo, rápido", 3),
        ("arana", "Araña gigante", f(spider), "0,7 m · envergadura 2 m", "emboscada", 3),
        ("murcielagos", "Murciélagos", f(bats), "enverg. 1,2 m (líder)", "molestan, bandada", 1),
        ("armadura", "Armadura maldita", armor, "1,9 m", "guardián de ruinas", 4)]),
    ("d", "D · Mutada / corrupción", (108, 92, 112), [
        ("lobo_c", "Lobo corrupto", lambda c, t, k: quad("wolf", k, "crystal"), "0,8 m · 1,3 m", "agresivo, manada", 3),
        ("jabali_e", "Jabalí espino", lambda c, t, k: quad("boar", k, "thorn"), "0,9 m · 1,4 m", "embiste y pincha", 3),
        ("escarabajo", "Escarabajo de cristal", f(beetle), "0,7 m alto · 1,3 m", "neutral; blindado", 2),
        ("masa", "Masa de plaga", f(blob), "0,9 m · 1,4 m ancho", "lenta, contamina suelo", 3),
        ("arbol_c", "Árbol corrupto", f(ctree), "3,2 m", "fijo; foco de expansión", 5)]),
]


def render(cli, asset, tmp, tag):
    src = os.path.join(tmp, tag + ".json")
    json.dump(asset, open(src, "w"))
    d = os.path.join(tmp, tag)
    subprocess.run([cli, "render", src, "--scale", "real", "--res", "48", "--style", "pixel", "--dirs", "8", "--anim", "idle",
                    "--frames", "idle=1", "--no-tres", "--out", d], check=True, stdout=subprocess.DEVNULL, cwd=ROOT)
    return load(d)


def load(d):
    name = next(x for x in os.listdir(d) if x.endswith(".json"))
    j = json.load(open(os.path.join(d, name)))
    an = j["animations"]["idle"]
    sheet = Image.open(os.path.join(d, an["sheet"])).convert("RGBA")
    fw, fh = j["frame"]["width"], j["frame"]["height"]
    ax, ay = j["scale"]["anchor_px"]
    out = {}
    for v in VIEWS:
        r = an["rows"][v]
        im = sheet.crop((0, r * fh, fw, (r + 1) * fh))
        box = im.getbbox()
        # recorte: (imagen, x del ancla y del suelo relativos al recorte)
        out[v] = (im.crop(box), int(round(ax)) - box[0], int(round(ay)) - box[1])
    return out


def glow(spr, color, radius):
    """Halo por bandas (estilo píxel) para fuegos fatuos."""
    im, ax, ay = spr
    pad = radius * 2
    base = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2))
    mask = Image.new("L", base.size)
    mask.paste(im.getchannel("A").point(lambda a: 255 if a > 200 else 0), (pad, pad))
    from PIL import ImageFilter
    for k, al in ((radius, 45), (radius // 2, 80)):
        g = mask.filter(ImageFilter.MaxFilter(k * 2 + 1))
        layer = Image.new("RGBA", base.size, color + (0,))
        layer.putalpha(g.point(lambda a: al if a else 0))
        base.alpha_composite(layer)
    base.alpha_composite(im, (pad, pad))
    return base, ax + pad, ay + pad


def font(sz, bold=False):
    p = "/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if bold else "")
    return ImageFont.truetype(p, sz) if os.path.exists(p) else ImageFont.load_default(sz)


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


def scene(entries, bg, z, labels=True, minh=60, gap=8):
    """Alineación sobre rejilla de 1 m; entries = [(nombre, sprite)]. Devuelve imagen ya ampliada ×z."""
    fnt = font(12 if z < 4 else 16)
    widths = []
    for n, s in entries:
        tw = int(fnt.getlength(n) / z) + 2 if labels else 0
        widths.append(max(s[0].width, tw))
    W = sum(widths) + gap * (len(widths) + 1)
    up = max(minh, max(s[2] for _, s in entries)) + 6
    down = max(s[0].height - s[2] for _, s in entries) + 6
    img = Image.new("RGBA", (W, up + down), bg + (255,))
    d = ImageDraw.Draw(img)
    for x in range(0, W, PPM):
        d.line([(x, 0), (x, img.height)], fill=shade(bg, 1.12) + (255,))
    for y in range(up % PPM, img.height, PPM):
        d.line([(0, y), (W, y)], fill=shade(bg, 1.12) + (255,))
    xs, x = [], gap
    for (n, s), w in zip(entries, widths):
        ox = x + (w - s[0].width) // 2
        img.alpha_composite(s[0], (ox, up - s[2]))
        xs.append(x + w / 2)
        x += w + gap
    img = img.resize((img.width * z, img.height * z), Image.NEAREST)
    if labels:
        out = Image.new("RGBA", (img.width, img.height + 22), shade(bg, .55) + (255,))
        out.paste(img, (0, 0))
        d = ImageDraw.Draw(out)
        for (n, _), cx in zip(entries, xs):
            d.text((cx * z, img.height + 4), n, font=fnt, fill=(255, 255, 255), anchor="ma")
        return out
    return img


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", default="build/pixmotor-cli")
    a = ap.parse_args()
    cli = os.path.abspath(a.cli)
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        human = render(cli, persona(cli, tmp, 4, role="aldeano"), tmp, "human")
        d = os.path.join(tmp, "cow")
        subprocess.run([cli, "render", "cow", "--seed", "1", "--scale", "real", "--res", "48", "--style", "pixel", "--dirs", "8",
                        "--anim", "idle", "--param", "breed=holstein", "--no-tres", "--out", d], check=True,
                       stdout=subprocess.DEVNULL, cwd=ROOT)
        cow = load(d)
        lineups = []
        for key, title, bg, items in DIRS:
            data = []
            for eid, name, fn, size, beh, tier in items:
                spr = []
                for atk in (False, True):
                    s = render(cli, fn(cli, tmp, atk), tmp, "%s_%d" % (eid, atk))
                    if eid == "fatuo":
                        s = {v: glow(x, (150, 255, 230), 6) for v, x in s.items()}
                    spr.append(s)
                data.append((name, spr, size, beh, tier))
            sheet(key, title, bg, data, human, cow)
            line = [("Persona 1,75 m", human["down_right"]), ("Vaca", cow["right"])] + [(n, s[0]["down_right"]) for n, s, *_ in data]
            lineups.append((title, bg, line))
        overview(lineups)


def sheet(key, title, bg, data, human, cow):
    z, label_w = 4, 330
    cw = max(s[i][v][0].width for _, s, *_ in data for i in (0, 1) for v in VIEWS) + 6
    rows = []
    for name, spr, size, beh, tier in data:
        sprites = [spr[i][v] for i in (0, 1) for v in VIEWS]
        up = max(s[2] for s in sprites) + 4
        down = max(s[0].height - s[2] for s in sprites) + 4
        h = max((up + down) * z, 130)
        row = Image.new("RGBA", (label_w + cw * 6 * z + 12, h), bg + (255,))
        d = ImageDraw.Draw(row)
        d.rectangle([0, 0, label_w - 1, h], fill=shade(bg, .55) + (255,))
        d.text((14, 14), name, font=font(24, True), fill=(255, 255, 255))
        d.text((14, 50), size, font=font(16), fill=(232, 232, 232))
        d.text((14, 74), beh, font=font(16), fill=(232, 232, 232))
        d.text((14, 98), "Dificultad " + "■" * tier + "□" * (5 - tier), font=font(16), fill=(255, 220, 120))
        cells = Image.new("RGBA", (cw * 6, h // z), (0, 0, 0, 0))
        base = (h // z - (up + down)) // 2 + up
        for i, s in enumerate(sprites):
            cells.alpha_composite(s[0], (i * cw + (cw - s[0].width) // 2, base - s[2]))
        row.alpha_composite(cells.resize((cells.width * z, cells.height * z), Image.NEAREST), (label_w, 0))
        d.line([(label_w + cw * 3 * z, 0), (label_w + cw * 3 * z, h)], fill=shade(bg, .6) + (255,), width=4)
        d.line([(0, h - 1), (row.width, h - 1)], fill=shade(bg, .7) + (255,), width=2)
        rows.append(row)
    line = [("Persona 1,75 m", human["down_right"]), ("Vaca", cow["right"])] + [(n, s[0]["down_right"]) for n, s, *_ in data]
    ln = scene(line, bg, 4)
    W = max(rows[0].width, ln.width)
    H = 96 + sum(r.height for r in rows) + 44 + ln.height
    img = Image.new("RGBA", (W, H), shade(bg, .45) + (255,))
    d = ImageDraw.Draw(img)
    d.text((16, 10), "Dirección " + title, font=font(32, True), fill=(255, 255, 255))
    for i, t in enumerate(("REPOSO: frente", "3/4", "lado", "ATAQUE: frente", "3/4", "lado")):
        d.text((label_w + cw * z * i + cw * z / 2, 68), t, font=font(16, True), fill=(255, 255, 255), anchor="ma")
    y = 96
    for r in rows:
        img.alpha_composite(r, (0, y))
        y += r.height
    d.text((16, y + 12), "Escala comparada (rejilla de 1 m, 24 px/m, ×4)", font=font(20, True), fill=(255, 255, 255))
    img.alpha_composite(ln, ((W - ln.width) // 2, y + 44))
    img.convert("RGB").save(os.path.join(OUT, "direccion_%s.png" % key), optimize=True)


def overview(lineups):
    img = Image.new("RGB", (1920, 1080), (24, 24, 30))
    d = ImageDraw.Draw(img)
    d.text((960, 8), "Paradice · 4 direcciones de enemigos (escala real, rejilla de 1 m)", font=font(30, True), fill=(255, 255, 255), anchor="ma")
    top, ph = 52, (1080 - 52) // 4
    for i, (title, bg, line) in enumerate(lineups):
        y = top + i * ph
        d.rectangle([4, y + 2, 1915, y + ph - 3], fill=bg)
        short = [(n.replace("Enjambre de avispones", "Avispones").replace(" 1,75 m", ""), s) for n, s in line]
        sc = scene(short, bg, 2, minh=52, gap=26)
        band = ph - 6
        if sc.height > band:   # recorta por arriba (cielo vacío)
            sc = sc.crop((0, sc.height - band, sc.width, sc.height))
        x = 320 + (1590 - sc.width) // 2
        img.paste(sc.convert("RGB"), (max(300, x), y + ph - 3 - sc.height))
        words, lines = title.split(" "), [""]
        for w in words:
            if font(24, True).getlength(lines[-1] + " " + w) > 270:
                lines.append(w)
            else:
                lines[-1] = (lines[-1] + " " + w).strip()
        for j, t in enumerate(lines):
            d.text((20, y + 16 + j * 32), t, font=font(24, True), fill=(255, 255, 255))
    img.save(os.path.join(OUT, "resumen_1920x1080.png"), optimize=True)


if __name__ == "__main__":
    main()
