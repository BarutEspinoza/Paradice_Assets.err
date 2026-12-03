from lib import *
PE = 'muros/paredes/construccion'
ST = {
 'nuevo':   ({}, {"age": [0.0, 0.12]}, "nuevo"),
 'gastado': ({"age": 0.5, "dirt": 0.45, "cracks": 0.15}, {"age": [0.35, 0.65], "dirt": [0.35, 0.55], "cracks": [0.1, 0.25]}, "gastado"),
 'musgoso': ({"moss": 0.4, "age": 0.3}, {"moss": [0.3, 0.55]}, "con musgo"),
 'ruinas':  ({"age": 0.7, "cracks": 0.7, "damage": 0.5, "moss": 0.15}, {"damage": [0.4, 0.65], "cracks": [0.5, 0.85]}, "en ruinas"),
 'quemado': ({"dirt": 0.95, "age": 0.35, "cracks": 0.25}, {"dirt": [0.85, 1.0]}, "quemado"),
}
def W(slug, label, rec, tags, params=None, st='nuevo', h=None, gen=None, wall=None, var=None, path=PE, suffix=None):
    sp, sv, sl = ST[st]
    p = dict(params or {}); p.update(sp)
    v = dict(var or {}); v.update(sv)
    eid = f"t_wal_{slug}_{st}"
    lab = f"{label} ({sl}{', ' + suffix if suffix else ''})"
    entry(path, eid, lab, rec, tags + [sl.replace('con ', '')], p or None, v or None, gen, wall, h)
def S(slug, label, rec, tags, states, params=None, h=None, gen=None, wall=None, var=None, path=PE):
    for st in states: W(slug, label, rec, tags, params, st, h, gen, wall, var, path)
ALL4 = ['nuevo', 'gastado', 'musgoso', 'ruinas']
ALL5 = ALL4 + ['quemado']
DARKCAP = {"cap": {"ramp": "slate", "tone": 0.72, "speckle": 0.1}}

# ---- castillo
S('castillo', 'Muro de castillo', 'wall.castle', ['castillo', 'piedra'], ALL5, {"cells": 4}, var={"cells": [3, 5]})
S('sillar_gris', 'Muro de sillería gris', 'wall.ashlar', ['castillo', 'sillería', 'piedra'], ALL4, {"ramp": "wall_stone", "n": 3}, var={"n": [2, 4]})
S('sillar_crema', 'Muro de sillería crema', 'wall.ashlar', ['castillo', 'sillería', 'piedra'], ['nuevo', 'gastado'], {"ramp": "cream", "n": 3})
S('castillo_alto', 'Muro de castillo alto', 'wall.castle', ['castillo', 'alto'], ['nuevo', 'ruinas'], h=3)
S('torre_sillar', 'Torre de sillería oscura', 'wall.ashlar', ['castillo', 'torre', 'sillería'], ['nuevo', 'musgoso'], {"ramp": "wall_dark", "n": 4}, h=3)
S('parapeto', 'Parapeto bajo de castillo', 'wall.castle', ['castillo', 'parapeto', 'bajo'], ['nuevo', 'gastado'], h=1)
S('castillo_ladrillo', 'Muro de castillo de ladrillo pardo', 'wall.castle', ['castillo', 'ladrillo'], ['nuevo', 'gastado', 'ruinas'], {"stone": "brick_brown"})
S('mamposteria', 'Muro de mampostería', 'wall.rubble', ['mampostería', 'piedra', 'rústico'], ALL4, {"ramp": "wall_stone", "n": 2}, var={"n": [2, 3]})
# ---- mazmorra
S('mazmorra', 'Muro de mazmorra', 'wall.dungeon', ['mazmorra', 'piedra'], ALL5)
S('mazmorra_pizarra', 'Muro de mazmorra de pizarra', 'wall.dungeon', ['mazmorra', 'pizarra'], ['nuevo', 'gastado'], {"stone": "slate"})
S('mazmorra_alta', 'Muro de mazmorra alto', 'wall.dungeon', ['mazmorra', 'alto'], ['nuevo'], h=3)
S('mazmorra_sillar', 'Muro de sillería de mazmorra', 'wall.ashlar', ['mazmorra', 'sillería'], ['nuevo', 'musgoso'], {"ramp": "wall_dark", "n": 3}, wall=DARKCAP)
# ---- templo
S('templo_arenisca', 'Muro de templo de arenisca', 'wall.temple', ['templo', 'arenisca'], ALL4, {"ramp": "sandstone", "n": 2}, var={"n": [2, 3]})
S('templo_crema', 'Muro de templo de piedra clara', 'wall.temple', ['templo', 'piedra clara'], ['nuevo', 'gastado'], {"ramp": "cream", "n": 2})
S('templo_alto', 'Muro de templo alto', 'wall.temple', ['templo', 'alto'], ['nuevo'], {"ramp": "sandstone", "n": 2}, h=3)
# ---- palacio
S('palacio_marmol', 'Muro de mármol', 'wall.marble', ['palacio', 'mármol'], ALL4, {"ramp": "marble", "n": 2}, var={"n": [1, 3]})
S('palacio_marmol_oscuro', 'Muro de mármol oscuro', 'wall.marble', ['palacio', 'mármol oscuro'], ['nuevo', 'gastado'], {"ramp": "marble_dark", "n": 2})
S('palacio_crema', 'Muro de palacio crema', 'wall.marble', ['palacio', 'crema'], ['nuevo'], {"ramp": "cream", "n": 3})
S('palacio_alto', 'Muro de palacio alto', 'wall.marble', ['palacio', 'alto'], ['nuevo'], {"ramp": "marble", "n": 2}, h=3)
S('balaustrada', 'Muro bajo de mármol blanco', 'wall.marble', ['palacio', 'bajo', 'terraza'], ['nuevo'], {"ramp": "paint_white", "n": 3}, h=1)
# ---- cabaña
S('cabana_troncos', 'Muro de troncos', 'wall.logs', ['cabaña', 'troncos', 'madera'], ALL5, {"ramp": "wood", "n": 4}, var={"n": [3, 5]})
S('cabana_troncos_claros', 'Muro de troncos claros', 'wall.logs', ['cabaña', 'troncos', 'madera'], ['nuevo'], {"ramp": "wood_light", "n": 4})
S('cabana_corteza', 'Muro de troncos oscuros', 'wall.logs', ['cabaña', 'troncos', 'madera'], ['nuevo'], {"ramp": "bark", "n": 3})
S('cabana_baja', 'Muro bajo de troncos', 'wall.logs', ['cabaña', 'bajo', 'madera'], ['nuevo'], {"ramp": "wood", "n": 3}, h=1)
S('cabana_alta', 'Muro alto de troncos', 'wall.logs', ['cabaña', 'alto', 'madera'], ['nuevo'], {"ramp": "wood", "n": 5}, h=3)
# ---- aldea: entramado
S('entramado', 'Muro de entramado', 'wall.timber_frame', ['aldea', 'entramado', 'yeso'], ALL4, {"ramp": "cream", "beam": "wood", "pat": "plain", "n": 1}, var={"n": [1, 2]})
S('entramado_rombos', 'Muro de entramado en rombos', 'wall.timber_frame', ['aldea', 'entramado', 'rombos'], ['nuevo', 'gastado'], {"ramp": "cream", "beam": "bark", "pat": "diamond", "n": 4}, gen={"grout": 0.07})
S('entramado_ocre', 'Muro de entramado ocre', 'wall.timber_frame', ['aldea', 'entramado', 'ocre'], ['nuevo'], {"ramp": "sandstone", "beam": "bark", "pat": "plain", "n": 1})
S('entramado_amarillo', 'Muro de entramado amarillo', 'wall.timber_frame', ['aldea', 'entramado', 'amarillo'], ['nuevo'], {"ramp": "paint_yellow", "beam": "wood", "pat": "plain", "n": 1})
S('entramado_bajo', 'Muro bajo de entramado', 'wall.timber_frame', ['aldea', 'entramado', 'bajo'], ['nuevo'], {"ramp": "cream", "beam": "wood", "n": 1}, h=1)
S('entramado_quemado', 'Muro de entramado', 'wall.timber_frame', ['aldea', 'entramado'], ['quemado'], {"ramp": "cream", "beam": "bark", "n": 1})
# ---- adobe y enlucido
S('adobe', 'Muro de adobe', 'wall.adobe', ['adobe', 'desierto', 'aldea'], ['nuevo', 'gastado', 'ruinas'], {"ramp": "sandstone", "n": 3}, var={"n": [2, 4]})
S('adobe_arena', 'Muro de adobe claro', 'wall.adobe', ['adobe', 'desierto'], ['nuevo'], {"ramp": "sand", "n": 3})
S('adobe_tierra', 'Muro de adobe de tierra', 'wall.adobe', ['adobe', 'barro'], ['nuevo'], {"ramp": "earth", "n": 3})
S('adobe_barro', 'Muro de barro', 'wall.adobe', ['adobe', 'barro'], ['nuevo'], {"ramp": "mud", "n": 2})
S('adobe_alto', 'Muro de adobe alto', 'wall.adobe', ['adobe', 'alto'], ['nuevo'], {"ramp": "sandstone", "n": 3}, h=3)
S('enlucido', 'Muro enlucido', 'wall.stucco', ['casa', 'yeso', 'enlucido'], ALL4, {"ramp": "cream"})
S('enlucido_blanco', 'Muro encalado', 'wall.stucco', ['casa', 'cal', 'blanco'], ['nuevo'], {"ramp": "paint_white"})
S('enlucido_amarillo', 'Muro enlucido amarillo', 'wall.stucco', ['casa', 'yeso', 'amarillo'], ['nuevo'], {"ramp": "paint_yellow"})
S('enlucido_turquesa', 'Muro enlucido turquesa', 'wall.stucco', ['casa', 'yeso', 'turquesa'], ['nuevo'], {"ramp": "cloth_teal"})
# ---- granero y listones
S('granero_rojo', 'Muro de granero rojo', 'wall.boards', ['granero', 'tablas', 'granja'], ['nuevo', 'gastado', 'musgoso', 'ruinas'], {"ramp": "brick", "gap": "brick_brown", "n": 5}, var={"n": [4, 6]})
S('granero_madera', 'Muro de tablas de madera', 'wall.boards', ['granero', 'tablas', 'madera'], ['nuevo', 'gastado'], {"ramp": "wood_light", "gap": "wood", "n": 5})
S('granero_oscuro', 'Muro de tablas oscuras', 'wall.boards', ['granero', 'tablas', 'madera'], ['nuevo', 'quemado'], {"ramp": "bark", "gap": "bark", "n": 4})
S('tablas_blancas', 'Muro de tablas blancas', 'wall.boards', ['granja', 'tablas', 'blanco'], ['nuevo'], {"ramp": "paint_white", "gap": "wood", "n": 5})
S('listones', 'Muro de listones', 'wall.siding', ['casa', 'listones', 'madera'], ['nuevo', 'gastado'], {"ramp": "wood_light", "gap": "wood", "n": 4})
S('listones_blancos', 'Muro de listones blancos', 'wall.siding', ['casa', 'listones', 'blanco'], ['nuevo'], {"ramp": "paint_white", "gap": "wall_stone", "n": 4})
S('listones_azules', 'Muro de listones azules', 'wall.siding', ['casa', 'listones', 'azul'], ['nuevo'], {"ramp": "cloth_blue", "gap": "wood", "n": 4})
S('listones_verdes', 'Muro de listones verdes', 'wall.siding', ['casa', 'listones', 'verde'], ['nuevo'], {"ramp": "cloth_green", "gap": "wood", "n": 4})
# ---- ladrillo
S('ladrillo_rojo', 'Muro de ladrillo rojo', 'wall.brick_bond', ['ladrillo', 'casa', 'ciudad'], ALL5, {"ramp": "brick", "n": 4, "bond": "running"}, var={"n": [3, 5]})
S('ladrillo_flamenco', 'Muro de ladrillo flamenco', 'wall.brick_bond', ['ladrillo', 'aparejo'], ['nuevo'], {"ramp": "brick", "n": 4, "bond": "flemish"})
S('ladrillo_pila', 'Muro de ladrillo a pila', 'wall.brick_bond', ['ladrillo', 'aparejo'], ['nuevo'], {"ramp": "brick", "n": 5, "bond": "stack"})
S('ladrillo_pardo', 'Muro de ladrillo pardo', 'wall.brick_bond', ['ladrillo', 'pardo'], ['nuevo', 'gastado'], {"ramp": "brick_brown", "n": 4, "bond": "running"})
S('ladrillo_blanco', 'Muro de ladrillo pintado de blanco', 'wall.brick_bond', ['ladrillo', 'pintado', 'blanco', 'moderno'], ['nuevo', 'gastado'], {"ramp": "paint_white", "n": 4, "bond": "running"})
S('ladrillo_amarillo', 'Muro de ladrillo pintado de amarillo', 'wall.brick_bond', ['ladrillo', 'pintado', 'amarillo'], ['nuevo'], {"ramp": "paint_yellow", "n": 4, "bond": "running"})
S('ladrillo_bajo', 'Muro bajo de ladrillo', 'wall.brick_bond', ['ladrillo', 'bajo'], ['nuevo'], {"ramp": "brick", "n": 4}, h=1)
S('ladrillo_alto', 'Muro alto de ladrillo', 'wall.brick_bond', ['ladrillo', 'alto', 'fábrica'], ['nuevo'], {"ramp": "brick", "n": 5}, h=3)
# ---- piedra de río, arenisca, piedra seca
S('rio', 'Muro de piedra de río', 'wall.river_stone', ['piedra de río', 'rústico'], ['nuevo', 'musgoso', 'ruinas'], {"ramp": "cobble", "n": 2}, var={"n": [2, 3]})
S('rio_gris', 'Muro de cantos grises', 'wall.river_stone', ['piedra de río', 'rústico'], ['nuevo'], {"ramp": "flag", "n": 2})
S('rio_arena', 'Muro de cantos de arenisca', 'wall.river_stone', ['piedra de río', 'desierto'], ['nuevo'], {"ramp": "sandstone", "n": 2})
S('arenisca', 'Muro de arenisca', 'wall.sandstone', ['arenisca', 'desierto'], ['nuevo', 'gastado', 'ruinas'])
S('sillar_arenisca', 'Muro de sillería de arenisca', 'wall.ashlar', ['arenisca', 'desierto', 'sillería'], ['nuevo', 'gastado'], {"ramp": "sandstone", "n": 3})
S('piedra_seca', 'Muro de piedra seca', 'wall.dry_stone', ['piedra seca', 'rústico', 'bancal'], ['nuevo', 'musgoso'], {"ramp": "flag", "n": 3})
S('piedra_seca_arenisca', 'Muro de piedra seca de arenisca', 'wall.dry_stone', ['piedra seca', 'desierto'], ['nuevo'], {"ramp": "sandstone", "n": 3})
# ---- hielo
S('hielo', 'Muro de hielo', 'wall.ice', ['hielo', 'nieve'], ['nuevo', 'gastado'], {"ramp": "ice"})
S('hielo_alto', 'Muro alto de hielo', 'wall.ice', ['hielo', 'alto'], ['nuevo'], {"ramp": "ice"}, h=3)
S('hielo_profundo', 'Muro de hielo azul oscuro', 'wall.ice', ['hielo', 'glaciar'], ['nuevo'], {"ramp": "water_deep"})
S('bloques_nieve', 'Muro de bloques de nieve', 'wall.snow_block', ['nieve', 'iglú'], ['nuevo', 'gastado'], {"ramp": "snow", "n": 3})
# ---- cueva y mina
S('cueva', 'Muro de roca de cueva', 'wall.cave', ['cueva', 'roca'], ['nuevo', 'musgoso'], {"ramp": "cave_rock", "n": 3}, var={"n": [2, 4]})
S('cueva_pizarra', 'Muro de cueva de pizarra', 'wall.cave', ['cueva', 'pizarra'], ['nuevo'], {"ramp": "slate", "n": 3})
S('cueva_tierra', 'Muro de cueva de tierra', 'wall.cave', ['cueva', 'tierra'], ['nuevo'], {"ramp": "earth", "n": 3})
S('cueva_alta', 'Muro alto de cueva', 'wall.cave', ['cueva', 'alto'], ['nuevo'], {"ramp": "cave_rock", "n": 4}, h=3)
S('mina', 'Muro de mina apuntalada', 'wall.mine_shored', ['mina', 'madera', 'roca'], ['nuevo', 'gastado', 'musgoso', 'ruinas'], {"ramp": "cave_rock", "n": 3})
S('mina_tierra', 'Muro de mina de tierra', 'wall.mine_shored', ['mina', 'tierra'], ['nuevo'], {"ramp": "earth", "n": 3})
S('mina_pizarra', 'Muro de mina de pizarra', 'wall.mine_shored', ['mina', 'pizarra'], ['nuevo'], {"ramp": "slate", "n": 3})
# ---- fábrica y moderno
S('chapa', 'Muro de chapa ondulada', 'wall.corrugated', ['fábrica', 'chapa', 'industrial'], ['nuevo', 'gastado', 'ruinas'], {"ramp": "metal", "gap": "iron", "n": 6})
S('chapa_verde', 'Muro de chapa verde', 'wall.corrugated', ['fábrica', 'chapa', 'verde'], ['nuevo'], {"ramp": "cloth_green", "gap": "iron", "n": 6})
S('chapa_azul', 'Muro de chapa azul', 'wall.corrugated', ['fábrica', 'chapa', 'azul'], ['nuevo'], {"ramp": "cloth_blue", "gap": "iron", "n": 6})
S('chapa_roja', 'Muro de chapa roja', 'wall.corrugated', ['fábrica', 'chapa', 'rojo'], ['nuevo'], {"ramp": "brick", "gap": "iron", "n": 5})
S('paneles', 'Muro de paneles metálicos', 'wall.panels', ['fábrica', 'paneles', 'metal'], ['nuevo', 'gastado'], {"ramp": "iron", "pat": "plain", "n": 2})
S('paneles_tresbolillo', 'Muro de placas a tresbolillo', 'wall.panels', ['fábrica', 'paneles', 'metal'], ['nuevo'], {"ramp": "slate", "pat": "offset", "n": 2})
S('paneles_damero', 'Muro de paneles de damero', 'wall.panels', ['fábrica', 'paneles', 'metal'], ['nuevo'], {"ramp": "metal", "pat": "checker", "n": 2})
S('hormigon', 'Muro de hormigón', 'wall.modern', ['moderno', 'hormigón', 'ciudad'], ['nuevo', 'gastado', 'musgoso'])
S('hormigon_crema', 'Muro de hormigón claro', 'wall.modern', ['moderno', 'hormigón'], ['nuevo'], {"ramp": "cream"})
S('hormigon_alto', 'Muro alto de hormigón', 'wall.modern', ['moderno', 'hormigón', 'alto'], ['nuevo'], h=3)
S('vidrio', 'Muro cortina de vidrio', 'wall.glass', ['moderno', 'vidrio', 'oficina'], ['nuevo', 'gastado'], {"ramp": "glass", "n": 2})
S('vidrio_azul', 'Muro cortina de vidrio azul', 'wall.glass', ['moderno', 'vidrio', 'azul'], ['nuevo'], {"ramp": "water", "n": 2})
S('vidrio_alto', 'Muro cortina de vidrio alto', 'wall.glass', ['moderno', 'vidrio', 'alto'], ['nuevo'], {"ramp": "cloth_teal", "n": 3}, h=3)
# ---- mágico y élfico
S('cristal', 'Muro de cristal violeta', 'wall.crystal', ['mágico', 'cristal'], ['nuevo', 'ruinas'], {"ramp": "cloth_purple", "edge": "marble_dark", "n": 4})
S('cristal_turquesa', 'Muro de cristal turquesa', 'wall.crystal', ['mágico', 'cristal'], ['nuevo'], {"ramp": "cloth_teal", "edge": "slate", "n": 4})
S('cristal_hielo', 'Muro de cristal de hielo', 'wall.crystal', ['mágico', 'cristal', 'hielo'], ['nuevo'], {"ramp": "glass", "edge": "cloth_teal", "n": 4})
S('cristal_alto', 'Muro alto de cristal', 'wall.crystal', ['mágico', 'cristal', 'alto'], ['nuevo'], {"ramp": "cloth_blue", "edge": "marble_dark", "n": 4}, h=3)
S('vivo', 'Muro vivo élfico', 'wall.living', ['élfico', 'vegetal', 'bosque'], ['nuevo', 'gastado'], {"ramp": "leaf_green", "n": 5}, var={"n": [4, 6]})
S('vivo_oscuro', 'Muro vivo de follaje oscuro', 'wall.living', ['élfico', 'vegetal', 'bosque'], ['nuevo'], {"ramp": "leaf_dark", "n": 5})
S('vivo_otonal', 'Muro vivo otoñal', 'wall.living', ['élfico', 'vegetal', 'otoño'], ['nuevo'], {"ramp": "leaf_autumn", "n": 5})
S('elfico_marmol', 'Muro élfico de piedra clara', 'wall.marble', ['élfico', 'piedra clara'], ['nuevo'], {"ramp": "cream", "n": 2}, wall={"cornice": {"ramp": "leaf_green"}, "trim": {"ramp": "moss"}})
