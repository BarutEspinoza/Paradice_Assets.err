#!/usr/bin/env python3
"""Biomas nuevos y parche de los 10 existentes para usar entradas de tile."""
import json, os
CAT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
def A(style, trim, trim2="shadow", noise=0.06): return {"style": style, "trim_ramp": trim, "trim2_ramp": trim2, "noise": noise}
def T(src, auto=None, over=None, **kw):
    d = {("entry" if src.startswith("t_") or src.startswith("camino.") else "recipe"): src}
    if auto: d["autotile"] = auto
    if over: d["over"] = over
    d.update(kw)
    return d
def W(recipe, rubble="rubble.stone", height=2, door="door_wood", window="window_square", window2=None, torch="torch", **kw):
    return dict({"recipe": recipe, "height": height, "rubble": rubble, "features": {"door": door, "window": window, "window2": window2 or window, "torch": torch, "banner": "banner", "pillar": "pillar"}}, **kw)
def R(src="rock.boulder", rubble="rubble.stone", **kw):
    d = T(src); d["rubble"] = rubble; d.update(kw); return d

NEW = {}
DRY = {"musgoso": {"weathering": {"moss": 0.12}}, "ruinas": {"weathering": {"moss": 0.06}, "rubble": 0.5}, "gastado": {"weathering": {"moss": 0.0}}}
def B(id, label, tags, desc, tiles, cats, ptags, density=0.1, states=None):
    b = {"id": id, "label_es": label, "tags": tags, "description": desc, "tiles": tiles,
         "props": {"categories": cats, "tags": ptags, "density": density}}
    if states: b["states"] = states
    NEW[id] = b

B("granja", "Granja", ["rural", "cultivo", "exterior"], "Campos arados, camino de carreta, granero de tablas y estanque.",
  {"floor": T("floor.grass_flowers"),
   "floor_alt": T("floor.farmland", A("grass", "grass"), "floor"),
   "floor_in": T("t_int_planks_barn"),
   "path": T("t_road_dirt_cart_ruts", A("grass", "grass"), "floor"),
   "water": T("liquid.water", A("shore", "foam", "sand"), "floor"),
   "edge": T("floor.farmland_wheat", A("grass", "grass"), "floor"),
   "wall": W("wall.boards"),
   "rock": R()},
  ["naturaleza", "contenedores", "herramientas", "vehiculos", "mobiliario"], ["granja", "rural", "cultivo", "madera"], 0.1)

B("puerto", "Puerto y muelle", ["costero", "madera", "exterior"], "Muelles de tablas mojadas sobre adoquín oscuro, almacenes y mar.",
  {"floor": T("t_road_cobble_std"),
   "floor_alt": T("t_road_gravel_slate", A("dark", "wall_dark", "shadow"), "floor"),
   "floor_in": T("t_int_planks_tavern"),
   "path": T("t_road_planks_path_wet", A("dark", "bark", "shadow"), "floor"),
   "water": T("liquid.water_deep", A("shore", "foam", "slate"), "floor"),
   "wall": W("wall.brick", rubble="rubble.brick"),
   "rock": R("rock.boulder")},
  ["vehiculos", "contenedores", "herramientas", "iluminacion", "decoracion"], ["puerto", "barco", "mar", "madera"], 0.1, {"musgoso": {"weathering": {"moss": 0.4}}, "ruinas": {"weathering": {"moss": 0.2}, "rubble": 0.45}})

B("playa", "Playa", ["costero", "arena", "exterior"], "Arena clara, paseo de tablas, chozas de madera y oleaje.",
  {"floor": T("t_road_sand_path"),
   "floor_alt": T("t_road_sand_dunes", A("grass", "sand"), "floor"),
   "floor_in": T("t_int_planks_pale"),
   "path": T("t_road_planks_path_h", A("curb", "wood", "shadow"), "floor"),
   "water": T("liquid.water", A("shore", "foam", "sand"), "floor"),
   "wall": W("wall.boards", rubble="rubble.sand"),
   "rock": R("rock.sandstone", "rubble.sand")},
  ["naturaleza", "decoracion", "vehiculos", "consumibles"], ["playa", "costero", "arena", "mar"], 0.08, DRY)

B("selva", "Selva", ["tropical", "bosque", "exterior"], "Suelo oscuro de humus, barro, charcas verdes y chozas de troncos.",
  {"floor": T("floor.grass", params={"ramp": "grass_dark", "tufts": 22}),
   "floor_alt": T("floor.mud", A("grass", "grass_dark"), "floor"),
   "floor_in": T("t_int_planks_dark"),
   "path": T("t_road_dirt_humus", A("grass", "grass_dark"), "floor"),
   "water": T("liquid.water_swamp", A("shore", "water_swamp", "grass_dark"), "floor"),
   "wall": W("wall.logs", rubble="rubble.stone"),
   "rock": R("t_rock_boulder_mossy")},
  ["naturaleza", "iluminacion", "decoracion"], ["selva", "tropical", "hierbas", "bosque", "hongos"], 0.16)

B("volcan", "Volcán", ["fuego", "roca", "subterráneo"], "Escoria negra, coladas de lava y rocas volcánicas.",
  {"floor": T("t_rock_scoria"),
   "floor_alt": T("t_rock_obsidian", A("dark", "wall_dark", "shadow"), "floor"),
   "floor_in": T("t_int_dungeon_dark"),
   "path": T("t_road_roman_basalt", A("dark", "slate", "shadow"), "floor"),
   "water": T("liquid.lava", A("dark", "lava_crust", "shadow"), "floor"),
   "wall": W("wall.cave", torch="torch_lit"),
   "rock": R("t_rock_boulder_dark", "rubble.stone")},
  ["naturaleza", "iluminacion", "herramientas"], ["volcán", "lava", "roca", "fuego"], 0.07, DRY)

B("templo_antiguo", "Templo antiguo", ["antiguo", "piedra", "arenisca"], "Calzada de losas claras, patio de arena y muros de templo.",
  {"floor": T("floor.sand"),
   "floor_alt": T("t_road_gravel_pale", A("grass", "sand"), "floor"),
   "floor_in": T("t_int_temple_sandstone"),
   "path": T("t_road_roman_pale", A("curb", "sandstone", "shadow"), "floor"),
   "water": T("liquid.water", A("shore", "foam", "sand"), "floor"),
   "wall": W("wall.temple", rubble="rubble.sand", door="arch_open", window="window_arched", torch="torch_lit"),
   "rock": R("rock.sandstone", "rubble.sand")},
  ["decoracion", "iluminacion", "naturaleza", "contenedores"], ["templo", "antiguo", "ruinas", "piedra"], 0.08,
  {"musgoso": {"weathering": {"moss": 0.12}}, "gastado": {"weathering": {"moss": 0.0}}, "ruinas": {"weathering": {"cracks": 0.9, "moss": 0.06}, "rubble": 0.55}})

B("cementerio", "Cementerio", ["oscuro", "piedra", "exterior"], "Hierba mustia, tumbas, senda de pizarra y verja de hierro.",
  {"floor": T("floor.grass_dry", params={"ramp": "grass_dark", "mottle": 0.45, "tufts": 6}),
   "floor_alt": T("floor.dirt", A("grass", "grass_dark"), "floor"),
   "floor_in": T("t_int_temple_slate"),
   "path": T("t_road_gravel_slate", A("grass", "grass_dark"), "floor"),
   "water": T("liquid.water_swamp", A("shore", "water_swamp", "grass_dark"), "floor"),
   "wall": W("wall.iron_fence", door="gate", window="window_barred", torch="torch"),
   "rock": R("rock.boulder")},
  ["decoracion", "iluminacion", "naturaleza"], ["cementerio", "tumba", "oscuro", "piedra"], 0.1)

B("pueblo_medieval", "Pueblo medieval", ["medieval", "ciudad", "exterior"], "Calles empedradas, casas de entramado y plaza de piedra.",
  {"floor": T("floor.grass"),
   "floor_alt": T("t_road_dirt_path", A("grass", "grass"), "floor"),
   "floor_in": T("t_int_tavern_flag"),
   "path": T("t_road_cobble_irregular", A("curb", "wall_stone", "shadow"), "floor"),
   "water": T("liquid.water", A("shore", "foam", "sand"), "floor"),
   "edge": T("t_road_cobble_std", A("curb", "cobble", "shadow"), "floor"),
   "wall": W("wall.timber_frame", window="window_square", torch="torch"),
   "rock": R()},
  ["mobiliario", "iluminacion", "contenedores", "vehiculos", "decoracion"], ["medieval", "ciudad", "madera", "aldea"], 0.12)

B("palacio", "Palacio", ["lujo", "interior", "mármol"], "Salones de mármol y parqué, alfombras reales y jardín con fuentes.",
  {"floor": T("t_int_marble_big"),
   "floor_alt": T("floor.grass", A("curb", "marble", "shadow"), "floor"),
   "floor_in": T("t_int_parquet_mansion"),
   "path": T("t_int_rug_castle_runner", A("curb", "gold", "shadow"), "floor"),
   "water": T("liquid.water", A("curb", "marble", "shadow"), "floor"),
   "edge": T("t_int_marble_black", A("curb", "marble_dark", "shadow"), "floor"),
   "wall": W("wall.marble", door="arch_open", window="window_stained", torch="torch_lit"),
   "rock": R("rock.boulder")},
  ["mobiliario", "iluminacion", "decoracion", "contenedores"], ["palacio", "lujo", "oro", "mármol", "medieval"], 0.12,
  {"musgoso": {"weathering": {"moss": 0.25}}, "ruinas": {"weathering": {"moss": 0.1, "cracks": 0.4, "damage": 0.08, "age": 0.5, "dirt": 0.35}, "rubble": 0.45}})

B("catacumbas", "Catacumbas", ["subterráneo", "oscuro", "piedra"], "Pasillos de piedra agrietada, celdas de ladrillo y aguas estancadas.",
  {"floor": T("t_int_dungeon_dark"),
   "floor_alt": T("t_int_dungeon_slabs", A("dark", "wall_dark", "shadow"), "floor"),
   "floor_in": T("t_int_cell_bricks"),
   "path": T("t_int_cell_stone_dirty", A("dark", "slate", "shadow"), "floor"),
   "water": T("liquid.water_swamp", A("shore", "water_swamp", "slate"), "floor"),
   "wall": W("wall.dungeon", torch="torch_lit", door="door_iron", window="window_barred"),
   "rock": R("rock.cave")},
  ["decoracion", "iluminacion", "contenedores"], ["catacumbas", "cementerio", "oscuro", "piedra"], 0.08)

B("mina_profunda", "Mina profunda", ["subterráneo", "roca", "madera"], "Roca desnuda, vetas de mena, entibado de madera y vías.",
  {"floor": T("floor.cave"),
   "floor_alt": T("t_rock_dirt_s0", A("dark", "wall_dark", "shadow"), "floor"),
   "floor_in": T("t_int_planks_dark"),
   "path": T("t_road_planks_path_dark", A("dark", "shadow", "shadow"), "floor"),
   "water": T("liquid.water_deep", A("shore", "water", "slate"), "floor"),
   "edge": T("t_rock_ore_gold", A("dark", "wall_dark", "shadow"), "floor"),
   "wall": W("wall.mine_shored", door="arch_open", window="window_barred", torch="torch_lit"),
   "rock": R("t_rock_boulder_cave")},
  ["herramientas", "iluminacion", "contenedores", "naturaleza"], ["mina", "roca", "madera", "mena"], 0.1)

B("ciudad_industrial", "Ciudad industrial", ["moderno", "industrial", "urbano"], "Hormigón, chapas de acero, calles de asfalto gastado y naves.",
  {"floor": T("t_urb_lot_concrete"),
   "floor_alt": T("t_urb_lot_gravel", A("curb", "concrete", "shadow"), "floor"),
   "floor_in": T("t_urb_ind_steel_plate"),
   "path": T("t_urb_road_center_h", A("curb", "concrete", "shadow"), "floor"),
   "water": T("liquid.water_swamp", A("curb", "concrete", "shadow"), "floor"),
   "wall": W("wall.corrugated", rubble="rubble.brick", door="door_iron", window="window_barred", torch="torch"),
   "rock": R("rock.boulder")},
  ["vehiculos", "herramientas", "contenedores", "decoracion", "iluminacion"], ["industrial", "moderno", "urbano", "metal"], 0.1, DRY)

B("campo_batalla", "Campo de batalla en ruinas", ["guerra", "ruinas", "exterior"], "Hierba pisoteada, barro, empalizadas rotas y escombros.",
  {"floor": T("floor.grass_dry"),
   "floor_alt": T("floor.mud", A("grass", "grass_dry"), "floor"),
   "floor_in": T("t_int_planks_rotten"),
   "path": T("t_road_dirt_cart_ruts_wet", A("grass", "grass_dry"), "floor"),
   "water": T("liquid.water_swamp", A("shore", "water_swamp", "mud"), "floor"),
   "wall": W("wall.palisade", rubble="rubble.stone", door="gate", torch="torch"),
   "rock": R("t_rock_rubble_big")},
  ["armas", "decoracion", "vehiculos", "naturaleza", "contenedores"], ["batalla", "guerra", "ruinas", "medieval"], 0.12,
  {"gastado": {"weathering": {"cracks": 0.3}}, "ruinas": {"rubble": 0.8, "broken": 1.0}})

B("bosque_encantado", "Bosque encantado", ["fantasía", "bosque", "exterior"], "Hojas oscuras, hierba profunda, setos vivos y aguas mágicas.",
  {"floor": T("floor.grass", params={"ramp": "grass_dark", "tufts": 20, "flowers": 3}),
   "floor_alt": T("t_road_leaves_dark_enchanted", A("grass", "grass_dark"), "floor"),
   "floor_in": T("t_int_planks_dark"),
   "path": T("t_road_leaves_autumn", A("grass", "grass_dark"), "floor"),
   "water": T("liquid.water_deep", A("shore", "water", "grass_dark"), "floor"),
   "wall": W("wall.living", torch="torch"),
   "rock": R("t_rock_boulder_mossy")},
  ["naturaleza", "iluminacion", "decoracion"], ["bosque", "fantasía", "hongos", "flores", "magia"], 0.16)

B("tundra", "Tundra", ["frío", "nieve", "exterior"], "Nieve profunda, senda pisada, hielo y bloques de nieve.",
  {"floor": T("t_road_snow_deep"),
   "floor_alt": T("t_road_snow_ice_path", A("grass", "snow"), "floor"),
   "floor_in": T("t_int_planks_pale"),
   "path": T("t_road_dirt_pebbly", A("grass", "snow"), "floor"),
   "water": T("liquid.ice", A("shore", "foam", "snow"), "floor"),
   "wall": W("wall.snow_block", rubble="rubble.stone", torch="torch"),
   "rock": R("t_rock_boulder_ice", "rubble.stone")},
  ["naturaleza", "iluminacion", "herramientas", "mobiliario"], ["tundra", "nieve", "invierno", "hielo"], 0.08, DRY)

B("canon_desertico", "Cañón desértico", ["desierto", "roca", "exterior"], "Arena roja, tierra reseca, acantilados de arenisca y charcas.",
  {"floor": T("t_road_sand_red"),
   "floor_alt": T("t_road_dirt_red_dry", A("grass", "sandstone"), "floor"),
   "floor_in": T("t_int_temple_sandstone"),
   "path": T("t_road_cobble_sandstone", A("curb", "sandstone", "shadow"), "floor"),
   "water": T("liquid.water", A("shore", "foam", "sand"), "floor"),
   "wall": W("wall.cliff_sand", height=2, door="arch_open", window="window_arched"),
   "rock": R("t_rock_boulder_sand", "rubble.sand")},
  ["naturaleza", "decoracion", "vehiculos"], ["desierto", "cañón", "arena", "roca"], 0.08, DRY)

B("pueblo_pesquero", "Pueblo pesquero", ["costero", "madera", "exterior"], "Casas de tablones, pasarelas mojadas, redes y barcas.",
  {"floor": T("floor.grass_dry"),
   "floor_alt": T("floor.sand", A("grass", "sand"), "floor"),
   "floor_in": T("t_int_planks_h"),
   "path": T("t_road_planks_path_wet", A("grass", "grass_dry"), "floor"),
   "water": T("liquid.water", A("shore", "foam", "sand"), "floor"),
   "wall": W("wall.cabin"),
   "rock": R()},
  ["vehiculos", "contenedores", "herramientas", "mobiliario", "decoracion"], ["pescador", "costero", "mar", "madera", "aldea"], 0.12)

B("laboratorio_fabrica", "Laboratorio y fábrica", ["moderno", "interior", "industrial"], "Suelos de laboratorio, planchas de acero, paneles y líquido tóxico.",
  {"floor": T("t_int_lab_white"),
   "floor_alt": T("t_int_lab_steel", A("curb", "metal", "shadow"), "floor"),
   "floor_in": T("t_int_lab_green"),
   "path": T("t_urb_ind_steel_plate", A("curb", "iron", "shadow"), "floor"),
   "water": T("liquid.water_swamp", A("curb", "metal", "shadow"), "floor"),
   "wall": W("wall.panels", door="door_iron", window="window_square", torch="torch"),
   "rock": R("rock.cave")},
  ["mobiliario", "iluminacion", "herramientas", "contenedores"], ["laboratorio", "moderno", "industrial", "metal"], 0.1, DRY)

B("jardin_palaciego", "Jardín de palacio", ["lujo", "jardín", "exterior"], "Senderos de grava clara, setos y fuentes junto a muros de mármol.",
  {"floor": T("floor.grass_flowers"),
   "floor_alt": T("t_road_gravel_pale", A("grass", "grass"), "floor"),
   "floor_in": T("t_int_marble_big"),
   "path": T("t_road_roman_pale", A("curb", "cream", "shadow"), "floor"),
   "water": T("liquid.water", A("curb", "cream", "shadow"), "floor"),
   "wall": W("wall.hedge", door="gate", window="window_square", torch="torch"),
   "rock": R()},
  ["naturaleza", "decoracion", "iluminacion", "mobiliario"], ["jardín", "lujo", "flores", "palacio"], 0.12)

# ---- parche de los biomas existentes
PATCH = {
 "aldea": {"path": "t_road_dirt_cart_ruts", "floor_in": "t_int_planks_h"},
 "bosque": {"path": "t_road_leaves_green"},
 "castillo": {"path": "t_road_roman_slabs", "floor_in": "t_int_temple_cream"},
 "ciudad_moderna": {"path": "t_urb_road_center_h", "floor_in": "t_int_office_checker", "floor": "t_urb_sidewalk_plain"},
 "cueva": {"floor_alt": "t_rock_dirt_s0"},
 "desierto": {"floor_alt": "t_road_dirt_red_dry", "path": "t_road_cobble_sandstone"},
 "mazmorra": {"floor_in": "t_int_dungeon_slabs", "path": "t_int_dungeon_cracked"},
 "mina": {"floor_in": "t_int_planks_dark", "path": "t_road_planks_path_dark"},
 "nieve": {"path": "t_road_snow_packed"},
 "pantano": {"path": "t_road_planks_path_rotten", "floor_in": "t_int_planks_rotten"},
}
def main():
    for id, b in NEW.items():
        with open(os.path.join(CAT, 'biomes', id + '.json'), 'w') as f:
            json.dump(b, f, ensure_ascii=False, indent=1); f.write('\n')
    for id, roles in PATCH.items():
        p = os.path.join(CAT, 'biomes', id + '.json')
        b = json.load(open(p))
        for role, ent in roles.items():
            t = b["tiles"].get(role)
            if t is None: continue
            t.pop("recipe", None); t.pop("params", None)
            nt = {"entry": ent}
            nt.update({k: v for k, v in t.items() if k != "entry"})
            b["tiles"][role] = nt
        with open(p, 'w') as f:
            json.dump(b, f, ensure_ascii=False, indent=1); f.write('\n')
if __name__ == '__main__': main()
