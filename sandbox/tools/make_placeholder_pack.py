#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Genera un pack PROVISIONAL en sandbox/pack/ siguiendo la especificación del pack de pixmotor.

Uso:  python3 tools/make_placeholder_pack.py [--cli RUTA/pixmotor-cli] [--catalog DIR]
Requiere Pillow. Cuando exista el comando `pack` real, basta con sustituir la carpeta pack/.
"""
import argparse, json, math, os, shutil, subprocess, sys, tempfile
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
RES, PPM, TILE, PITCH = 32, 16, 16, 40
COS_P = math.cos(math.radians(PITCH))

# id, entrada del catálogo, categoría, vistas, size_m (ancho, fondo, alto), tags
SPRITES = [
    ("arbol_pino", "nat_pine", "naturaleza/arboles", 8, (1.2, 1.2, 5.0), ["arbol", "bosque", "nieve"]),
    ("arbol_abedul", "nat_birch", "naturaleza/arboles", 8, (0.9, 0.9, 4.5), ["arbol", "bosque"]),
    ("arbol_abeto_nevado", "nat_fir_snowy", "naturaleza/arboles", 8, (1.2, 1.2, 4.5), ["arbol", "nieve"]),
    ("arbol_muerto", "nat_dead_tree", "naturaleza/arboles", 8, (1.0, 1.0, 3.5), ["arbol", "playa"]),
    ("arbusto_bayas", "nat_bush_berries", "naturaleza/arbustos", 1, (0.9, 0.9, 0.9), ["arbusto", "bayas", "bosque", "playa"]),
    ("arbusto_verde", "nat_bush_green", "naturaleza/arbustos", 1, (1.0, 1.0, 1.0), ["arbusto", "bayas", "bosque", "nieve"]),
    ("roca_gris", "nat_rock_grey", "naturaleza/rocas", 4, (1.2, 1.2, 1.0), ["roca"]),
    ("roca_monton", "nat_rock_pile", "naturaleza/rocas", 4, (1.0, 1.0, 0.8), ["roca"]),
    ("mena_hierro", "nat_ore_iron", "naturaleza/minerales", 4, (1.0, 1.0, 1.0), ["mena", "metal"]),
    ("flor_margarita", "nat_daisy", "naturaleza/flores", 4, (0.3, 0.3, 0.4), ["flor", "bosque"]),
    ("flor_amapola", "nat_poppy", "naturaleza/flores", 4, (0.3, 0.3, 0.4), ["flor", "bosque", "playa"]),
    ("helecho", "nat_fern", "naturaleza/hierbas", 4, (0.6, 0.6, 0.6), ["flor", "bosque", "nieve"]),
    ("cactus", "nat_cactus_saguaro", "naturaleza/desierto_agua", 4, (0.8, 0.8, 2.2), ["arbusto", "playa"]),
    ("edif_fogata", "lit_campfire", "iluminacion/fuego", 4, (1.0, 1.0, 0.7), ["edificio"]),
    ("edif_cofre", "cnt_chest_wood", "contenedores/cofres", 4, (1.0, 0.7, 0.8), ["edificio"]),
    ("edif_banco", "mob_workbench_carpenter", "mobiliario/taller", 4, (1.6, 0.8, 1.0), ["edificio"]),
    ("edif_aserradero", "mob_butcher_block", "mobiliario/taller", 4, (1.2, 1.2, 1.2), ["edificio"]),
    ("edif_cantera", "mob_forge_portable", "mobiliario/taller", 4, (1.2, 1.2, 1.4), ["edificio"]),
    ("edif_huerto", "nat_crop_plot_full", "naturaleza/cultivos", 4, (1.0, 1.0, 0.8), ["edificio"]),
]
CHARACTERS = [("personaje", "humanoid", 8, (0.6, 0.6, 1.75), ["humano"])]
SPRITE_ANIMS = {"idle", "shake", "hit", "cracking", "break", "fall", "open", "close", "grow"}

# id, receta de tiles, tipo, autotile
TILES = [
    ("bosque_suelo", "floor.grass", "floor"), ("bosque_suelo_alt", "floor.forest_floor", "floor"),
    ("bosque_camino", "rdx.dirt", "floor"), ("bosque_agua", "liquid.water", "liquid"),
    ("bosque_acantilado", "wall.cliff_rock_grass", "wall"),
    ("nieve_suelo", "floor.snow", "floor"), ("nieve_suelo_alt", "floor.dirt", "floor"),
    ("nieve_camino", "rdx.snow", "floor"), ("nieve_agua", "liquid.ice", "liquid"),
    ("nieve_acantilado", "wall.cliff_snow", "wall"),
    ("playa_suelo", "rdx.sand", "floor"), ("playa_suelo_alt", "rdx.gravel", "floor"),
    ("playa_camino", "rdx.planks", "floor"), ("playa_agua", "liquid.water", "liquid"),
    ("playa_acantilado", "wall.cliff_sand", "wall"),
]
BIOMES = [
    {"id": "bosque", "label_es": "Bosque", "roles": {"floor": "bosque_suelo", "floor_alt": "bosque_suelo_alt", "path": "bosque_camino", "water": "bosque_agua", "wall": "bosque_acantilado", "cliff": "bosque_acantilado", "rock": "roca_gris"}, "props": ["naturaleza/arboles", "naturaleza/arbustos", "naturaleza/rocas", "naturaleza/flores", "naturaleza/minerales"], "density": 0.1},
    {"id": "nieve", "label_es": "Nieve", "roles": {"floor": "nieve_suelo", "floor_alt": "nieve_suelo_alt", "path": "nieve_camino", "water": "nieve_agua", "wall": "nieve_acantilado", "cliff": "nieve_acantilado", "rock": "roca_gris"}, "props": ["naturaleza/arboles", "naturaleza/arbustos", "naturaleza/rocas", "naturaleza/minerales"], "density": 0.08},
    {"id": "playa", "label_es": "Playa", "roles": {"floor": "playa_suelo", "floor_alt": "playa_suelo_alt", "path": "playa_camino", "water": "playa_agua", "wall": "playa_acantilado", "cliff": "playa_acantilado", "rock": "roca_gris"}, "props": ["naturaleza/arboles", "naturaleza/arbustos", "naturaleza/rocas", "naturaleza/flores"], "density": 0.08},
]


def run(cli, args, env):
    r = subprocess.run([cli] + args, env=env, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit("fallo: %s\n%s%s" % (" ".join(args), r.stdout, r.stderr))


def render_sprite(cli, env, tmp, entry, views, archetype=False, anims="all"):
    out = os.path.join(tmp, entry)
    if archetype:
        run(cli, ["render", entry, "--dirs", str(views), "--size", str(RES), "--anim", anims, "--out", out], env)
    else:
        run(cli, ["catalog", "render", entry, "--dirs", str(views), "--size", str(RES), "--anim", "all", "--out", out], env)
    return out, json.load(open(os.path.join(out, entry + ".json")))


def compose(out, meta, views, keep):
    """Une las hojas por animación en una sola: fila = indice_anim*vistas + vista, columnas = frames."""
    names = [n for n in meta["animations"] if keep is None or n in keep]
    if "idle" in names:
        names.remove("idle"); names.insert(0, "idle")
    sheets = {n: Image.open(os.path.join(out, meta["animations"][n]["sheet"])).convert("RGBA") for n in names}
    fw, fh = meta["frame"]["width"], meta["frame"]["height"]
    cols = max(meta["animations"][n]["frames"] for n in names)
    sheet = Image.new("RGBA", (cols * fw, len(names) * views * fh), (0, 0, 0, 0))
    anims = {}
    for i, n in enumerate(names):
        a = meta["animations"][n]
        sheet.paste(sheets[n].crop((0, 0, a["frames"] * fw, views * fh)), (0, i * views * fh))
        anims[n] = {"row": i * views, "frames": a["frames"], "fps": a["fps"]}
    return sheet, anims, fw, fh


def make_tile(cli, env, tmp, tid, recipe, kind, outdir):
    f = os.path.join(tmp, tid + ".png")
    run(cli, ["tiles", "render", recipe, "--size", str(TILE), "--scale", "1", "--out", f], env)
    im = Image.open(f).convert("RGBA")
    cols = (im.width - 4) // 52
    nfr = 1
    if kind == "liquid":
        nfr = 6
    frames = []
    for k in range(nfr):
        cell = k + 1  # la celda 0 es el mosaico 3x3 de muestra
        x, y = 4 + 52 * (cell % cols), 4 + 52 * (cell // cols)
        frames.append(im.crop((x, y, x + TILE, y + TILE)))
    strip = Image.new("RGBA", (TILE * nfr, TILE))
    for k, fr in enumerate(frames):
        strip.paste(fr, (k * TILE, 0))
    strip.save(os.path.join(outdir, tid + ".png"), optimize=True)
    return {"id": tid, "png": "tiles/%s.png" % tid, "kind": kind, "frames": nfr, "fps": 5 if nfr > 1 else 0, "autotile": "none"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", default=os.environ.get("PIXMOTOR_CLI", "pixmotor-cli"))
    ap.add_argument("--catalog", default=os.path.abspath(os.path.join(ROOT, "..", "catalog")))
    ap.add_argument("--out", default=os.path.join(ROOT, "pack"))
    a = ap.parse_args()
    env = dict(os.environ, PIXMOTOR_CATALOG=a.catalog)
    if os.path.isdir(a.out):
        shutil.rmtree(a.out)
    os.makedirs(os.path.join(a.out, "sprites")); os.makedirs(os.path.join(a.out, "tiles"))
    tmp = tempfile.mkdtemp()
    man = {"version": 1, "res": RES, "px_per_m": PPM, "tile_px": TILE, "camera_pitch_deg": PITCH,
           "placeholder": True, "sprites": [], "characters": [], "tiles": [], "biomes": BIOMES}

    def add(lst, sid, entry, cat, views, size, tags, archetype=False, anims="all", keep=None):
        out, meta = render_sprite(a.cli, env, tmp, entry, views, archetype, anims)
        sheet, an, fw, fh = compose(out, meta, views, keep)
        sheet.save(os.path.join(a.out, "sprites", sid + ".png"), optimize=True)
        # los marcos de relleno son cuadrados 32x32: "scale" ajusta a size_m (la altura en pantalla = alto*cos(pitch)*16 px)
        scale = round(size[2] * COS_P * PPM / (0.85 * fh), 3)
        lst.append({"id": sid, "category": cat, "png": "sprites/%s.png" % sid, "frame_w": fw, "frame_h": fh,
                    "views": views, "anims": an, "size_m": list(size),
                    "anchor_px": [round(meta["anchor"]["x"], 2), round(meta["anchor"]["y"], 2)],
                    "tags": tags, "scale": scale})

    for sid, entry, cat, views, size, tags in SPRITES:
        add(man["sprites"], sid, entry, cat, views, size, tags, keep=SPRITE_ANIMS)
    for sid, entry, views, size, tags in CHARACTERS:
        add(man["characters"], sid, entry, "personajes", views, size, tags, archetype=True, anims="idle,walk")
    for tid, recipe, kind in TILES:
        man["tiles"].append(make_tile(a.cli, env, tmp, tid, recipe, kind, os.path.join(a.out, "tiles")))
    json.dump(man, open(os.path.join(a.out, "manifest.json"), "w"), indent=1, ensure_ascii=False)
    shutil.rmtree(tmp)
    total = sum(os.path.getsize(os.path.join(d, f)) for d, _, fs in os.walk(a.out) for f in fs)
    print("pack listo en %s (%.2f MB, %d sprites, %d tiles)" % (a.out, total / 1e6, len(man["sprites"]), len(man["tiles"])))


if __name__ == "__main__":
    main()
