#!/usr/bin/env python3
"""Genera las recetas y entradas de panales, avisperos, colmenas e iconos apícolas.

Uso: python3 catalog/tools/gen_colmenas/gen.py   (reescribe catalog/{recipes,entries}/naturaleza/colmenas/)
Las piezas se modelan en metros (1 unidad = 1 m). El origen del modelo es el PUNTO DE ANCLAJE:
rama/roca/alero -> donde el nido cuelga; tronco -> centro de la boca; suelo -> base.
"""
import json, math, os

CAT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

WAX = ["#b0741a", "#e0a82c", "#f8cc4c", "#ffe88a"]
WAX2 = ["#96600e", "#c48a1c", "#e4ae34", "#f8d060"]
PALE = ["#8a704a", "#bca074", "#dcc496", "#f2e2bc"]
PALE2 = ["#745c3a", "#a48860", "#c4a87a", "#e0caa0"]
DEAD = ["#3a322c", "#5a5046", "#7c7062", "#9e9280"]
DEAD2 = ["#2c2622", "#463e36", "#62584c", "#80766a"]
HONEY = ["#9a4c00", "#d8860a", "#f8b81c", "#ffe678"]
CELL = ["#6a3806", "#82480a", "#9a5a10"]
PAPER = ["#5c544c", "#8a8072", "#b2a794", "#d6ccb6"]
PAPER2 = ["#463e38", "#6c6256", "#918674", "#b4a892"]
STRAW = ["#765012", "#ac8028", "#d6aa46", "#f2ce72"]
STRAW2 = ["#5e3e0e", "#8a6420", "#b28a36", "#d0ac54"]
BEE_Y = ["#b07800", "#f0b400", "#ffd830"]
BEE_D = ["#140e0a", "#261c12", "#3a2c1c"]
WASP_Y = ["#c09000", "#ffd000", "#fff060"]

STATES = [("lleno", "Lleno de miel"), ("vacio", "Vacío"), ("danado", "Dañado / recolectado"), ("abandonado", "Abandonado")]
SIZES = [("pequeno", "Pequeño"), ("mediano", "Mediano"), ("grande", "Grande")]

def r(v):
    return round(v, 4)

def enum(pid, label, opts, default, group):
    return {"id": pid, "label_es": label, "type": "enum", "options": [{"id": a, "label_es": b} for a, b in opts],
            "default": default, "group": group}

def boolp(pid, label, default, group):
    return {"id": pid, "label_es": label, "type": "bool", "default": default, "group": group}

def ell(pid, pos, size, mat, bone="nest", cond=None, rot=None):
    p = {"id": pid, "bone": bone, "shape": "ellipsoid", "pos": [r(v) for v in pos], "size": [r(v) for v in size], "material": mat}
    if cond: p["if"] = cond
    if rot: p["rot"] = rot
    return p

def box(pid, pos, size, mat, bone="nest", cond=None, rot=None):
    p = ell(pid, pos, size, mat, bone, cond, rot); p["shape"] = "box"; return p

def cap(pid, a, b, rad, mat, bone="nest", cond=None):
    p = {"id": pid, "bone": bone, "shape": "capsule", "from": [r(v) for v in a], "to": [r(v) for v in b], "radius": r(rad), "material": mat}
    if cond: p["if"] = cond
    return p

def fr(pid, a, b, r0, r1, mat, bone="nest", cond=None):
    p = cap(pid, a, b, r0, mat, bone, cond); p["shape"] = "frustum"; p["radius2"] = r(r1); return p

def AND(*c):
    return "&&".join("(%s)" % x for x in c if x) or None

def mats(extra=None):
    m = {"wax": WAX, "wax2": WAX2, "pale": PALE, "pale2": PALE2, "dead": DEAD, "dead2": DEAD2, "honey": HONEY, "cell": CELL,
         "paper": PAPER, "paper2": PAPER2, "straw": STRAW, "straw2": STRAW2, "bee_y": BEE_Y, "bee_d": BEE_D, "wasp_y": WASP_Y,
         "bark": "bark", "wood": "wood", "wood_l": "wood_light", "stone": "stone", "moss": "moss", "dirt": "dirt",
         "ink": "ink", "white": "white", "plaster": ["#8a7a62", "#b8a888", "#d8cab0", "#ece2cc"],
         "crate": ["#7a5428", "#a87c42", "#ca9e5e", "#e4c084"], "leaf": "leaf_green", "glass": "glass", "cloth": "cloth_red", "gold": "gold"}
    if extra: m.update(extra)
    return m

def used_materials(parts, extra=None):
    m = mats(extra)
    names = []
    for p in parts:
        if p["material"] not in names: names.append(p["material"])
    return {n: {"ramp": m[n]} for n in names}

def recipe(rid, label, tags, params, bones, parts, clips, shadow=True, extra=None):
    out = {"id": rid, "label_es": label, "tags": tags, "weathering": True, "params": params, "bones": bones,
           "parts": parts, "materials": used_materials(parts, extra), "animations": clips}
    if not shadow:
        out["shadow"] = {"rx": 0.01, "rz": 0.01, "off": [-4000, -4000]}
    return out

def bee(pid, pos, cond=None, wasp=False, flip=1):
    """Abeja posada: mancha de 2 px (abdomen claro + cabeza oscura)."""
    x, y, z = pos
    a, b = ("wasp_y", "bee_d") if wasp else ("bee_d", "bee_y")
    return [ell(pid + "_a", (x, y, z), (0.062, 0.048, 0.035), a, pid, cond),
            ell(pid + "_h", (x - 0.012 * flip, y, z + 0.03), (0.026, 0.05, 0.025), b, pid, cond)]

def bee_bones(bones, n, prefix="bee"):
    for i in range(n):
        bones["%s%d" % (prefix, i)] = {"parent": "nest"}

def clips(nbees):
    c = [{"name": "idle", "animator": "static"}]
    if nbees:
        c.append({"name": "zumbido", "animator": "bob", "params": {"bones": ["bee*"], "amp": 0.035, "freq": 2, "spread": 1.7},
                  "frames": 8, "fps": 10})
    c.append({"name": "golpe", "animator": "shake", "params": {"bones": ["nest"], "amp": 5, "cycles": 3, "decay": 4}, "frames": 6, "fps": 14})
    return c

# ------------------------------------------------------------------ panal silvestre (láminas colgantes)
# (x, z, semiancho, alto) de cada lámina, por tamaño
SHEETS = {
    "pequeno": [(-0.085, -0.02, 0.085, 0.27), (0.085, -0.02, 0.085, 0.25), (0.0, 0.05, 0.095, 0.34)],
    "mediano": [(-0.17, -0.04, 0.10, 0.36), (0.17, -0.04, 0.10, 0.40), (-0.07, 0.03, 0.12, 0.55), (0.08, 0.08, 0.11, 0.44)],
    "grande": [(-0.27, -0.06, 0.12, 0.46), (0.27, -0.06, 0.12, 0.52), (-0.13, 0.02, 0.14, 0.72), (0.13, 0.00, 0.13, 0.62), (0.01, 0.09, 0.14, 0.82)],
}
DEPTH = 0.045

def comb_parts(prefix="", y0=0.0, z0=0.0, only_cond=None, scale=1.0):
    parts = []
    for sz, sheets in SHEETS.items():
        sc = AND(only_cond, "size=='%s'" % sz)
        for k, (x, z, a, h) in enumerate(sheets):
            x, z, a, h = x * scale, z * scale, a * scale, h * scale
            last = k == len(sheets) - 1
            missing = k == 1 or last      # láminas que quedan rotas al recolectar
            for st, m, m2, frac in (("lleno", "wax", "wax2", 1.0), ("vacio", "pale", "pale2", 0.92), ("danado", "wax", "wax2", 0.42),
                                    ("abandonado", "dead", "dead2", 0.85)):
                if st == "danado" and not missing:
                    frac = 1.0
                hh = h * frac
                cond = AND(sc, "estado=='%s'" % st)
                mat = m if k % 2 == 0 or last else m2
                cy = y0 - hh * 0.46
                if st != "abandonado":      # ribete oscuro: separa las láminas entre sí
                    parts.append(ell("%sR%s%d_%s" % (prefix, sz, k, st), (x, cy, z0 + z - 0.014), (a + 0.035, hh * 0.54 + 0.035, DEPTH * 0.8), "cell", cond=cond))
                parts.append(ell("%sS%s%d_%s" % (prefix, sz, k, st), (x, cy, z0 + z), (a, hh * 0.54, DEPTH), mat, cond=cond))
                if st == "danado" and missing:   # borde desgarrado: dientes
                    for j, dx in enumerate((-0.6, 0.05, 0.62)):
                        parts.append(ell("%sT%s%d_%d" % (prefix, sz, k, j), (x + dx * a, y0 - hh * (0.86 + 0.14 * (j % 2)), z0 + z + 0.01),
                                         (0.026, 0.05, 0.026), "cell" if j == 1 else mat, cond=cond))
                # celdas en tresbolillo sobre la cara frontal
                row = 0
                yy = y0 - 0.12
                while yy > y0 - hh * 0.9:
                    xx = x - a + 0.075 + (0.075 if row % 2 else 0.0)
                    col = 0
                    while xx < x + a - 0.05:
                        u = (xx - x) / a; v = (yy - cy) / (hh * 0.54)
                        q = 1 - u * u - v * v
                        if q > 0.22:
                            zz = z0 + z + DEPTH * math.sqrt(q) - 0.006
                            h_id = (row * 7 + col * 3 + k) % 5
                            cm = "cell"
                            if st == "lleno" and h_id in (0, 3) and yy < y0 - hh * 0.35: cm = "honey"
                            if st == "abandonado": cm = "dead2" if h_id else "ink"
                            if not (st == "lleno" and h_id == 1):
                                parts.append(ell("%sC%s%d_%s_%d_%d" % (prefix, sz, k, st, row, col), (xx, yy, zz),
                                                 (0.04, 0.042, 0.022), cm, cond=cond))
                        xx += 0.15; col += 1
                    yy -= 0.14; row += 1
                if st == "lleno" and k in (0, len(sheets) - 1, 2):
                    drip = 0.07 + 0.03 * (k % 3)
                    parts.append(cap("%sD%s%d" % (prefix, sz, k), (x + 0.01, y0 - hh * 0.95, z0 + z + 0.02),
                                     (x + 0.01, y0 - hh - drip, z0 + z + 0.02), 0.022, "honey", cond=cond))
                    parts.append(ell("%sG%s%d" % (prefix, sz, k), (x + 0.01, y0 - hh - drip - 0.05, z0 + z + 0.02),
                                     (0.026, 0.034, 0.026), "honey", cond=cond))
        a_top = {"pequeno": 0.16, "mediano": 0.26, "grande": 0.37}[sz] * scale
        for st, m in (("lleno", "wax2"), ("vacio", "pale2"), ("danado", "wax2"), ("abandonado", "dead2")):
            parts.append(ell("%stop_%s_%s" % (prefix, sz, st), (0, y0 - 0.025, z0), (a_top, 0.05, 0.085), m, cond=AND(sc, "estado=='%s'" % st)))
    return parts

def comb_bees(bones, parts, y0=0.0, z0=0.0, cond=None):
    spots = {"pequeno": [(-0.09, -0.11), (0.05, -0.22), (0.12, -0.07)],
             "mediano": [(-0.2, -0.14), (0.04, -0.34), (0.18, -0.19), (-0.06, -0.07), (-0.1, -0.44)],
             "grande": [(-0.3, -0.18), (0.02, -0.5), (0.27, -0.26), (-0.08, -0.1), (-0.14, -0.55), (0.15, -0.4), (0.08, -0.7), (-0.33, -0.34)]}
    bee_bones(bones, 8)
    for sz, pts in spots.items():
        for i, (x, y) in enumerate(pts):
            c = AND(cond, "abejas", "size=='%s'" % sz, "estado=='lleno'||estado=='vacio'||(estado=='danado'&&%d<3)" % i)
            for p in bee("bee%d" % i, (x, y0 + y, z0 + 0.15), c, flip=1 if i % 2 else -1):
                p["id"] += "_" + sz
                parts.append(p)

def common_params(soporte=True, state_default="lleno"):
    return [enum("size", "Tamaño (rendimiento de miel)", SIZES, "mediano", "forma"),
            enum("estado", "Estado", STATES, state_default, "estado"),
            boolp("abejas", "Abejas posadas", True, "estado"),
            boolp("soporte", "Dibujar soporte (rama, tronco, roca...)", soporte, "montaje")]

def hive_comb_branch():
    bones = {"root": {}, "nest": {"parent": "root"}}
    parts = []
    parts += [cap("rama", (-0.52, 0.075, -0.02), (0.5, 0.11, -0.02), 0.07, "bark", "root", "soporte"),
              cap("ramita", (0.3, 0.1, -0.02), (0.52, 0.24, 0.0), 0.03, "bark", "root", "soporte"),
              ell("h1", (0.53, 0.27, 0.0), (0.09, 0.05, 0.06), "leaf", "root", "soporte"),
              ell("h2", (-0.5, 0.14, 0.02), (0.08, 0.05, 0.06), "leaf", "root", "soporte")]
    parts += comb_parts()
    comb_bees(bones, parts)
    return recipe("hive.comb_branch", "Panal silvestre colgado de rama", ["panal", "abejas", "rama"], common_params(), bones, parts, clips(8), shadow=False)

def hive_comb_rock():
    bones = {"root": {}, "nest": {"parent": "root"}}
    parts = []
    s = "soporte"
    for i, (x, y, z, a, b, c) in enumerate([(0.0, 0.3, -0.16, 0.56, 0.26, 0.24), (-0.4, 0.2, -0.2, 0.3, 0.22, 0.2), (0.42, 0.24, -0.18, 0.28, 0.2, 0.2),
                                            (-0.55, -0.12, -0.28, 0.17, 0.42, 0.16), (-0.52, -0.55, -0.26, 0.24, 0.3, 0.18)]):
        parts.append(ell("roca%d" % i, (x, y, z), (a, b, c), "stone", "root", s))
    parts.append(box("labio", (0.0, 0.1, -0.06), (0.42, 0.055, 0.17), "stone", "root", s))
    parts.append(ell("musgo1", (-0.15, 0.55, -0.12), (0.24, 0.045, 0.14), "moss", "root", s))
    parts.append(ell("musgo2", (0.36, 0.42, -0.12), (0.14, 0.035, 0.1), "moss", "root", s))
    parts.append(box("grieta", (0.18, 0.3, 0.08), (0.008, 0.11, 0.004), "ink", "root", s, rot=[0, 0, 28]))
    parts += comb_parts()
    comb_bees(bones, parts)
    return recipe("hive.comb_rock", "Panal bajo saliente de roca", ["panal", "abejas", "roca"], common_params(), bones, parts, clips(8), shadow=False)

def hive_comb_wall():
    bones = {"root": {}, "nest": {"parent": "root"}}
    s = "soporte"
    parts = [box("muro", (0, -0.34, -0.26), (0.56, 0.5, 0.05), "plaster", "root", s)]
    for i, x in enumerate((-0.35, 0.35)):
        parts.append(box("junta%d" % i, (x * 1.45, -0.34, -0.205), (0.024, 0.49, 0.008), "wood", "root", s))
    parts += [box("viga", (0, 0.07, -0.08), (0.62, 0.065, 0.19), "wood", "root", s),
              box("canto", (0, 0.15, -0.06), (0.66, 0.025, 0.24), "bark", "root", s)]
    parts += comb_parts()
    comb_bees(bones, parts)
    return recipe("hive.comb_wall", "Panal bajo alero, muro o cerca", ["panal", "abejas", "alero", "muro"], common_params(), bones, parts, clips(8), shadow=False)

# ------------------------------------------------------------------ hueco en el tronco
def hive_comb_hollow():
    bones = {"root": {}, "nest": {"parent": "root"}}
    s = "soporte"
    parts = [fr("tronco", (0, -0.85, -0.3), (0, 0.8, -0.3), 0.36, 0.31, "bark", "root", s),
             fr("raiz", (0, -0.95, -0.3), (0, -0.75, -0.3), 0.46, 0.36, "bark", "root", s),
             ell("corte", (0, 0.8, -0.3), (0.29, 0.035, 0.29), "wood_l", "root", s),
             ell("corte2", (0, 0.838, -0.3), (0.15, 0.008, 0.15), "wood", "root", s)]
    for i, (x, y0, y1) in enumerate([(-0.24, -0.6, -0.1), (0.25, -0.2, 0.35), (-0.18, 0.4, 0.68), (0.14, -0.72, -0.45)]):
        parts.append(cap("veta%d" % i, (x, y0, -0.02), (x + 0.02, y1, -0.02), 0.018, "dirt", "root", s))
    dims = {"pequeno": (0.18, 0.25), "mediano": (0.24, 0.35), "grande": (0.29, 0.43)}
    combs = {"pequeno": [(-0.065, 0.15, 0.08, 0.26), (0.07, 0.11, 0.075, 0.3)],
             "mediano": [(-0.12, 0.22, 0.09, 0.35), (0.12, 0.21, 0.085, 0.3), (0.0, 0.26, 0.095, 0.47)],
             "grande": [(-0.16, 0.28, 0.1, 0.47), (0.16, 0.27, 0.095, 0.42), (-0.04, 0.33, 0.11, 0.6), (0.09, 0.25, 0.095, 0.52)]}
    for sz, (a, b) in dims.items():
        c = "size=='%s'" % sz
        parts.append(ell("labio_%s" % sz, (0, 0, -0.01), (a + 0.065, b + 0.065, 0.07), "wood", "root", c))
        parts.append(ell("boca_%s" % sz, (0, 0, 0.035), (a, b, 0.055), "ink", "root", c))
        for st, m, m2, frac in (("lleno", "wax", "wax2", 1.0), ("vacio", "pale", "pale2", 0.9), ("danado", "wax", "wax2", 0.45),
                                ("abandonado", "dead", "dead2", 0.7)):
            cond = AND(c, "estado=='%s'" % st)
            for k, (x, top, hw, h) in enumerate(combs[sz]):
                h2 = h * frac
                if st == "abandonado" and k == 1: continue
                zc = 0.09 + 0.004 * k
                parts.append(ell("H%s%s%d" % (sz, st, k), (x, top - h2 / 2, zc), (hw, h2 / 2, 0.02), m if k % 2 == 0 else m2, cond=cond))
                for row in range(int(h2 / 0.11)):
                    parts.append(ell("HC%s%s%d_%d" % (sz, st, k, row), (x + (0.025 if row % 2 else -0.025), top - 0.07 - row * 0.11, zc + 0.018),
                                     (0.045, 0.027, 0.02), "honey" if st == "lleno" and row % 2 else ("ink" if st == "abandonado" else "cell"), cond=cond))
        parts.append(cap("miel_%s" % sz, (0.02, -b * 0.9, 0.09), (0.025, -b - 0.2, 0.08), 0.024, "honey", cond=AND(c, "estado=='lleno'")))
        parts.append(ell("gota_%s" % sz, (0.025, -b - 0.25, 0.08), (0.032, 0.04, 0.03), "honey", cond=AND(c, "estado=='lleno'")))
        parts.append(cap("tela_%s" % sz, (-a * 0.8, b * 0.5, 0.13), (a * 0.75, -b * 0.3, 0.13), 0.008, "white", cond=AND(c, "estado=='abandonado'")))
    bee_bones(bones, 8)
    for i, (x, y) in enumerate([(-0.34, 0.14), (0.31, 0.2), (0.08, -0.04), (-0.12, -0.3), (0.28, -0.26), (-0.27, 0.4)]):
        parts += bee("bee%d" % i, (x, y, 0.15), AND("abejas", "estado!='abandonado'", "size!='pequeno'||%d<3" % i, "estado!='danado'||%d<3" % i),
                     flip=1 if i % 2 else -1)
    return recipe("hive.comb_hollow", "Panal en hueco de tronco", ["panal", "abejas", "tronco"], common_params(), bones, parts, clips(8), shadow=False)

# ------------------------------------------------------------------ abejorros: nido en el suelo
def hive_burrow():
    bones = {"root": {}, "nest": {"parent": "root"}}
    parts = [ell("monte", (0, 0.0, 0), (0.34, 0.13, 0.28), "dirt"), ell("monte2", (-0.16, 0.0, 0.08), (0.2, 0.08, 0.17), "dirt"),
             ell("aro", (0.03, 0.09, 0.18), (0.15, 0.085, 0.085), "wood_l"), ell("boca", (0.03, 0.095, 0.235), (0.11, 0.06, 0.05), "ink")]
    for i, (x, z) in enumerate([(-0.34, -0.04), (0.32, -0.1), (-0.06, -0.26)]):
        for j, dx in enumerate((-0.035, 0.03)):
            parts.append(cap("brizna%d_%d" % (i, j), (x, 0.02, z), (x + dx * 2, 0.15 + 0.03 * j, z), 0.012, "leaf"))
    pots = [(-0.1, 0.13, 0.22), (0.17, 0.09, 0.24), (0.24, 0.05, 0.22), (-0.17, 0.08, 0.25), (-0.02, 0.17, 0.13)]
    n = {"pequeno": 2, "mediano": 3, "grande": 5}
    for i, (x, y, z) in enumerate(pots):
        c = "size!='pequeno'||%d<2" % i if i >= 2 else None
        if i >= 3: c = "size=='grande'"
        parts.append(ell("pote%d" % i, (x, y, z), (0.046, 0.046, 0.04), "wax", cond=AND(c, "estado=='lleno'")))
        parts.append(ell("miel%d" % i, (x, y + 0.03, z + 0.015), (0.026, 0.022, 0.025), "honey", cond=AND(c, "estado=='lleno'")))
        parts.append(ell("vac%d" % i, (x, y, z), (0.046, 0.046, 0.04), "pale", cond=AND(c, "estado=='vacio'")))
        parts.append(ell("vach%d" % i, (x, y + 0.028, z + 0.018), (0.022, 0.02, 0.022), "cell", cond=AND(c, "estado=='vacio'")))
        parts.append(ell("roto%d" % i, (x * 1.5, 0.025, z + 0.1), (0.045, 0.022, 0.035), "pale", cond=AND(c, "estado=='danado'")))
    parts.append(box("hoyo", (-0.05, 0.11, 0.12), (0.1, 0.035, 0.09), "ink", cond="estado=='danado'", rot=[0, 25, 0]))
    for i, (x, y, z) in enumerate([(-0.12, 0.13, 0.19), (0.16, 0.12, 0.2), (0.02, 0.16, 0.14)]):
        parts.append(ell("hoja%d" % i, (x, y, z), (0.09, 0.025, 0.06), "dead", cond="estado=='abandonado'"))
    bee_bones(bones, 5)
    for i, (x, y) in enumerate([(0.06, 0.13), (-0.2, 0.2), (0.22, 0.24), (-0.05, 0.3), (0.3, 0.12)]):
        c = AND("abejas", "estado=='lleno'||estado=='vacio'||(estado=='danado'&&%d<2)" % i, "size!='pequeno'||%d<2" % i)
        x_, y_, z_ = x, y, 0.3
        parts += [ell("bee%d_a" % i, (x_, y_, z_), (0.042, 0.036, 0.032), "bee_y", "bee%d" % i, c),
                  ell("bee%d_b" % i, (x_ - 0.012, y_, z_ + 0.008), (0.016, 0.04, 0.035), "bee_d", "bee%d" % i, c),
                  ell("bee%d_h" % i, (x_ + 0.05, y_, z_), (0.028, 0.028, 0.025), "bee_d", "bee%d" % i, c)]
    return recipe("hive.burrow", "Nido de abejorros en el suelo", ["abejorros", "madriguera", "suelo"], common_params(False), bones, parts, clips(5))

# ------------------------------------------------------------------ avispero de papel
def hive_wasp():
    bones = {"root": {}, "nest": {"parent": "root"}}
    parts = [cap("rama", (-0.42, 0.07, -0.02), (0.42, 0.09, -0.02), 0.065, "bark", "root", "soporte&&montaje=='rama'"),
             ell("h1", (0.43, 0.13, 0.0), (0.09, 0.05, 0.06), "leaf", "root", "soporte&&montaje=='rama'"),
             box("viga", (0, 0.065, -0.05), (0.45, 0.065, 0.17), "wood", "root", "soporte&&montaje=='alero'"),
             box("canto", (0, 0.145, -0.04), (0.49, 0.022, 0.21), "bark", "root", "soporte&&montaje=='alero'")]
    for sz, k in (("pequeno", 0.62), ("mediano", 1.0), ("grande", 1.38)):
        c = "size=='%s'" % sz
        for st, m, m2 in (("lleno", "paper", "paper2"), ("vacio", "paper", "paper2"), ("danado", "paper", "paper2"), ("abandonado", "dead", "dead2")):
            cond = AND(c, "estado=='%s'" % st)
            bands = [(-0.05, 0.09, 0.05), (-0.11, 0.15, 0.06), (-0.19, 0.19, 0.07), (-0.27, 0.2, 0.065), (-0.345, 0.17, 0.06), (-0.41, 0.11, 0.055)]
            for i, (y, a, h) in enumerate(bands):
                if st == "danado" and i >= 4: continue
                parts.append(ell("P%s%s%d" % (sz, st, i), (0, y * k, 0), (a * k, h * k, a * k * 0.8), m if i % 2 == 0 else m2, cond=cond))
            if st != "danado":
                parts.append(ell("boq%s%s" % (sz, st), (0.02 * k, -0.4 * k, 0.09 * k), (0.042 * k, 0.04 * k, 0.03), "ink", cond=cond))
            else:
                parts.append(ell("roto%s" % sz, (0, -0.31 * k, 0.05 * k), (0.16 * k, 0.045 * k, 0.14 * k), "ink", cond=cond))
                for j, x in enumerate((-0.11, 0.0, 0.11)):
                    parts.append(ell("celda%s%d" % (sz, j), (x * k, -0.32 * k, 0.17 * k), (0.026, 0.026, 0.02), "pale", cond=cond))
    bee_bones(bones, 6, "bee")
    for sz, k in (("pequeno", 0.62), ("mediano", 1.0), ("grande", 1.38)):
        for i, (x, y) in enumerate([(-0.17, -0.15), (0.12, -0.3), (0.24, -0.1), (-0.25, -0.34), (0.03, -0.5), (-0.05, -0.22)]):
            c = AND("abejas", "size=='%s'" % sz, "estado=='lleno'||estado=='danado'", "size!='pequeno'||%d<2" % i)
            for p in bee("bee%d" % i, (x * k, y * k, 0.19 * k + 0.02), c, wasp=True, flip=1 if i % 2 else -1):
                p["id"] += "_" + sz
                parts.append(p)
    params = common_params()
    params.append(enum("montaje", "Montaje", [("rama", "Rama"), ("alero", "Alero / muro")], "rama", "montaje"))
    return recipe("hive.wasp_paper", "Avispero de papel (hostil)", ["avispas", "avispero", "hostil"], params, bones, parts, clips(6), shadow=False)

# ------------------------------------------------------------------ colmenas de cultivo
def managed_params():
    return [enum("estado", "Estado", STATES, "lleno", "estado"), boolp("abejas", "Abejas en la piquera", True, "estado")]

def managed_bees(bones, parts, spots, z):
    bee_bones(bones, len(spots))
    for i, (x, y) in enumerate(spots):
        parts += bee("bee%d" % i, (x, y, z), AND("abejas", "estado!='abandonado'", "estado=='lleno'||%d<2" % i), flip=1 if i % 2 else -1)

def hive_skep():
    bones = {"root": {}, "nest": {"parent": "root"}}
    parts = [box("tabla", (0, 0.16, 0), (0.3, 0.025, 0.27), "wood", "root")]
    for i, (x, z) in enumerate([(-0.23, -0.2), (0.23, -0.2), (-0.23, 0.2), (0.23, 0.2)]):
        parts.append(box("pata%d" % i, (x, 0.07, z), (0.035, 0.07, 0.035), "wood", "root"))
    rings = [(0.235, 0.235), (0.315, 0.245), (0.395, 0.23), (0.475, 0.2), (0.55, 0.155), (0.615, 0.1)]
    for i, (y, a) in enumerate(rings):
        cond = "estado!='danado'||%d<4" % i if i >= 4 else None
        parts.append(ell("aro%d" % i, (0, y, 0), (a, 0.062, a), "straw" if i % 2 == 0 else "straw2", cond=cond))
    parts += [ell("moño", (0, 0.68, 0), (0.04, 0.045, 0.04), "straw2", cond="estado!='danado'"),
              ell("roto", (0.03, 0.54, 0.02), (0.14, 0.035, 0.13), "ink", cond="estado=='danado'"),
              ell("tapa_caida", (0.4, 0.06, 0.16), (0.13, 0.07, 0.13), "straw", "root", "estado=='danado'"),
              ell("piquera", (0, 0.235, 0.232), (0.07, 0.05, 0.028), "ink"),
              cap("miel", (0.12, 0.3, 0.22), (0.14, 0.2, 0.25), 0.026, "honey", cond="estado=='lleno'"),
              ell("charco", (0.15, 0.19, 0.25), (0.08, 0.018, 0.05), "honey", cond="estado=='lleno'"),
              ell("panal_asoma", (-0.12, 0.2, 0.22), (0.06, 0.035, 0.05), "wax", cond="estado=='lleno'"),
              ell("musgo", (-0.08, 0.57, 0.1), (0.13, 0.05, 0.1), "moss", cond="estado=='abandonado'"),
              ell("musgo2", (0.18, 0.3, 0.17), (0.08, 0.07, 0.07), "moss", cond="estado=='abandonado'"),
              ell("boquete", (0.12, 0.42, 0.19), (0.06, 0.05, 0.035), "ink", cond="estado=='abandonado'")]
    managed_bees(bones, parts, [(-0.06, 0.25), (0.1, 0.42), (-0.22, 0.5), (0.27, 0.33)], 0.3)
    return recipe("hive.skep", "Colmena de paja (skep)", ["colmena", "apicultura", "paja"], managed_params(), bones, parts, clips(4))

def hive_log():
    bones = {"root": {}, "nest": {"parent": "root"}}
    parts = [ell("piedra1", (-0.17, 0.05, 0.08), (0.13, 0.08, 0.13), "stone", "root"), ell("piedra2", (0.18, 0.05, -0.05), (0.14, 0.09, 0.13), "stone", "root"),
             fr("tronco", (0, 0.1, 0), (0, 0.82, 0), 0.23, 0.21, "bark"),
             fr("aro_bajo", (0, 0.16, 0), (0, 0.21, 0), 0.24, 0.24, "wood"),
             fr("aro_alto", (0, 0.68, 0), (0, 0.73, 0), 0.232, 0.232, "wood"),
             ell("corte", (0, 0.83, 0), (0.21, 0.025, 0.21), "wood_l"),
             fr("tejado", (0, 0.85, 0), (0, 1.02, 0), 0.34, 0.07, "straw", cond="estado!='danado'"),
             fr("tejado_borde", (0, 0.85, 0), (0, 0.885, 0), 0.355, 0.33, "straw2", cond="estado!='danado'"),
             fr("tejado_caido", (0.46, 0.0, 0.1), (0.5, 0.16, 0.1), 0.24, 0.05, "straw", "root", "estado=='danado'"),
             ell("abierto", (0, 0.855, 0.02), (0.16, 0.012, 0.16), "wax", cond="estado=='danado'"),
             ell("piquera", (0, 0.36, 0.222), (0.05, 0.055, 0.025), "ink"),
             box("repisa", (0, 0.29, 0.25), (0.09, 0.014, 0.05), "wood_l"),
             ell("piquera2", (-0.06, 0.55, 0.208), (0.025, 0.028, 0.018), "ink"),
             cap("miel", (0.04, 0.82, 0.21), (0.05, 0.62, 0.232), 0.028, "honey", cond="estado=='lleno'"),
             ell("gota", (0.052, 0.58, 0.245), (0.036, 0.045, 0.028), "honey", cond="estado=='lleno'"),
             cap("miel2", (-0.1, 0.82, 0.19), (-0.1, 0.74, 0.21), 0.022, "honey", cond="estado=='lleno'"),
             ell("musgo", (-0.08, 0.98, 0.05), (0.14, 0.05, 0.14), "moss", cond="estado=='abandonado'"),
             ell("musgo2", (0.14, 0.18, 0.18), (0.1, 0.1, 0.07), "moss", cond="estado=='abandonado'"),
             box("grieta", (0.09, 0.5, 0.21), (0.012, 0.17, 0.006), "ink", cond="estado=='abandonado'||estado=='danado'", rot=[0, 0, 12])]
    managed_bees(bones, parts, [(-0.05, 0.37), (0.13, 0.5), (-0.25, 0.62), (0.28, 0.75)], 0.3)
    return recipe("hive.log", "Colmena de tronco", ["colmena", "apicultura", "tronco"], managed_params(), bones, parts, clips(4))

def hive_box():
    bones = {"root": {}, "nest": {"parent": "root"}}
    parts = []
    for i, (x, z) in enumerate([(-0.21, -0.17), (0.21, -0.17), (-0.21, 0.17), (0.21, 0.17)]):
        parts.append(box("pata%d" % i, (x, 0.1, z), (0.035, 0.1, 0.035), "bark", "root"))
    parts += [box("base", (0, 0.215, 0), (0.28, 0.022, 0.24), "wood", "root"),
              box("tabla_vuelo", (0, 0.215, 0.29), (0.17, 0.016, 0.07), "wood_l", "root"),
              box("caja0", (0, 0.36, 0), (0.25, 0.115, 0.21), "crate"),
              box("junta0", (0, 0.48, 0), (0.262, 0.012, 0.222), "wood"),
              box("caja1", (0, 0.575, 0), (0.25, 0.085, 0.21), "crate"),
              box("junta1", (0, 0.668, 0), (0.262, 0.012, 0.222), "wood"),
              box("alza", (0, 0.755, 0), (0.25, 0.078, 0.21), "crate", cond="estado=='lleno'"),
              box("piquera", (0, 0.27, 0.212), (0.13, 0.018, 0.006), "ink"),
              box("asa0", (0, 0.39, 0.215), (0.07, 0.016, 0.006), "bark"),
              box("asa1", (0, 0.59, 0.215), (0.07, 0.016, 0.006), "bark")]
    for st, y in (("lleno", 0.845), ("vacio", 0.69), ("abandonado", 0.69)):
        c = "estado=='%s'" % st
        parts += [box("techo_%s" % st, (0, y + 0.022, 0), (0.3, 0.022, 0.26), "wood" if st != "abandonado" else "dead", cond=c),
                  box("cumbre_%s" % st, (0, y + 0.062, 0), (0.23, 0.022, 0.19), "bark" if st != "abandonado" else "dead2", cond=c)]
    parts += [box("techo_suelto", (0.45, 0.14, 0.1), (0.26, 0.022, 0.22), "wood", "root", "estado=='danado'", rot=[0, 15, 62]),
              box("abierta", (0, 0.683, 0), (0.22, 0.006, 0.18), "ink", cond="estado=='danado'"),
              box("cuadro1", (-0.09, 0.73, 0.02), (0.022, 0.06, 0.15), "wax", cond="estado=='danado'"),
              box("cuadro2", (0.08, 0.705, 0.02), (0.022, 0.04, 0.15), "wax2", cond="estado=='danado'"),
              cap("miel", (0.14, 0.67, 0.222), (0.145, 0.5, 0.228), 0.024, "honey", cond="estado=='lleno'"),
              ell("gota", (0.147, 0.46, 0.232), (0.032, 0.04, 0.025), "honey", cond="estado=='lleno'"),
              box("rebose", (0, 0.67, 0.224), (0.19, 0.012, 0.006), "honey", cond="estado=='lleno'"),
              ell("musgo", (-0.13, 0.76, 0.06), (0.15, 0.05, 0.13), "moss", cond="estado=='abandonado'"),
              ell("musgo2", (0.2, 0.28, 0.2), (0.09, 0.09, 0.05), "moss", cond="estado=='abandonado'"),
              box("tabla_rota", (0.06, 0.38, 0.214), (0.1, 0.03, 0.006), "ink", cond="estado=='abandonado'", rot=[0, 0, -14])]
    managed_bees(bones, parts, [(-0.08, 0.27), (0.09, 0.26), (-0.3, 0.55), (0.3, 0.8)], 0.3)
    return recipe("hive.box", "Colmena de cajón (rústica)", ["colmena", "apicultura", "cajón"], managed_params(), bones, parts, clips(4))

# ------------------------------------------------------------------ iconos de inventario (objetos de 0,25 m en el mundo)
def icon(rid, label, tags, parts, shadow=True):
    out = recipe(rid, label, tags + ["icono"], [], {"root": {}, "nest": {"parent": "root"}}, parts, [{"name": "idle", "animator": "static"}], shadow=shadow)
    out["icon"] = {"yaw": 0 if rid == "bee.icon" else 20}
    return out

def icons():
    bee_p = [ell("abd", (-0.075, 0.12, 0), (0.1, 0.08, 0.08), "bee_y"),
             ell("raya1", (-0.062, 0.12, 0), (0.024, 0.09, 0.09), "bee_d"), ell("raya2", (-0.135, 0.12, 0), (0.022, 0.072, 0.072), "bee_d"),
             ell("aguijon", (-0.18, 0.11, 0), (0.024, 0.012, 0.012), "ink"),
             ell("torax", (0.045, 0.135, 0), (0.06, 0.062, 0.062), "bee_d"), ell("pelo", (0.04, 0.155, 0.03), (0.05, 0.045, 0.05), "straw"),
             ell("cabeza", (0.125, 0.125, 0), (0.05, 0.052, 0.052), "bee_d"),
             ell("ojo", (0.145, 0.14, 0.04), (0.018, 0.024, 0.014), "white"),
             ell("ala1", (-0.02, 0.245, -0.02), (0.06, 0.095, 0.016), "glass", rot=[0, 0, 32]),
             ell("ala2", (-0.07, 0.215, 0.05), (0.05, 0.075, 0.016), "glass", rot=[0, 0, 55])]
    for i, x in enumerate((-0.06, 0.01, 0.075)):
        bee_p.append(cap("pata%d" % i, (x, 0.075, 0.05), (x - 0.025, 0.012, 0.07), 0.008, "bee_d"))
    bee_p += [cap("antena1", (0.14, 0.165, 0.02), (0.2, 0.235, 0.03), 0.008, "bee_d"), cap("antena2", (0.12, 0.17, -0.02), (0.14, 0.25, -0.03), 0.008, "bee_d")]
    jar = [fr("vidrio", (0, 0, 0), (0, 0.19, 0), 0.085, 0.09, "honey"), fr("hombro", (0, 0.19, 0), (0, 0.225, 0), 0.09, 0.06, "glass"),
           fr("cuello", (0, 0.22, 0), (0, 0.245, 0), 0.06, 0.06, "glass"), fr("tela", (0, 0.24, 0), (0, 0.285, 0), 0.085, 0.062, "cloth"),
           fr("cuerda", (0, 0.236, 0), (0, 0.25, 0), 0.075, 0.075, "straw"),
           box("etiqueta", (0, 0.095, 0.085), (0.05, 0.04, 0.008), "wood_l"), ell("brillo", (-0.05, 0.14, 0.072), (0.014, 0.045, 0.01), "white")]
    comb = [box("trozo", (0, 0.12, 0), (0.13, 0.11, 0.045), "wax"), box("borde", (0, 0.235, 0), (0.135, 0.015, 0.05), "wax2")]
    for row in range(3):
        for col in range(4 - row % 2):
            x = -0.09 + col * 0.06 + (0.03 if row % 2 else 0)
            comb.append(ell("celda%d_%d" % (row, col), (x, 0.06 + row * 0.063, 0.047), (0.022, 0.022, 0.008), "honey" if (row + col) % 3 == 0 else "cell"))
    comb += [cap("chorro", (0.08, 0.02, 0.05), (0.082, 0.0, 0.07), 0.022, "honey"), ell("charco", (0.04, 0.005, 0.07), (0.12, 0.008, 0.05), "honey")]
    wax = [box("bloque", (-0.02, 0.055, 0), (0.12, 0.055, 0.08), "straw"), box("tapa", (-0.02, 0.113, 0), (0.1, 0.008, 0.062), "wax"),
           box("sello", (-0.02, 0.123, 0), (0.04, 0.004, 0.025), "wax2"), ell("bola", (0.14, 0.04, 0.05), (0.048, 0.042, 0.048), "wax"),
           ell("viruta", (0.09, 0.015, 0.11), (0.04, 0.014, 0.025), "straw")]
    jelly = [fr("tarro", (0, 0, 0), (0, 0.12, 0), 0.07, 0.075, "white"), fr("cuello", (0, 0.12, 0), (0, 0.14, 0), 0.06, 0.06, "glass"),
             fr("tapa", (0, 0.14, 0), (0, 0.185, 0), 0.068, 0.068, "gold"), box("etiqueta", (0, 0.062, 0.07), (0.042, 0.028, 0.008), "cloth"),
             cap("cucharilla", (0.09, 0.012, 0.07), (0.19, 0.05, 0.03), 0.012, "wood_l"), ell("gota", (0.085, 0.016, 0.075), (0.03, 0.016, 0.026), "white")]
    return [icon("bee.icon", "Abeja", ["abeja"], bee_p, shadow=False), icon("bee.honey", "Tarro de miel", ["miel"], jar),
            icon("bee.comb_chunk", "Trozo de panal", ["panal"], comb), icon("bee.wax", "Cera de abeja", ["cera"], wax),
            icon("bee.jelly", "Jalea real", ["jalea"], jelly)]

# ------------------------------------------------------------------ entradas
MOUNTS = {"hive.comb_branch": ("arbol_rama", "panal_rama", "Panal en rama"),
          "hive.comb_hollow": ("tronco_hueco", "panal_tronco", "Panal en tronco hueco"),
          "hive.comb_rock": ("roca", "panal_roca", "Panal bajo roca"),
          "hive.comb_wall": ("pared", "panal_alero", "Panal de alero o cerca"),
          "hive.burrow": ("suelo", "abejorros", "Nido de abejorros")}
YIELD = {"pequeno": 1, "mediano": 3, "grande": 6}
SZ_LABEL = {"pequeno": "pequeño", "mediano": "mediano", "grande": "grande"}
ST_LABEL = {"vacio": "vacío", "danado": "recolectado", "abandonado": "abandonado"}

def entry(eid, rid, label, attach, params, tags, variation=None):
    e = {"id": eid, "recipe": rid, "label_es": label, "tags": tags, "params": params}
    if attach:
        e["anclaje"] = attach
        e["tags"] = tags + ["anclaje:" + attach]
    if variation: e["variation"] = variation
    return e

def entries():
    wild, managed, items = [], [], []
    for rid, (attach, short, label) in MOUNTS.items():
        for sz, y in YIELD.items():
            wild.append(entry("nat_%s_%s" % (short, sz), rid, "%s %s" % (label, SZ_LABEL[sz]), attach, {"size": sz},
                              ["panal", "silvestre", "miel:%d" % y]))
        for st in ("vacio", "danado", "abandonado"):
            wild.append(entry("nat_%s_%s" % (short, st), rid, "%s (%s)" % (label, ST_LABEL[st]), attach, {"estado": st},
                              ["panal", "silvestre", "miel:0"]))
    for mount, attach, mlabel in (("rama", "arbol_rama", "en rama"), ("alero", "pared", "de alero")):
        for sz in YIELD:
            wild.append(entry("nat_avispero_%s_%s" % (mount, sz), "hive.wasp_paper", "Avispero %s %s" % (mlabel, SZ_LABEL[sz]), attach,
                              {"size": sz, "montaje": mount}, ["avispero", "hostil", "miel:0"]))
    wild.append(entry("nat_avispero_abandonado", "hive.wasp_paper", "Avispero abandonado", "arbol_rama", {"estado": "abandonado"},
                      ["avispero", "miel:0"]))
    for rid, short, label, y in (("hive.skep", "colmena_paja", "Colmena de paja", 3), ("hive.log", "colmena_tronco", "Colmena de tronco", 4),
                                 ("hive.box", "colmena_cajon", "Colmena de cajón", 6)):
        managed.append(entry("obj_%s" % short, rid, label + " con miel", "suelo", {}, ["colmena", "cultivo", "miel:%d" % y]))
        for st in ("vacio", "danado", "abandonado"):
            managed.append(entry("obj_%s_%s" % (short, st), rid, "%s (%s)" % (label, ST_LABEL[st]), "suelo", {"estado": st},
                                 ["colmena", "cultivo", "miel:0"]))
    for rid, eid, label in (("bee.icon", "item_abeja", "Abeja"), ("bee.honey", "item_miel", "Miel"), ("bee.comb_chunk", "item_panal", "Panal"),
                            ("bee.wax", "item_cera", "Cera"), ("bee.jelly", "item_jalea_real", "Jalea real")):
        items.append(entry(eid, rid, label, None, {}, ["apicultura", "inventario"]))
    return wild, managed, items

def dump(path, data):
    with open(path, "w", encoding="utf-8") as f:
        f.write("[\n" + ",\n".join(json.dumps(x, ensure_ascii=False, separators=(",", ":")) for x in data) + "\n]\n")

def main():
    rd = os.path.join(CAT, "recipes/naturaleza/colmenas"); ed = os.path.join(CAT, "entries/naturaleza/colmenas")
    os.makedirs(rd, exist_ok=True); os.makedirs(ed, exist_ok=True)
    dump(os.path.join(rd, "panales.json"), [hive_comb_branch(), hive_comb_hollow(), hive_comb_rock(), hive_comb_wall(), hive_burrow(), hive_wasp()])
    dump(os.path.join(rd, "colmenas.json"), [hive_skep(), hive_log(), hive_box()])
    dump(os.path.join(rd, "apicultura_iconos.json"), icons())
    wild, managed, items = entries()
    dump(os.path.join(ed, "panales_silvestres.json"), wild)
    dump(os.path.join(ed, "colmenas_cultivo.json"), managed)
    dump(os.path.join(ed, "apicultura_inventario.json"), items)
    print(len(wild), "silvestres,", len(managed), "colmenas,", len(items), "objetos")

if __name__ == "__main__":
    main()
