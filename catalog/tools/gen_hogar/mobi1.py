from lib import *
import json, os
OLD = os.path.dirname(os.path.abspath(__file__)) + '/old/'
def old(name, cat):
    r = json.load(open(OLD + name + '.json'))
    if isinstance(r, list): r = r[0]
    add_recipe(r, cat, name)
old('chair_base', 'mobiliario/sillas'); old('chair', 'mobiliario/sillas')
old('armchair', 'mobiliario/sofas'); old('sofa', 'mobiliario/sofas'); old('table', 'mobiliario/mesas')
def A(s): return {'if': s}
IDLE = anim('idle', 'static')
ALL = lambda **k: M(**k)

def throne():
    p = [E('mat', 'Material', [('wood', 'Madera oscura'), ('wood_light', 'Madera clara'), ('stone', 'Piedra'), ('gold', 'Oro'), ('iron', 'Hierro'), ('bark', 'Corteza')], 'wood', 'material'),
         METAL('gold', 'trim'), CLOTH('cloth_red', 'cloth', 'Cojín'), F('back_height', 'Altura del respaldo', 1.0, 0.7, 1.6), B('steps', 'Con peldaños', True), B('crown', 'Remate', True)]
    parts = [box('step1', [0,0.02,0.04], ['w+0.1',0.02,'d+0.12'], 'mat', **A('steps')),
      box('step2', [0,0.055,0.0], ['w+0.05',0.018,'d+0.06'], 'mat', **A('steps')),
      box('base', [0,'sh*0.5+z0',0], ['w','sh*0.5','d'], 'mat'),
      box('cushion', [0,'sh+z0+0.02',0.015], ['w-0.03',0.02,'d-0.04'], 'cloth', round=0.01),
      box('back', [0,'sh+z0+bh',"-d+0.03"], ['w-0.01','bh',0.03], 'mat'),
      ell('back_top', [0,'sh+z0+bh*2',"-d+0.03"], ['w-0.01',0.05,0.03], 'mat', **A('crown')),
      box('back_inlay', [0,'sh+z0+bh*1.1',"-d+0.062"], ['w-0.05','bh*0.7',0.006], 'cloth'),
      box('arm', ['w+0.015','sh+z0+0.08',0.0], [0.03,0.08,'d'], 'mat', mirror='x'),
      ell('arm_end', ['w+0.015','sh+z0+0.165','d-0.02'], [0.032,0.032,0.032], 'trim', mirror='x'),
      cone('finial', ['w-0.02','sh+z0+bh*2+0.03',"-d+0.03"], ['w-0.02','sh+z0+bh*2+0.11',"-d+0.03"], 0.025, 'trim', mirror='x', **A('crown')),
      ell('crest', [0,'sh+z0+bh*2+0.07',"-d+0.03"], [0.032,0.04,0.02], 'trim', **A('crown')),
      box('trim_line', [0,'sh*0.45+z0','d+0.003'], ['w+0.003',0.012,0.004], 'trim')]
    return recipe('furniture.throne', 'Trono', p, {'root': {}}, parts, M(mat='$mat', trim='$trim', cloth='$cloth'),
      vars={'w': '0.2', 'd': '0.17', 'sh': '0.22', 'bh': '0.17*back_height', 'z0': 'steps ? 0.07 : 0'}, tags=['trono', 'silla', 'rey'])

def stool():
    p = [E('style', 'Forma', [('round', 'Redondo de tres patas'), ('square', 'Cuadrado'), ('bar', 'De barra alto'), ('stump', 'Tocón')], 'round'), WOOD(), CLOTH('cloth_red', 'cloth', 'Cojín'),
         B('cushion', 'Cojín', False), F('height', 'Altura', 1.0, 0.6, 1.5)]
    parts = [cyl('r_seat', [0,'sh',0], [0,'sh+0.03',0], 0.11, 'wood', **A("style=='round' || style=='bar'")),
      cap('r_leg', ['0.09*cos(k*120+30)',0,'0.09*sin(k*120+30)'], ['0.06*cos(k*120+30)','sh','0.06*sin(k*120+30)'], 0.018, 'wood', repeat=3, **{'as': 'k', 'if': "style=='round' || style=='bar'"}),
      cyl('b_ring', [0,'sh*0.4',0], [0,'sh*0.4+0.012',0], 0.088, 'wood', **A("style=='bar'")),
      box('s_seat', [0,'sh+0.015',0], [0.11,0.018,0.11], 'wood', **A("style=='square'")),
      box('s_leg', [0.09,'sh*0.5',0.09], [0.018,'sh*0.5',0.018], 'wood', mirror='xz', **A("style=='square'")),
      box('s_rail', [0,'sh*0.6',0.09], [0.09,0.012,0.012], 'wood', mirror='z', **A("style=='square'")),
      cyl('t_log', [0,0,0], [0,'sh+0.02',0], 0.12, 'bark', **A("style=='stump'")),
      cyl('t_top', [0,'sh+0.02',0], [0,'sh+0.03',0], 0.116, 'wood2', **A("style=='stump'")),
      cyl('cush', [0,'sh+0.03',0], [0,'sh+0.055',0], 0.1, 'cloth', **A("cushion && style!='square' && style!='stump'")),
      box('cush_s', [0,'sh+0.04',0], [0.1,0.02,0.1], 'cloth', **A("cushion && style=='square'"))]
    return recipe('furniture.stool', 'Taburete', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', bark='bark', cloth='$cloth'),
      vars={'sh': "style=='bar' ? 0.3*height : (style=='stump' ? 0.12*height : 0.17*height)"}, tags=['taburete', 'asiento'])

def bench():
    p = [E('style', 'Estilo', [('plank', 'De tablones'), ('log', 'De tronco'), ('pew', 'Banco de iglesia'), ('park', 'De parque')], 'plank'), F('length', 'Largo', 1.0, 0.6, 2.0), WOOD(), METAL('iron')]
    parts = [box('p_seat', [0,'sh',0], ['L',0.02,0.085], 'wood', **A("style=='plank'")),
      box('p_leg', ['L-0.04','sh*0.5',0], [0.016,'sh*0.5',0.07], 'wood', mirror='x', **A("style=='plank'")),
      box('p_brace', [0,'sh*0.4',0], ['L-0.05',0.012,0.012], 'wood', **A("style=='plank'")),
      cyl('l_log', ['-L','sh*0.9',0], ['L','sh*0.9',0], 0.075, 'bark', **A("style=='log'")),
      cyl('l_top', ['-L','sh*0.9',-0.01], ['L','sh*0.9+0.02',0.0], 0.062, 'wood2', **A("style=='log' && px>=32")),
      box('l_stub', ['L*0.75','sh*0.3',0], [0.04,'sh*0.3',0.05], 'bark', mirror='x', **A("style=='log'")),
      box('w_seat', [0,'sh',0.01], ['L',0.018,0.1], 'wood', **A("style=='pew'")),
      box('w_end', ['L+0.01','sh*1.5',0], [0.02,'sh*1.5',0.12], 'wood', mirror='x', **A("style=='pew'")),
      box('w_back', [0,'sh*2.1',-0.1], ['L',0.1,0.016], 'wood', **A("style=='pew'")),
      box('w_rail', [0,'sh*3.2',-0.1], ['L+0.01',0.016,0.02], 'wood2', **A("style=='pew'")),
      box('k_slat', [0,'sh+0.005','0.045*(k-1)'], ['L',0.011,0.02], 'wood', repeat=3, **{'as': 'k', 'if': "style=='park'"}),
      box('k_back', [0,'sh+0.07+0.04*k',-0.085], ['L',0.014,0.01], 'wood', repeat=2, rot=[-12,0,0], **{'as': 'k', 'if': "style=='park'"}),
      box('k_end', ['L-0.01','sh*0.5',0], [0.012,'sh*0.5',0.09], 'metal', mirror='x', **A("style=='park'")),
      box('k_arm', ['L-0.01','sh+0.06',0.0], [0.012,0.012,0.085], 'metal', mirror='x', **A("style=='park'")),
      box('k_backpost', ['L-0.01','sh+0.08',-0.085], [0.012,0.08,0.012], 'metal', mirror='x', **A("style=='park'"))]
    return recipe('furniture.bench', 'Banco', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', bark='bark', metal='$metal'),
      vars={'L': '0.25*length', 'sh': "style=='pew' ? 0.1 : 0.11"}, tags=['banco', 'asiento'])

def chair_rustic():
    p = [E('style', 'Estilo', [('branch', 'De ramas'), ('stump', 'De tocón con respaldo'), ('folding', 'Plegable de campaña')], 'branch'), WOOD('bark'), CLOTH('cloth_ochre', 'cloth', 'Lona')]
    parts = [cyl('b_seat', [0,0.17,0], [0,0.2,0], 0.115, 'wood2', **A("style=='branch'")),
      cap('b_leg', ['0.09*cos(k*120+90)',0,'0.09*sin(k*120+90)'], ['0.07*cos(k*120+90)',0.18,'0.07*sin(k*120+90)'], 0.02, 'wood', repeat=3, **{'as': 'k', 'if': "style=='branch'"}),
      cap('b_post', ['-0.08',0.2,-0.09], ['-0.1',0.46,-0.11], 0.016, 'wood', mirror='x', **A("style=='branch'")),
      cap('b_top', ['-0.1',0.45,-0.11], ['0.1',0.47,-0.11], 0.016, 'wood', **A("style=='branch'")),
      cap('b_mid', ['-0.09',0.33,-0.1], ['0.09',0.34,-0.1], 0.013, 'wood', **A("style=='branch'")),
      cyl('s_log', [0,0,0], [0,0.2,0], 0.13, 'wood', **A("style=='stump'")),
      cyl('s_top', [0,0.2,0], [0,0.21,0], 0.125, 'wood2', **A("style=='stump'")),
      box('s_back', [0,0.3,-0.12], [0.12,0.12,0.022], 'wood', rot=[-8,0,0], **A("style=='stump'")),
      box('f_seat', [0,0.18,0], [0.12,0.008,0.1], 'cloth', **A("style=='folding'")),
      cap('f_leg_a', [0.1,0.0,0.1], [-0.1,0.18,-0.08], 0.011, 'metal', **A("style=='folding'")),
      cap('f_leg_b', [-0.1,0.0,0.1], [0.1,0.18,-0.08], 0.011, 'metal', **A("style=='folding'")),
      box('f_back', [0,0.32,-0.09], [0.12,0.1,0.008], 'cloth', rot=[-12,0,0], **A("style=='folding'")),
      cap('f_post', [0.12,0.18,-0.08], [0.12,0.42,-0.1], 0.01, 'metal', mirror='x', **A("style=='folding'"))]
    return recipe('furniture.chair_rustic', 'Silla rústica', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', cloth='$cloth', metal='iron'), tags=['silla', 'rústica'])

def ottoman():
    p = [E('style', 'Forma', [('pouf', 'Puf redondo'), ('box', 'Otomana cuadrada'), ('tufted', 'Banqueta acolchada')], 'pouf'), CLOTH('cloth_purple', 'cloth', 'Tela'), WOOD(), F('height', 'Altura', 1.0, 0.6, 1.5)]
    parts = [ell('pouf', [0,'0.1*h',0], [0.13,'0.1*h',0.13], 'cloth', **A("style=='pouf'")),
      cyl('pouf_top', [0,'0.18*h',0], [0,'0.2*h',0], 0.07, 'cloth2', **A("style=='pouf'")),
      box('b_box', [0,'0.1*h',0], [0.13,'0.1*h',0.13], 'cloth', round=0.015, **A("style=='box'")),
      box('b_pad', [0,'0.21*h',0], [0.115,0.015,0.115], 'cloth2', round=0.01, **A("style=='box'")),
      box('t_pad', [0,'0.14*h',0], [0.2,0.045,0.1], 'cloth', round=0.02, **A("style=='tufted'")),
      box('t_leg', [0.17,0.05,0.07], [0.02,0.05,0.02], 'wood', mirror='xz', **A("style=='tufted'")),
      ell('t_btn', ['-0.1+0.1*k','0.19*h',0], [0.012,0.008,0.012], 'wood', repeat=3, **{'as': 'k', 'if': "style=='tufted'"}),
      box('trim', [0,'0.03*h',0.131], [0.13,0.012,0.004], 'wood', **A("style=='box'"))]
    return recipe('furniture.ottoman', 'Puf', p, {'root': {}}, parts, M(cloth='$cloth', cloth2='$cloth', wood='$wood'), vars={'h': 'height'}, tags=['puf', 'otomana'])

def desk():
    p = [E('style', 'Estilo', [('writing', 'Escritorio'), ('secretary', 'Secreter con estantes'), ('school', 'Pupitre')], 'writing'), WOOD(), B('items', 'Con objetos', True), F('width', 'Anchura', 1.0, 0.7, 1.5)]
    parts = [box('top', [0,'th',0], ['w',0.016,0.11], 'wood', **A("style!='school'")),
      box('leg', ['w-0.02','th*0.5',0.09], [0.016,'th*0.5',0.016], 'wood', mirror='xz', **A("style=='secretary'")),
      box('ped', ['w-0.05','th*0.5',0], [0.05,'th*0.5',0.1], 'wood', **A("style=='writing'")),
      box('ped_dr', ['w-0.05','th*0.25',0.102], [0.044,0.022,0.004], 'wood2', **A("style=='writing'")),
      box('ped_dr2', ['w-0.05','th*0.65',0.102], [0.044,0.022,0.004], 'wood2', **A("style=='writing'")),
      box('leg_l', ['-w+0.02','th*0.5',0.0], [0.016,'th*0.5',0.09], 'wood', **A("style=='writing'")),
      box('s_body', [0,'th*0.5',0.0], ['w-0.02','th*0.5',0.1], 'wood', **A("style=='secretary'")),
      box('s_hutch', [0,'th+0.14',-0.08], ['w-0.01',0.14,0.03], 'wood', **A("style=='secretary'")),
      box('s_shelf', [0,'th+0.13','-0.05'], ['w-0.03',0.008,0.03], 'wood2', **A("style=='secretary'")),
      box('s_top', [0,'th+0.285',-0.08], ['w+0.005',0.01,0.04], 'wood2', **A("style=='secretary'")),
      box('d_desk', [0,'th',0], [0.12,0.014,0.1], 'wood', rot=[-12,0,0], **A("style=='school'")),
      box('d_seat', [0,0.1,0.2], [0.11,0.012,0.06], 'wood2', **A("style=='school'")),
      box('d_leg', [0.1,'th*0.5',0], [0.012,'th*0.5',0.09], 'metal', mirror='x', **A("style=='school'")),
      box('d_leg2', [0.1,0.05,0.2], [0.012,0.05,0.012], 'metal', mirror='x', **A("style=='school'")),
      box('book', ['-w*0.5','th+0.02',0.0], [0.04,0.012,0.03], 'red', **A('items')),
      box('paper', ['w*0.2','th+0.011',0.02], [0.04,0.002,0.05], 'paper', rot=[0,15,0], **A('items')),
      cyl('ink', ['w*0.55','th+0.008',-0.04], ['w*0.55','th+0.03',-0.04], 0.014, 'inkc', **A('items')),
      cap('quill', ['w*0.55','th+0.03',-0.04], ['w*0.62','th+0.09',-0.07], 0.004, 'paper', **A('items'))]
    return recipe('furniture.desk', 'Escritorio', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', metal='iron', red='cloth_red', paper='paper', inkc='ink'),
      vars={'w': '0.2*width', 'th': "style=='school' ? 0.19 : 0.25"}, tags=['escritorio', 'mesa'])

def nightstand():
    p = [E('style', 'Estilo', [('drawer', 'Con cajón'), ('cabinet', 'Con puerta'), ('tripod', 'Velador de tres patas')], 'drawer'), WOOD(), B('candle', 'Con vela', True), METAL('bronze')]
    parts = [box('d_body', [0,'0.1',0], [0.09,'0.1',0.08], 'wood', **A("style=='drawer'")),
      box('d_front', [0,'0.15',0.082], [0.075,0.035,0.004], 'wood2', **A("style=='drawer'")),
      box('d_front2', [0,'0.07',0.082], [0.075,0.035,0.004], 'wood2', **A("style=='drawer'")),
      ell('d_knob', [0,'0.15',0.09], [0.012,0.012,0.008], 'metal', **A("style=='drawer'")),
      ell('d_knob2', [0,'0.07',0.09], [0.012,0.012,0.008], 'metal', **A("style=='drawer'")),
      box('c_body', [0,'0.11',0], [0.095,'0.11',0.08], 'wood', **A("style=='cabinet'")),
      box('c_door', [0,'0.11',0.082], [0.075,0.085,0.004], 'wood2', **A("style=='cabinet'")),
      box('c_gap', [0,'0.11',0.0845], [0.077,0.087,0.002], 'dk', **A("style=='cabinet'")),
      box('c_door2', [0,'0.11',0.0865], [0.068,0.078,0.002], 'wood2', **A("style=='cabinet'")),
      ell('c_knob', [0.05,'0.11',0.09], [0.012,0.012,0.008], 'metal', **A("style=='cabinet'")),
      box('c_foot', [0.08,0.015,0.065], [0.014,0.015,0.014], 'wood', mirror='xz', **A("style=='cabinet'")),
      cyl('t_top', [0,'0.19',0], [0,'0.205',0], 0.1, 'wood', **A("style=='tripod'")),
      cap('t_leg', ['0.08*cos(k*120)',0,'0.08*sin(k*120)'], ['0.04*cos(k*120)','0.19','0.04*sin(k*120)'], 0.014, 'wood', repeat=3, **{'as': 'k', 'if': "style=='tripod'"}),
      cyl('t_shelf', [0,0.07,0], [0,0.08,0], 0.06, 'wood2', **A("style=='tripod'")),
      box('top', [0,'0.205',0], [0.1,0.012,0.09], 'wood', **A("style!='tripod'")),
      cyl('dish', [0,'th',0], [0,'th+0.012',0], 0.04, 'metal', **A('candle')),
      cyl('wax', [0,'th+0.012',0], [0,'th+0.08',0], 0.02, 'wax', **A('candle')),
      ell('fl', [0,'th+0.095',0], [0.014,0.022,0.014], 'flame', **A('candle'))]
    return recipe('furniture.nightstand', 'Mesita de noche', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', dk='ink', metal='$metal', wax='cloth_linen', **FLAME),
      vars={'th': "style=='tripod' ? 0.215 : 0.217"}, tags=['mesita', 'noche'])

def banquet():
    p = [F('length', 'Largo', 1.0, 0.6, 1.8), WOOD(), B('benches', 'Con bancos', True), B('cloth', 'Mantel', False), CLOTH('cloth_linen', 'cloth_color', 'Color del mantel'), B('feast', 'Banquete servido', False), E('legs', 'Patas', [('trestle', 'Caballetes'), ('slab', 'Tablones')], 'trestle')]
    parts = [box('top', [0,'th',0], ['L',0.018,0.1], 'wood'),
      box('trestle', ['L*0.62','th*0.5',0], [0.014,'th*0.5',0.08], 'wood', mirror='x', **A("legs=='trestle'")),
      box('foot', ['L*0.62',0.01,0], [0.02,0.01,0.1], 'wood', mirror='x', **A("legs=='trestle'")),
      box('stretcher', [0,'th*0.35',0], ['L*0.62',0.01,0.01], 'wood', **A("legs=='trestle'")),
      box('slab', ['L*0.8','th*0.5',0], [0.02,'th*0.5',0.095], 'wood', mirror='x', **A("legs=='slab'")),
      box('cloth_t', [0,'th+0.012',0], ['L*1.02',0.008,0.104], 'cl', **A('cloth')),
      box('cloth_drop', [0,'th-0.02',0.103], ['L*1.0',0.03,0.004], 'cl', **A('cloth')),
      box('bench', [0,0.09,'0.2'], ['L*0.9',0.012,0.045], 'wood2', mirror='z', **A('benches')),
      box('bench_leg', ['L*0.7',0.045,'0.2'], [0.012,0.045,0.04], 'wood2', mirror='xz', **A('benches')),
      cyl('plate', ['L*0.2*(k-1.5)*1.2','th+0.02',0.05*0+0.05], ['L*0.2*(k-1.5)*1.2','th+0.026',0.05], 0.03, 'pewter', repeat=4, **{'as': 'k', 'if': 'feast'}),
      cyl('plate2', ['L*0.2*(k-1.5)*1.2','th+0.02',-0.05], ['L*0.2*(k-1.5)*1.2','th+0.026',-0.05], 0.03, 'pewter', repeat=4, **{'as': 'k', 'if': 'feast'}),
      ell('roast', [0,'th+0.045',0], [0.06,0.03,0.04], 'roast', **A('feast')),
      cyl('goblet', ['L*0.2*(k-1.5)*1.2+0.02','th+0.02',0.0], ['L*0.2*(k-1.5)*1.2+0.02','th+0.07',0.0], 0.012, 'gold', repeat=4, **{'as': 'k', 'if': 'feast'}),
      ell('fruit', ['L*0.4','th+0.035',0.0], [0.03,0.025,0.03], 'cloth_red', **A('feast'))]
    return recipe('furniture.banquet', 'Mesa de banquete', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', cl='$cloth_color', pewter='metal', roast='leather', gold='gold', cloth_red='cloth_red'),
      vars={'L': '0.3*length', 'th': '0.2'}, tags=['mesa', 'banquete', 'taberna'])

for f, c in [(throne, 'sillas'), (stool, 'sillas'), (bench, 'sillas'), (chair_rustic, 'sillas'), (ottoman, 'sofas'), (desk, 'mesas'), (nightstand, 'mesas'), (banquet, 'mesas')]:
    add_recipe(f(), 'mobiliario/' + c, f.__name__)
