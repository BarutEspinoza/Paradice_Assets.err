#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Evidencias de la fauna acuática (catalog/out_demo/animales/peces/) a escala real, 24 px/m, estilo pixel.

Uso: python3 catalog/make_demo_peces.py [--cli build/pixmotor-cli]. Requiere Pillow.
"""
import argparse, math, os, random, subprocess, tempfile
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out_demo", "animales", "peces")
FRESH = ["trucha", "carpa", "perca", "bagre", "salmon", "lucio", "pez_dorado"]
SEA = ["sardina", "caballa", "atun", "pez_payaso", "pez_globo", "tiburon"]
CREATURES = ["raya", "pulpo", "calamar", "cangrejo", "langosta", "medusa", "tortuga_marina"]
NAMES = {"trucha": "Trucha", "carpa": "Carpa", "perca": "Perca", "bagre": "Bagre", "salmon": "Salmon", "lucio": "Lucio",
         "pez_dorado": "Pez dorado", "sardina": "Sardina", "caballa": "Caballa", "atun": "Atun", "pez_payaso": "Pez payaso",
         "pez_globo": "Pez globo", "tiburon": "Tiburon", "raya": "Raya", "pulpo": "Pulpo", "calamar": "Calamar",
         "cangrejo": "Cangrejo", "langosta": "Langosta", "medusa": "Medusa", "tortuga_marina": "Tortuga marina"}
DIRS = ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]
FRAMES = {"swim": 8, "idle": 8, "dart": 6, "pulse": 8, "sidewalk": 8, "walk": 8, "crawl": 8, "jet": 8}
WATER = (42, 96, 128, 255)
WATER_HI = (58, 118, 148, 255)
CLI = ""
TMP = ""
CACHE = {}


def run(sp, view, anim, variant=0, talla=0.5, look="normal", icon=False):
    """Devuelve [direccion][fotograma] de imagenes RGBA."""
    key = (sp, view, anim, variant, talla, look, icon)
    if key in CACHE:
        return CACHE[key]
    d = tempfile.mkdtemp(dir=TMP)
    cmd = [CLI, "render", "fish", "--catalog", HERE, "--param", f"species={sp}", "--param", f"variante={variant}",
           "--param", f"talla={talla}", "--param", f"look={look}", "--style", "pixel", "--anim", anim, "--no-shadow",
           "--no-tres", "--name", "f", "--out", d]
    if icon:
        cmd += ["--icon", "--size", "32", "--frames", "idle=1", "--view", view]
    else:
        cmd += ["--scale", "real", "--res", "48", "--view", view, "--dirs", "8"]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)
    im = Image.open(os.path.join(d, f"f_{anim}.png")).convert("RGBA")
    n, rows = (1, 1) if icon else (FRAMES[anim], 8)
    w, h = im.width // n, im.height // rows
    res = [[im.crop((f * w, r * h, (f + 1) * w, (r + 1) * h)) for f in range(n)] for r in range(rows)]
    CACHE[key] = res
    return res


def font(sz=11):
    try:
        return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", sz)
    except OSError:
        return ImageFont.load_default()


def put(canvas, im, cx, cy):
    bb = im.getbbox()
    if bb:
        c = im.crop(bb)
        canvas.alpha_composite(c, (int(cx - c.width / 2), int(cy - c.height / 2)))


def shadow(im, alpha=150):
    out = im.copy()
    out.putalpha(im.getchannel("A").point(lambda a: a * alpha // 255))
    return out


def water_tile(w, h, phase=0.0, base=WATER, hi=WATER_HI):
    im = Image.new("RGBA", (w, h), base)
    d = ImageDraw.Draw(im)
    rng = random.Random(3)
    for _ in range(w * h // 420):
        x, y, n = rng.randrange(w), rng.randrange(h), rng.randrange(3, 9)
        x += int(2 * math.sin(2 * math.pi * (phase + y / 37)))
        d.line([(x, y), (x + n, y)], fill=hi)
    return im


def up(im, z=4):
    return im.resize((im.width * z, im.height * z), Image.NEAREST)


def labels(im, items, z=4):
    d = ImageDraw.Draw(im)
    for x, y, t in items:
        d.text((x * z, y * z), t, font=font(18), fill=(235, 245, 250, 255))
    return im


def species_sheet(group, path):
    cols = ["perfil", "3/4", "cenital", "frente", "espalda", "variante 2", "variante 3", "desde la orilla", "icono"]
    cw, lw, rh = 46, 58, 40
    img = water_tile(lw + cw * len(cols), 14 + rh * len(group))
    lab = [(lw + i * cw + 2, 2, c) for i, c in enumerate(cols)]
    for r, sp in enumerate(group):
        cy = 14 + r * rh + rh // 2
        lab.append((2, cy - 4, NAMES[sp]))
        cells = [run(sp, "side", "swim")[2][0], run(sp, "rpg34", "swim")[1][0], run(sp, "top", "swim")[2][1],
                 run(sp, "rpg34", "swim")[0][0], run(sp, "rpg34", "swim")[4][0],
                 run(sp, "rpg34", "swim", variant=1)[2][0], run(sp, "rpg34", "swim", variant=2)[6][0],
                 shadow(run(sp, "top", "swim", look="sombra")[2][1]), run(sp, "28", "idle", icon=True)[0][0]]
        for i, c in enumerate(cells):
            cx = lw + i * cw + cw // 2
            if i == 8:
                ImageDraw.Draw(img).rectangle([cx - 18, cy - 18, cx + 17, cy + 17], fill=(58, 48, 40, 255),
                                              outline=(140, 110, 70, 255))
            put(img, c, cx, cy)
    labels(up(img), lab).convert("RGB").save(path)


def anim_grid(cells, path, cols=5, cw=60, ch=48, n=8, ms=100, z=4, bg=WATER):
    """cells: lista de (etiqueta, fotogramas, alpha)."""
    rows = (len(cells) + cols - 1) // cols
    frames = []
    for f in range(n):
        img = water_tile(cw * cols, ch * rows, f / n, bg)
        lab = []
        for i, (t, fr, a) in enumerate(cells):
            x, y = (i % cols) * cw, (i // cols) * ch
            im = fr[f % len(fr)]
            if a < 255:
                im = shadow(im, a)
            # sin recorte por fotograma: el ancla queda fija
            img.alpha_composite(im, (x + (cw - im.width) // 2, y + 6 + (ch - im.height) // 2))
            lab.append((x + 2, y + 1, t))
        frames.append(labels(up(img, z), lab, z).convert("P", palette=Image.ADAPTIVE, colors=255))
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=ms, loop=0)


class Boid:
    def __init__(self, sp, x, y, direction, offset, variant=0, talla=0.5, view="rpg34", anim="swim"):
        self.fr = run(sp, view, anim, variant, talla)[DIRS.index(direction)]
        self.x, self.y, self.offset = x, y, offset

    def draw(self, img, f, dx=0, dy=0):
        im = self.fr[(f + self.offset) % len(self.fr)]
        img.alpha_composite(im, (int(self.x + dx - im.width / 2), int(self.y + dy - im.height / 2)))


def school():
    rng = random.Random(7)
    sets = [("sardina", 26, (120, 70), "right", 62, 30), ("caballa", 12, (90, 170), "down_right", 46, 26),
            ("pez_payaso", 9, (250, 150), "left", 42, 24), ("pez_dorado", 10, (260, 55), "down_left", 40, 26)]
    boids = []
    for sp, n, (cx, cy), d, rx, ry in sets:
        placed = []
        tries = 0
        while len(placed) < n and tries < 4000:
            tries += 1
            x, y = cx + rng.uniform(-rx, rx), cy + rng.uniform(-ry, ry)
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 > 1 or any(abs(x - a) < 11 and abs(y - b) < 6 for a, b in placed):
                continue
            placed.append((x, y))
            boids.append(Boid(sp, x, y, d, rng.randrange(8), rng.randrange(2), rng.uniform(0.2, 0.9)))
    boids.sort(key=lambda b: b.y)
    frames = []
    for f in range(16):
        img = water_tile(330, 215, f / 16)
        for i, b in enumerate(boids):
            b.draw(img, f, 2 * math.sin(2 * math.pi * f / 16 + i), 1.2 * math.cos(2 * math.pi * f / 16 + i * 1.7))
        frames.append(up(img, 3))
    frames[0].convert("RGB").save(os.path.join(OUT, "banco_hoja_x3.png"))
    pal = [fr.convert("P", palette=Image.ADAPTIVE, colors=255) for fr in frames]
    pal[0].save(os.path.join(OUT, "banco_x3.gif"), save_all=True, append_images=pal[1:], duration=100, loop=0)


def rocks():
    """Piedras del propio catalogo, tenidas de azul como se ven bajo el agua."""
    out = []
    for i, ent in enumerate(["nat_rock_grey", "nat_rock_grey", "nat_rock_grey"]):
        d = tempfile.mkdtemp(dir=TMP)
        subprocess.run([CLI, "catalog", "render", ent, "--catalog", HERE, "--scale", "real", "--res", "48", "--style", "pixel",
                        "--view", "rpg34", "--dirs", "1", "--anim", "idle", "--seed", str(3 + i), "--no-shadow", "--no-tres",
                        "--name", "r", "--out", d], check=True, stdout=subprocess.DEVNULL)
        im = Image.open(os.path.join(d, "r_idle.png")).convert("RGBA")
        im = im.crop(im.getbbox())
        tint = Image.blend(im, Image.new("RGBA", im.size, (30, 92, 124, 255)), 0.38)
        tint.putalpha(im.getchannel("A"))
        out.append(tint)
    return out


def blob(w, h, cx, cy, rx, ry, rng, color, alpha=255):
    lay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    ph = [rng.uniform(0, 6.28) for _ in range(3)]
    pts = []
    for i in range(72):
        a = i * math.pi / 36
        k = 1 + .14 * math.sin(3 * a + ph[0]) + .09 * math.sin(5 * a + ph[1]) + .05 * math.sin(11 * a + ph[2])
        pts.append((cx + rx * k * math.cos(a), cy + ry * k * math.sin(a)))
    d.polygon(pts, fill=color + (alpha,))
    return lay


def reef_background(w, h, seed=11):
    rng = random.Random(seed)
    img = Image.new("RGBA", (w, h), (46, 108, 132, 255))
    d = ImageDraw.Draw(img)
    patches = [(w * .2, h * .74, 105, 48), (w * .79, h * .68, 112, 52), (w * .53, h * .93, 80, 32), (w * .62, h * .2, 58, 28)]
    for cx, cy, rx, ry in patches:
        for k, al in [(1.3, 70), (1.12, 130), (.94, 255)]:
            img.alpha_composite(blob(w, h, cx, cy, rx * k, ry * k, random.Random(int(cx)), (140, 152, 128), al))
    for _ in range(2200):
        x, y = rng.randrange(w), rng.randrange(h)
        r, g, b, _a = img.getpixel((x, y))
        j = rng.choice([-16, 14])
        d.line([(x, y), (x + rng.randrange(1, 3), y)], fill=(r + j, g + j, b + j, 255))
    stones = rocks()
    for cx, cy, rx, ry in patches:
        things = []
        for _ in range(5):
            things.append((cy + rng.uniform(-ry, ry) * .6, cx + rng.uniform(-rx, rx) * .75, "rock"))
        for _ in range(17):
            things.append((cy + rng.uniform(-ry, ry) * .75, cx + rng.uniform(-rx, rx) * .9, rng.choice(["coral", "coral", "brain", "weed", "weed"])))
        for y, x, kind in sorted(things):
            d = ImageDraw.Draw(img)
            x, y = int(x), int(y)
            if kind == "rock":
                st = stones[rng.randrange(len(stones))]
                k = rng.uniform(.6, 1.1)
                st = st.resize((max(4, int(st.width * k)), max(4, int(st.height * k))), Image.NEAREST)
                img.alpha_composite(st, (max(0, x - st.width // 2), max(0, y - st.height + 4)))
                continue
            col = rng.choice([(214, 108, 112), (226, 152, 82), (186, 112, 172), (218, 194, 104), (108, 166, 122)])
            dark = tuple(c * 6 // 10 for c in col) + (255,)
            if kind == "coral":
                for _b in range(rng.randrange(4, 7)):
                    ex, ey = x + rng.randrange(-8, 9), y - rng.randrange(5, 14)
                    mx, my = (x + ex) // 2 + rng.randrange(-2, 3), (y + ey) // 2
                    d.line([(x, y), (mx, my), (ex, ey)], fill=dark, width=3)
                    d.line([(x, y - 1), (mx, my - 1), (ex, ey - 1)], fill=col + (255,), width=1)
                    d.rectangle([ex - 1, ey - 2, ex, ey - 1], fill=col + (255,))
            elif kind == "brain":
                r = rng.randrange(4, 8)
                d.ellipse([x - r, y - r, x + r, y + r // 2], fill=dark)
                d.ellipse([x - r + 1, y - r, x + r - 2, y], fill=col + (255,))
                for k in range(-r + 3, r - 2, 3):
                    d.line([(x + k, y - r + 2), (x + k + 1, y - 2)], fill=dark)
            else:
                green = rng.choice([(60, 128, 70), (44, 104, 68), (96, 138, 62)])
                for off in (-3, 0, 3):
                    n = rng.randrange(8, 22)
                    d.line([(x + off + 2 * math.sin(i / 3.5 + off), y - i) for i in range(n)], fill=green + (255,), width=2)
    return img


def caustics(img, phase, alpha=30):
    w, h = img.size
    lay = Image.new("L", (w // 2, h // 2), 0)
    px = lay.load()
    t = 2 * math.pi * phase
    for y in range(h // 2):
        for x in range(w // 2):
            v = math.sin(x * .19 + 2.1 * math.sin(y * .083 + t)) + math.sin(y * .23 + 2.3 * math.sin(x * .071 - t))
            if abs(v) < .16:
                px[x, y] = alpha
    light = Image.new("RGBA", (w, h), (196, 244, 232, 0))
    light.putalpha(lay.resize((w, h), Image.NEAREST))
    img.alpha_composite(light)


def reef():
    rng = random.Random(5)
    W, H = 480, 270
    bg = reef_background(W, H)
    floor = [Boid("cangrejo", 92, 214, "down", 0, anim="sidewalk"), Boid("langosta", 340, 208, "down_left", 2, anim="walk"),
             Boid("pulpo", 250, 232, "down_right", 0, anim="crawl")]
    mid = []
    for i in range(5):
        mid.append(Boid("pez_payaso", 92 + rng.randrange(-40, 46), 172 + rng.randrange(-20, 20), rng.choice(["right", "down_right"]), i, i % 2))
    for i in range(16):
        mid.append(Boid("sardina", 205 + (i % 6) * 15 + rng.randrange(-4, 5), 40 + (i // 6) * 11 + rng.randrange(-3, 4), "left", i))
    mid += [Boid("pez_globo", 385, 150, "down_left", 1), Boid("tortuga_marina", 120, 75, "down_right", 0),
            Boid("raya", 300, 160, "right", 2), Boid("medusa", 420, 58, "down", 0), Boid("medusa", 448, 92, "down", 3, 1),
            Boid("caballa", 330, 105, "left", 4), Boid("caballa", 352, 118, "left", 1), Boid("tiburon", 215, 112, "down_right", 0),
            Boid("calamar", 60, 130, "up_right", 0)]
    mid.sort(key=lambda b: b.y)
    frames = []
    for f in range(8):
        img = bg.copy()
        caustics(img, f / 8)
        for b in floor + mid:
            if b not in floor:   # sombra proyectada en el fondo
                im = b.fr[(f + b.offset) % len(b.fr)]
                s = Image.new("RGBA", im.size, (8, 34, 52, 0))
                s.putalpha(im.getchannel("A").point(lambda a: 70 if a else 0))
                img.alpha_composite(s, (max(0, int(b.x - im.width / 2 + 8)), max(0, int(b.y - im.height / 2 + 18))))
        for b in floor + mid:
            b.draw(img, f, 0, math.sin(2 * math.pi * f / 8 + b.x))
        frames.append(up(img, 3))
    frames[0].convert("RGB").save(os.path.join(OUT, "arrecife_x3.png"))
    pal = [fr.convert("P", palette=Image.ADAPTIVE, colors=255) for fr in frames]
    pal[0].save(os.path.join(OUT, "arrecife_x3.gif"), save_all=True, append_images=pal[1:], duration=110, loop=0)


def main():
    global CLI, TMP
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", default="build/pixmotor-cli")
    CLI = os.path.abspath(ap.parse_args().cli)
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        TMP = tmp
        species_sheet(FRESH, os.path.join(OUT, "hoja_agua_dulce_x4.png"))
        species_sheet(SEA, os.path.join(OUT, "hoja_mar_peces_x4.png"))
        species_sheet(CREATURES, os.path.join(OUT, "hoja_mar_criaturas_x4.png"))
        allsp = FRESH + SEA + CREATURES
        anim_grid([(NAMES[s], run(s, "rpg34", "swim")[2], 255) for s in allsp], os.path.join(OUT, "nado_34_x4.gif"))
        anim_grid([(NAMES[s], run(s, "top", "swim")[1], 255) for s in allsp], os.path.join(OUT, "nado_cenital_x4.gif"))
        anim_grid([(NAMES[s], run(s, "top", "swim", look="sombra")[2], 140) for s in allsp],
                  os.path.join(OUT, "sombras_orilla_x4.gif"), ms=140, bg=(58, 128, 150, 255))
        sp = []
        for label, s, anim in [("Medusa: pulso", "medusa", "pulse"), ("Cangrejo: de lado", "cangrejo", "sidewalk"),
                               ("Langosta: anda", "langosta", "walk"), ("Pulpo: repta", "pulpo", "crawl"),
                               ("Pulpo: chorro", "pulpo", "jet"), ("Calamar: chorro", "calamar", "dart"),
                               ("Trucha: quieta", "trucha", "idle"), ("Trucha: arranque", "trucha", "dart"),
                               ("Raya: quieta", "raya", "idle"), ("Langosta: coletazo", "langosta", "dart")]:
            sp.append((label, run(s, "rpg34", anim)[1], 255))
        anim_grid(sp, os.path.join(OUT, "animaciones_especiales_x4.gif"), cw=72, ms=110)
        anim_grid([(d, run("tiburon", "rpg34", "swim")[i], 255) for i, d in enumerate(DIRS)] +
                  [(d, run("cangrejo", "rpg34", "sidewalk")[i], 255) for i, d in enumerate(DIRS)],
                  os.path.join(OUT, "8_direcciones_x4.gif"), cols=8, cw=52)
        school()
        reef()


if __name__ == "__main__":
    main()
