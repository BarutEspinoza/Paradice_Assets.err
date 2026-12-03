#!/usr/bin/env python3
"""Genera catalog/tile_entries/{suelos,liquidos,decals,cultivo}/... del hito 5c (t_flo_, t_liq_, t_dec_, t_farm_).
Las parejas (t_pair_) están en gen_parejas.py. Uso: python3 gen_suelos.py  (desde cualquier carpeta)."""
import json, os, re, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "tile_entries")

# rampas propias (oscuro -> claro); las demás son las del motor
R = {
 "grass_spring": ["#2f7a3c", "#4a9a48", "#72bb54", "#9ad666", "#c4ee84"],
 "grass_autumn": ["#5a4a1e", "#7a6628", "#9a8232", "#b89a3e", "#d4b54e"],
 "grass_burnt": ["#14120f", "#24201a", "#3a3128", "#52463a", "#6e5e4c"],
 "grass_snowy": ["#3a7b40", "#7aad55", "#bdd0e2", "#dbe8f3", "#f3f9fd"],
 "grass_clover": ["#1f5a34", "#2f7a40", "#46a04c", "#6cc460", "#98e486"],
 "grass_tropic": ["#12522e", "#1e7a3a", "#2fa046", "#58cc5a", "#92ee7c"],
 "grass_mount": ["#34502e", "#4a6c3c", "#668a4c", "#88a862", "#a8c47c"],
 "grass_frost": ["#3a6a5a", "#5c8c7c", "#86b2a4", "#b4d6cc", "#e0f2ee"],
 "grass_corrupt": ["#2a1a40", "#3e2a5e", "#563e7e", "#7a5aa0", "#a07ec4"],
 "grass_magic": ["#134a4a", "#1e6e66", "#2f9484", "#5cc0a4", "#98ecc8"],
 "grass_blue": ["#1a3a5a", "#2a5a80", "#3e80a6", "#62a6c8", "#90cce4"],
 "grass_red": ["#4a1a20", "#6e2a2c", "#92403a", "#b8604a", "#d88a60"],
 "moss_deep": ["#142a18", "#22401e", "#365c28", "#527c36", "#78a04a"],
 "clay_red": ["#4a2018", "#6e3022", "#8e4630", "#ac6040", "#c88458"],
 "clay_yellow": ["#6a4a1a", "#8a6428", "#aa803a", "#c89a50", "#e0b66c"],
 "volcanic": ["#141014", "#241c20", "#382c30", "#4e3e42", "#6a5a5c"],
 "ash": ["#2a2a2c", "#3e3e42", "#58585e", "#78787e", "#9a9aa0"],
 "soil_black": ["#12100e", "#221c18", "#342a22", "#4a3c30", "#665444"],
 "loess": ["#7a6a4c", "#98866a", "#b4a285", "#ccbca0", "#e2d4ba"],
 "sand_wet": ["#6a5232", "#826a42", "#9c8454", "#b49c68", "#ccb482"],
 "sand_red": ["#7a3a1e", "#9a5028", "#b86a36", "#d48a4c", "#ecaa6c"],
 "sand_white": ["#b8b0a0", "#d2ccbc", "#e6e0d2", "#f4f0e6", "#fffcf4"],
 "sand_black": ["#16141a", "#26222a", "#3a343e", "#544c58", "#72697a"],
 "sand_pink": ["#a8806a", "#c4988080"[:7], "#dcb09a", "#ecc8b4", "#f8e0d0"],
 "sand_gold": ["#a07a2a", "#c09a3c", "#dcb850", "#f0d26e", "#fce896"],
 "snow_dirty": ["#58606c", "#78808c", "#9aa0aa", "#bcc0c8", "#dcdee4"],
 "snow_blue": ["#4a5e8c", "#6a82ae", "#8ea6c8", "#b4c8e0", "#dce8f6"],
 "snow_pink": ["#8a7a9a", "#a898b4", "#c8b8cc", "#e4d6e0", "#fcf2f6"],
 "ice_glacier": ["#2a5a8a", "#3e7cb0", "#5ea0d0", "#8cc4e8", "#c4e6f8"],
 "ice_green": ["#2a5a60", "#3e8084", "#5ea4a4", "#8cc8c4", "#c4ece6"],
 "ice_black": ["#1a2a3a", "#2a4258", "#3e5e7c", "#5e84a4", "#98bad4"],
 "gravel_ochre": ["#5a4a30", "#7a6644", "#9a8458", "#b8a270", "#d4c08c"],
 "gravel_white": ["#78746c", "#98948a", "#b4b0a4", "#d0ccc0", "#eae6da"],
 "gravel_red": ["#4a2e28", "#6a4036", "#8a5a48", "#aa7660", "#c8967c"],
 "gravel_black": ["#1c1a1e", "#2c2a30", "#403e46", "#5a5860", "#78767e"],
 "gravel_blue": ["#2c3440", "#3e4a5c", "#566478", "#74849a", "#98a8bc"],
 "mud_red": ["#3a1c16", "#552a20", "#703c2c", "#8a5238", "#a46c48"],
 "leaf_litter_dry": ["#5a3a1a", "#7a5226", "#9a6e34", "#b88a46", "#d4a85c"],
 "roots": ["#1e140e", "#33221a", "#4a3226", "#664634", "#82604a"],
 "bones": ["#7a6a58", "#a09080", "#c4b8a2", "#e2d8c4", "#f6f0e2"],
 "shell": ["#b8a898", "#d8c8b6", "#f0e2d0", "#fff4e6", "#ffffff"],
 "crystal_blue": ["#1c2c5a", "#2c4a8e", "#4a74c4", "#7aa8ec", "#bce0ff"],
 "crystal_pink": ["#4a1c5a", "#7a2c8e", "#a84cc4", "#d27aec", "#f2bcff"],
 "crystal_green": ["#0e3a2a", "#1c6a48", "#2ea06c", "#5cd496", "#a8f4c8"],
 "cave_purple": ["#1c1626", "#2c2240", "#40345c", "#5a4a7c", "#7a6aa0"],
 "cave_red": ["#2a1618", "#42242a", "#5c343a", "#7a4a50", "#9a666a"],
 "cave_green": ["#14221e", "#223a32", "#34544a", "#4c7066", "#6a9084"],
 "cave_ore": ["#22202a", "#33313d", "#464452", "#5b5868", "#e0b040"],
 "mine_floor": ["#1e1810", "#34281c", "#4c3c2a", "#685440", "#846c54"],
 "slab_soot": ["#0e0c0e", "#1a1618", "#2a2428", "#3e363a", "#58505a"],
 "slab_pink": ["#6a4a4a", "#8a6a68", "#a88884", "#c4a4a0", "#dcc0bc"],
 "slab_green": ["#2a4a40", "#3e665a", "#58846f", "#7aa68c", "#a0c8ac"],
 "slab_lime": ["#8a8272", "#a89e8a", "#c4baa4", "#dcd2bc", "#f0e8d4"],
 "brick_soot": ["#1a1212", "#2a1c1c", "#3c2a28", "#523c38", "#6c504a"],
 "brick_yellow": ["#7a6a3a", "#9a8648", "#b8a25c", "#d2be78", "#e8d896"],
 "brick_blue": ["#2a3248", "#3c486a", "#52628a", "#6e80ac", "#90a2ca"],
 "wood_oak": ["#4a2e18", "#6e4626", "#946436", "#b88448", "#d8a460"],
 "wood_pale": ["#8a7458", "#a88e6c", "#c4aa84", "#dcc49c", "#f0dcb8"],
 "wood_red": ["#3a1810", "#5c2c1c", "#80432a", "#a45e3c", "#c47e54"],
 "wood_grey": ["#3a3632", "#56524c", "#76726a", "#9a968c", "#bab6aa"],
 "wood_black": ["#100c0a", "#1e1612", "#30241c", "#463628", "#604a38"],
 "wood_charred": ["#0c0a0a", "#181212", "#281c1a", "#3c2c28", "#54403a"],
 "wood_wet": ["#2a2014", "#40301e", "#584430", "#725a40", "#8c7252"],
 "marble_pink": ["#7a5a68", "#9a7a88", "#b898a6", "#d4b8c4", "#ecd8e0"],
 "marble_green": ["#2a4a40", "#3e6a5c", "#58887a", "#80aa9a", "#b0ccc0"],
 "marble_black": ["#0e0c12", "#1c1a24", "#2c2a38", "#403e50", "#585668"],
 "marble_gold": ["#7a6a48", "#a08e62", "#c4b27c", "#e0cf9c", "#f4e8bc"],
 "marble_blue": ["#2e3e66", "#44588a", "#6278ae", "#8ea0cc", "#bccae4"],
 "terracotta": ["#7a3a22", "#a0522e", "#c46a3c", "#dc8854", "#f0a874"],
 "terracotta_dark": ["#4a2218", "#6a3424", "#8a4a32", "#a8664a", "#c68464"],
 "azulejo_white": ["#a8b0c0", "#c8d0dc", "#e0e6ee", "#f4f8fc", "#ffffff"],
 "azulejo_blue": ["#142a66", "#1e4090", "#2e5cc0", "#5088e0", "#8cb8f4"],
 "azulejo_green": ["#14503a", "#1e7a56", "#2ea074", "#5cc8a0", "#98e8c8"],
 "azulejo_yellow": ["#a07a14", "#c89c20", "#e8be34", "#f8d85c", "#fff0a0"],
 "azulejo_black": ["#101018", "#1c1c28", "#2c2c3c", "#40405a", "#585878"],
 "rust_iron": ["#2e1c14", "#4a2c1c", "#6e4024", "#9a5a30", "#c4803e"],
 "steel": ["#2a2e38", "#444a58", "#646c80", "#8a94a8", "#b8c2d4"],
 "rusty_grate": ["#241812", "#3c261a", "#583828", "#7a5034", "#9a6c46"],
 "temple_stone": ["#4a4238", "#62584a", "#7c705e", "#988a74", "#b6a88e"],
 "temple_dark": ["#1e1c24", "#2e2c38", "#424050", "#585668", "#747288"],
 "temple_jade": ["#1c3a34", "#2c5a50", "#3e7c6c", "#5e9c8a", "#88c0ae"],
 "cement_dirty": ["#44444a", "#585860", "#6c6c74", "#82828a", "#9a9aa2"],
 "factory_green": ["#24382c", "#385040", "#4e6c58", "#6c8c74", "#8cac94"],
 "hazard_yellow": ["#8a6a10", "#b08a18", "#d4a824", "#f0c83a", "#fce46c"],
 "water_tropic": ["#0e5a80", "#1a80a8", "#2eaacc", "#5cd0e0", "#a8f0f4"],
 "water_shallow": ["#2a8aac", "#4ab0c8", "#72d0dc", "#a4e8ec", "#d8fcfc"],
 "water_muddy": ["#3a2a1a", "#54402a", "#70583a", "#8e744c", "#b0966a"],
 "water_toxic": ["#1c3a14", "#2c5a1a", "#4a8a20", "#7cc030", "#c0f060"],
 "water_magic": ["#2a1a5a", "#40308a", "#5c52c0", "#8a84e4", "#c4c0fa"],
 "water_teal": ["#10403e", "#1a6460", "#2a8c84", "#4cb4a8", "#88dcd0"],
 "water_dusk": ["#1c1a40", "#2e2c68", "#44448e", "#6a6ab8", "#a0a0e0"],
 "water_blood": ["#3a0a14", "#5a1420", "#7a2030", "#a03a46", "#d07078"],
 "water_slime": ["#2a4a10", "#406e18", "#5c9422", "#84bc34", "#b8e86c"],
 "water_ink": ["#06060a", "#10101a", "#1e1a2e", "#3a3050", "#5a4c78"],
 "water_oil": ["#0a0a0c", "#16161a", "#24242c", "#3c3c48", "#585868"],
 "water_ice": ["#1d3f6e", "#3a7ac0", "#8fbad6", "#b5d8ea", "#dcf0fa"],
 "water_gold": ["#7a5a10", "#a0801c", "#c8a42e", "#e8c84c", "#fce88a"],
 "water_sap": ["#7a4a10", "#a06a1c", "#c8902e", "#e8b44c", "#fcd88a"],
 "water_glacial": ["#2a6a8a", "#3e90b0", "#62b4cc", "#94d4e0", "#c8f0f6"],
 "sand_quick": ["#7a5a2a", "#9a7a3a", "#b8964c", "#d0b062", "#e6ca80"],
 "lava_blue": ["#0e1a4a", "#1a2c8a", "#2e4ad4", "#5a8cf2", "#c0e0ff"],
 "lava_green": ["#0e2a0e", "#1a5a14", "#32a022", "#7ae044", "#e0ff90"],
 "lava_purple": ["#2a0a3a", "#521a7a", "#8a2cb4", "#c050e0", "#f2a8ff"],
 "crust_dark": ["#0a0808", "#161012", "#241a1c", "#382a2c", "#503c3e"],
 "crust_grey": ["#222226", "#38383e", "#52525a", "#72727a", "#92929a"],
 "crust_red": ["#2a1010", "#441a18", "#62281e", "#82382a", "#a24c36"],
 "crust_obsidian": ["#08060e", "#120e1c", "#1e182e", "#30284a", "#463c68"],
 "petal_pink": ["#a8486a", "#d06a8a", "#ec8aa6", "#f8b4c6", "#fde0e8"],
 "petal_white": ["#b8b4c0", "#d4d0dc", "#eae6f0", "#f8f6fc", "#ffffff"],
 "petal_yellow": ["#a07a14", "#d0a424", "#f0c83a", "#fce260", "#fff4a8"],
 "petal_purple": ["#4a2a7a", "#6e44a4", "#9066c8", "#b48ee4", "#dcc4f8"],
 "petal_blue": ["#2a3a8a", "#4458b8", "#6480dc", "#8cacf2", "#c0d6fc"],
 "petal_red": ["#6a1424", "#9a2234", "#c43a48", "#e46068", "#f8a0a0"],
 "petal_orange": ["#8a3a10", "#b85a1a", "#e0802a", "#f4a448", "#fcc880"],
 "twig": ["#1a120c", "#2e2016", "#463226", "#644a38", "#82664e"],
 "pebble_grey": ["#34343a", "#4e4e56", "#6c6c76", "#8c8c96", "#aeaeb8"],
 "pebble_warm": ["#4a3a2e", "#665444", "#847058", "#a28c70", "#c0aa8a"],
 "pebble_white": ["#8a8680", "#a8a49c", "#c4c0b8", "#dedad2", "#f4f0e8"],
 "soot": ["#0a0808", "#141010", "#201a18", "#30282a", "#443a3c"],
 "oil": ["#06060a", "#0e0e16", "#1a1a26", "#2c2c3e", "#46465e"],
 "blood": ["#2a0a10", "#4a1018", "#6a1820", "#8a2630", "#a8404a"],
 "moss_patch": ["#1c3016", "#2e4c20", "#466a2e", "#648a40", "#88aa5a"],
 "snow_drift": ["#8aa2c0", "#aabfd6", "#c8d8e8", "#e2ecf6", "#fafcff"],
 "mud_print": ["#1a120c", "#2a1c12", "#3e2c1c", "#58402c", "#745a40"],
 "sand_print": ["#6a5230", "#80663c", "#9a7e4c", "#b49a62", "#ccb27c"],
 "snow_print": ["#6a84a6", "#8aa4c2", "#aac0d8", "#c8d8ea", "#e6eef8"],
 "crop_cabbage": ["#2a5a3a", "#3e7a4e", "#5ea068", "#88c488", "#bce4b0"],
 "crop_purple": ["#3a1a50", "#5a2c7a", "#7e44a4", "#a068c8", "#c898e4"],
 "crop_orange": ["#8a3a10", "#b85a1c", "#e07c2c", "#f8a444", "#fcc880"],
 "crop_lettuce": ["#2e6a2a", "#4a8e3a", "#72b452", "#a0d672", "#d0f2a0"],
 "crop_red": ["#4a1a20", "#7a2a30", "#a8404a", "#d06468", "#f09c98"],
 "crop_bright": ["#2a7a26", "#3e9a34", "#5cbc48", "#88de66", "#c0f898"],
 "crop_maize": ["#3a6a1e", "#58922c", "#7cb83c", "#a8d856", "#d8f080"],
 "crop_rice": ["#4a8a2a", "#68ae38", "#8cce4e", "#b4e870", "#dcfa9c"],
 "crop_tea": ["#143a24", "#1e5a34", "#2e8048", "#4aa462", "#78c88a"],
 "crop_lavender": ["#3a2a6a", "#5a44a0", "#7e68c8", "#a692e4", "#ccbef4"],
 "crop_pumpkin": ["#7a3a10", "#aa5a18", "#d8802a", "#f4a844", "#fcd080"],
}
R["sand_pink"][1] = "#c49880"

ENTRIES = {}   # carpeta relativa -> lista
IDS = set()

def E(folder, id_, label, recipe, tags, params=None, gen=None, var=None, anim=None, seed=None, kind=None):
    assert id_ not in IDS, id_
    assert re.fullmatch(r"[a-z0-9_.]+", id_), id_
    IDS.add(id_)
    e = {"id": id_, "label_es": label, "recipe": recipe, "tags": tags}
    if kind: e["kind"] = kind
    if params: e["params"] = params
    if var: e["variation"] = var
    if gen:
        g = {}
        for k, v in gen.items():
            if isinstance(v, str) and v.startswith("@"): v = R.get(v[1:], v[1:])
            elif isinstance(v, str) and v in R: v = R[v]
            g[k] = v
        e["gen"] = g
    if anim: e["animation"] = anim
    if seed is not None: e["seed"] = seed
    ENTRIES.setdefault(folder, []).append(e)

# ============================================================ SUELOS EXTERIORES
F = "suelos/exterior"
def grass(slug, label, tags, ramp=None, params=None, var=None, gen=None, folder=F + "/pastos"):
    g = dict(gen or {})
    if ramp: g["ramp"] = ramp if ramp in ("grass", "grass_dark", "grass_dry", "grass_swamp") else "@" + ramp
    P = {"tufts": 14}
    P.update(params or {})
    E(folder, "t_flo_" + slug, label, "floor.grass_x", ["hierba", "exterior"] + tags, P, g or None, var)

# --- pastos
grass("pasto_corto", "Pasto corto", ["cuidado", "jardín"], params={"tufts": 6, "mottle": 0.18}, var={"mottle": [0.14, 0.24]})
grass("pasto_medio", "Pasto medio", ["campo"], params={"tufts": 14}, var={"tufts": [11, 17]})
grass("pasto_alto", "Pasto alto", ["campo", "salvaje"], params={"tufts": 30, "mottle": 0.34}, var={"tufts": [26, 34]})
grass("pasto_muy_alto", "Maleza alta", ["salvaje"], "grass_dark", {"tufts": 40, "mottle": 0.4})
grass("pasto_oscuro", "Pasto oscuro", ["bosque", "sombra"], "grass_dark", {"tufts": 18}, var={"mottle": [0.25, 0.4]})
grass("pasto_seco", "Pasto seco", ["seca", "sabana"], "grass_dry", {"tufts": 12, "mottle": 0.34})
grass("pasto_paja", "Pastizal pajizo", ["seca", "estepa"], "grass_dry", {"tufts": 28, "mottle": 0.22})
grass("pasto_sabana", "Sabana", ["seca", "sabana"], "grass_autumn", {"tufts": 20, "mottle": 0.3}, var={"tufts": [16, 24]})
grass("pasto_primavera", "Pasto de primavera", ["primavera"], "grass_spring", {"tufts": 12, "mottle": 0.26})
grass("pasto_primavera_flores", "Pradera de primavera", ["primavera", "flores"], "grass_spring", {"tufts": 10, "flowers": 5}, gen={"flower_ramp": "cloth_ochre"})
grass("pasto_otono", "Pasto de otoño", ["otoño"], "grass_autumn", {"tufts": 16, "mottle": 0.36})
grass("pasto_otono_hojas", "Pasto de otoño con hojas", ["otoño", "hojas"], "grass_autumn", {"tufts": 10, "flowers": 6}, gen={"flower_ramp": "leaf_autumn"})
for slug, lab, rp, n in [("amarillas", "amarillas", "cloth_ochre", 5), ("rojas", "rojas", "cloth_red", 4), ("moradas", "moradas", "cloth_purple", 5),
                         ("azules", "azules", "cloth_blue", 4), ("blancas", "blancas", "cloth_linen", 6), ("turquesa", "turquesa", "cloth_teal", 3)]:
    grass("pasto_flores_" + slug, "Pasto con flores " + lab, ["flores"], params={"flowers": n, "tufts": 12}, gen={"flower_ramp": rp}, var={"flowers": [max(2, n - 2), n + 3]})
grass("pasto_trebol", "Pasto con tréboles", ["tréboles", "suerte"], "grass", {"tufts": 12, "flowers": 9}, gen={"flower_ramp": "@grass_clover"})
grass("pasto_trebol_denso", "Tréboles densos", ["tréboles"], "grass_clover", {"tufts": 8, "flowers": 12}, gen={"flower_ramp": "@grass_spring"})
grass("pasto_quemado", "Pasto quemado", ["quemado", "ceniza"], "grass_burnt", {"tufts": 10, "mottle": 0.4}, folder=F + "/pastos")
grass("pasto_chamuscado", "Pasto chamuscado", ["quemado"], None, {"tufts": 6, "mottle": 0.5}, gen={"ramp": "grass_dry", "flower_ramp": "@grass_burnt"})
grass("pasto_nevado", "Pasto nevado", ["nieve", "invierno"], "grass_snowy", {"tufts": 12, "mottle": 0.3})
grass("pasto_escarchado", "Pasto escarchado", ["escarcha", "invierno"], "grass_frost", {"tufts": 14})
grass("pasto_tropical", "Pasto tropical", ["selva", "tropical"], "grass_tropic", {"tufts": 24, "mottle": 0.3})
grass("pasto_montana", "Pasto de montaña", ["montaña"], "grass_mount", {"tufts": 10, "mottle": 0.34})
grass("pasto_musgoso", "Pasto musgoso", ["musgo", "húmedo"], "moss_deep", {"tufts": 20, "mottle": 0.3})
grass("pasto_pantano", "Pasto de pantano", ["pantano"], "grass_swamp", {"tufts": 22, "mottle": 0.4})
grass("pasto_corrupto", "Pasto corrupto", ["corrupto", "mágico"], "grass_corrupt", {"tufts": 18, "mottle": 0.35})
grass("pasto_corrupto_flores", "Pasto corrupto con flores", ["corrupto", "flores"], "grass_corrupt", {"tufts": 10, "flowers": 5}, gen={"flower_ramp": "cloth_teal"})
grass("pasto_magico", "Pasto mágico", ["mágico", "brillante"], "grass_magic", {"tufts": 16, "mottle": 0.3})
grass("pasto_azul", "Pasto azul", ["fantasía"], "grass_blue", {"tufts": 16})
grass("pasto_rojo", "Pasto rojizo", ["fantasía", "alienígena"], "grass_red", {"tufts": 18})

# --- tierras
D = "floor.dirt_x"
def dirt(slug, label, tags, ramp=None, params=None, var=None, gen=None, folder=F + "/tierras"):
    g = dict(gen or {})
    if ramp: g["ramp"] = ramp if ramp in ("earth", "mud", "bog", "sandstone") else "@" + ramp
    E(folder, "t_flo_" + slug, label, D, ["tierra", "exterior"] + tags, params, g or None, var)
dirt("tierra_seca", "Tierra seca", ["seca"], "sandstone", {"pebbles": 6, "mottle": 0.4}, {"pebbles": [3, 9]})
dirt("tierra_comun", "Tierra", ["campo"], None, {"pebbles": 5}, {"mottle": [0.25, 0.4]})
dirt("tierra_humeda", "Tierra húmeda", ["húmeda"], "earth", {"wet": 0.3, "pebbles": 3}, {"wet": [0.2, 0.4]})
dirt("tierra_empapada", "Tierra empapada", ["húmeda", "lluvia"], "mud", {"wet": 0.5, "pebbles": 2})
dirt("barro", "Barro", ["barro"], "mud", {"wet": 0.65, "pebbles": 2}, {"wet": [0.55, 0.75]})
dirt("barro_profundo", "Barro profundo", ["barro", "pantano"], "mud", {"wet": 0.9, "pebbles": 0, "mottle": 0.4})
dirt("barro_rojo", "Barro rojo", ["barro"], "mud_red", {"wet": 0.6, "pebbles": 1})
dirt("barro_pisado", "Barro pisado", ["barro", "camino"], "mud", {"wet": 0.4, "ruts": 0.5, "pebbles": 2})
dirt("arcilla_roja", "Arcilla roja", ["arcilla"], "clay_red", {"pebbles": 3, "mottle": 0.34})
dirt("arcilla_amarilla", "Arcilla amarilla", ["arcilla"], "clay_yellow", {"pebbles": 3, "mottle": 0.3})
dirt("arcilla_agrietada", "Arcilla seca", ["arcilla", "seca"], "clay_red", {"pebbles": 8, "mottle": 0.5, "ruts": 0.0}, {"pebbles": [6, 12]})
dirt("tierra_volcanica", "Tierra volcánica", ["volcán", "oscura"], "volcanic", {"pebbles": 6, "mottle": 0.4}, {"pebbles": [4, 9]}, gen={"pebble_ramp": "@gravel_black"})
dirt("ceniza", "Ceniza", ["ceniza", "volcán"], "ash", {"pebbles": 3, "mottle": 0.45})
dirt("ceniza_brasas", "Ceniza con brasas", ["ceniza", "fuego"], "ash", {"pebbles": 5, "mottle": 0.4}, gen={"pebble_ramp": "lava"})
dirt("tierra_negra", "Tierra negra fértil", ["fértil"], "soil_black", {"pebbles": 2, "mottle": 0.3})
dirt("loess", "Tierra polvorienta", ["seca", "polvo"], "loess", {"pebbles": 4, "mottle": 0.3})
dirt("tierra_pedregosa", "Tierra pedregosa", ["piedras"], "earth", {"pebbles": 14, "mottle": 0.3}, {"pebbles": [11, 17]})
dirt("tierra_guijarros_claros", "Tierra con guijarros claros", ["piedras"], "sandstone", {"pebbles": 12}, gen={"pebble_ramp": "@pebble_white"})
dirt("tierra_rodadas_suaves", "Rodadas suaves", ["camino", "carreta"], "earth", {"ruts": 0.4, "pebbles": 3}, {"ruts": [0.3, 0.55]})
dirt("tierra_rodadas_hondas", "Rodadas hondas", ["camino", "carreta"], "earth", {"ruts": 1.0, "pebbles": 4, "wet": 0.15})
dirt("tierra_camino_seco", "Camino de tierra seco", ["camino", "seca"], "sandstone", {"ruts": 0.55, "pebbles": 5})
dirt("tierra_pisada", "Tierra pisada", ["pisada", "aldea"], "earth", {"pebbles": 3, "mottle": 0.18})
dirt("tierra_paja", "Tierra con paja", ["granja", "paja"], "earth", {"litter": 14, "pebbles": 2}, gen={"litter_ramp": "hay"})
dirt("tierra_hojas_verdes", "Tierra con hojas verdes", ["bosque", "hojas"], "earth", {"litter": 12, "pebbles": 2}, gen={"litter_ramp": "leaf_green"})
dirt("tierra_hojas_oscuras", "Tierra con hojas oscuras", ["bosque", "hojas", "sombra"], "bog", {"litter": 14, "pebbles": 1}, gen={"litter_ramp": "leaf_dark"})
# --- hojarasca, raíces, selva, pantano
H = F + "/bosque"
dirt("hojarasca_otono", "Hojarasca de otoño", ["otoño", "hojas"], "earth", {"litter": 18, "pebbles": 1}, {"litter": [14, 22]}, folder=H)
dirt("hojarasca_seca", "Hojarasca seca", ["hojas", "seca"], "sandstone", {"litter": 16, "pebbles": 1}, gen={"litter_ramp": "@leaf_litter_dry"}, folder=H)
dirt("hojarasca_densa", "Hojarasca densa", ["hojas"], "earth", {"litter": 24, "pebbles": 0}, gen={"litter_ramp": "leaf_autumn"}, folder=H)
dirt("hojarasca_verde", "Hojas verdes caídas", ["hojas", "verano"], "earth", {"litter": 18}, gen={"litter_ramp": "leaf_green"}, folder=H)
dirt("suelo_raices", "Suelo de raíces", ["raíces", "bosque"], "bark", {"litter": 10, "pebbles": 0}, gen={"litter_ramp": "@roots", "ramp": "@soil_black"}, folder=H)
dirt("suelo_raices_claras", "Raíces sobre tierra", ["raíces", "bosque"], "earth", {"litter": 16, "pebbles": 1}, gen={"litter_ramp": "bark"}, folder=H)
dirt("suelo_bosque_umbrio", "Suelo de bosque umbrío", ["bosque", "sombra"], "bog", {"litter": 8, "pebbles": 2, "mottle": 0.4}, gen={"litter_ramp": "@roots"}, folder=H)
dirt("suelo_selva", "Suelo de selva", ["selva", "húmedo"], "bog", {"litter": 18, "wet": 0.2, "pebbles": 1}, gen={"litter_ramp": "leaf_dark"}, folder=H)
dirt("suelo_selva_rojo", "Suelo de selva rojizo", ["selva"], "mud_red", {"litter": 14, "wet": 0.15}, gen={"litter_ramp": "leaf_green"}, folder=H)
dirt("suelo_selva_encharcado", "Selva encharcada", ["selva", "húmedo"], "bog", {"litter": 10, "wet": 0.55}, gen={"litter_ramp": "leaf_dark"}, folder=H)
dirt("suelo_pantano", "Suelo de pantano", ["pantano"], "bog", {"wet": 0.5, "pebbles": 1}, {"wet": [0.4, 0.6]}, folder=H)
dirt("suelo_pantano_hojas", "Pantano con hojas", ["pantano", "hojas"], "bog", {"wet": 0.4, "litter": 10}, gen={"litter_ramp": "leaf_dark"}, folder=H)
dirt("suelo_cienaga", "Ciénaga", ["pantano", "cieno"], "bog", {"wet": 0.85, "pebbles": 0, "mottle": 0.45}, folder=H)
dirt("suelo_turba", "Turba", ["pantano", "turba"], "soil_black", {"wet": 0.35, "litter": 6}, gen={"litter_ramp": "@roots"}, folder=H)
dirt("suelo_hongos", "Suelo de hongos", ["cueva", "hongos"], "soil_black", {"litter": 12, "pebbles": 0}, gen={"litter_ramp": "cloth_purple"}, folder=H)
# musgo y alfombra vegetal
E(H, "t_flo_musgo_denso", "Musgo denso", "floor.grass_x", ["musgo", "húmedo"], {"tufts": 30, "mottle": 0.3}, {"ramp": "@moss_patch"})
E(H, "t_flo_musgo_claro", "Musgo claro", "floor.grass_x", ["musgo"], {"tufts": 20, "mottle": 0.25}, {"ramp": "moss"})
E(H, "t_flo_musgo_roca", "Musgo sobre roca", "floor.grass_x", ["musgo", "roca"], {"tufts": 6, "mottle": 0.5}, {"ramp": "@moss_deep"})
E(H, "t_flo_helechos", "Suelo de helechos", "floor.grass_x", ["bosque", "helechos"], {"tufts": 36, "mottle": 0.3}, {"ramp": "@grass_tropic"})
E(H, "t_flo_trebol_sombra", "Sotobosque", "floor.grass_x", ["bosque", "sombra"], {"tufts": 26, "flowers": 3}, {"ramp": "grass_dark", "flower_ramp": "@moss_patch"})

# --- arenas
S = "floor.sand_x"
def sand(slug, label, tags, ramp, params=None, var=None, gen=None, folder=F + "/arenas"):
    g = dict(gen or {})
    g["ramp"] = ramp if ramp in ("sand", "sandstone") else "@" + ramp
    E(folder, "t_flo_" + slug, label, S, ["arena", "exterior"] + tags, params, g, var)
sand("arena_playa", "Arena de playa", ["playa"], "sand", {"ripples": 2, "contrast": 0.16, "speckle": 0.1}, {"ripples": [1, 3]})
sand("arena_playa_fina", "Arena fina", ["playa"], "sand_gold", {"ripples": 1, "contrast": 0.12, "speckle": 0.06})
sand("arena_desierto", "Arena de desierto", ["desierto"], "sand", {"ripples": 4, "contrast": 0.26, "slope": 1})
sand("arena_dunas_ondas", "Dunas onduladas", ["desierto", "dunas"], "sand", {"ripples": 5, "slope": 2, "contrast": 0.4}, {"ripples": [4, 6]})
sand("arena_dunas_suaves", "Dunas suaves", ["desierto", "dunas"], "sandstone", {"ripples": 3, "slope": 0, "contrast": 0.34})
sand("arena_dunas_diagonal", "Dunas diagonales", ["desierto", "dunas"], "sand", {"ripples": 3, "slope": 3, "contrast": 0.36})
sand("arena_rojiza", "Arena roja", ["desierto", "cañón"], "sand_red", {"ripples": 4, "contrast": 0.28})
sand("arena_blanca", "Arena blanca", ["playa", "tropical"], "sand_white", {"ripples": 2, "contrast": 0.18})
sand("arena_negra", "Arena negra volcánica", ["volcán", "playa"], "sand_black", {"ripples": 3, "contrast": 0.25, "speckle": 0.2})
sand("arena_rosada", "Arena rosada", ["playa", "coral"], "sand_pink", {"ripples": 2, "contrast": 0.18})
sand("arena_humeda", "Arena húmeda", ["playa", "orilla"], "sand_wet", {"ripples": 2, "contrast": 0.2, "speckle": 0.16})
sand("arena_orilla_rizos", "Arena con rizos de marea", ["playa", "orilla"], "sand_wet", {"ripples": 6, "slope": 0, "contrast": 0.3})
sand("arena_dorada", "Arena dorada", ["desierto"], "sand_gold", {"ripples": 3, "contrast": 0.3})
sand("arena_arenisca", "Arenisca suelta", ["desierto", "roca"], "sandstone", {"ripples": 2, "contrast": 0.18, "speckle": 0.25})
sand("arena_oasis", "Arena de oasis", ["desierto", "oasis"], "sand_wet", {"ripples": 3, "contrast": 0.22, "speckle": 0.1})
E(F + "/arenas", "t_flo_arena_conchas", "Arena con conchas", D, ["arena", "playa", "conchas"], {"pebbles": 7, "mottle": 0.2}, {"ramp": "sand", "pebble_ramp": "@shell"}, {"pebbles": [5, 9]})
E(F + "/arenas", "t_flo_arena_conchas_oscuras", "Arena con almejas", D, ["arena", "playa", "conchas"], {"pebbles": 5, "mottle": 0.25}, {"ramp": "@sand_wet", "pebble_ramp": "@bones"})
E(F + "/arenas", "t_flo_arena_guijarros", "Arena con guijarros", D, ["arena", "playa", "piedras"], {"pebbles": 9, "mottle": 0.2}, {"ramp": "sand", "pebble_ramp": "gravel"})
E(F + "/arenas", "t_flo_arena_algas", "Arena con algas secas", D, ["arena", "playa", "algas"], {"litter": 8, "pebbles": 1, "mottle": 0.2}, {"ramp": "sand", "litter_ramp": "@moss_deep"})
E(F + "/arenas", "t_flo_arena_huesos", "Arena con huesos", D, ["arena", "desierto", "huesos"], {"pebbles": 5, "mottle": 0.25}, {"ramp": "sandstone", "pebble_ramp": "@bones"})
E(F + "/arenas", "t_flo_arena_pisada", "Arena pisada", D, ["arena", "camino"], {"ruts": 0.45, "pebbles": 1, "mottle": 0.2}, {"ramp": "sand"})

# --- nieve y hielo
N = F + "/nieve"
def snow(slug, label, tags, params=None, gen=None, var=None, recipe="floor.snow_x"):
    E(N, "t_flo_" + slug, label, recipe, ["nieve", "invierno"] + tags, params, gen, var)
snow("nieve_fresca", "Nieve fresca", ["virgen"], {"drifts": 0.3, "sparkle": 0.6}, var={"drifts": [0.2, 0.45]})
snow("nieve_ventisca", "Nieve ventisca", ["viento"], {"drifts": 1.0, "sparkle": 0.3})
snow("nieve_profunda", "Nieve profunda", ["profunda"], {"drifts": 0.8, "sparkle": 0.9}, {"ramp": "@snow_drift"})
snow("nieve_azul", "Nieve azulada", ["noche"], {"drifts": 0.6, "sparkle": 0.5}, {"ramp": "@snow_blue"})
snow("nieve_sucia", "Nieve sucia", ["ciudad", "derretida"], {"drifts": 0.7, "sparkle": 0.1}, {"ramp": "@snow_dirty"})
snow("nieve_rosa", "Nieve de atardecer", ["atardecer"], {"drifts": 0.5, "sparkle": 0.6}, {"ramp": "@snow_pink"})
for slug, lab, rp in []: pass
E(N, "t_flo_nieve_pisada", "Nieve pisada", D, ["nieve", "pisada", "camino"], {"ruts": 0.55, "pebbles": 0, "mottle": 0.15}, {"ramp": "@snow_drift"})
E(N, "t_flo_nieve_rodadas", "Nieve con rodadas", D, ["nieve", "camino", "carreta"], {"ruts": 0.9, "pebbles": 0, "mottle": 0.2}, {"ramp": "@snow_blue"})
E(N, "t_flo_nieve_barro", "Nieve con barro", D, ["nieve", "barro", "deshielo"], {"wet": 0.45, "pebbles": 0, "mottle": 0.45}, {"ramp": "@snow_dirty"})
E(N, "t_flo_nieve_hojarasca", "Nieve con hojas", D, ["nieve", "hojas"], {"litter": 9, "pebbles": 0}, {"ramp": "@snow_drift", "litter_ramp": "leaf_autumn"})
E(N, "t_flo_nieve_piedras", "Nieve con piedras", D, ["nieve", "piedras"], {"pebbles": 8, "mottle": 0.3}, {"ramp": "snow", "pebble_ramp": "gravel"})
E(N, "t_flo_escarcha", "Escarcha", "floor.snow_x", ["escarcha", "hielo"], {"drifts": 0.2, "sparkle": 1.0}, {"ramp": "@grass_frost"})
E(N, "t_flo_escarcha_suelo", "Suelo helado", D, ["escarcha", "tierra", "hielo"], {"pebbles": 3, "mottle": 0.35}, {"ramp": "@snow_dirty", "pebble_ramp": "@ice_glacier"})
def ice(slug, label, tags, params=None, gen=None, var=None):
    E(N, "t_flo_" + slug, label, "liquid.ice_x", ["hielo", "invierno"] + tags, params, gen, var)
ice("hielo_liso", "Hielo liso", ["resbaladizo"], {"fissures": 0.15, "sheen": 0.8})
ice("hielo_agrietado", "Hielo agrietado", ["grietas"], {"fissures": 1.0, "sheen": 0.4}, var={"fissures": [0.8, 1.0]})
ice("hielo_glaciar", "Hielo de glaciar", ["glaciar"], {"fissures": 0.7, "sheen": 0.6}, {"ramp": "@ice_glacier"})
ice("hielo_verde", "Hielo verdoso", ["glaciar"], {"fissures": 0.5, "sheen": 0.5}, {"ramp": "@ice_green"})
ice("hielo_negro", "Hielo negro", ["lago"], {"fissures": 0.4, "sheen": 0.7}, {"ramp": "@ice_black"})
ice("hielo_nevado", "Hielo con nieve", ["lago"], {"fissures": 0.3, "sheen": 0.2}, {"ramp": "@snow_blue"})
ice("hielo_cueva", "Hielo de cueva", ["cueva"], {"fissures": 0.85, "sheen": 0.9}, {"ramp": "@crystal_blue"})

# --- gravas y piedras
G = F + "/piedra"
def gravel(slug, label, tags, cells, ramp, tv=None, var=None, params=None):
    p = {"cells": cells}
    if tv is not None: p["tone_var"] = tv
    if params: p.update(params)
    g = {"ramp": ramp if ramp in ("gravel", "cobble", "sandstone") else "@" + ramp}
    E(G, "t_flo_" + slug, label, "floor.gravel_x", ["grava", "exterior"] + tags, p, g, var)
gravel("grava_fina", "Grava fina", ["camino"], 14, "gravel", 0.3, {"cells": [12, 16]})
gravel("grava_media", "Grava", ["camino"], 10, "gravel", 0.3)
gravel("grava_gruesa", "Grava gruesa", ["camino"], 6, "gravel", 0.35)
gravel("grava_ocre", "Grava ocre", ["camino", "desierto"], 9, "gravel_ochre", 0.3)
gravel("grava_blanca", "Grava blanca", ["jardín", "camino"], 11, "gravel_white", 0.25)
gravel("grava_roja", "Grava roja", ["camino", "cañón"], 8, "gravel_red", 0.3)
gravel("grava_negra", "Grava negra", ["volcán"], 9, "gravel_black", 0.3)
gravel("grava_azulada", "Grava azulada", ["río", "montaña"], 10, "gravel_blue", 0.35)
gravel("grava_cantos", "Cantos rodados", ["río"], 6, "cobble", 0.4)
gravel("grava_arenisca", "Gravilla de arenisca", ["desierto"], 12, "sandstone", 0.3)
E(G, "t_flo_piedras_sueltas", "Piedras sueltas", D, ["piedras", "suelo"], {"pebbles": 16, "mottle": 0.25}, {"ramp": "earth", "pebble_ramp": "gravel"}, {"pebbles": [13, 19]})
E(G, "t_flo_piedras_sueltas_claras", "Piedras claras sobre arena", D, ["piedras", "desierto"], {"pebbles": 12, "mottle": 0.2}, {"ramp": "sandstone", "pebble_ramp": "@pebble_white"})
E(G, "t_flo_piedras_musgo", "Piedras con musgo", D, ["piedras", "musgo"], {"pebbles": 12, "litter": 6, "mottle": 0.3}, {"ramp": "@moss_deep", "litter_ramp": "moss"})
E(G, "t_flo_lecho_seco", "Lecho de río seco", D, ["río", "seca"], {"pebbles": 14, "ruts": 0.0, "mottle": 0.4}, {"ramp": "sandstone", "pebble_ramp": "cobble"})
E(G, "t_flo_pedregal", "Pedregal", "floor.cave_x", ["piedras", "montaña"], {"cells": 5, "jitter": 1.0, "tone_var": 0.3}, {"ramp": "gravel", "gap_ramp": "gravel"})
E(G, "t_flo_roca_desnuda", "Roca desnuda", "floor.cave_x", ["roca", "montaña"], {"cells": 3, "jitter": 0.7, "tone": 0.5}, {"ramp": "stone", "gap_ramp": "stone"})
E(G, "t_flo_roca_caliza", "Roca caliza", "floor.cave_x", ["roca", "caliza"], {"cells": 4, "jitter": 0.6, "tone": 0.55}, {"ramp": "@slab_lime", "gap_ramp": "@slab_lime"})
E(G, "t_flo_roca_roja", "Roca roja", "floor.cave_x", ["roca", "cañón"], {"cells": 3, "jitter": 0.8}, {"ramp": "@gravel_red", "gap_ramp": "@gravel_red"})
E(G, "t_flo_roca_basalto", "Basalto", "floor.cave_x", ["roca", "volcán"], {"cells": 4, "jitter": 0.4, "tone": 0.4}, {"ramp": "@volcanic", "gap_ramp": "@volcanic"})
E(G, "t_flo_roca_obsidiana", "Obsidiana", "floor.cave_x", ["roca", "volcán"], {"cells": 3, "jitter": 0.6, "tone": 0.45}, {"ramp": "@crust_obsidian", "gap_ramp": "@crust_obsidian"})

# --- cuevas, minas, cristal, corrupto
C = F + "/cueva"
def cave(slug, label, tags, ramp, params=None, var=None):
    g = {"ramp": ramp if ramp in ("cave_rock", "slate", "gravel", "wall_dark") else "@" + ramp}
    g["gap_ramp"] = g["ramp"]
    E(C, "t_flo_" + slug, label, "floor.cave_x", ["cueva", "roca"] + tags, params, g, var)
cave("cueva_roca", "Roca de cueva", [], "cave_rock", {"cells": 3}, {"cells": [2, 4]})
cave("cueva_placas_grandes", "Placas grandes de cueva", [], "cave_rock", {"cells": 2, "jitter": 0.6})
cave("cueva_placas_pequenas", "Placas pequeñas de cueva", [], "cave_rock", {"cells": 6, "jitter": 1.0})
cave("cueva_pizarra", "Cueva de pizarra", ["pizarra"], "slate", {"cells": 3})
cave("cueva_oscura", "Cueva muy oscura", ["oscura"], "wall_dark", {"cells": 3, "tone": 0.35})
cave("cueva_grava", "Cueva con grava", ["grava"], "gravel", {"cells": 5, "tone_var": 0.35})
cave("cueva_morada", "Cueva violeta", ["amatista"], "cave_purple", {"cells": 3})
cave("cueva_roja", "Cueva rojiza", ["hierro"], "cave_red", {"cells": 3})
cave("cueva_verde", "Cueva verdosa", ["musgo"], "cave_green", {"cells": 3})
cave("cueva_mineral", "Cueva con mineral", ["mina", "oro"], "cave_ore", {"cells": 4, "tone_var": 0.4})
E(C, "t_flo_cueva_tierra", "Suelo de cueva con tierra", D, ["cueva", "tierra"], {"pebbles": 9, "mottle": 0.4}, {"ramp": "@volcanic", "pebble_ramp": "cave_rock"})
E(C, "t_flo_cueva_humeda", "Cueva húmeda", D, ["cueva", "húmeda"], {"wet": 0.4, "pebbles": 6, "mottle": 0.4}, {"ramp": "@cave_green", "pebble_ramp": "cave_rock"})
E(C, "t_flo_cueva_huesos", "Cueva con huesos", D, ["cueva", "huesos"], {"pebbles": 6, "mottle": 0.4}, {"ramp": "@volcanic", "pebble_ramp": "@bones"})
E(C, "t_flo_mina_tierra", "Suelo de mina", D, ["mina", "tierra"], {"pebbles": 8, "ruts": 0.3, "mottle": 0.4}, {"ramp": "@mine_floor", "pebble_ramp": "gravel"})
E(C, "t_flo_mina_roca", "Piso de mina de roca", "floor.cave_x", ["mina", "roca"], {"cells": 4, "jitter": 0.7, "tone": 0.35}, {"ramp": "@mine_floor", "gap_ramp": "@mine_floor"})
E(C, "t_flo_mina_polvo", "Polvo de mina", D, ["mina", "polvo"], {"pebbles": 3, "mottle": 0.5}, {"ramp": "ash", "pebble_ramp": "@cave_ore"})
for slug, lab, rp in [("azul", "azul", "crystal_blue"), ("rosa", "rosa", "crystal_pink"), ("verde", "verde", "crystal_green")]:
    E(C, "t_flo_cristal_" + slug, "Suelo cristalino " + lab, "floor.cave_x", ["cristal", "mágico", "cueva"], {"cells": 4, "jitter": 0.5, "tone": 0.55, "tone_var": 0.3}, {"ramp": "@" + rp, "gap_ramp": "@" + rp})
E(C, "t_flo_cristal_polvo", "Polvo de cristal", D, ["cristal", "mágico"], {"pebbles": 10, "mottle": 0.3}, {"ramp": "@cave_purple", "pebble_ramp": "@crystal_pink"})
E(C, "t_flo_cristal_hielo", "Cristal de hielo", "floor.cave_x", ["cristal", "hielo"], {"cells": 3, "jitter": 0.4, "tone": 0.6}, {"ramp": "@ice_glacier", "gap_ramp": "@ice_glacier"})
M = F + "/magico"
E(M, "t_flo_corrupto_tierra", "Tierra corrupta", D, ["corrupto", "mágico", "tierra"], {"pebbles": 5, "mottle": 0.45}, {"ramp": "@cave_purple", "pebble_ramp": "@crystal_pink"})
E(M, "t_flo_corrupto_roca", "Roca corrupta", "floor.cave_x", ["corrupto", "mágico", "roca"], {"cells": 3, "jitter": 0.8, "tone": 0.4}, {"ramp": "@cave_purple", "gap_ramp": "@crystal_pink"})
E(M, "t_flo_corrupto_carne", "Suelo carnoso", D, ["corrupto", "orgánico"], {"wet": 0.5, "pebbles": 0, "mottle": 0.5}, {"ramp": "@cave_red"})
E(M, "t_flo_magico_runas", "Suelo mágico de runas", "floor.slabs_x", ["mágico", "runas", "templo"], {"cells": 3, "jitter": 0.1, "mortar": 0.08}, {"ramp": "@cave_purple", "gap_ramp": "@crystal_blue"})
E(M, "t_flo_magico_estrellas", "Suelo estrellado", "floor.tiles_x", ["mágico", "noche"], {"n": 4, "grout": 0.03, "speckle": 0.22}, {"pattern": "plain", "ramp": "@cave_purple", "ramp2": "@cave_purple", "gap_ramp": "@crystal_blue"})
E(M, "t_flo_magico_esmeralda", "Suelo de esmeralda", "floor.slabs_x", ["mágico", "gema"], {"cells": 3, "jitter": 0.3}, {"ramp": "@crystal_green", "gap_ramp": "@grass_magic"})
E(M, "t_flo_magico_niebla", "Suelo de niebla", "floor.snow_x", ["mágico", "niebla"], {"drifts": 0.9, "sparkle": 0.8}, {"ramp": "@cave_purple"})
E(M, "t_flo_yermo_ceniza", "Yermo de ceniza", D, ["yermo", "ceniza"], {"pebbles": 6, "mottle": 0.5}, {"ramp": "@ash", "pebble_ramp": "@gravel_black"})
E(M, "t_flo_yermo_hueso", "Yermo de huesos", D, ["yermo", "huesos"], {"pebbles": 8, "mottle": 0.4}, {"ramp": "@loess", "pebble_ramp": "@bones"})
E(M, "t_flo_yermo_vidrio", "Arena vitrificada", S, ["yermo", "vidrio"], {"ripples": 3, "contrast": 0.4, "speckle": 0.3}, {"ramp": "@crystal_green"})
E(M, "t_flo_oscuro_vacio", "Suelo del vacío", "floor.cave_x", ["vacío", "oscuro"], {"cells": 2, "jitter": 0.4, "tone": 0.3}, {"ramp": "@slab_soot", "gap_ramp": "@crystal_pink"})

# ============================================================ SUELOS CONSTRUIDOS
B = "suelos/construidos"
# El motor congelado produce costuras con moss y damage en entradas (y con age en hierba/grava): el musgo se logra con juntas
# verdes (gap_ramp) y las ruinas con grietas, suciedad y desgaste; sin usar moss ni damage.
WEAR = {
 "nuevo": ({}, "", None),
 "gastado": ({"age": 0.5, "cracks": 0.12}, " gastado", None),
 "musgo": ({"dirt": 0.15}, " con musgo", "moss_deep"),
 "ruinas": ({"cracks": 0.65, "dirt": 0.4}, " en ruinas", None),
}
JOINTED = {"floor.slabs_x", "floor.cobble_x", "floor.bricks_x", "floor.planks_x", "floor.tiles_x", "floor.marble_x", "floor.parquet_x"}
def built(folder, slug, label, recipe, tags, params=None, gen0=None, var=None, states=("nuevo",), extra_tags=None):
    for st in states:
        w, suf, mossjoint = WEAR[st]
        P = dict(params or {}); P.update(w)
        gen = dict(gen0 or {})
        if mossjoint and recipe in JOINTED: gen["gap_ramp"] = mossjoint
        tg = list(tags) + ([] if st == "nuevo" else [st])
        E(folder, "t_flo_" + slug + ("" if st == "nuevo" else "_" + st), label + suf, recipe, tg, P, gen or None, var)

L = B + "/losas"
built(L, "losa_gris_corte", "Losas grises de corte regular", "floor.slabs_x", ["losas", "piedra"], {"cells": 2, "jitter": 0.05, "mortar": 0.05}, {"ramp": "flag"}, {"tone_var": [0.12, 0.25]}, ("nuevo", "gastado", "musgo", "ruinas"))
built(L, "losa_pizarra_cuadrada", "Losas de pizarra cuadradas", "floor.slabs_x", ["losas", "pizarra"], {"cells": 3, "jitter": 0.0, "mortar": 0.06}, {"ramp": "slate"}, {"tone_var": [0.1, 0.22]}, ("nuevo", "gastado", "ruinas"))
built(L, "losa_arenisca_gran", "Losas de arenisca grandes", "floor.slabs_x", ["losas", "arenisca", "desierto"], {"cells": 2, "jitter": 0.12, "mortar": 0.06}, {"ramp": "sandstone"}, None, ("nuevo", "gastado", "ruinas"))
built(L, "losa_granito", "Losas de granito", "floor.slabs_x", ["losas", "granito"], {"cells": 4, "jitter": 0.15, "mortar": 0.04}, {"ramp": "wall_stone"}, {"tone_var": [0.1, 0.2]}, ("nuevo", "gastado"))
built(L, "losa_caliza", "Losas de caliza", "floor.slabs_x", ["losas", "caliza"], {"cells": 3, "jitter": 0.25}, {"ramp": "@slab_lime"}, None, ("nuevo", "gastado", "musgo"))
built(L, "losa_irregular_pequena", "Losas irregulares pequeñas", "floor.slabs_x", ["losas", "irregular"], {"cells": 6, "jitter": 0.85, "mortar": 0.05}, {"ramp": "flag"}, {"jitter": [0.7, 0.95]}, ("nuevo", "gastado", "musgo"))
built(L, "losa_irregular_grande", "Losas irregulares grandes", "floor.slabs_x", ["losas", "irregular"], {"cells": 2, "jitter": 1.0, "mortar": 0.07}, {"ramp": "cobble"}, None, ("nuevo", "ruinas"))
built(L, "losa_rosada", "Losas rosadas", "floor.slabs_x", ["losas", "palacio"], {"cells": 3, "jitter": 0.1}, {"ramp": "@slab_pink"}, None, ("nuevo", "gastado"))
built(L, "losa_verdosa", "Losas verdosas", "floor.slabs_x", ["losas", "antiguo"], {"cells": 3, "jitter": 0.2}, {"ramp": "@slab_green"}, None, ("nuevo", "musgo"))
built(L, "losa_cripta", "Losas de cripta", "floor.slabs_x", ["losas", "cripta", "mazmorra"], {"cells": 3, "jitter": 0.1, "mortar": 0.07}, {"ramp": "slate", "gap_ramp": "wall_dark"}, None, ("nuevo", "gastado", "ruinas"))
built(L, "losa_quemada", "Losas quemadas", "floor.slabs_x", ["losas", "quemado"], {"cells": 3, "jitter": 0.3}, {"ramp": "@slab_soot", "gap_ramp": "@slab_soot"}, None, ("nuevo",))
built(L, "losa_dorada_juntas", "Losas con juntas doradas", "floor.slabs_x", ["losas", "lujo"], {"cells": 2, "jitter": 0.0, "mortar": 0.06}, {"ramp": "marble", "gap_ramp": "gold"}, None, ("nuevo",))
built(L, "losa_ajedrez_piedra", "Losas ajedrez de piedra", "floor.tiles_x", ["losas", "ajedrez"], {"n": 4, "grout": 0.04}, {"pattern": "checker", "ramp": "flag", "ramp2": "slate", "tone2": 0.5}, None, ("nuevo", "gastado", "ruinas"))
built(L, "losa_ajedrez_grande", "Losas ajedrez grandes", "floor.tiles_x", ["losas", "ajedrez"], {"n": 2, "grout": 0.05}, {"pattern": "checker", "ramp": "sandstone", "ramp2": "wall_stone"}, None, ("nuevo",))

K = B + "/empedrado"
built(K, "adoquin_comun", "Adoquín común", "floor.cobble_x", ["adoquín", "calle"], {"cells": 5, "jitter": 0.4, "dome": 0.5}, {"ramp": "cobble"}, {"cells": [4, 6]}, ("nuevo", "gastado", "musgo", "ruinas"))
built(K, "adoquin_regular", "Adoquín regular", "floor.cobble_x", ["adoquín", "calle"], {"cells": 6, "jitter": 0.0, "dome": 0.4, "mortar": 0.06}, {"ramp": "flag"}, None, ("nuevo", "gastado", "musgo"))
built(K, "adoquin_pequeno", "Adoquín pequeño", "floor.cobble_x", ["adoquín", "plaza"], {"cells": 10, "jitter": 0.3, "dome": 0.6, "mortar": 0.045}, {"ramp": "cobble"}, None, ("nuevo", "gastado"))
built(K, "adoquin_granito", "Adoquín de granito", "floor.cobble_x", ["adoquín", "granito"], {"cells": 6, "jitter": 0.25}, {"ramp": "wall_stone"}, None, ("nuevo", "gastado"))
built(K, "adoquin_arenisca", "Adoquín de arenisca", "floor.cobble_x", ["adoquín", "desierto"], {"cells": 5, "jitter": 0.35}, {"ramp": "sandstone"}, None, ("nuevo", "gastado"))
built(K, "adoquin_rojizo", "Adoquín rojizo", "floor.cobble_x", ["adoquín", "ciudad"], {"cells": 6, "jitter": 0.2}, {"ramp": "@gravel_red"}, None, ("nuevo",))
built(K, "empedrado_rio", "Empedrado de río", "floor.cobble_x", ["empedrado", "río"], {"cells": 7, "jitter": 1.0, "dome": 0.9, "mortar": 0.04}, {"ramp": "gravel"}, {"dome": [0.7, 1.0]}, ("nuevo", "musgo"))
built(K, "empedrado_rustico", "Empedrado rústico", "floor.cobble_x", ["empedrado", "aldea"], {"cells": 4, "jitter": 0.9, "dome": 0.5, "mortar": 0.06}, {"ramp": "cobble"}, None, ("nuevo", "gastado", "musgo", "ruinas"))
built(K, "empedrado_oscuro", "Empedrado oscuro", "floor.cobble_x", ["empedrado", "mazmorra"], {"cells": 5, "jitter": 0.7}, {"ramp": "slate", "gap_ramp": "wall_dark"}, None, ("nuevo", "ruinas"))
built(K, "empedrado_tierra", "Empedrado con tierra", "floor.cobble_x", ["empedrado", "camino"], {"cells": 4, "jitter": 0.9, "mortar": 0.1, "dirt": 0.0}, {"ramp": "cobble", "gap_ramp": "@soil_black"}, None, ("nuevo",))
built(K, "empedrado_nevado", "Empedrado con escarcha", "floor.cobble_x", ["empedrado", "invierno"], {"cells": 5, "jitter": 0.6}, {"ramp": "@snow_blue", "gap_ramp": "slate"}, None, ("nuevo",))

BR = B + "/ladrillo"
built(BR, "ladrillo_soga", "Ladrillo a soga", "floor.bricks_x", ["ladrillo"], {"rows": 4, "cols": 2, "bond": "running"}, {"ramp": "brick_brown"}, {"tone_var": [0.15, 0.3]}, ("nuevo", "gastado", "musgo", "ruinas"))
built(BR, "ladrillo_rojo", "Ladrillo rojo", "floor.bricks_x", ["ladrillo", "rojo"], {"rows": 4, "cols": 2, "bond": "running"}, {"ramp": "brick"}, None, ("nuevo", "gastado"))
built(BR, "ladrillo_pila", "Ladrillo en pila", "floor.bricks_x", ["ladrillo", "pila"], {"rows": 4, "cols": 2, "bond": "stack"}, {"ramp": "brick_brown"}, None, ("nuevo", "gastado"))
built(BR, "ladrillo_flamenco", "Ladrillo flamenco", "floor.bricks_x", ["ladrillo", "flamenco"], {"rows": 4, "cols": 2, "bond": "flemish"}, {"ramp": "brick"}, None, ("nuevo", "gastado"))
built(BR, "ladrillo_corredor", "Ladrillo de corredor", "floor.bricks_x", ["ladrillo", "pasillo"], {"rows": 6, "cols": 1, "bond": "running", "mortar": 0.06}, {"ramp": "brick_brown"}, None, ("nuevo", "gastado"))
built(BR, "ladrillo_grande", "Ladrillo grande", "floor.bricks_x", ["ladrillo", "grande"], {"rows": 2, "cols": 1, "bond": "running", "mortar": 0.09}, {"ramp": "brick"}, None, ("nuevo",))
built(BR, "ladrillo_menudo", "Ladrillo menudo", "floor.bricks_x", ["ladrillo", "pequeño"], {"rows": 8, "cols": 3, "bond": "running", "mortar": 0.05}, {"ramp": "brick_brown"}, None, ("nuevo", "gastado"))
built(BR, "ladrillo_amarillo", "Ladrillo amarillo", "floor.bricks_x", ["ladrillo", "amarillo"], {"rows": 4, "cols": 2}, {"ramp": "@brick_yellow"}, None, ("nuevo", "gastado"))
built(BR, "ladrillo_azul", "Ladrillo azulado", "floor.bricks_x", ["ladrillo", "industrial"], {"rows": 4, "cols": 2}, {"ramp": "@brick_blue"}, None, ("nuevo",))
built(BR, "ladrillo_hollin", "Ladrillo con hollín", "floor.bricks_x", ["ladrillo", "quemado"], {"rows": 4, "cols": 2, "chip": 0.5}, {"ramp": "@brick_soot"}, None, ("nuevo",))
built(BR, "ladrillo_desportillado", "Ladrillo desportillado", "floor.bricks_x", ["ladrillo", "antiguo"], {"rows": 4, "cols": 2, "chip": 0.8}, {"ramp": "brick_brown"}, None, ("nuevo", "ruinas"))
built(BR, "ladrillo_espiga", "Ladrillo en espiga", "floor.parquet_x", ["ladrillo", "espiga"], {"pattern": "herringbone", "n": 4}, {"ramp": "@terracotta_dark", "gap_ramp": "mortar"}, None, ("nuevo", "gastado"))
built(BR, "ladrillo_cesta", "Ladrillo en cesta", "floor.parquet_x", ["ladrillo", "cestería"], {"pattern": "basket", "n": 2}, {"ramp": "brick", "gap_ramp": "mortar"}, None, ("nuevo", "gastado"))
built(BR, "ladrillo_cesta_fino", "Ladrillo en cesta fino", "floor.parquet_x", ["ladrillo", "cestería"], {"pattern": "basket", "n": 3}, {"ramp": "@brick_yellow", "gap_ramp": "mortar"}, None, ("nuevo",))

PL = B + "/tablas"
def planks(slug, label, ramp, tags, boards=4, seg=2, d="h", gap=None, params=None, states=("nuevo",), var=None):
    p = {"boards": boards, "segments": seg, "dir": d}
    p.update(params or {})
    g = {"ramp": ramp if ramp in ("wood_light", "wood", "bark") else "@" + ramp}
    if gap: g["gap_ramp"] = gap if gap in ("wood", "bark", "shadow") else "@" + gap
    built(PL, slug, label, "floor.planks_x", ["madera", "tablas"] + tags, p, g, var, states)
planks("tablas_claras", "Tablas claras", "wood_light", ["casa"], 4, 2, states=("nuevo", "gastado", "musgo", "ruinas"), var={"segments": [1, 3]})
planks("tablas_oscuras", "Tablas oscuras", "wood", ["casa"], 4, 2, gap="bark", states=("nuevo", "gastado", "ruinas"))
planks("tablas_corteza", "Tablas ennegrecidas", "bark", ["antiguo"], 4, 2, gap="shadow", states=("nuevo", "gastado"))
planks("tablas_roble", "Tablas de roble", "wood_oak", ["roble"], 6, 2, states=("nuevo", "gastado"))
planks("tablas_anchas", "Tablas anchas", "wood_oak", ["rústico"], 3, 2, params={"grain": 0.16}, states=("nuevo", "gastado", "musgo"))
planks("tablas_finas", "Tablas finas", "wood_pale", ["claro"], 8, 3, params={"mortar": 0.03}, states=("nuevo", "gastado"))
planks("tablas_verticales", "Tablas verticales", "wood_light", ["pasillo"], 4, 2, d="v", states=("nuevo", "gastado"))
planks("tablas_cortas", "Tablas cortas", "wood_oak", ["taller"], 5, 4, states=("nuevo", "gastado"))
planks("tablas_largas", "Tablas largas", "wood_red", ["salón"], 4, 1, states=("nuevo",))
planks("tablas_rojizas", "Tablas rojizas", "wood_red", ["cerezo"], 6, 2, states=("nuevo", "gastado"))
planks("tablas_grises", "Tablas grises", "wood_grey", ["intemperie", "muelle"], 4, 2, params={"grain": 0.2}, states=("nuevo", "gastado", "musgo", "ruinas"))
planks("tablas_negras", "Tablas negras", "wood_black", ["lujo"], 6, 2, states=("nuevo",))
planks("tablas_mojadas", "Tablas mojadas", "wood_wet", ["muelle", "húmedo"], 4, 2, params={"dirt": 0.4}, states=("nuevo", "musgo"))
planks("tablas_quemadas", "Tablas quemadas", "wood_charred", ["quemado"], 4, 2, params={"grain": 0.2}, states=("nuevo",))
planks("tablas_muelle", "Tablones de muelle", "wood_grey", ["muelle"], 3, 2, d="v", gap="shadow", params={"mortar": 0.06}, states=("nuevo", "gastado"))
planks("tablas_cubierta", "Cubierta de barco", "wood_pale", ["barco"], 8, 3, d="h", params={"mortar": 0.04, "grain": 0.1}, states=("nuevo", "gastado"))

MA = B + "/marmol"
def marble(slug, label, ramp, tags, veins=2, n=2, gap=None, params=None, states=("nuevo",), var=None):
    p = {"veins": veins, "n": n}; p.update(params or {})
    g = {"ramp": ramp if ramp in ("marble", "marble_dark") else "@" + ramp}
    if gap: g["gap_ramp"] = gap if gap in ("marble", "marble_dark", "gold", "bronze") else "@" + gap
    built(MA, slug, label, "floor.marble_x", ["mármol", "lujo"] + tags, p, g, var, states)
marble("marmol_blanco", "Mármol blanco", "marble", ["palacio"], 2, 2, states=("nuevo", "gastado", "ruinas"), var={"veins": [1, 3]})
marble("marmol_blanco_grande", "Mármol blanco en losas grandes", "marble", ["palacio"], 1, 1, states=("nuevo", "gastado"))
marble("marmol_vetado_fino", "Mármol de vetas finas", "marble", ["vetas"], 4, 2, params={"vein_width": 0.03}, states=("nuevo",))
marble("marmol_vetado_grueso", "Mármol de vetas gruesas", "marble", ["vetas"], 2, 2, params={"vein_width": 0.09, "warp": 5}, states=("nuevo",))
marble("marmol_oscuro", "Mármol oscuro", "marble_dark", ["noche"], 3, 2, states=("nuevo", "gastado"))
marble("marmol_negro", "Mármol negro", "marble_black", ["lujo", "negro"], 2, 2, gap="marble_dark", states=("nuevo",))
marble("marmol_rosa", "Mármol rosa", "marble_pink", ["rosa"], 3, 2, states=("nuevo", "gastado"))
marble("marmol_verde", "Mármol verde", "marble_green", ["verde"], 3, 2, states=("nuevo", "musgo"))
marble("marmol_crema", "Mármol crema", "marble_gold", ["crema"], 2, 3, states=("nuevo", "gastado"))
marble("marmol_azul", "Mármol azul", "marble_blue", ["azul"], 3, 2, states=("nuevo",))
marble("marmol_junta_oro", "Mármol con junta dorada", "marble", ["oro", "palacio"], 2, 2, gap="gold", states=("nuevo",))
marble("marmol_pequeno", "Mármol en baldosas pequeñas", "marble", ["baldosa"], 2, 4, states=("nuevo", "gastado"))
marble("marmol_cuarteado", "Mármol cuarteado", "marble_dark", ["ruinas"], 3, 2, params={"cracks": 0.9, "damage": 0.5, "age": 0.7}, states=("nuevo",))

MO = B + "/mosaicos"
def tilez(folder, slug, label, pat, a, b, tags, n=4, params=None, gen=None, states=("nuevo",), recipe="floor.tiles_x", var=None):
    g = {"pattern": pat}
    g["ramp"] = a if a in RAMPS_ENGINE else "@" + a
    g["ramp2"] = b if b in RAMPS_ENGINE else "@" + b
    g.update(gen or {})
    p = {"n": n}; p.update(params or {})
    built(folder, slug, label, recipe, tags, p, g, var, states)
RAMPS_ENGINE = {"marble", "marble_dark", "concrete", "cream", "flag", "slate", "sandstone", "brick", "brick_brown", "gold", "bronze", "iron", "metal", "wall_stone",
                "cobble", "asphalt", "paint_white", "paint_yellow", "carpet_red", "carpet_blue", "carpet_green", "cloth_red", "cloth_blue", "cloth_green", "cloth_ochre",
                "cloth_purple", "cloth_teal", "cloth_linen", "stone", "water", "glass", "shadow", "wood", "wood_light", "bark", "hay", "wall_dark", "gravel", "ice"}
tilez(MO, "azulejo_azul_blanco", "Azulejos azules y blancos", "checker", "azulejo_blue", "azulejo_white", ["azulejo", "cocina"], 4, {"grout": 0.05}, {"gap_ramp": "slate", "tone2": 0.5}, ("nuevo", "gastado", "ruinas"))
tilez(MO, "azulejo_verde_blanco", "Azulejos verdes y blancos", "checker", "azulejo_green", "azulejo_white", ["azulejo", "baño"], 4, {"grout": 0.05}, None, ("nuevo", "gastado"))
tilez(MO, "azulejo_negro_blanco", "Azulejos blanco y negro", "checker", "azulejo_black", "azulejo_white", ["azulejo", "clásico"], 4, {"grout": 0.04}, {"gap_ramp": "slate"}, ("nuevo", "gastado"))
tilez(MO, "azulejo_rombos", "Azulejos en rombos", "offset", "azulejo_blue", "azulejo_yellow", ["azulejo", "mosaico"], 4, {"grout": 0.04}, None, ("nuevo", "gastado"))
tilez(MO, "azulejo_rombos_rojos", "Rombos rojos y crema", "offset", "brick", "cream", ["azulejo", "mosaico"], 4, {"grout": 0.04}, None, ("nuevo",))
tilez(MO, "azulejo_desfasado", "Azulejos desfasados", "offset", "azulejo_white", "azulejo_white", ["azulejo", "metro"], 4, {"grout": 0.05, "tone_var": 0.1}, {"gap_ramp": "slate"}, ("nuevo", "gastado"))
tilez(MO, "azulejo_desfasado_verde", "Azulejos desfasados verdes", "offset", "azulejo_green", "azulejo_green", ["azulejo", "metro"], 4, {"grout": 0.05}, None, ("nuevo",))
tilez(MO, "azulejo_lisos_azul", "Azulejos lisos azules", "plain", "azulejo_blue", "azulejo_blue", ["azulejo", "piscina"], 4, {"grout": 0.04, "tone_var": 0.12}, None, ("nuevo", "gastado"))
tilez(MO, "azulejo_lisos_amarillo", "Azulejos lisos amarillos", "plain", "azulejo_yellow", "azulejo_yellow", ["azulejo", "cocina"], 4, {"grout": 0.04, "tone_var": 0.1}, None, ("nuevo",))
tilez(MO, "mosaico_fino", "Mosaico fino", "checker", "azulejo_blue", "azulejo_yellow", ["mosaico", "baño"], 6, {"grout": 0.05, "tone_var": 0.14}, None, ("nuevo", "gastado"))
tilez(MO, "mosaico_romano", "Mosaico romano", "checker", "terracotta", "cream", ["mosaico", "romano"], 6, {"grout": 0.05, "tone_var": 0.18}, {"gap_ramp": "mortar"}, ("nuevo", "ruinas"))
tilez(MO, "mosaico_moruno", "Mosaico morisco", "offset", "azulejo_green", "azulejo_blue", ["mosaico", "oriental"], 4, {"grout": 0.05}, None, ("nuevo",))
tilez(MO, "baldosa_hidraulica", "Baldosa hidráulica", "checker", "cream", "azulejo_blue", ["baldosa", "antiguo"], 2, {"grout": 0.04}, None, ("nuevo", "gastado"))
tilez(MO, "baldosa_ajedrez_marmol", "Ajedrez de mármol", "checker", "marble", "marble_dark", ["baldosa", "lujo"], 2, {"grout": 0.03}, {"tone2": 0.55}, ("nuevo", "gastado", "ruinas"))
tilez(MO, "baldosa_ajedrez_pequena", "Ajedrez pequeño", "checker", "marble", "marble_dark", ["baldosa", "hall"], 6, {"grout": 0.03}, {"tone2": 0.55}, ("nuevo",))
tilez(MO, "baldosa_ceramica_crema", "Baldosa cerámica crema", "plain", "cream", "cream", ["baldosa", "casa"], 3, {"grout": 0.05, "speckle": 0.12}, {"gap_ramp": "flag"}, ("nuevo", "gastado"))
TE = B + "/terracota"
tilez(TE, "terracota_cuadrada", "Terracota cuadrada", "plain", "terracotta", "terracotta", ["terracota", "mediterráneo"], 3, {"grout": 0.06, "tone_var": 0.14}, {"gap_ramp": "terracotta_dark"}, ("nuevo", "gastado", "musgo"))
tilez(TE, "terracota_desfasada", "Terracota desfasada", "offset", "terracotta", "terracotta", ["terracota"], 4, {"grout": 0.06, "tone_var": 0.16}, {"gap_ramp": "terracotta_dark"}, ("nuevo", "gastado"))
tilez(TE, "terracota_oscura", "Terracota oscura", "plain", "terracotta_dark", "terracotta_dark", ["terracota", "oscura"], 2, {"grout": 0.07}, {"gap_ramp": "bark"}, ("nuevo", "ruinas"))
tilez(TE, "terracota_rombos", "Terracota en rombos", "offset", "terracotta", "cream", ["terracota", "mosaico"], 4, {"grout": 0.05}, {"gap_ramp": "terracotta_dark"}, ("nuevo",))
tilez(TE, "terracota_pequena", "Terracota pequeña", "plain", "terracotta", "terracotta", ["terracota"], 6, {"grout": 0.07, "tone_var": 0.2}, {"gap_ramp": "terracotta_dark"}, ("nuevo", "gastado"))

TP = B + "/templo"
tilez(TP, "templo_losa_oro", "Losas de templo con oro", "plain", "temple_stone", "temple_stone", ["templo", "grabado"], 2, {"grout": 0.07, "tone_var": 0.1}, {"gap_ramp": "gold"}, ("nuevo", "gastado", "ruinas"))
tilez(TP, "templo_rombos_oro", "Rombos de templo", "checker", "temple_dark", "temple_stone", ["templo", "grabado"], 4, {"grout": 0.06}, {"gap_ramp": "gold"}, ("nuevo", "ruinas"))
tilez(TP, "templo_jade", "Losas de jade", "plain", "temple_jade", "temple_jade", ["templo", "jade"], 2, {"grout": 0.07}, {"gap_ramp": "bronze"}, ("nuevo", "musgo"))
tilez(TP, "templo_ajedrez_oscuro", "Ajedrez de templo oscuro", "checker", "temple_dark", "temple_stone", ["templo", "ajedrez"], 4, {"grout": 0.05}, {"gap_ramp": "bronze"}, ("nuevo", "gastado"))
tilez(TP, "templo_runas", "Piso de runas azules", "plain", "temple_dark", "temple_dark", ["templo", "runas", "mágico"], 3, {"grout": 0.1}, {"gap_ramp": "crystal_blue"}, ("nuevo",))
tilez(TP, "templo_runas_rojas", "Piso de runas rojas", "plain", "cave_red", "cave_red", ["templo", "runas", "demoníaco"], 3, {"grout": 0.1}, {"gap_ramp": "lava"}, ("nuevo",))
built(TP, "templo_antiguo_losas", "Losas de templo antiguo", "floor.slabs_x", ["templo", "antiguo"], {"cells": 3, "jitter": 0.15, "mortar": 0.07}, {"ramp": "@temple_stone", "gap_ramp": "bronze"}, None, ("nuevo", "gastado", "musgo", "ruinas"))

RE = B + "/metal"
tilez(RE, "rejilla_hierro", "Rejilla de hierro", "plain", "shadow", "shadow", ["rejilla", "metal"], 4, {"grout": 0.2, "tone_var": 0.0, "speckle": 0.0}, {"gap_ramp": "iron", "bevel": 0.0}, ("nuevo", "gastado"))
tilez(RE, "rejilla_fina", "Rejilla fina", "plain", "steel", "steel", ["rejilla", "metal"], 8, {"grout": 0.22, "tone_var": 0.1}, {"gap_ramp": "shadow"}, ("nuevo",))
tilez(RE, "rejilla_oxidada", "Rejilla oxidada", "plain", "shadow", "shadow", ["rejilla", "óxido"], 4, {"grout": 0.2, "tone_var": 0.0, "speckle": 0.0}, {"gap_ramp": "rust_iron", "bevel": 0.0}, ("nuevo",))
tilez(RE, "rejilla_alcantarilla", "Rejilla de alcantarilla", "plain", "shadow", "shadow", ["rejilla", "alcantarilla"], 2, {"grout": 0.22, "tone_var": 0.0, "speckle": 0.0}, {"gap_ramp": "rusty_grate", "bevel": 0.0}, ("nuevo", "gastado"))
tilez(RE, "placas_acero", "Placas de acero", "plain", "steel", "steel", ["metal", "nave"], 2, {"grout": 0.06, "tone_var": 0.12, "speckle": 0.1}, {"gap_ramp": "shadow", "bevel": 0.25}, ("nuevo", "gastado"))
tilez(RE, "placas_acero_ajedrez", "Placas de acero en ajedrez", "checker", "steel", "iron", ["metal", "nave"], 4, {"grout": 0.05}, {"gap_ramp": "shadow"}, ("nuevo",))
tilez(RE, "placas_oxido", "Placas oxidadas", "offset", "rust_iron", "rust_iron", ["metal", "óxido"], 3, {"grout": 0.06, "tone_var": 0.25}, {"gap_ramp": "shadow"}, ("nuevo", "ruinas"))
tilez(RE, "placas_bronce", "Placas de bronce", "plain", "bronze", "bronze", ["metal", "lujo"], 2, {"grout": 0.07}, {"gap_ramp": "wood"}, ("nuevo",))
FA = B + "/fabrica"
tilez(FA, "fabrica_hormigon", "Hormigón de fábrica", "plain", "concrete", "concrete", ["fábrica", "industrial"], 2, {"grout": 0.05, "tone_var": 0.14, "speckle": 0.14}, {"gap_ramp": "slate", "bevel": 0.1}, ("nuevo", "gastado", "ruinas"))
tilez(FA, "fabrica_sucio", "Suelo de fábrica sucio", "plain", "cement_dirty", "cement_dirty", ["fábrica", "industrial"], 3, {"grout": 0.05, "tone_var": 0.2}, {"gap_ramp": "slate"}, ("nuevo", "gastado"))
tilez(FA, "fabrica_peligro", "Cuadros de peligro", "checker", "hazard_yellow", "asphalt", ["fábrica", "aviso"], 4, {"grout": 0.02}, {"gap_ramp": "asphalt", "tone2": 0.5}, ("nuevo", "gastado"))
tilez(FA, "fabrica_verde", "Suelo industrial verde", "plain", "factory_green", "factory_green", ["fábrica", "laboratorio"], 3, {"grout": 0.05}, {"gap_ramp": "slate"}, ("nuevo", "gastado"))
tilez(FA, "laboratorio_blanco", "Suelo de laboratorio", "plain", "azulejo_white", "azulejo_white", ["laboratorio", "moderno"], 4, {"grout": 0.03, "tone_var": 0.04}, {"gap_ramp": "concrete"}, ("nuevo", "gastado"))
tilez(FA, "fabrica_ajedrez_gris", "Ajedrez industrial", "checker", "concrete", "cement_dirty", ["fábrica", "industrial"], 4, {"grout": 0.03}, {"gap_ramp": "slate"}, ("nuevo",))
tilez(FA, "fabrica_asfalto", "Solera de asfalto", "plain", "asphalt", "asphalt", ["fábrica", "patio"], 2, {"grout": 0.04, "tone_var": 0.16, "speckle": 0.2}, {"gap_ramp": "shadow"}, ("nuevo", "gastado"))
built(FA, "fabrica_planchas_antideslizantes", "Planchas antideslizantes", "floor.cave_x", ["fábrica", "metal"], {"cells": 6, "jitter": 0.0, "tone": 0.45, "tone_var": 0.1}, {"ramp": "steel", "gap_ramp": "shadow"}, None, ("nuevo",))

# ============================================================ LÍQUIDOS
Q = "liquidos"
def water(slug, label, tags, ramp="water", params=None, anim=None, folder=Q + "/agua", var=None):
    g = {}
    if ramp not in ("water", "water_deep", "water_swamp"): g["ramp"] = "@" + ramp
    else: g["ramp"] = ramp
    E(folder, "t_liq_" + slug, label, "liquid.water_x", ["agua", "animado", "líquido"] + tags, params, g, var, anim)
water("charco", "Charco", ["charco", "lluvia"], "water_shallow", {"sparkle": 0.2, "ripple": 0.2}, {"frames": 4, "fps": 3})
water("estanque", "Estanque", ["estanque", "quieta"], "water", {"sparkle": 0.4, "ripple": 0.3}, {"frames": 6, "fps": 4})
water("estanque_oscuro", "Estanque oscuro", ["estanque", "bosque"], "water_teal", {"sparkle": 0.25, "ripple": 0.3}, {"frames": 6, "fps": 4})
water("rio_lento", "Río lento", ["río"], "water", {"sparkle": 0.5, "ripple": 0.6, "flow": 1}, {"frames": 6, "fps": 5})
water("rio", "Río", ["río", "corriente"], "water", {"sparkle": 0.5, "ripple": 0.8, "flow": 2}, {"frames": 8, "fps": 6})
water("rio_rapido", "Río rápido", ["río", "rápidos"], "water_glacial", {"sparkle": 0.6, "ripple": 1.0, "flow": 3}, {"frames": 8, "fps": 8})
water("arroyo", "Arroyo", ["arroyo", "somera"], "water_shallow", {"sparkle": 0.7, "ripple": 0.5, "flow": 2}, {"frames": 6, "fps": 6})
water("lago", "Lago", ["lago"], "water", {"sparkle": 0.35, "ripple": 0.4}, {"frames": 6, "fps": 4})
water("lago_profundo", "Lago profundo", ["lago", "profunda"], "water_deep", {"sparkle": 0.2, "ripple": 0.4}, {"frames": 6, "fps": 4})
water("mar", "Mar", ["mar", "oleaje"], "water", {"sparkle": 0.7, "ripple": 0.9}, {"frames": 8, "fps": 5})
water("mar_profundo", "Mar profundo", ["mar", "profunda"], "water_deep", {"sparkle": 0.4, "ripple": 1.0}, {"frames": 8, "fps": 4})
water("mar_tropical", "Mar tropical", ["mar", "tropical"], "water_tropic", {"sparkle": 0.8, "ripple": 0.6}, {"frames": 8, "fps": 5})
water("aguas_someras", "Aguas someras", ["orilla", "somera"], "water_shallow", {"sparkle": 0.6, "ripple": 0.5}, {"frames": 6, "fps": 5})
water("laguna_clara", "Laguna clara", ["laguna", "somera"], "water_tropic", {"sparkle": 0.3, "ripple": 0.2}, {"frames": 6, "fps": 3})
water("agua_profunda", "Agua profunda", ["profunda"], "water_deep", {"sparkle": 0.1, "ripple": 0.3}, {"frames": 6, "fps": 4})
water("abismo", "Abismo", ["profunda", "noche"], "water_dusk", {"sparkle": 0.15, "ripple": 0.4}, {"frames": 6, "fps": 3})
water("agua_turbia", "Agua turbia", ["turbia", "barro"], "water_muddy", {"sparkle": 0.05, "ripple": 0.4}, {"frames": 6, "fps": 4})
water("agua_pantano", "Agua de pantano", ["pantano"], "water_swamp", {"sparkle": 0.1, "ripple": 0.3}, {"frames": 6, "fps": 3})
water("pantano_verdoso", "Pantano verdoso", ["pantano", "algas"], "water_slime", {"sparkle": 0.0, "ripple": 0.2}, {"frames": 4, "fps": 2})
water("agua_toxica", "Agua tóxica", ["tóxica", "peligro"], "water_toxic", {"sparkle": 0.4, "ripple": 0.5}, {"frames": 6, "fps": 5})
water("acido", "Ácido", ["tóxica", "ácido"], "water_slime", {"sparkle": 0.6, "ripple": 0.7}, {"frames": 8, "fps": 6})
water("agua_magica", "Agua mágica", ["mágica", "brillante"], "water_magic", {"sparkle": 1.0, "ripple": 0.5}, {"frames": 8, "fps": 5})
water("agua_fuente_magica", "Fuente de maná", ["mágica", "fuente"], "water_teal", {"sparkle": 1.0, "ripple": 0.4}, {"frames": 8, "fps": 4})
water("agua_glacial", "Agua glacial", ["frío", "deshielo"], "water_glacial", {"sparkle": 0.5, "ripple": 0.5}, {"frames": 6, "fps": 4})
water("agua_sangre", "Agua de sangre", ["sangre", "maldita"], "water_blood", {"sparkle": 0.2, "ripple": 0.5}, {"frames": 6, "fps": 4})
water("tinta", "Tinta", ["oscura", "mágica"], "water_ink", {"sparkle": 0.3, "ripple": 0.4}, {"frames": 6, "fps": 3})
water("aceite", "Aceite", ["aceite", "industrial"], "water_oil", {"sparkle": 0.3, "ripple": 0.15}, {"frames": 6, "fps": 2})
water("brea", "Brea", ["brea", "espeso"], "water_oil", {"sparkle": 0.05, "ripple": 0.1}, {"frames": 4, "fps": 2}, var={"ripple": [0.05, 0.2]})
water("savia", "Resina líquida", ["savia", "ámbar"], "water_sap", {"sparkle": 0.3, "ripple": 0.2}, {"frames": 6, "fps": 2})
water("miel", "Miel", ["miel", "espeso"], "water_gold", {"sparkle": 0.35, "ripple": 0.15}, {"frames": 4, "fps": 2})
water("cieno_burbujeante", "Cieno burbujeante", ["barro", "pantano"], "water_slime", {"sparkle": 0.5, "ripple": 0.3}, {"frames": 8, "fps": 3})
E(Q + "/agua", "t_liq_arenas_movedizas", "Arenas movedizas", "liquid.water_x", ["arenas", "movedizas", "peligro", "animado", "líquido"], {"sparkle": 0.0, "ripple": 0.25}, {"ramp": "@sand_quick"}, None, {"frames": 6, "fps": 2})
E(Q + "/agua", "t_liq_barro_hirviente", "Barro hirviente", "liquid.water_x", ["barro", "géiser", "animado", "líquido"], {"sparkle": 0.4, "ripple": 0.5}, {"ramp": "@water_muddy"}, None, {"frames": 8, "fps": 4})
E(Q + "/agua", "t_liq_cascada", "Cascada", "liquid.water_x", ["cascada", "agua", "animado", "líquido"], {"sparkle": 0.9, "ripple": 1.0, "flow": 3}, {"ramp": "@water_glacial", "foam_ramp": "foam"}, None, {"frames": 8, "fps": 10})

LV = Q + "/lava"
def lava(slug, label, tags, ramp=None, crust=None, params=None, anim=None, var=None):
    g = {}
    if ramp: g["ramp"] = "@" + ramp
    if crust: g["crust_ramp"] = "@" + crust
    E(LV, "t_liq_" + slug, label, "liquid.lava_x", ["lava", "fuego", "animado", "líquido"] + tags, params, g or None, var, anim)
lava("lava_calma", "Lava calma", ["volcán"], None, None, {"crust": 0.45, "glow": 0.7}, {"frames": 8, "fps": 4})
lava("lava_viva", "Lava viva", ["volcán", "peligro"], None, None, {"crust": 0.38, "glow": 1.0}, {"frames": 8, "fps": 6}, {"crust": [0.34, 0.44]})
lava("lava_costra", "Lava con costra", ["volcán", "costra"], None, None, {"crust": 0.58, "glow": 0.8}, {"frames": 8, "fps": 3})
lava("lava_costra_gris", "Lava con costra gris", ["volcán", "costra"], None, "crust_grey", {"crust": 0.5, "glow": 0.8}, {"frames": 8, "fps": 3})
lava("magma_enfriandose", "Magma enfriándose", ["magma", "enfriando"], None, "crust_grey", {"crust": 0.6, "glow": 0.6}, {"frames": 8, "fps": 2})
lava("magma_casi_frio", "Magma casi frío", ["magma", "enfriando"], "crust_red", "crust_dark", {"crust": 0.64, "glow": 0.5}, {"frames": 6, "fps": 2})
lava("lava_obsidiana", "Lava y obsidiana", ["volcán", "obsidiana"], None, "crust_obsidian", {"crust": 0.55, "glow": 0.7}, {"frames": 8, "fps": 4})
lava("lava_azul", "Lava azul", ["fantasía", "frío"], "lava_blue", "crust_obsidian", {"crust": 0.5, "glow": 0.7}, {"frames": 8, "fps": 4})
lava("lava_verde", "Lava verde", ["fantasía", "tóxica"], "lava_green", "crust_dark", {"crust": 0.5, "glow": 0.7}, {"frames": 8, "fps": 4})
lava("lava_morada", "Lava morada", ["fantasía", "corrupta"], "lava_purple", "crust_obsidian", {"crust": 0.48, "glow": 0.8}, {"frames": 8, "fps": 4})
lava("lava_inferno", "Lava del infierno", ["infierno", "peligro"], None, "crust_red", {"crust": 0.42, "glow": 0.9}, {"frames": 8, "fps": 5})
lava("lava_pozo", "Pozo de lava lento", ["volcán"], None, None, {"crust": 0.46, "glow": 0.8}, {"frames": 4, "fps": 2})
def iceq(slug, label, tags, ramp, params):
    E(Q + "/hielo", "t_liq_" + slug, label, "liquid.ice_x", ["hielo", "frío", "líquido"] + tags, params, {"ramp": "@" + ramp} if ramp else None)
iceq("hielo_sobre_agua", "Hielo sobre agua", ["lago", "helado"], "water_ice", {"fissures": 0.8, "sheen": 0.6})
iceq("hielo_fino_agua", "Hielo fino sobre agua", ["lago", "fino"], "water_glacial", {"fissures": 1.0, "sheen": 0.9})
iceq("hielo_lago_nevado", "Lago helado con nieve", ["lago", "nieve"], "snow_blue", {"fissures": 0.5, "sheen": 0.3})
iceq("hielo_agua_oscura", "Hielo sobre agua oscura", ["lago", "noche"], "ice_black", {"fissures": 0.7, "sheen": 0.5})

# ============================================================ CULTIVO
CU = "cultivo/parcelas"
def farm(slug, label, tags, params=None, gen=None, var=None, folder=CU):
    g = dict(gen or {})
    E(folder, "t_farm_" + slug, label, "floor.farmland_x", ["cultivo", "granja"] + tags, params, g or None, var)
farm("arada_h", "Tierra arada horizontal", ["arada"], {"dir": "h", "rows": 4, "clods": 0.3}, var={"clods": [0.2, 0.45]})
farm("arada_v", "Tierra arada vertical", ["arada"], {"dir": "v", "rows": 4, "clods": 0.3})
farm("arada_fina", "Surcos finos", ["arada"], {"dir": "h", "rows": 6, "clods": 0.2})
farm("arada_gruesa", "Surcos anchos", ["arada"], {"dir": "h", "rows": 3, "clods": 0.4})
farm("arada_humeda", "Tierra arada húmeda", ["arada", "húmeda"], {"dir": "h", "rows": 4, "wet": 0.6, "clods": 0.2}, {"ramp": "mud"})
farm("arada_seca", "Tierra arada seca", ["arada", "seca"], {"dir": "v", "rows": 4, "clods": 0.6}, {"ramp": "sandstone"})
farm("arada_negra", "Tierra negra labrada", ["arada", "fértil"], {"dir": "h", "rows": 5, "clods": 0.35}, {"ramp": "soil_black"})
farm("arada_ceniza", "Campo tras la quema", ["arada", "ceniza"], {"dir": "h", "rows": 4, "clods": 0.7}, {"ramp": "ash"})
farm("brotes_h", "Siembra con brotes", ["brotes"], {"dir": "h", "rows": 4, "crop": "sprouts", "plants": 4})
farm("brotes_v_humedo", "Brotes en tierra húmeda", ["brotes", "húmeda"], {"dir": "v", "rows": 4, "crop": "sprouts", "wet": 0.5, "plants": 5}, {"ramp": "mud"})
farm("brotes_densos", "Brotes densos", ["brotes"], {"dir": "h", "rows": 5, "crop": "sprouts", "plants": 7})
farm("trigo_h", "Trigal", ["trigo"], {"dir": "h", "rows": 4, "crop": "wheat", "plants": 5})
farm("trigo_v", "Trigal vertical", ["trigo"], {"dir": "v", "rows": 4, "crop": "wheat", "plants": 6})
farm("cebada", "Cebada verde", ["cebada"], {"dir": "h", "rows": 5, "crop": "wheat", "plants": 6}, {"crop_ramp": "crop_maize"})
farm("coles", "Huerto de coles", ["huerto", "coles"], {"dir": "h", "rows": 3, "crop": "cabbage", "plants": 3})
farm("coles_moradas", "Coles moradas", ["huerto", "coles"], {"dir": "v", "rows": 3, "crop": "cabbage", "plants": 3}, {"crop_ramp": "crop_purple"})
farm("lechugas", "Lechugas", ["huerto"], {"dir": "h", "rows": 4, "crop": "cabbage", "plants": 4}, {"crop_ramp": "crop_lettuce"})
farm("tomates", "Tomateras", ["huerto"], {"dir": "v", "rows": 4, "crop": "cabbage", "plants": 3}, {"crop_ramp": "crop_red"})
farm("calabazas", "Calabazas", ["huerto", "otoño"], {"dir": "h", "rows": 3, "crop": "cabbage", "plants": 2}, {"crop_ramp": "crop_pumpkin"})
farm("maiz", "Maizal", ["maíz"], {"dir": "v", "rows": 5, "crop": "wheat", "plants": 4}, {"crop_ramp": "crop_maize"})
farm("lavanda", "Campo de lavanda", ["flores", "aromática"], {"dir": "h", "rows": 4, "crop": "wheat", "plants": 6}, {"crop_ramp": "crop_lavender"})
farm("te", "Plantación de té", ["té", "oriental"], {"dir": "h", "rows": 5, "crop": "cabbage", "plants": 6}, {"ramp": "bog", "crop_ramp": "crop_tea"})
farm("arroz_inundado", "Arrozal inundado", ["arroz", "inundado"], {"dir": "h", "rows": 4, "crop": "sprouts", "plants": 6, "clods": 0.1}, {"ramp": "water_swamp", "crop_ramp": "crop_rice"})
farm("arroz_inundado_azul", "Arrozal inundado profundo", ["arroz", "inundado"], {"dir": "v", "rows": 4, "crop": "sprouts", "plants": 6, "clods": 0.05}, {"ramp": "water", "crop_ramp": "crop_bright"})
farm("huerto_surcos_barro", "Huerto con surcos de barro", ["huerto", "barro"], {"dir": "h", "rows": 4, "crop": "sprouts", "wet": 0.9, "plants": 4}, {"ramp": "bog", "crop_ramp": "crop_lettuce"})

# ============================================================ DECALS
DC = "decals/calcomanias"
def dec(slug, label, recipe, tags, params=None, gen=None, var=None, folder=DC, kind=None):
    g = {k: ("@" + v if k in ("ramp", "flower_ramp") and v in R else v) for k, v in (gen or {}).items()}
    E(folder, "t_dec_" + slug, label, recipe, ["calcomanía"] + tags, params, g or None, var, kind=kind)
dec("grietas_finas", "Grietas finas", "decal.cracks_x", ["grietas"], {"count": 2, "size": 0.8}, var={"count": [1, 3]})
dec("grietas_densas", "Red de grietas", "decal.cracks_x", ["grietas"], {"count": 6, "size": 1.0})
dec("grieta_larga", "Grieta larga", "decal.cracks_x", ["grietas"], {"count": 1, "size": 1.6})
dec("grietas_tenues", "Grietas tenues", "decal.cracks_x", ["grietas", "desgaste"], {"count": 3, "size": 1.0, "alpha": 0.55})
dec("grietas_lava", "Grietas de lava", "decal.cracks_x", ["grietas", "lava"], {"count": 3, "size": 1.2}, {"ramp": "lava_crust"})
dec("charco_pequeno", "Charco pequeño", "decal.puddle_x", ["charco"], {"count": 1, "size": 0.7})
dec("charcos_varios", "Charcos dispersos", "decal.puddle_x", ["charco", "lluvia"], {"count": 4, "size": 0.6})
dec("charco_grande", "Charco grande", "decal.puddle_x", ["charco"], {"count": 1, "size": 1.6})
dec("charco_barro", "Charco de barro", "decal.puddle_x", ["charco", "barro"], {"count": 2, "size": 1.0}, {"ramp": "water_muddy"})
dec("charco_toxico", "Charco tóxico", "decal.puddle_x", ["charco", "tóxico"], {"count": 2, "size": 0.9}, {"ramp": "water_toxic"})
dec("charco_helado", "Charco helado", "decal.puddle_x", ["charco", "hielo"], {"count": 2, "size": 1.0}, {"ramp": "water_ice"})
dec("hojas_verdes", "Hojas verdes", "decal.leaves_x", ["hojas"], {"count": 6}, {"ramp": "leaf_green"})
dec("hojas_secas", "Hojas secas", "decal.leaves_x", ["hojas", "otoño"], {"count": 8}, {"ramp": "leaf_litter_dry"})
dec("hojas_pocas", "Hojas sueltas", "decal.leaves_x", ["hojas"], {"count": 3, "size": 1.2})
dec("petalos_rosas", "Pétalos rosas", "decal.leaves_x", ["pétalos", "primavera"], {"count": 10, "size": 0.55}, {"ramp": "petal_pink"})
dec("petalos_blancos", "Pétalos blancos", "decal.leaves_x", ["pétalos"], {"count": 9, "size": 0.55}, {"ramp": "petal_white"})
dec("hojas_oscuras", "Hojas oscuras", "decal.leaves_x", ["hojas", "bosque"], {"count": 7}, {"ramp": "leaf_dark"})
dec("mancha_aceite_negra", "Mancha de aceite", "decal.stain_x", ["mancha", "aceite"], {"count": 2, "size": 1.0}, {"ramp": "oil"})
dec("hollin", "Hollín", "decal.stain_x", ["hollín", "quemado"], {"count": 3, "size": 1.3}, {"ramp": "soot"})
dec("sangre", "Mancha de sangre", "decal.stain_x", ["sangre", "mancha"], {"count": 2, "size": 0.9}, {"ramp": "blood"})
dec("musgo_parches", "Musgo en parches", "decal.stain_x", ["musgo", "parches"], {"count": 4, "size": 0.7, "alpha": 1.0}, {"ramp": "moss_patch"})
dec("nieve_acumulada", "Nieve acumulada", "decal.stain_x", ["nieve", "acumulada"], {"count": 3, "size": 1.2}, {"ramp": "snow_drift"})
dec("humedad", "Mancha de humedad", "decal.stain_x", ["humedad", "mancha"], {"count": 2, "size": 1.4, "alpha": 0.8})
dec("huellas_humano", "Huellas de pie", "decal.prints_x", ["huellas", "humano"], {"count": 3})
dec("huellas_nieve", "Huellas en nieve", "decal.prints_x", ["huellas", "nieve"], {"count": 3}, {"ramp": "snow_print"})
dec("huellas_arena", "Huellas en arena", "decal.prints_x", ["huellas", "arena"], {"count": 3}, {"ramp": "sand_print"})
dec("huellas_barro", "Huellas de barro", "decal.prints_x", ["huellas", "barro"], {"count": 4, "size": 0.9}, {"ramp": "mud_print"})
S_ = {"kind": "rock"}
dec("piedritas", "Piedritas", "decal.scatter", ["piedras"], {"count": 8, "size": 0.06}, {"ramp": "pebble_grey"}, {"count": [6, 10]})
dec("piedritas_claras", "Piedritas claras", "decal.scatter", ["piedras"], {"count": 7, "size": 0.07}, {"ramp": "pebble_white"})
dec("guijarros", "Guijarros", "decal.scatter", ["piedras"], {"count": 4, "size": 0.11}, {"ramp": "pebble_warm"})
dec("ramitas", "Ramitas", "decal.scatter", ["ramas", "bosque"], {"count": 6, "size": 0.06}, {"ramp": "twig"})
dec("flores_amarillas", "Flores amarillas sueltas", "decal.scatter", ["flores", "silvestres"], {"count": 6, "size": 0.075}, {"ramp": "petal_yellow"})
dec("flores_rojas", "Amapolas sueltas", "decal.scatter", ["flores", "silvestres"], {"count": 5, "size": 0.075}, {"ramp": "petal_red"})
dec("flores_moradas", "Flores moradas sueltas", "decal.scatter", ["flores", "silvestres"], {"count": 5, "size": 0.05}, {"ramp": "petal_purple"})
dec("flores_blancas", "Margaritas sueltas", "decal.scatter", ["flores", "silvestres"], {"count": 6, "size": 0.045}, {"ramp": "petal_white"})
dec("setas", "Setas", "decal.scatter", ["setas", "bosque"], {"count": 3, "size": 0.09}, {"ramp": "cloth_red"})
dec("ceniza_dispersa", "Ceniza dispersa", "decal.scatter", ["ceniza", "quemado"], {"count": 10, "size": 0.07}, {"ramp": "ash"})
dec("conchas", "Conchas", "decal.scatter", ["conchas", "playa"], {"count": 5, "size": 0.08}, {"ramp": "shell"})
dec("huesos_sueltos", "Huesos sueltos", "decal.scatter", ["huesos"], {"count": 4, "size": 0.07}, {"ramp": "bones"})
dec("pezunas", "Pezuñas de animal", "decal.scatter", ["huellas", "animal"], {"count": 6, "size": 0.035}, {"ramp": "mud_print"})
dec("cristalitos", "Cristalitos", "decal.scatter", ["cristal", "mágico"], {"count": 6, "size": 0.05}, {"ramp": "crystal_blue"})


DROP = """losa_arenisca_gran losa_caliza losa_irregular_grande losa_verdosa adoquin_pequeno adoquin_arenisca adoquin_rojizo empedrado_nevado
ladrillo_grande ladrillo_menudo ladrillo_azul ladrillo_hollin ladrillo_cesta_fino tablas_corteza tablas_finas tablas_cortas tablas_largas tablas_negras
tablas_cubierta marmol_blanco_grande marmol_vetado_fino marmol_azul marmol_pequeno marmol_cuarteado azulejo_verde_blanco azulejo_rombos_rojos
azulejo_desfasado_verde azulejo_lisos_amarillo mosaico_moruno baldosa_ceramica_crema baldosa_ajedrez_pequena terracota_oscura terracota_pequena
templo_ajedrez_oscuro templo_runas_rojas rejilla_fina placas_bronce fabrica_ajedrez_gris fabrica_asfalto empedrado_oscuro empedrado_tierra
pasto_muy_alto pasto_chamuscado pasto_azul pasto_rojo pasto_corrupto_flores pasto_flores_turquesa barro_rojo arcilla_agrietada ceniza_brasas loess
tierra_guijarros_claros tierra_rodadas_suaves tierra_hojas_oscuras arena_playa_fina arena_dunas_suaves arena_dorada arena_oasis arena_conchas_oscuras
arena_algas nieve_rosa nieve_rodadas escarcha_suelo cueva_placas_pequenas grava_azulada grava_arenisca
agua_fuente_magica laguna_clara lava_pozo savia hielo_lago_nevado arada_fina arada_gruesa brotes_densos trigo_v lechugas
grieta_larga charco_helado hojas_pocas hojas_oscuras petalos_blancos humedad huellas_barro flores_blancas flores_moradas ceniza_dispersa cristalitos""".split()
KEEP_STATES = {"losa_gris_corte": "gastado musgo ruinas", "adoquin_comun": "gastado musgo ruinas", "ladrillo_soga": "gastado musgo ruinas",
 "tablas_claras": "gastado ruinas", "tablas_grises": "gastado musgo", "marmol_blanco": "gastado ruinas", "azulejo_azul_blanco": "gastado ruinas",
 "templo_antiguo_losas": "musgo ruinas", "empedrado_rustico": "musgo", "baldosa_ajedrez_marmol": "ruinas", "losa_cripta": "ruinas",
 "fabrica_hormigon": "gastado ruinas", "rejilla_hierro": "gastado", "terracota_cuadrada": "gastado", "ladrillo_rojo": "gastado"}
KEEP_IDS = {"t_flo_%s_%s" % (k, st) for k, v in KEEP_STATES.items() for st in v.split()}
def keep(e):
    i = e["id"]
    if i.split("_", 2)[2] in DROP: return False
    last = i.rsplit("_", 1)[-1]
    if last in ("gastado", "musgo", "ruinas") and i.startswith("t_flo_") and i not in KEEP_IDS and "/" not in i:
        base = i[: -len(last) - 1]
        if base.split("_", 2)[2] in KEEP_STATES or base.split("_", 2)[2] not in KEEP_STATES: return i in KEEP_IDS
    return True

# ------------------------------------------------------------ salida
def write():
    # limpia los json generados antes (solo carpetas de subcategoría que se generan)
    for folder, lst in ENTRIES.items():
        d = os.path.join(OUT, folder)
        os.makedirs(d, exist_ok=True)
    byfile = {f: [e for e in l if keep(e)] for f, l in ENTRIES.items()}
    global FINAL
    FINAL = byfile
    for folder, lst in byfile.items():
        path = os.path.join(OUT, folder + ".json")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            f.write("[\n" + ",\n".join(" " + json.dumps(e, ensure_ascii=False) for e in lst) + "\n]\n")
    n = sum(len(v) for v in byfile.values())
    print("entradas:", n)
    for k, v in sorted(byfile.items()): print(" ", k, len(v))
if __name__ == "__main__":
    write()
