#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Genera catalog/out_demo/: hojas de contacto, comparativas 16/32/64, GIFs (4x, vecino más cercano) y desgaste.

Uso: python3 catalog/make_demo.py [--cli build/pixmotor-cli]
Requiere Pillow. Los GIFs se arman en Python recortando los spritesheets del CLI con el JSON de metadatos
(el motor C++ no escribe GIF). Todo es determinista: sin semilla (preset exacto) salvo donde se indica.
"""
import argparse, json, os, subprocess, sys, tempfile
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out_demo")
BG = (74, 93, 58)   # fondo plano: evita artefactos de transparencia en GIF
Z = 4


def run(cli, *args):
    env = dict(os.environ, PIXMOTOR_CATALOG=os.path.join(HERE))
    subprocess.run([cli, *args], check=True, env=env, stdout=subprocess.DEVNULL)


def render(cli, tmp, entry, anim, params=None, seed=None, dirs=8, size=None):
    d = tempfile.mkdtemp(dir=tmp)
    a = ["catalog", "render", entry, "--anim", anim, "--dirs", str(dirs), "--out", d]
    for k, v in (params or {}).items():
        a += ["--param", f"{k}={v}"]
    if seed is not None:
        a += ["--seed", str(seed)]
    if size:
        a += ["--size", str(size)]
    run(cli, *a)
    meta = json.load(open(os.path.join(d, entry + ".json")))
    sheet = Image.open(os.path.join(d, f"{entry}_{anim}.png")).convert("RGBA")
    return meta, sheet


def frames(meta, sheet, anim, row):
    w, h = meta["frame"]["width"], meta["frame"]["height"]
    info = meta["animations"][anim]
    out = []
    for f in range(info["frames"]):
        c = sheet.crop((f * w, row * h, (f + 1) * w, (row + 1) * h))
        bg = Image.new("RGBA", c.size, BG + (255,))
        bg.alpha_composite(c)
        out.append(bg.convert("RGB").resize((w * Z, h * Z), Image.NEAREST))
    return out, int(round(1000.0 / info["fps"]))


def hjoin(cols, pad=4):
    w = sum(c.width for c in cols) + pad * (len(cols) - 1)
    im = Image.new("RGB", (w, max(c.height for c in cols)), BG)
    x = 0
    for c in cols:
        im.paste(c, (x, 0))
        x += c.width + pad
    return im


def save_gif(name, ims, ms):
    p = os.path.join(OUT, name)
    pal = ims[0].convert("P", palette=Image.ADAPTIVE, colors=64)
    ims = [i.quantize(palette=pal, dither=Image.NONE) for i in ims]
    ims[0].save(p, save_all=True, append_images=ims[1:], duration=ms, loop=0, optimize=True, disposal=1)
    print(f"{name}: {len(ims)} frames, {os.path.getsize(p)//1024} KB")


def pad_to(frs, n):
    return [frs[min(i, len(frs) - 1)] for i in range(n)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", default=os.path.join(HERE, "..", "build", "pixmotor-cli"))
    cli = ap.parse_args().cli
    os.makedirs(OUT, exist_ok=True)
    tmp = tempfile.mkdtemp()
    cats = ["naturaleza", "mobiliario", "iluminacion", "herramientas", "contenedores", "vehiculos"]
    # hojas de contacto de las entradas semilla (32 px) y comparativas 16/32/64
    for c in cats:
        run(cli, "catalog", "sheet", c, "--out", os.path.join(OUT, f"hoja_{c}.png"))
        run(cli, "catalog", "sheet", c, "--sizes", "16,32,64", "--out", os.path.join(OUT, f"tamanos_{c}.png"))
    run(cli, "sizes", "humanoid,pig", "--out", os.path.join(OUT, "tamanos_humanoide_cerdo.png"))

    ROW = 1   # down_right
    # árbol: viento suave vs ráfagas
    m, s = render(cli, tmp, "oak", "idle"); a, ms = frames(m, s, "idle", ROW)
    m, s = render(cli, tmp, "oak", "windy"); b, _ = frames(m, s, "windy", ROW)
    save_gif("arbol_viento_idle_vs_windy.gif", [hjoin([x, y]) for x, y in zip(a, b)], ms * 2)
    # tala: sacudida + caída
    m, s = render(cli, tmp, "oak", "shake"); a, ms = frames(m, s, "shake", ROW)
    m2, s2 = render(cli, tmp, "oak", "fall"); b, ms2 = frames(m2, s2, "fall", ROW)
    save_gif("arbol_tala_sacudida_caida.gif", a + b + [b[-1]] * 6, ms)
    # vela
    m, s = render(cli, tmp, "candle_white", "idle"); a, ms = frames(m, s, "idle", ROW)
    m2, s2 = render(cli, tmp, "lantern_iron", "idle"); b, _ = frames(m2, s2, "idle", ROW)
    save_gif("vela_linterna_parpadeo.gif", [hjoin([x, y]) for x, y in zip(a, pad_to(b, len(a)))], ms * 2)
    # cofre
    m, s = render(cli, tmp, "chest_wood", "open"); a, ms = frames(m, s, "open", ROW)
    m2, s2 = render(cli, tmp, "chest_wood", "close"); b, _ = frames(m2, s2, "close", ROW)
    save_gif("cofre_abrir_cerrar.gif", a + [a[-1]] * 4 + b + [b[-1]] * 3, ms * 2)
    # cultivo (etapas)
    m, s = render(cli, tmp, "wheat", "grow"); a, ms = frames(m, s, "grow", ROW)
    save_gif("cultivo_etapas.gif", [x for x in a for _ in range(2)] + [a[-1]] * 2, 450)
    # rotura: caja, roca y barril
    cols = []
    for e in ["crate_wood", "boulder_grey", "barrel_wood"]:
        m, s = render(cli, tmp, e, "break"); f, ms = frames(m, s, "break", ROW); cols.append(f)
    n = max(len(c) for c in cols)
    cols = [pad_to(c, n) for c in cols]
    save_gif("rotura_shatter.gif", [hjoin([c[i] for c in cols]) for i in range(n)] + [hjoin([c[-1] for c in cols])] * 2, ms)
    # carreta: 8 direcciones
    m, s = render(cli, tmp, "cart_hay", "drive")
    per = [frames(m, s, "drive", r)[0] for r in range(8)]
    ms = frames(m, s, "drive", 0)[1]
    n = len(per[0])
    rows = []
    for i in range(n):
        top = hjoin([per[r][i] for r in range(4)]); bot = hjoin([per[r][i] for r in range(4, 8)])
        im = Image.new("RGB", (top.width, top.height * 2 + 4), BG); im.paste(top, (0, 0)); im.paste(bot, (0, top.height + 4))
        rows.append(im)
    save_gif("carreta_8_direcciones.gif", rows, ms)
    # desgaste 0 / 0.5 / 1 (age, moss, dirt, cracks, damage a la vez)
    for ent in ["boulder_grey", "crate_wood"]:
        cells = []
        for v in [0, 0.5, 1]:
            params = {k: v for k in ("age", "moss", "dirt", "cracks", "damage")}
            m, s = render(cli, tmp, ent, "idle", params=params, seed=3)
            cells.append(frames(m, s, "idle", ROW)[0][0])
        hjoin(cells).save(os.path.join(OUT, f"desgaste_{ent}_0_05_1.png"), optimize=True)
        print(f"desgaste_{ent}_0_05_1.png")
    for t in os.listdir(OUT):   # el CLI deja un .txt con el listado de la hoja
        if t.endswith(".txt"): os.remove(os.path.join(OUT, t))


if __name__ == "__main__":
    main()
