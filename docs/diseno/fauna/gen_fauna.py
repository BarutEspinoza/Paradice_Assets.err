#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Hojas animadas de la fauna de granja, el zorro y los objetos de vivero y mina.

Parte de los modelos aprobados del motor (export-asset con sus parámetros por defecto) y no toca su diseño:
- reposo, andar y comer salen de las animaciones del propio motor;
- dormir, enfermo (y comer del pato) son poses nuevas del mismo modelo, calculadas aquí y "horneadas" en
  los huesos (misma convención que el motor: euler Rz·Ry·Rx e IK de dos huesos);
- el zorro y los objetos son modelos propios de este archivo (aún sin aprobar).

Uso (desde cualquier carpeta): python3 docs/diseno/fauna/gen_fauna.py --cli <pixmotor-cli> [--review]
Escribe en sandbox/pack/animals/ (--out para otra carpeta). Con --review deja además la lámina y los GIF junto
a este archivo. Requiere Pillow.
"""
import argparse, copy, json, math, os, shutil, subprocess, tempfile
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
PPM = 24
DIRS = ("down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left")
OPTS = ["--scale", "real", "--res", "48", "--style", "pixel", "--dirs", "8", "--no-tres", "--jobs", "1"]
N = 8                                    # fotogramas por animación
PX = 1.0 / PPM


# ------------------------------------------------------------------ especies
# kind: (título, arquetipo, parámetros del adulto, parámetros de la cría o None)
SPECIES = {
    "vaca": ("Vaca", "cow", {"kind": "cow", "breed": "holstein"},
             ("calf", {"sex": "hembra", "age": "cria", "breed": "holstein"})),
    "buey": ("Buey", "cow", {"kind": "ox", "breed": "brown"},
             ("calf", {"sex": "macho", "age": "cria", "breed": "brown"})),
    "caballo": ("Caballo", "horse", {"kind": "mare", "breed": "bay"}, ("horse", {"kind": "foal", "breed": "bay"})),
    "cerdo": ("Cerdo", "swine", {"age": "adulto"}, ("swine", {"age": "cria"})),
    "oveja": ("Oveja", "sheep", {"age": "adulto"}, ("sheep", {"age": "cria"})),
    "cabra": ("Cabra", "goat", {"age": "adulto"}, ("goat", {"age": "cria"})),
    "gallina": ("Gallina", "chicken", {"kind": "hen"}, ("chicken", {"kind": "chick"})),
    "pato": ("Pato", "duck", {"kind": "drake"}, ("duck", {"kind": "duckling"})),
    "conejo": ("Conejo", "rabbit", {"kind": "doe"}, ("rabbit", {"kind": "kit"})),
    "zorro": ("Zorro", None, {}, None),
}
# animación del motor para «comer» según el animador
EAT = {"cattle": "graze", "farm": "graze", "horse": "graze", "chicken": "peck", "rabbit": "eat"}


# ------------------------------------------------------------------ cinemática (como en el motor)
def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def mat_vec(m, v):
    return [sum(m[i][k] * v[k] for k in range(3)) for i in range(3)]


def euler(deg):
    x, y, z = (math.radians(d) for d in deg)
    rx = [[1, 0, 0], [0, math.cos(x), -math.sin(x)], [0, math.sin(x), math.cos(x)]]
    ry = [[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]]
    rz = [[math.cos(z), -math.sin(z), 0], [math.sin(z), math.cos(z), 0], [0, 0, 1]]
    return mat_mul(mat_mul(rz, ry), rx)


class Pose:
    def __init__(self, asset):
        self.a = asset
        self.rot, self.off = {}, {}

    def r(self, bone, x=0.0, y=0.0, z=0.0):
        if bone in self.a["bones"]:
            v = self.rot.setdefault(bone, [0, 0, 0])
            v[0] += x
            v[1] += y
            v[2] += z

    def o(self, bone, x=0.0, y=0.0, z=0.0):
        v = self.off.setdefault(bone, [0, 0, 0])
        v[0] += x
        v[1] += y
        v[2] += z

    def fk(self):
        out = {}
        for n, b in self.a["bones"].items():
            t = [p + q for p, q in zip(b.get("pos", [0, 0, 0]), self.off.get(n, [0, 0, 0]))]
            rm = mat_mul(euler(b.get("rot", [0, 0, 0])), euler(self.rot.get(n, [0, 0, 0])))
            if b.get("parent") is None:
                out[n] = (rm, t)
            else:
                pr, pt = out[b["parent"]]
                out[n] = (mat_mul(pr, rm), [p + q for p, q in zip(mat_vec(pr, t), pt)])
        return out

    def bake(self):
        """Asset estático con la pose puesta en los huesos."""
        a = copy.deepcopy(self.a)
        for n, b in a["bones"].items():
            if n in self.off:
                b["pos"] = [p + q for p, q in zip(b.get("pos", [0, 0, 0]), self.off[n])]
            if n in self.rot:
                assert not any(b.get("rot", [0, 0, 0]))
                b["rot"] = self.rot[n]
        a["animator"] = {"type": "static"}
        return a


def part_low(p, fk):
    """Punto más bajo de una parte (y del mundo)."""
    r, t = fk[p["bone"]]

    def world(v):
        return mat_vec(r, v)[1] + t[1]

    if "from" in p:
        rad = (p.get("radius", .05), p.get("radius2", p.get("radius", .05)))
        return min(world(p["from"]) - rad[0], world(p["to"]) - rad[1])
    m = mat_mul(r, euler(p.get("rot", [0, 0, 0])))
    return world(p.get("pos", [0, 0, 0])) - math.hypot(*[m[1][j] * p["size"][j] for j in range(3)])


def lowest(pose, pred):
    fk = pose.fk()
    return min(part_low(p, fk) for p in pose.a["parts"] if pred(p))


def on_tips(pose, sink=0.0):
    """Animales de corral: asienta el punto de apoyo más bajo en el suelo (como Corral::ground)."""
    fk = pose.fk()
    lo = min(mat_vec(fk[t["bone"]][0], t["p"])[1] + fk[t["bone"]][1][1] for t in pose.a["animator"]["tips"])
    pose.o("body", 0, -lo - sink, 0)


def plant_legs(pose, spread=0.0):
    """IK de dos huesos: deja cada tobillo en su apoyo de reposo."""
    rest = Pose(pose.a).fk()
    fk = pose.fk()
    for leg in pose.a["animator"]["legs"]:
        up, lo, ft = leg["upper"], leg["lower"], leg["foot"]
        br, bt = fk[pose.a["bones"][up]["parent"]]
        hip = [p + q for p, q in zip(mat_vec(br, pose.a["bones"][up]["pos"]), bt)]
        ap = math.atan2(br[2][1], br[1][1])
        ty, tz = rest[ft][1][1], rest[ft][1][2]
        tz += spread if leg["name"] == "lf" else 0.0
        l1 = math.hypot(*pose.a["bones"][lo]["pos"])
        l2 = math.hypot(*pose.a["bones"][ft]["pos"])
        dy, dz = ty - hip[1], tz - hip[2]
        d = min(max(math.hypot(dy, dz), abs(l1 - l2) + 1e-4), (l1 + l2) * .9995)
        A = math.acos(max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))))
        a1 = math.atan2(-dz, -dy) - (-1.0 if leg["front"] else 1.0) * A
        ky, kz = hip[1] - l1 * math.cos(a1), hip[2] - l1 * math.sin(a1)
        a2 = math.atan2(-(tz - kz), -(ty - ky))
        pose.rot[up] = [math.degrees(a1 - ap), 0, 0]
        pose.rot[lo] = [math.degrees(a2 - a1), 0, 0]
        pose.rot[ft] = [-math.degrees(a2), 0, 0]


HEAD_BONES = ("head", "jaw", "beak", "nose")


def lower_head(pose, height, face, limit=85, yaw=0.0):
    """Baja el cuello de grado en grado hasta que lo más bajo de la cabeza queda a `height` m."""
    for neck in range(0, limit + 1, 2):
        pose.rot["neck"] = [neck, yaw, 0]
        pose.rot["head"] = [face - neck, yaw * .5, 0]
        if lowest(pose, lambda p: p["bone"] in HEAD_BONES) <= height:
            break


def eyes(asset, k):
    """k = 0: cerrados (sin ojo oscuro); 0..1: entornados."""
    out = []
    for p in asset["parts"]:
        if p["name"].startswith("eye_"):
            if k <= 0:
                continue
            p = dict(p, size=[p["size"][0], p["size"][1] * k, p["size"][2]])
        out.append(p)
    return dict(asset, parts=out)


# ------------------------------------------------------------------ poses nuevas
def is_body(p):
    return p["bone"] == "body"


def sleep_frames(a, fam):
    out = []
    for i in range(N):
        br = .5 - .5 * math.cos(math.tau * i / N)
        p = Pose(a)
        b = a
        if fam in ("cattle", "farm", "horse"):        # echado, patas dobladas, cabeza apoyada a un lado
            angles = {"cattle": ((-68, 156, -88), (-82, 150, -68), 14), "farm": ((-74, 160, -86), (-80, 148, -68), 16),
                      "horse": ((-76, 162, -86), (-82, 150, -70), 16)}[fam]
            for leg in a["animator"]["legs"]:
                up, lo, ft = angles[0] if leg["front"] else angles[1]
                side = 1.0 if leg["name"][0] == "l" else -1.0
                p.r(leg["upper"], up, 0, side * angles[2])
                p.r(leg["lower"], lo)
                p.r(leg["foot"], ft)
            p.o("body", 0, -lowest(p, is_body) - .015, 0)
            lower_head(p, .04, 14, yaw=16)
            p.o("body", 0, .5 * PX * br, 0)
            p.o("head", 0, .5 * PX * br, 0)
            p.r("ear_l", -14, 0, 16)
            p.r("ear_r", -14, 0, -16)
            if a["name"] == "zorro":                   # enroscado: la cola rodea el cuerpo
                p.r("tail", 0, -105)
                p.r("tail2", 0, -60)
            elif fam != "farm":                        # la cola larga se tiende por el suelo hacia atrás
                p.r("tail", 36, 62)
                p.r("tail2", 22, 55)
        elif fam == "rabbit":                          # ovillo del motor, orejas pegadas al lomo
            k = a["animator"]["k"]
            for s in ("l", "r"):
                p.r("fore_" + s, -86)
                p.r("hind_" + s, -6)
                p.r("ear_" + s, -62)
            p.r("head", 16)
            p.o("head", 0, -.04 * k, -.025 * k)
            on_tips(p)
            p.o("body", 0, -.012 * k + .4 * PX * br, 0)
        else:                                          # aves: echadas, cabeza vuelta sobre el lomo
            k = a["animator"]["k"]
            legs = ("leg_", "toe_", "web_", "thighm_", "foot_")
            b = dict(a, parts=[q for q in a["parts"] if not q["name"].startswith(legs)])
            p.a = b
            if fam == "chicken":
                p.r("neck", -30)
                p.o("neck", 0, -.035 * k, -.02 * k)
            else:
                p.r("neck", -34)
                p.o("neck", 0, -.04 * k, -.03 * k)
            p.r("head", 22, 140)
            p.r("wing_l", 0, 0, 6 + 3 * br)
            p.r("wing_r", 0, 0, -6 - 3 * br)
            p.r("tail", 12)
            p.o("body", 0, -lowest(p, is_body) - .01 + .4 * PX * br, 0)
        out.append(eyes(p.bake(), 0))
    return out


def sick_frames(a, fam):
    shiver = (0, 0, 1, -1, 1, 0, 0, 0)
    out = []
    for i in range(N):
        br = .5 - .5 * math.cos(math.tau * i / N)
        sway = math.sin(math.tau * i / N)
        p = Pose(a)
        if fam in ("cattle", "farm", "horse"):        # vencido: patas flojas, cabeza colgando, orejas y cola caídas
            legs = a["animator"]["legs"]
            fk = p.fk()
            leg = math.hypot(*a["bones"][legs[0]["lower"]]["pos"]) + math.hypot(*a["bones"][legs[0]["foot"]]["pos"])
            shoulder = fk["body"][1][1]
            p.o("body", shiver[i] * .5 * PX, -.14 * leg + .5 * PX * br, 0)
            p.r("body", 4, 0, 1.5 * sway)
            lower_head(p, .46 * shoulder, 46 + 3 * sway, limit=76, yaw=9 * sway)
            plant_legs(p, spread=.10 * leg)
            back = -30 if fam == "horse" else -12
            p.r("ear_l", back, 0, 34)
            p.r("ear_r", back, 0, -34)
            p.r("tail", -8 if fam == "horse" else 0)
        elif fam == "rabbit":
            k = a["animator"]["k"]
            for s, sg in (("l", 1), ("r", -1)):
                p.r("fore_" + s, -34)
                p.r("ear_" + s, -48, 0, sg * 38)
            p.r("body", 6)
            p.r("head", 26, 8 * sway)
            p.o("head", 0, -.05 * k, -.01 * k)
            on_tips(p)
            p.o("body", shiver[i] * .6 * PX, .4 * PX * br, 0)
        else:                                          # aves: alicaídas, cuello hundido, cola baja
            k = a["animator"]["k"]
            p.r("body", -4, 0, 4 * sway)
            p.r("thigh_l", 4)
            p.r("thigh_r", 4)
            p.r("neck", 14 + 4 * br)
            p.o("neck", 0, -.055 * k, -.045 * k)
            p.r("head", 30, 16 * sway)
            p.r("wing_l", 30, 0, 26)
            p.r("wing_r", 30, 0, -26)
            p.r("tail", -44)
            on_tips(p, sink=.015 * k)
            p.o("body", shiver[i] * .6 * PX, .4 * PX * br, 0)
        out.append(eyes(p.bake(), .4))
    return out


def duck_eat_frames(a):
    out = []
    for i, d in enumerate((.75, 1.0, .55, 1.0, .6, .9, .2, .1)):
        p = Pose(a)
        pitch = 16 + 24 * d
        p.r("body", pitch)
        p.r("thigh_l", -pitch)
        p.r("thigh_r", -pitch)
        p.r("neck", 16 + 74 * d)
        p.r("head", -8 - 40 * d)
        p.r("beak", 16 if i in (2, 4) else 0)
        p.r("tail", -8 * d, 12 * math.sin(math.tau * i / N))
        on_tips(p)
        out.append(p.bake())
    return out


# ------------------------------------------------------------------ modelos propios
def ell(name, bone, pos, size, mat, rot=None):
    p = dict(name=name, bone=bone, shape="ellipsoid", pos=list(pos), size=list(size), material=mat)
    if rot:
        p["rot"] = list(rot)
    return p


def tap(name, bone, a, b, r0, r1, mat):
    return {"name": name, "bone": bone, "shape": "taper", "from": list(a), "to": list(b), "radius": r0, "radius2": r1,
            "material": mat}


def box(name, bone, pos, size, mat, rnd=.02, rot=None):
    p = dict(name=name, bone=bone, shape="box", pos=list(pos), size=list(size), round=rnd, material=mat)
    if rot:
        p["rot"] = list(rot)
    return p


def mats(**ramps):
    out = {k: {"ramp": v.split()} for k, v in ramps.items()}
    out["eye"] = {"ramp": "eye", "keep": True}
    return out


def fox():
    """Zorro a escala real: lomo 0,4 m, cuerpo 0,7 m más la cola. Esqueleto y animador de la fauna de granja."""
    ah, l1, l2, hip = .03, .13, .12, .28
    bones = {"root": {"parent": None}}

    def bone(n, parent, x, y, z):
        bones[n] = {"parent": parent, "pos": [x, y, z]}

    bone("body", "root", 0, hip, 0)
    bone("neck", "body", 0, .08, .20)
    bone("head", "neck", 0, .09, .09)
    bone("jaw", "head", 0, -.04, .05)
    bone("ear_l", "head", .058, .065, -.005)
    bone("ear_r", "head", -.058, .065, -.005)
    bone("tail", "body", 0, .06, -.24)
    bone("tail2", "tail", 0, -.07, -.17)
    parts = [
        ell("barrel", "body", (0, .035, -.02), (.105, .11, .25), "coat"),
        ell("chest", "body", (0, .035, .14), (.10, .125, .13), "coat"),
        ell("haunch", "body", (0, .045, -.17), (.11, .115, .12), "coat"),
        ell("bib", "body", (0, .0, .20), (.075, .10, .085), "white"),
        ell("belly", "body", (0, -.045, .02), (.07, .05, .18), "white"),
        tap("neck", "neck", (0, -.04, -.05), (0, .08, .08), .085, .065, "coat"),
        tap("throat", "neck", (0, -.06, -.01), (0, .05, .11), .055, .040, "white"),
        ell("skull", "head", (0, .01, .02), (.095, .08, .085), "coat"),
        tap("face", "head", (0, -.005, .06), (0, -.035, .19), .052, .018, "coat"),
        tap("chin", "jaw", (0, -.005, .0), (0, -.008, .12), .032, .012, "white"),
        ell("nosetip", "head", (0, -.03, .20), (.024, .022, .022), "eye"),
    ]
    for sg, s in ((1, "l"), (-1, "r")):
        parts += [
            ell("cheek_" + s, "head", (sg * .06, -.03, .045), (.045, .038, .05), "white"),
            ell("eye_" + s, "head", (sg * .066, .018, .082), (.015, .018, .016), "eye"),
            tap("ear_" + s, "ear_" + s, (0, -.01, 0), (sg * .035, .125, -.01), .048, .012, "coat"),
            tap("eartip_" + s, "ear_" + s, (sg * .024, .082, -.007), (sg * .038, .135, -.011), .026, .010, "sock"),
        ]
    legs = []
    for n, x, front in (("lf", 1, True), ("rf", -1, True), ("lh", 1, False), ("rh", -1, False)):
        up, lo, ft = n + "_up", n + "_lo", n + "_ft"
        bone(up, "body", x * .062, 0, .15 if front else -.17)
        bone(lo, up, 0, -l1, 0)
        bone(ft, lo, 0, -l2, 0)
        if not front:
            parts.append(ell(n + "_thigh", up, (x * .008, -.015, .008), (.048, .09, .075), "coat"))
        parts += [tap(up, up, (0, .02, 0), (0, -l1, 0), .042, .027, "coat"),
                  tap(lo, lo, (0, 0, 0), (0, -l2 + .01, 0), .027, .022, "sock"),
                  ell(ft, ft, (0, -.008, .016), (.029, .024, .042), "sock")]
        legs.append({"name": n, "upper": up, "lower": lo, "foot": ft, "front": front})
    parts += [
        tap("tail", "tail", (0, 0, .02), (0, -.07, -.17), .038, .065, "coat"),
        tap("tail2", "tail2", (0, 0, 0), (0, -.02, -.12), .065, .048, "coat"),
        tap("tailtip", "tail2", (0, -.022, -.13), (0, -.015, -.21), .048, .014, "white"),
    ]
    an = {"type": "farm", "body": "body", "head": "head", "neck": "neck", "jaw": "jaw", "tail": "tail", "tail2": "tail2",
          "ear_l": "ear_l", "ear_r": "ear_r", "legs": legs, "muzzle_y": -.06, "muzzle_z": .18, "belly": -.075,
          "stride_k": 1.05, "walk_fps": 11, "run_fps": 16, "graze_bend": .14, "young": False, "mother_speed": 1.0}
    return {"name": "zorro", "fit": .9, "bones": bones, "parts": parts,
            "materials": mats(coat="#70260c #a8440f #dc6a1e #f89c40", white="#8e8490 #c2b8bc #e8e0d8 #fcf6ea",
                              sock="#1e1014 #321e1c #482e26 #604236"),
            "shadow": {"rx": .13, "rz": .34}, "animator": an}


PROP_MATS = dict(wood="#4a2c16 #6e4422 #98632f #bc8a4a", dwood="#2c1a10 #46291a #5e3a22 #7a5030",
                 iron="#1e2028 #383c48 #565c6a #848c9a", ore="#2c2830 #4a444c #6c6468 #948a88",
                 gold="#7a5410 #b48018 #e4b028 #fcdc6c", dirt="#3c2818 #5c4026 #7e5c36 #a07c4c")


def prop(name, parts, shadow, bones=None):
    return {"name": name, "fit": 3.0, "bones": bones or {"root": {"parent": None}}, "parts": parts,
            "materials": mats(**PROP_MATS), "shadow": shadow, "animator": {"type": "static"}}


def rocks(prefix, bone, cx, cy, cz, rx, rz, h, n, seed):
    """Montón de piedras determinista (espiral), con alguna veta dorada."""
    out = []
    for i in range(n):
        t = (i + .5) / n
        ang, rad = i * 2.399963 + seed, math.sqrt(t)
        s = .085 + .035 * ((i * 7 + seed) % 5) / 4
        y = cy + h * (1 - rad) + s * .4
        out.append(ell("%s%d" % (prefix, i), bone, (cx + math.cos(ang) * rad * rx, y, cz + math.sin(ang) * rad * rz),
                       (s, s * .8, s), "gold" if i % 6 == 2 else "ore", (0, i * 37 % 90, i * 23 % 30 - 15)))
    return out


def cart(full):
    """Vagón de mina: caja de tablas con herrajes sobre cuatro ruedas."""
    parts = [box("floor", "root", (0, .27, 0), (.34, .04, .50), "dwood")]
    for sg, s in ((1, "l"), (-1, "r")):
        parts += [box("side_" + s, "root", (sg * .36, .52, 0), (.035, .23, .52), "wood", rot=(0, 0, -sg * 8)),
                  box("rim_" + s, "root", (sg * .395, .75, 0), (.045, .035, .56), "iron"),
                  box("end_" + s, "root", (0, .52, sg * .51), (.36, .23, .035), "wood"),
                  box("endrim_" + s, "root", (0, .75, sg * .52), (.41, .035, .045), "iron"),
                  box("strap_" + s, "root", (0, .50, sg * .55), (.05, .24, .012), "iron")]
        for z, f in ((.30, "f"), (-.30, "b")):
            parts += [tap("wheel_%s%s" % (s, f), "root", (sg * .34, .14, z), (sg * .42, .14, z), .14, .14, "iron"),
                      ell("hub_%s%s" % (s, f), "root", (sg * .44, .14, z), (.03, .045, .045), "gold")]
    if full:
        parts.append(ell("heap", "root", (0, .68, 0), (.32, .14, .46), "ore"))
        parts += rocks("r", "root", 0, .72, 0, .27, .40, .20, 22, 1)
    return prop("vagon", parts, {"rx": .46, "rz": .62})


def heap(size):
    r, h, n = ((.34, .20, 9), (.55, .38, 24), (.80, .62, 48))[size]
    parts = [ell("base", "root", (0, .02, 0), (r * .85, h * .75, r * .80), "ore")]
    parts += rocks("r", "root", 0, .02, 0, r, r * .9, h * .9, n, 3 + size)
    return prop("monton", parts, {"rx": r * 1.05, "rz": r * .95})


def winch(turn):
    """Máquina del vivero: malacate de madera; el animal empuja la punta del brazo (radio 2 m) y lo hace girar."""
    bones = {"root": {"parent": None}, "spin": {"parent": "root", "pos": [0, 0, 0], "rot": [0, turn, 0]}}
    def cyl(name, bone, y0, y1, r, mat):      # cilindro de tapas planas (el «taper» las redondea)
        return dict(tap(name, bone, (0, y0, 0), (0, y1, 0), r, r, mat), shape="cylinder")

    parts = [cyl("plinth", "root", .0, .09, .62, "ore"), cyl("step", "root", .09, .17, .46, "iron"),
             cyl("drum", "spin", .17, .78, .30, "wood"), cyl("band_lo", "spin", .24, .32, .32, "iron"),
             cyl("band_hi", "spin", .62, .70, .32, "iron"), cyl("top", "spin", .78, .84, .36, "dwood"),
             tap("post", "spin", (0, .80, 0), (0, 1.18, 0), .12, .10, "wood"),
             ell("cap", "spin", (0, 1.23, 0), (.13, .08, .13), "iron"),
             tap("beam", "spin", (0, .92, -.45), (0, .92, 2.0), .095, .075, "wood"),
             tap("brace", "spin", (0, .76, .30), (0, .90, .85), .05, .05, "dwood"),
             tap("weight", "spin", (0, .92, -.56), (0, .92, -.40), .13, .13, "iron"),
             tap("hitch", "spin", (0, .92, 1.96), (0, .58, 2.02), .030, .030, "iron"),
             tap("swingle", "spin", (-.30, .58, 2.02), (.30, .58, 2.02), .045, .045, "dwood")]
    a = prop("vivero", parts, {"rx": .55, "rz": .55}, bones)
    del a["shadow"]
    return a


# ------------------------------------------------------------------ render
def run(cli, args):
    subprocess.run([cli] + args, check=True, stdout=subprocess.DEVNULL, cwd=ROOT)


def render(cli, target, tmp, tag, anims="idle", extra=(), vivid=True):
    """target: asset (dict) o nombre de arquetipo. Devuelve (meta, {anim: [fotograma: {dir: (img, ax, ay)}]})."""
    if isinstance(target, dict):
        src = os.path.join(tmp, tag + ".json")
        with open(src, "w") as fh:
            json.dump(target, fh)
    else:
        src = target
    d = os.path.join(tmp, tag)
    run(cli, ["render", src] + OPTS + ["--anim", anims, "--out", d] + (["--grade", "vivid"] if vivid else []) + list(extra))
    with open(os.path.join(d, next(x for x in os.listdir(d) if x.endswith(".json")))) as fh:
        meta = json.load(fh)
    fw, fh_ = meta["frame"]["width"], meta["frame"]["height"]
    ax, ay = (int(round(v)) for v in meta["scale"]["anchor_px"])
    out = {}
    for name, an in meta["animations"].items():
        sheet = Image.open(os.path.join(d, an["sheet"])).convert("RGBA")
        row = {v: an["rows"][v] - an["combined_row_start"] for v in DIRS}     # «rows» es de la hoja combinada
        out[name] = [{v: (sheet.crop((i * fw, row[v] * fh_, (i + 1) * fw, (row[v] + 1) * fh_)), ax, ay) for v in DIRS}
                     for i in range(an["frames"])]
    return meta, out


def params(p):
    return [x for k, v in p.items() for x in ("--param", "%s=%s" % (k, v))]


def load_asset(cli, tmp, tag, arch, p):
    if arch is None:
        return fox()
    path = os.path.join(tmp, tag + "_asset.json")
    run(cli, ["export-asset", arch, "--out", path] + params(p))
    with open(path) as fh:
        a = json.load(fh)
    if arch == "cow":   # el motor ajusta la vaca a su alto real y el asset exportado no lo trae: se toma del motor
        meta, _ = render(cli, "cow", tmp, tag + "_ref")
        a["real_scale"] = meta["view"]["pixels_per_unit"] / PPM
    return a


def family(a):
    an = a["animator"]
    return an["species"] if an["type"] == "corral" else an["type"]


def build_animal(cli, tmp, sid, arch, p):
    a = load_asset(cli, tmp, sid, arch, p)
    fam = family(a)
    eat = EAT.get(fam)
    meta, got = render(cli, a, tmp, sid + "_engine", ",".join(["idle", "walk"] + ([eat] if eat else [])))
    info = meta["animations"]
    walk = info["walk"]
    cycle = walk["stride_px"]                 # suelo que recorre el cuerpo en un ciclo: el pie apoyado no patina
    step = [round(cycle * (i + 1) / walk["frames"]) - round(cycle * i / walk["frames"]) for i in range(walk["frames"])]
    anims = {"reposo": dict(frames=got["idle"], fps=info["idle"]["fps"]),
             "andar": dict(frames=got["walk"], fps=walk["fps"], avance=step,
                           events=sorted({(e["frame"], "pisada") for e in walk["events"]}))}
    custom = {"dormir": (sleep_frames(a, fam), 3), "enfermo": (sick_frames(a, fam), 4)}
    if fam == "duck":
        custom["comer"] = (duck_eat_frames(a), 8)
    else:
        anims["comer"] = dict(frames=got[eat], fps=info[eat]["fps"])
    for name, (assets, fps) in custom.items():
        frames = [render(cli, x, tmp, "%s_%s_%d" % (sid, name, i))[1]["idle"][0] for i, x in enumerate(assets)]
        anims[name] = dict(frames=frames, fps=fps)
    return {k: anims[k] for k in ("reposo", "andar", "comer", "dormir", "enfermo")}


def build_props(cli, tmp):
    one = lambda a, tag: render(cli, a, tmp, tag)[1]["idle"][0]
    return {
        "vagon": {"vacio": dict(frames=[one(cart(False), "cart0")], fps=1),
                  "lleno": dict(frames=[one(cart(True), "cart1")], fps=1)},
        "monton": {"crece": dict(frames=[one(heap(i), "heap%d" % i) for i in range(3)], fps=1, loop=False)},
        "vivero": {"quieto": dict(frames=[one(winch(0), "winch_q")], fps=1),
                   "girar": dict(frames=[one(winch(45 * i), "winch%d" % i) for i in range(N)], fps=4)},
    }


# ------------------------------------------------------------------ hojas y anim.json
def pack_entry(out, sid, anims):
    """Cuadro y ancla comunes a todas las animaciones de la especie; una hoja PNG por animación."""
    left = up = down = 0
    for a in anims.values():
        for fr in a["frames"]:
            for im, ax, ay in fr.values():
                x0, y0, x1, y1 = im.getbbox()
                left, up, down = max(left, ax - x0, x1 - ax), max(up, ay - y0), max(down, y1 - ay)
    w, h, anchor = 2 * (left + 1), up + down + 2, (left + 1, up + 1)
    os.makedirs(os.path.join(out, sid), exist_ok=True)
    entry = {"cuadro": [w, h], "ancla": list(anchor), "animaciones": {}}
    for name, a in anims.items():
        sheet = Image.new("RGBA", (w * len(a["frames"]), h * 8))
        for i, fr in enumerate(a["frames"]):
            for r, v in enumerate(DIRS):
                im, ax, ay = fr[v]
                box_ = im.getbbox()
                sheet.paste(im.crop(box_), (i * w + anchor[0] - ax + box_[0], r * h + anchor[1] - ay + box_[1]))
        sheet.save(os.path.join(out, sid, name + ".png"), optimize=True)
        a["sheet"] = sheet
        e = {"hoja": "%s/%s.png" % (sid, name), "fotogramas": len(a["frames"]), "fps": a["fps"],
             "bucle": a.get("loop", True),
             "eventos": [{"fotograma": f, "t_s": round(f / a["fps"], 3), "nombre": n} for f, n in a.get("events", [])]}
        if "avance" in a:
            e["avance_px"] = a["avance"]
            e["velocidad_m_s"] = round(sum(a["avance"]) / PPM * a["fps"] / len(a["avance"]), 3)
        entry["animaciones"][name] = e
    return entry


def write_json(path, entries, objects):
    data = {"version": 1, "px_por_m": PPM, "filas": list(DIRS),
            "render": "--scale real --res 48 --style pixel --grade vivid",
            "nota": "Las rutas de «hoja» parten de pack/animals/. avance_px: píxeles que el juego mueve al animal (hacia "
                    "donde mira) al entrar en cada fotograma. monton/crece: un fotograma por tamaño. vivero/girar: un "
                    "fotograma por cada 45° del brazo (radio 2 m, fila 0).",
            "especies": entries}
    if objects:
        data["objetos"] = objects
    with open(path, "w") as fh:
        json.dump(data, fh, ensure_ascii=False, indent=1)
        fh.write("\n")


# ------------------------------------------------------------------ revisión
BG = (104, 140, 78)
INK = (255, 255, 255)


def font(n):
    try:
        return ImageFont.truetype("DejaVuSans-Bold.ttf", n)
    except OSError:
        return ImageFont.load_default(n)


def cell_of(entry, sheet, i, view):
    w, h = entry["cuadro"]
    r = DIRS.index(view)
    return sheet.crop((i * w, r * h, (i + 1) * w, (r + 1) * h))


def make_gif(sid, title, rows, path):
    """rows: [(etiqueta, dirección, entry, anims)]; columnas = las cinco animaciones. Suelo que corre al andar."""
    names = ("reposo", "andar", "comer", "dormir", "enfermo")
    cw = max(34, max(r[2]["cuadro"][0] for r in rows) + 4)
    head, scale = 12, 3
    heights = [r[2]["cuadro"][1] for r in rows]
    frames, dist, last = [], [0.0] * len(rows), [-1] * len(rows)
    for tick in range(80):
        t = tick * .05
        img = Image.new("RGBA", (cw * len(names), head + sum(heights)), BG + (255,))
        y = head
        for k, (_, view, entry, anims) in enumerate(rows):
            w, h = entry["cuadro"]
            walk = anims["andar"]
            i_walk = int(t * walk["fps"] + 1e-6)
            while last[k] < i_walk:
                last[k] += 1
                dist[k] += walk["avance"][last[k] % len(walk["avance"])]
            ang = math.radians(DIRS.index(view) * 45)
            vx, vy = math.sin(ang), math.cos(ang) * math.sin(math.radians(40))
            for c, name in enumerate(names):
                a = anims[name]
                cell = Image.new("RGBA", (cw, h), BG + (255,))
                d = ImageDraw.Draw(cell)
                move = dist[k] if name == "andar" else 0.0
                for gx in range(-1, cw // 12 + 2):
                    for gy in range(-1, h // 8 + 2):
                        x = int(gx * 12 + (-move * vx) % 12 + (gy % 2) * 6)
                        yy = int(gy * 8 + (-move * vy) % 8)
                        d.point([(x, yy), (x + 1, yy)], fill=(92, 124, 68, 255))
                i = int(t * a["fps"] + 1e-6) % len(a["frames"])
                cell.alpha_composite(cell_of(entry, a["sheet"], i, view), ((cw - w) // 2, 0))
                img.paste(cell, (c * cw, y))
            y += h
        img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
        d = ImageDraw.Draw(img)
        d.rectangle([0, 0, img.width, head * scale - 1], fill=(52, 70, 40, 255))
        for c, name in enumerate(names):
            d.text((c * cw * scale + 6, 11), name, font=font(13), fill=INK)
        frames.append(img.convert("RGB"))
    strip = Image.new("RGB", (frames[0].width, frames[0].height * len(frames[::5])))
    for j, f in enumerate(frames[::5]):
        strip.paste(f, (0, j * f.height))
    pal = strip.quantize(colors=255, dither=Image.Dither.NONE)
    q = [f.quantize(palette=pal, dither=Image.Dither.NONE) for f in frames]
    q[0].save(path, save_all=True, append_images=q[1:], duration=50, loop=0, optimize=True)


def place(img_tuple, entry):
    im, ax, ay = img_tuple
    cell = Image.new("RGBA", tuple(entry["cuadro"]))
    b = im.getbbox()
    cell.paste(im.crop(b), (entry["ancla"][0] - ax + b[0], entry["ancla"][1] - ay + b[1]))
    return cell


def comparison(cli, tmp, rows_in, path):
    """Aprobado (arquetipo tal cual), aprobado con color vívido y fotograma 0 del reposo de la hoja."""
    views, z = ("down", "down_right", "right"), 4
    rows, report = [], {}
    cw = max(r[3]["cuadro"][0] for r in rows_in) + 2
    for sid, title, (arch, p), entry, anims in rows_in:
        h = entry["cuadro"][1]
        row = Image.new("RGBA", (cw * 9, h), BG + (255,))
        cols = []
        if arch:
            for vivid in (False, True):
                _, got = render(cli, arch, tmp, "cmp%d_%s" % (vivid, sid), extra=params(p), vivid=vivid)
                cols.append({v: place(got["idle"][0][v], entry) for v in views})
        else:
            cols = [None, None]
        cols.append({v: cell_of(entry, anims["reposo"]["sheet"], 0, v) for v in views})
        diff = None
        if arch:
            diff = sum(1 for v in views for q, r in zip(pixels(cols[1][v]), pixels(cols[2][v])) if q != r)
        for g, col in enumerate(cols):
            for k, v in enumerate(views):
                if col:
                    row.alpha_composite(col[v], ((g * 3 + k) * cw + (cw - entry["cuadro"][0]) // 2, 0))
        report[sid] = diff
        rows.append((title, diff, row.resize((row.width * z, row.height * z), Image.NEAREST)))
    lw, th = 190, 40
    img = Image.new("RGBA", (lw + cw * 9 * z, th + sum(r.height + 4 for _, _, r in rows)), (36, 46, 34, 255))
    d = ImageDraw.Draw(img)
    for g, t in enumerate(("Aprobado", "Aprobado + color vívido", "Reposo animado, fotograma 0")):
        d.text((lw + (g * 3 + 1.5) * cw * z, 10), t, font=font(18), fill=INK, anchor="ma")
    y = th
    for title, diff, row in rows:
        d.text((8, y + 8), title, font=font(17), fill=INK)
        d.text((8, y + 32), "sin aprobar (nuevo)" if diff is None else "píxeles distintos: %d" % diff, font=font(13),
               fill=(220, 220, 220))
        img.alpha_composite(row, (lw, y))
        for g in (1, 2):
            d.line([(lw + g * 3 * cw * z, y), (lw + g * 3 * cw * z, y + row.height)], fill=(36, 46, 34, 255), width=5)
        y += row.height + 4
    img.convert("RGB").save(path, optimize=True)
    return report


def pixels(im):
    b = im.tobytes()
    return [b[i:i + 4] if b[i + 3] else b"" for i in range(0, len(b), 4)]


def prop_sheet(entries, anims, path):
    """Lámina de vagón, montón y máquina junto a la vaca, para comparar tamaños."""
    cells = []
    for sid, name, frames, view in (("vaca", "reposo", (0,), "right"), ("vagon", "vacio", (0,), "down_right"),
                                    ("vagon", "lleno", (0,), "down_right"), ("vagon", "lleno", (0,), "right"),
                                    ("monton", "crece", (0, 1, 2), "down"), ("vivero", "quieto", (0,), "down"),
                                    ("vivero", "girar", (1, 2, 4, 6), "down")):
        cells += [cell_of(entries[sid], anims[sid][name]["sheet"], i, view) for i in frames]
    w, h = sum(c.width + 4 for c in cells[:8]), max(c.height for c in cells)
    w = max(w, sum(c.width + 4 for c in cells[8:]))
    img = Image.new("RGBA", (w, 2 * h), BG + (255,))
    x = y = 0
    for k, c in enumerate(cells):
        if k == 8:
            x, y = 0, h
        img.alpha_composite(c, (x, y + h - c.height))
        x += c.width + 4
    img.resize((w * 3, 2 * h * 3), Image.NEAREST).convert("RGB").save(path, optimize=True)


# ------------------------------------------------------------------ principal
def size_of(path):
    return sum(os.path.getsize(os.path.join(r, f)) for r, _, fs in os.walk(path) for f in fs)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", default="pixmotor-cli")
    ap.add_argument("--out", default=os.path.join(ROOT, "sandbox", "pack", "animals"))
    ap.add_argument("--review", action="store_true", help="regenera también la lámina y los GIF")
    args = ap.parse_args()
    cli = os.path.abspath(shutil.which(args.cli) or args.cli)
    out = os.path.abspath(args.out)
    os.makedirs(out, exist_ok=True)
    jobs = {}
    for kind, (title, arch, p, young) in SPECIES.items():
        jobs[kind] = (title, arch, p)
        if young:
            jobs[kind + "_cria"] = (title + " cría", young[0], young[1])
    with tempfile.TemporaryDirectory() as tmp:
        with ThreadPoolExecutor(max(2, os.cpu_count() or 2)) as pool:
            done = {sid: pool.submit(build_animal, cli, tmp, sid, j[1], j[2]) for sid, j in jobs.items()}
            anims = {sid: f.result() for sid, f in done.items()}
        entries = {sid: pack_entry(out, sid, a) for sid, a in anims.items()}
        props = build_props(cli, tmp)
        objects = {sid: pack_entry(out, sid, a) for sid, a in props.items()}
        write_json(os.path.join(out, "anim.json"), entries, objects)
        for sid, e in entries.items():
            write_json(os.path.join(out, sid, "anim.json"), {sid: e}, None)
        for sid, e in objects.items():
            write_json(os.path.join(out, sid, "anim.json"), {}, {sid: e})
        if args.review:
            for kind, (title, _, _, young) in SPECIES.items():
                rows = [("adulto", v, entries[kind], anims[kind]) for v in ("down_right", "right", "down")]
                if young:
                    cria = kind + "_cria"
                    rows += [("cría", v, entries[cria], anims[cria]) for v in ("down_right", "right")]
                make_gif(kind, title, rows, os.path.join(HERE, kind + ".gif"))
            report = comparison(cli, tmp, [(sid, j[0], (j[1], j[2]), entries[sid], anims[sid]) for sid, j in jobs.items()],
                                os.path.join(HERE, "comparacion.png"))
            prop_sheet({**entries, **objects}, {**anims, **props}, os.path.join(HERE, "objetos.png"))
            print("píxeles distintos (vívido vs. reposo):", report)
    for sid, e in {**entries, **objects}.items():
        print("%-13s cuadro %3dx%-3d ancla %s · %s" % (sid, *e["cuadro"], e["ancla"], " ".join(
            "%s:%d%s" % (n, a["fotogramas"], "(%.2f m/s)" % a["velocidad_m_s"] if "velocidad_m_s" in a else "")
            for n, a in e["animaciones"].items())))
    print("pack/animals: %.2f MB" % (size_of(out) / 1e6))
    if args.review:
        print("docs/diseno/fauna: %.2f MB" % (size_of(HERE) / 1e6))


if __name__ == "__main__":
    main()
