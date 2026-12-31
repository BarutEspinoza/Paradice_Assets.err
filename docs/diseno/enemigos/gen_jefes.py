#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Hojas animadas de los 6 jefes y los brotes del espíritu -> sandbox/pack/bosses/.

Espíritu del bosque y gólem: los modelos aprobados de gen_enemigos.py, a escala de jefe. Araña madre y gran alfa:
variantes de la araña y del lobo aprobados. El Viejo Fangal (pantano) y la Farolera del abismo (mar): criaturas
originales (pendientes de aprobación). Los modelos aprobados no se modifican.

Uso (desde la raíz del repo): python3 docs/diseno/enemigos/gen_jefes.py --cli <pixmotor-cli>
Requiere Pillow.
"""
import argparse, copy, json, math, os, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import gen_anim as ga          # noqa: E402
import gen_enemigos as ge      # noqa: E402

OUT = os.path.join(ge.ROOT, "sandbox", "pack", "bosses")
ge.MATS.update({
    "white_fur": ["#7d8aa8", "#aab8d0", "#d8e2f0", "#ffffff"], "white_dk": ["#56607e", "#7a86a4", "#a4b0c8", "#c8d2e4"],
    "toad": ["#2a3018", "#46521f", "#68762c", "#93a046"], "toadb": ["#6a5a28", "#93823c", "#bcaa58", "#e0d288"],
    "mud": ["#241a10", "#3c2c1a", "#564028", "#735838"], "reed": ["#4a4a1c", "#76742a", "#a09c3c", "#ccc860"],
    "abys": ["#0c1830", "#16304e", "#24506e", "#3a7890"], "abysb": ["#34506a", "#5a7e92", "#8cb0b8", "#c4e0dc"],
    "fin": ["#3a1446", "#602068", "#8c3490", "#c060b8"], "foam": ["#7ab0cc", "#aedcee", "#d8f0fa", "#ffffff"],
    "egg": ["#8a8498", "#b4aec0", "#dcd8e6", "#faf8ff"],
})


def scale(asset, f):
    a = copy.deepcopy(asset)
    mul = lambda v: [x * f for x in v]
    for b in a["bones"].values():
        if "pos" in b:
            b["pos"] = mul(b["pos"])
    for p in a["parts"]:
        for k in ("pos", "size", "from", "to"):
            if k in p:
                p[k] = mul(p[k])
        for k in ("radius", "radius2", "round"):
            if k in p:
                p[k] *= f
    a["shadow"] = {k: v * f for k, v in a["shadow"].items()}
    return a


def bone(a, name, rot=None, move=None):
    b = a["bones"].setdefault(name, {"parent": None, "pos": [0, 0, 0], "rot": [0, 0, 0]})
    if rot is not None:
        b["rot"] = list(rot)
    if move is not None:
        b["pos"] = [p + m for p, m in zip(b.get("pos", [0, 0, 0]), move)]


def lift(a, dy, tilt):
    """Hunde e inclina el cuerpo entero (un hueso nuevo entre root y todo lo demás)."""
    bones = {"root": a["bones"]["root"], "all": {"parent": "root", "pos": [0, dy, 0], "rot": [0, 0, tilt]}}
    for n, b in a["bones"].items():
        if n != "root":
            bones[n] = dict(b, parent="all") if b["parent"] == "root" else b
    a["bones"] = bones
    for p in a["parts"]:
        if p["bone"] == "root":
            p["bone"] = "all"
    return a


# ------------------------------------------------------------------ los seis modelos: f(anim, i) -> asset
def spirit(anim, i):
    atk = anim == "golpe"
    a = ge.spirit(atk)
    wave = math.sin(i * math.tau / 4)
    if anim == "reposo":
        bone(a, "body", move=(0, .05 * wave, 0))
        bone(a, "arm1", (-8 - 6 * wave, 0, 14))
        bone(a, "arm-1", (-8 + 6 * wave, 0, -14))
    elif anim == "aviso":
        bone(a, "body", (-4 - 3 * i, 0, 0), (0, .08 * i, 0))
        for s in (1, -1):
            bone(a, "arm%d" % s, (-70 - 40 * i, 0, s * (35 + 12 * i)))
    elif anim == "golpe":
        bone(a, "body", (10 + 8 * i, 0, 0))
    elif anim == "calma":                     # cabeza gacha, brazos sueltos, ojos cerrados y flores
        bone(a, "head", (26, 0, 0))
        bone(a, "body", move=(0, -.14 + .03 * wave, 0))
        for p in a["parts"]:
            if p["material"] == "eyeyel":
                p["size"] = [p["size"][0], p["size"][1] * .25, p["size"][2]]
        for k in range(9):
            ang = k * math.tau / 9
            ga.ball(a, (math.cos(ang) * .55, .05 + .04 * ((k + i) % 3), math.sin(ang) * .45), (.06, .05, .06),
                    "eyeyel" if k % 2 else "white")
    elif anim == "caida":
        lift(a, -.12 * i, 12 * i)
    return scale(a, 1.45)


def golem(anim, i):
    a = ge.golem(anim == "golpe")
    wave = math.sin(i * math.tau / 4)
    if anim == "reposo":
        bone(a, "torso", (6 + 2 * wave, 0, 0), (0, .025 * wave, 0))
    elif anim == "aviso":
        bone(a, "torso", (-4 - 6 * i, 0, 0))
        for s in (1, -1):
            bone(a, "arm%d" % s, (-80 - 38 * i, 0, s * 10))
    elif anim == "golpe":
        bone(a, "torso", (26 + 10 * i, 0, 0), (0, -.06 * i, 0))
        for s in (1, -1):
            bone(a, "arm%d" % s, (-70 + 28 * i, 0, s * 4))
        for k in range(8):
            ang = k * math.tau / 8
            ga.ball(a, (math.cos(ang) * (.75 + .25 * i), .08, .55 + math.sin(ang) * (.35 + .15 * i)), (.10, .08, .10), "rock")
    elif anim == "caida":
        bone(a, "torso", (22 * i, 0, 8 * i), (0, -.17 * i, 0))
        for s in (1, -1):
            bone(a, "arm%d" % s, (-10 * i, 0, s * (6 + 22 * i)))
    return scale(a, 1.4)


def spider(anim, i):
    a = ge.spider(anim == "golpe" or (anim == "aviso" and i > 0))
    wave = math.sin(i * math.tau / 4)
    # variante madre: saco de huevos, corona de espinas y ojos de más
    for k in range(9):
        ang = k * 2.4
        ga.ball(a, (math.cos(ang) * .2 * (k % 3) / 1.6, .30 + .03 * (k % 2), -.48 + math.sin(ang) * .2), (.085, .085, .085), "egg", "body")
    for x in (-.14, 0, .14):
        ga.part_like(a, bone="body", shape="taper", **{"from": [x, .18, .04], "to": [x * 1.8, .42, -.04]},
                     radius=.04, radius2=.004, material="spidm")
        ga.ball(a, (x * .8, .17, .24), (.03, .03, .02), "eyepu", "body")
    if anim == "reposo":
        bone(a, "body", (2 * wave, 0, 0), (0, .03 * wave, 0))
    elif anim == "aviso":
        bone(a, "body", (-10 - 12 * i, 0, 0), (0, .04 * i, -.05 * i))
    elif anim == "golpe":
        bone(a, "body", (10 + 8 * i, 0, 0), (0, -.08, .16 + .08 * i))
    elif anim == "caida":
        bone(a, "body", (0, 0, 40 * i), (0, -.08 * i, 0))
    return scale(a, 1.6)


def alpha(anim, i):
    atk = anim == "golpe" or (anim == "aviso" and i == 2)
    wave = math.sin(i * math.tau / 4)
    P = ga.qpose(angry=anim in ("aviso", "golpe"), breathe=.3 * wave if anim == "reposo" else 0.0)
    if anim == "reposo":
        P.update(dy=.012 * wave, head=2 * wave, tail=-20 + 10 * wave)
    elif anim == "aviso":
        P.update(dy=-.05 - .03 * i, pitch=4 + 3 * i, neck=10 + 6 * i, tail=20 + 12 * i, jaw=10 + 12 * i, reach=.3 * i)
    elif anim == "golpe":
        P.update(dy=.08 - .08 * i, dz=.18 + .1 * i, pitch=-8 + 12 * i, jaw=38 - 18 * i, reach=1.0, tail=35)
    elif anim == "caida":
        P.update(dy=-.12 * i, roll=26 * i, eyes="closed", legs=None, head=10 * i)
    a = ga.quad_frame("wolf", P)
    remap = {"wolf": "white_fur", "wolfd": "white_dk", "wolfl": "white_fur"}
    for p in a["parts"]:
        if p["material"] in remap:
            p["material"] = remap[p["material"]]
        if p["material"] == "eyeyel":
            p["material"] = "eyecy"
    for m in ("white_fur", "white_dk"):
        a["materials"][m] = {"ramp": ge.MATS[m]}
    a["materials"]["eyecy"] = {"ramp": [ge.FLAT["eyecy"]], "keep": True}
    # melena y cicatriz de alfa
    for k in range(11):
        ang = -1.9 + k * .38
        ga.part_like(a, bone="neck", shape="taper", **{"from": [math.sin(ang) * .12, math.cos(ang) * .12, 0],
                     "to": [math.sin(ang) * .27, math.cos(ang) * .27, -.14]}, radius=.06, radius2=.004,
                     material="white_fur" if k % 2 else "white_dk")
    return scale(a, 2.1)


def toad(anim, i):
    m = ge.M("jefe_fangal", (1.1, 1.0))
    wave = math.sin(i * math.tau / 4)
    crouch = {"reposo": .025 * wave, "aviso": -.07 - .05 * i, "golpe": .16 - .10 * i, "caida": -.09 * i}[anim]
    m.bone("body", "root", (0, .55 + crouch, 0), ({"aviso": -6 * i, "golpe": 10, "caida": 0}.get(anim, 0), 0, 8 * i if anim == "caida" else 0))
    m.E("body", (0, .05, -.08), (.72, .48, .70), "toad")
    m.E("body", (0, -.12, .16), (.58, .34, .52), "toadb")
    m.E("body", (0, .34, -.20), (.58, .26, .50), "mud")
    for k in range(9):      # verrugas y juncos en el lomo
        ang = k * 2.4
        x, z = math.cos(ang) * .38 * (.5 + (k % 3) / 4), -.2 + math.sin(ang) * .38
        m.E("body", (x, .52, z), (.085, .07, .085), "moss")
        if k % 2 == 0:
            m.T("body", (x, .5, z), (x * 1.5 + .04 * wave, .98 + .08 * (k % 4), z - .12), .03, .012, "reed")
            m.E("body", (x * 1.5 + .04 * wave, 1.0 + .08 * (k % 4), z - .12), (.045, .10, .045), "bark")
    gape = 0.0 if anim != "golpe" else 1.0
    m.bone("head", "body", (0, .12, .52), (-18 if anim == "aviso" else 0, 0, 0))
    m.E("head", (0, .06, .04), (.54, .26, .36), "toad")
    m.bone("jaw", "head", (0, -.14, -.04), (34 * gape + (6 * i if anim == "aviso" else 0), 0, 0))
    m.E("jaw", (0, -.05, .12), (.50, .13, .32), "toadb")
    if gape:
        m.E("jaw", (0, .04, .16), (.40, .05, .24), "mouth")
        m.T("jaw", (0, .06, .3), (.06, .02, .9 + .5 * i), .09, .05, "mouth")
        m.E("jaw", (.06, .02, .92 + .5 * i), (.13, .08, .11), "mouth")
    elif anim == "aviso":
        m.E("jaw", (0, -.12 - .02 * i, .10), (.34 + .05 * i, .18 + .04 * i, .26), "toadb")   # papo hinchado
    for s, _ in ge.both():
        m.E("head", (s * .28, .30, .10), (.17, .15, .15), "toad")
        m.E("head", (s * .29, .33, .21), (.10, .09 if anim != "caida" else .02, .06), "eyeyel")
        m.E("head", (s * .29, .33, .265), (.022, .075 if anim != "caida" else .01, .02), "eye")
        m.T("body", (s * .50, -.05, .28), (s * .74, -.34 - crouch, .46), .16, .11, "toad")
        m.T("body", (s * .74, -.34 - crouch, .46), (s * .70, -.52 - crouch, .72), .11, .07, "toad")
        for dx in (-.11, 0, .11):
            m.T("body", (s * .70, -.52 - crouch, .72), (s * .70 + dx, -.54 - crouch, .95), .045, .02, "toadb")
        m.E("body", (s * .62, -.18, -.34), (.28, .30, .40), "toad")
        m.T("body", (s * .72, -.38 - crouch, -.55), (s * .86, -.52 - crouch, -.02), .12, .06, "toad")
    return scale(m.asset(), 1.25)


def angler(anim, i):
    """La Farolera: serpiente de las profundidades que asoma del agua con un farol sobre la cabeza."""
    m = ge.M("jefe_farolera", (1.2, 1.1))
    wave = math.sin(i * math.tau / 4)
    rise = {"reposo": .06 * wave, "aviso": .12 + .10 * i, "golpe": -.05 - .12 * i, "caida": -.22 * i}[anim]
    lean = {"reposo": 0, "aviso": -.10 - .06 * i, "golpe": .34 + .14 * i, "caida": .1 * i}[anim]
    for k in range(10):     # espuma y aros del cuerpo
        ang = k * math.tau / 10 + i * .25
        m.E("root", (math.cos(ang) * .72, .05, math.sin(ang) * .62), (.20 + .04 * (k % 2), .07, .18), "foam")
    for x, z, h in ((-.82, -.55, .46), (.62, -.92, .34)):
        m.T("root", (x - .2, .0, z), (x, h + .06 * wave, z), .13, .15, "abys")
        m.T("root", (x, h + .06 * wave, z), (x + .24, .0, z), .15, .12, "abys")
        m.T("root", (x, h + .1, z), (x, h + .34, z - .06), .10, .004, "fin")
    neck = [(0, 0, -.30), (0, .55 + rise * .5, -.42), (0, 1.05 + rise, -.22 + lean * .4), (0, 1.34 + rise, .08 + lean)]
    radii = [.38, .30, .25, .23]
    for k in range(3):
        m.T("root", neck[k], neck[k + 1], radii[k], radii[k + 1], "abys")
        m.T("root", (0, neck[k][1], neck[k][2] + radii[k] * .55), (0, neck[k + 1][1], neck[k + 1][2] + radii[k + 1] * .55),
            radii[k] * .62, radii[k + 1] * .62, "abysb")
        m.T("root", (0, neck[k + 1][1], neck[k + 1][2] - radii[k + 1]), (0, neck[k + 1][1] + .2, neck[k + 1][2] - radii[k + 1] - .3),
            .12, .004, "fin")
    hx, hy, hz = neck[-1]
    m.bone("head", "root", (hx, hy + .05, hz + .06), ({"aviso": -14, "golpe": 14, "caida": 34 * i / 3}.get(anim, 0), 0, 0))
    gape = {"reposo": 8, "aviso": 20 + 10 * i, "golpe": 46, "caida": 14}[anim]
    m.E("head", (0, .09, .12), (.40, .24, .42), "abys")
    m.bone("jaw", "head", (0, -.08, -.02), (gape, 0, 0))
    m.E("jaw", (0, -.06, .24), (.34, .12, .38), "abysb")
    m.E("jaw", (0, .03, .25), (.27, .04, .29), "mouth")
    for s, _ in ge.both():
        for k in range(3):
            m.T("head", (s * (.24 - .06 * k), -.05, .34 + .08 * k), (s * (.24 - .06 * k), -.22, .36 + .08 * k), .038, .004, "tooth")
            m.T("jaw", (s * (.22 - .06 * k), .0, .34 + .08 * k), (s * (.22 - .06 * k), .15, .34 + .08 * k), .03, .004, "tooth")
        m.E("head", (s * .25, .18, .36), (.095, .09 if anim != "caida" else .02, .07), "eyecy")
        m.T("head", (s * .32, .08, 0), (s * .80, .30 + .06 * wave, -.22), .10, .004, "fin")
        m.T("head", (s * .32, .00, 0), (s * .70, -.02 + .04 * wave, -.26), .09, .004, "fin")
    lit = anim != "caida" and not (anim == "aviso" and i == 1)     # el farol parpadea antes de morder
    tip = (.05 * wave, .74, .58 + .1 * (anim == "golpe"))
    m.T("head", (0, .28, .10), (0, .72, .22), .035, .025, "abys")
    m.T("head", (0, .72, .22), tip, .025, .018, "abys")
    m.E("head", tip, (.14, .14, .14), "wisp" if lit else "abysb")
    if lit:
        for k in range(6):
            a = k * math.tau / 6 + i * .5
            m.E("head", (tip[0] + math.cos(a) * .23, tip[1] + math.sin(a) * .23, tip[2]), (.028, .028, .028), "wisp2")
    return scale(m.asset(), 1.4)


BOSSES = {"bosque": spirit, "montana": golem, "cuevas": spider, "nieve": alpha, "pantano": toad, "mar": angler}
ANIMS = (("reposo", 4), ("aviso", 3), ("golpe", 2), ("caida", 4), ("calma", 4))


def sapling(grown):
    m = ge.M("brote", (.3, .3))
    for k in range(9):
        ang = k * math.tau / 9
        m.E("root", (math.cos(ang) * .34, .04, math.sin(ang) * .34), (.07, .05, .07), "rock" if not grown else "moss")
    m.E("root", (0, .03, 0), (.26, .06, .26), "board")
    if grown:
        m.T("root", (0, 0, 0), (0, .55, 0), .07, .04, "bark")
        m.E("root", (0, .72, 0), (.30, .28, .28), "leaf")
        m.E("root", (-.14, .60, .08), (.18, .16, .16), "moss")
        m.E("root", (.15, .84, .04), (.16, .15, .15), "leaf")
    else:
        m.T("root", (0, 0, 0), (0, .24, 0), .03, .02, "bark")
        for s, _ in ge.both():
            m.E("root", (s * .10, .27, 0), (.11, .045, .07), "slg", (0, 0, s * 28))
        m.E("root", (0, .55, 0), (.05, .05, .05), "eyeyel")     # luz que señala dónde plantar
        m.E("root", (0, .70, 0), (.025, .025, .025), "eyeyel")
    return m.asset()


def build(cli, tmp, pool, sid, make):
    anims = [(n, c) for n, c in ANIMS if n != "calma" or sid == "bosque"]
    jobs = {(n, i): pool.submit(ga.render, cli, make(n, i), tmp, "%s_%s%d" % (sid, n, i)) for n, c in anims for i in range(c)}
    frames = {k: j.result() for k, j in jobs.items()}
    # recorte común: cuánto sobresale cada dibujo a los cuatro lados del ancla
    l = t = r = b = 1
    for views in frames.values():
        for im, ax, ay in views.values():
            box = im.getbbox()
            if box:
                l, t = max(l, ax - box[0]), max(t, ay - box[1])
                r, b = max(r, box[2] - ax), max(b, box[3] - ay)
    w, h = l + r, t + b
    cols = max(c for _, c in anims)
    atlas = Image.new("RGBA", (w * cols, h * 8 * len(anims)))
    rows = {}
    for row, (n, c) in enumerate(anims):
        for v, d in enumerate(ga.DIRS):
            for i in range(c):
                im, ax, ay = frames[(n, i)][d]
                cell = Image.new("RGBA", (w, h))
                cell.paste(im, (l - ax, t - ay))
                atlas.paste(cell, (i * w, (row * 8 + v) * h))
        rows[n] = {"row": row * 8, "frames": c, "fps": 6}
    atlas.save(os.path.join(OUT, sid + ".png"), optimize=True)
    return {"hoja": sid + ".png", "cuadro": [w, h], "ancla": [l, t], "anims": rows}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", default="build/pixmotor-cli")
    ap.add_argument("--solo", default="", help="ids separados por comas (no reescribe anim.json)")
    args = ap.parse_args()
    cli = os.path.abspath(args.cli)
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp, ThreadPoolExecutor(os.cpu_count()) as pool:
        only = [s for s in args.solo.split(",") if s]
        data = {sid: build(cli, tmp, pool, sid, make) for sid, make in BOSSES.items() if not only or sid in only}
        for name, grown in (("brote", False), ("arbolito", True)):
            im, _, _ = ga.render(cli, sapling(grown), tmp, name)["down"]
            im.crop(im.getbbox()).save(os.path.join(OUT, name + ".png"))
    if not only:
        with open(os.path.join(OUT, "anim.json"), "w") as fh:
            json.dump({"px_por_m": ge.PPM, "filas": list(ga.DIRS), "jefes": data}, fh, indent=1)


if __name__ == "__main__":
    main()
