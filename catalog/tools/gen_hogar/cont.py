from lib import *
import math
CAT = 'contenedores'
BREAK = [anim('hit', 'shake', 6, 14, amp=3, shift=0.01), anim('cracking', 'crack', 4, 4, max=1), anim('break', 'shatter', 10, 12, chunks=9, debris=16)]
IDLE = anim('idle', 'static')
GLAZE = [('leather', 'Barro'), ('cloth_ochre', 'Ocre'), ('cloth_red', 'Rojo'), ('cloth_blue', 'Azul'), ('cloth_teal', 'Turquesa'), ('stone', 'Piedra'), ('white', 'Blanco'), ('bronze', 'Bronce')]
def A(s): return {'if': s}

def chest():
    p = [F('width', 'Anchura', 1.0, 0.5, 1.6), F('height', 'Altura', 1.0, 0.5, 1.6), WOOD(), METAL('bronze'),
         E('lid', 'Tapa', [('flat', 'Plana'), ('domed', 'Abombada')], 'flat'), B('lock', 'Cerradura', True), B('feet', 'Patas', False),
         B('gold', 'Tesoro dentro', False, 'contenido'), F('ajar', 'Apertura (grados)', 0, 0, 110, 'contenido', 1)]
    parts = [box('body', [0,'hb',0], ['w','hb','d'], 'wood', round=0.008),
      box('bands', ['w*0.62','hb',0], [0.014,'hb+0.003','d+0.003'], 'metal', mirror='x'),
      box('base_band', [0,0.012,0], ['w+0.003',0.012,'d+0.003'], 'metal', **A("lid=='domed'")),
      box('lid_f', [0,0.025,'d'], ['w',0.025,'d'], 'wood', bone='lid', round=0.01, **A("lid=='flat'")),
      box('lid_bands', ['w*0.62',0.026,'d'], [0.014,0.028,'d+0.003'], 'metal', bone='lid', mirror='x', **A("lid=='flat'")),
      ell('lid_d', [0,0.012,'d'], ['w',0.062,'d'], 'wood', bone='lid', **A("lid=='domed'")),
      ell('lid_dbands', ['w*0.6',0.012,'d'], [0.013,0.066,'d+0.003'], 'metal', bone='lid', mirror='x', **A("lid=='domed'")),
      box('lock', [0,'hb*1.6','d+0.004'], [0.02,0.026,0.008], 'gold', **A('lock')),
      box('hasp', [0,0.02,'d*2+0.004'], [0.012,0.03,0.006], 'gold', bone='lid', **A('lock')),
      box('feet', ['w-0.02',0.01,'d-0.02'], [0.022,0.012,0.022], 'metal', mirror='xz', **A('feet')),
      ell('pile', [0,'hb*2-0.004',0], ['w*0.85',0.035,'d*0.78'], 'gold', **A('gold')),
      ell('coin', ['(k-2.5)*w*0.28','hb*2+0.02+0.01*(k%2)','(k%3-1)*0.03'], [0.03,0.016,0.03], 'gold', repeat=6, **{'as': 'k', 'if': 'gold'}),
      ell('gem', [0.03,'hb*2+0.04',0.02], [0.016,0.016,0.016], 'ruby', **A('gold'))]
    return recipe('container.chest', 'Cofre', p, {'root': {}, 'lid': {'parent': 'root', 'pos': [0, 'hb*2', '-d'], 'rot': ['-ajar', 0, 0]}}, parts,
      M(wood='$wood', metal='$metal', gold='gold', ruby='cloth_red'),
      [IDLE, anim('open', 'hinge', 6, 10, bones=['lid'], axis='x', angle=-105), anim('close', 'hinge', 6, 10, bones=['lid'], axis='x', angle=-105, reverse=True)],
      vars={'w': '0.17*width', 'hb': '0.1*height', 'd': '0.12'}, tags=['cofre', 'contenedor'])

def crate():
    p = [F('size', 'Tamaño', 1.0, 0.5, 1.8), E('wood', 'Madera', [('wood', 'Oscura'), ('wood_light', 'Clara'), ('bark', 'Corteza')], 'wood_light', 'material'),
         E('bands', 'Marcos', [('wood', 'Madera'), ('iron', 'Hierro'), ('bronze', 'Bronce')], 'wood', 'material'),
         B('open', 'Abierta', False), E('contents', 'Contenido', [('none', 'Vacía'), ('apples', 'Manzanas'), ('straw', 'Paja'), ('bottles', 'Botellas')], 'none', 'contenido')]
    parts = [box('body', [0,'s',0], ['s','s','s'], 'wood', round=0.006, **A('!open')),
      box('body_open', [0,'s*0.85',0], ['s','s*0.85','s'], 'wood', round=0.006, **A('open')),
      box('inside', [0,'s*1.69',0], ['s*0.88',0.004,'s*0.88'], 'dark', **A('open')),
      box('frame', ['s*0.9','s','s*0.9'], ['s*0.14','s+0.004','s*0.14'], 'band', mirror='xz'),
      box('band_top', [0,'s*1.84','s*0+0'], ['s+0.004','s*0.16','s+0.004'], 'band', **A('!open')),
      box('band_bot', [0,'s*0.16',0], ['s+0.004','s*0.16','s+0.004'], 'band'),
      box('rim_open', [0,'s*1.72','s*0.96'], ['s+0.004','s*0.1','s*0.07'], 'band', mirror='z', **A('open')),
      box('rim_open2', ['s*0.96','s*1.72',0], ['s*0.07','s*0.1','s'], 'band', mirror='x', **A('open')),
      box('brace', [0,'s','s+0.002'], ['s*0.8','s*0.1',0.006], 'band', rot=[0,0,40], **A('!open')),
      ell('apple', ['(k%3-1)*s*0.5','s*1.75+0.02*(k%2)','(floor(k/3)-0.5)*s*0.8'], ['s*0.3','s*0.3','s*0.3'], 'apple', repeat=6, **{'as': 'k', 'if': "open && contents=='apples'"}, jitter={'pos': 0.01}),
      ell('straw', [0,'s*1.78',0], ['s*0.85','s*0.14','s*0.85'], 'straw', **A("open && contents=='straw'")),
      cyl('bottle', ['(k-1)*s*0.5','s*1.0','(k%2-0.5)*s*0.7'], ['(k-1)*s*0.5','s*2.2','(k%2-0.5)*s*0.7'], 'max(0.014,s*0.17)', 'bottle', repeat=3, **{'as': 'k', 'if': "open && contents=='bottles'"})]
    return recipe('container.crate', 'Caja de madera', p, {'root': {}}, parts,
      M(wood='$wood', band='$bands', dark='bark', apple='cloth_red', straw='straw', bottle='cloth_green'), [IDLE] + BREAK, vars={'s': '0.12*size'}, tags=['caja', 'contenedor', 'rompible'])

def barrel():
    p = [F('height', 'Altura', 1.0, 0.5, 1.6), F('girth', 'Grosor', 1.0, 0.6, 1.5), WOOD(), E('metal', 'Aros', [('iron', 'Hierro'), ('bronze', 'Bronce'), ('gold', 'Oro')], 'iron', 'material'),
         B('open', 'Abierto', False), E('contents', 'Contenido', [('none', 'Vacío'), ('water', 'Agua'), ('apples', 'Manzanas'), ('grain', 'Grano')], 'none', 'contenido'), B('tap', 'Grifo', False)]
    parts = [fru('low', [0,0,0], [0,'H*0.5',0], '0.085*g', '0.105*g', 'wood'),
      fru('high', [0,'H*0.5',0], [0,'H',0], '0.105*g', '0.085*g', 'wood'),
      fru('hoop_a', [0,'H*0.14',0], [0,'H*0.22',0], '0.093*g+0.003', '0.097*g+0.003', 'metal'),
      fru('hoop_b', [0,'H*0.78',0], [0,'H*0.86',0], '0.097*g+0.003', '0.093*g+0.003', 'metal'),
      fru('hoop_c', [0,'H*0.46',0], [0,'H*0.54',0], '0.105*g+0.004', '0.105*g+0.004', 'metal', **A('H>0.36')),
      cyl('lid', [0,'H-0.006',0], [0,'H+0.004',0], '0.085*g', 'wood2', **A('!open')),
      cyl('inner', [0,'H-0.012',0], [0,'H+0.002',0], '0.082*g', 'dark', **A("open && contents=='none'")),
      cyl('water', [0,'H-0.02',0], [0,'H-0.004',0], '0.082*g', 'water', **A("open && contents=='water'")),
      ell('apple', ['0.05*g*cos(k*120)','H-0.012+0.012*(k%2)','0.05*g*sin(k*120)'], [0.04,0.04,0.04], 'apple', repeat=5, **{'as': 'k', 'if': "open && contents=='apples'"}, jitter={'pos': 0.012}),
      ell('grain', [0,'H-0.012',0], ['0.08*g',0.025,'0.08*g'], 'grain', **A("open && contents=='grain'")),
      cap('spigot', [0,'H*0.25','0.1*g'], [0,'H*0.2','0.145*g'], 0.011, 'metal', **A('tap'))]
    return recipe('container.barrel', 'Barril', p, {'root': {}}, parts,
      M(wood='$wood', wood2='wood_light', dark='bark', metal='$metal', water='water', apple='cloth_red', grain='straw'), [IDLE] + BREAK[:1] + BREAK[2:], vars={'H': '0.3*height', 'g': 'girth'}, tags=['barril', 'contenedor', 'rompible'])

def keg():
    p = [F('length', 'Largo', 1.0, 0.6, 1.8), F('radius', 'Radio', 1.0, 0.6, 1.6), WOOD(), E('metal', 'Aros', [('iron', 'Hierro'), ('bronze', 'Bronce'), ('gold', 'Oro')], 'iron', 'material'),
         B('stand', 'Con caballete', True), B('tap', 'Grifo', True)]
    parts = [fru('half_a', [0,'r*1.06','-L'], [0,'r*1.06',0], 'r*0.82', 'r', 'wood'),
      fru('half_b', [0,'r*1.06',0], [0,'r*1.06','L'], 'r', 'r*0.82', 'wood'),
      fru('hoop_a', [0,'r*1.06','-L*0.72'], [0,'r*1.06','-L*0.58'], 'r*0.9+0.004', 'r*0.92+0.004', 'metal'),
      fru('hoop_b', [0,'r*1.06','L*0.58'], [0,'r*1.06','L*0.72'], 'r*0.92+0.004', 'r*0.9+0.004', 'metal'),
      fru('hoop_c', [0,'r*1.06','-L*0.1'], [0,'r*1.06','L*0.1'], 'r+0.004', 'r+0.004', 'metal'),
      cyl('head_f', [0,'r*1.06','L'], [0,'r*1.06','L+0.006'], 'r*0.76', 'wood2'),
      cyl('head_b', [0,'r*1.06','-L-0.006'], [0,'r*1.06','-L'], 'r*0.76', 'wood2'),
      cap('spigot', [0,'r*0.9','L+0.004'], [0,'r*0.9','L+0.05'], 0.011, 'metal', **A('tap')),
      box('stand_a', [0,'r*0.35','L*0.55'], ['r*1.1','r*0.35',0.02], 'wood3', **A('stand')),
      box('stand_b', [0,'r*0.35','-L*0.55'], ['r*1.1','r*0.35',0.02], 'wood3', **A('stand')),
      box('stand_foot', ['r*0.95',0.012,0], [0.02,0.012,'L*0.7'], 'wood3', mirror='x', **A('stand'))]
    return recipe('container.keg', 'Tonel', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', wood3='wood', metal='$metal'),
      [IDLE] + BREAK[:1] + BREAK[2:], vars={'L': '0.13*length', 'r': '0.09*radius'}, tags=['tonel', 'barril', 'contenedor'])

def sack():
    p = [F('fill', 'Llenado', 1.0, 0.5, 1.4), E('kind', 'Tipo', [('tied', 'Atado'), ('open', 'Abierto')], 'tied'),
         E('cloth', 'Tela', [('cloth_linen', 'Lino'), ('leather', 'Yute'), ('cloth_ochre', 'Ocre'), ('white', 'Harina')], 'leather', 'material'),
         E('items', 'Contenido (abierto)', [('cloth_ochre', 'Grano'), ('pants_brown', 'Patatas'), ('gold', 'Monedas'), ('cloth_red', 'Manzanas')], 'cloth_ochre', 'contenido'),
         I('pile', 'Sacos en pila', 1, 1, 3), B('cord', 'Cordón', True)]
    parts = [ell('body', [0,'bh',0], [0.1,'bh',0.09], 'cloth'),
      fru('neck', [0,'bh*1.7',0], [0,'bh*2.1+0.01',0], 0.055, 0.032, 'cloth', **A("kind=='tied'")),
      cyl('tie', [0,'bh*2.05',0], [0,'bh*2.05+0.018',0], 0.036, 'rope', **A("kind=='tied' && cord")),
      fru('flare', [0,'bh*2.1+0.015',0], [0,'bh*2.1+0.06',0], 0.034, 0.06, 'cloth', **A("kind=='tied'")),
      fru('collar', [0,'bh*1.7',0], [0,'bh*2.0',0], 0.09, 0.09, 'cloth', **A("kind=='open'")),
      ell('inside', [0,'bh*1.95',0], [0.082,0.012,0.074], 'dark', **A("kind=='open'")),
      ell('item', ['0.045*cos(k*72)','bh*1.95+0.01+0.01*(k%2)','0.04*sin(k*72)'], [0.034,0.03,0.034], 'items', repeat=5, **{'as': 'k', 'if': "kind=='open'"}, jitter={'pos': 0.01}),
      ell('body2', [0.19,0.07,0.1], [0.1,0.07,0.085], 'cloth', rot=[0,25,0], **A('pile>=2')),
      fru('neck2', [0.19,0.13,0.1], [0.19,0.17,0.1], 0.05, 0.03, 'cloth', **A('pile>=2')),
      ell('body3', [0.1,0.2,0.04], [0.095,0.07,0.08], 'cloth', rot=[0,-20,10], **A('pile>=3')),
      fru('neck3', [0.1,0.25,0.04], [0.1,0.29,0.04], 0.05, 0.03, 'cloth', **A('pile>=3'))]
    return recipe('container.sack', 'Saco', p, {'root': {}}, parts, M(cloth='$cloth', rope='rope', dark='bark', items='$items'),
      [IDLE, anim('hit', 'shake', 6, 14, amp=3, shift=0.01)], vars={'bh': '0.075*fill'}, tags=['saco', 'contenedor'])

def pouch():
    p = [F('size', 'Tamaño', 1.0, 0.6, 1.5), E('cloth', 'Cuero', [('leather', 'Cuero'), ('cloth_red', 'Rojo'), ('cloth_blue', 'Azul'), ('cloth_green', 'Verde')], 'leather', 'material'),
         B('coins', 'Con monedas', False), B('strap', 'Con correa', False)]
    parts = [ell('body', [0,'0.06*size',0], ['0.07*size','0.06*size','0.06*size'], 'cloth'),
      fru('neck', [0,'0.1*size',0], [0,'0.14*size',0], '0.04*size', '0.022*size', 'cloth'),
      cyl('cord', [0,'0.125*size',0], [0,'0.14*size',0], '0.028*size+0.004', 'gold'),
      fru('top', [0,'0.14*size',0], [0,'0.19*size',0], '0.024*size', '0.05*size', 'cloth'),
      cap('tassel', ['0.03*size','0.12*size',0.04], ['0.06*size','0.05*size',0.055], 0.01, 'gold'),
      ell('coin', ['0.02*size*(k-1)','0.2*size','0.01*(k%2)'], [0.018,0.01,0.018], 'gold', repeat=3, **{'as': 'k', 'if': 'coins'}),
      cap('strap', ['-0.06*size','0.1*size',0], ['-0.06*size','0.28*size',0], 0.008, 'cloth', **A('strap'))]
    return recipe('container.pouch', 'Bolsa de cuero', p, {'root': {}}, parts, M(cloth='$cloth', gold='gold'), [IDLE], tags=['bolsa', 'saco', 'monedas'])

def vase():
    p = [E('style', 'Forma', [('bulb', 'Bulbosa'), ('tall', 'Esbelta'), ('urn', 'Urna con tapa'), ('pot', 'Tinaja ancha'), ('bowl', 'Cuenco')], 'bulb'),
         E('glaze', 'Esmalte', GLAZE, 'leather', 'material'), E('accent', 'Franja', GLAZE, 'cloth_blue', 'material'), B('band', 'Con franja', True),
         F('height', 'Altura', 1.0, 0.6, 1.6)]
    parts = [cyl('foot', [0,0,0], [0,0.02,0], 0.05, 'accent', **A("style!='bowl'")),
      ell('b_body', [0,'0.1*h',0], [0.1,'0.1*h',0.1], 'glaze', **A("style=='bulb'")),
      cyl('b_neck', [0,'0.16*h',0], [0,'0.27*h',0], 0.035, 'glaze', **A("style=='bulb'")),
      fru('b_lip', [0,'0.25*h',0], [0,'0.3*h',0], 0.035, 0.065, 'accent', **A("style=='bulb'")),
      ell('t_body', [0,'0.13*h',0], [0.065,'0.13*h',0.065], 'glaze', **A("style=='tall'")),
      cyl('t_neck', [0,'0.22*h',0], [0,'0.34*h',0], 0.025, 'glaze', **A("style=='tall'")),
      fru('t_lip', [0,'0.32*h',0], [0,'0.36*h',0], 0.025, 0.05, 'accent', **A("style=='tall'")),
      ell('u_body', [0,'0.11*h',0], [0.12,'0.11*h',0.12], 'glaze', **A("style=='urn'")),
      fru('u_shoulder', [0,'0.18*h',0], [0,'0.23*h',0], 0.09, 0.05, 'glaze', **A("style=='urn'")),
      fru('u_lid', [0,'0.23*h',0], [0,'0.27*h',0], 0.07, 0.04, 'accent', **A("style=='urn'")),
      ell('u_knob', [0,'0.29*h',0], [0.025,0.025,0.025], 'accent', **A("style=='urn'")),
      cap('u_handle', [0.1,'0.18*h',0], [0.15,'0.13*h',0], 0.014, 'accent', mirror='x', **A("style=='urn'")),
      ell('p_body', [0,'0.075*h',0], [0.14,'0.075*h',0.14], 'glaze', **A("style=='pot'")),
      cyl('p_rim', [0,'0.14*h',0], [0,'0.17*h',0], 0.1, 'accent', **A("style=='pot'")),
      cyl('p_in', [0,'0.165*h',0], [0,'0.175*h',0], 0.075, 'dark', **A("style=='pot'")),
      fru('w_body', [0,0,0], [0,'0.1*h',0], 0.06, 0.12, 'glaze', **A("style=='bowl'")),
      cyl('w_in', [0,'0.095*h',0], [0,'0.105*h',0], 0.1, 'dark', **A("style=='bowl'")),
      cyl('w_rim', [0,'0.09*h',0], [0,'0.1*h',0], 0.125, 'accent', **A("style=='bowl'")),
      cyl('stripe_b', [0,'0.07*h',0], [0,'0.11*h',0], 0.101, 'accent', **A("band && style=='bulb'")),
      cyl('stripe_t', [0,'0.11*h',0], [0,'0.15*h',0], 0.066, 'accent', **A("band && style=='tall'")),
      cyl('stripe_u', [0,'0.1*h',0], [0,'0.13*h',0], 0.121, 'accent', **A("band && style=='urn'"))]
    return recipe('container.vase', 'Jarrón', p, {'root': {}}, parts, M(glaze='$glaze', accent='$accent', dark='bark'), [IDLE] + BREAK, vars={'h': 'height'}, tags=['jarrón', 'vasija', 'rompible'])

def jug():
    p = [E('style', 'Forma', [('jug', 'Jarra con asa'), ('amphora', 'Ánfora'), ('flask', 'Cantimplora'), ('pitcher', 'Aguamanil')], 'jug'),
         E('glaze', 'Esmalte', GLAZE, 'leather', 'material'), F('height', 'Altura', 1.0, 0.6, 1.6)]
    parts = [ell('j_body', [0,'0.1*h',0], [0.085,'0.1*h',0.085], 'glaze', **A("style=='jug'")),
      cyl('j_neck', [0,'0.18*h',0], [0,'0.24*h',0], 0.04, 'glaze', **A("style=='jug'")),
      cyl('j_lip', [0,'0.23*h',0], [0,'0.25*h',0], 0.05, 'glaze', **A("style=='jug'")),
      cap('j_handle_a', [0.04,'0.23*h',0], [0.115,'0.2*h',0], 0.014, 'glaze', **A("style=='jug'")),
      cap('j_handle_b', [0.115,'0.2*h',0], [0.095,'0.1*h',0], 0.014, 'glaze', **A("style=='jug'")),
      cone('a_point', [0,0,0], [0,'0.1*h',0], 0.03, 'glaze', **A("style=='amphora'")),
      ell('a_body', [0,'0.17*h',0], [0.085,'0.13*h',0.085], 'glaze', **A("style=='amphora'")),
      cyl('a_neck', [0,'0.26*h',0], [0,'0.34*h',0], 0.032, 'glaze', **A("style=='amphora'")),
      fru('a_lip', [0,'0.33*h',0], [0,'0.37*h',0], 0.032, 0.05, 'glaze', **A("style=='amphora'")),
      cap('a_handle', [0.03,'0.35*h',0], [0.1,'0.22*h',0], 0.013, 'glaze', mirror='x', **A("style=='amphora'")),
      ell('a_stand', [0,0.015,0], [0.06,0.015,0.06], 'dark', **A("style=='amphora'")),
      ell('f_body', [0,'0.1*h',0], [0.095,'0.1*h',0.04], 'glaze', **A("style=='flask'")),
      cyl('f_neck', [0,'0.18*h',0], [0,'0.24*h',0], 0.025, 'glaze', **A("style=='flask'")),
      cyl('f_cork', [0,'0.24*h',0], [0,'0.27*h',0], 0.022, 'cork', **A("style=='flask'")),
      cap('f_strap', [-0.09,'0.13*h',0.03], [0.0,'0.27*h',0.03], 0.008, 'cork', **A("style=='flask'")),
      fru('p_body', [0,0,0], [0,'0.2*h',0], 0.07, 0.055, 'glaze', **A("style=='pitcher'")),
      fru('p_top', [0,'0.2*h',0], [0,'0.26*h',0], 0.055, 0.08, 'glaze', **A("style=='pitcher'")),
      cone('p_spout', [0,'0.25*h',0.07], [0,'0.27*h',0.11], 0.025, 'glaze', **A("style=='pitcher'")),
      cap('p_handle', [-0.06,'0.24*h',0], [-0.11,'0.12*h',0], 0.014, 'glaze', **A("style=='pitcher'")),
      cyl('p_in', [0,'0.255*h',0], [0,'0.265*h',0], 0.065, 'dark', **A("style=='pitcher'"))]
    return recipe('container.jug', 'Jarra y ánfora', p, {'root': {}}, parts, M(glaze='$glaze', dark='bark', cork='wood_light'), [IDLE] + BREAK, vars={'h': 'height'}, tags=['jarra', 'ánfora', 'rompible'])

def basket():
    p = [E('style', 'Forma', [('round', 'Redonda con asa'), ('hamper', 'Cesta con tapa'), ('creel', 'Cesta de pescador')], 'round'),
         E('contents', 'Contenido', [('none', 'Vacía'), ('apples', 'Manzanas'), ('bread', 'Pan'), ('eggs', 'Huevos'), ('fish', 'Pescado')], 'none', 'contenido'), F('size', 'Tamaño', 1.0, 0.6, 1.6)]
    parts = [fru('r_body', [0,0,0], [0,'0.13*s',0], '0.08*s', '0.12*s', 'wicker', **A("style=='round'")),
      fru('r_band', [0,'0.05*s',0], [0,'0.065*s',0], '0.098*s', '0.1*s', 'wicker2', **A("style=='round'")),
      cyl('r_rim', [0,'0.125*s',0], [0,'0.14*s',0], '0.122*s', 'wicker2', **A("style=='round'")),
      cap('r_handle_l', ['-0.115*s','0.13*s',0], [0,'0.26*s',0], 0.011, 'wicker2', **A("style=='round'")),
      cap('r_handle_r', ['0.115*s','0.13*s',0], [0,'0.26*s',0], 0.011, 'wicker2', **A("style=='round'")),
      box('h_body', [0,'0.07*s',0], ['0.13*s','0.07*s','0.09*s'], 'wicker', **A("style=='hamper'")),
      box('h_band', [0,'0.07*s',0], ['0.133*s',0.008,'0.093*s'], 'wicker2', **A("style=='hamper'")),
      ell('h_lid', [0,0.0,'0.09*s'], ['0.135*s','0.05*s','0.095*s'], 'wicker2', bone='lid', **A("style=='hamper'")),
      box('h_clasp', [0,0.0,'0.18*s'], [0.012,0.02,0.006], 'iron', bone='lid', **A("style=='hamper'")),
      fru('c_body', [0,0,0], [0,'0.2*s',0], '0.05*s', '0.11*s', 'wicker', **A("style=='creel'")),
      cyl('c_rim', [0,'0.195*s',0], [0,'0.21*s',0], '0.112*s', 'wicker2', **A("style=='creel'")),
      cap('c_strap', ['-0.1*s','0.2*s',0], ['-0.1*s','0.34*s',0], 0.009, 'rope', **A("style=='creel'")),
      ell('c_lid', ['0.03*s','0.2*s',0], ['0.08*s',0.012,'0.1*s'], 'wicker2', rot=[0,0,12], **A("style=='creel'")),
      ell('item', ['0.06*s*cos(k*120+20)','ty+0.012*(k%2)','0.05*s*sin(k*120+20)'], [0.04,0.035,0.04], 'item', repeat=6, **{'as': 'k', 'if': "contents!='none' && contents!='fish' && style!='hamper'"}, jitter={'pos': 0.012}),
      ell('fish', ['0.04*s*(k-1)','ty+0.02','0.01*(k-1)'], [0.1,0.022,0.028], 'fishc', rot=[0, 'k*20-20', 'k*12'], repeat=3, **{'as': 'k', 'if': "contents=='fish'"})]
    itemm = {'apples': 'cloth_red', 'bread': 'cloth_ochre', 'eggs': 'cloth_linen', 'fish': 'steel_blue', 'none': 'cloth_red'}
    return recipe('container.basket', 'Cesta', p, {'root': {}, 'lid': {'parent': 'root', 'pos': [0, '0.14*s', '-0.09*s']}}, parts,
      M(wicker='wicker', wicker2='bark', rope='rope', iron='iron', item='cloth_red', fishc='steel_blue'),
      [IDLE, anim('open', 'hinge', 6, 10, bones=['lid'], axis='x', angle=-100), anim('close', 'hinge', 6, 10, bones=['lid'], axis='x', angle=-100, reverse=True)],
      vars={'s': 'size', 'ty': "style=='round' ? 0.14*s : 0.2*s"}, tags=['cesta', 'contenedor'])

def bucket():
    p = [E('style', 'Tipo', [('wood', 'Cubo de madera'), ('pail', 'Lechera'), ('metal', 'Cubo de metal')], 'wood'), B('water', 'Con agua', False),
         F('size', 'Tamaño', 1.0, 0.6, 1.5), WOOD()]
    parts = [fru('w_body', [0,0,0], [0,'0.16*s',0], '0.075*s', '0.095*s', 'wood', **A("style=='wood'")),
      fru('w_hoop', [0,'0.03*s',0], [0,'0.05*s',0], '0.08*s', '0.082*s', 'iron', **A("style=='wood'")),
      fru('w_hoop2', [0,'0.12*s',0], [0,'0.14*s',0], '0.091*s', '0.093*s', 'iron', **A("style=='wood'")),
      fru('p_body', [0,0,0], [0,'0.2*s',0], '0.07*s', '0.085*s', 'wood', **A("style=='pail'")),
      fru('p_neck', [0,'0.2*s',0], [0,'0.23*s',0], '0.085*s', '0.065*s', 'wood', **A("style=='pail'")),
      cone('p_spout', [0.06,'0.22*s',0], [0.12,'0.25*s',0], '0.02*s', 'wood', **A("style=='pail'")),
      fru('m_body', [0,0,0], [0,'0.16*s',0], '0.07*s', '0.095*s', 'metal', **A("style=='metal'")),
      cyl('m_rim', [0,'0.15*s',0], [0,'0.165*s',0], '0.098*s', 'iron', **A("style=='metal'")),
      cyl('wat', [0,'0.13*s',0], [0,'0.15*s',0], '0.085*s', 'water', **A("water && style!='pail'")),
      cap('h_l', ['-0.095*s','0.15*s',0], [0,'0.27*s',0], 0.009, 'iron', **A("style!='pail'")),
      cap('h_r', ['0.095*s','0.15*s',0], [0,'0.27*s',0], 0.009, 'iron', **A("style!='pail'")),
      cap('p_handle', ['-0.07*s','0.2*s',0], ['-0.07*s','0.3*s',0], 0.01, 'iron', **A("style=='pail'")),
      cyl('milk', [0,'0.2*s',0], [0,'0.205*s',0], '0.06*s', 'white', **A("water && style=='pail'"))]
    return recipe('container.bucket', 'Cubo', p, {'root': {}}, parts, M(wood='$wood', iron='iron', metal='metal', water='water', white='white'),
      [IDLE, anim('hit', 'shake', 6, 14, amp=3, shift=0.01)], vars={'s': 'size'}, tags=['cubo', 'contenedor'])

def cauldron():
    p = [E('content', 'Contenido', [('ink', 'Vacío'), ('cloth_green', 'Poción verde'), ('cloth_purple', 'Poción morada'), ('cloth_ochre', 'Estofado'), ('cloth_blue', 'Agua')], 'ink', 'contenido'),
         F('size', 'Tamaño', 1.0, 0.5, 1.6), METAL('iron'), B('handle', 'Con asa', True), B('fire', 'Con leña', False)]
    parts = [ell('body', [0,'0.12*s',0], ['0.14*s','0.115*s','0.14*s'], 'metal'),
      cyl('rim', [0,'0.2*s',0], [0,'0.22*s',0], '0.125*s', 'metal'),
      cyl('brew', [0,'0.205*s',0], [0,'0.23*s',0], '0.115*s', 'brew', bone='brew'),
      ell('bubble', ['0.05*s*cos(k*140)','0.24*s','0.05*s*sin(k*140)'], ['0.02*s','0.014*s','0.02*s'], 'bub', bone='brew', repeat=3, **{'as': 'k', 'if': "content!='ink'"}),
      cap('leg', ['0.1*s',0,'0.08*s'], ['0.075*s','0.06*s','0.06*s'], '0.016*s', 'metal', mirror='xz'),
      cap('h_l', ['-0.13*s','0.2*s',0], [0,'0.36*s',0], '0.01*s', 'metal', **A('handle')),
      cap('h_r', ['0.13*s','0.2*s',0], [0,'0.36*s',0], '0.01*s', 'metal', **A('handle')),
      cyl('log', ['-0.12*s',0.02,'0.12*s'], ['0.12*s',0.03,'0.1*s'], 0.022, 'wood', **A('fire'))]
    return recipe('container.cauldron', 'Caldero', p, {'root': {}, 'brew': {'parent': 'root', 'pos': [0, 0, 0]}}, parts, M(metal='$metal', brew='$content', bub='cloth_linen', wood='wood'),
      [IDLE, anim('bubble', 'pulse', 8, 8, bones=['brew'], amp=0.06, freq=2)], vars={'s': 'size'}, tags=['caldero', 'olla', 'contenedor'])

def crate_stack():
    p = [E('layout', 'Disposición', [('tower', 'Torre'), ('pyramid', 'Pirámide'), ('row', 'Hilera')], 'tower'), I('count', 'Cajas', 3, 2, 4),
         E('wood', 'Madera', [('wood', 'Oscura'), ('wood_light', 'Clara'), ('bark', 'Corteza')], 'wood_light', 'material'), F('tilt', 'Desorden', 1.0, 0, 2.5)]
    parts = [box('t_box', ['0.01*tilt*(k%2-0.5)','0.09+0.18*k','0.01*tilt*(k%2)'], [0.09,0.09,0.09], 'wood', repeat='count', **{'as': 'k', 'if': "layout=='tower'"}, jitter={'rot': 6, 'pos': 0.01}, round=0.005),
      box('t_band', ['0.01*tilt*(k%2-0.5)','0.09+0.18*k','0.01*tilt*(k%2)+0.092'], [0.07,0.02,0.004], 'wood2', repeat='count', **{'as': 'k', 'if': "layout=='tower'"}),
      box('p_bot', ['-0.1+0.2*k',0.09,0], [0.092,0.09,0.09], 'wood', repeat=2, **{'as': 'k', 'if': "layout=='pyramid'"}, jitter={'rot': 5, 'pos': 0.008}, round=0.005),
      box('p_top', [0,0.27,0], [0.09,0.09,0.09], 'wood', rot=[0,'tilt*8',0], **A("layout=='pyramid'"), round=0.005),
      box('p_band', ['-0.1+0.2*k',0.09,0.093], [0.07,0.02,0.004], 'wood2', repeat=2, **{'as': 'k', 'if': "layout=='pyramid'"}),
      box('r_box', ['(k-(count-1)/2)*0.2',0.09,'0.02*tilt*(k%2)'], [0.092,0.09,0.09], 'wood', repeat='count', **{'as': 'k', 'if': "layout=='row'"}, jitter={'rot': 8}, round=0.005),
      box('r_band', ['(k-(count-1)/2)*0.2',0.09,'0.02*tilt*(k%2)+0.093'], [0.07,0.02,0.004], 'wood2', repeat='count', **{'as': 'k', 'if': "layout=='row'"})]
    return recipe('container.crate_stack', 'Pila de cajas', p, {'root': {}}, parts, M(wood='$wood', wood2='bark'), [IDLE, anim('hit', 'shake', 6, 14, amp=2, shift=0.01)], tags=['cajas', 'pila'])

def barrel_group():
    p = [E('layout', 'Disposición', [('trio', 'Trío en el suelo'), ('stack', 'Apilados con uno tumbado')], 'trio'), WOOD(), METAL('iron')]
    def bar(n, cx, cz, cond, y0=0.0):
        return [fru(n + '_lo', [cx, y0, cz], [cx, y0 + 0.14, cz], 0.085, 0.105, 'wood', **A(cond)),
                fru(n + '_hi', [cx, y0 + 0.14, cz], [cx, y0 + 0.28, cz], 0.105, 0.085, 'wood', **A(cond)),
                fru(n + '_ha', [cx, y0 + 0.04, cz], [cx, y0 + 0.062, cz], 0.093, 0.097, 'metal', **A(cond)),
                fru(n + '_hb', [cx, y0 + 0.22, cz], [cx, y0 + 0.24, cz], 0.097, 0.093, 'metal', **A(cond)),
                cyl(n + '_lid', [cx, y0 + 0.275, cz], [cx, y0 + 0.285, cz], 0.085, 'wood2', **A(cond))]
    parts = bar('ta', -0.12, 0.0, "layout=='trio'") + bar('tb', 0.12, 0.02, "layout=='trio'") + bar('tc', 0.0, 0.2, "layout=='trio'") + \
            bar('sa', -0.11, 0, "layout=='stack'") + bar('sb', 0.11, 0, "layout=='stack'") + [
      fru('sl_a', [-0.2, 0.37, 0], [0, 0.37, 0], 0.085, 0.105, 'wood', **A("layout=='stack'")),
      fru('sl_b', [0, 0.37, 0], [0.2, 0.37, 0], 0.105, 0.085, 'wood', **A("layout=='stack'")),
      fru('sl_h1', [-0.15, 0.37, 0], [-0.12, 0.37, 0], 0.097, 0.1, 'metal', **A("layout=='stack'")),
      fru('sl_h2', [0.12, 0.37, 0], [0.15, 0.37, 0], 0.1, 0.097, 'metal', **A("layout=='stack'")),
      cyl('sl_cap', [0.2, 0.37, 0], [0.205, 0.37, 0], 0.085, 'wood2', **A("layout=='stack'"))]
    return recipe('container.barrel_group', 'Grupo de barriles', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', metal='$metal'), [IDLE, anim('hit', 'shake', 6, 14, amp=2, shift=0.01)], tags=['barriles', 'grupo'])

def jar_glass():
    p = [E('style', 'Tipo', [('jam', 'Tarro de conserva'), ('pickle', 'Frasco alto'), ('apothecary', 'Frasco de botica')], 'jam'),
         E('content', 'Contenido', [('cloth_red', 'Mermelada'), ('cloth_green', 'Encurtidos'), ('cloth_purple', 'Moras'), ('cloth_ochre', 'Miel'), ('cloth_teal', 'Poción')], 'cloth_red', 'contenido')]
    parts = [cyl('j_c', [0,0,0], [0,0.1,0], 0.066, 'content', **A("style=='jam'")), cyl('j_g', [0,0.1,0], [0,0.13,0], 0.062, 'glass', **A("style=='jam'")),
      cyl('j_lid', [0,0.13,0], [0,0.15,0], 0.068, 'lid', **A("style=='jam'")), box('j_lab', [0,0.07,0.06], [0.04,0.025,0.006], 'paper', **A("style=='jam'")),
      cyl('p_c', [0,0,0], [0,0.18,0], 0.046, 'content', **A("style=='pickle'")), cyl('p_g', [0,0.18,0], [0,0.22,0], 0.044, 'glass', **A("style=='pickle'")),
      cyl('p_lid', [0,0.22,0], [0,0.24,0], 0.048, 'lid', **A("style=='pickle'")), box('p_lab', [0,0.1,0.044], [0.03,0.04,0.006], 'paper', **A("style=='pickle'")),
      ell('a_g', [0,0.07,0], [0.085,0.075,0.085], 'glass', **A("style=='apothecary'")), ell('a_c', [0,0.06,0], [0.07,0.062,0.07], 'content', **A("style=='apothecary'")),
      cyl('a_neck', [0,0.13,0], [0,0.2,0], 0.03, 'glass', **A("style=='apothecary'")), cyl('a_cork', [0,0.2,0], [0,0.24,0], 0.026, 'cork', **A("style=='apothecary'")),
      box('a_lab', [0,0.07,0.08], [0.04,0.03,0.006], 'paper', **A("style=='apothecary'"))]
    return recipe('container.jar_glass', 'Frasco de cristal', p, {'root': {}}, parts, M(glass='glass', content='$content', lid='bronze', paper='paper', cork='wood_light'), [IDLE] + BREAK[:1] + BREAK[2:], tags=['frasco', 'tarro', 'rompible'])

for f, sub in [(chest, 'cofres'), (crate, 'cajas'), (barrel, 'barriles'), (keg, 'barriles'), (sack, 'sacos'), (pouch, 'sacos'), (vase, 'vasijas'), (jug, 'vasijas'),
               (basket, 'cajas'), (bucket, 'barriles'), (cauldron, 'vasijas'), (crate_stack, 'cajas'), (barrel_group, 'barriles'), (jar_glass, 'vasijas')]:
    add_recipe(f(), f'{CAT}/{sub}', f.__name__)
