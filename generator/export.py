# © 2026 Byleem Codex.
"""Exportación: spritesheets PNG, metadatos JSON, SpriteFrames .tres de Godot 4, GIF y hojas de contacto."""
import json
import os
import numpy as np
from PIL import Image, ImageDraw


def _png(arr, path):
    Image.fromarray(np.ascontiguousarray(arr), "RGBA").save(path, format="PNG")


def anim_sheet(res, anim):
    """Filas = direcciones, columnas = frames."""
    rows = [np.concatenate(res.frames[anim][d], 1) for d, _ in res.dirs]
    return np.concatenate(rows, 0)


def combined_sheet(res):
    """Filas = (animación, dirección) en el orden del preset; columnas = máx. de frames."""
    size = res.renderer.cfg.size
    cols = max(res.clips[a].frames for a in res.order)
    rows = []
    for a in res.order:
        for d, _ in res.dirs:
            r = np.concatenate(res.frames[a][d], 1)
            pad = np.zeros((size, size * cols - r.shape[1], 4), np.uint8)
            rows.append(np.concatenate([r, pad], 1))
    return np.concatenate(rows, 0)


def hexc(c):
    return "#%02x%02x%02x" % tuple(c[:3])


def metadata(res, sheet_names, combined_name):
    cfg = res.renderer.cfg
    ppu = cfg.ppu
    dirs = [{"name": n, "azimuth": a, "row": i} for i, (n, a) in enumerate(res.dirs)]
    nd = len(res.dirs)
    anims = {}
    for ai, a in enumerate(res.order):
        c = res.clips[a]
        e = {"frames": c.frames, "fps": c.fps, "loop": c.loop, "kind": c.kind, "events": c.events,
             "sheet": sheet_names[a], "combined_row_start": ai * nd,
             "rows": {n: ai * nd + i for i, (n, _) in enumerate(res.dirs)}}
        if "speed" in c.meta:
            e["speed_px_per_s"] = round(c.meta["speed"] * ppu, 3)
            e["stride_px"] = round(c.meta["stride"] * ppu, 3)
        if c.kind == "transition":
            e["from"], e["to"] = c.meta["from"], c.meta["to"]
            e["from_frame"], e["to_frame"] = c.meta["from_frame"], c.meta["to_frame"]
        anims[a] = e
    trans = [{"name": n, "from": c.meta["from"], "to": c.meta["to"], "from_frame": c.meta["from_frame"],
              "to_frame": c.meta["to_frame"], "frames": c.frames,
              "note": "reproducir 'from' hasta from_frame, luego esta transición, luego 'to' desde to_frame"}
             for n, c in res.clips.items() if c.kind == "transition"]
    return {
        "generator": "paradice-motor", "version": 1, "name": res.name, "seed": res.seed,
        "preset": res.preset.get("name", None),
        "view": {"name": res.view, "pitch_deg": cfg.pitch, "yaw_offset_deg": cfg.yaw_offset,
                 "pixels_per_unit": round(ppu, 4), "mirrored_dirs": res.mirrored},
        "frame": {"width": cfg.size, "height": cfg.size},
        "anchor": {"x": cfg.anchor[0], "y": cfg.anchor[1]},
        "directions": dirs,
        "animations": anims,
        "transitions": trans,
        "combined_sheet": combined_name,
        "palette": sorted(hexc(c) for c in res.renderer.asset.palette()),
        "outline": {"mode": cfg.outline, "global_color": hexc(cfg.outline_color)},
        "shadow": {"enabled": cfg.shadow, "core": list(cfg.shadow_core), "edge": list(cfg.shadow_edge)},
    }


def godot_tres(res, combined_name, res_path="res://"):
    cfg = res.renderer.cfg
    s = cfg.size
    cols = max(res.clips[a].frames for a in res.order)
    sub, anims = [], []
    n = 0
    for ai, a in enumerate(res.order):
        c = res.clips[a]
        for di, (d, _) in enumerate(res.dirs):
            ids = []
            for f in range(c.frames):
                n += 1
                sub.append(f'[sub_resource type="AtlasTexture" id="AtlasTexture_{n}"]\natlas = ExtResource("1")\n'
                           f'region = Rect2({f * s}, {(ai * len(res.dirs) + di) * s}, {s}, {s})\n')
                ids.append(n)
            frames = ", ".join('{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_%d")\n}' % i for i in ids)
            anims.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s_%s",\n"speed": %.1f\n}'
                         % (frames, "true" if c.loop else "false", a, d, c.fps))
    head = f'[gd_resource type="SpriteFrames" load_steps={n + 2} format=3]\n\n'
    head += f'[ext_resource type="Texture2D" path="{res_path}{combined_name}" id="1"]\n\n'
    return head + "\n".join(sub) + "\n[resource]\nanimations = [" + ", ".join(anims) + "]\n"


def write_all(res, out, name=None, tres=True, res_path="res://"):
    os.makedirs(out, exist_ok=True)
    name = name or res.name
    sheet_names = {}
    for a in res.order:
        fn = f"{name}_{a}.png"
        _png(anim_sheet(res, a), os.path.join(out, fn))
        sheet_names[a] = fn
    comb = f"{name}_sheet.png"
    _png(combined_sheet(res), os.path.join(out, comb))
    meta = metadata(res, sheet_names, comb)
    with open(os.path.join(out, f"{name}.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=1, ensure_ascii=False)
    if tres:
        with open(os.path.join(out, f"{name}.tres"), "w", encoding="utf-8") as f:
            f.write(godot_tres(res, comb, res_path))
    return meta


# ---------------------------------------------------------------- previsualización
BG = (96, 128, 84, 255)


def _on_bg(arr, scale, bg=BG):
    im = Image.fromarray(np.ascontiguousarray(arr), "RGBA")
    im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    base = Image.new("RGBA", im.size, bg)
    base.alpha_composite(im)
    return base


def write_gifs(res, out, name=None, scale=4, anims=None):
    os.makedirs(out, exist_ok=True)
    name = name or res.name
    files = []
    for a in anims or res.order:
        c = res.clips[a]
        for d, _ in res.dirs:
            ims = [_on_bg(f, scale).convert("RGB").quantize(colors=48, method=Image.Quantize.MEDIANCUT)
                   for f in res.frames[a][d]]
            fn = os.path.join(out, f"{name}_{a}_{d}.gif")
            ims[0].save(fn, save_all=True, append_images=ims[1:], duration=int(1000 / c.fps), loop=0, disposal=2)
            files.append(fn)
    return files


def contact_sheet(res, path, anims=None, scale=3, label=True):
    """Hoja de contacto: un bloque por animación (filas = direcciones, columnas = frames)."""
    anims = anims or res.order
    s = res.renderer.cfg.size * scale
    pad, lab = 6, 12 if label else 0
    blocks = []
    for a in anims:
        sh = _on_bg(anim_sheet(res, a), scale)
        blocks.append((a, sh))
    W = max(b.width for _, b in blocks) + 2 * pad
    H = sum(b.height + lab + pad for _, b in blocks) + pad
    img = Image.new("RGBA", (W, H), (70, 92, 62, 255))
    dr = ImageDraw.Draw(img)
    y = pad
    for a, b in blocks:
        if label:
            dr.text((pad, y), f"{res.name} / {a} ({res.clips[a].frames}f @ {res.clips[a].fps:g}fps)", fill=(240, 235, 220, 255))
        img.alpha_composite(b, (pad, y + lab))
        y += b.height + lab + pad
    img.convert("RGB").save(path, format="PNG", optimize=True)
    return path


def variants_sheet(results, path, scale=3, cols=2, frame_anim="idle", frame_idx=0):
    """Rejilla de variantes: cada celda muestra el primer frame de 4 direcciones."""
    cells = []
    for r in results:
        want = [d for d in ("down", "right", "up", "left") if d in r.frames[frame_anim]] or list(r.frames[frame_anim])[:4]
        cells.append(np.concatenate([r.frames[frame_anim][d][frame_idx] for d in want], 1))
    cw = max(c.shape[1] for c in cells)
    ch = cells[0].shape[0]
    rows_n = (len(cells) + cols - 1) // cols
    pad = 4
    img = Image.new("RGBA", (cols * (cw * scale + pad) + pad, rows_n * (ch * scale + pad) + pad), (70, 92, 62, 255))
    for i, c in enumerate(cells):
        x = pad + (i % cols) * (cw * scale + pad)
        y = pad + (i // cols) * (ch * scale + pad)
        img.alpha_composite(_on_bg(c, scale), (x, y))
    img.convert("RGB").save(path, format="PNG", optimize=True)
    return path
