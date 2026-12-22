#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Ajusta el manifest del pack real para el sandbox: etiquetas de bioma, roles de bioma y alias de edificios.

Uso: python3 pack_post.py DIR_PACK
"""
import json, os, sys
from PIL import Image

BIOME = {  # etiqueta de bioma por sprite (sin etiqueta = aparece en todos)
    "nat_pine": ["bosque", "nieve"], "nat_pine_tall": ["bosque", "nieve"], "nat_spruce": ["bosque", "nieve"], "nat_fir_young": ["nieve", "bosque"],
    "nat_birch": ["bosque"], "nat_oak": ["bosque"], "nat_oak_old": ["bosque"], "nat_beech": ["bosque"], "nat_maple": ["bosque"],
    "nat_poplar": ["bosque"], "nat_apple": ["bosque"], "nat_sequoia": ["bosque"], "nat_willow": ["bosque"], "nat_jungle_tree": ["bosque"],
    "nat_birch_snowy": ["nieve"], "nat_oak_snowy": ["nieve"], "nat_oak_bare_snowy": ["nieve"], "nat_cedar_snowy": ["nieve"],
    "nat_cypress": ["bosque", "playa"], "nat_dead_tree": ["playa", "nieve"], "nat_palm_coconut": ["playa"], "nat_palm_short": ["playa"],
    "nat_olive": ["playa"], "nat_baobab": ["playa"],
    "nat_bush_snowy": ["nieve"], "nat_bush_snowy_berries": ["nieve"], "nat_bush_holly": ["nieve", "bosque"], "nat_bush_dry": ["playa"],
    "nat_rock_sandstone": ["playa"], "nat_rock_snowy": ["nieve"], "nat_rock_mossy": ["bosque"],
    "nat_daisy": ["bosque"], "nat_poppy": ["bosque", "playa"], "nat_cosmos": ["bosque"], "nat_tulip_red": ["bosque"], "nat_dandelion": ["bosque", "playa"],
    "nat_lavender": ["playa"], "nat_bellflower_blue": ["bosque"], "nat_fern": ["bosque"], "nat_grass_flowers": ["bosque"], "nat_sunflower": ["playa"],
}
ALIAS = {  # id que usa el codigo del sandbox -> id del catalogo
    "edif_fogata": "lit_campfire", "edif_cofre": "cnt_chest_wood", "edif_banco": "mob_workbench_carpenter",
    "edif_aserradero": "mob_butcher_block", "edif_cantera": "mob_forge_portable", "edif_huerto": "nat_crop_plot_full",
}
# solo estos ids cuentan como "roca" / "mena" en el generador del mundo (las demas rocas quedan como decoracion fuera de las listas)
CATEGORY = {"nat_pebbles": "naturaleza/hierbas"}

d = sys.argv[1]
mp = os.path.join(d, "manifest.json")
m = json.load(open(mp))
by = {s["id"]: s for s in m["sprites"]}
for sid, tags in BIOME.items():
    if sid in by:
        by[sid]["tags"] = [t for t in by[sid].get("tags", []) if t not in ("bosque", "nieve", "playa")] + tags
for sid, cat in CATEGORY.items():
    if sid in by:
        by[sid]["category"] = cat
for alias, src in ALIAS.items():
    if src in by:
        c = json.loads(json.dumps(by[src]))
        c["id"] = alias
        c["tags"] = list(c.get("tags", [])) + ["edificio"]
        m["sprites"].append(c)

# --- tiles de una sola celda a partir de atlas (autotiles) y del muro de castillo del catalogo (el sandbox pinta cada rol con 1 baldosa)
tiles = {t["id"]: t for t in m["tiles"]}
TP = m["tile_px"]
CLIFF_SRC = {"bosque": "t_elev_cliff_montana_pasto", "nieve": "t_elev_cliff_nieve_roca", "playa": "t_elev_cliff_nieve_roca"}
SAND = (236, 206, 150)


def add_tile(tid, img, frames, fps, kind):
    rel = "tiles/%s.png" % tid
    img.save(os.path.join(d, rel), optimize=True)
    t = {"id": tid, "label_es": tid, "png": rel, "kind": kind, "type": "tile", "tile_px": TP, "frames": frames, "fps": fps,
         "autotile": "none", "atlas": {}}
    m["tiles"].append(t)
    return tid


def full_cell(t):
    at = t["atlas"]
    cells = {c["mask"]: c for c in at["cells"]}
    c = cells[max(cells)]   # mascara con mas vecinos iguales = interior del terreno; las animaciones intercalan sus frames en x
    return c["x"], c["y"], at["cols"] * TP, at["rows"] * TP


for b in m.get("biomes", []):
    bid, roles = b["id"], b["roles"]
    for role in ("floor_alt", "path", "water"):
        t = tiles.get(roles.get(role, ""))
        if not t or t["type"] != "autotile":
            continue
        im = Image.open(os.path.join(d, t["png"])).convert("RGBA")
        cx, cy, aw, _ = full_cell(t)
        n = t["frames"]
        strip = Image.new("RGBA", (TP * n, TP))
        for f in range(n):
            strip.paste(im.crop(((cx + f) * TP, cy * TP, (cx + f + 1) * TP, (cy + 1) * TP)), (f * TP, 0))
        roles[role] = add_tile("%s.%s_sb" % (bid, role), strip, n, t["fps"], t["kind"])
    src = tiles.get(CLIFF_SRC.get(bid, ""))
    if src:   # la hoja del muro se exporta a 3x con 2 px de margen: celda (col 6, fila de muro) -> 32x64 -> mitad inferior
        im = Image.open(os.path.join(d, src["png"])).convert("RGBA")
        c = 3 * TP + 2   # celda a 3x con 2 px de margen
        x0, y0 = 6 * c + 2 + 1, 6 * c + 4 + 1
        cell = im.crop((x0, y0, x0 + 3 * TP, y0 + 6 * TP))
        face = cell.resize((TP, 2 * TP), Image.NEAREST)
        face = face.crop((0, TP, TP, 2 * TP))
        if bid == "playa":
            px = face.load()
            for yy in range(face.height):
                for xx in range(face.width):
                    r, g, bl, a = px[xx, yy]
                    l = (r + g + bl) / 3 / 255.0
                    px[xx, yy] = (int(SAND[0] * (0.45 + l)), int(SAND[1] * (0.45 + l)), int(SAND[2] * (0.45 + l)), a)
                    px[xx, yy] = tuple(min(255, v) for v in px[xx, yy][:3]) + (a,)
        cid = add_tile("%s.cliff" % bid, face, 1, 0, "wall")
        roles["wall"] = cid
        roles["cliff"] = cid
m["tiles"] = [t for t in m["tiles"] if not t["id"].startswith("t_elev_")]
for f in os.listdir(os.path.join(d, "tiles")):
    if f.startswith("t_elev_"):
        os.remove(os.path.join(d, "tiles", f))
m["placeholder"] = False
# rol "rock" de cada bioma: una roca del propio pack
for b in m.get("biomes", []):
    b.setdefault("roles", {})["rock"] = "nat_rock_grey"
json.dump(m, open(mp, "w"), indent=1, ensure_ascii=False)
print("manifest ajustado:", len(m["sprites"]), "sprites,", len(m["characters"]), "personajes")
