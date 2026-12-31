#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Animaciones de limo de bosque, jabalí, lobo, oso pardo y ave migratoria.

Parte de los modelos aprobados de gen_enemigos.py (no los modifica): cada fotograma es el mismo modelo
con otra pose, renderizado con pixmotor-cli (--scale real --res 48 --style pixel --dirs 8 --grade vivid).
Las patas se resuelven con cinemática inversa para que el pie apoyado no patine.

Uso (desde la raíz del repo): python3 docs/diseno/enemigos/gen_anim.py --cli <pixmotor-cli>
Requiere Pillow. Escribe en docs/diseno/enemigos/anim/.
"""
import argparse, copy, json, math, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import gen_enemigos as ge  # noqa: E402

OUT = os.path.join(HERE, "anim")
PPM = ge.PPM
DIRS = ("down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left")
GIF_DIRS = ("down", "down_right", "right", "up_right")
PITCH = math.radians(34)          # vista rpg34: el suelo se comprime en vertical


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def rx(v, deg):
    """Rotación en x como la del motor, sobre (y, z)."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return (v[0] * c - v[1] * s, v[0] * s + v[1] * c)


def part_like(asset, **kw):
    n = "a%d" % len(asset["parts"])
    asset["parts"].append(dict(kw, name=n))
    m = kw["material"]
    asset["materials"].setdefault(m, {"ramp": [ge.FLAT[m]], "keep": True} if m in ge.FLAT else {"ramp": ge.MATS[m]})


def ball(asset, pos, size, mat, bone="root"):
    part_like(asset, bone=bone, shape="ellipsoid", pos=list(pos), size=list(size), material=mat, rot=[0, 0, 0])


ge.MATS.setdefault("dust", ["#8a7454", "#b09a74", "#d0bc94", "#ece0bc"])
ge.MATS.setdefault("slgd", [ge.MATS["slg"][0]] + ge.MATS["slg"][:3])


# ------------------------------------------------------------------ cuadrúpedos
# Las mismas medidas que usa ge.quad (solo para colocar las patas y el cuello).
QUAD = {"wolf": dict(h=.78, hw=.15, hh=.19, z=.34, lr=.075),
        "boar": dict(h=.82, hw=.23, hh=.27, z=.36, lr=.075),
        "bear": dict(h=1.22, hw=.36, hh=.40, z=.52, lr=.14)}
OVERREACH = []


def qpose(**kw):
    p = dict(angry=False, dy=0.0, dz=0.0, pitch=0.0, roll=0.0, side=0.0, torso=None, neck=None, head=None, yaw=0.0,
             jaw=None, tail=None, reach=None, eyes="open", breathe=0.0, feet={}, dust=[], tongue=False, legs=None,
             shadow=1.0)
    p.update(kw)
    return p


def leg_ik(front, l1, l2, target):
    """target = (y, z) del tobillo respecto a la cadera, en el marco del padre. Devuelve rot x de muslo y caña."""
    k, m = (0.0, 0.0) if front else (-.05, .05)
    a, b = math.hypot(l1, k), math.hypot(l2, m)
    fa, fb = math.degrees(math.atan2(k, l1)), math.degrees(math.atan2(m, l2))
    d = math.hypot(*target)
    if d > a + b:
        OVERREACH.append(d - a - b)
    d = max(abs(a - b) + 1e-4, min(a + b - 1e-6, d))
    ft = math.degrees(math.atan2(target[1], -target[0]))
    beta = math.degrees(math.acos(max(-1, min(1, (a * a + d * d - b * b) / (2 * a * d)))))
    f1 = ft + beta if front else ft - beta            # rodilla delante: patas delanteras; detrás: traseras
    knee = (-a * math.cos(math.radians(f1)), a * math.sin(math.radians(f1)))
    end = (d * -math.cos(math.radians(ft)), d * math.sin(math.radians(ft)))
    f2 = math.degrees(math.atan2(end[1] - knee[1], -(end[0] - knee[0])))
    u = fa - f1
    return u, fb - u - f2


def quad_frame(kind, P):
    c = QUAD[kind]
    h, hw, hh, z, lr = c["h"], c["hw"], c["hh"], c["z"], c["lr"]
    angry = P["angry"]
    a = copy.deepcopy(ge.quad(kind, angry))
    B = a["bones"]
    cy = h - hh * .9
    idle_torso = 0.0
    idle_neck = 8 if kind == "boar" else 0
    idle_head = 10 if kind == "boar" else 0
    tpitch = idle_torso if P["torso"] is None else P["torso"]
    B["body"]["pos"] = [P["side"], cy + P["dy"], P["dz"]]
    B["body"]["rot"] = [P["pitch"], P["yaw"], P["roll"]]
    B["torso"]["pos"] = [0, 0, -z]
    B["torso"]["rot"] = [tpitch, 0, 0]
    B["neck"]["rot"] = [idle_neck if P["neck"] is None else P["neck"], 0, 0]
    B["head"]["rot"] = [idle_head if P["head"] is None else P["head"], 0, 0]
    if kind == "wolf":
        B["jaw"]["rot"] = [(28 if angry else 0) if P["jaw"] is None else P["jaw"], 0, 0]
        B["tail"]["rot"] = [-25 if P["tail"] is None else P["tail"], 0, 0]
        # cuello: interpola entre el cuello de reposo (0) y el de ataque aprobado (1)
        r = (1.0 if angry else 0.0) if P["reach"] is None else P["reach"]
        ny, nz = lerp(.16, .02, r), lerp(.17, .18, r)
        for p in a["parts"]:
            if p["bone"] == "neck" and p["shape"] == "taper":
                p["to"] = [0, ny, nz]
            elif p["bone"] == "neck":
                p["pos"] = [0, ny * .2 - .08, nz * .4]
        B["head"]["pos"] = [0, ny + .02, nz + .03]
    if P["breathe"]:
        k = 1 + P["breathe"]
        for p in a["parts"]:
            if p["bone"] == "torso" and p["shape"] == "ellipsoid":
                p["size"] = [p["size"][0] * k, p["size"][1] * k, p["size"][2]]
    if P["eyes"] == "closed":
        for p in a["parts"]:
            if p["material"].startswith("eye"):
                p["material"] = "nose"
                p["size"] = [p["size"][0] * 1.1, p["size"][1] * .45, p["size"][2]]
        a["materials"].setdefault("nose", {"ramp": ge.MATS["nose"]})
    # patas
    total = cy - hh * .35
    l1, l2 = total * .52, total * .48 - lr * .5
    for s, n in ge.both():
        for front in (True, False):
            tag = ("f" if front else "h") + n
            off = (s * hw * .72, -hh * .35, z * 1.75 if front else -z * .85)
            if P["legs"] is not None:            # ángulos directos (patas en el aire / muerte)
                u, w = P["legs"][tag]
            else:
                rest_z = z * .75 if front else -z * .85
                fz, fy = P["feet"].get(tag, (0.0, 0.0))
                # cadera en el mundo (plano sagital)
                if front:
                    q = rx((off[1], off[2]), tpitch)
                    q = (q[0], q[1] - z)
                else:
                    q = (off[1], off[2])
                q = rx(q, P["pitch"])
                hip = (cy + P["dy"] + q[0], P["dz"] + q[1])
                par = P["pitch"] + (tpitch if front else 0)
                rel = (lr * .5 + fy - hip[0], rest_z + fz - hip[1])
                u, w = leg_ik(front, l1, l2, rx(rel, -par))
            B[tag + "_u"]["rot"] = [u, 0, 0]
            B[tag + "_l"]["rot"] = [w, 0, 0]
    if kind == "bear":
        # el oso no tiene cola; en guardia (angry) lleva la boca y los dientes del modelo aprobado "de pie"
        B["jaw"]["rot"] = [(28 if angry else 0) if P["jaw"] is None else P["jaw"], 0, 0]
        r = (1.0 if angry else 0.0) if P["reach"] is None else P["reach"]
        ny, nz = lerp(.04, .02, r), lerp(.25, .18, r)
        for p in a["parts"]:
            if p["bone"] == "neck":
                p["to"] = [0, ny, nz]
        B["head"]["pos"] = [0, ny + .02, nz + .03]
    for x, y, zz, r in P["dust"]:
        ball(a, (x, y, zz), (r, r * .8, r), "dust")
    if P["tongue"]:
        m = "mouth"
        ball(a, (.03, -.11, .20 if kind == "wolf" else .34), (.035, .016, .075), m, "head")
    a["shadow"] = {"rx": a["shadow"]["rx"] * P["shadow"], "rz": a["shadow"]["rz"] * P["shadow"]}
    return a


def gait_feet(kind, i, n, stride, lift):
    """Trote: diagonales a la vez, apoyo la mitad del ciclo y el pie retrocede a velocidad constante."""
    feet = {}
    for tag, off in (("fl", 0.0), ("hr", 0.0), ("fr", 0.5), ("hl", 0.5)):
        ph = (i / n + off) % 1.0
        if ph < .5:
            feet[tag] = (stride / 2 - stride * ph / .5, 0.0)
        else:
            u = (ph - .5) / .5
            feet[tag] = (-stride / 2 + stride * smooth(u), lift * math.sin(math.pi * u))
    return feet


# Carrera (galope): cada pata apoya una cuarta parte del ciclo, primero las traseras y luego las delanteras.
RUN_FPS = 16
RUN_PX = {"wolf": 8, "boar": 7, "bear": 8}   # píxeles de suelo por fotograma: 5,33, 4,67 y 4,67 m/s (el oso, a 14 fps)
RUN_ORDER = (("hl", 0), ("hr", 1), ("fl", 4), ("fr", 5))
RUN_STANCE = 2                       # fotogramas de apoyo de cada pata (de 8)


def run_feet(kind, i, lift):
    """Pie apoyado: retrocede exactamente lo que avanza el cuerpo. En el aire vuelve hacia delante."""
    step = RUN_PX[kind] / PPM
    feet = {}
    for tag, first in RUN_ORDER:
        k = (i - first) % 8
        if k < RUN_STANCE:
            feet[tag] = (step * ((RUN_STANCE - 1) / 2 - k), 0.0)
        else:
            u = (k - RUN_STANCE + 1) / (8 - RUN_STANCE + 1)
            fz = lerp(-step / 2, step / 2, smooth(u))
            feet[tag] = (fz, lift * math.sin(math.pi * u))
    return feet


def all_feet(fz_front=0.0, fz_hind=0.0, fy=0.0):
    return {"fl": (fz_front, fy), "fr": (fz_front, fy), "hl": (fz_hind, fy), "hr": (fz_hind, fy)}


def death_legs(t):
    """Patas rígidas y algo abiertas al caer de lado (t: 0 encogidas -> 1 estiradas)."""
    return {"fl": (lerp(-35, -20, t), lerp(60, 8, t)), "fr": (lerp(-20, -42, t), lerp(60, 14, t)),
            "hl": (lerp(30, 18, t), lerp(-55, -6, t)), "hr": (lerp(15, 40, t), lerp(-55, -12, t))}


def quad_death(kind, keys, dust_k=1.0):
    c = QUAD[kind]
    cy = c["h"] - c["hh"] * .9
    lie = c["hw"] * .92 - cy       # altura final del cuerpo tumbado de costado
    boar = kind == "boar"
    out = []
    # 1-3: golpe y tambaleo; 3-4: se doblan las patas; 5-7: vuelca; 8-10: queda tumbado
    out.append(qpose(angry=False, dz=-.06, dy=-.05, pitch=-6, head=-22, neck=-6, jaw=30, eyes="closed", tail=20,
                     feet=all_feet()))
    out.append(qpose(dz=-.12, dy=-.03, pitch=5, side=.05, head=8, jaw=24, eyes="closed", feet=all_feet()))
    out.append(qpose(dz=-.10, dy=-.14, pitch=10, head=18, neck=14, jaw=16, eyes="closed", tail=-40, feet=all_feet(.06, -.03)))
    out.append(qpose(dz=-.08, dy=lerp(0, lie, .45), roll=14, head=22, neck=18, jaw=14, eyes="closed", tail=-45,
                     legs=death_legs(0.0)))
    for roll, k, t, nk, hd in ((48, .72, .2, 14, 8), (90, 1.0, .5, 2, -8), (78, .92, .75, 6, 0), (90, 1.0, .9, 12, 16),
                               (90, 1.0, 1.0, 14, 20), (90, 1.0, 1.0, 14, 20)):
        dust = []
        if roll == 90 and t == .5:
            dust = [(-.45, .06, .25, .07), (.35, .06, .45, .06), (.45, .05, -.35, .07), (-.3, .05, -.5, .05)]
        elif roll == 78:
            dust = [(-.6, .10, .3, .05), (.6, .08, -.4, .045)]
        dust = [tuple(v * dust_k for v in q) for q in dust]
        out.append(qpose(dz=-.06, dy=lie * k, roll=roll, head=hd, neck=nk if boar else nk, jaw=18, eyes="closed",
                         tail=-10, legs=death_legs(t), dust=dust, tongue=t >= .9, shadow=1.0 + .5 * min(1, roll / 90)))
    return out


def wolf_clips():
    idle = []
    for i in range(8):
        s, c = math.sin(math.tau * i / 8), 1 - math.cos(math.tau * i / 8)
        idle.append(qpose(breathe=.035 * c, dy=-.010 * c, head=3 * s, neck=1.5 * c, tail=-25 + 9 * s, feet=all_feet()))
    walk = []
    for i in range(8):
        b = math.cos(math.tau * 2 * i / 8)
        walk.append(qpose(dy=-.055 - .015 * b, head=4 - 3 * b, neck=4, tail=-12 + 8 * math.sin(math.tau * i / 8),
                          reach=.25, feet=gait_feet("wolf", i, 8, 1 / 3, .10)))
    atk = []
    # aviso 0,5 s (0-4): se agazapa, retrocede, baja la cabeza, enseña dientes, cola erizada
    for i, t in enumerate((.45, .75, .95, 1.0, 1.0)):
        sh = (0, 0, 0, .014, -.014)[i]
        atk.append(qpose(angry=True, dy=-.15 * t, dz=-.16 * t, side=sh, pitch=7 * t, torso=-2, head=-10 * t, neck=10 * t,
                         reach=t, jaw=8 + 24 * t, tail=-25 + 75 * t, feet=all_feet(.10 * t, -.02 * t)))
    # salto
    atk.append(qpose(angry=True, dy=.08, dz=.20, pitch=-9, torso=-6, head=-10, reach=1, jaw=46, tail=8,
                     legs={"fl": (-58, 22), "fr": (-46, 30), "hl": (44, -12), "hr": (34, -4)}))
    # impacto: mordisco cerrado
    atk.append(qpose(angry=True, dy=-.12, dz=.30, pitch=8, torso=-4, head=10, neck=8, reach=1, jaw=2, tail=30,
                     feet={"fl": (.38, 0), "fr": (.30, 0), "hl": (.08, 0), "hr": (.02, .04)},
                     dust=[(.20, .05, .72, .055), (-.22, .05, .68, .05)]))
    atk.append(qpose(angry=True, dy=-.08, dz=.30, pitch=6, head=14, neck=6, reach=.8, jaw=12, tail=15,
                     feet={"fl": (.36, 0), "fr": (.30, 0), "hl": (.14, 0), "hr": (.10, 0)}))
    atk.append(qpose(angry=True, dy=-.05, dz=.15, head=4, reach=.55, jaw=14, tail=0,
                     feet={"fl": (.20, .05), "fr": (.14, 0), "hl": (.04, 0), "hr": (.02, 0)}))
    atk.append(qpose(dy=-.02, dz=.03, reach=.15, head=2, tail=-18, feet=all_feet(.02, 0)))
    hurt = [
        qpose(dz=-.12, dy=-.08, pitch=-10, head=-26, neck=-8, jaw=34, eyes="closed", tail=35, feet=all_feet(.02, -.05)),
        qpose(dz=-.18, dy=-.10, pitch=3, head=14, neck=14, jaw=22, eyes="closed", tail=-50, feet=all_feet(.06, -.06)),
        qpose(dz=-.12, dy=-.09, pitch=4, side=.04, head=12, neck=10, jaw=10, eyes="closed", tail=-48,
              feet=all_feet(.05, -.04)),
        qpose(angry=True, dz=-.05, dy=-.04, head=2, jaw=18, reach=.5, tail=-30, feet=all_feet(.02, -.01)),
        qpose(dz=0, tail=-25, feet=all_feet()),
    ]
    # carrera: empuja con las traseras (morro arriba), vuela estirado y cae sobre las delanteras
    run = []
    for i in range(8):
        dy = (-.095, -.09, -.055, -.025, -.085, -.095, -.06, -.02)[i]
        pitch = (-4, -5, -4, 0, 4, 5, 3, -1)[i]
        run.append(qpose(angry=True, dy=dy, pitch=pitch, torso=-pitch * .5, head=4 - pitch, neck=8, reach=.7, jaw=14,
                         tail=(8, 14, 16, 8, -2, -8, -4, 2)[i], feet=run_feet("wolf", i, .17),
                         dust=[(.16, .05, -.48, .045)] if i == 2 else [(-.2, .09, -.62, .04)] if i == 3 else []))
    return {"reposo": idle, "andar": walk, "correr": run, "atacar": atk, "herido": hurt, "morir": quad_death("wolf", None)}


def boar_clips():
    idle = []
    for i in range(8):
        s, c = math.sin(math.tau * i / 8), 1 - math.cos(math.tau * i / 8)
        sniff = (0, 0, 0, 0, 4, -2, 4, 0)[i]
        idle.append(qpose(breathe=.035 * c, dy=-.008 * c, head=10 + 5 * s + sniff, neck=8 + 3 * s, feet=all_feet()))
    walk = []
    for i in range(8):
        b = math.cos(math.tau * 2 * i / 8)
        walk.append(qpose(dy=-.065 - .014 * b, head=10 + 5 * b, neck=8 + 2 * b, feet=gait_feet("boar", i, 8, 1 / 3, .09)))
    atk = []
    # aviso 0,8 s (0-7): baja la testuz, eriza la crin y escarba dos veces con una pata, levantando polvo
    scrape = [(.0, .0), (.17, .14), (.20, .09), (-.14, .0), (.08, .12), (.19, .11), (-.16, .0), (-.18, .0)]
    for i in range(8):
        t = smooth((i + 1) / 3)
        feet = all_feet(.0, .0)
        feet["fr"] = scrape[i]
        dust = []
        if i in (3, 4):
            k = i - 3
            dust = [(-.20 - .08 * k, .07 + .09 * k, .10 - .22 * k, .075), (-.30 - .08 * k, .05 + .05 * k, -.10 - .24 * k, .06)]
        if i in (6, 7):
            k = i - 6
            dust = [(-.20 - .09 * k, .08 + .11 * k, .08 - .24 * k, .09), (-.33 - .08 * k, .05 + .06 * k, -.12 - .26 * k, .07),
                    (-.12 - .06 * k, .12 + .08 * k, -.22 - .20 * k, .055)]
        nod = (0, 0, 0, 5, -3, 0, 5, 0)[i]
        atk.append(qpose(angry=True, dy=-.07 * t, dz=-.13 * t, pitch=5 * t, torso=8 * t, head=10 + 18 * t + nod,
                         neck=8 + 18 * t, side=(.012 if i == 7 else 0), feet=feet, dust=dust))
    # embestida y cornada
    atk.append(qpose(angry=True, dy=-.04, dz=.16, pitch=4, torso=8, head=34, neck=26,
                     legs={"fl": (-44, 30), "fr": (-32, 40), "hl": (42, -14), "hr": (30, -4)},
                     dust=[(.22, .07, -.55, .08), (-.22, .09, -.62, .09)]))
    atk.append(qpose(angry=True, dy=-.09, dz=.30, pitch=-6, torso=-4, head=-22, neck=-8,
                     feet={"fl": (.36, 0), "fr": (.30, 0), "hl": (.14, 0), "hr": (.06, .05)},
                     dust=[(.25, .10, -.45, .075), (-.25, .12, -.55, .085), (0, .06, -.70, .06)]))
    atk.append(qpose(angry=True, dy=-.06, dz=.30, head=-12, neck=0, torso=2,
                     feet={"fl": (.34, 0), "fr": (.28, 0), "hl": (.16, 0), "hr": (.10, 0)},
                     dust=[(.32, .14, -.55, .05), (-.34, .16, -.65, .055)]))
    atk.append(qpose(angry=True, dy=-.05, dz=.17, head=16, neck=12,
                     feet={"fl": (.20, .05), "fr": (.14, 0), "hl": (.05, 0), "hr": (.02, 0)}))
    atk.append(qpose(dy=-.01, dz=.04, head=12, neck=9, feet=all_feet(.02, 0)))
    hurt = [
        qpose(dz=-.11, dy=-.08, pitch=-9, head=-18, neck=-12, eyes="closed", feet=all_feet(.02, -.05)),
        qpose(dz=-.17, dy=-.10, pitch=4, head=26, neck=18, eyes="closed", feet=all_feet(.06, -.06)),
        qpose(dz=-.11, dy=-.08, side=.05, head=20, neck=14, eyes="closed", feet=all_feet(.05, -.04)),
        qpose(angry=True, dz=-.05, dy=-.03, head=18, neck=14, feet=all_feet(.02, -.01)),
        qpose(feet=all_feet()),
    ]
    # carrera y embestida: galope pesado con la testuz baja, levantando polvo
    run = []
    for i in range(8):
        dy = (-.085, -.08, -.055, -.035, -.08, -.09, -.06, -.03)[i]
        pitch = (-3, -4, -3, 0, 4, 5, 3, 0)[i]
        dust = []
        if i in (2, 3):
            k = i - 2
            dust = [(.20 + .05 * k, .06 + .07 * k, -.55 - .14 * k, .065), (-.20 - .05 * k, .05 + .05 * k, -.60 - .14 * k, .05)]
        run.append(qpose(angry=True, dy=dy, pitch=pitch, torso=4, head=20 - pitch, neck=14, feet=run_feet("boar", i, .14),
                         dust=dust))
    return {"reposo": idle, "andar": walk, "correr": run, "atacar": atk, "herido": hurt, "morir": quad_death("boar", None)}


# ------------------------------------------------------------------ oso pardo (modelo aprobado, dirección A)
def bear_walk_feet(i, n, stride, lift):
    """Paso lento de cuatro tiempos: tres patas en el suelo, cada una apoya 3/4 del ciclo sin patinar."""
    feet = {}
    for tag, off in (("hl", 0.0), ("fl", 0.25), ("hr", 0.5), ("fr", 0.75)):
        ph = (i / n + off) % 1.0
        if ph < .75:
            feet[tag] = (stride / 2 - stride * ph / .75, 0.0)
        else:
            u = (ph - .75) / .25
            feet[tag] = (-stride / 2 + stride * smooth(u), lift * math.sin(math.pi * u))
    return feet


def bear_up(r, left, right, **kw):
    """Sobre las patas traseras (r: 0 a cuatro patas, 1 de pie, la pose de ataque aprobada). left/right = zarpas."""
    base = dict(angry=True, torso=-68 * r, neck=30 * r, head=-6 * r, reach=r,
                legs={"fl": left, "fr": right, "hl": (0, 0), "hr": (0, 0)}, shadow=1.0 - .15 * r)
    base.update(kw)
    return qpose(**base)


def bear_clips():
    idle = []
    for i in range(8):
        s, c = math.sin(math.tau * i / 8), 1 - math.cos(math.tau * i / 8)
        idle.append(qpose(breathe=.030 * c, dy=-.008 * c, head=4 * s, neck=3 * s, feet=all_feet()))
    walk = []
    for i in range(8):
        b = math.cos(math.tau * 2 * i / 8)
        walk.append(qpose(dy=-.055 - .015 * b, roll=3 * math.sin(math.tau * i / 8), head=6 - 3 * b, neck=6,
                          feet=bear_walk_feet(i, 8, .5, .13)))
    atk = []
    # aviso 1,2 s (0-11): toma impulso, se pone de pie (entero desde el fotograma 3) y ruge
    atk.append(qpose(angry=True, dy=-.08, dz=-.05, pitch=3, head=14, neck=10, reach=.3, jaw=8, feet=all_feet(.04, 0)))
    atk.append(bear_up(.4, (-18, -10), (-24, -14), jaw=14))
    atk.append(bear_up(.78, (0, -22), (-18, -28), jaw=22))
    for i in range(3, 12):
        k = i - 3
        jaw = (26, 34, 46, 50, 46, 50, 40, 30, 20)[k]
        yaw = (0, 0, 3, -3, 3, -3, 2, 0, 0)[k]
        lift = (0, 0, 2, 5, 8, 6, 4, -14, -30)[k]     # al final alza las zarpas para descargar
        atk.append(bear_up(1.0, (10 - lift * .5 + lift * -.8, -30 - abs(lift) * .4), (-15 - lift, -30), jaw=jaw, yaw=yaw))
    # lanzamiento (12) e impacto (13): se deja caer con un zarpazo
    atk.append(bear_up(.62, (-70, -16), (-48, -30), dz=.16, jaw=44))
    atk.append(qpose(angry=True, dy=-.13, dz=.30, pitch=9, torso=-4, head=12, neck=12, reach=1, jaw=30,
                     feet={"fl": (.34, 0), "fr": (.22, 0), "hl": (.06, 0), "hr": (.02, 0)},
                     dust=[(.34, .08, 1.02, .11), (-.30, .08, .96, .10), (0, .05, 1.14, .08)]))
    atk.append(qpose(angry=True, dy=-.10, dz=.30, pitch=6, head=14, neck=8, reach=.9, jaw=20,
                     feet={"fl": (.32, 0), "fr": (.22, 0), "hl": (.12, 0), "hr": (.08, 0)},
                     dust=[(.45, .12, .95, .08), (-.42, .14, .90, .07)]))
    atk.append(qpose(angry=True, dy=-.06, dz=.16, head=8, neck=6, reach=.6, jaw=14,
                     feet={"fl": (.18, .08), "fr": (.12, 0), "hl": (.05, 0), "hr": (.02, 0)}))
    atk.append(qpose(dy=-.01, dz=.03, reach=.1, head=2, feet=all_feet(.02, 0)))
    hurt = [
        qpose(angry=True, dz=-.12, dy=-.09, pitch=-9, head=-24, neck=-8, jaw=36, eyes="closed", feet=all_feet(.02, -.05)),
        qpose(dz=-.17, dy=-.11, pitch=4, head=16, neck=16, jaw=24, eyes="closed", feet=all_feet(.06, -.06)),
        qpose(dz=-.11, dy=-.09, side=.06, head=14, neck=12, jaw=14, eyes="closed", feet=all_feet(.05, -.04)),
        qpose(angry=True, dz=-.05, dy=-.04, head=4, jaw=24, reach=.5, feet=all_feet(.02, -.01)),
        qpose(feet=all_feet()),
    ]
    run = []
    for i in range(8):
        dy = (-.12, -.11, -.07, -.04, -.11, -.12, -.08, -.04)[i]
        pitch = (-4, -5, -4, 0, 4, 5, 3, -1)[i]
        dust = [(.30, .09, -.80, .09), (-.30, .08, -.86, .08)] if i in (2, 3) else []
        run.append(qpose(angry=True, dy=dy, pitch=pitch, torso=-pitch * .5, head=6 - pitch, neck=8, reach=.6, jaw=14,
                         feet=run_feet("bear", i, .2), dust=dust))
    return {"reposo": idle, "andar": walk, "correr": run, "atacar": atk, "herido": hurt,
            "morir": quad_death("bear", None, 1.8)}


# ------------------------------------------------------------------ ave migratoria (decorativa)
def bird_frame(flap):
    """flap: grados de las alas (positivo arriba)."""
    m = ge.M("fauna_ave", (.001, .001))
    m.E("root", (0, .20, 0), (.085, .075, .17), "wolf")
    m.E("root", (0, .16, .02), (.065, .050, .12), "wolfl")
    m.E("root", (0, .25, .17), (.055, .055, .065), "wolfd")
    m.T("root", (0, .245, .22), (0, .235, .31), .026, .004, "hy")
    m.T("root", (0, .20, -.14), (0, .20, -.30), .04, .065, "wolfd")
    for s, n in ge.both():
        m.bone("w" + n, "root", (s * .06, .23, .01), (0, 0, s * flap))
        m.E("w" + n, (s * .14, 0, 0), (.15, .028, .085), "wolf")
        m.E("w" + n, (s * .30, 0, -.035), (.11, .022, .055), "wolfd")
    a = m.asset()
    del a["shadow"]
    return a


def bird_clips():
    return {"volar": [dict(flap=v) for v in (38, 6, -30, 6)]}


# ------------------------------------------------------------------ limo de bosque
def spose(**kw):
    p = dict(ky=1.0, kx=1.0, lift=0.0, fz=0.0, side=0.0, lean=0.0, leap=False, eyes="open", mouth=1.0, leaf=0.0,
             drops=[], shadow=1.0, puddle=0.0)
    p.update(kw)
    return p


def slime_frame(P):
    """El avance (fz) no va en el modelo: se desplaza el cuadro después, para que la sombra lo siga."""
    a = copy.deepcopy(ge.slime(P["leap"], "slg", "forest"))
    leap = P["leap"]
    base_lift = .16 if leap else 0.0
    ky, kx = P["ky"], P["kx"]
    parts = a["parts"]
    # orden en ge.slime: cuerpo, base, brillo, ojo, ojo, boca, tallo, hoja
    body, baseb, shine, eye_l, eye_r, mouth, stem, leaf = parts

    def tr(p, top=0.0):
        y = p[1] * ky + P["lift"]
        hrel = max(0.0, min(1.0, p[1] / .45))
        return [p[0] * kx + P["side"], y, p[2] * kx + P["lean"] * hrel]

    for q in (body, baseb, shine, eye_l, eye_r, mouth):
        q["pos"] = tr(q["pos"])
        sx, sy, sz = q["size"]
        if q in (body, baseb):
            q["size"] = [sx * kx, sy * ky, sz * kx]
    for q in (eye_l, eye_r):
        sx, sy, sz = q["size"]
        if P["eyes"] == "angry":
            q["size"] = [sx * 1.15, .040, sz]
        elif P["eyes"] in ("closed", "dead"):
            q["size"] = [sx * 1.35, .022, sz]
        # al aplastarse o hincharse los ojos deben seguir asomando
        if abs(ky - 1) > .12:
            q["pos"][2] += .012
    mouth["size"] = [mouth["size"][0], mouth["size"][1] * P["mouth"], mouth["size"][2]]
    stem["from"], stem["to"] = tr(stem["from"]), tr(stem["to"])
    leaf["pos"] = tr(leaf["pos"])
    if P["leaf"]:                      # la hoja se desprende y cae (0..1)
        t = P["leaf"]
        # acaba tumbada en el suelo, fuera del charco
        stem["from"] = [lerp(v0, v1, t) for v0, v1 in zip(stem["from"], (.42, .05, -.22))]
        stem["to"] = [lerp(v0, v1, t) for v0, v1 in zip(stem["to"], (.56, .05, -.26))]
        leaf["pos"] = [lerp(v0, v1, t) for v0, v1 in zip(leaf["pos"], (.66, .05, -.28))]
        leaf["size"] = [leaf["size"][0] * (1 + .25 * t), leaf["size"][1] * (1 + .6 * t), leaf["size"][2] * (1 + .6 * t)]
    for x, y, z, r in P["drops"]:
        ball(a, (x, y, z), (r, r, r), "slg")
    if P["puddle"]:
        r = P["puddle"]
        for x, z, sx, sy in ((0, 0, .46, .035), (-.30, .16, .20, .055), (.32, -.12, .18, .050), (.20, .30, .17, .030),
                             (-.24, -.28, .19, .030)):
            ball(a, (x * r, .012, z * r), (sx * r, sy, sx * r * .9), "slgd")
    if P["eyes"] == "dead":            # el charco: mismo verde, un paso más oscuro, y ojos en aspa encima
        for q in (body, baseb):
            q["material"] = "slgd"
        a["materials"]["slgd"] = {"ramp": ge.MATS["slgd"]}
        a["parts"] = [q for q in a["parts"] if q not in (shine, eye_l, eye_r, mouth)]
        top = P["lift"] + .42 * ky + .05
        for cx in (-.19, .19):
            for d in (-1, 1):
                part_like(a, bone="root", shape="taper", radius=.012, radius2=.012, material="eye",
                          **{"from": [cx - .08, top, .08 - .09 * d], "to": [cx + .08, top, .08 + .09 * d]})
    a["shadow"] = {"rx": .34 * P["shadow"], "rz": .34 * P["shadow"]}
    return a


def splash(r, y, rad, n=6, phase=.3):
    return [(math.cos(math.tau * i / n + phase) * r, y, math.sin(math.tau * i / n + phase) * r, rad) for i in range(n)]


def slime_clips():
    idle = []
    for i in range(8):
        s = math.sin(math.tau * i / 8)
        idle.append(spose(ky=1 + .11 * s, kx=1 - .06 * s))
    # salto: 0-2 se aplasta, 3-7 en el aire (solo ahí avanza), 8-9 aterriza y asienta
    hop = [spose(), spose(ky=.80, kx=1.13), spose(ky=.66, kx=1.24),
           spose(ky=1.30, kx=.84, lift=.07, lean=.03, shadow=.9),
           spose(ky=1.18, kx=.90, lift=.24, lean=.04, shadow=.75),
           spose(ky=1.00, kx=1.0, lift=.32, shadow=.65),
           spose(ky=1.08, kx=.94, lift=.23, lean=-.02, shadow=.75),
           spose(ky=1.20, kx=.88, lift=.07, lean=-.03, shadow=.9),
           spose(ky=.62, kx=1.30, drops=splash(.44, .05, .032)),
           spose(ky=1.10, kx=.95)]
    atk = []
    # aviso 0,6 s (0-5): se aplasta, se echa atrás y tiembla, ceño fruncido
    for i, (ky, kx) in enumerate(((.82, 1.10), (.68, 1.20), (.58, 1.28), (.52, 1.33), (.50, 1.35), (.48, 1.37))):
        sh = (0, 0, .025, -.025, .03, -.03)[i]
        atk.append(spose(ky=ky, kx=kx, fz=-.02 * i, side=sh, lean=-.012 * i, eyes="angry", mouth=1 + .5 * i, shadow=1.15))
    atk.append(spose(leap=True, fz=.18, lift=.05, eyes="angry", shadow=.75))                  # salto (pose aprobada)
    atk.append(spose(ky=.66, kx=1.28, fz=.48, lean=.05, eyes="angry", mouth=3.0,             # impacto
                     drops=splash(.50, .09, .042, 7)))
    atk.append(spose(ky=.80, kx=1.16, fz=.42, eyes="angry",
                     drops=splash(.62, .03, .028, 7)))
    atk.append(spose(ky=1.18, kx=.90, fz=.28, lift=.14, shadow=.85))
    atk.append(spose(ky=1.12, kx=.93, fz=.10, lift=.08, shadow=.9))
    atk.append(spose(ky=.80, kx=1.14))
    hurt = [spose(ky=.70, kx=1.18, fz=-.14, lean=-.10, eyes="closed", mouth=2.6,
                  drops=splash(.38, .26, .045, 5)),
            spose(ky=1.22, kx=.86, fz=-.18, lean=-.06, eyes="closed", mouth=2.2,
                  drops=splash(.52, .14, .036, 5)),
            spose(ky=.84, kx=1.10, fz=-.11, eyes="closed", mouth=1.6, drops=splash(.60, .03, .028, 5)),
            spose(ky=1.10, kx=.95, fz=-.05, eyes="angry"),
            spose()]
    die = [spose(ky=.72, kx=1.16, eyes="closed", mouth=2.8, drops=splash(.40, .26, .045, 5)),
           spose(ky=1.34, kx=.80, lift=.05, eyes="closed", mouth=2.8, leaf=.15, drops=splash(.48, .20, .04, 5)),
           spose(ky=1.00, kx=1.05, eyes="closed", mouth=2.0, leaf=.3),
           spose(ky=.72, kx=1.18, eyes="closed", mouth=1.6, leaf=.55),
           spose(ky=.50, kx=1.24, eyes="closed", leaf=.8, puddle=.6),
           spose(ky=.34, kx=1.22, eyes="dead", leaf=1, puddle=.8, drops=splash(.55, .03, .032, 6)),
           spose(ky=.24, kx=1.24, eyes="dead", leaf=1, puddle=.9, drops=splash(.60, .02, .032, 6), shadow=1.15),
           spose(ky=.18, kx=1.26, eyes="dead", leaf=1, puddle=.95, drops=splash(.62, .015, .030, 6), shadow=1.2),
           spose(ky=.15, kx=1.28, eyes="dead", leaf=1, puddle=.98, drops=splash(.62, .012, .028, 6), shadow=1.2),
           spose(ky=.15, kx=1.28, eyes="dead", leaf=1, puddle=.98, drops=splash(.62, .012, .028, 6), shadow=1.2)]
    return {"reposo": idle, "saltar": hop, "atacar": atk, "herido": hurt, "morir": die}


# ------------------------------------------------------------------ catálogo
# fps, bucle, eventos (fotograma, nombre) y avance del mundo en píxeles por fotograma (andar/saltar).
def walk_move(n):
    return [2] * n


SPECIES = {
    "limo_bosque": dict(
        title="Limo de bosque", clips=slime_clips, frame=slime_frame, bg=(116, 156, 104),
        anims={"reposo": dict(fps=8, loop=True),
               "saltar": dict(fps=12, loop=True, move=[0, 0, 0, 2, 4, 4, 4, 2, 0, 0], events=[(3, "despegue"), (8, "aterrizaje")]),
               "atacar": dict(fps=10, loop=False, warn=6, events=[(0, "aviso"), (6, "lanzamiento"), (7, "impacto")]),
               "herido": dict(fps=12, loop=False),
               "morir": dict(fps=10, loop=False, events=[(4, "deshecho")])}),
    "jabali": dict(
        title="Jabalí", clips=boar_clips, frame=lambda p: quad_frame("boar", p), bg=(104, 140, 78),
        anims={"reposo": dict(fps=7, loop=True),
               "andar": dict(fps=12, loop=True, move=walk_move(8), events=[(0, "pisada"), (4, "pisada")]),
               "correr": dict(fps=RUN_FPS, loop=True, move=[RUN_PX["boar"]] * 8, events=[(0, "pisada"), (4, "pisada")]),
               "atacar": dict(fps=10, loop=False, warn=8,
                              events=[(0, "aviso"), (3, "escarbar"), (6, "escarbar"), (8, "lanzamiento"), (9, "impacto")]),
               "herido": dict(fps=12, loop=False),
               "morir": dict(fps=10, loop=False, events=[(5, "cuerpo_al_suelo")])}),
    "lobo": dict(
        title="Lobo", clips=wolf_clips, frame=lambda p: quad_frame("wolf", p), bg=(104, 140, 78),
        anims={"reposo": dict(fps=7, loop=True),
               "andar": dict(fps=14, loop=True, move=walk_move(8), events=[(0, "pisada"), (4, "pisada")]),
               "correr": dict(fps=RUN_FPS, loop=True, move=[RUN_PX["wolf"]] * 8, events=[(0, "pisada"), (4, "pisada")]),
               "atacar": dict(fps=10, loop=False, warn=5, events=[(0, "aviso"), (5, "lanzamiento"), (6, "impacto")]),
               "herido": dict(fps=12, loop=False),
               "morir": dict(fps=10, loop=False, events=[(5, "cuerpo_al_suelo")])}),
    "oso": dict(
        title="Oso pardo", clips=bear_clips, frame=lambda p: quad_frame("bear", p), bg=(104, 140, 78),
        anims={"reposo": dict(fps=6, loop=True),
               "andar": dict(fps=12, loop=True, move=walk_move(8), events=[(0, "pisada"), (4, "pisada")]),
               "correr": dict(fps=14, loop=True, move=[RUN_PX["bear"]] * 8, events=[(0, "pisada"), (4, "pisada")]),
               "atacar": dict(fps=10, loop=False, warn=12,
                              events=[(0, "aviso"), (3, "de_pie"), (12, "lanzamiento"), (13, "impacto")]),
               "herido": dict(fps=12, loop=False),
               "morir": dict(fps=10, loop=False, events=[(5, "cuerpo_al_suelo")])}),
    "ave": dict(
        title="Ave migratoria", clips=bird_clips, frame=lambda p: bird_frame(p["flap"]), bg=(116, 156, 196),
        anims={"volar": dict(fps=8, loop=True)}),
}
EXTRA = ("correr",)   # añadidas tras la aprobación
FLASH = 0.45       # destello blanco del primer fotograma de "herido"


# ------------------------------------------------------------------ render
def render(cli, asset, tmp, tag, vivid=True):
    """Devuelve {dirección: (imagen, ancla_x, ancla_y)}."""
    src = os.path.join(tmp, tag + ".json")
    with open(src, "w") as fh:
        json.dump(asset, fh)
    d = os.path.join(tmp, tag)
    cmd = [cli, "render", src, "--scale", "real", "--res", "48", "--style", "pixel", "--dirs", "8", "--anim", "idle",
           "--no-tres", "--jobs", "1", "--out", d] + (["--grade", "vivid"] if vivid else [])
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, cwd=ge.ROOT)
    meta = json.load(open(os.path.join(d, next(x for x in os.listdir(d) if x.endswith(".json")))))
    an = meta["animations"]["idle"]
    sheet = Image.open(os.path.join(d, an["sheet"])).convert("RGBA")
    fw, fh_ = meta["frame"]["width"], meta["frame"]["height"]
    ax, ay = meta["scale"]["anchor_px"]
    return {v: (sheet.crop((0, an["rows"][v] * fh_, fw, (an["rows"][v] + 1) * fh_)), int(round(ax)), int(round(ay)))
            for v in DIRS}


def flash(img):
    white = Image.new("RGBA", img.size, (255, 255, 255, 255))
    out = Image.blend(img, white, FLASH)
    solid = img.getchannel("A").point(lambda a: 255 if a == 255 else 0)   # la sombra no destella
    return Image.composite(out, img, solid)


def build(cli, tmp, pool, sid, spec):
    clips = spec["clips"]()
    jobs = {}
    backs = {}
    for name, poses in clips.items():
        for i, p in enumerate(poses):
            asset, tag = spec["frame"](p), "%s_%s_%d" % (sid, name, i)
            jobs[(name, i)] = pool.submit(render, cli, asset, tmp, tag)
            if sid == "limo_bosque" and p["eyes"] != "dead":
                # de espaldas los ojos saltones asomaban por arriba como dos orejas: ahí se quitan cara y boca
                blind = dict(asset, parts=[q for q in asset["parts"] if q["material"] not in ("eye", "nose")])
                backs[(name, i)] = pool.submit(render, cli, blind, tmp, tag + "_b")
    frames = {k: f.result() for k, f in jobs.items()}
    for k, f in backs.items():
        frames[k].update({v: f.result()[v] for v in ("up", "up_left", "up_right")})
    if sid == "ave":      # vuela: sin la sombra pegada al cuerpo (la sombra es lo único translúcido)
        for fr in frames.values():
            for v, (im, ax, ay) in fr.items():
                im.putalpha(im.getchannel("A").point(lambda a: 255 if a == 255 else 0))
    if sid == "limo_bosque":
        for (name, i), fr in frames.items():
            fz = clips[name][i]["fz"]
            for v in DIRS:
                vx, vy = ground_vec(v)
                im, ax, ay = fr[v]
                fr[v] = (im, ax - int(round(vx * fz * PPM)), ay - int(round(vy * fz * PPM)))
    # marco y ancla comunes a las animaciones aprobadas; las añadidas después (EXTRA) llevan el suyo para no tocarlas
    def box(names):
        left = right = up = down = 0
        for (name, _i), fr in frames.items():
            if name not in names:
                continue
            for im, ax, ay in fr.values():
                x0, y0, x1, y1 = im.getbbox()
                left, right = max(left, ax - x0), max(right, x1 - ax)
                up, down = max(up, ay - y0), max(down, y1 - ay)
        half = max(left, right) + 1
        return 2 * half, up + down + 2, (half, up + 1)

    base = box([n for n in clips if n not in EXTRA])
    sheets, boxes = {}, {}
    for name, poses in clips.items():
        W, H, A = boxes[name] = box([name]) if name in EXTRA else base
        sheet = Image.new("RGBA", (W * len(poses), H * 8))
        for i in range(len(poses)):
            for r, v in enumerate(DIRS):
                im, ax, ay = frames[(name, i)][v]
                cell = Image.new("RGBA", (W, H))
                cell.paste(im.crop(im.getbbox()), (A[0] - ax + im.getbbox()[0], A[1] - ay + im.getbbox()[1]))
                if name == "herido" and i == 0:
                    cell = flash(cell)
                sheet.paste(cell, (i * W, r * H))
        sheets[name] = sheet
        os.makedirs(os.path.join(OUT, sid), exist_ok=True)
        sheet.save(os.path.join(OUT, sid, name + ".png"), optimize=True)
    return dict(W=base[0], H=base[1], anchor=base[2], boxes=boxes, sheets=sheets,
                counts={n: len(p) for n, p in clips.items()})


def metadata(data):
    out = {"version": 1, "px_por_m": PPM, "filas": list(DIRS), "render": "--scale real --res 48 --style pixel --grade vivid",
           "nota": "avance_px: píxeles que el juego debe mover al enemigo (hacia donde mira) al entrar en cada fotograma. "
                   "En atacar el desplazamiento ya va dibujado dentro del cuadro y vuelve al ancla.",
           "especies": {}}
    for sid, spec in SPECIES.items():
        d = data[sid]
        anims = {}
        for name, a in spec["anims"].items():
            e = {"hoja": "%s/%s.png" % (sid, name), "fotogramas": d["counts"][name], "fps": a["fps"], "bucle": a["loop"],
                 "eventos": [{"fotograma": f, "t_s": round(f / a["fps"], 3), "nombre": n} for f, n in a.get("events", [])]}
            if "warn" in a:
                e["aviso_s"] = round(a["warn"] / a["fps"], 3)
                e["impacto_s"] = round(next(f for f, n in a["events"] if n == "impacto") / a["fps"], 3)
            if "move" in a:
                assert len(a["move"]) == d["counts"][name]
                e["avance_px"] = a["move"]
                e["velocidad_m_s"] = round(sum(a["move"]) / PPM * a["fps"] / len(a["move"]), 3)
            if name in EXTRA:
                w, h, anchor = d["boxes"][name]
                e["cuadro"], e["ancla"] = [w, h], list(anchor)
            if name == "morir":
                e["mantener_ultimo"] = True
            if name == "herido":
                e["destello_en_fotograma_0"] = FLASH
            anims[name] = e
        out["especies"][sid] = {"cuadro": [d["W"], d["H"]], "ancla": list(d["anchor"]), "animaciones": anims}
    with open(os.path.join(OUT, "anim.json"), "w") as fh:
        json.dump(out, fh, ensure_ascii=False, indent=1)
        fh.write("\n")


# ------------------------------------------------------------------ revisión
def ground_vec(view):
    """Vector de pantalla (px por px de suelo) hacia donde mira el enemigo."""
    a = math.radians(DIRS.index(view) * 45)
    return math.sin(a), math.cos(a) * math.sin(PITCH)


def make_gif(sid, spec, d):
    W, H, A = d["W"], d["H"], d["anchor"]
    bg = spec["bg"]
    n = len(GIF_DIRS)
    head = 14
    frames, durs = [], []
    for name, a in spec["anims"].items():
        if name in EXTRA:
            continue
        count, fps = d["counts"][name], a["fps"]
        if a["loop"]:
            seq = list(range(count)) * max(1, round(1.8 * fps / count))
        else:
            seq = list(range(count)) + [count - 1] * int(fps * (1.0 if name == "morir" else .5))
        dist = 0.0
        for k, i in enumerate(seq):
            if "move" in a:
                dist += a["move"][i]
            img = Image.new("RGBA", (W * n, H + head), bg + (255,))
            dr = ImageDraw.Draw(img)
            for c, v in enumerate(GIF_DIRS):
                cell = Image.new("RGBA", (W, H), bg + (255,))
                cd = ImageDraw.Draw(cell)
                # marcas en el suelo que corren al ritmo del avance: si el pie resbala, se ve
                vx, vy = ground_vec(v)
                ox, oy = -dist * vx, -dist * vy
                for gx in range(-1, W // 12 + 2):
                    for gy in range(-1, H // 8 + 2):
                        x = int(math.floor(gx * 12 + (ox % 12) + (gy % 2) * 6))
                        y = int(math.floor(gy * 8 + (oy % 8)))
                        cd.point([(x, y), (x + 1, y)], fill=ge.shade(bg, .86) + (255,))
                cell.alpha_composite(d["sheets"][name].crop((i * W, DIRS.index(v) * H, (i + 1) * W, (DIRS.index(v) + 1) * H)))
                img.paste(cell, (c * W, head))
            img = img.resize((img.width * 3, img.height * 3), Image.NEAREST)
            dr = ImageDraw.Draw(img)
            dr.rectangle([0, 0, img.width, head * 3 - 1], fill=ge.shade(bg, .5) + (255,))
            label = "%s · %s" % (spec["title"], name)
            if "warn" in a:
                label += "  " + ("AVISO" if i < a["warn"] else "GOLPE" if i < a["warn"] + 3 else "vuelve")
                if i < a["warn"]:
                    dr.rectangle([0, head * 3 - 6, int(img.width * (i + 1) / a["warn"]), head * 3 - 1], fill=(255, 196, 40, 255))
            dr.text((8, 8), label, font=ge.font(20, True), fill=(255, 255, 255))
            frames.append(img.convert("RGB"))
            durs.append(int(round(100 / fps)) * 10)
    # paleta única para que los colores no parpadeen entre fotogramas
    strip = Image.new("RGB", (frames[0].width, frames[0].height * len(frames[::4])))
    for j, f in enumerate(frames[::4]):
        strip.paste(f, (0, j * f.height))
    pal = strip.quantize(colors=255, dither=Image.Dither.NONE)
    q = [f.quantize(palette=pal, dither=Image.Dither.NONE) for f in frames]
    q[0].save(os.path.join(OUT, sid + ".gif"), save_all=True, append_images=q[1:], duration=durs, loop=0, optimize=True)


def make_run_gif(sid, spec, d):
    """Carrera en las 8 direcciones, con el suelo corriendo a la velocidad real."""
    name = "correr"
    W, H, _ = d["boxes"][name]
    a, bg, head = spec["anims"][name], spec["bg"], 14
    frames, dist = [], 0.0
    for k in range(d["counts"][name] * 4):
        i = k % d["counts"][name]
        dist += a["move"][i]
        img = Image.new("RGBA", (W * 4, H * 2 + head), bg + (255,))
        for c, v in enumerate(DIRS):
            cell = Image.new("RGBA", (W, H), bg + (255,))
            cd = ImageDraw.Draw(cell)
            vx, vy = ground_vec(v)
            for gx in range(-1, W // 24 + 2):
                for gy in range(-1, H // 16 + 2):
                    x = int(math.floor(gx * 24 + (-dist * vx % 24) + (gy % 2) * 12))
                    y = int(math.floor(gy * 16 + (-dist * vy % 16)))
                    cd.point([(x, y), (x + 1, y)], fill=ge.shade(bg, .82) + (255,))
            cell.alpha_composite(d["sheets"][name].crop((i * W, c * H, (i + 1) * W, (c + 1) * H)))
            img.paste(cell, ((c % 4) * W, head + (c // 4) * H))
        img = img.resize((img.width * 3, img.height * 3), Image.NEAREST)
        dr = ImageDraw.Draw(img)
        dr.rectangle([0, 0, img.width, head * 3 - 1], fill=ge.shade(bg, .5) + (255,))
        speed = a["move"][0] * a["fps"] / PPM
        dr.text((8, 8), "%s · correr  %.1f m/s" % (spec["title"], speed), font=ge.font(20, True), fill=(255, 255, 255))
        frames.append(img.convert("RGB"))
    pal = frames[0].quantize(colors=255, dither=Image.Dither.NONE)
    q = [f.quantize(palette=pal, dither=Image.Dither.NONE) for f in frames]
    q[0].save(os.path.join(OUT, sid + "_correr.gif"), save_all=True, append_images=q[1:],
              duration=int(round(100 / a["fps"])) * 10, loop=0, optimize=True)


def pixels(im):
    b = im.tobytes()
    return [b[i:i + 4] for i in range(0, len(b), 4)]


def comparison(cli, tmp, data):
    """Diseño aprobado (tal cual y con color vívido) frente al primer fotograma del reposo animado."""
    models = {"limo_bosque": lambda: ge.slime(False, "slg", "forest"), "jabali": lambda: ge.quad("boar", False),
              "lobo": lambda: ge.quad("wolf", False)}
    views, z = ge.VIEWS, 4
    cw = max(data[sid]["W"] for sid in models)      # las especies añadidas después no tocan esta lámina
    lw, th = 190, 54
    rows, report = [], {}
    for sid, spec in SPECIES.items():
        if sid not in models:
            continue
        d = data[sid]
        W, H, A = d["W"], d["H"], d["anchor"]
        approved = render(cli, models[sid](), tmp, "cmp_%s" % sid, vivid=False)
        vivid = render(cli, models[sid](), tmp, "cmpv_%s" % sid, vivid=True)
        row = Image.new("RGBA", (cw * 9, H), spec["bg"] + (255,))
        diff = 0
        for k, v in enumerate(views):
            cells = []
            for src in (approved, vivid):
                im, ax, ay = src[v]
                cell = Image.new("RGBA", (W, H))
                cell.paste(im.crop(im.getbbox()), (A[0] - ax + im.getbbox()[0], A[1] - ay + im.getbbox()[1]))
                cells.append(cell)
            r = DIRS.index(v)
            cells.append(d["sheets"]["reposo"].crop((0, r * H, W, (r + 1) * H)))
            diff += sum(1 for p, q in zip(pixels(cells[1]), pixels(cells[2])) if p != q)
            for g, cell in enumerate(cells):
                row.alpha_composite(cell, ((g * 3 + k) * cw + (cw - W) // 2, 0))
        report[sid] = diff
        rows.append((spec, row.resize((row.width * z, row.height * z), Image.NEAREST), diff))
    total_w = lw + cw * 9 * z
    img = Image.new("RGBA", (total_w, th + sum(r.height + 4 for _, r, _ in rows)), (36, 46, 34, 255))
    dr = ImageDraw.Draw(img)
    for g, t in enumerate(("Aprobado (boceto original)", "Aprobado + color vívido", "Reposo animado, fotograma 0")):
        dr.text((lw + (g * 3 + 1.5) * cw * z, 8), t, font=ge.font(20, True), fill=(255, 255, 255), anchor="ma")
        dr.text((lw + (g * 3 + 1.5) * cw * z, 34), "frente · 3/4 · lado", font=ge.font(14), fill=(220, 220, 220), anchor="ma")
    y = th
    for spec, row, diff in rows:
        dr.text((10, y + 12), spec["title"], font=ge.font(20, True), fill=(255, 255, 255))
        dr.text((10, y + 42), "Píxeles distintos\nvívido vs. reposo: %d" % diff, font=ge.font(14), fill=(220, 220, 220))
        img.alpha_composite(row, (lw, y))
        for g in (1, 2):
            dr.line([(lw + g * 3 * cw * z, y), (lw + g * 3 * cw * z, y + row.height)], fill=(36, 46, 34, 255), width=6)
        y += row.height + 4
    img.convert("RGB").save(os.path.join(OUT, "comparacion.png"), optimize=True)
    return report


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", default="build/pixmotor-cli")
    args = ap.parse_args()
    cli = os.path.abspath(args.cli)
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp, ThreadPoolExecutor(max(2, os.cpu_count() or 2)) as pool:
        data = {sid: build(cli, tmp, pool, sid, spec) for sid, spec in SPECIES.items()}
        metadata(data)
        for sid, spec in SPECIES.items():
            make_gif(sid, spec, data[sid])
            if "correr" in data[sid]["sheets"]:
                make_run_gif(sid, spec, data[sid])
        report = comparison(cli, tmp, data)
    size = sum(os.path.getsize(os.path.join(r, f)) for r, _, fs in os.walk(OUT) for f in fs)
    for sid, d in data.items():
        print("%-12s cuadro %dx%d ancla %s · fotogramas %s · diferencia con el aprobado %d px" %
              (sid, d["W"], d["H"], d["anchor"], d["counts"], report.get(sid, 0)))
    print("patas fuera de alcance: %d (máx %.1f cm)" % (len(OVERREACH), 100 * max(OVERREACH, default=0)))
    print("anim/: %.2f MB" % (size / 1e6))


if __name__ == "__main__":
    main()
