from lib import *
def A(s): return {'if': s}
IDLE = anim('idle', 'static')
def WH(bone, R='R', w='0.012', cond=None, spokes=2, tyre='tyre', hub='hub', thin=False):
    c = A(cond) if cond else {}
    parts = [cyl(bone + '_tyre', [f'-({w})', 0, 0], [w, 0, 0], R, tyre, bone=bone, **c),
             cyl(bone + '_hub', [f'-({w})*1.25', 0, 0], [f'({w})*1.25', 0, 0], f'({R})*0.5', hub, bone=bone, **c)]
    for k in range(spokes):
        parts.append(box(f'{bone}_x{k}', [0, 0, 0], [f'({w})*1.3', f'({R})*0.85', f'({R})*0.09'], 'hubd', bone=bone, rot=[k * 180 / spokes + 0, 0, 0], **c))
    return parts
def DRIVE(wheels, body='body', deg='90*speed', bob=0.005, rock=0.6, freq=2, fps=8):
    return anim('drive', 'drive', 8, fps, wheels=wheels, body=[body], axis='x', degrees=deg, bob=bob, rock=rock, freq=freq)
SPEED = F('speed', 'Velocidad de las ruedas', 1.0, 0.5, 2.0, 'animación')
VM = dict(tyre='rubber', hub='metal', hubd='iron')
def wheel_bones(items):
    return {n: {'parent': 'root', 'pos': pos} for n, pos in items}

# ================= MEDIEVAL
def wheelbarrow():
    p = [E('tray', 'Cajón', [('wood', 'Madera oscura'), ('wood_light', 'Madera clara'), ('iron', 'Hierro')], 'wood', 'material'), WOOD('wood_light', 'frame'),
         E('load', 'Carga', [('none', 'Vacía'), ('dirt', 'Tierra'), ('stones', 'Piedras'), ('hay', 'Heno'), ('logs', 'Leña')], 'none', 'carga'), SPEED]
    parts = [box('tray_bot', [0,0.12,-0.02], [0.07,0.008,0.1], 'tray', bone='body'),
      box('tray_side', [0.085,0.15,-0.02], [0.008,0.035,0.1], 'tray', bone='body', rot=[0,0,-14], mirror='x'),
      box('tray_front', [0,0.15,0.09], [0.08,0.035,0.008], 'tray', bone='body', rot=[18,0,0]),
      box('tray_back', [0,0.15,-0.13], [0.07,0.035,0.008], 'tray', bone='body'),
      cap('handle', [0.06,0.12,-0.1], [0.07,0.12,-0.34], 0.011, 'frame', bone='body', mirror='x'),
      box('grip', [0.07,0.12,-0.33], [0.012,0.012,0.04], 'frame', bone='body', mirror='x'),
      cap('leg', [0.06,0.12,-0.2], [0.06,0.0,-0.23], 0.011, 'frame', bone='body', mirror='x'),
      cap('fork', [0.05,0.12,0.04], [0.05,0.07,0.22], 0.01, 'frame', bone='body', mirror='x'),
      ell('dirt', [0,0.17,-0.02], [0.065,0.04,0.09], 'dirt', bone='body', **A("load=='dirt'")),
      ell('stone', ['0.04*(k%2*2-1)',0.18,'-0.07+0.05*k'], [0.035,0.03,0.035], 'stone', bone='body', repeat=4, **{'as': 'k', 'if': "load=='stones'"}),
      ell('hay', [0,0.19,-0.02], [0.08,0.06,0.1], 'straw', bone='body', **A("load=='hay'")),
      cyl('log', ['-0.045+0.045*k',0.18,-0.13], ['-0.045+0.045*k',0.2,0.08], 0.03, 'frame', bone='body', repeat=3, **{'as': 'k', 'if': "load=='logs'"})]
    parts += WH('wheel', 0.075, 0.012, **{}) 
    return recipe('vehicle.wheelbarrow', 'Carretilla', p, {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0, 0]}, 'wheel': {'parent': 'root', 'pos': [0, 0.075, 0.22]}}, parts,
      M(tray='$tray', frame='$frame', dirt='dirt_rich', stone='stone', straw='straw', **VM), [IDLE, DRIVE(['wheel'])], tags=['vehículo', 'carretilla', 'ruedas'])

def wagon():
    p = [B('cover', 'Con toldo', False), E('cargo', 'Carga', [('none', 'Vacía'), ('hay', 'Heno'), ('barrels', 'Barriles'), ('crates', 'Cajas'), ('sacks', 'Sacos')], 'none', 'carga'),
         F('length', 'Largo', 1.0, 0.7, 1.5), WOOD('wood_light'), CLOTH('cloth_linen', 'canvas', 'Lona'), B('seat', 'Pescante', True), SPEED]
    parts = [box('bed', [0,0.1,0], ['W',0.012,'L'], 'wood', bone='body'),
      box('side', ['W',0.15,0], [0.008,0.045,'L'], 'wood2', bone='body', mirror='x'),
      box('endb', [0,0.15,'-L'], ['W',0.045,0.008], 'wood2', bone='body'),
      box('endf', [0,0.15,'L'], ['W',0.045,0.008], 'wood2', bone='body', **A('!seat')),
      box('seat_b', [0,0.22,'L*0.85'], ['W',0.012,0.04], 'wood2', bone='body', **A('seat')),
      box('seat_back', [0,0.27,'L*0.85-0.04'], ['W',0.04,0.008], 'wood2', bone='body', **A('seat')),
      box('seat_s', ['W-0.01',0.16,'L*0.85'], [0.01,0.06,0.04], 'wood', bone='body', mirror='x', **A('seat')),
      box('axle_f', [0,0.065,'L*0.7'], ['W+0.02',0.01,0.01], 'iron', bone='body'),
      box('axle_r', [0,0.065,'-L*0.6'], ['W+0.02',0.01,0.01], 'iron', bone='body'),
      cyl('tongue', [0,0.08,'L*0.8'], [0,0.1,'L+0.2'], 0.012, 'wood2', bone='body'),
      box('yoke', [0,0.1,'L+0.2'], [0.07,0.012,0.012], 'wood2', bone='body'),
      cyl('rib', ['W*(k*2-1)*0.0+0',0.15,'L*(k-1.5)*0.62'], ['0',0.15,'L*(k-1.5)*0.62'], 0.001, 'wood', bone='body', **A('false')),
      ell('canvas', [0,0.24,'-L*0.1'], ['W+0.012',0.17,'L*0.8'], 'canvas', bone='body', **A('cover')),
      box('cover_cut', [0,0.1,'-L*0.1'], ['W*1.2',0.1,'L*0.8'], 'canvas', bone='body', **A('false')),
      ell('hay', [0,0.2,'-L*0.2'], ['W',0.1,'L*0.8'], 'straw', bone='body', **A("cargo=='hay' && !cover")),
      cyl('barrel', ['W*0.5*(k%2*2-1)',0.12,'L*0.5*(floor(k/2)-0.5)'], ['W*0.5*(k%2*2-1)',0.27,'L*0.5*(floor(k/2)-0.5)'], 0.07, 'barrelc', bone='body', repeat=4, **{'as': 'k', 'if': "cargo=='barrels' && !cover"}),
      box('crate', ['W*0.5*(k%2*2-1)',0.16,'L*0.5*(floor(k/2)-0.5)'], [0.07,0.07,0.07], 'wood3', bone='body', repeat=4, **{'as': 'k', 'if': "cargo=='crates' && !cover"}),
      ell('sack', ['W*0.5*(k%2*2-1)',0.17,'L*0.5*(floor(k/2)-0.5)'], [0.07,0.07,0.08], 'sackc', bone='body', repeat=4, **{'as': 'k', 'if': "cargo=='sacks' && !cover"})]
    parts = [q for q in parts if q['id'] not in ('rib', 'cover_cut')]
    for n, x, z in [('wfl', 'W+0.03', 'L*0.7'), ('wfr', '-W-0.03', 'L*0.7'), ('wrl', 'W+0.03', '-L*0.6'), ('wrr', '-W-0.03', '-L*0.6')]:
        parts += WH(n, '0.075*1.2' if 'r' in n[1:2] and False else '0.08', 0.012)
    wb = {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0, 0]}}
    for n, x, z in [('wfl', 'W+0.03', 'L*0.7'), ('wfr', '-W-0.03', 'L*0.7'), ('wrl', 'W+0.03', '-L*0.6'), ('wrr', '-W-0.03', '-L*0.6')]: wb[n] = {'parent': 'root', 'pos': [x, 0.08, z]}
    return recipe('vehicle.wagon', 'Carro de heno y carromato', p, wb, parts, M(wood='$wood', wood2='wood', wood3='wood_light', iron='iron', canvas='$canvas', straw='straw', barrelc='wood', sackc='leather', **VM),
      [IDLE, DRIVE(['wfl', 'wfr', 'wrl', 'wrr'], deg='90*speed', bob=0.006)], vars={'W': '0.13', 'L': '0.3*length'}, tags=['vehículo', 'carro', 'carromato'])

def carriage():
    p = [E('style', 'Estilo', [('noble', 'Carruaje noble'), ('stage', 'Diligencia'), ('hearse', 'Coche fúnebre')], 'noble'), CLOTH('cloth_red', 'paint', 'Pintura'), METAL('gold', 'trim'), B('lamps', 'Faroles', True), SPEED]
    parts = [box('floor', [0,0.11,0], [0.11,0.012,0.2], 'paintd', bone='body'),
      box('cab', [0,'0.2',-0.02], [0.1,0.1,'cl'], 'paint', bone='body', round=0.02, **A("style!='hearse'")),
      ell('roof', [0,0.31,-0.02], [0.11,0.04,'cl+0.01'], 'paintd', bone='body', **A("style=='noble'")),
      box('roof_s', [0,0.305,-0.02], [0.11,0.012,'cl+0.015'], 'paintd', bone='body', **A("style=='stage'")),
      box('rack', [0,0.325,-0.05], [0.08,0.02,0.1], 'wood', bone='body', **A("style=='stage'")),
      box('win', [0.102,0.22,-0.02], [0.004,0.04,'cl*0.6'], 'glass', bone='body', mirror='x', **A("style!='hearse'")),
      box('door_l', [0.103,0.19,-0.02], [0.003,0.075,0.002], 'ink', bone='body', mirror='x', **A("style!='hearse'")),
      box('h_body', [0,0.17,-0.04], [0.1,0.06,0.17], 'ink', bone='body', **A("style=='hearse'")),
      box('h_glass', [0.102,0.19,-0.04], [0.004,0.04,0.14], 'glass', bone='body', mirror='x', **A("style=='hearse'")),
      box('h_roof', [0,0.24,-0.04], [0.105,0.012,0.175], 'trimm', bone='body', **A("style=='hearse'")),
      cyl('h_post', ['0.09*(2*k-1)',0.25,'-0.2+0.13*j'], ['0.09*(2*k-1)',0.29,'-0.2+0.13*j'], 0.012, 'trimm', bone='body', **A('false')),
      box('seat', [0,0.2,0.22], [0.09,0.012,0.04], 'wood', bone='body'),
      box('seat_front', [0,0.15,0.26], [0.09,0.05,0.006], 'paintd', bone='body'),
      ell('driver', [0,0.27,0.22], [0.03,0.05,0.025], 'cloth2', bone='body'),
      ell('driver_h', [0,0.33,0.22], [0.022,0.022,0.022], 'skin', bone='body'),
      cyl('hat', [0,0.345,0.22], [0,0.38,0.22], 0.022, 'ink', bone='body'),
      box('axle_f', [0,0.07,0.17], [0.13,0.008,0.008], 'iron', bone='body'), box('axle_r', [0,0.07,-0.16], [0.13,0.008,0.008], 'iron', bone='body'),
      cyl('pole', [0,0.09,0.2], [0,0.1,0.52], 0.012, 'wood', bone='body'), box('yoke', [0,0.1,0.52], [0.08,0.012,0.012], 'wood', bone='body'),
      cyl('lamp', [0.1,0.25,0.2], [0.1,0.29,0.2], 0.014, 'trimm', bone='body', mirror='x', **A('lamps')),
      ell('lamp_f', [0.1,0.31,0.2], [0.014,0.018,0.014], 'flame_core', bone='body', mirror='x', **A('lamps')),
      box('trim_l', [0,0.125,0.0], [0.112,0.008,0.2], 'trimm', bone='body')]
    parts = [q for q in parts if q['id'] != 'h_post']
    for n in ('wfl', 'wfr'): parts += WH(n, 0.07, 0.014)
    for n in ('wrl', 'wrr'): parts += WH(n, 0.1, 0.014)
    wb = {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0, 0]}, 'wfl': {'parent': 'root', 'pos': [0.125, 0.07, 0.17]}, 'wfr': {'parent': 'root', 'pos': [-0.125, 0.07, 0.17]},
          'wrl': {'parent': 'root', 'pos': [0.125, 0.1, -0.16]}, 'wrr': {'parent': 'root', 'pos': [-0.125, 0.1, -0.16]}}
    return recipe('vehicle.carriage', 'Carruaje', p, wb, parts, M(paint='$paint', paintd='ink' if False else 'wood', trimm='$trim', glass='glass', ink='ink', wood='wood', cloth2='cloth_blue', skin='skin_1', iron='iron', flame_core=FLAME['flame_core'], **VM),
      [IDLE, DRIVE(['wfl', 'wfr', 'wrl', 'wrr'], bob=0.007, rock=0.8)], vars={'cl': "style=='stage' ? 0.17 : 0.13"}, tags=['vehículo', 'carruaje', 'diligencia'])

def minecart():
    p = [E('ore', 'Mineral', [('none', 'Vacío'), ('gold', 'Oro'), ('coal', 'Carbón'), ('stone', 'Piedra'), ('copper', 'Cobre')], 'none', 'carga'), B('rails', 'Con raíles', True), SPEED]
    parts = [box('tub_bot', [0,0.1,0], [0.09,0.01,0.13], 'cart', bone='body'),
      box('tub_s', [0.11,0.15,0], [0.008,0.05,0.14], 'cart', bone='body', rot=[0,0,-12], mirror='x'),
      box('tub_e', [0,0.15,0.14], [0.1,0.05,0.008], 'cart', bone='body', rot=[-10,0,0], mirror='z'),
      box('rim', [0,0.2,0], [0.12,0.008,0.15], 'rim', bone='body', **A('false')),
      box('band', [0.118,0.14,0], [0.006,0.012,0.14], 'rim', bone='body', mirror='x'),
      box('bump', [0,0.09,0.15], [0.03,0.02,0.015], 'rim', bone='body', mirror='z'),
      ell('ore_gold', [0,0.2,0], [0.09,0.04,0.12], 'goldc', bone='body', **A("ore=='gold'")), ell('ore_coal', [0,0.2,0], [0.09,0.04,0.12], 'coal', bone='body', **A("ore=='coal'")),
      ell('ore_stone', [0,0.2,0], [0.09,0.04,0.12], 'stone', bone='body', **A("ore=='stone'")), ell('ore_cu', [0,0.2,0], [0.09,0.04,0.12], 'copper', bone='body', **A("ore=='copper'")),
      ell('lump', ['0.04*(k-1)',0.235,'0.05*(k%2*2-1)'], [0.03,0.025,0.03], 'orel', bone='body', repeat=3, **{'as': 'k', 'if': "ore!='none'"}),
      box('rail', [0.1,0.008,0], [0.012,0.008,0.4], 'rail', **A('rails'), mirror='x'),
      box('sleeper', [0,0.002,'-0.36+0.12*k'], [0.15,0.006,0.02], 'wood', repeat=7, **{'as': 'k', 'if': 'rails'})]
    parts = [q for q in parts if q['id'] != 'rim']
    parts += [q for n in ('wfl', 'wfr', 'wrl', 'wrr') for q in WH(n, 0.04, 0.01)]
    wb = {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0, 0]}, 'wfl': {'parent': 'root', 'pos': [0.1, 0.05, 0.09]}, 'wfr': {'parent': 'root', 'pos': [-0.1, 0.05, 0.09]},
          'wrl': {'parent': 'root', 'pos': [0.1, 0.05, -0.09]}, 'wrr': {'parent': 'root', 'pos': [-0.1, 0.05, -0.09]}}
    return recipe('vehicle.minecart', 'Vagoneta de mina', p, wb, parts, M(cart='rust', rim='iron', goldc='gold', coal='ink', stone='stone', copper='copper', orel='gold', rail='iron', wood='wood', **VM),
      [IDLE, DRIVE(['wfl', 'wfr', 'wrl', 'wrr'], bob=0.003, rock=0.3)], tags=['vehículo', 'vagoneta', 'mina'])

def sled():
    p = [E('style', 'Estilo', [('kids', 'Trineo infantil'), ('cargo', 'Trineo de carga'), ('dog', 'Trineo de perros')], 'kids'), WOOD(), CLOTH('cloth_red', 'cushion', 'Cojín'), B('load', 'Con carga', False), F('speed', 'Balanceo', 1.0, 0.3, 2.0, 'animación')]
    parts = [cap('runner', [0.08,0.03,'-L'], [0.08,0.03,'L'], 0.014, 'iron', bone='body', mirror='x'),
      cap('runner_up', [0.08,0.03,'L'], [0.08,0.12,'L+0.1'], 0.014, 'iron', bone='body', mirror='x'),
      box('slat', [0,0.07,'L*(k-1.5)*0.6'], [0.1,0.008,0.03], 'wood', bone='body', repeat=4, **{'as': 'k'}),
      box('post', [0.08,0.05,'L*(k*2-1)*0.6'], [0.01,0.03,0.01], 'wood', bone='body', mirror='x', repeat=2, **{'as': 'k'}),
      box('seat', [0,0.1,'-L*0.2'], [0.08,0.015,0.08], 'cushion', bone='body', **A("style=='kids'")),
      box('back', [0,0.15,'-L*0.6'], [0.08,0.06,0.01], 'wood', bone='body', **A("style=='kids'")),
      box('rail', [0.1,0.12,0], [0.008,0.06,'L*0.5'], 'wood', bone='body', mirror='x', **A("style=='cargo'")),
      box('rail_b', [0,0.12,'-L*0.5'], [0.1,0.06,0.008], 'wood', bone='body', **A("style=='cargo'")),
      ell('sack', ['0.05*(k*2-1)',0.15,'-L*0.1'], [0.05,0.05,0.06], 'leather', bone='body', repeat=2, **{'as': 'k', 'if': "load && style!='kids'"}),
      box('box', [0,0.17,'L*0.2'], [0.06,0.05,0.06], 'wood2', bone='body', **A("load && style=='cargo'")),
      box('dog_h', [0,0.16,'-L*0.9'], [0.09,0.1,0.01], 'wood', bone='body', **A("style=='dog'")),
      cap('handlebar', [0.08,0.12,'-L'], [0.08,0.25,'-L-0.08'], 0.01, 'wood', bone='body', mirror='x', **A("style=='dog'")),
      cap('pull', [0,0.08,'L+0.1'], [0,0.1,'L+0.4'], 0.006, 'rope', bone='body', **A("style=='dog'")),
      cyl('pole', [0,0.3,'-L'], [0,0.3,'-L-0.0'], 0.001, 'wood', bone='body', **A('false'))]
    parts = [q for q in parts if q['id'] != 'pole']
    return recipe('vehicle.sled', 'Trineo', p, {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0, 0]}}, parts, M(wood='$wood', wood2='wood_light', iron='iron', cushion='$cushion', leather='leather', rope='rope'),
      [IDLE, anim('slide', 'bob', 8, 8, bones=['body'], amp=0.004, roll=2, pitch=3, freq=2)], vars={'L': '0.3'}, tags=['vehículo', 'trineo', 'nieve'])

# ================= AGUA
def boat():
    p = [F('length', 'Eslora', 1.0, 0.7, 1.6), WOOD(), B('oars', 'Con remos', True), F('swell', 'Oleaje', 1.0, 0, 2, 'animación')]
    parts = [ell('hull', [0,0.01,0], [0.12,0.07,'L'], 'wood', bone='hull'),
      cone('bow', [0,0.04,'L*0.85'], [0,0.07,'L*1.25'], 0.05, 'wood', bone='hull'),
      ell('inside', [0,0.05,0], [0.095,0.035,'L*0.86'], 'dark', bone='hull'),
      box('bench', [0,0.07,'-L*0.15'], [0.1,0.008,0.02], 'wood2', bone='hull'),
      box('bench2', [0,0.07,'L*0.35'], [0.09,0.008,0.02], 'wood2', bone='hull'),
      cap('oar', [0.1,0.09,'-L*0.15'], [0.26,0.02,'-L*0.05'], 0.007, 'wood2', bone='hull', mirror='x', **A('oars')),
      box('blade', [0.26,0.02,'-L*0.05+0.02'], [0.02,0.006,0.045], 'wood2', bone='hull', rot=[0,-10,0], mirror='x', **A('oars'))]
    return recipe('vehicle.boat', 'Bote de remos', p, {'root': {}, 'hull': {'parent': 'root', 'pos': [0, 0.04, 0]}}, parts, M(wood='$wood', dark='bark', wood2='wood_light'),
      [anim('idle', 'bob', 8, 6, bones=['hull'], amp='0.012*swell', roll='3*swell', pitch='2*swell', freq=1)], vars={'L': '0.34*length'}, shadow={'rx': 0.1, 'rz': 0.3}, tags=['vehículo', 'barco', 'agua'])

def raft():
    p = [I('logs', 'Troncos', 5, 3, 8), E('mat', 'Material', [('bark', 'Troncos'), ('wood_light', 'Tablones'), ('leaf_green', 'Bambú')], 'bark', 'material'), B('mast', 'Con mástil y vela', False), B('crate', 'Con carga', False), CLOTH('cloth_linen', 'sail', 'Vela')]
    parts = [cyl('log', ['-0.1+0.2*k/(logs-1)*1.0+0.0','0.03','-L'], ['-0.1+0.2*k/(logs-1)*1.0','0.03','L'], 0.03, 'mat', bone='deck', repeat='logs', **{'as': 'k'}, jitter={'pos': 0.004}),
      cyl('tie', [-0.12,0.06,'L*0.5'], [0.12,0.06,'L*0.5'], 0.012, 'rope', bone='deck'),
      cyl('tie2', [-0.12,0.06,'-L*0.5'], [0.12,0.06,'-L*0.5'], 0.012, 'rope', bone='deck'),
      box('plank', [0,0.075,0], [0.1,0.008,'L*0.6'], 'wood', bone='deck', **A("mat!='wood_light'")),
      cyl('mast_p', [0,0.07,'L*0.4'], [0,0.45,'L*0.4'], 0.012, 'wood', bone='mast', **A('mast')),
      box('sail_b', [0,0.3,'L*0.4-0.02'], [0.001*0+0.003,0.11,0.1], 'sail', bone='mast', **A('mast')),
      box('crate_b', [0.04,0.12,'-L*0.4'], [0.05,0.05,0.05], 'wood', bone='deck', **A('crate')),
      ell('barrel', [-0.05,0.12,'-L*0.3'], [0.04,0.05,0.04], 'wood', bone='deck', **A('crate'))]
    return recipe('vehicle.raft', 'Balsa', p, {'root': {}, 'deck': {'parent': 'root', 'pos': [0, 0.01, 0]}, 'mast': {'parent': 'deck', 'pos': [0, 0.06, 0]}}, parts, M(mat='$mat', rope='rope', wood='wood', sail='$sail'),
      [anim('idle', 'bob', 8, 6, bones=['deck'], amp=0.012, roll=3, pitch=2, freq=1), anim('sail_sway', 'sway', 8, 6, bones=['mast'], amp=4, preset='gentle')], vars={'L': '0.28'}, tags=['vehículo', 'balsa', 'agua'])

def canoe():
    p = [E('style', 'Estilo', [('birch', 'Canoa de corteza'), ('dugout', 'Piragua de tronco'), ('kayak', 'Kayak')], 'birch'), CLOTH('cloth_red', 'paint', 'Color'), B('paddle', 'Con remo', True), F('swell', 'Oleaje', 1.0, 0, 2, 'animación')]
    parts = [ell('hull', [0,0.03,0], [0.1,0.055,0.4], 'hullm', bone='hull', **A("style!='kayak'")),
      ell('k_hull', [0,0.035,0], [0.075,0.045,0.44], 'paint', bone='hull', **A("style=='kayak'")),
      ell('k_deck', [0,0.06,0.0], [0.05,0.015,0.4], 'paint2', bone='hull', **A("style=='kayak'")),
      ell('k_hole', [0,0.07,-0.02], [0.035,0.01,0.07], 'ink', bone='hull', **A("style=='kayak'")),
      ell('inside', [0,0.055,0], [0.078,0.035,0.36], 'dark', bone='hull', **A("style!='kayak'")),
      box('thwart', [0,0.075,'0.15*(k-0.5)*2'], [0.065,0.008,0.012], 'wood', bone='hull', repeat=2, rot=[0,0,0], **{'as': 'k', 'if': "style=='birch'"}),
      cone('tip_f', [0,0.05,0.4], [0,0.09,0.52], 0.03, 'hullm', bone='hull', **A("style=='birch'")),
      cone('tip_b', [0,0.05,-0.4], [0,0.09,-0.52], 0.03, 'hullm', bone='hull', **A("style=='birch'")),
      box('ribs', [0,0.075,'0.1*(k-2)'], [0.066,0.006,0.008], 'wood', bone='hull', repeat=5, **{'as': 'k', 'if': "style=='dugout' && px>=32"}),
      cap('paddle_s', [0.0,0.12,0.0], [0.14,0.01,0.1], 0.008, 'wood', bone='paddle', **A('paddle')),
      box('paddle_b', [0.15,0.0,0.11], [0.025,0.006,0.05], 'wood', bone='paddle', rot=[0,-35,0], **A('paddle'))]
    return recipe('vehicle.canoe', 'Canoa y kayak', p, {'root': {}, 'hull': {'parent': 'root', 'pos': [0, 0.03, 0]}, 'paddle': {'parent': 'hull', 'pos': [0.02, 0.0, 0]}}, parts,
      M(hullm='wood_light', paint='$paint', paint2='$paint', dark='bark', wood='wood', ink='ink'), [anim('idle', 'bob', 8, 6, bones=['hull'], amp='0.01*swell', roll='4*swell', pitch='2*swell', freq=1), anim('paddle', 'sway', 8, 8, bones=['paddle'], amp=14, preset='gentle')], tags=['vehículo', 'canoa', 'agua'])

def sailboat():
    p = [I('sails', 'Velas', 2, 1, 3), CLOTH('cloth_linen', 'sail_c', 'Vela'), WOOD(), CLOTH('cloth_blue', 'stripe', 'Franja'), B('flag', 'Con bandera', True), F('swell', 'Oleaje', 1.0, 0, 2, 'animación')]
    parts = [ell('hull', [0,0.04,0], [0.11,0.07,0.36], 'wood', bone='hull'),
      cone('bow', [0,0.06,0.3], [0,0.08,0.5], 0.06, 'wood', bone='hull'),
      box('deck', [0,0.1,-0.02], [0.09,0.006,0.3], 'deckc', bone='hull'),
      box('stripe', [0,0.08,0.0], [0.112,0.01,0.34], 'stripe', bone='hull', **A('false')),
      box('cabin', [0,0.14,-0.14], [0.06,0.035,0.08], 'deckc', bone='hull'),
      cyl('mast', [0,0.1,0.06], [0,0.52,0.06], 0.014, 'wood', bone='mast'),
      cyl('boom', [0,0.2,0.04], [0,0.2,-0.3], 0.009, 'wood', bone='mast'),
      box('main', [0,0.33,-0.1], [0.004,0.16,0.14], 'sail_c', bone='mast', rot=[-6,0,0]),
      box('jib', [0,0.3,0.28], [0.004,0.13,0.12], 'sail_c', bone='mast', rot=[16,0,0], **A('sails>=2')),
      box('spin', [0,0.42,0.3], [0.004,0.09,0.08], 'stripe', bone='mast', **A('sails>=3')),
      box('flag_p', [0,0.02,-0.03], [0.003,0.02,0.05], 'flagc', bone='flag', **A('flag'))]
    parts = [q for q in parts if q['id'] != 'stripe']
    return recipe('vehicle.sailboat', 'Velero', p, {'root': {}, 'hull': {'parent': 'root', 'pos': [0, 0.04, 0]}, 'mast': {'parent': 'hull', 'pos': [0, 0, 0]}, 'flag': {'parent': 'mast', 'pos': [0, 0.52, 0.06]}}, parts,
      M(wood='$wood', deckc='wood_light', sail_c='$sail_c', stripe='$stripe', flagc='cloth_red'),
      [anim('idle', 'bob', 8, 6, bones=['hull'], amp='0.012*swell', roll='3*swell', pitch='2*swell', freq=1), anim('sail_sway', 'sway', 8, 6, bones=['mast', 'flag'], amp=4, preset='gentle')], tags=['vehículo', 'velero', 'agua'])

def ship():
    p = [E('style', 'Estilo', [('longship', 'Drakkar'), ('galleon', 'Galeón'), ('sloop', 'Balandro')], 'longship'), CLOTH('cloth_red', 'sail_c', 'Vela'), WOOD(), F('swell', 'Oleaje', 1.0, 0, 2, 'animación')]
    parts = [ell('l_hull', [0,0.05,0], [0.11,0.07,0.5], 'wood', bone='hull', **A("style=='longship'")),
      cone('l_bow', [0,0.1,0.45], [0,0.2,0.65], 0.04, 'wood', bone='hull', **A("style=='longship'")),
      cone('l_stern', [0,0.1,-0.45], [0,0.2,-0.62], 0.04, 'wood', bone='hull', **A("style=='longship'")),
      ell('l_head', [0,0.27,0.66], [0.03,0.04,0.05], 'wood2', bone='hull', **A("style=='longship'")),
      ell('l_deck', [0,0.1,0], [0.095,0.02,0.45], 'wood2', bone='hull', **A("style=='longship'")),
      ell('shield', ['0.115*(k%2*2-1)',0.1,'0.1*(floor(k/2)-2)*1.0'], [0.008,0.035,0.035], 'shieldc', bone='hull', repeat=10, **{'as': 'k', 'if': "style=='longship' && px>=32"}),
      cyl('l_mast', [0,0.1,0.0], [0,0.65,0.0], 0.015, 'wood2', bone='mast', **A("style=='longship'")),
      box('l_yard', [0,0.58,0.0], [0.18,0.012,0.012], 'wood2', bone='mast', **A("style=='longship'")),
      box('l_sail', [0,0.42,0.0], [0.17,0.14,0.004], 'sail_c', bone='mast', **A("style=='longship'")),
      box('l_sail_s', [0,0.42,0.003], [0.02,0.14,0.002], 'white', bone='mast', **A("style=='longship'")),
      ell('g_hull', [0,0.1,0], [0.14,0.12,0.5], 'wood', bone='hull', **A("style=='galleon'")),
      cone('g_bow', [0,0.12,0.45], [0,0.14,0.68], 0.06, 'wood', bone='hull', **A("style=='galleon'")),
      box('g_castle', [0,0.26,-0.32], [0.12,0.08,0.16], 'wood2', bone='hull', **A("style=='galleon'")),
      box('g_fore', [0,0.24,0.34], [0.1,0.05,0.1], 'wood2', bone='hull', **A("style=='galleon'")),
      box('g_deck', [0,0.21,0.0], [0.13,0.006,0.3], 'wood', bone='hull', **A("style=='galleon'")),
      box('g_band', [0,0.12,0.0], [0.142,0.012,0.4], 'gold', bone='hull', **A("style=='galleon'")),
      cyl('g_mast1', [0,0.2,0.12], [0,0.82,0.12], 0.016, 'wood2', bone='mast', **A("style=='galleon'")),
      cyl('g_mast2', [0,0.2,-0.12], [0,0.72,-0.12], 0.014, 'wood2', bone='mast', **A("style=='galleon'")),
      box('g_sail1', [0,0.58,0.125], [0.15,0.17,0.004], 'sail_w', bone='mast', **A("style=='galleon'")),
      box('g_sail1b', [0,0.82-0.02,0.125], [0.11,0.07,0.004], 'sail_w', bone='mast', **A("style=='galleon' && false")),
      box('g_sail2', [0,0.5,-0.115], [0.12,0.14,0.004], 'sail_c', bone='mast', **A("style=='galleon'")),
      box('s_hull_p', [0,0.0,0.0], [0.001,0.001,0.001], 'wood', bone='hull', **A('false')),
      ell('s_hull', [0,0.05,0], [0.09,0.07,0.34], 'wood', bone='hull', **A("style=='sloop'")),
      cone('s_bow', [0,0.07,0.3], [0,0.09,0.46], 0.05, 'wood', bone='hull', **A("style=='sloop'")),
      cyl('s_mast', [0,0.1,0.04], [0,0.6,0.04], 0.012, 'wood2', bone='mast', **A("style=='sloop'")),
      box('s_sail', [0,0.36,-0.06], [0.003,0.2,0.11], 'sail_c', bone='mast', **A("style=='sloop'")),
      box('s_jib', [0,0.3,0.24], [0.003,0.13,0.09], 'sail_w', bone='mast', rot=[16,0,0], **A("style=='sloop'")),
      box('flagp', [0,0.0,0.0], [0.001,0.001,0.001], 'wood', bone='mast', **A('false'))]
    parts = [q for q in parts if q['id'] not in ('g_sail1b', 's_hull_p', 'flagp')]
    return recipe('vehicle.ship', 'Barco grande', p, {'root': {}, 'hull': {'parent': 'root', 'pos': [0, 0.04, 0]}, 'mast': {'parent': 'hull', 'pos': [0, 0, 0]}}, parts, M(wood='$wood', wood2='wood_light', sail_c='$sail_c', sail_w='cloth_linen', gold='gold', shieldc='cloth_ochre', white='white'),
      [anim('idle', 'bob', 8, 6, bones=['hull'], amp='0.012*swell', roll='2.5*swell', pitch='1.5*swell', freq=1), anim('sail_sway', 'sway', 8, 6, bones=['mast'], amp=3, preset='gentle')], tags=['vehículo', 'barco', 'drakkar', 'galeón'])

# ================= MODERNO
def bicycle():
    p = [CLOTH('cloth_red', 'paint', 'Cuadro'), E('style', 'Estilo', [('road', 'De paseo'), ('mtb', 'De montaña'), ('cargo', 'De reparto con cesta')], 'road'), B('basket', 'Cesta', False), SPEED]
    parts = [cap('tube_top', [0,0.22,-0.11], [0,0.25,0.1], 0.01, 'paint', bone='body'),
      cap('tube_down', [0,0.1,0.0], [0,0.23,0.11], 0.01, 'paint', bone='body'), cap('seat_tube', [0,0.1,0.0], [0,0.25,-0.11], 0.01, 'paint', bone='body'),
      cap('stay', [0.0,0.1,0.0], [0,0.075,-0.19], 0.008, 'paint', bone='body'), cap('fork', [0,0.075,0.2], [0,0.245,0.1], 0.008, 'paint', bone='body'),
      cap('stem', [0,0.245,0.1], [0,0.29,0.09], 0.008, 'iron', bone='body'),
      cap('bar', [-0.07,0.29,0.09], [0.07,0.29,0.09], 0.008, 'iron', bone='body'),
      cap('grip', [0.065,0.29,0.09], [0.085,0.29,0.09], 0.011, 'rubber', bone='body', mirror='x'),
      cap('post', [0,0.25,-0.11], [0,0.29,-0.12], 0.007, 'iron', bone='body'),
      box('saddle', [0,0.3,-0.12], [0.025,0.012,0.045], 'rubber', bone='body'),
      cyl('pedal', [-0.03,0.1,0.0], [0.03,0.1,0.0], 0.007, 'iron', bone='body'),
      box('basket_b', [0,0.3,0.22], [0.06,0.045,0.05], 'wicker', bone='body', **A("basket || style=='cargo'")),
      box('fender', [0,0.15,-0.19], [0.01,0.004,0.06], 'paint', bone='body', **A("style=='cargo'")),
      cyl('lamp', [0,0.26,0.2], [0,0.28,0.22], 0.012, 'flame_core', bone='body', **A("style=='cargo' && false"))]
    parts = [q for q in parts if q['id'] != 'lamp']
    for n in ('wf', 'wr'): parts += WH(n, 0.1, 0.008, spokes=3, tyre='rubber', hub='iron')
    parts += [box('tire_fat', [0,0,0], [0.001,0.001,0.001], 'rubber', bone='wf', **A('false'))]
    parts = [q for q in parts if q['id'] != 'tire_fat']
    return recipe('vehicle.bicycle', 'Bicicleta', p, {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0, 0]}, 'wf': {'parent': 'root', 'pos': [0, 0.1, 0.2]}, 'wr': {'parent': 'root', 'pos': [0, 0.1, -0.19]}}, parts,
      M(paint='$paint', iron='iron', rubber='rubber', wicker='wicker', hubd='iron', tyre='rubber', hub='metal', flame_core=FLAME['flame_core']), [IDLE, DRIVE(['wf', 'wr'], deg='60*speed', bob=0.004, rock=0.3)], tags=['vehículo', 'bicicleta', 'ruedas'])

def motorbike():
    p = [E('style', 'Estilo', [('street', 'Moto de calle'), ('scooter', 'Scooter'), ('chopper', 'Chopper')], 'street'), CLOTH('cloth_blue', 'paint', 'Pintura'), SPEED]
    parts = [ell('tank', [0,0.2,0.04], [0.05,0.04,0.09], 'paint', bone='body', **A("style!='scooter'")),
      box('engine', [0,0.12,-0.0], [0.045,0.05,0.08], 'iron', bone='body', **A("style!='scooter'")),
      box('seat', [0,0.22,-0.11], [0.045,0.015,0.1], 'rubber', bone='body', **A("style=='street'")),
      box('seat_c', [0,0.2,-0.12], [0.04,0.015,0.1], 'rubber', bone='body', **A("style=='chopper'")),
      cap('fork', [0,0.1,'fz'], [0,0.28,0.12], 0.012, 'metal', bone='body'),
      cap('bar', [-0.1,'0.3','0.115'], [0.1,0.3,0.115], 0.01, 'iron', bone='body'),
      ell('head', [0,0.27,0.17], [0.032,0.032,0.03], 'flame_core', bone='body', **A("style!='chopper' || true")),
      cap('exhaust', [0.055,0.11,0.03], [0.055,0.1,-0.22], 0.016, 'metal', bone='body', **A("style!='scooter'")),
      cap('swing', [0.0,0.1,-0.05], [0.0,0.075,'-0.2'], 0.01, 'iron', bone='body'),
      box('s_body', [0,0.13,-0.0], [0.06,0.08,0.2], 'paint', bone='body', **A("style=='scooter'")),
      box('s_floor', [0,0.09,0.1], [0.06,0.012,0.07], 'rubber', bone='body', **A("style=='scooter'")),
      box('s_front', [0,0.2,0.15], [0.05,0.1,0.03], 'paint', bone='body', **A("style=='scooter'")),
      box('s_seat', [0,0.23,-0.1], [0.05,0.02,0.11], 'rubber', bone='body', **A("style=='scooter'")),
      box('s_rear', [0,0.2,-0.2], [0.05,0.06,0.04], 'paint', bone='body', **A("style=='scooter'")),
      cap('sissy', [0,0.22,-0.2], [0,0.4,-0.24], 0.01, 'iron', bone='body', **A("style=='chopper'"))]
    for n, z in (('wf', 0.2), ('wr', -0.2)): parts += WH(n, '0.09' if True else '0.1', 0.016 if True else 0.01, tyre='rubber', hub='metal')
    return recipe('vehicle.motorbike', 'Motocicleta', p, {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0, 0]}, 'wf': {'parent': 'root', 'pos': [0, 0.09, 'fz']}, 'wr': {'parent': 'root', 'pos': [0, 0.09, -0.2]}}, parts,
      M(paint='$paint', iron='iron', metal='metal', rubber='rubber', hubd='iron', tyre='rubber', hub='metal', flame_core=FLAME['flame_core']), [IDLE, DRIVE(['wf', 'wr'], deg='60*speed', bob=0.003, rock=0.2)], vars={'fz': "style=='chopper' ? 0.28 : 0.2"}, tags=['vehículo', 'moto'])

def car():
    p = [E('style', 'Carrocería', [('compact', 'Utilitario'), ('sedan', 'Berlina'), ('sports', 'Deportivo'), ('van', 'Furgoneta'), ('taxi', 'Taxi')], 'compact'),
         CLOTH('cloth_red', 'paint', 'Pintura'), B('stripe', 'Franja', False), SPEED]
    parts = [box('body', [0,'by','0.0'], ['0.1','bh','bl'], 'paint', bone='body', round=0.012),
      box('cabin', [0,'by+bh+ch','cz'], ['0.088','ch','cl'], 'paint', bone='body', round=0.012),
      box('glass_s', ['0.09','by+bh+ch*1.05','cz'], [0.004,'ch*0.6','cl*0.85'], 'glass', bone='body', mirror='x'),
      box('glass_f', [0,'by+bh+ch*1.0','cz+cl'], ['0.075','ch*0.65',0.004], 'glass', bone='body', rot=[-18,0,0]),
      box('glass_b', [0,'by+bh+ch*1.0','cz-cl'], ['0.075','ch*0.6',0.004], 'glass', bone='body', rot=[14,0,0]),
      box('roof', [0,'by+bh+ch*2','cz'], ['0.09',0.006,'cl+0.004'], 'paintd', bone='body'),
      ell('hl', [0.075,'by+bh*0.8','bl+0.004'], [0.02,0.014,0.008], 'flame_core', bone='body', mirror='x'),
      ell('tl', [0.075,'by+bh*0.8','-bl-0.004'], [0.02,0.012,0.008], 'taill', bone='body', mirror='x'),
      box('bump_f', [0,'by-0.005','bl+0.006'], [0.1,0.012,0.008], 'chrome', bone='body'), box('bump_b', [0,'by-0.005','-bl-0.006'], [0.1,0.012,0.008], 'chrome', bone='body'),
      box('grille', [0,'by+bh*0.5','bl+0.004'], [0.04,0.012,0.006], 'ink', bone='body'),
      box('stripe_m', [0,'by+bh*2+0.001','0.0'], [0.016,0.003,'bl'], 'white', bone='body', **A('stripe')),
      box('taxi_sign', [0,'by+bh+ch*2+0.02','cz'], [0.03,0.016,0.02], 'taxic', bone='body', **A("style=='taxi'")),
      box('door_line', [0.1,'by+bh*1.0','cz'], [0.003,'bh*0.9',0.002], 'ink', bone='body', mirror='x')]
    for n in ('wfl', 'wfr', 'wrl', 'wrr'): parts += WH(n, 0.052, 0.016)
    wb = {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0, 0]}}
    for n, x, z in [('wfl', 0.1, 'wz'), ('wfr', -0.1, 'wz'), ('wrl', 0.1, '-wz'), ('wrr', -0.1, '-wz')]: wb[n] = {'parent': 'root', 'pos': [x, 0.052, z]}
    S = lambda a, b, c, d, e: f"style=='compact' ? {a} : (style=='sedan' ? {b} : (style=='sports' ? {c} : (style=='van' ? {d} : {e})))"
    vars = {'bl': S(0.19, 0.24, 0.24, 0.24, 0.24), 'wz': S(0.13, 0.15, 0.16, 0.16, 0.15), 'by': 0.07, 'bh': S(0.035, 0.035, 0.028, 0.035, 0.035),
            'ch': S(0.05, 0.04, 0.032, 0.075, 0.04), 'cl': S(0.12, 0.1, 0.08, 0.2, 0.1), 'cz': S(-0.04, -0.03, -0.04, -0.03, -0.03)}
    return recipe('vehicle.car', 'Automóvil', p, wb, parts, M(paint='$paint', paintd='$paint', glass='glass', ink='ink', chrome='metal', white='white', taill='cloth_red', taxic='cloth_ochre', flame_core=FLAME['flame_core'], **VM),
      [IDLE, DRIVE(['wfl', 'wfr', 'wrl', 'wrr'], bob=0.003, rock=0.3)], vars=vars, tags=['vehículo', 'coche', 'auto'])

def pickup():
    p = [CLOTH('cloth_green', 'paint', 'Pintura'), E('cargo', 'Carga', [('none', 'Vacía'), ('crates', 'Cajas'), ('hay', 'Pacas de heno'), ('barrels', 'Barriles'), ('logs', 'Troncos')], 'none', 'carga'), B('rust', 'Oxidada', False), SPEED]
    parts = [box('chassis', [0,0.11,0.0], [0.1,0.012,0.27], 'iron', bone='body'),
      box('hood', [0,0.15,0.2], [0.095,0.035,0.07], 'paint', bone='body', round=0.01),
      box('cab', [0,0.215,0.05], [0.092,0.045,0.07], 'paint', bone='body', round=0.01),
      box('cab_glass', ['0.095',0.23,0.05], [0.004,0.028,0.055], 'glass', bone='body', mirror='x'),
      box('wind', [0,0.23,0.12], [0.075,0.028,0.004], 'glass', bone='body', rot=[-18,0,0]),
      box('cab_roof', [0,0.265,0.05], [0.094,0.006,0.075], 'paint', bone='body'),
      box('bed_f', [0,0.14,-0.12], [0.098,0.04,0.003], 'paint', bone='body', **A('false')),
      box('bed_floor', [0,0.13,-0.14], [0.095,0.01,0.12], 'paint', bone='body'),
      box('bed_side', [0.095,0.17,-0.14], [0.006,0.03,0.12], 'paint', bone='body', mirror='x'),
      box('bed_back', [0,0.17,-0.26], [0.1,0.03,0.006], 'paint', bone='body'),
      box('bed_front', [0,0.17,-0.02], [0.098,0.03,0.006], 'paint', bone='body'),
      ell('hl', [0.075,0.155,0.27], [0.02,0.014,0.008], 'flame_core', bone='body', mirror='x'),
      box('bump', [0,0.1,0.28], [0.1,0.012,0.008], 'metal', bone='body'), box('bump_b', [0,0.1,-0.28], [0.1,0.012,0.008], 'metal', bone='body'),
      box('crate', ['0.05*(k%2*2-1)',0.2,'-0.08-0.09*floor(k/2)'], [0.04,0.04,0.04], 'wood', bone='body', repeat=4, **{'as': 'k', 'if': "cargo=='crates'"}),
      box('hay', ['0.05*(k%2*2-1)',0.2,'-0.08-0.09*floor(k/2)'], [0.045,0.035,0.045], 'straw', bone='body', repeat=4, **{'as': 'k', 'if': "cargo=='hay'"}),
      cyl('barrel', ['0.05*(k%2*2-1)',0.15,'-0.08-0.1*floor(k/2)'], ['0.05*(k%2*2-1)',0.26,'-0.08-0.1*floor(k/2)'], 0.04, 'wood', bone='body', repeat=4, **{'as': 'k', 'if': "cargo=='barrels'"}),
      cyl('log', ['0.07*(k-1)',0.17,'-0.04'], ['0.07*(k-1)',0.17,'-0.25'], 0.032, 'bark', bone='body', repeat=3, **{'as': 'k', 'if': "cargo=='logs'"}),
      cyl('log2', [0,0.21,'-0.04'], [0,0.21,'-0.25'], 0.032, 'bark', bone='body', **A("cargo=='logs'"))]
    parts = [q for q in parts if q['id'] != 'bed_f']
    for n in ('wfl', 'wfr', 'wrl', 'wrr'): parts += WH(n, 0.065, 0.02)
    wb = {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0, 0]}}
    for n, x, z in [('wfl', 0.105, 0.17), ('wfr', -0.105, 0.17), ('wrl', 0.105, -0.17), ('wrr', -0.105, -0.17)]: wb[n] = {'parent': 'root', 'pos': [x, 0.065, z]}
    return recipe('vehicle.pickup', 'Camioneta', p, wb, parts, M(paint='$paint', glass='glass', iron='iron', metal='metal', wood='wood_light', straw='straw', bark='bark', flame_core=FLAME['flame_core'], **VM),
      [IDLE, DRIVE(['wfl', 'wfr', 'wrl', 'wrr'], bob=0.004, rock=0.5)], tags=['vehículo', 'camioneta', 'pickup'])

def tractor():
    p = [CLOTH('cloth_green', 'paint', 'Pintura'), E('style', 'Estilo', [('farm', 'Tractor agrícola'), ('old', 'Tractor antiguo'), ('trailer', 'Con remolque')], 'farm'), SPEED]
    parts = [box('chassis', [0,0.14,0.02], [0.07,0.03,0.24], 'iron', bone='body'),
      box('hood', [0,0.2,0.16], [0.065,0.05,0.12], 'paint', bone='body', round=0.01),
      box('grille', [0,0.2,0.285], [0.05,0.04,0.006], 'ink', bone='body'),
      cyl('pipe', [0.04,0.25,0.18], [0.04,0.4,0.18], 0.012, 'iron', bone='body'),
      box('seat', [0,0.24,-0.1], [0.04,0.012,0.04], 'rubber', bone='body'),
      box('post', [0.07,0.34,-0.13], [0.008,0.1,0.008], 'paint', bone='body', mirror='x', **A("style!='old'")),
      box('post_f', [0.07,0.34,0.0], [0.008,0.1,0.008], 'paint', bone='body', mirror='x', **A("style!='old'")),
      box('roof', [0,0.445,-0.065], [0.08,0.008,0.085], 'paint', bone='body', **A("style!='old'")),
      cap('wheel_col', [0,0.25,-0.1], [0,0.3,0.0], 0.01, 'iron', bone='body'),
      box('fender', [0.11,0.215,-0.17], [0.025,0.006,0.09], 'paint', bone='body', mirror='x'),
      ell('hl', [0.05,0.22,0.29], [0.018,0.016,0.008], 'flame_core', bone='body', mirror='x'),
      box('hitch', [0,0.12,-0.3], [0.03,0.01,0.04], 'iron', bone='body'),
      box('t_bed', [0,0.18,-0.47], [0.1,0.01,0.14], 'wood', bone='trailer', **A("style=='trailer'")),
      box('t_side', [0.1,0.22,-0.47], [0.006,0.035,0.14], 'wood2', bone='trailer', mirror='x', **A("style=='trailer'")),
      box('t_end', [0,0.22,-0.61], [0.1,0.035,0.006], 'wood2', bone='trailer', **A("style=='trailer'")),
      box('t_front', [0,0.22,-0.33], [0.1,0.035,0.006], 'wood2', bone='trailer', **A("style=='trailer'")),
      ell('t_hay', [0,0.26,-0.47], [0.09,0.06,0.12], 'straw', bone='trailer', **A("style=='trailer'")),
      box('t_draw', [0,0.14,-0.32], [0.012,0.012,0.04], 'iron', bone='trailer', **A("style=='trailer'")),
      cap('t_axle', [-0.12,0.1,-0.54], [0.12,0.1,-0.54], 0.008, 'iron', bone='trailer', **A("style=='trailer'"))]
    for n in ('wrl', 'wrr'): parts += WH(n, 0.13, 0.03, tyre='rubber', hub='paint')
    for n in ('wfl', 'wfr'): parts += WH(n, 0.065, 0.016)
    for n in ('tl', 'tr'): parts += WH(n, 0.065, 0.016, cond="style=='trailer'")
    wb = {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0, 0]}, 'trailer': {'parent': 'root', 'pos': [0, 0, 0]}}
    for n, x, y, z in [('wfl', 0.1, 0.065, 0.24), ('wfr', -0.1, 0.065, 0.24), ('wrl', 0.12, 0.13, -0.12), ('wrr', -0.12, 0.13, -0.12), ('tl', 0.12, 0.065, -0.54), ('tr', -0.12, 0.065, -0.54)]: wb[n] = {'parent': 'root', 'pos': [x, y, z]}
    return recipe('vehicle.tractor', 'Tractor', p, wb, parts, M(paint='$paint', iron='iron', ink='ink', rubber='rubber', wood='wood_light', wood2='wood', straw='straw', glass='glass', flame_core=FLAME['flame_core'], **{**VM, 'hubd': 'iron'}),
      [IDLE, DRIVE(['wfl', 'wfr', 'wrl', 'wrr', 'tl', 'tr'], deg='60*speed', bob=0.004, rock=0.5)], tags=['vehículo', 'tractor', 'granja'])

def bus():
    p = [E('style', 'Estilo', [('minibus', 'Microbús'), ('school', 'Autobús escolar'), ('city', 'Autobús urbano')], 'minibus'), CLOTH('cloth_ochre', 'paint', 'Pintura'), SPEED]
    parts = [box('body', [0,'0.1+bh','0.0'], ['0.11','bh','bl'], 'paint', bone='body', round=0.012),
      box('roof', [0,'0.1+bh*2+0.005',0], ['0.112',0.006,'bl+0.003'], 'paintd', bone='body'),
      box('windows', ['0.112','0.1+bh*1.4','-bl*0.1+0.0'], [0.004,'bh*0.3','bl*0.85'], 'glass', bone='body', mirror='x'),
      box('wind_f', [0,'0.1+bh*1.4','bl'], ['0.09','bh*0.32',0.004], 'glass', bone='body'),
      box('wind_b', [0,'0.1+bh*1.4','-bl'], ['0.08','bh*0.25',0.004], 'glass', bone='body'),
      box('posts', ['0.113','0.1+bh*1.4','-bl*0.8+bl*0.34*k'], [0.004,'bh*0.3',0.008], 'paintd', bone='body', mirror='x', repeat=5, **{'as': 'k'}),
      box('stripe', ['0.113','0.1+bh*0.55',0], [0.003,0.012,'bl'], 'stripec', bone='body', mirror='x'),
      box('door', ['0.114','0.1+bh*0.9','bl*0.55'], [0.003,'bh*0.8',0.03], 'ink', bone='body'),
      ell('hl', [0.08,'0.1+bh*0.4','bl+0.003'], [0.02,0.016,0.008], 'flame_core', bone='body', mirror='x'),
      box('bump', [0,0.1,'bl+0.006'], [0.11,0.012,0.008], 'metal', bone='body'),
      box('bump_b', [0,0.1,'-bl-0.006'], [0.11,0.012,0.008], 'metal', bone='body'),
      box('sign', [0,'0.1+bh*1.75','bl-0.004'], [0.06,0.012,0.004], 'ink', bone='body', **A("style=='city'")),
      box('stop', ['0.12','0.1+bh*1.1','bl*0.2'], [0.01,0.025,0.015], 'redc', bone='body', **A("style=='school'")),
      box('ac', [0,'0.1+bh*2+0.02','-bl*0.3'], [0.06,0.015,0.1], 'metal', bone='body', **A("style=='city'"))]
    for n in ('wfl', 'wfr', 'wrl', 'wrr'): parts += WH(n, 0.06, 0.02)
    wb = {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0, 0]}}
    for n, x, z in [('wfl', 0.115, 'bl*0.65'), ('wfr', -0.115, 'bl*0.65'), ('wrl', 0.115, '-bl*0.6'), ('wrr', -0.115, '-bl*0.6')]: wb[n] = {'parent': 'root', 'pos': [x, 0.06, z]}
    return recipe('vehicle.bus', 'Autobús', p, wb, parts, M(paint='$paint', paintd='$paint', glass='glass', ink='ink', metal='metal', stripec='paint_black' if False else 'ink', redc='cloth_red', flame_core=FLAME['flame_core'], **VM),
      [IDLE, DRIVE(['wfl', 'wfr', 'wrl', 'wrr'], bob=0.003, rock=0.25)], vars={'bl': "style=='minibus' ? 0.28 : (style=='school' ? 0.4 : 0.46)", 'bh': "style=='city' ? 0.09 : 0.08"}, tags=['vehículo', 'autobús'])

# ================= FANTASIA
def magic_carriage():
    p = [E('style', 'Estilo', [('pumpkin', 'Carroza de calabaza'), ('shell', 'Carroza de concha'), ('ice', 'Trineo de hielo mágico')], 'pumpkin'), B('wheels', 'Con ruedas', True), F('float', 'Flotación', 1.0, 0.0, 2.0, 'animación')]
    parts = [ell('p_body', [0,0.2,0], [0.12,0.1,0.15], 'pumpk', bone='body', **A("style=='pumpkin'")),
      cyl('p_ribs', [0,0.2,-0.0], [0,0.2,0.0], 0.001, 'pumpk', bone='body', **A('false')),
      ell('p_rib', ['0.09*(k-1)',0.2,0.0], [0.04,0.1,0.15], 'pumpk2', bone='body', repeat=3, **{'as': 'k', 'if': "style=='pumpkin' && px>=32"}),
      cyl('p_stem', [0,0.28,0.0], [0,0.34,0.0], 0.02, 'leafc', bone='body', **A("style=='pumpkin'")),
      box('p_win', [0.118,0.21,0.0], [0.004,0.03,0.06], 'glass', bone='body', mirror='x', **A("style=='pumpkin'")),
      ell('s_body', [0,0.18,0], [0.11,0.08,0.18], 'shellc', bone='body', **A("style=='shell'")),
      ell('s_fan', [0,0.25,-0.1], [0.1,0.09,0.03], 'shellc2', bone='body', rot=[-20,0,0], **A("style=='shell'")),
      ell('s_pearl', [0,0.3,0.05], [0.03,0.03,0.03], 'pearl', bone='body', **A("style=='shell'")),
      box('i_base', [0,0.17,0], [0.1,0.015,0.2], 'icec', bone='body', **A("style=='ice'")),
      ell('i_shard', ['0.08*(k-1)',0.25,'-0.05+0.06*(k%2)'], [0.025,0.08,0.025], 'icec2', bone='body', repeat=3, **{'as': 'k', 'if': "style=='ice'"}),
      cap('i_runner', [0.1,0.14,-0.2], [0.1,0.14,0.2], 0.015, 'icec2', bone='body', mirror='x', **A("style=='ice'")),
      cap('i_curl', [0.1,0.14,0.2], [0.1,0.24,0.28], 0.015, 'icec2', bone='body', mirror='x', **A("style=='ice'")),
      box('seat', [0,0.15,0.18], [0.07,0.015,0.04], 'gold', bone='body', **A("style!='ice'")),
      ell('spark', ['0.1*cos(k*120)','0.1+0.04*k','0.18*sin(k*120)'], [0.015,0.015,0.015], 'flame_core', bone='glow', repeat=3, **{'as': 'k'}),
      cap('axle', [-0.14,0.1,-0.1], [0.14,0.1,-0.1], 0.008, 'gold', bone='body', **A("wheels && style!='ice'")),
      cap('axle_f', [-0.12,0.08,0.12], [0.12,0.08,0.12], 0.008, 'gold', bone='body', **A("wheels && style!='ice'"))]
    parts = [q for q in parts if q['id'] != 'p_ribs']
    for n in ('wl', 'wr'): parts += WH(n, 0.09, 0.012, cond="wheels && style!='ice'", tyre='gold', hub='cream', spokes=3)
    for n in ('fl', 'fr'): parts += WH(n, 0.065, 0.01, cond="wheels && style!='ice'", tyre='gold', hub='cream', spokes=3)
    wb = {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0.06, 0]}, 'glow': {'parent': 'root', 'pos': [0, 0.06, 0]},
          'wl': {'parent': 'body', 'pos': [0.15, 0.04, -0.1]}, 'wr': {'parent': 'body', 'pos': [-0.15, 0.04, -0.1]}, 'fl': {'parent': 'body', 'pos': [0.13, 0.02, 0.12]}, 'fr': {'parent': 'body', 'pos': [-0.13, 0.02, 0.12]}}
    return recipe('vehicle.magic_carriage', 'Carroza mágica', p, wb, parts, M(pumpk='paint_orange', pumpk2='paint_orange', leafc='leaf_green', glass='glass', shellc='cloth_linen', shellc2='cloth_purple', pearl='white', icec='glass_blue', icec2='glass_blue',
        gold='gold', cream='white', flame_core=FLAME['flame_core'], hubd='gold'),
      [IDLE, anim('hover', 'bob', 12, 8, bones=['body'], amp='0.02*float', roll=2, pitch=1.5, freq=1), anim('sparkle', 'pulse', 8, 8, bones=['glow'], amp=0.15, freq=2, shift=['flame_core'], shift_thr=0.5)], tags=['vehículo', 'mágico', 'fantasía'])

def carpet():
    p = [CLOTH('cloth_purple', 'rug', 'Tela'), CLOTH('cloth_ochre', 'edge', 'Borde'), B('rider', 'Con pasajero', False), F('float', 'Flotación', 1.0, 0.0, 2.0, 'animación')]
    parts = [box('mat', [0,0,0], [0.12,0.008,0.2], 'rug', bone='body', round=0.004),
      box('edge_s', [0.12,0.002,0], [0.012,0.008,0.2], 'edge', bone='body', mirror='x'),
      box('edge_e', [0,0.002,0.2], [0.12,0.008,0.012], 'edge', bone='body', mirror='z'),
      box('pattern', [0,0.009,0], [0.07,0.002,0.12], 'edge', bone='body'),
      box('pattern2', [0,0.011,0], [0.04,0.002,0.07], 'rug', bone='body'),
      cap('fringe', ['-0.1+0.04*k',0.0,0.215], ['-0.1+0.04*k',-0.005,0.25], 0.007, 'edge', bone='fr', repeat=6, **{'as': 'k'}),
      cap('fringe_b', ['-0.1+0.04*k',0.0,-0.215], ['-0.1+0.04*k',-0.005,-0.25], 0.007, 'edge', bone='fr', repeat=6, **{'as': 'k'}),
      ell('r_body', [0,0.07,-0.02], [0.04,0.06,0.035], 'cloth3', bone='body', **A('rider')),
      ell('r_head', [0,0.15,-0.02], [0.03,0.03,0.03], 'skin', bone='body', **A('rider')),
      cyl('turban', [0,0.17,-0.02], [0,0.2,-0.02], 0.032, 'white', bone='body', **A('rider'))]
    return recipe('vehicle.carpet', 'Alfombra voladora', p, {'root': {}, 'body': {'parent': 'root', 'pos': [0, 0.12, 0]}, 'fr': {'parent': 'body', 'pos': [0, 0, 0]}}, parts, M(rug='$rug', edge='$edge', cloth3='cloth_blue', skin='skin_2', white='white'),
      [IDLE, anim('fly', 'bob', 12, 8, bones=['body'], amp='0.02*float', roll=3, pitch=2, freq=1), anim('ripple', 'sway', 8, 8, bones=['fr'], amp=10, preset='gentle')], shadow={'rx': 0.12, 'rz': 0.2}, tags=['vehículo', 'alfombra', 'mágico'])

for f, c in [(wheelbarrow, 'medieval'), (wagon, 'medieval'), (carriage, 'medieval'), (minecart, 'medieval'), (sled, 'medieval'),
             (boat, 'agua'), (raft, 'agua'), (canoe, 'agua'), (sailboat, 'agua'), (ship, 'agua'),
             (bicycle, 'moderno'), (motorbike, 'moderno'), (car, 'moderno'), (pickup, 'moderno'), (tractor, 'moderno'), (bus, 'moderno'),
             (magic_carriage, 'fantasia'), (carpet, 'fantasia')]:
    add_recipe(f(), 'vehiculos/' + c, f.__name__)
import json, os
r = json.load(open(os.path.dirname(os.path.abspath(__file__)) + '/old/cart.json'))
add_recipe(r, 'vehiculos/medieval', 'cart')
