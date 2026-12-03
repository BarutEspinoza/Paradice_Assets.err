from lib import *
from entries_muros import ST
PA = 'elevacion/acantilados/acantilados'
PS = 'elevacion/escaleras/escaleras'
PB = 'elevacion/puentes/puentes'
def C(slug, label, rec, tags, params, h=1, st='nuevo', var=None, wall=None, gen=None):
    sp, sv, sl = ST[st]
    p = dict(params); p.update(sp)
    v = dict(var or {}); v.update(sv)
    entry(PA, f"t_elev_cliff_{slug}" + ('' if st == 'nuevo' else f"_{st}"), label + ('' if st == 'nuevo' else f" ({sl})"), rec,
          tags + ['acantilado', 'elevación'] + ([sl.replace('con ', '')] if st != 'nuevo' else []), p, v or None, gen, wall, h)
V3 = {"layers": [3, 4], "blocks": [2, 4]}
# tierra con pasto
C('tierra_h1', 'Acantilado de tierra con pasto', 'wall.cliff_earth', ['tierra', 'pasto'], {"ramp": "earth", "layers": 3, "blocks": 3}, 1, var=V3)
C('tierra_h2', 'Acantilado alto de tierra con pasto', 'wall.cliff_earth', ['tierra', 'pasto', 'alto'], {"ramp": "earth", "layers": 4, "blocks": 3}, 2, var=V3)
C('tierra_h3', 'Barranco de tierra con pasto', 'wall.cliff_earth', ['tierra', 'pasto', 'barranco'], {"ramp": "earth", "layers": 5, "blocks": 4}, 3)
C('tierra_h1', 'Acantilado de tierra con pasto', 'wall.cliff_earth', ['tierra', 'pasto'], {"ramp": "earth", "layers": 3, "blocks": 3}, 1, st='musgoso')
C('arenisca_pasto', 'Acantilado de arenisca con pasto', 'wall.cliff_earth', ['arenisca', 'pasto'], {"ramp": "sandstone", "layers": 3, "blocks": 3}, 1)
C('barro_pasto', 'Talud de barro con pasto', 'wall.cliff_earth', ['barro', 'pasto'], {"ramp": "mud", "layers": 2, "blocks": 4}, 1)
# roca con tapa de grava
C('roca_pizarra', 'Acantilado de pizarra con grava', 'wall.cliff_stone', ['roca', 'pizarra', 'grava'], {"ramp": "slate", "layers": 3, "blocks": 3}, 2, var=V3)
C('roca_cueva', 'Acantilado de roca oscura con grava', 'wall.cliff_stone', ['roca', 'grava'], {"ramp": "cave_rock", "layers": 3, "blocks": 3}, 2)
C('roca_gris', 'Acantilado de roca gris con grava', 'wall.cliff_stone', ['roca', 'grava', 'montaña'], {"ramp": "wall_stone", "layers": 4, "blocks": 3}, 2)
C('roca_alta', 'Acantilado muy alto de pizarra', 'wall.cliff_stone', ['roca', 'montaña', 'alto'], {"ramp": "slate", "layers": 5, "blocks": 4}, 3)
C('roca_pizarra', 'Acantilado de pizarra con grava', 'wall.cliff_stone', ['roca', 'pizarra', 'grava'], {"ramp": "slate", "layers": 3, "blocks": 3}, 2, st='musgoso')
# roca con pasto
C('montana_pasto', 'Peña de roca con pasto', 'wall.cliff_rock_grass', ['roca', 'pasto', 'montaña'], {"ramp": "wall_stone", "layers": 3, "blocks": 3}, 2, var=V3)
C('montana_pizarra_pasto', 'Peña de pizarra con pasto', 'wall.cliff_rock_grass', ['roca', 'pizarra', 'pasto'], {"ramp": "slate", "layers": 4, "blocks": 3}, 2)
C('montana_baja', 'Escarpe bajo de roca con pasto', 'wall.cliff_rock_grass', ['roca', 'pasto', 'bajo'], {"ramp": "flag", "layers": 2, "blocks": 4}, 1)
C('montana_alta', 'Gran farallón con pasto', 'wall.cliff_rock_grass', ['roca', 'pasto', 'alto'], {"ramp": "cave_rock", "layers": 5, "blocks": 4}, 3)
# nieve y hielo
C('nieve_hielo', 'Acantilado de hielo con nieve', 'wall.cliff_snow', ['hielo', 'nieve'], {"ramp": "ice", "layers": 3, "blocks": 3}, 1)
C('nieve_blanco', 'Acantilado de nieve compacta', 'wall.cliff_snow', ['nieve'], {"ramp": "snow", "layers": 3, "blocks": 3}, 1)
C('nieve_roca', 'Acantilado de pizarra nevado', 'wall.cliff_snow', ['roca', 'nieve', 'pizarra'], {"ramp": "slate", "layers": 4, "blocks": 3}, 2)
C('nieve_alto', 'Glaciar alto', 'wall.cliff_snow', ['hielo', 'glaciar', 'alto'], {"ramp": "ice", "layers": 5, "blocks": 4}, 3)
# arena
C('arena', 'Acantilado de arenisca con arena', 'wall.cliff_sand', ['arenisca', 'desierto'], {"ramp": "sandstone", "layers": 3, "blocks": 3}, 1)
C('arena_alto', 'Mesa de arenisca', 'wall.cliff_sand', ['arenisca', 'desierto', 'alto'], {"ramp": "sandstone", "layers": 4, "blocks": 3}, 2)
C('duna', 'Talud de arena', 'wall.cliff_sand', ['arena', 'duna'], {"ramp": "sand", "layers": 2, "blocks": 4}, 1)
C('arena_roja', 'Cañón de ladrillo pardo', 'wall.cliff_sand', ['cañón', 'desierto'], {"ramp": "brick_brown", "layers": 4, "blocks": 3}, 2)
# estepa y pantano
C('estepa', 'Acantilado de estepa seca', 'wall.cliff_dry', ['estepa', 'tierra'], {"ramp": "earth", "layers": 3, "blocks": 3}, 1)
C('estepa_arenisca', 'Acantilado de estepa de arenisca', 'wall.cliff_dry', ['estepa', 'arenisca'], {"ramp": "sandstone", "layers": 3, "blocks": 3}, 1)
C('pantano', 'Ribazo de pantano', 'wall.cliff_swamp', ['pantano', 'barro'], {"ramp": "mud", "layers": 2, "blocks": 4}, 1)
C('pantano_turba', 'Ribazo de turba', 'wall.cliff_swamp', ['pantano', 'turba'], {"ramp": "bog", "layers": 3, "blocks": 3}, 1)
# cueva
C('cueva', 'Desnivel de cueva', 'wall.cliff_cave', ['cueva', 'roca'], {"ramp": "cave_rock", "layers": 3, "blocks": 3}, 1)
C('cueva_pizarra', 'Desnivel de cueva de pizarra', 'wall.cliff_cave', ['cueva', 'pizarra'], {"ramp": "slate", "layers": 3, "blocks": 3}, 2)
C('cueva_honda', 'Sima de cueva', 'wall.cliff_cave', ['cueva', 'sima', 'alto'], {"ramp": "wall_dark", "layers": 5, "blocks": 4}, 3)
# cantera
C('cantera_tierra', 'Talud de tierra con grava', 'wall.cliff_earth_gravel', ['cantera', 'tierra', 'grava'], {"ramp": "earth", "layers": 3, "blocks": 3}, 1)
C('cantera_adoquin', 'Talud de adoquín con grava', 'wall.cliff_earth_gravel', ['cantera', 'grava'], {"ramp": "cobble", "layers": 3, "blocks": 4}, 1)
C('tierra_desnuda', 'Talud de tierra desnuda', 'wall.cliff_dirt_top', ['tierra', 'camino'], {"ramp": "earth", "layers": 3, "blocks": 3}, 1)
C('barro_desnudo', 'Talud de barro seco', 'wall.cliff_dirt_top', ['barro', 'tierra'], {"ramp": "mud", "layers": 2, "blocks": 4}, 1)

# ---------------- escaleras y rampas
def ST_(slug, label, rec, tags, dir, face, gen=None, steps=4, st='nuevo', params=None):
    sp, sv, sl = ST[st]
    p = {"dir": dir, "face": face, "steps": steps}; p.update(params or {}); p.update(sp)
    fl = {"n": "norte", "s": "sur", "e": "este", "w": "oeste"}[face]
    entry(PS, f"t_elev_stairs_{slug}_{dir}_{face}" + ('' if st == 'nuevo' else f"_{st}"),
          f"{label} ({'sube' if dir == 'up' else 'baja'} al {fl})" + ('' if st == 'nuevo' else f", {sl}"), rec,
          tags + ['escalera'] + (['rampa'] if steps >= 7 else []), p, None, gen)
for f in 'nsew': ST_('piedra', 'Escalera de piedra', 'stairs.stone', ['piedra'], 'up', f)
ST_('piedra', 'Escalera de piedra', 'stairs.stone', ['piedra'], 'down', 's')
ST_('piedra', 'Escalera de piedra', 'stairs.stone', ['piedra'], 'down', 'e')
ST_('piedra_musgo', 'Escalera de piedra', 'stairs.stone', ['piedra'], 'up', 'n', st='musgoso')
ST_('piedra_gastada', 'Escalera de piedra', 'stairs.stone', ['piedra'], 'up', 'e', st='gastado')
for f in 'nsew': ST_('madera', 'Escalera de madera', 'stairs.wood', ['madera'], 'up', f, steps=5)
ST_('madera', 'Escalera de madera', 'stairs.wood', ['madera'], 'down', 's', steps=5)
ST_('madera_vieja', 'Escalera de madera', 'stairs.wood', ['madera'], 'up', 'n', st='gastado', steps=5)
for f in 'new': ST_('roca', 'Escalera tallada en roca', 'stairs.stone', ['roca', 'cueva'], 'up', f, {"ramp": "cave_rock", "side_ramp": "cave_rock"}, steps=4)
ST_('roca', 'Escalera tallada en roca', 'stairs.stone', ['roca', 'cueva'], 'down', 's', {"ramp": "cave_rock", "side_ramp": "cave_rock"}, steps=4)
ST_('mina', 'Escalera de mina', 'stairs.wood', ['mina', 'madera'], 'up', 'n', {"ramp": "wood", "side_ramp": "bark"}, steps=6)
ST_('mina', 'Escalera de mina', 'stairs.wood', ['mina', 'madera'], 'down', 's', {"ramp": "wood", "side_ramp": "bark"}, steps=6)
ST_('mina_tierra', 'Escalera de mina excavada', 'stairs.stone', ['mina', 'tierra'], 'up', 'e', {"ramp": "earth", "side_ramp": "wood"}, steps=5)
ST_('marmol', 'Escalera de mármol', 'stairs.stone', ['mármol', 'palacio'], 'up', 'n', {"ramp": "marble", "side_ramp": "marble_dark"}, steps=5)
ST_('marmol', 'Escalera de mármol', 'stairs.stone', ['mármol', 'palacio'], 'down', 's', {"ramp": "marble", "side_ramp": "marble_dark"}, steps=5)
ST_('arenisca', 'Escalera de arenisca', 'stairs.stone', ['arenisca', 'templo'], 'up', 'w', {"ramp": "sandstone", "side_ramp": "sandstone"}, steps=4)
ST_('hielo', 'Escalera de hielo', 'stairs.stone', ['hielo', 'nieve'], 'up', 'n', {"ramp": "ice", "side_ramp": "snow"}, steps=4)
ST_('ladrillo', 'Escalera de ladrillo', 'stairs.stone', ['ladrillo', 'ciudad'], 'up', 'e', {"ramp": "brick", "side_ramp": "brick_brown"}, steps=4)
ST_('rampa_tierra', 'Rampa de tierra', 'stairs.stone', ['tierra', 'rampa'], 'up', 'n', {"ramp": "earth", "side_ramp": "mud"}, steps=8)
ST_('rampa_grava', 'Rampa de grava', 'stairs.stone', ['grava', 'rampa'], 'up', 'e', {"ramp": "gravel", "side_ramp": "wall_stone"}, steps=8)
ST_('rampa_arena', 'Rampa de arena', 'stairs.stone', ['arena', 'rampa'], 'up', 's', {"ramp": "sand", "side_ramp": "sandstone"}, steps=8)

# ---------------- puentes
def B(slug, label, rec, tags, gen=None, params=None, st='nuevo'):
    sp, sv, sl = ST[st]
    p = dict(params or {}); p.update(sp)
    entry(PB, f"t_elev_bridge_{slug}" + ('' if st == 'nuevo' else f"_{st}"), label + ('' if st == 'nuevo' else f" ({sl})"), rec,
          tags + ['puente', 'agua'], p or None, None, gen)
for d, dl in (('h', 'horizontal'), ('v', 'vertical')):
    B('madera_' + d, f'Puente de madera ({dl})', 'bridge.wood', ['madera'], params={"dir": d})
for d, dl in (('h', 'horizontal'), ('v', 'vertical')):
    B('piedra_' + d, f'Puente de piedra ({dl})', 'bridge.stone', ['piedra'], params={"dir": d})
B('cuerda_h', 'Puente de cuerda (horizontal)', 'bridge.wood', ['cuerda', 'colgante'], {"ramp": "hay", "rail_ramp": "hay", "planks": 6}, {"dir": "h", "width": 0.5})
B('cuerda_v', 'Puente de cuerda (vertical)', 'bridge.wood', ['cuerda', 'colgante'], {"ramp": "hay", "rail_ramp": "hay", "planks": 6}, {"dir": "v", "width": 0.5})
B('romano_h', 'Puente de arco romano (horizontal)', 'bridge.stone', ['arco romano', 'piedra'], {"ramp": "cream", "rail_ramp": "flag"}, {"dir": "h", "width": 0.9})
B('romano_v', 'Puente de arco romano (vertical)', 'bridge.stone', ['arco romano', 'piedra'], {"ramp": "cream", "rail_ramp": "flag"}, {"dir": "v", "width": 0.9})
B('madera_oscura_h', 'Pasarela de madera oscura', 'bridge.wood', ['madera', 'pasarela'], {"ramp": "wood", "rail_ramp": "bark"}, {"dir": "h", "width": 0.6})
B('madera_rota_h', 'Puente de madera roto', 'bridge.wood', ['madera', 'roto'], params={"dir": "h"}, st='ruinas')
B('madera_vieja_v', 'Puente de madera viejo', 'bridge.wood', ['madera'], params={"dir": "v"}, st='gastado')
B('piedra_musgo_h', 'Puente de piedra con musgo', 'bridge.stone', ['piedra'], params={"dir": "h"}, st='musgoso')
