#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Maquetas 1920x1080 de las tres formas de representar la profundidad (ver MAR.md).

Uso, desde la raíz: python3 docs/diseno/mar/gen_mockups.py --cli build/pixmotor-cli
Se pintan a 640x360 (sprites del motor a 24 px/m) y se amplían x3; el HUD se dibuja a resolución final.
"""
import argparse, json, math, os, random, subprocess, sys, tempfile
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "catalog"))
import make_demo_peces as P   # noqa: E402

W, H = 640, 360
OUT = os.path.join(HERE, "png")


def sprite(args, anim, row):
    d = tempfile.mkdtemp(dir=P.TMP)
    subprocess.run([P.CLI] + args + ["--scale", "real", "--res", "48", "--style", "pixel", "--view", "rpg34", "--anim", anim,
                                     "--no-shadow", "--no-tres", "--name", "s", "--out", d], check=True, stdout=subprocess.DEVNULL)
    im = Image.open(os.path.join(d, f"s_{anim}.png")).convert("RGBA")
    rows = 1 if args[0] == "catalog" else 8
    h = im.height // rows
    meta = json.load(open(os.path.join(d, "s.json")))
    w = meta["frame"]["width"]
    c = im.crop((0, row * h, w, (row + 1) * h))
    return c.crop(c.getbbox())


def cat(entry):
    return sprite(["catalog", "render", entry, "--catalog", os.path.join(ROOT, "catalog"), "--dirs", "1"], "idle", 0)


def diver(helmet=False):
    """Jugador del motor inclinado (nadando) con máscara/escafandra y botella dibujadas encima."""
    d = tempfile.mkdtemp(dir=P.TMP)
    subprocess.run([P.CLI, "render", "humanoid", "--catalog", os.path.join(ROOT, "catalog"), "--scale", "real", "--res", "48",
                    "--style", "pixel", "--view", "side", "--dirs", "8", "--anim", "walk", "--preset", "paradice", "--no-shadow",
                    "--no-tres", "--name", "s", "--out", d], check=True, stdout=subprocess.DEVNULL)
    im = Image.open(os.path.join(d, "s_walk.png")).convert("RGBA")
    w, h = im.width // 6, im.height // 8
    c = im.crop((w, 2 * h, 2 * w, 3 * h))            # fila "right"
    c = c.crop(c.getbbox())
    g = ImageDraw.Draw(c)
    cx = c.width // 2
    g.rectangle([1, 16, 6, 27], fill=(214, 164, 48, 255), outline=(60, 40, 20, 255))          # botella
    if helmet:
        g.ellipse([cx - 9, -1, cx + 9, 17], outline=(184, 122, 50, 255), width=3)
        g.ellipse([cx - 2, 5, cx + 7, 12], fill=(150, 220, 232, 255), outline=(90, 60, 30, 255))
    else:
        g.rectangle([cx - 1, 7, cx + 8, 11], fill=(150, 224, 236, 255), outline=(30, 40, 50, 255))
    return c.rotate(-68, expand=True, resample=Image.NEAREST)


def fish(img, sp, x, y, d="right", view="rpg34", variant=0, frame=1, anim="swim", talla=0.5, alpha=255):
    im = P.run(sp, view, anim, variant, talla)[P.DIRS.index(d)][frame]
    if alpha < 255:
        im = P.shadow(im, alpha)
    img.alpha_composite(im, (int(x - im.width / 2), int(y - im.height / 2)))


def place(img, im, x, y):
    img.alpha_composite(im, (int(x - im.width / 2), int(y - im.height / 2)))


def tint(img, color, a):
    img.alpha_composite(Image.new("RGBA", img.size, color + (a,)))


def bubbles(d, x, y, n, rng):
    for i in range(n):
        r = rng.choice([1, 1, 2])
        bx, by = x + rng.randrange(-4, 5), y - i * 7
        d.ellipse([bx - r, by - r, bx + r, by + r], outline=(206, 244, 250, 255))


def rays(img, xs, alpha=26, spread=60):
    lay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    for x, wd in xs:
        d.polygon([(x, 0), (x + wd, 0), (x + wd - spread, img.height), (x - spread - wd, img.height)], fill=(180, 240, 232, alpha))
    img.alpha_composite(lay)


class Hud:
    def __init__(self, img):
        self.im = img.resize((W * 3, H * 3), Image.NEAREST)
        self.d = ImageDraw.Draw(self.im, "RGBA")

    def panel(self, x, y, w, h):
        self.d.rectangle([x, y, x + w, y + h], fill=(28, 22, 30, 215), outline=(168, 132, 84, 255), width=4)

    def text(self, x, y, t, sz=28, col=(244, 236, 214, 255)):
        self.d.text((x, y), t, font=P.font(sz), fill=col)

    def bar(self, x, y, label, v, col, w=300):
        self.panel(x, y, w + 190, 52)
        self.text(x + 16, y + 10, label, 26)
        self.d.rectangle([x + 170, y + 14, x + 170 + w, y + 38], fill=(12, 10, 16, 255))
        self.d.rectangle([x + 170, y + 14, x + 170 + int(w * v), y + 38], fill=col)

    def title(self, t, sub):
        self.panel(24, 978, 1872, 82)
        self.text(48, 990, t, 32)
        self.text(48, 1030, sub, 22, (190, 214, 220, 255))

    def save(self, name):
        self.im.convert("RGB").save(os.path.join(OUT, name))


def mock_layers():
    rng = random.Random(4)
    img = P.reef_background(W, H, 21)
    P.caustics(img, 0.2, 34)
    for args in [("sardina", 250 + i * 17 % 90, 60 + i * 11 % 40) for i in range(14)]:
        fish(img, args[0], args[1], args[2], "left", frame=args[1] % 8)
    for a in [("pez_payaso", 112, 248, "right"), ("pez_payaso", 138, 262, "left"), ("pez_payaso", 92, 270, "down_right"),
              ("tortuga_marina", 470, 120, "down_left"), ("pulpo", 505, 285, "down"), ("cangrejo", 210, 300, "down"),
              ("raya", 390, 240, "right"), ("medusa", 70, 110, "down"), ("caballa", 560, 180, "left"), ("pez_globo", 150, 190, "right"),
              ("langosta", 460, 320, "down_left")]:
        fish(img, *a)
    place(img, cat("cnt_chest_old"), 560, 258)
    place(img, diver(), 320, 172)
    d = ImageDraw.Draw(img)
    bubbles(d, 340, 148, 8, rng)
    rays(img, [(150, 14), (330, 22), (520, 10)], 20)
    tint(img, (20, 92, 132), 40)

    # recuadro: la misma posición vista desde la superficie
    s = P.water_tile(200, 118, 0.1, (60, 132, 160, 255), (108, 178, 196, 255))
    for a in [("tortuga_marina", 60, 40, "down_right"), ("raya", 150, 85, "right"), ("caballa", 120, 30, "left")]:
        fish(s, a[0], a[1], a[2], a[3], view="top", alpha=110) if a[0] != "none" else None
    place(s, cat("veh_rowboat"), 100, 66)
    bubbles(ImageDraw.Draw(s), 138, 70, 5, rng)
    img.alpha_composite(s, (428, 8))

    h = Hud(img)
    h.d.rectangle([1284, 24, 1884, 378], outline=(168, 132, 84, 255), width=6)
    h.panel(1288, 28, 440, 46)
    h.text(1300, 34, "SUPERFICIE (misma posición)", 26)
    h.bar(24, 24, "Oxígeno", 0.62, (92, 196, 232, 255))
    h.bar(24, 86, "Aguante", 0.80, (232, 188, 76, 255))
    h.panel(24, 148, 300, 132)
    h.text(42, 158, "Capa 1 · Arrecife", 26)
    h.text(42, 194, "Profundidad  -6 m", 24)
    h.text(42, 232, "[E] subir   [Q] bajar", 22, (190, 214, 220, 255))
    h.title("Opción A · Capas: la superficie y el fondo son el mismo mapa; al zambullirte cambia la capa",
            "Capa 0 superficie (bote, sombras de peces) · Capa 1 arrecife · Capa 2 bosque de algas / azul · Capa 3 abismo")
    h.save("opcion_a_capas.png")


def mock_gradient():
    rng = random.Random(9)
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    stops = [(0, (214, 196, 140)), (105, (206, 190, 138)), (135, (128, 190, 172)), (250, (72, 150, 158)), (360, (38, 100, 136)),
             (500, (20, 54, 96)), (640, (8, 20, 48))]

    def col(x):
        for (x0, c0), (x1, c1) in zip(stops, stops[1:]):
            if x <= x1:
                t = max(0, x - x0) / (x1 - x0)
                return tuple(int(a + (b - a) * t) for a, b in zip(c0, c1))
        return stops[-1][1]

    def edge(x, y):
        return int(10 * math.sin(y / 23) + 6 * math.sin(y / 7.3))

    for x in range(W):
        for y in range(H):
            img.putpixel((x, y), col(x + edge(x, y)) + (255,))
    for _ in range(3000):
        x, y = rng.randrange(W), rng.randrange(H)
        r, g, b, _a = img.getpixel((x, y))
        j = int((rng.choice([-18, 16])) * max(0.15, 1 - x / 520))
        d.line([(x, y), (x + rng.randrange(1, 4), y)], fill=(r + j, g + j, b + j, 255))
    foam = [(108 - edge(0, y), y) for y in range(0, H + 6, 6)]
    d.line(foam, fill=(236, 248, 244, 255), width=3)
    d.line([(x - 8, y) for x, y in foam], fill=(176, 158, 116, 255), width=4)
    stones = P.rocks()
    for i in range(20):   # fondo visible: piedras y corales que se apagan con la distancia
        x, y = rng.randrange(140, 440), rng.randrange(20, H)
        st = stones[rng.randrange(3)]
        k = rng.uniform(.35, .9)
        st = st.resize((int(st.width * k), int(st.height * k)), Image.NEAREST)
        st = P.shadow(st, int(255 * max(0.18, 1 - (x - 150) / 330)))
        place(img, st, x, y)
    d = ImageDraw.Draw(img)
    for i in range(70):   # corales someros
        x, y = rng.randrange(150, 300), rng.randrange(10, H)
        c = rng.choice([(214, 108, 112), (226, 152, 82), (186, 112, 172), (218, 194, 104)])
        for _b in range(3):
            d.line([(x, y), (x + rng.randrange(-5, 6), y - rng.randrange(3, 9))], fill=c + (255,), width=1)
    for i in range(130):   # bosque de algas
        x, y = rng.randrange(310, 430), rng.randrange(30, H)
        n = rng.randrange(14, 46)
        g = rng.choice([(40, 104, 70), (30, 84, 66), (66, 114, 58)])
        d.line([(x + 3 * math.sin(k / 5 + i), y - k) for k in range(n)], fill=g + (255,), width=2)
    for y in (70, 130, 250, 320):   # escalón del talud
        d.line([(440 + 12 * math.sin(k / 3), y - 40 + k * 4) for k in range(20)], fill=(10, 28, 56, 255), width=2)
    # pecio: silueta en la zona oscura
    d.polygon([(505, 250), (610, 232), (628, 262), (590, 292), (522, 286)], fill=(20, 30, 48, 255), outline=(52, 70, 92, 255))
    for x in (545, 578):
        d.line([(x, 250), (x + 10, 196)], fill=(42, 56, 76, 255), width=3)
    for x in range(515, 610, 14):
        d.line([(x, 250), (x + 6, 286)], fill=(38, 52, 72, 255), width=2)

    for a in [("cangrejo", 160, 262, "down"), ("pez_payaso", 205, 120, "right"), ("pez_payaso", 228, 132, "left"),
              ("tortuga_marina", 262, 70, "down_right"), ("raya", 292, 290, "up_right"), ("pez_globo", 232, 208, "right"),
              ("pez_dorado", 196, 316, "right"), ("pulpo", 345, 318, "down"), ("atun", 455, 112, "left"), ("medusa", 470, 56, "down"),
              ("medusa", 500, 82, "down"), ("tiburon", 520, 175, "down_left")]:
        fish(img, *a, variant=0)
    for i in range(16):
        fish(img, "sardina", 320 + (i % 5) * 18 + rng.randrange(-4, 5), 150 + (i // 5) * 12, "right", frame=i % 8)
    fish(img, "atun", 575, 140, "left", alpha=110)
    fish(img, "tiburon", 600, 320, "up_left", alpha=90)
    for x0, a in [(330, 30), (420, 45), (500, 55)]:   # niebla por distancia
        lay = Image.new("RGBA", (W - x0, H), (12, 40, 76, a))
        img.alpha_composite(lay, (x0, 0))
    rays(img, [(190, 8), (300, 20), (420, 10), (520, 16)], 16, 90)
    cap = diver()
    place(img, cap, 250, 170)
    bubbles(ImageDraw.Draw(img), 268, 150, 6, rng)
    place(img, cat("veh_rowboat"), 385, 45)

    h = Hud(img)
    h.bar(24, 24, "Oxígeno", 0.74, (92, 196, 232, 255))
    for x, t in [(20, "Playa"), (430, "Arrecife  -2 a -6 m"), (960, "Algas  -8 a -15 m"), (1380, "Azul y pecios  -20 m o más")]:
        h.panel(x, 896, 40 + len(t) * 14, 52)
        h.text(x + 18, 906, t, 24)
    h.title("Opción B · Gradiente continuo: cuanto más lejos de la costa, más hondo",
            "Sin cambios de escena: oscurecimiento, niebla, rayos de luz y fondo visible. La profundidad depende del sitio, no del jugador")
    h.save("opcion_b_gradiente.png")


def mock_submap():
    rng = random.Random(13)
    img = P.water_tile(W, H, 0.3, (12, 30, 52, 255), (20, 46, 72, 255))
    d = ImageDraw.Draw(img)
    img.alpha_composite(P.blob(W, H, 330, 240, 270, 120, random.Random(2), (78, 82, 82)))
    d = ImageDraw.Draw(img)
    for _ in range(1500):
        x, y = rng.randrange(70, 590), rng.randrange(130, 350)
        d.point((x, y), fill=rng.choice([(96, 100, 96, 255), (60, 66, 70, 255), (128, 120, 96, 255)]))
    # casco del pecio
    hull = [(230, 150), (420, 128), (520, 170), (500, 238), (390, 262), (250, 236)]
    d.polygon(hull, fill=(72, 48, 34, 255), outline=(30, 20, 16, 255))
    for k in range(9):
        d.line([(236 + k * 3, 160 + k * 9), (510 - k * 2, 160 + k * 9 - 8)], fill=(100, 68, 44, 255), width=2)
    d.polygon([(330, 165), (400, 160), (390, 215), (345, 218)], fill=(14, 10, 12, 255))
    for x in (275, 445):
        d.line([(x, 170), (x + 30, 62)], fill=(84, 58, 40, 255), width=6)
    d.line([(285, 90), (345, 82)], fill=(84, 58, 40, 255), width=4)
    stones = P.rocks()
    for x, y in [(110, 200), (150, 290), (560, 230), (530, 320), (90, 300), (600, 290)]:
        place(img, stones[rng.randrange(3)], x, y)
    place(img, cat("cnt_chest_treasure"), 362, 238)
    place(img, cat("cnt_chest_old"), 232, 252)
    d = ImageDraw.Draw(img)
    for _ in range(70):   # perlas, monedas, conchas
        x, y = rng.randrange(150, 520), rng.randrange(262, 345)
        d.rectangle([x, y, x + 1, y + 1], fill=rng.choice([(246, 208, 90, 255), (246, 208, 90, 255), (236, 232, 240, 255)]))
    for a in [("pulpo", 470, 205, "down_left"), ("cangrejo", 300, 305, "down"), ("langosta", 430, 300, "down_left"),
              ("medusa", 190, 110, "down"), ("medusa", 520, 90, "down"), ("tiburon", 120, 130, "right"), ("raya", 560, 140, "left")]:
        fish(img, *a)
    dv = diver(helmet=True)
    place(img, dv, 270, 205)
    d = ImageDraw.Draw(img)
    d.line([(262, 190)] + [(262 - k * 2 + 8 * math.sin(k / 6), 190 - k * 5) for k in range(1, 40)], fill=(190, 140, 70, 255), width=2)
    bubbles(d, 284, 184, 9, rng)

    # oscuridad con cono de farol
    dark = Image.new("L", (W, H), 188)
    md = ImageDraw.Draw(dark)
    for r, a in [(165, 150), (130, 100), (100, 55), (68, 10)]:
        md.ellipse([300 - r, 215 - r * .75, 300 + r, 215 + r * .75], fill=a)
    md.polygon([(285, 200), (470, 190), (470, 285)], fill=55)
    shade = Image.new("RGBA", (W, H), (2, 6, 18, 0))
    shade.putalpha(dark)
    img.alpha_composite(shade)
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).polygon([(285, 200), (470, 190), (470, 285)], fill=(255, 214, 130, 30))
    img.alpha_composite(glow)

    # mapa de puntos de inmersión
    mm = P.water_tile(150, 100, 0.5, (52, 118, 148, 255), (84, 150, 176, 255))
    md = ImageDraw.Draw(mm)
    for i, (x, y) in enumerate([(30, 30), (110, 60), (70, 78)]):
        md.ellipse([x - 7, y - 4, x + 7, y + 4], outline=(246, 250, 252, 255))
        md.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(246, 210, 80, 255) if i == 1 else (246, 250, 252, 255))
    md.ellipse([4, 62, 34, 92], fill=(206, 190, 138, 255))
    place(mm, cat("veh_rowboat").resize((30, 24), Image.NEAREST), 110, 46)
    img.alpha_composite(mm, (482, 6))

    h = Hud(img)
    h.d.rectangle([1446, 18, 1896, 318], outline=(168, 132, 84, 255), width=6)
    h.text(1462, 28, "Puntos de inmersión", 26)
    h.bar(24, 24, "Oxígeno", 0.38, (232, 120, 92, 255))
    h.bar(24, 86, "Farol", 0.55, (246, 196, 92, 255))
    h.panel(24, 148, 340, 96)
    h.text(42, 158, "Pecio del mercante", 26)
    h.text(42, 196, "-28 m · cofres 0/2", 24)
    h.title("Opción C · Submapa por punto: desde el bote eliges las burbujas y entras en una escena propia",
            "Cada punto es un nivel pequeño (arrecife, cueva, pecio) con su botín; fácil de diseñar, pero el mar abierto queda como «menú»")
    h.save("opcion_c_submapa.png")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", default="build/pixmotor-cli")
    P.CLI = os.path.abspath(ap.parse_args().cli)
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        P.TMP = tmp
        mock_layers()
        mock_gradient()
        mock_submap()


if __name__ == "__main__":
    main()
