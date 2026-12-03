#!/usr/bin/env python3
# © 2026 Byleem Codex.
# Genera res/icon.png, res/icon.ico y res/icon.icns: un cofre del catálogo dibujado por el propio motor (pixmotor-cli)
# sobre un fondo pixel-art. Uso: make_icon.py <pixmotor-cli> <carpeta catalog> <carpeta res>
import subprocess, sys, tempfile, os
from PIL import Image

cli, catalog, res = sys.argv[1:4]
tmp = tempfile.mkdtemp()
subprocess.run([cli, "catalog", "render", "chest_gold", "--icon", "--size", "64", "--catalog", catalog, "--out", tmp],
               check=True, stdout=subprocess.DEVNULL)
spr = Image.open(os.path.join(tmp, "chest_gold_idle.png")).convert("RGBA")
spr = spr.crop(spr.getbbox())

S = 64  # lienzo lógico 64x64, ampliado x4 con vecino más cercano
bg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
px = bg.load()
BG1, BG2, EDGE, LIGHT = (28, 31, 38, 255), (36, 40, 49, 255), (226, 168, 74, 255), (255, 214, 130, 255)
R = 9
for y in range(S):
    for x in range(S):
        dx = max(R - x, x - (S - 1 - R), 0)
        dy = max(R - y, y - (S - 1 - R), 0)
        if dx * dx + dy * dy > R * R:
            continue
        px[x, y] = BG1 if ((x // 4 + y // 4) & 1) == 0 else BG2
for y in range(S):  # contorno ámbar de 2 px
    for x in range(S):
        if px[x, y][3] == 0:
            continue
        for ddx, ddy in ((-2, 0), (2, 0), (0, -2), (0, 2)):
            nx, ny = x + ddx, y + ddy
            if not (0 <= nx < S and 0 <= ny < S) or px[nx, ny][3] == 0:
                px[x, y] = EDGE if y > 4 else LIGHT
                break
w, h = spr.size
scale = 2 if max(w, h) * 2 <= 50 else 1
spr2 = spr.resize((w * scale, h * scale), Image.NEAREST)
bg.alpha_composite(spr2, ((S - spr2.width) // 2, (S - spr2.height) // 2 + 1))
big = bg.resize((256, 256), Image.NEAREST)
big.save(os.path.join(res, "icon.png"))
big.save(os.path.join(res, "icon.ico"), sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
big.resize((512, 512), Image.NEAREST).save(os.path.join(res, "icon.icns"))
print("iconos en", res, "(sprite", spr.size, "x", scale, ")")
