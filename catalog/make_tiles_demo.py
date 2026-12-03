#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Genera catalog/out_demo/tiles/: mapas de ejemplo por bioma, castillo en sus 4 estados, aldea a 16/32/64,
atlas de autotile, hoja de piezas de muro y GIF del agua.

Uso: python3 catalog/make_tiles_demo.py [--cli build/pixmotor-cli]
Solo usa el CLI del motor (no requiere Pillow).
"""
import argparse, os, subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out_demo", "tiles")
BIOMAS = ["cueva", "castillo", "aldea", "bosque", "mazmorra", "desierto", "nieve", "pantano", "ciudad_moderna", "mina"]


def run(cli, *args):
    subprocess.run([cli, *args, "--catalog", HERE], check=True, stdout=subprocess.DEVNULL)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", default=os.path.join(HERE, "..", "engine", "build", "pixmotor-cli"))
    cli = ap.parse_args().cli
    os.makedirs(OUT, exist_ok=True)
    for b in BIOMAS:   # un bioma en dos estados (nuevo + ruinas) a 16 px
        for st in ("nuevo", "ruinas"):
            run(cli, "tiles", "preview-map", b, "--state", st, "--size", "16", "--scale", "2", "--out", f"{OUT}/mapa_{b}_{st}.png")
    for st in ("nuevo", "gastado", "musgoso", "ruinas"):   # castillo en los 4 estados
        run(cli, "tiles", "preview-map", "castillo", "--state", st, "--size", "16", "--scale", "2", "--out", f"{OUT}/castillo_{st}.png")
    for px, sc in ((16, 4), (32, 2), (64, 1)):   # la misma aldea a 16/32/64
        run(cli, "tiles", "preview-map", "aldea", "--state", "nuevo", "--size", str(px), "--scale", str(sc), "--seed", "7", "--out", f"{OUT}/aldea_{px}.png")
    run(cli, "tiles", "autotile", "floor.dirt", "floor.grass", "--style", "grass", "--size", "16", "--scale", "4", "--out", f"{OUT}/autotile_tierra_sobre_cesped.png")
    run(cli, "tiles", "autotile", "liquid.water", "floor.grass", "--style", "shore", "--trim-ramp", "foam", "--size", "16", "--scale", "4", "--out", f"{OUT}/autotile_agua_orilla.png")
    run(cli, "tiles", "wall", "wall.castle", "--height", "2", "--size", "16", "--scale", "3", "--out", f"{OUT}/muro_castillo_piezas.png")
    run(cli, "tiles", "render", "liquid.water", "--size", "32", "--scale", "4", "--gif", "--out", f"{OUT}/agua.png")
    os.replace(f"{OUT}/agua.png.gif", f"{OUT}/agua.gif")
    os.remove(f"{OUT}/agua.png")


if __name__ == "__main__":
    main()
