#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Reparte las hojas de personaje "persona" en páginas por grupo de animación (lado máximo 4096 px),
quita la hoja ya compuesta (el juego compone cuerpo + equipo al vuelo) y guarda con paleta los sprites
RGBA que caben en 256 colores (sin pérdida). Deja pack/.gdignore: el juego lee los PNG directamente.

Uso: python3 pack_split.py DIR_PACK      (idempotente)
"""
import json, os, sys
from PIL import Image

MAX_SIDE = 4096
GROUPS = [
    ("loco", ["walk", "idle", "run", "sprint", "idle_alt", "jump_start", "jump_air", "fall", "land"]),
    ("mov", ["crouch", "crouch_walk", "roll", "climb_ledge", "hurt", "death", "push", "pick_up", "interact"]),
    ("comb", ["attack_slash1", "attack_slash2", "attack_heavy", "block", "block_walk"]),
    ("herr", ["use_pickaxe", "use_axe", "use_tool"]),
    ("atqm", ["walk_attack_1", "walk_attack_2", "run_attack_1", "run_attack_2"]),
    ("vida", ["swim_idle", "swim", "eat", "drink"]),
    ("herido", ["hurt_front", "hurt_back", "hurt_light", "idle_hurt", "walk_hurt"]),
]


def layout(anims, fw, fh, views):
    """anim -> (pagina, fila, col) y tamaño de cada página."""
    place, size = {}, {}
    known = [a for _, l in GROUPS for a in l]
    groups = GROUPS + [("extra", [a for a in anims if a not in known])]
    max_cols = min(16, MAX_SIDE // fw)
    for page, names in groups:
        row = col = cols = 0
        for n in names:
            if n not in anims:
                continue
            fr = anims[n]["frames"]
            if col and col + fr > max_cols:
                row, col = row + views, 0
            place[n] = (page, row, col)
            col += fr
            cols = max(cols, col)
        if cols:
            size[page] = (cols * fw, (row + views) * fh)
            assert size[page][0] <= MAX_SIDE and size[page][1] <= MAX_SIDE, (page, size[page])
    return place, size


def blank(src, wh):
    if src.mode != "P":
        return Image.new("RGBA", wh, (0, 0, 0, 0))
    trns = src.info.get("transparency")
    clear = trns.index(0) if isinstance(trns, bytes) else int(trns or 0)
    out = Image.new("P", wh, clear)
    out.putpalette(src.getpalette())
    return out


def split_character(d, c):
    fw, fh, views = c["frame_w"], c["frame_h"], c["views"]
    anims = c["anims"]
    place, size = layout(anims, fw, fh, views)

    def cut(rel, out_rel):
        src = Image.open(os.path.join(d, rel))
        src.load()
        pages = {p: blank(src, wh) for p, wh in size.items()}
        for n, (p, row, col) in place.items():
            a = anims[n]
            x, y, w, h = a.get("col", 0) * fw, a["row"] * fh, a["frames"] * fw, views * fh
            pages[p].paste(src.crop((x, y, x + w, y + h)), (col * fw, row * fh))
        kw = {"optimize": True}
        if "transparency" in src.info:
            kw["transparency"] = src.info["transparency"]
        os.makedirs(os.path.dirname(os.path.join(d, out_rel)), exist_ok=True)
        for p, im in pages.items():
            im.save(os.path.join(d, out_rel.replace("{p}", p)), **kw)
        os.remove(os.path.join(d, rel))

    base = "characters/%s/base_{p}.png" % c["id"]
    cut(c["base_png"], base)
    c["base_png"] = base
    for e in c["equipment"]:
        out = e["png"][:-4] + "_{p}.png"
        cut(e["png"], out)
        e["png"] = out
    if "png" in c:
        os.remove(os.path.join(d, c.pop("png")))
    for n, (p, row, col) in place.items():
        anims[n].update({"page": p, "row": row, "col": col})
    c["pages"] = list(size)


def palettize(path):
    """RGBA -> P con tRNS si no pierde nada."""
    im = Image.open(path)
    if im.mode != "RGBA":
        return
    colors = im.getcolors(256)
    if colors is None:
        return
    keys = sorted({c if c[3] else (0, 0, 0, 0) for _, c in colors})
    index = {c: i for i, c in enumerate(keys)}
    data = bytes(index[c if c[3] else (0, 0, 0, 0)] for c in im.getdata())
    out = Image.frombytes("P", im.size, data)
    out.putpalette([v for c in keys for v in c[:3]])
    tmp = path + ".tmp"
    out.save(tmp, "PNG", optimize=True, transparency=bytes(c[3] for c in keys))
    if os.path.getsize(tmp) < os.path.getsize(path):
        os.replace(tmp, path)
    else:
        os.remove(tmp)


def main(d):
    mp = os.path.join(d, "manifest.json")
    m = json.load(open(mp))
    for c in m["characters"]:
        if c.get("equipment") and "{p}" not in c["base_png"]:
            split_character(d, c)
    json.dump(m, open(mp, "w"), separators=(",", ":"), ensure_ascii=False)
    for root, _, files in os.walk(d):
        for f in files:
            p = os.path.join(root, f)
            if f.endswith(".import"):
                os.remove(p)
            elif f.endswith(".png") and os.path.basename(root) in ("sprites", "tiles"):
                palettize(p)
    try:   # recompresión sin pérdida (opcional: pip install pyoxipng; unos 3 MB menos)
        import oxipng
        for root, _, files in os.walk(d):
            for f in files:
                if f.endswith(".png"):
                    oxipng.optimize(os.path.join(root, f), level=3)
    except ImportError:
        print("aviso: sin pyoxipng, el pack queda unos 3 MB más grande")
    open(os.path.join(d, ".gdignore"), "w").close()
    total = sum(os.path.getsize(os.path.join(r, f)) for r, _, fs in os.walk(d) for f in fs)
    print("pack: %.1f MB" % (total / 1e6))


if __name__ == "__main__":
    main(sys.argv[1])
