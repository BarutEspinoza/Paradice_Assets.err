# © 2026 Byleem Codex.
"""Regenera las salidas de demostración en generator/out_demo/ (python -m generator.make_demo).

Hojas generadas (todas con fondo verde, PNG optimizado, < 4 MB en total):
  pig_vs_piglet.png           cerdo procedural junto al lechón del juego (referencia opcional)
  humanoid_8dir_32.png / _64  caminar y correr en 8 direcciones
  quadrupeds_lineup.png       perro / gato / cerdo en fila (4 direcciones, paso)
  items_icons.png             8 variantes por objeto (modo icono)
  slider_extremes.png         humanoide en mínimo / por defecto / máximo de cada deslizador corporal
  + hojas de atlas, JSON y .tres del humanoide, variantes y vistas por defecto."""
import os
import time

import numpy as np
from PIL import Image, ImageDraw

from . import export, schema
from .pipeline import build_result

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out_demo")
PIGLET = "/home/user/paradice.err/sprite/mobs/animals/Piglet_animation_with_shadow.png"
BG = (96, 128, 84, 255)
LABEL = (240, 235, 220, 255)


def _tile(arr, scale):
    return export._on_bg(arr, scale)


def _row(frames, scale, gap=2):
    tiles = [_tile(f, scale) for f in frames]
    W = sum(t.width for t in tiles) + gap * (len(tiles) - 1)
    img = Image.new("RGBA", (W, max(t.height for t in tiles)), BG)
    x = 0
    for t in tiles:
        img.alpha_composite(t, (x, 0))
        x += t.width + gap
    return img


def _stack(rows, labels=None, pad=6, lab=12):
    """Apila imágenes con etiqueta opcional encima de cada una."""
    labels = labels or [None] * len(rows)
    W = max(r.width for r in rows) + 2 * pad
    H = sum(r.height + (lab if l else 0) + pad for r, l in zip(rows, labels)) + pad
    img = Image.new("RGBA", (W, H), (70, 92, 62, 255))
    dr = ImageDraw.Draw(img)
    y = pad
    for r, l in zip(rows, labels):
        if l:
            dr.text((pad, y), l, fill=LABEL)
            y += lab
        img.alpha_composite(r, (pad, y))
        y += r.height + pad
    return img


def _save(img, name):
    path = os.path.join(OUT, name)
    img.convert("RGB").save(path, format="PNG", optimize=True)
    return path


def _first(res, anim, d, i=0):
    return res.frames[anim][d][i]


def pig_vs_piglet(jobs):
    res = build_result("pig", preset="paradice", anims=["walk", "idle"], jobs=jobs)
    rows, labels = [], []
    for d in ("down", "up", "left", "right"):
        rows.append(_row(res.frames["walk"][d], 4))
        labels.append(f"cerdo procedural / walk / {d}")
    if os.path.exists(PIGLET):
        sh = np.array(Image.open(PIGLET).convert("RGBA"))
        for r, d in enumerate(("down", "up", "left", "right")):
            rows.append(_row([sh[r * 32:(r + 1) * 32, c * 32:(c + 1) * 32] for c in range(6)], 4))
            labels.append(f"lechon del juego / walk / {d}")
    return _save(_stack(rows, labels), "pig_vs_piglet.png")


def humanoid_sheets(jobs):
    for size in (32, 64):
        res = build_result("humanoid", preset="paradice", size=size, anims=["walk", "run"], jobs=jobs)
        sc = 3 if size == 32 else 2
        rows, labels = [], []
        for a in ("walk", "run"):
            for d, _ in res.dirs:
                rows.append(_row(res.frames[a][d], sc, gap=1))
                labels.append(f"humanoide {size}px / {a} / {d}")
        # una sola imagen por animación para mantener el peso bajo
        half = len(res.dirs)
        _save(_stack(rows[:half], labels[:half]), f"humanoid_walk_8dir_{size}.png")
        _save(_stack(rows[half:], labels[half:]), f"humanoid_run_8dir_{size}.png")
    return res


def quadrupeds(jobs):
    rows, labels = [], []
    for name in ("dog", "cat", "pig"):
        res = build_result(name, preset="paradice", anims=["walk"], ndirs=4, jobs=jobs)
        rows.append(_row([res.frames["walk"][d][k] for d in ("down", "up", "left", "right") for k in (0, 3)], 4))
        labels.append(f"{name} / walk frames 0 y 3 de down, up, left, right")
    return _save(_stack(rows, labels), "quadrupeds_lineup.png")


def items_sheet(jobs):
    rows, labels = [], []
    kinds = [p for p in schema.schema("item") if p["id"] == "kind"][0]["options"]
    for k in kinds:
        frames = []
        for seed in range(8):
            r = build_result("item", preset="icon", seed=seed, extra_params={"kind": k["id"]}, jobs=1)
            frames.append(r.frames["idle"][r.dirs[0][0]][0])
        rows.append(_row(frames, 3))
        labels.append(f"{k['id']} (icono 32 px, 8 variantes)")
    return _save(_stack(rows, labels), "items_icons.png")


def slider_extremes(jobs):
    rows, labels = [], []
    sliders = [p for p in schema.schema("humanoid") if p["type"] == "float"]
    for p in sliders:
        frames = []
        for v in (p["min"], p["default"], p["max"]):
            r = build_result("humanoid", preset="paradice", ndirs=1, anims=["idle"], extra_params={p["id"]: v}, jobs=1)
            frames.append(r.frames["idle"][r.dirs[0][0]][0])
        rows.append(_row(frames, 3))
        labels.append(f"{p['id']}: {p['min']} / {p['default']} / {p['max']}")
    # dos columnas para que la hoja sea más compacta
    half = (len(rows) + 1) // 2
    cols = []
    for part in (slice(0, half), slice(half, None)):
        cols.append(_stack(rows[part], labels[part]))
    W = sum(c.width for c in cols)
    img = Image.new("RGBA", (W, max(c.height for c in cols)), (70, 92, 62, 255))
    x = 0
    for c in cols:
        img.alpha_composite(c, (x, 0))
        x += c.width
    return _save(img, "slider_extremes.png")


def main():
    os.makedirs(OUT, exist_ok=True)
    jobs = min(4, os.cpu_count() or 1)
    t = time.time()
    steps = [("pig_vs_piglet", pig_vs_piglet), ("humanoide 8dir 32/64", humanoid_sheets),
             ("cuadrupedos", quadrupeds), ("objetos", items_sheet), ("deslizadores", slider_extremes)]
    for name, fn in steps:
        t0 = time.time()
        fn(jobs)
        print(f"{name}: {time.time() - t0:.1f}s")
    jobs_cfg = [
        ("humanoid_paradice_8dir", dict(asset="humanoid", preset="paradice", anims=["walk", "run", "walk_to_run"])),
        ("humanoid_rpg34_4dir_walk", dict(asset="humanoid", view="rpg34", ndirs=4, anims=["walk"], preset="default")),
        ("humanoid_side_walk", dict(asset="humanoid", view="side", ndirs=4, anims=["walk"], preset="default")),
        ("tree_sway", dict(asset="tree", view="rpg34", ndirs=4, anims=["idle"], preset="default")),
        ("chair_iso_8dir", dict(asset="chair", view="iso", ndirs=8, anims=["idle"], preset="default")),
    ]
    for name, kw in jobs_cfg:
        kw = dict(kw)
        res = build_result(kw.pop("asset"), jobs=jobs, **kw)
        export.contact_sheet(res, os.path.join(OUT, f"{name}_contact.png"))
        if name == "humanoid_paradice_8dir":
            export.write_all(res, os.path.join(OUT, "humanoid_paradice_sheets"), tres=True)
    from .cli import main as cli
    cli(["variants", "humanoid", "--count", "16", "--seed", "1", "--out", os.path.join(OUT, "variants"),
         "--anim", "idle", "--dirs", "4", "--preset", "paradice"])
    print(f"total {time.time() - t:.1f}s")


if __name__ == "__main__":
    main()
