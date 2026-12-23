#!/usr/bin/env python3
"""Evidencia de apicultura en catalog/out_demo/animales/abejas/ (requiere Pillow).

Uso: python3 catalog/tools/gen_colmenas/demo.py --build DIR_DE_BUILD
"""
import argparse, json, os, subprocess, tempfile
from PIL import Image, ImageDraw, ImageFont

CAT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(CAT, "out_demo/animales/abejas")
ap = argparse.ArgumentParser()
ap.add_argument("--build", required=True)
BUILD = os.path.abspath(ap.parse_args().build)
CLI = os.path.join(BUILD, "pixmotor-cli"); SWARM = os.path.join(BUILD, "pixmotor-abejas")
TMP = tempfile.mkdtemp()
GRASS = (95, 140, 74, 255)
_n = [0]

def run(*a):
    subprocess.run(a, check=True, capture_output=True)

def sprite(eid, params=(), icon=False):
    """(imagen, ancla) de una entrada o arquetipo a escala real 48 (24 px/m), estilo píxel."""
    _n[0] += 1
    out = os.path.join(TMP, "s%d" % _n[0])
    opts = ["--style", "pixel", "--anim", "idle", "--dirs", "1", "--out", out]
    opts += ["--size", "32", "--icon"] if icon else ["--scale", "real", "--res", "48"]
    for p in params: opts += ["--param", p]
    if eid == "persona":
        run(CLI, "render", "persona", "--seed", "3", *opts)
    else:
        run(CLI, "catalog", "render", eid, "--catalog", CAT, *opts)
    meta = [f for f in os.listdir(out) if f.endswith(".json")][0]
    name = meta[:-5]
    m = json.load(open(os.path.join(out, meta)))
    im = Image.open(os.path.join(out, "%s_idle.png" % name)).convert("RGBA")
    a = m.get("anchor", {"x": im.width / 2, "y": im.height})
    fw, fh = m["frame"]["width"], m["frame"]["height"]
    return im.crop((0, 0, fw, fh)), (int(a["x"]), int(a["y"]))

def paste(dst, spr, x, y):
    im, (ax, ay) = spr
    dst.alpha_composite(im, (x - ax, y - ay))

def swarm(kind="abejas", pattern="enjambre", count=8, radius=0.55, frames=24, seed=1, flowers=()):
    _n[0] += 1
    name = "e%d" % _n[0]
    a = [SWARM, "--out", TMP, "--name", name, "--kind", kind, "--pattern", pattern, "--count", str(count), "--radius", str(radius),
         "--frames", str(frames), "--seed", str(seed)]
    for f in flowers: a += ["--flower", "%g,%g" % f]
    run(*a)
    m = json.load(open(os.path.join(TMP, name + ".json")))
    im = Image.open(os.path.join(TMP, name + ".png")).convert("RGBA")
    fr = [im.crop((i * m["frame_w"], 0, (i + 1) * m["frame_w"], m["frame_h"])) for i in range(m["frames"])]
    return fr, tuple(m["anchor_px"])

def x4(im, k=4):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)

def font(sz=14):
    try: return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", sz)
    except OSError: return ImageFont.load_default()

def label(d, xy, text):
    d.text((xy[0] + 1, xy[1] + 1), text, fill=(20, 30, 18, 255), font=font())
    d.text(xy, text, fill=(255, 255, 255, 255), font=font())

# ------------------------------------------------------------ hoja de variantes x estados
def cell_grid(rows, cols_labels, cw, ch, path):
    lw, th = 190, 24
    big = Image.new("RGBA", (lw + cw * 4 * len(cols_labels), th + ch * 4 * len(rows)), GRASS)
    d = ImageDraw.Draw(big)
    for j, c in enumerate(cols_labels): label(d, (lw + j * cw * 4 + 8, 4), c)
    for i, (name, cells) in enumerate(rows):
        label(d, (8, th + i * ch * 4 + ch * 2 - 8), name)
        for j, s in enumerate(cells):
            if s is None: continue
            im = s[0]
            box = im.getbbox()
            im = im.crop(box)
            assert im.width <= cw and im.height <= ch, (name, j, im.size)
            big.alpha_composite(x4(im), (lw + j * cw * 4 + (cw - im.width) * 2, th + i * ch * 4 + (ch - im.height) * 2))
    big.save(path)

def sheets():
    rows = []
    for short, name in (("panal_rama", "Rama"), ("panal_tronco", "Tronco hueco"), ("panal_roca", "Bajo roca"), ("panal_alero", "Alero / muro"),
                        ("abejorros", "Suelo (abejorros)")):
        rows.append((name, [sprite("nat_%s%s" % (short, s)) for s in ("_pequeno", "_mediano", "_grande", "_vacio", "_danado", "_abandonado")]))
    for m, name in (("rama", "Avispero en rama"), ("alero", "Avispero de alero")):
        rows.append((name, [sprite("nat_avispero_%s_%s" % (m, s)) for s in ("pequeno", "mediano", "grande")] +
                     [sprite("nat_avispero_%s_mediano" % m, ["estado=vacio"]), sprite("nat_avispero_%s_mediano" % m, ["estado=danado"]),
                      sprite("nat_avispero_%s_mediano" % m, ["estado=abandonado"])]))
    cell_grid(rows, ["Pequeño", "Mediano", "Grande", "Vacío", "Recolectado", "Abandonado"], 46, 50, os.path.join(OUT, "variantes_x4.png"))
    rows = [(n, [sprite("obj_colmena_%s%s" % (k, s)) for s in ("", "_vacio", "_danado", "_abandonado")])
            for k, n in (("paja", "Paja (skep)"), ("tronco", "Tronco"), ("cajon", "Cajón"))]
    cell_grid(rows, ["Con miel", "Vacía", "Recolectada", "Abandonada"], 34, 34, os.path.join(OUT, "colmenas_x4.png"))
    icons = [(sprite(e, icon=True), n) for e, n in (("item_abeja", "Abeja"), ("item_miel", "Miel"), ("item_panal", "Panal"),
                                                    ("item_cera", "Cera"), ("item_jalea_real", "Jalea real"))]
    big = Image.new("RGBA", (len(icons) * 160, 180), (52, 44, 40, 255))
    d = ImageDraw.Draw(big)
    for i, (s, n) in enumerate(icons):
        big.alpha_composite(x4(s[0]), (i * 160 + (160 - s[0].width * 4) // 2, 8))
        label(d, (i * 160 + 40, 154), n)
    big.save(os.path.join(OUT, "iconos_inventario_x4.png"))

# ------------------------------------------------------------ escenas
def ground(w, h):
    """Césped liso con briznas deterministas (fondo de la demo, no es un tile del motor)."""
    g = Image.new("RGBA", (w, h), GRASS)
    d = ImageDraw.Draw(g)
    for i in range(w * h // 90):
        x, y = (i * 7919 + i * i * 13) % w, (i * 6271 + i * i * 29) % h
        c = (112, 160, 82, 255) if i % 3 else (78, 118, 62, 255)
        d.line((x, y, x, y - 1 - i % 2), fill=c)
    return g

def scene(w, h, items, swarms):
    """items: (sprite, x, y, orden); swarms: (fotogramas, ancla, x, y). Devuelve la lista de fotogramas."""
    base = ground(w, h)
    for s, x, y, _ in sorted(items, key=lambda i: i[3]): paste(base, s, x, y)
    frames = []
    for f in range(48):
        im = base.copy()
        for fr, anc, x, y in swarms: paste(im, (fr[f % len(fr)], anc), x, y)
        frames.append(im)
    return frames

def gif(frames, path, k):
    fr = [x4(f, k).convert("RGB") for f in frames]
    cols = []
    seen = set()
    for f in fr:          # paleta exacta: las motas de las abejas son colores raros que un corte por mediana borraría
        for _, c in f.getcolors(1 << 20):
            if c not in seen: seen.add(c); cols.append(c)
    if len(cols) <= 256:
        pal = Image.new("P", (1, 1))
        pal.putpalette([v for c in cols for v in c] + list(cols[0]) * (256 - len(cols)))
    else:
        pal = fr[0].quantize(colors=256, method=Image.MAXCOVERAGE, dither=Image.NONE)
    q = [f.quantize(palette=pal, dither=Image.NONE) for f in fr]
    q[0].save(path, save_all=True, append_images=q[1:], duration=83, loop=0, optimize=False)

def scenes():
    person = sprite("persona")
    # 1: roble con panal colgante y hueco en el tronco
    oak = sprite("nat_oak", ["trunk_width=1.6"])
    s1 = scene(200, 160, [
        (oak, 78, 135, 135), (sprite("nat_panal_tronco_pequeno", ["soporte=false", "abejas=false"]), 78, 122, 136),
        (sprite("nat_panal_rama_grande"), 111, 85, 137), (person, 166, 138, 138),
        (sprite("nat_abejorros_mediano"), 34, 148, 148), (sprite("nat_poppy"), 130, 150, 150), (sprite("nat_daisy"), 146, 146, 146)],
        [(*swarm(count=9, radius=0.7, seed=4), 114, 98), (*swarm(count=4, radius=0.3, seed=9), 80, 122),
         (*swarm("abejorros", "flores", 3, frames=48, seed=2, flowers=[(3.9, 0.0), (4.5, -0.2)]), 34, 143)])
    # 2: saliente de roca y avispero
    s2 = scene(200, 130, [
        (sprite("nat_rock_big"), 34, 88, 88), (sprite("nat_panal_roca_grande"), 72, 52, 96), (sprite("nat_rock_tall"), 40, 104, 104),
        (sprite("nat_panal_alero_mediano"), 150, 44, 90), (sprite("nat_avispero_alero_mediano", ["soporte=false"]), 170, 46, 91),
        (person, 112, 112, 112), (sprite("nat_rock_small"), 82, 112, 112)],
        [(*swarm(count=8, radius=0.6, seed=5), 74, 66), (*swarm("avispas", count=6, radius=0.45, seed=3), 171, 56)])
    # 3: huerto con colmenas
    items = [(sprite("obj_colmena_paja"), 36, 62, 62), (sprite("obj_colmena_cajon"), 74, 62, 62), (sprite("obj_colmena_tronco"), 114, 62, 62),
             (sprite("obj_colmena_cajon_vacio"), 150, 62, 62), (person, 164, 108, 108)]
    for x in range(18, 200, 41):
        items.append((sprite("dec_fence_rail"), x, 28, 28))
    flowers = [("nat_poppy", 30, 104), ("nat_daisy", 52, 112), ("nat_flower_blue", 92, 100), ("nat_sunflower", 128, 110), ("nat_lavender", 70, 98),
               ("nat_cosmos", 112, 116)]
    for e, x, y in flowers: items.append((sprite(e), x, y, y))
    rel = lambda ox, oy, i: ((flowers[i][1] - ox) / 24.0, (flowers[i][2] - 12 - oy) / 24.0)
    sw = [(*swarm(pattern="flores", count=5, frames=48, seed=11, flowers=[rel(74, 56, 0), rel(74, 56, 1), rel(74, 56, 4)]), 74, 56),
          (*swarm(pattern="flores", count=5, frames=48, seed=12, flowers=[rel(114, 52, 2), rel(114, 52, 3), rel(114, 52, 5)]), 114, 52),
          (*swarm(count=5, radius=0.45, seed=13), 36, 50)]
    s3 = scene(200, 130, items, sw)
    for fr, n in ((s1, "escena_roble"), (s2, "escena_roca"), (s3, "escena_huerto")):
        x4(fr[5], 3).save(os.path.join(OUT, n + "_x3.png"))
    gif(s3, os.path.join(OUT, "enjambre_huerto_x3.gif"), 3)
    gif(s1, os.path.join(OUT, "enjambre_roble_x3.gif"), 3)

def swarm_hero():
    cells = [(swarm(count=10, radius=0.55, seed=1), "Abejas"), (swarm("avispas", count=7, radius=0.55, seed=2), "Avispas"),
             (swarm("abejorros", count=5, radius=0.55, seed=3), "Abejorros")]
    frames = []
    for f in range(24):
        im = Image.new("RGBA", (144, 56), GRASS)
        for i, ((fr, anc), _) in enumerate(cells): paste(im, (fr[f], anc), 24 + i * 48, 28)
        frames.append(im)
    gif(frames, os.path.join(OUT, "enjambres_x6.gif"), 6)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    sheets(); scenes(); swarm_hero()
    print(sorted(os.listdir(OUT)))
