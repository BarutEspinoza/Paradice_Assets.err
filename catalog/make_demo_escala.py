#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Comparativa a escala real (catalog/out_demo/escala_real/): objetos lado a lado sobre una cuadrícula de 1 m.

Uso: python3 catalog/make_demo_escala.py [--cli build/pixmotor-cli]. Requiere Pillow.
Usa `pixmotor-cli pack` y recorta la vista 1 (abajo-derecha), fotograma 0 de la animación idle/walk de cada hoja.
"""
import argparse, json, os, subprocess, tempfile
from PIL import Image, ImageDraw
Image.MAX_IMAGE_PIXELS = None   # las hojas de árboles a modo 64 son enormes

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out_demo", "escala_real")
OBJS = [("humanoid", "c"), ("dog", "c"), ("mob_chair_wood", "s"), ("nat_oak", "s"), ("nat_pine", "s"), ("nat_sequoia", "s"), ("veh_car_sedan", "s"),
        ("veh_truck", "s"), ("nat_rock_grey", "s"), ("lit_candle_white", "s"), ("pickaxe_iron", "s")]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", default="build/pixmotor-cli")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    sizes = {}
    for res in (16, 32, 64):
        with tempfile.TemporaryDirectory() as d:
            ids = ",".join(o for o, k in OBJS if k == "s")
            chars = ",".join(o for o, k in OBJS if k == "c")
            subprocess.run([a.cli, "pack", "--catalog", os.path.join(HERE), "--res", str(res), "--ids", ids, "--characters", chars, "--out", d],
                           check=True, stdout=subprocess.DEVNULL)
            m = json.load(open(os.path.join(d, "manifest.json")))
            items = m["characters"] + m["sprites"]
            ppm = m["px_per_m"]
            cells = []
            for o, _ in OBJS:
                s = next(x for x in items if x["id"] == o)
                im = Image.open(os.path.join(d, s["png"])).convert("RGBA")
                an = s["anims"].get("idle") or next(iter(s["anims"].values()))
                row = an["row"] + s["view_map"][1]
                fw, fh = s["frame_w"], s["frame_h"]
                cells.append((o, im.crop((0, row * fh, fw, (row + 1) * fh)), s))
                sizes.setdefault(res, {})[o] = {"frame": [fw, fh], "size_m": s["size_m"]}
            gap = int(ppm)
            W = sum(c[1].width for c in cells) + gap * (len(cells) + 1)
            base = max(c[2]["anchor_px"][1] for c in cells)
            H = int(base + max(c[1].height - c[2]["anchor_px"][1] for c in cells) + gap)
            img = Image.new("RGBA", (int(W), H), (86, 112, 72, 255))
            dr = ImageDraw.Draw(img)
            step = int(ppm)   # cuadrícula de 1 m
            for x in range(0, int(W), step): dr.line([(x, 0), (x, H)], fill=(96, 124, 80, 255))
            for y in range(int(base) % step, H, step): dr.line([(0, y), (int(W), y)], fill=(96, 124, 80, 255))
            x = gap
            for o, c, s in cells:
                img.alpha_composite(c, (x, int(base - s["anchor_px"][1])))
                x += c.width + gap
            z = {16: 4, 32: 3, 64: 2}[res]
            img.resize((img.width * z, img.height * z), Image.NEAREST).save(os.path.join(OUT, f"escala_real_{res}.png"))
    json.dump(sizes, open(os.path.join(OUT, "tamanos.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
