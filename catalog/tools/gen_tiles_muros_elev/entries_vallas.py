from lib import *
from entries_muros import W, S, ST, ALL4, ALL5
PV = 'muros/vallas/vallas_setos'
def F(slug, label, rec, tags, states, params=None, h=None, gen=None, wall=None, var=None):
    S(slug, label, rec, tags, states, params, h, gen, wall, var, path=PV)
LIGHT = ['nuevo']
# empalizadas
F('empalizada', 'Empalizada de troncos', 'wall.palisade', ['empalizada', 'fuerte', 'madera'], ['nuevo', 'gastado', 'musgoso', 'ruinas', 'quemado'], {"n": 4}, var={"n": [3, 5]})
F('empalizada_clara', 'Empalizada de troncos claros', 'wall.palisade', ['empalizada', 'madera'], LIGHT, {"ramp": "wood_light", "n": 5})
F('empalizada_oscura', 'Empalizada de troncos oscuros', 'wall.palisade', ['empalizada', 'madera'], LIGHT, {"ramp": "bark", "n": 3})
F('empalizada_baja', 'Empalizada baja', 'wall.palisade', ['empalizada', 'baja'], LIGHT, {"n": 4}, h=1)
F('empalizada_alta', 'Empalizada alta', 'wall.palisade', ['empalizada', 'alta', 'fuerte'], ['nuevo', 'quemado'], {"n": 5}, h=3)
# vallas de estacas
F('estacas', 'Valla de estacas', 'wall.fence_pickets', ['valla', 'estacas', 'jardín'], ['nuevo', 'gastado', 'musgoso', 'ruinas'], {"ramp": "wood_light", "n": 4}, var={"n": [3, 6]})
F('estacas_blanca', 'Valla de estacas blancas', 'wall.fence_pickets', ['valla', 'estacas', 'blanco', 'jardín'], ['nuevo', 'gastado'], {"ramp": "cream", "n": 4})
F('estacas_oscura', 'Valla de estacas oscuras', 'wall.fence_pickets', ['valla', 'estacas'], LIGHT, {"ramp": "wood", "n": 5})
F('estacas_alta', 'Valla alta de estacas', 'wall.fence_pickets', ['valla', 'estacas', 'alta'], LIGHT, {"ramp": "wood_light", "n": 5}, h=2)
# largueros
F('largueros', 'Valla de largueros', 'wall.fence_rails', ['valla', 'largueros', 'corral'], ['nuevo', 'gastado', 'musgoso', 'ruinas'], {"ramp": "wood", "n": 2}, var={"n": [2, 4]})
F('largueros_claros', 'Valla de largueros claros', 'wall.fence_rails', ['valla', 'largueros', 'granja'], LIGHT, {"ramp": "wood_light", "n": 4})
F('largueros_blancos', 'Valla de largueros blancos', 'wall.fence_rails', ['valla', 'largueros', 'blanco', 'establo'], LIGHT, {"n": 2}, gen={"ramp": "paint_white"})
# piedra seca y muro de jardín
F('piedra_seca_baja', 'Cerca de piedra seca', 'wall.dry_stone', ['cerca', 'piedra seca', 'rústico'], ['nuevo', 'musgoso', 'ruinas'], {"ramp": "flag", "n": 3}, h=1)
F('piedra_seca_alta', 'Cerca alta de piedra seca', 'wall.dry_stone', ['cerca', 'piedra seca', 'alta'], LIGHT, {"ramp": "cobble", "n": 3})
F('jardin_ladrillo', 'Muro de jardín de ladrillo', 'wall.brick_bond', ['muro de jardín', 'ladrillo'], ['nuevo', 'gastado', 'musgoso'], {"ramp": "brick", "n": 4}, h=1)
F('jardin_piedra', 'Muro de jardín de piedra', 'wall.ashlar', ['muro de jardín', 'piedra'], ['nuevo', 'musgoso'], {"ramp": "wall_stone", "n": 2}, h=1)
F('jardin_encalado', 'Muro de jardín encalado', 'wall.stucco', ['muro de jardín', 'cal'], LIGHT, {"ramp": "paint_white"}, h=1)
F('jardin_arenisca', 'Muro de jardín de arenisca', 'wall.adobe', ['muro de jardín', 'arenisca', 'desierto'], LIGHT, {"ramp": "sandstone", "n": 2}, h=1)
# rejas y alambradas
F('reja_hierro', 'Reja de hierro', 'wall.iron_fence', ['reja', 'hierro', 'ciudad'], ['nuevo', 'gastado', 'ruinas'], {"ramp": "iron", "n": 6}, var={"n": [4, 7]})
F('reja_negra', 'Reja de hierro forjado negro', 'wall.iron_fence', ['reja', 'hierro', 'cementerio'], LIGHT, {"ramp": "rail", "n": 5})
F('reja_bronce', 'Reja de bronce', 'wall.iron_fence', ['reja', 'bronce', 'palacio'], LIGHT, {"ramp": "bronze", "n": 5})
F('reja_alta', 'Reja alta de hierro', 'wall.iron_fence', ['reja', 'hierro', 'alta'], LIGHT, {"ramp": "iron", "n": 6}, h=2)
F('alambrada', 'Alambrada', 'wall.wire_fence', ['alambrada', 'campo', 'granja'], ['nuevo', 'gastado'], {"ramp": "iron", "n": 4})
F('alambrada_oxidada', 'Alambrada oxidada', 'wall.wire_fence', ['alambrada', 'abandono'], ['ruinas'], {"ramp": "metal", "n": 3})
# setos
F('seto_podado', 'Seto podado', 'wall.hedge_x', ['seto', 'podado', 'jardín'], LIGHT, {"ramp": "grass_dark", "n": 3, "jit": 0.4, "berries": 0.0})
F('seto_silvestre', 'Seto silvestre', 'wall.hedge_x', ['seto', 'silvestre', 'campo'], LIGHT, {"ramp": "leaf_green", "n": 6, "jit": 1.0, "berries": 0.0})
F('seto_rosas', 'Seto florido de rosas', 'wall.hedge_x', ['seto', 'florido', 'rosas'], LIGHT, {"ramp": "leaf_green", "n": 5, "jit": 0.8, "berries": 0.3, "flower": "cloth_red"})
F('seto_blanco', 'Seto florido blanco', 'wall.hedge_x', ['seto', 'florido', 'blanco'], LIGHT, {"ramp": "leaf_green", "n": 5, "berries": 0.3, "flower": "paint_white"})
F('seto_lila', 'Seto florido lila', 'wall.hedge_x', ['seto', 'florido', 'lila'], LIGHT, {"ramp": "grass_dark", "n": 4, "berries": 0.28, "flower": "cloth_purple"})
F('seto_amarillo', 'Seto con flores amarillas', 'wall.hedge_x', ['seto', 'florido', 'amarillo'], LIGHT, {"ramp": "leaf_green", "n": 6, "berries": 0.25, "flower": "paint_yellow"})
F('seto_bayas', 'Seto con bayas azules', 'wall.hedge_x', ['seto', 'bayas'], LIGHT, {"ramp": "grass_dark", "n": 4, "berries": 0.2, "flower": "cloth_blue"})
F('seto_laberinto', 'Seto de laberinto', 'wall.hedge_x', ['seto', 'laberinto', 'alto'], LIGHT, {"ramp": "grass_dark", "n": 3, "jit": 0.4}, h=2)
F('seto_alto', 'Seto alto de jardín', 'wall.hedge_x', ['seto', 'alto', 'jardín'], LIGHT, {"ramp": "leaf_green", "n": 6, "jit": 0.5, "berries": 0.1, "flower": "cloth_ochre"}, h=3)
F('seto_otonal', 'Seto otoñal', 'wall.hedge_x', ['seto', 'otoño'], LIGHT, {"ramp": "leaf_autumn", "n": 5})
F('seto_seco', 'Seto seco', 'wall.hedge_x', ['seto', 'seco', 'estepa'], LIGHT, {"ramp": "grass_dry", "n": 6, "jit": 0.9}, wall={"cap": {"ramp": "grass_dry"}})
F('seto_pantano', 'Seto de pantano', 'wall.hedge_x', ['seto', 'pantano'], LIGHT, {"ramp": "grass_swamp", "n": 6, "jit": 0.95}, wall={"cap": {"ramp": "grass_swamp"}})
F('seto_musgoso', 'Seto musgoso', 'wall.hedge_x', ['seto', 'musgo'], LIGHT, {"ramp": "moss", "n": 5})
F('seto_viejo', 'Seto sin podar', 'wall.hedge_x', ['seto', 'descuidado'], ['gastado'], {"ramp": "leaf_green", "n": 7, "jit": 1.0})
