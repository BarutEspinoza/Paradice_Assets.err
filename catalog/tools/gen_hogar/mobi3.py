from lib import *
def A(s): return {'if': s}
IDLE = anim('idle', 'static')
FL = lambda **k: anim('idle', 'flicker', 8, 8, bones=['fire'], amp=0.1, lean=2, shift=['flame', 'flame_core'], **k)
def glow(id, pos, s=1.0, cond='lit'):
    return [ell(id + '_o', pos, [0.04*s, 0.04*s, 0.012], 'flame', bone='fire', **A(cond)), ell(id + '_c', [pos[0], pos[1] - 0.008 * s, pos[2] + 0.004], [0.022*s, 0.024*s, 0.01], 'flame_core', bone='fire', **A(cond))]

def stove():
    p = [E('style', 'Estilo', [('iron', 'Estufa de hierro'), ('tiled', 'Estufa de azulejos'), ('range', 'Cocina de gas moderna')], 'iron'), B('lit', 'Encendida', True), B('pipe', 'Con chimenea', True), METAL('iron')]
    parts = [box('i_body', [0,0.15,0], [0.1,0.13,0.09], 'metal', **A("style=='iron'")),
      box('i_leg', [0.09,0.0,0.08], [0.012,0.02,0.012], 'metal', mirror='xz', **A("style=='iron'")),
      cyl('i_plate', [0.04,0.28,0.0], [0.04,0.295,0.0], 0.04, 'ink', mirror='x', **A("style=='iron'")),
      box('i_door', [0,0.14,0.092], [0.06,0.06,0.006], 'ink', **A("style=='iron'")),
      cyl('i_pipe', [0,0.28,-0.06], [0,0.5,-0.06], 0.022, 'metal', **A("style=='iron' && pipe")),
      cyl('i_pipe2', [0,0.48,-0.06], [0,0.53,-0.06], 0.03, 'metal', **A("style=='iron' && pipe")),
      box('t_body', [0,0.26,0], [0.09,0.24,0.09], 'tile', round=0.008, **A("style=='tiled'")),
      box('t_base', [0,0.02,0], [0.1,0.02,0.1], 'dark', **A("style=='tiled'")),
      box('t_band', [0,0.2,0.091], [0.09,0.012,0.004], 'dark', **A("style=='tiled'")),
      box('t_cap', [0,0.51,0], [0.1,0.02,0.1], 'dark', **A("style=='tiled'")),
      box('t_door', [0,0.1,0.092], [0.04,0.04,0.006], 'ink', **A("style=='tiled'")),
      box('t_rim', [0,0.1,0.088], [0.05,0.05,0.004], 'metal', **A("style=='tiled'")),
      box('r_body', [0,0.15,0], [0.12,0.15,0.1], 'white', **A("style=='range'")),
      box('r_top', [0,0.305,0], [0.125,0.01,0.105], 'ink', **A("style=='range'")),
      cyl('r_burner', ['-0.06+0.12*(k%2)',0.318,'-0.04+0.08*floor(k/2)'], ['-0.06+0.12*(k%2)',0.325,'-0.04+0.08*floor(k/2)'], 0.03, 'metal', repeat=4, **{'as': 'k', 'if': "style=='range'"}),
      box('r_door', [0,0.13,0.102], [0.09,0.08,0.004], 'glass', **A("style=='range'")),
      box('r_handle', [0,0.215,0.112], [0.09,0.008,0.008], 'metal', **A("style=='range'")),
      ell('r_knob', ['-0.09+0.045*k',0.26,0.103], [0.012,0.012,0.008], 'metal', repeat=5, **{'as': 'k', 'if': "style=='range'"}),
      box('r_back', [0,0.37,-0.09], [0.125,0.05,0.01], 'white', **A("style=='range'"))]
    parts += glow('ig', [0, 0.14, 0.1], 1.2, "lit && style=='iron'") + glow('tg', [0, 0.1, 0.1], 0.9, "lit && style=='tiled'")
    return recipe('kitchen.stove', 'Estufa y cocina', p, {'root': {}, 'fire': {'parent': 'root', 'pos': [0, 0.14, 0.1]}}, parts, M(metal='$metal', ink='ink', tile='porcelain', dark='slate', white='white', glass='glass', **FLAME), [FL()], tags=['cocina', 'estufa', 'fuego'])

def oven():
    p = [E('style', 'Estilo', [('dome', 'Horno de ladrillo'), ('beehive', 'Horno de barro'), ('stone', 'Horno de piedra con leña')], 'dome'), B('lit', 'Encendido', True)]
    parts = [box('d_base', [0,0.08,0], [0.15,0.08,0.13], 'brick', **A("style=='dome'")),
      ell('d_dome', [0,0.17,0], [0.14,0.1,0.12], 'brick', **A("style=='dome'")),
      cyl('d_chim', [0.0,0.24,-0.05], [0.0,0.42,-0.05], 0.03, 'brick', **A("style=='dome'")),
      box('d_mouth', [0,0.15,0.1], [0.06,0.045,0.04], 'ink', **A("style=='dome'")),
      ell('b_dome', [0,0.1,0], [0.15,0.17,0.15], 'clay', **A("style=='beehive'")),
      ell('b_top', [0,0.27,0], [0.07,0.06,0.07], 'clay', **A("style=='beehive'")),
      box('b_mouth', [0,0.07,0.14], [0.05,0.045,0.04], 'ink', **A("style=='beehive'")),
      box('b_step', [0,0.01,0.16], [0.1,0.012,0.05], 'stone', **A("style=='beehive'")),
      box('s_body', [0,0.12,0], [0.17,0.12,0.13], 'stone', **A("style=='stone'")),
      box('s_arch', [0,0.1,0.13], [0.07,0.06,0.02], 'ink', **A("style=='stone'")),
      ell('s_arch_top', [0,0.16,0.13], [0.07,0.04,0.02], 'ink', **A("style=='stone'")),
      box('s_top', [0,0.25,0], [0.18,0.012,0.14], 'stone2', **A("style=='stone'")),
      cyl('s_chim', [0.1,0.25,-0.06], [0.1,0.45,-0.06], 0.035, 'stone2', **A("style=='stone'")),
      cyl('s_log', ['-0.2-0.0','0.02+0.04*k','0.06'], ['-0.12','0.02+0.04*k','0.06'], 0.02, 'wood', repeat=3, **{'as': 'k', 'if': "style=='stone'"}, mirror='x')]
    parts += glow('g1', [0, 0.14, 0.14], 1.2, "lit && style=='dome'") + glow('g2', [0, 0.07, 0.18], 1.0, "lit && style=='beehive'") + glow('g3', [0, 0.1, 0.15], 1.2, "lit && style=='stone'")
    return recipe('kitchen.oven', 'Horno', p, {'root': {}, 'fire': {'parent': 'root', 'pos': [0, 0.1, 0.1]}}, parts, M(brick='brick', ink='ink', clay='terracotta', stone='stone', stone2='stone', wood='wood', **FLAME), [FL()], tags=['horno', 'cocina', 'fuego'])

def sink():
    p = [E('style', 'Estilo', [('cabinet', 'Fregadero con mueble'), ('pump', 'Pila con bomba'), ('modern', 'Fregadero de acero')], 'cabinet'), WOOD(), B('water', 'Con agua', True)]
    parts = [box('c_body', [0,0.12,0], [0.16,0.12,0.09], 'wood', **A("style=='cabinet'")),
      box('c_door', [0.0,0.12,0.092], [0.14,0.09,0.004], 'wood2', **A("style=='cabinet'")),
      box('c_top', [0,0.25,0], [0.17,0.012,0.1], 'stone', **A("style=='cabinet'")),
      box('c_basin', [0.0,0.258,0.005], [0.1,0.004,0.06], 'dark', **A("style=='cabinet'")),
      box('c_water', [0.0,0.264,0.005], [0.09,0.002,0.052], 'water', **A("style=='cabinet' && water")),
      cap('c_tap', [0.0,0.26,-0.07], [0,0.35,-0.07], 0.012, 'metal', **A("style=='cabinet'")),
      cap('c_spout', [0,0.35,-0.07], [0,0.34,-0.0], 0.01, 'metal', **A("style=='cabinet'")),
      box('p_trough', [0,0.07,0], [0.18,0.07,0.09], 'stone', **A("style=='pump'")),
      box('p_in', [0,0.145,0], [0.15,0.004,0.065], 'dark', **A("style=='pump'")),
      box('p_water', [0,0.15,0], [0.145,0.003,0.06], 'water', **A("style=='pump' && water")),
      cyl('p_post', [-0.12,0.14,-0.05], [-0.12,0.4,-0.05], 0.03, 'metal', **A("style=='pump'")),
      cap('p_spout', [-0.12,0.28,-0.05], [-0.06,0.24,0.04], 0.015, 'metal', **A("style=='pump'")),
      cap('p_handle', [-0.12,0.38,-0.05], [-0.0,0.46,-0.05], 0.012, 'metal', **A("style=='pump'")),
      box('m_body', [0,0.12,0], [0.2,0.12,0.09], 'steel', **A("style=='modern'")),
      box('m_top', [0,0.245,0], [0.205,0.01,0.095], 'steel2', **A("style=='modern'")),
      box('m_bowl', ['-0.09+0.18*k',0.252,0.0], [0.075,0.004,0.06], 'dark', repeat=2, **{'as': 'k', 'if': "style=='modern'"}),
      cap('m_tap', [0,0.25,-0.075], [0,0.36,-0.075], 0.01, 'steel2', **A("style=='modern'")),
      cap('m_neck', [0,0.36,-0.075], [0,0.355,0.0], 0.009, 'steel2', **A("style=='modern'")),
      box('m_door', ['-0.1+0.2*k',0.12,0.092], [0.09,0.09,0.004], 'steel2', repeat=2, **{'as': 'k', 'if': "style=='modern'"})]
    return recipe('kitchen.sink', 'Fregadero', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', stone='stone', dark='slate', water='water', metal='iron', steel='steel_blue', steel2='metal'), tags=['fregadero', 'cocina', 'agua'])

def pantry():
    p = [E('style', 'Estilo', [('pantry', 'Alacena alta'), ('cupboard', 'Aparador de cocina'), ('counter', 'Encimera con ollas')], 'pantry'), WOOD(), B('items', 'Con víveres', True)]
    parts = [box('p_body', [0,'0.2',0], [0.12,0.2,0.08], 'wood', **A("style=='pantry'")),
      box('p_door', [0,0.1,0.082], [0.1,0.09,0.004], 'wood2', **A("style=='pantry'")),
      box('p_shelf', [0,'0.2+0.1*k',0.0], [0.115,0.006,0.075], 'wood2', repeat=3, **{'as': 'k', 'if': "style=='pantry'"}),
      box('p_back', [0,0.28,-0.075], [0.11,0.12,0.004], 'dark', **A("style=='pantry'")),
      box('p_top', [0,0.405,0], [0.13,0.01,0.09], 'wood2', **A("style=='pantry'")),
      cyl('p_jar', ['-0.07+0.07*k','0.21+0.1*j','0.0'], ['-0.07+0.07*k','0.26+0.1*j','0.0'], 0.025, 'jar', repeat=3, **{'as': 'k', 'let': {'j': '0'}, 'if': "style=='pantry' && items"}),
      cyl('p_jar2', ['-0.07+0.07*k','0.31+0.1*j','0.0'], ['-0.07+0.07*k','0.36+0.1*j','0.0'], 0.025, 'jar2', repeat=3, **{'as': 'k', 'let': {'j': '0'}, 'if': "style=='pantry' && items"}),
      ell('p_loaf', [-0.05,0.31,0.0], [0.05,0.03,0.03], 'bread', **A("style=='pantry' && items")),
      box('c_body', [0,0.13,0], [0.16,0.13,0.08], 'wood', **A("style=='cupboard'")),
      box('c_door', ['-0.08+0.16*k',0.1,0.082], [0.07,0.085,0.004], 'wood2', repeat=2, **{'as': 'k', 'if': "style=='cupboard'"}),
      box('c_hut', [0,0.37,-0.03], [0.15,0.11,0.04], 'wood', **A("style=='cupboard'")),
      box('c_glass', ['-0.075+0.15*k',0.37,0.012], [0.065,0.095,0.004], 'glass', repeat=2, **{'as': 'k', 'if': "style=='cupboard'"}),
      box('c_top', [0,0.265,0.0], [0.17,0.01,0.09], 'stone', **A("style=='cupboard'")),
      box('k_body', [0,0.11,0], [0.2,0.11,0.08], 'wood', **A("style=='counter'")),
      box('k_top', [0,0.23,0], [0.21,0.012,0.09], 'wood2', **A("style=='counter'")),
      box('k_dr', ['-0.1+0.1*k',0.1,0.082], [0.085,0.08,0.004], 'wood2', repeat=3, **{'as': 'k', 'if': "style=='counter'"}),
      cyl('k_pot', [-0.1,0.242,0], [-0.1,0.3,0], 0.045, 'iron', **A("style=='counter' && items")),
      cyl('k_pot2', [0.08,0.242,0.0], [0.08,0.27,0.0], 0.055, 'copper', **A("style=='counter' && items")),
      cap('k_ladle', [0.15,0.24,0.04], [0.19,0.3,0.0], 0.008, 'iron', **A("style=='counter' && items"))]
    return recipe('kitchen.pantry', 'Alacena y aparador', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', dark='bark', glass='glass', stone='stone', jar='cloth_red', jar2='cloth_ochre', bread='leather', iron='iron', copper='copper'), tags=['alacena', 'aparador', 'cocina'])

def fridge():
    p = [E('style', 'Tipo', [('modern', 'Frigorífico moderno'), ('icebox', 'Nevera de hielo')], 'modern'), CLOTH('cloth_linen', 'paint', 'Color'), WOOD()]
    parts = [box('m_body', [0,'0.28',0], [0.11,'0.28',0.1], 'paint', round=0.01, **A("style=='modern'")),
      box('m_seam', [0,'0.36',0.102], [0.11,0.004,0.002], 'dark', **A("style=='modern'")),
      box('m_h1', [0.08,'0.46',0.108], [0.008,0.05,0.008], 'metal', **A("style=='modern'")),
      box('m_h2', [0.08,'0.25',0.108], [0.008,0.05,0.008], 'metal', **A("style=='modern'")),
      box('m_foot', [0,0.008,0.0], [0.1,0.008,0.09], 'dark', **A("style=='modern'")),
      box('i_body', [0,'0.2',0], [0.11,'0.2',0.09], 'wood', **A("style=='icebox'")),
      box('i_door1', [0,'0.3',0.092], [0.09,0.08,0.004], 'wood2', **A("style=='icebox'")),
      box('i_door2', [0,'0.11',0.092], [0.09,0.08,0.004], 'wood2', **A("style=='icebox'")),
      box('i_latch', [0.06,'0.3',0.1], [0.012,0.02,0.006], 'metal', **A("style=='icebox'")),
      box('i_latch2', [0.06,'0.11',0.1], [0.012,0.02,0.006], 'metal', **A("style=='icebox'")),
      box('i_hinge', [-0.1,'0.3',0.1], [0.008,0.02,0.006], 'metal', **A("style=='icebox'")),
      box('i_top', [0,'0.405',0], [0.115,0.008,0.095], 'wood2', **A("style=='icebox'")),
      box('i_leg', [0.1,0.015,0.08], [0.012,0.015,0.012], 'wood', mirror='xz', **A("style=='icebox'"))]
    return recipe('kitchen.fridge', 'Nevera', p, {'root': {}}, parts, M(paint='$paint', dark='ink', metal='metal', wood='$wood', wood2='wood_light'), tags=['nevera', 'frigorífico'])

def bathtub():
    p = [E('style', 'Estilo', [('wooden', 'Tina de madera'), ('clawfoot', 'Bañera con patas'), ('modern', 'Bañera moderna')], 'wooden'), B('water', 'Con agua', True), B('foam', 'Con espuma', False), WOOD()]
    parts = [fru('w_tub', [0,0,0], [0,0.18,0], 0.14, 0.16, 'wood', **A("style=='wooden'")),
      fru('w_hoop', [0,0.04,0], [0,0.06,0], 0.145, 0.147, 'iron', **A("style=='wooden'")),
      fru('w_hoop2', [0,0.13,0], [0,0.15,0], 0.157, 0.158, 'iron', **A("style=='wooden'")),
      cyl('w_in', [0,0.17,0], [0,0.18,0], 0.15, 'dark', **A("style=='wooden'")),
      cyl('w_wat', [0,0.16,0], [0,0.172,0], 0.15, 'water', **A("style=='wooden' && water")),
      ell('c_body', [0,0.15,0], [0.11,0.1,0.22], 'porc', **A("style=='clawfoot'")),
      ell('c_in', [0,0.215,0], [0.085,0.03,0.2], 'dark', **A("style=='clawfoot'")),
      ell('c_wat', [0,0.225,0], [0.08,0.014,0.19], 'water', **A("style=='clawfoot' && water")),
      cap('c_leg', [0.07,0.0,0.15], [0.07,0.07,0.15], 0.018, 'gold', mirror='xz', **A("style=='clawfoot'")),
      cap('c_tap', [0,0.22,-0.2], [0,0.34,-0.2], 0.012, 'gold', **A("style=='clawfoot'")),
      cap('c_tap2', [0,0.34,-0.2], [0,0.33,-0.14], 0.01, 'gold', **A("style=='clawfoot'")),
      box('m_body', [0,0.1,0], [0.12,0.1,0.24], 'porc', **A("style=='modern'")),
      box('m_in', [0,0.205,0.0], [0.1,0.008,0.22], 'dark', **A("style=='modern'")),
      box('m_wat', [0,0.212,0.0], [0.095,0.004,0.21], 'water', **A("style=='modern' && water")),
      cap('m_tap', [0,0.2,-0.23], [0,0.3,-0.23], 0.012, 'metal', **A("style=='modern'")),
      cap('m_tap2', [0,0.3,-0.23], [0,0.29,-0.18], 0.01, 'metal', **A("style=='modern'")),
      ell('foam', ['0.06*cos(k*100)','fy','0.1*sin(k*100)*(sty)'], [0.04,0.025,0.04], 'foam', repeat=6, **{'as': 'k', 'if': 'foam && water'}, jitter={'pos': 0.02})]
    return recipe('bath.bathtub', 'Bañera', p, {'root': {}}, parts, M(wood='$wood', iron='iron', dark='slate', water='water', porc='porcelain', gold='gold', metal='metal', foam='white'),
      vars={'fy': "style=='wooden' ? 0.185 : (style=='clawfoot' ? 0.235 : 0.222)", 'sty': "style=='wooden' ? 1.0 : 2.0"}, tags=['bañera', 'tina', 'baño'])

def basin():
    p = [E('style', 'Estilo', [('pedestal', 'Lavabo de pedestal'), ('stand', 'Palanganero de madera'), ('trough', 'Pila de piedra')], 'pedestal'), WOOD(), B('water', 'Con agua', True)]
    parts = [cyl('p_col', [0,0,0], [0,0.2,0], 0.04, 'porc', **A("style=='pedestal'")),
      fru('p_foot', [0,0,0], [0,0.04,0], 0.07, 0.045, 'porc', **A("style=='pedestal'")),
      fru('p_bowl', [0,0.18,0], [0,0.26,0], 0.06, 0.13, 'porc', **A("style=='pedestal'")),
      cyl('p_in', [0,0.255,0], [0,0.262,0], 0.1, 'water', **A("style=='pedestal' && water")),
      box('p_back', [0,0.32,-0.12], [0.12,0.06,0.01], 'porc', **A("style=='pedestal'")),
      cap('p_tap', [0,0.27,-0.1], [0,0.3,-0.04], 0.01, 'metal', **A("style=='pedestal'")),
      cap('s_leg', ['0.09*cos(k*120+90)',0,'0.09*sin(k*120+90)'], ['0.07*cos(k*120+90)',0.22,'0.07*sin(k*120+90)'], 0.014, 'wood', repeat=3, **{'as': 'k', 'if': "style=='stand'"}),
      cyl('s_ring', [0,0.22,0], [0,0.235,0], 0.1, 'wood', **A("style=='stand'")),
      fru('s_bowl', [0,0.225,0], [0,0.28,0], 0.07, 0.11, 'porc', **A("style=='stand'")),
      cyl('s_wat', [0,0.275,0], [0,0.282,0], 0.095, 'water', **A("style=='stand' && water")),
      cap('s_rail', [0.13,0.23,-0.08], [0.13,0.4,-0.08], 0.012, 'wood', **A("style=='stand'")),
      box('s_towel', [0.13,0.34,-0.08], [0.02,0.06,0.012], 'towel', **A("style=='stand'")),
      box('t_trough', [0,0.06,0], [0.16,0.06,0.09], 'stone', **A("style=='trough'")),
      box('t_in', [0,0.125,0], [0.14,0.004,0.07], 'dark', **A("style=='trough'")),
      box('t_wat', [0,0.13,0], [0.135,0.003,0.065], 'water', **A("style=='trough' && water")),
      box('t_spout', [0,0.18,-0.1], [0.02,0.05,0.02], 'stone', **A("style=='trough'")),
      cap('t_spout2', [0,0.2,-0.1], [0,0.18,-0.03], 0.012, 'metal', **A("style=='trough'"))]
    return recipe('bath.basin', 'Lavabo', p, {'root': {}}, parts, M(wood='$wood', porc='porcelain', water='water', metal='metal', stone='stone', dark='slate', towel='cloth_red'), tags=['lavabo', 'palangana', 'baño'])

def toilet():
    p = [E('style', 'Estilo', [('modern', 'Inodoro moderno'), ('commode', 'Retrete de madera con cubo'), ('garderobe', 'Letrina de piedra')], 'modern'), WOOD(), B('lid_up', 'Tapa levantada', False)]
    parts = [fru('m_base', [0,0,0], [0,0.1,0], 0.07, 0.09, 'porc', **A("style=='modern'")),
      ell('m_bowl', [0,0.14,0.04], [0.085,0.06,0.12], 'porc', **A("style=='modern'")),
      box('m_tank', [0,0.25,-0.1], [0.09,0.1,0.04], 'porc', **A("style=='modern'")),
      ell('m_seat', [0,0.2,0.04], [0.09,0.012,0.13], 'seatc', **A("style=='modern' && !lid_up")),
      ell('m_seat_up', [0,0.2,0.04], [0.09,0.012,0.13], 'seatc', **A("style=='modern' && lid_up")),
      ell('m_hole', [0,0.213,0.05], [0.055,0.004,0.08], 'dark', **A("style=='modern' && lid_up")),
      cyl('m_flush', [0,0.35,-0.1], [0,0.36,-0.1], 0.02, 'metal', **A("style=='modern'")),
      box('c_box', [0,0.1,0], [0.13,0.1,0.11], 'wood', **A("style=='commode'")),
      box('c_top', [0,0.205,0.0], [0.14,0.008,0.12], 'wood2', **A("style=='commode'")),
      ell('c_hole', [0,0.215,0.0], [0.06,0.005,0.07], 'dark', **A("style=='commode'")),
      cyl('c_bucket', [0.17,0.0,0.05], [0.17,0.11,0.05], 0.06, 'iron', **A("style=='commode'")),
      box('c_back', [0,0.3,-0.11], [0.13,0.1,0.008], 'wood', **A("style=='commode'")),
      box('g_block', [0,0.12,0], [0.15,0.12,0.12], 'stone', **A("style=='garderobe'")),
      ell('g_hole', [0,0.245,0.0], [0.06,0.005,0.07], 'dark', **A("style=='garderobe'")),
      box('g_slab', [0,0.235,0.0], [0.15,0.008,0.12], 'stone2', **A("style=='garderobe'")),
      box('g_wall', [0,0.3,-0.12], [0.15,0.18,0.02], 'stone', **A("style=='garderobe'"))]
    return recipe('bath.toilet', 'Retrete', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', porc='porcelain', seatc='white', dark='ink', metal='metal', iron='iron', stone='stone', stone2='stone'), tags=['retrete', 'inodoro', 'letrina', 'baño'])

def anvil():
    p = [E('style', 'Estilo', [('smith', 'Yunque de herrero'), ('jeweler', 'Yunque pequeño de bancada'), ('double', 'Yunque de doble cuerno')], 'smith'), B('stump', 'Sobre tocón', True), METAL('iron'), B('tools', 'Con herramientas', False)]
    parts = [cyl('stump', [0,0,0], [0,'sy',0], 0.15, 'bark', **A('stump')),
      cyl('stump_top', [0,'sy',0], [0,'sy+0.008',0], 0.145, 'wood', **A('stump')),
      box('foot', [0,'sy+0.02',0], ['0.08*s','0.02*s','0.045*s'], 'metal'),
      box('waist', [0,'sy+0.07*s',0], ['0.05*s','0.04*s','0.035*s'], 'metal'),
      box('face', [0,'sy+0.12*s',0], ['0.1*s','0.025*s','0.05*s'], 'metal2'),
      cone('horn', ['0.1*s','sy+0.12*s',0], ['0.22*s','sy+0.11*s',0], '0.04*s', 'metal', rot=[0,0,0], **A("style!='jeweler'")),
      cone('horn2', ['-0.1*s','sy+0.12*s',0], ['-0.2*s','sy+0.11*s',0], '0.04*s', 'metal', **A("style=='double'")),
      box('hardy', ['-0.05*s','sy+0.146*s',0], [0.012,0.004,0.012], 'ink', **A("style!='jeweler'")),
      box('hammer_h', [0.04,'sy+0.15*s',0.02], [0.05,0.008,0.008], 'wood', rot=[0,25,0], **A('tools')),
      box('hammer_t', [0.01,'sy+0.16*s',0.0], [0.014,0.018,0.018], 'metal', rot=[0,25,0], **A('tools')),
      cap('tong', [-0.08,'sy+0.15*s',0.03], [-0.2,'sy+0.15*s',0.07], 0.007, 'metal', **A('tools'))]
    return recipe('workshop.anvil', 'Yunque', p, {'root': {}}, parts, M(metal='$metal', metal2='iron', bark='bark', wood='wood_light', ink='ink'),
      vars={'s': "style=='jeweler' ? 0.55 : 1.0", 'sy': "stump ? (style=='jeweler' ? 0.1 : 0.16) : 0.0"}, tags=['yunque', 'herrero'])

def forge():
    p = [E('style', 'Estilo', [('forge', 'Fragua de herrero'), ('portable', 'Fragua portátil')], 'forge'), B('lit', 'Encendida', True), B('bellows', 'Con fuelle', True)]
    parts = [box('f_base', [0,0.1,0], [0.2,0.1,0.15], 'stone', **A("style=='forge'")),
      box('f_top', [0,0.205,0.0], [0.19,0.01,0.14], 'stone2', **A("style=='forge'")),
      box('f_wall', [0,0.35,-0.14], [0.2,0.15,0.03], 'stone', **A("style=='forge'")),
      fru('f_hood', [0,0.32,0.0], [0,0.55,-0.1], 0.19, 0.06, 'metal', scale=[1,0.6], **A("style=='forge'")),
      cyl('f_pipe', [0,0.55,-0.1], [0,0.7,-0.1], 0.05, 'metal', **A("style=='forge'")),
      cyl('f_coals', [0,0.205,0.02], [0,0.225,0.02], 0.12, 'ember', **A("style=='forge'")),
      box('bel_body', [0.26,0.09,-0.02], [0.05,0.07,0.1], 'leather', **A("style=='forge' && bellows")),
      box('bel_ridge', [0.26,0.09,-0.02], [0.052,0.012,0.1], 'wood', **A("style=='forge' && bellows")),
      cap('bel_nozzle', [0.2,0.12,0.0], [0.13,0.17,0.02], 0.014, 'metal', **A("style=='forge' && bellows")),
      cap('bel_handle', [0.26,0.17,0.1], [0.26,0.3,0.14], 0.012, 'wood', **A("style=='forge' && bellows")),
      box('p_legs', [0.09,0.05,0.07], [0.012,0.05,0.012], 'metal', mirror='xz', **A("style=='portable'")),
      box('p_pan', [0,0.12,0.0], [0.13,0.03,0.1], 'metal', **A("style=='portable'")),
      cyl('p_coals', [0,0.15,0.0], [0,0.17,0.0], 0.09, 'ember', scale=[1,0.75], **A("style=='portable'")),
      cyl('p_blow', [0,0.14,-0.1], [0,0.2,-0.15], 0.022, 'metal', **A("style=='portable'")),
      box('p_crank', [0,0.2,-0.15], [0.05,0.05,0.03], 'metal', **A("style=='portable'"))]
    parts += [ell('fire_o', [0,'fy+0.04',0.02], [0.05,0.06,0.04], 'flame', bone='fire', **A('lit')), ell('fire_c', [0,'fy+0.025',0.025], [0.03,0.036,0.024], 'flame_core', bone='fire', **A('lit'))]
    return recipe('workshop.forge', 'Fragua', p, {'root': {}, 'fire': {'parent': 'root', 'pos': [0, 0, 0]}}, parts, M(stone='stone', stone2='stone', metal='iron', ember='ember', leather='leather', wood='wood', **FLAME),
      [FL()], vars={'fy': "style=='forge' ? 0.225 : 0.165"}, tags=['fragua', 'herrero', 'fuego'])

def loom():
    p = [E('style', 'Estilo', [('floor', 'Telar de pedales'), ('vertical', 'Telar vertical')], 'floor'), WOOD(), CLOTH('cloth_red', 'weave', 'Tejido'), CLOTH('cloth_linen', 'warp', 'Urdimbre'), F('progress', 'Tejido hecho', 0.5, 0, 1)]
    parts = [box('f_post', [0.17,0.2,0.1], [0.016,0.2,0.016], 'wood', mirror='xz', **A("style=='floor'")),
      box('f_beam_t', [0,0.38,0.1], [0.17,0.018,0.018], 'wood2', **A("style=='floor'")),
      box('f_beam_t2', [0,0.38,-0.1], [0.17,0.018,0.018], 'wood2', **A("style=='floor'")),
      box('f_side', [0.17,0.38,0], [0.016,0.016,0.1], 'wood', mirror='x', **A("style=='floor'")),
      box('f_low', [0.17,0.1,0], [0.014,0.014,0.1], 'wood', mirror='x', **A("style=='floor'")),
      box('f_warp', ['-0.15+0.03*k',0.24,0.0], [0.004,0.14,0.1], 'warp', repeat=11, **{'as': 'k', 'if': "style=='floor'"}),
      box('f_weave', [0,'0.12+0.1*progress',0.0], [0.16,'0.01+0.1*progress',0.1], 'weave', **A("style=='floor'")),
      box('f_bench', [0,0.13,0.3], [0.13,0.014,0.06], 'wood2', **A("style=='floor'")),
      box('f_bench_l', [0.1,0.065,0.3], [0.012,0.065,0.05], 'wood', mirror='x', **A("style=='floor'")),
      box('f_pedal', ['0.08*(2*k-1)',0.02,0.2], [0.02,0.01,0.07], 'wood2', repeat=2, **{'as': 'k', 'if': "style=='floor'"}),
      box('v_post', [0.2,0.3,0.0], [0.018,0.3,0.018], 'wood', mirror='x', **A("style=='vertical'")),
      box('v_beam', [0,0.58,0.0], [0.22,0.02,0.02], 'wood2', **A("style=='vertical'")),
      box('v_foot', [0.2,0.01,0.0], [0.03,0.01,0.12], 'wood', mirror='x', **A("style=='vertical'")),
      box('v_warp', ['-0.18+0.03*k',0.36,0.0], [0.004,0.2,0.008], 'warp', repeat=13, **{'as': 'k', 'if': "style=='vertical'"}),
      box('v_weave', [0,'0.46-0.1*progress',0.0], [0.19,'0.02+0.1*progress',0.012], 'weave', **A("style=='vertical'")),
      ell('v_weight', ['-0.18+0.06*k',0.09,0.0], [0.016,0.02,0.016], 'stone', repeat=7, **{'as': 'k', 'if': "style=='vertical'"})]
    return recipe('workshop.loom', 'Telar', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', weave='$weave', warp='$warp', stone='stone'), tags=['telar', 'tejer', 'oficio'])

def spinning_wheel():
    p = [E('style', 'Estilo', [('wheel', 'Rueca de rueda'), ('great', 'Rueca grande de mano')], 'wheel'), WOOD(), F('speed', 'Velocidad', 1.0, 0.3, 2.0, 'animación')]
    parts = [box('base', [0,0.12,0], [0.24,0.02,0.04], 'wood'),
      cap('leg', [0.2,0.0,0.05], [0.16,0.12,0.02], 0.016, 'wood2', mirror='xz'),
      box('post_w', [0.1,0.24,0], [0.012,0.12,0.012], 'wood'),
      box('post_a', [-0.14,0.2,0.0], [0.012,0.08,0.03], 'wood'),
      cyl('bobbin', [-0.14,0.28,-0.04], [-0.14,0.28,0.05], 0.022, 'wood2'),
      ell('wool', [-0.2,0.28,0.0], [0.05,0.03,0.03], 'cloth'),
      cap('treadle', [-0.2,0.02,0.0], [0.18,0.02,0.0], 0.014, 'wood2'),
      cap('axle', [0.1,0.3,-0.04], [0.1,0.3,0.05], 0.01, 'metal'),
      box('r_spoke', [0,0,0], [0.011,'R',0.008], 'wood2', bone='wheel', rot=[0,0,'k*60+7'], repeat=3, **{'as': 'k'}),
      box('r_rim', ['R*sin(k*30)','R*cos(k*30)',0.0], ['R*0.28',0.014,0.012], 'wood', bone='wheel', rot=[0,0,'-k*30'], repeat=12, **{'as': 'k'}),
      cyl('r_hub', [0,0,-0.016], [0,0,0.016], 0.02, 'metal', bone='wheel'),
      cap('cord', [0.1,'0.3+R',0.0], [-0.14,0.3,0.0], 0.003, 'rope')]
    return recipe('workshop.spinning_wheel', 'Rueca', p, {'root': {}, 'wheel': {'parent': 'root', 'pos': [0.1, 0.3, 0]}}, parts, M(wood='$wood', wood2='wood_light', metal='iron', rope='rope', cloth='cloth_linen'),
      [IDLE, anim('spin', 'spin', 12, 12, bones=['wheel'], axis='z', degrees='360*speed')], vars={'R': '0.17'}, tags=['rueca', 'hilar', 'oficio'])

def alchemy():
    p = [E('style', 'Estilo', [('alchemy', 'Mesa de alquimia'), ('apothecary', 'Botica con morteros'), ('distill', 'Destilador')], 'alchemy'), WOOD(),
         E('liquid', 'Líquido', [('cloth_green', 'Verde'), ('cloth_purple', 'Morado'), ('cloth_red', 'Rojo'), ('cloth_blue', 'Azul')], 'cloth_green', 'contenido'), B('lit', 'Mechero encendido', True)]
    parts = [box('top', [0,0.22,0], [0.2,0.014,0.1], 'wood'), box('leg', [0.18,0.11,0.08], [0.014,0.11,0.014], 'wood', mirror='xz'),
      box('shelf', [0,0.08,0], [0.18,0.008,0.09], 'wood2'),
      cyl('flask_a', [-0.1,0.234,0.0], [-0.1,0.255,0.0], 0.055, 'glass', **A("style!='apothecary'")),
      ell('flask_a2', [-0.1,0.275,0.0], [0.055,0.05,0.055], 'liq', **A("style!='apothecary'")),
      cyl('flask_neck', [-0.1,0.3,0.0], [-0.1,0.38,0.0], 0.018, 'glass', **A("style!='apothecary'")),
      cyl('flask_cork', [-0.1,0.38,0.0], [-0.1,0.4,0.0], 0.016, 'wood2', **A("style=='alchemy'")),
      cap('tube', [-0.1,0.38,0.0], [0.05,0.37,0.0], 0.01, 'glass', **A("style=='distill'")),
      ell('flask_b', [0.1,0.265,0.02], [0.04,0.04,0.04], 'liq2', **A("style=='distill'")),
      cyl('flask_b_neck', [0.1,0.29,0.02], [0.1,0.37,0.02], 0.014, 'glass', **A("style=='distill'")),
      cyl('burner', [-0.1,0.234,0.0], [-0.1,0.246,0.0], 0.05, 'metal', **A("style=='alchemy' || style=='distill'")),
      ell('flask_c', [0.06,0.27,0.04], [0.03,0.036,0.03], 'liq2', **A("style=='alchemy'")),
      cyl('flask_c_neck', [0.06,0.3,0.04], [0.06,0.34,0.04], 0.012, 'glass', **A("style=='alchemy'")),
      box('book', [0.15,0.24,-0.03], [0.04,0.012,0.03], 'book', rot=[0,20,0]),
      box('book2', [0.15,0.255,-0.03], [0.036,0.008,0.028], 'paper', rot=[0,5,0]),
      cyl('mortar', [-0.15,0.234,0.04], [-0.15,0.27,0.04], 0.03, 'stone', **A("style=='apothecary'")),
      ell('mortar_in', [-0.15,0.27,0.04], [0.025,0.004,0.025], 'ink', **A("style=='apothecary'")),
      cap('pestle', [-0.15,0.27,0.04], [-0.12,0.34,0.02], 0.009, 'stone', **A("style=='apothecary'")),
      cyl('jar', ['-0.04+0.07*k',0.234,'0.0'], ['-0.04+0.07*k',0.3,'0.0'], 0.025, 'glass', repeat=3, **{'as': 'k', 'if': "style=='apothecary'"}),
      ell('jar_c', ['-0.04+0.07*k',0.255,'0.0'], [0.022,0.03,0.022], 'liq', repeat=3, **{'as': 'k', 'if': "style=='apothecary'"}),
      cyl('jar_lid', ['-0.04+0.07*k',0.3,'0.0'], ['-0.04+0.07*k',0.31,'0.0'], 0.026, 'wood2', repeat=3, **{'as': 'k', 'if': "style=='apothecary'"}),
      ell('skull', [0.15,0.285,0.0], [0.03,0.028,0.03], 'white', **A("style=='alchemy'")),
      ell('bottle_s', ['-0.12+0.08*k',0.1,0.0], [0.025,0.03,0.025], 'liq2', repeat=4, **{'as': 'k'})]
    parts += [ell('bf_o', [-0.1,0.27,0.0], [0.02,0.03,0.02], 'flame', bone='fire', **A("lit && style!='apothecary'")), ell('bf_c', [-0.1,0.262,0.01], [0.011,0.02,0.011], 'flame_core', bone='fire', **A("lit && style!='apothecary'"))]
    for q in parts:
        if q['id'] == 'bf_o': q['pos'] = [-0.1, 0.25, 0.0]
        if q['id'] == 'bf_c': q['pos'] = [-0.1, 0.245, 0.01]
    return recipe('workshop.alchemy_table', 'Mesa de alquimia', p, {'root': {}, 'fire': {'parent': 'root', 'pos': [-0.1, 0.24, 0]}}, parts,
      M(wood='$wood', wood2='wood_light', glass='glass', liq='$liquid', liq2='cloth_ochre', metal='iron', book='cloth_purple', paper='paper', stone='stone', ink='ink', white='white', **FLAME),
      [anim('idle', 'flicker', 8, 8, bones=['fire'], amp=0.1, lean=2, shift=['flame', 'flame_core'])], tags=['alquimia', 'poción', 'mesa'])

def workbench():
    p = [E('style', 'Estilo', [('carpenter', 'Banco de carpintero'), ('butcher', 'Tajo de carnicero'), ('tailor', 'Mesa de sastre')], 'carpenter'), WOOD()]
    parts = [box('c_top', [0,0.22,0], [0.22,0.025,0.1], 'wood', **A("style=='carpenter'")),
      box('c_leg', [0.2,0.1,0.08], [0.02,0.1,0.02], 'wood2', mirror='xz', **A("style=='carpenter'")),
      box('c_rail', [0,0.1,0.08], [0.2,0.012,0.012], 'wood2', mirror='z', **A("style=='carpenter'")),
      box('c_vise', [0.2,0.25,0.11], [0.025,0.025,0.02], 'iron', **A("style=='carpenter'")),
      cap('c_screw', [0.2,0.25,0.14], [0.2,0.25,0.22], 0.008, 'iron', **A("style=='carpenter'")),
      cap('c_bar', [0.17,0.25,0.22], [0.23,0.25,0.22], 0.007, 'iron', **A("style=='carpenter'")),
      box('c_plank', [-0.08,0.255,0.0], [0.1,0.012,0.04], 'plank', rot=[0,8,0], **A("style=='carpenter'")),
      box('c_saw', [0.1,0.253,-0.03], [0.07,0.012,0.01], 'iron', rot=[0,-15,0], **A("style=='carpenter'")),
      box('c_saw_h', [0.17,0.26,-0.045], [0.02,0.014,0.012], 'wood2', rot=[0,-15,0], **A("style=='carpenter'")),
      cyl('b_block', [0,0,0], [0,0.22,0], 0.13, 'wood', **A("style=='butcher'")),
      cyl('b_top', [0,0.22,0], [0,0.23,0], 0.125, 'wood2', **A("style=='butcher'")),
      box('b_cleaver', [0.0,0.28,0.0], [0.04,0.03,0.006], 'iron', rot=[0,0,10], **A("style=='butcher'")),
      box('b_handle', [-0.07,0.31,0.0], [0.03,0.008,0.008], 'wood', rot=[0,0,10], **A("style=='butcher'")),
      box('t_top', [0,0.22,0], [0.22,0.012,0.12], 'wood', **A("style=='tailor'")),
      box('t_leg', [0.2,0.1,0.1], [0.012,0.1,0.012], 'wood2', mirror='xz', **A("style=='tailor'")),
      box('t_cloth', [-0.05,0.236,0.0], [0.13,0.01,0.09], 'cloth', **A("style=='tailor'")),
      box('t_cloth2', [0.12,0.24,0.0], [0.05,0.012,0.07], 'cloth2', rot=[0,10,0], **A("style=='tailor'")),
      cap('t_shears', [0.0,0.25,0.07], [0.09,0.25,0.08], 0.008, 'iron', **A("style=='tailor'")),
      cyl('t_spool', [0.19,0.232,-0.07], [0.19,0.26,-0.07], 0.015, 'cloth2', **A("style=='tailor'"))]
    return recipe('workshop.workbench', 'Banco de trabajo', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', iron='iron', plank='wood_light', cloth='cloth_blue', cloth2='cloth_red'), tags=['banco', 'taller', 'oficio'])

def counter():
    p = [E('style', 'Estilo', [('shop', 'Mostrador de tienda'), ('stall', 'Puesto de mercado'), ('bar', 'Barra de taberna')], 'shop'), WOOD(), CLOTH('cloth_red', 'awn1', 'Toldo A'), CLOTH('cloth_linen', 'awn2', 'Toldo B'), F('length', 'Largo', 1.0, 0.7, 1.6)]
    parts = [box('s_body', [0,0.11,0], ['L',0.11,0.07], 'wood', **A("style=='shop'")),
      box('s_top', [0,0.23,0.0], ['L+0.01',0.012,0.09], 'wood2', **A("style=='shop'")),
      box('s_panel', ['L*0.5*(2*k-1)',0.11,0.073], ['L*0.45',0.08,0.004], 'wood2', repeat=2, **{'as': 'k', 'if': "style=='shop'"}),
      box('s_scale_b', [-0.12,0.25,0.0], [0.04,0.006,0.03], 'brass', **A("style=='shop'")),
      cap('s_scale_p', [-0.12,0.25,0.0], [-0.12,0.33,0.0], 0.007, 'brass', **A("style=='shop'")),
      cap('s_scale_a', [-0.19,0.32,0.0], [-0.05,0.32,0.0], 0.006, 'brass', **A("style=='shop'")),
      cyl('s_pan', [-0.19,0.27,0.0], [-0.19,0.275,0.0], 0.03, 'brass', **A("style=='shop'")),
      cyl('s_pan2', [-0.05,0.27,0.0], [-0.05,0.275,0.0], 0.03, 'brass', **A("style=='shop'")),
      box('s_goods', ['0.12+0.06*k',0.255,0.0], [0.025,0.025,0.025], 'wood', repeat=2, **{'as': 'k', 'if': "style=='shop'"}),
      ell('s_coin', [0.0,0.245,0.04], [0.02,0.006,0.02], 'gold', **A("style=='shop'")),
      box('t_body', [0,0.09,0], ['L',0.09,0.07], 'wood', **A("style=='stall'")),
      box('t_top', [0,0.185,0.0], ['L+0.01',0.01,0.09], 'wood2', **A("style=='stall'")),
      cyl('t_pole', ['L*(2*k%2*0+1)*(k*2-1)','0.0',0.08], ['L*(k*2-1)',0.5,0.08], 0.012, 'wood', repeat=2, **{'as': 'k', 'if': "style=='stall'"}),
      cyl('t_pole_b', ['L*(k*2-1)','0.0',-0.08], ['L*(k*2-1)',0.58,-0.08], 0.012, 'wood', repeat=2, **{'as': 'k', 'if': "style=='stall'"}),
      box('t_awn', ['(2*k-3.5)*L/4',0.55,0.0], ['L/8',0.01,0.11], 'awn1', rot=[8,0,0], repeat=4, **{'as': 'k', 'if': "style=='stall'"}),
      box('t_awn2', ['(2*k-2.5)*L/4',0.55,0.0], ['L/8',0.01,0.11], 'awn2', rot=[8,0,0], repeat=4, **{'as': 'k', 'if': "style=='stall'"}),
      ell('t_fruit', ['L*0.7*(k-1)',0.2,0.0], [0.04,0.025,0.04], 'fruit', repeat=3, **{'as': 'k', 'if': "style=='stall'"}),
      ell('t_fruit2', ['L*0.7*(k-1)+0.03',0.22,0.02], [0.03,0.025,0.03], 'fruit2', repeat=3, **{'as': 'k', 'if': "style=='stall'"}),
      box('b_body', [0,0.12,0], ['L*1.3',0.12,0.07], 'wood', **A("style=='bar'")),
      box('b_top', [0,0.25,0.0], ['L*1.3+0.01',0.014,0.1], 'wood2', **A("style=='bar'")),
      box('b_rail', [0,0.06,0.09], ['L*1.2',0.008,0.008], 'brass', **A("style=='bar'")),
      cap('b_tap', ['-0.12+0.12*k',0.27,0.0], ['-0.12+0.12*k',0.34,0.0], 0.012, 'brass', repeat=3, **{'as': 'k', 'if': "style=='bar'"}),
      cap('b_tap2', ['-0.12+0.12*k',0.34,0.0], ['-0.12+0.12*k',0.33,0.05], 0.009, 'brass', repeat=3, **{'as': 'k', 'if': "style=='bar'"}),
      cyl('b_mug', ['0.3*L*(k-1)',0.264,0.04], ['0.3*L*(k-1)',0.3,0.04], 0.022, 'mug', repeat=3, **{'as': 'k', 'if': "style=='bar'"}),
      box('b_panel', ['L*0.55*(2*k-1)',0.12,0.073], ['L*0.55',0.09,0.004], 'wood2', repeat=2, **{'as': 'k', 'if': "style=='bar'"})]
    for q in parts:
        if q['id'] == 't_pole': q['from'] = ['L*(k*2-1)', 0.0, 0.08]
    return recipe('workshop.counter', 'Mostrador y puesto', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', brass='bronze', gold='gold', awn1='$awn1', awn2='$awn2', fruit='cloth_red', fruit2='cloth_ochre', mug='leather'),
      vars={'L': '0.25*length'}, tags=['mostrador', 'tienda', 'puesto', 'taberna'])

for f, c in [(stove, 'cocina'), (oven, 'cocina'), (sink, 'cocina'), (pantry, 'cocina'), (fridge, 'cocina'), (bathtub, 'bano'), (basin, 'bano'), (toilet, 'bano'),
             (anvil, 'taller'), (forge, 'taller'), (loom, 'taller'), (spinning_wheel, 'taller'), (alchemy, 'taller'), (workbench, 'taller'), (counter, 'taller')]:
    add_recipe(f(), 'mobiliario/' + c, f.__name__)
