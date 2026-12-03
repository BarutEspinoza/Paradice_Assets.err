#!/usr/bin/env python3
"""Genera las recetas genéricas (parametrizadas al máximo) de caminos, urbano, interiores, rieles y rocas."""
import json, os
CAT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))

TILE_RAMPS = "grass grass_dark grass_dry grass_swamp earth mud bog sand sandstone snow ice gravel flag wall_stone wall_dark cream mortar cobble brick brick_brown cave_rock slate marble marble_dark concrete asphalt paint_white paint_yellow carpet_red carpet_blue carpet_green hay rail water water_deep water_swamp lava lava_crust shadow".split()
ENG_RAMPS = "wood wood_light bark stone metal iron bronze gold glass cushion moss dirt leather cloth_red cloth_blue cloth_green cloth_ochre cloth_purple cloth_teal cloth_linen fur_brown fur_grey fur_white fur_cream fur_black fur_orange leaf_green leaf_dark leaf_autumn".split()
ALLR = TILE_RAMPS + ENG_RAMPS

def F(id, label, lo, hi, d): return {"id": id, "label_es": label, "type": "float", "min": lo, "max": hi, "default": d}
def I(id, label, lo, hi, d): return {"id": id, "label_es": label, "type": "int", "min": lo, "max": hi, "default": d}
def R(id, label, d): return {"id": id, "label_es": label, "type": "enum", "options_ramps": ALLR, "default": d}
def E(id, label, opts, d): return {"id": id, "label_es": label, "type": "enum", "options": [{"id": o, "label_es": o} for o in opts], "default": d}

def rec(id, label, tags, gtype, params, gen, cat, **kw):
    r = {"id": id, "label_es": label, "category": cat, "tags": tags, "params": params, "gen": dict(gen, type=gtype)}
    r.update(kw)
    return r

def build():
    out = {}
    # ---- caminos
    c = []
    c.append(rec("rdx.dirt", "Camino de tierra (genérico)", ["camino", "tierra"], "dirt",
        [R("ramp", "Tierra", "earth"), F("pebbles", "Guijarros", 0, 20, 4), F("wet", "Humedad", 0, 1, 0), F("litter", "Hojarasca", 0, 30, 0),
         F("ruts", "Surcos", 0, 1, 0), F("mottle", "Moteado", 0, 1, 0.3), R("pebble_ramp", "Guijarro", "gravel"), R("litter_ramp", "Hojarasca", "leaf_autumn")],
        {"ramp": "$ramp", "pebbles": "pebbles", "wet": "wet", "litter": "litter", "ruts": "ruts", "mottle": "mottle", "pebble_ramp": "$pebble_ramp", "litter_ramp": "$litter_ramp"}, "caminos"))
    stone = [R("ramp", "Piedra", "cobble"), I("cells", "Piedras", 2, 8, 4), F("jitter", "Irregularidad", 0, 1, 0.5), F("mortar", "Junta", 0, 0.2, 0.05),
             R("gap_ramp", "Junta", "mortar"), F("bevel", "Bisel", 0, 0.4, 0.1), F("tone_var", "Variación de tono", 0, 0.6, 0.25), F("dome", "Abombado", 0, 1, 0.3)]
    sg = {"ramp": "$ramp", "cells": "cells", "jitter": "jitter", "mortar": "mortar", "gap_ramp": "$gap_ramp", "bevel": "bevel", "tone_var": "tone_var", "dome": "dome"}
    c.append(rec("rdx.cobble", "Adoquín (genérico)", ["camino", "adoquín"], "cobble", stone, sg, "caminos"))
    c.append(rec("rdx.slabs", "Losas (genérico)", ["camino", "losa"], "slabs", stone, sg, "caminos"))
    c.append(rec("rdx.gravel", "Grava (genérico)", ["camino", "grava"], "gravel",
        [R("ramp", "Grava", "gravel"), I("cells", "Piedras", 4, 20, 10), F("mortar", "Junta", 0, 0.2, 0.05), R("gap_ramp", "Fondo", "mortar"), F("tone_var", "Tono", 0, 0.6, 0.3)],
        {"ramp": "$ramp", "cells": "cells", "mortar": "mortar", "gap_ramp": "$gap_ramp", "tone_var": "tone_var"}, "caminos"))
    c.append(rec("rdx.sand", "Arena (genérico)", ["camino", "arena"], "sand",
        [R("ramp", "Arena", "sand"), I("ripples", "Ondas", 0, 8, 3), F("contrast", "Contraste", 0, 1, 0.24), F("slope", "Pendiente", -1, 1, 0), F("speckle", "Granulado", 0, 1, 0.2)],
        {"ramp": "$ramp", "ripples": "ripples", "contrast": "contrast", "slope": "slope", "speckle": "speckle"}, "caminos"))
    c.append(rec("rdx.snow", "Nieve (genérico)", ["camino", "nieve"], "snow",
        [R("ramp", "Nieve", "snow"), F("drifts", "Ventiscas", 0, 1, 0.6), F("sparkle", "Brillo", 0, 1, 0.5)],
        {"ramp": "$ramp", "drifts": "drifts", "sparkle": "sparkle"}, "caminos"))
    planks = [R("ramp", "Madera", "wood_light"), E("dir", "Dirección", ["h", "v"], "h"), I("boards", "Tablas", 2, 8, 4), I("segments", "Segmentos", 1, 4, 2),
              R("gap_ramp", "Junta", "wood"), F("grain", "Veta", 0, 1, 0.5), F("nails", "Clavos", 0, 1, 0.4), F("tone_var", "Tono", 0, 0.6, 0.3), F("bevel", "Bisel", 0, 0.4, 0.1)]
    pg = {"ramp": "$ramp", "dir": "$dir", "boards": "boards", "segments": "segments", "gap_ramp": "$gap_ramp", "grain": "grain", "nails": "nails", "tone_var": "tone_var", "bevel": "bevel"}
    c.append(rec("rdx.planks", "Pasarela de tablas (genérico)", ["camino", "madera"], "planks", planks, pg, "caminos"))
    bricks = [R("ramp", "Ladrillo", "brick_brown"), E("bond", "Aparejo", ["running", "stack", "flemish"], "running"), I("rows", "Hiladas", 2, 10, 4), I("cols", "Columnas", 1, 6, 2),
              F("mortar", "Junta", 0, 0.2, 0.06), R("gap_ramp", "Junta", "mortar"), F("tone_var", "Tono", 0, 0.6, 0.25), F("chip", "Desconchado", 0, 1, 0.1), F("bevel", "Bisel", 0, 0.4, 0.1)]
    bg = {"ramp": "$ramp", "bond": "$bond", "rows": "rows", "cols": "cols", "mortar": "mortar", "gap_ramp": "$gap_ramp", "tone_var": "tone_var", "chip": "chip", "bevel": "bevel"}
    c.append(rec("rdx.bricks", "Ladrillo/calzada (genérico)", ["camino", "ladrillo"], "bricks", bricks, bg, "caminos"))
    out["caminos/caminos_gen.json"] = c

    # ---- urbano
    u = []
    u.append(rec("urx.asphalt", "Asfalto (genérico)", ["asfalto", "calle"], "road",
        [R("ramp", "Asfalto", "asphalt"), E("marks", "Marca", ["none", "center", "double", "dashed", "edges", "crosswalk", "stopline", "parking"], "none"),
         E("dir", "Dirección", ["h", "v"], "h"), F("lane_width", "Ancho de carril", 0.2, 0.9, 0.5), R("mark_ramp", "Pintura", "paint_white"), R("mark2_ramp", "Pintura 2", "paint_yellow"), F("wear", "Desgaste de pintura", 0, 1, 0)],
        {"ramp": "$ramp", "marks": "$marks", "dir": "$dir", "lane_width": "lane_width", "mark_ramp": "$mark_ramp", "mark2_ramp": "$mark2_ramp", "wear": "wear"}, "urbano"))
    u.append(rec("urx.sidewalk", "Acera (genérico)", ["acera", "ciudad"], "sidewalk",
        [R("ramp", "Losa", "concrete"), E("kerb", "Bordillo", ["none", "n", "s", "e", "w"], "none"), I("slabs", "Losas", 1, 4, 2), F("cracks", "Grietas", 0, 1, 0),
         R("gap_ramp", "Junta", "slate"), R("road_ramp", "Calzada", "asphalt"), F("tone_var", "Tono", 0, 0.6, 0.15)],
        {"ramp": "$ramp", "kerb": "$kerb", "slabs": "slabs", "cracks": "cracks", "gap_ramp": "$gap_ramp", "road_ramp": "$road_ramp", "tone_var": "tone_var"}, "urbano"))
    u.append(rec("urx.cobble", "Adoquín urbano (genérico)", ["adoquín", "plaza"], "cobble", stone, sg, "urbano"))
    u.append(rec("urx.slabs", "Losas urbanas (genérico)", ["losa", "plaza"], "slabs", stone, sg, "urbano"))
    u.append(rec("urx.bricks", "Ladrillo urbano (genérico)", ["ladrillo", "plaza"], "bricks", bricks, bg, "urbano"))
    u.append(rec("urx.tiles", "Baldosa urbana (genérico)", ["baldosa", "ciudad"], "tiles",
        [E("pattern", "Patrón", ["plain", "checker", "offset", "diamond"], "plain"), R("ramp", "Baldosa", "concrete"), R("ramp2", "Baldosa 2", "concrete"), I("n", "Baldosas", 1, 8, 2),
         F("tone2", "Tono 2", 0, 1, 0.55), R("gap_ramp", "Junta", "slate"), F("grout", "Junta", 0, 0.2, 0.04), F("bevel", "Bisel", 0, 0.4, 0.1), F("speckle", "Granulado", 0, 1, 0.2), F("tone_var", "Tono", 0, 0.6, 0.12)],
        {"pattern": "$pattern", "ramp": "$ramp", "ramp2": "$ramp2", "n": "n", "tone2": "tone2", "gap_ramp": "$gap_ramp", "grout": "grout", "bevel": "bevel", "speckle": "speckle", "tone_var": "tone_var"}, "urbano"))
    u.append(rec("urx.flat", "Superficie lisa (genérico)", ["liso", "ciudad"], "flat",
        [R("ramp", "Color", "concrete"), F("speckle", "Granulado", 0, 1, 0.3), F("tone", "Tono", 0, 1, 0.5)],
        {"ramp": "$ramp", "speckle": "speckle", "tone": "tone"}, "urbano"))
    u.append(rec("urx.gravel", "Gravilla urbana (genérico)", ["grava", "ciudad"], "gravel",
        [R("ramp", "Grava", "gravel"), I("cells", "Piedras", 4, 20, 10), F("mortar", "Junta", 0, 0.2, 0.05), R("gap_ramp", "Fondo", "mortar"), F("tone_var", "Tono", 0, 0.6, 0.3)],
        {"ramp": "$ramp", "cells": "cells", "mortar": "mortar", "gap_ramp": "$gap_ramp", "tone_var": "tone_var"}, "urbano"))
    out["urbano/urbano_gen.json"] = u

    # ---- interiores
    n = []
    n.append(rec("intx.parquet", "Parqué (genérico)", ["parqué", "interior"], "parquet",
        [E("pattern", "Patrón", ["herringbone", "basket"], "herringbone"), R("ramp", "Madera", "wood_light"), I("n", "Piezas", 2, 8, 4), R("gap_ramp", "Junta", "wood"), F("tone_var", "Tono", 0, 0.6, 0.3)],
        {"pattern": "$pattern", "ramp": "$ramp", "n": "n", "gap_ramp": "$gap_ramp", "tone_var": "tone_var"}, "interiores"))
    n.append(rec("intx.planks", "Duela (genérico)", ["duela", "interior"], "planks", planks, pg, "interiores"))
    n.append(rec("intx.tatami", "Tatami (genérico)", ["tatami", "interior"], "tatami",
        [I("mats", "Esteras", 1, 4, 2), R("ramp", "Esterilla", "hay"), R("border_ramp", "Borde", "carpet_green")],
        {"mats": "mats", "ramp": "$ramp", "border_ramp": "$border_ramp"}, "interiores"))
    n.append(rec("intx.carpet", "Alfombra (genérico)", ["alfombra", "interior"], "carpet",
        [E("pattern", "Patrón", ["plain", "stripes", "diamond", "runner", "checker", "border"], "border"), R("ramp", "Color", "carpet_red"), R("ramp2", "Acento", "gold"), I("n", "Repeticiones", 1, 6, 2), F("weave", "Tejido", 0, 1, 0.4)],
        {"pattern": "$pattern", "ramp": "$ramp", "ramp2": "$ramp2", "n": "n", "weave": "weave"}, "interiores"))
    n.append(rec("intx.tiles", "Azulejo (genérico)", ["azulejo", "interior"], "tiles",
        [E("pattern", "Patrón", ["plain", "checker", "offset", "diamond"], "plain"), R("ramp", "Baldosa", "cream"), R("ramp2", "Baldosa 2", "slate"), I("n", "Baldosas", 1, 8, 2),
         F("tone2", "Tono 2", 0, 1, 0.55), R("gap_ramp", "Junta", "slate"), F("grout", "Junta", 0, 0.2, 0.04), F("bevel", "Bisel", 0, 0.4, 0.1), F("speckle", "Granulado", 0, 1, 0.1), F("tone_var", "Tono", 0, 0.6, 0.12)],
        {"pattern": "$pattern", "ramp": "$ramp", "ramp2": "$ramp2", "n": "n", "tone2": "tone2", "gap_ramp": "$gap_ramp", "grout": "grout", "bevel": "bevel", "speckle": "speckle", "tone_var": "tone_var"}, "interiores"))
    n.append(rec("intx.marble", "Mármol (genérico)", ["mármol", "interior"], "marble",
        [R("ramp", "Mármol", "marble"), I("veins", "Vetas", 0, 6, 2), F("vein_width", "Ancho de veta", 0, 1, 0.3), F("warp", "Ondulación", 0, 1, 0.4), I("n", "Losas", 1, 6, 2),
         R("gap_ramp", "Junta", "marble_dark"), F("grout", "Junta", 0, 0.2, 0.03), F("bevel", "Bisel", 0, 0.4, 0.1)],
        {"ramp": "$ramp", "veins": "veins", "vein_width": "vein_width", "warp": "warp", "n": "n", "gap_ramp": "$gap_ramp", "grout": "grout", "bevel": "bevel"}, "interiores"))
    n.append(rec("intx.slabs", "Losas de interior (genérico)", ["losa", "interior"], "slabs", stone, sg, "interiores"))
    n.append(rec("intx.cave", "Roca tallada (genérico)", ["roca", "interior"], "cave_rock",
        [R("ramp", "Roca", "cave_rock"), I("cells", "Piedras", 2, 8, 3), F("jitter", "Irregularidad", 0, 1, 0.6), F("mortar", "Junta", 0, 0.2, 0.05), R("gap_ramp", "Junta", "cave_rock"), F("bevel", "Bisel", 0, 0.4, 0.1), F("tone_var", "Tono", 0, 0.6, 0.25)],
        {"ramp": "$ramp", "cells": "cells", "jitter": "jitter", "mortar": "mortar", "gap_ramp": "$gap_ramp", "bevel": "bevel", "tone_var": "tone_var"}, "interiores"))
    n.append(rec("intx.bricks", "Ladrillo de interior (genérico)", ["ladrillo", "interior"], "bricks", bricks, bg, "interiores"))
    n.append(rec("intx.flat", "Suelo liso (genérico)", ["liso", "interior"], "flat",
        [R("ramp", "Color", "concrete"), F("speckle", "Granulado", 0, 1, 0.3), F("tone", "Tono", 0, 1, 0.5)], {"ramp": "$ramp", "speckle": "speckle", "tone": "tone"}, "interiores"))
    out["interiores/interior_gen.json"] = n

    # ---- rieles
    out["rieles/rieles_gen.json"] = [rec("railx.track", "Vía (genérico)", ["vía", "raíl"], "rails",
        [I("mask", "Máscara (N=1 E=2 S=4 O=8)", 0, 15, 10), I("sleepers", "Traviesas", 3, 6, 4), I("bed", "Balasto (0/1)", 0, 1, 0), R("ramp", "Raíl", "rail"),
         R("sleeper_ramp", "Traviesa", "wood"), R("bed_ramp", "Balasto", "gravel"), F("gauge", "Ancho de vía", 0.2, 0.9, 0.5)],
        {"mask": "mask", "sleepers": "sleepers", "bed": "bed", "ramp": "$ramp", "sleeper_ramp": "$sleeper_ramp", "bed_ramp": "$bed_ramp", "gauge": "gauge"}, "rieles")]

    # ---- rocas (bloques)
    r = []
    r.append(rec("blkx.cave", "Bloque de roca (genérico)", ["bloque", "rompible"], "cave_rock",
        [R("ramp", "Roca", "cave_rock"), I("cells", "Piedras", 1, 8, 3), F("jitter", "Irregularidad", 0, 1, 0.6), F("mortar", "Junta", 0, 0.2, 0.05), R("gap_ramp", "Junta", "cave_rock"), F("bevel", "Bisel", 0, 0.4, 0.1), F("tone_var", "Tono", 0, 0.6, 0.25)],
        {"ramp": "$ramp", "cells": "cells", "jitter": "jitter", "mortar": "mortar", "gap_ramp": "$gap_ramp", "bevel": "bevel", "tone_var": "tone_var"}, "rocas"))
    r.append(rec("blkx.slabs", "Bloque tallado (genérico)", ["bloque", "rompible"], "slabs", stone, sg, "rocas"))
    r.append(rec("blkx.gravel", "Bloque de grava/escoria (genérico)", ["bloque", "rompible"], "gravel",
        [R("ramp", "Grava", "gravel"), I("cells", "Piedras", 4, 20, 10), F("mortar", "Junta", 0, 0.2, 0.05), R("gap_ramp", "Fondo", "mortar"), F("tone_var", "Tono", 0, 0.6, 0.3)],
        {"ramp": "$ramp", "cells": "cells", "mortar": "mortar", "gap_ramp": "$gap_ramp", "tone_var": "tone_var"}, "rocas"))
    r.append(rec("blkx.dirt", "Bloque de tierra (genérico)", ["bloque", "tierra"], "dirt",
        [R("ramp", "Tierra", "earth"), F("pebbles", "Guijarros", 0, 20, 6), F("wet", "Humedad", 0, 1, 0), F("litter", "Hojarasca", 0, 30, 0), F("ruts", "Surcos", 0, 1, 0), F("mottle", "Moteado", 0, 1, 0.4)],
        {"ramp": "$ramp", "pebbles": "pebbles", "wet": "wet", "litter": "litter", "ruts": "ruts", "mottle": "mottle"}, "rocas"))
    r.append(rec("blkx.ice", "Bloque de hielo (genérico)", ["bloque", "hielo"], "ice",
        [R("ramp", "Hielo", "ice"), F("fissures", "Fisuras", 0, 1, 0.5), F("sheen", "Brillo", 0, 1, 0.5)], {"ramp": "$ramp", "fissures": "fissures", "sheen": "sheen"}, "rocas"))
    r.append(rec("blkx.tiles", "Bloque cristalino (genérico)", ["bloque", "cristal"], "tiles",
        [E("pattern", "Patrón", ["plain", "checker", "offset", "diamond"], "plain"), R("ramp", "Cristal", "glass"), R("ramp2", "Cristal 2", "ice"), I("n", "Facetas", 1, 8, 2),
         F("tone2", "Tono 2", 0, 1, 0.55), R("gap_ramp", "Junta", "slate"), F("grout", "Junta", 0, 0.2, 0.04), F("bevel", "Bisel", 0, 0.4, 0.3), F("speckle", "Granulado", 0, 1, 0.1), F("tone_var", "Tono", 0, 0.6, 0.12)],
        {"pattern": "$pattern", "ramp": "$ramp", "ramp2": "$ramp2", "n": "n", "tone2": "tone2", "gap_ramp": "$gap_ramp", "grout": "grout", "bevel": "bevel", "speckle": "speckle", "tone_var": "tone_var"}, "rocas"))
    r.append(rec("blkx.marble", "Bloque veteado/mena (genérico)", ["bloque", "mena"], "marble",
        [R("ramp", "Roca", "cave_rock"), I("veins", "Vetas", 0, 6, 3), F("vein_width", "Ancho de veta", 0, 1, 0.3), F("warp", "Ondulación", 0, 1, 0.4), I("n", "Losas", 1, 6, 1),
         R("gap_ramp", "Veta/junta", "gold"), F("grout", "Junta", 0, 0.2, 0.03), F("bevel", "Bisel", 0, 0.4, 0.1)],
        {"ramp": "$ramp", "veins": "veins", "vein_width": "vein_width", "warp": "warp", "n": "n", "gap_ramp": "$gap_ramp", "grout": "grout", "bevel": "bevel"}, "rocas"))
    r.append(rec("rockx.boulder", "Roca (genérico)", ["roca", "rompible"], "rock",
        [R("ramp", "Roca", "stone"), F("size", "Tamaño", 0.3, 0.98, 0.74), I("lumps", "Bloques", 1, 5, 1), F("rough", "Rugosidad", 0, 1, 0.5), R("shadow_ramp", "Sombra", "shadow")],
        {"ramp": "$ramp", "size": "size", "lumps": "lumps", "rough": "rough", "shadow_ramp": "$shadow_ramp"}, "rocas", kind="rock"))
    r.append(rec("rockx.rubble", "Escombros (genérico)", ["escombros", "ruinas"], "rubble",
        [R("ramp", "Piedra", "wall_stone"), I("count", "Cantidad", 2, 30, 7), F("size", "Tamaño", 0.3, 2, 1), R("shadow_ramp", "Sombra", "shadow")],
        {"ramp": "$ramp", "count": "count", "size": "size", "shadow_ramp": "$shadow_ramp"}, "rocas", kind="rock"))
    out["rocas/bloques_gen.json"] = r
    return out

# nota: el fichero real usa cat/tiles/<carpeta>/..., con 'category' = carpeta
def write():
    for path, recs in build().items():
        full = os.path.join(CAT, 'tiles', path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, 'w') as f:
            f.write('[\n' + ',\n'.join(' ' + json.dumps(r, ensure_ascii=False, separators=(',', ':')) for r in recs) + '\n]\n')
if __name__ == '__main__':
    write()
