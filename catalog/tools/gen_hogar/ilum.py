from lib import *
CAT = 'iluminacion'
def flames(bone='flame', s='f', x=0, z=0, y=0, cond='lit', suffix='', **k):
    c = dict(k); 
    if cond: c['if'] = cond
    return [
      ell('flame_o'+suffix, [x, f"{y}+0.04*{s}", z], [f"0.026*{s}", f"0.05*{s}", f"0.026*{s}"], 'flame', bone=bone, **c),
      ell('flame_c'+suffix, [x, f"{y}+0.025*{s}", f"{z}+0.012*{s}" if z != 0 else f"0.012*{s}"], [f"0.014*{s}", f"0.028*{s}", f"0.014*{s}"], 'flame_core', bone=bone, **c)]
def flick(amp=0.18, lean=4, fps=8, bones=('flame',), shift=('flame', 'flame_core')):
    return [anim('idle', 'flicker', 8, fps, bones=list(bones), amp=amp, lean=lean, shift=list(shift))]
LIT = B('lit', 'Encendida', True, 'llama')
FS = lambda d=1.0: F('flame_size', 'Tamaño de la llama', d, 0.5, 2.5, 'llama')

# ---------------- vela
def candle():
    p = [F('height', 'Altura de la vela', 1.0, 0.3, 2.2), B('holder', 'Platillo', True), B('drips', 'Gotas de cera', False),
         CLOTH('cloth_linen', 'wax', 'Cera'), FS(), LIT]
    parts = [cyl('dish', [0,0,0], [0,0.012,0], 0.075, 'brass', **{'if': 'holder'}),
      fru('rim', [0,0.012,0], [0,0.03,0], 0.03, 0.04, 'brass', **{'if': 'holder'}),
      cyl('wax', [0,0.012,0], [0,'h+0.03',0], 0.032, 'wax'),
      ell('drip_a', [0.03, 'h*0.7', 0.012], [0.012, 'h*0.45', 0.012], 'wax', **{'if': 'drips'}),
      ell('drip_b', [-0.012, 'h*0.8', 0.03], [0.011, 'h*0.3', 0.011], 'wax', **{'if': 'drips'}),
      ell('pool', [0, 'h+0.03', 0], [0.034, 0.008, 0.034], 'wax', **{'if': 'drips'}),
      cap('wick', [0,-0.012,0], [0,0,0], 0.005, 'ink', bone='flame')] + flames()
    return recipe('light.candle', 'Vela', p, {'root': {}, 'flame': {'parent': 'root', 'pos': [0, 'h+0.04', 0]}}, parts,
      M(brass='bronze', wax='$wax', ink='ink', **FLAME), flick(0.2, 5, 10), vars={'h': '0.12*height', 'f': 'flame_size'},
      tags=['luz', 'vela', 'fuego'], fit=0.5)

def candelabra():
    p = [I('candles', 'Velas', 3, 2, 8), E('layout', 'Disposición', [('row', 'En fila'), ('ring', 'En corona')], 'row'),
         F('height', 'Altura', 1.0, 0.6, 1.6), METAL('bronze'), CLOTH('cloth_linen', 'wax', 'Cera'), FS(), LIT]
    cx = "(k-(candles-1)/2)*sp"; ang = "k*360/candles"
    parts = [fru('base', [0,0,0], [0,0.03,0], 0.075, 0.03, 'metal'),
      cyl('stem', [0,0.02,0], [0,'ah',0], 0.014, 'metal'),
      ell('knob', [0,'ah*0.5',0], [0.026,0.02,0.026], 'metal'),
      box('bar', [0,'ah',0], ['sp*(candles-1)/2+0.02', 0.01, 0.014], 'metal', **{'if': "layout=='row'"}),
      cyl('tray', [0,'ah-0.01',0], [0,'ah+0.006',0], 'rr+0.03', 'metal', **{'if': "layout=='ring'"}),
      cyl('wax_r', ['rr*cos(%s)' % ang, 'ah+0.006', 'rr*sin(%s)' % ang], ['rr*cos(%s)' % ang, 'ah+0.1', 'rr*sin(%s)' % ang], 0.02, 'wax', repeat='candles', **{'as': 'k', 'if': "layout=='ring'"}),
      cyl('wax_l', [cx, 'ah+0.01', 0], [cx, 'ah+0.1', 0], 0.02, 'wax', repeat='candles', **{'as': 'k', 'if': "layout=='row'"}),
      cyl('cup', [cx, 'ah', 0], [cx, 'ah+0.025', 0], 0.03, 'metal', repeat='candles', **{'as': 'k', 'if': "layout=='row'"}),
      ] + [dict(x, repeat='candles', **{'as': 'k', 'if': ("lit && layout=='row'" if row else "lit && layout=='ring'")}) for row in (True, False) for x in
           flames(y='ah+0.1-0.045*0', s='f', x=(cx if row else 'rr*cos(%s)' % ang), z=(0 if row else 'rr*sin(%s)' % ang), cond=None, suffix=('_l' if row else '_r'))]
    return recipe('light.candelabra', 'Candelabro', p, {'root': {}, 'flame': {'parent': 'root', 'pos': [0, 0, 0]}}, parts,
      M(metal='$metal', wax='$wax', **FLAME), flick(0.1, 3, 8), vars={'ah': '0.2*height', 'sp': '0.075', 'rr': 'max(0.05,0.018*candles)', 'f': 'flame_size*0.8'}, tags=['luz', 'candelabro', 'fuego'])

def bottle_candle():
    p = [E('glass', 'Botella', [('glass', 'Vidrio'), ('cloth_green', 'Verde'), ('cloth_teal', 'Turquesa'), ('leather', 'Ámbar'), ('cloth_purple', 'Violeta')], 'cloth_green', 'material'),
         CLOTH('cloth_linen', 'wax', 'Cera'), F('height', 'Altura del cuello', 1.0, 0.5, 1.6), B('drips', 'Cera derretida', True), FS(), LIT]
    parts = [cyl('body', [0,0,0], [0,'hb',0], 0.06, 'glass'), fru('shoulder', [0,'hb',0], [0,'hb+0.05',0], 0.06, 0.024, 'glass'),
      cyl('neck', [0,'hb+0.05',0], [0,'hn',0], 0.024, 'glass'),
      cyl('wax', [0,'hn-0.01',0], [0,'hn+0.05',0], 0.02, 'wax'),
      fru('drips', [0,'hn-0.1',0], [0,'hn',0], 0.03, 0.026, 'wax', **{'if': 'drips'}),
      ell('drip_a', [0.026,'hn-0.04',0.01], [0.012,0.05,0.012], 'wax', **{'if': 'drips'}),
      cap('wick', [0,-0.01,0], [0,0,0], 0.005, 'ink', bone='flame')] + flames()
    return recipe('light.bottle_candle', 'Vela en botella', p, {'root': {}, 'flame': {'parent': 'root', 'pos': [0, 'hn+0.05+0.03', 0]}}, parts,
      M(glass='$glass', wax='$wax', ink='ink', **FLAME), flick(0.2, 5, 10), vars={'hb': '0.12', 'hn': '0.17+0.1*height', 'f': 'flame_size'}, tags=['luz', 'vela', 'botella'])

def torch_wall():
    p = [E('style', 'Estilo', [('torch', 'Antorcha de madera'), ('sconce', 'Aplique de hierro'), ('ring', 'Aro ornamental')], 'torch'),
         E('wallmat', 'Muro', [('stone', 'Piedra'), ('wood_light', 'Madera clara'), ('bark', 'Corteza')], 'stone', 'material'), B('wall', 'Con muro', True),
         METAL('iron'), FS(1.2), LIT]
    parts = [box('wall', [0,0.16,-0.1], [0.14,0.16,0.04], 'wallm', **{'if': 'wall'}),
      box('plate', [0,0.22,-0.055], [0.04,0.08,0.012], 'metal'),
      cyl('torch_pole', [0,0.14,-0.07], [0,0.34,0.03], 0.018, 'wood', **{'if': "style=='torch'"}),
      cyl('torch_head', [0,0.3,0.02], [0,0.4,0.05], 0.034, 'cloth', **{'if': "style=='torch'"}),
      cyl('torch_band', [0,0.26,0.0], [0,0.28,0.008], 0.024, 'metal', **{'if': "style=='torch'"}),
      cap('arm', [0,0.18,-0.06], [0,0.2,0.06], 0.012, 'metal', **{'if': "style=='sconce'"}),
      fru('cup', [0,0.2,0.06], [0,0.28,0.06], 0.02, 0.045, 'metal', **{'if': "style=='sconce'"}),
      cyl('wax_s', [0,0.26,0.06], [0,0.34,0.06], 0.026, 'wax', **{'if': "style=='sconce'"}),
      cap('arm_r', [0,0.2,-0.06], [0,0.2,0.07], 0.012, 'metal', **{'if': "style=='ring'"}),
      cyl('ring_o', [0,0.2,0.07], [0,0.3,0.07], 0.05, 'metal', **{'if': "style=='ring'"}),
      cyl('ring_i', [0,0.22,0.07], [0,0.31,0.07], 0.034, 'ember', **{'if': "style=='ring'"}),
      ] + flames(bone='flame', s='f')
    return recipe('light.torch_wall', 'Antorcha de pared', p, {'root': {}, 'flame': {'parent': 'root', 'pos': [0, "style=='torch' ? 0.4 : (style=='sconce' ? 0.34 : 0.31)", "style=='torch' ? 0.05 : 0.06"]}}, parts,
      M(wallm='$wallmat', metal='$metal', wood='wood', cloth='canvas', wax='cloth_linen', ember='ember', **FLAME), flick(0.18, 4, 9), vars={'f': 'flame_size'}, tags=['luz', 'antorcha', 'pared'])

def torch_stand():
    p = [E('base', 'Base', [('planted', 'Clavada en tierra'), ('tripod', 'Trípode de hierro'), ('block', 'Bloque de piedra')], 'planted'),
         E('head', 'Cabeza', [('wrap', 'Trapo empapado'), ('bowl', 'Cuenco')], 'wrap'), F('height', 'Altura', 1.0, 0.6, 1.8), METAL('iron'), FS(1.3), LIT]
    parts = [ell('mound', [0,0.0,0], [0.06,0.03,0.06], 'dirt', **{'if': "base=='planted'"}),
      cyl('pole', [0,0.02,0], [0,'hp',0], 0.016, 'wood'),
      cap('leg', [0.09,0,0.09], [0,'hp*0.45',0], 0.011, 'metal', mirror='xz', **{'if': "base=='tripod'"}),
      box('block', [0,0.04,0], [0.06,0.04,0.06], 'stone', **{'if': "base=='block'"}),
      cyl('head_w', [0,'hp-0.04',0], [0,'hp+0.05',0], 0.032, 'cloth', **{'if': "head=='wrap'"}),
      cyl('band', [0,'hp-0.05',0], [0,'hp-0.03',0], 0.026, 'metal', **{'if': "head=='wrap'"}),
      fru('bowl', [0,'hp-0.02',0], [0,'hp+0.04',0], 0.02, 0.06, 'metal', **{'if': "head=='bowl'"}),
      cyl('coal', [0,'hp+0.03',0], [0,'hp+0.045',0], 0.05, 'ember', **{'if': "head=='bowl'"})] + flames(s='f')
    return recipe('light.torch_stand', 'Antorcha de pie', p, {'root': {}, 'flame': {'parent': 'root', 'pos': [0, "hp+0.05", 0]}}, parts,
      M(wood='wood', metal='$metal', dirt='dirt', stone='stone', cloth='canvas', ember='ember', **FLAME), flick(0.2, 4, 9), vars={'hp': '0.4*height', 'f': 'flame_size'}, tags=['luz', 'antorcha', 'pie'])

def lantern():
    p = [E('style', 'Estilo', [('box', 'Cuadrado'), ('round', 'Redondo')], 'box'), F('height', 'Altura', 1.0, 0.6, 1.8), METAL('iron'),
         F('glow', 'Brillo de la llama', 1.0, 0.5, 1.6, 'llama'), B('hanging', 'Con asa', True), LIT]
    parts = [box('base', [0,0.012,0], [0.07,0.012,0.07], 'metal', **{'if': "style=='box'"}),
      box('posts', [0.062,'H*0.5+0.012',0.062], [0.008,'H*0.5',0.008], 'metal', mirror='xz', **{'if': "style=='box'"}),
      box('glass_back', [0,'H*0.5+0.012',-0.058], [0.054,'H*0.45',0.004], 'glass', **{'if': "style=='box'"}),
      cyl('base_r', [0,0,0], [0,0.03,0], 0.075, 'metal', **{'if': "style=='round'"}),
      cyl('glass_r', [0,0.03,0], [0,'H+0.01',0], 0.062, 'glass', **{'if': "style=='round' && !lit"}),
      cyl('glass_rl', [0,0.03,0], [0,'H+0.01',0], 0.062, 'warm', **{'if': "style=='round' && lit"}),
      cap('bars', [0.065,0.03,0], [0.065,'H+0.01',0], 0.007, 'metal', **{'if': "style=='round' && px>=32"}, repeat=4, **{'as': 'k'}, rot=[0, 'k*45', 0]),
      fru('top', [0,'H+0.02',0], [0,'H+0.07',0], 0.09, 0.03, 'metal'),
      cap('ring', [0,'H+0.07',0], [0,'H+0.12',0], 0.01, 'metal', **{'if': 'hanging'})] + flames(s='glow', y=0, cond='lit', bone='flame')
    return recipe('light.lantern', 'Farol', p, {'root': {}, 'flame': {'parent': 'root', 'pos': [0, 'H*0.5', 0]}}, parts,
      M(metal='$metal', glass='glass', warm=R(['#b8923a','#d8b45a','#f0d27e','#fff0b4']), **FLAME), flick(0.14, 3, 8), vars={'H': '0.2*height'}, tags=['luz', 'farol', 'fuego'], fit=0.5)

def paper_lantern():
    p = [E('shape', 'Forma', [('round', 'Esférico'), ('drum', 'Cilíndrico'), ('hex', 'Hexagonal')], 'round'),
         E('paper', 'Papel', [('cloth_red', 'Rojo'), ('cloth_ochre', 'Amarillo'), ('cloth_linen', 'Blanco'), ('cloth_blue', 'Azul'), ('cloth_green', 'Verde')], 'cloth_red', 'color'),
         B('pole', 'Con vara', False), B('tassel', 'Con borla', True), F('size', 'Tamaño', 1.0, 0.6, 1.5), LIT]
    parts = [cyl('stick', [0,0,0], [0,'0.34*size',0], 0.012, 'wood', **{'if': 'pole'}),
      cap('hook', [0,'0.34*size',0], [0.05,'0.36*size',0], 0.008, 'wood', **{'if': 'pole'}),
      ell('body_r', [0,'c',0], ['0.08*s','0.09*s','0.08*s'], 'paper', bone='glow', **{'if': "shape=='round'"}),
      cyl('body_d', [0,'c-0.07*s',0], [0,'c+0.07*s',0], '0.075*s', 'paper', bone='glow', **{'if': "shape=='drum'"}),
      cyl('body_h', [0,'c-0.07*s',0], [0,'c+0.07*s',0], '0.08*s', 'paper', bone='glow', rot=[0,15,0], **{'if': "shape=='hex'"}),
      cyl('cap_t', [0,'c+0.075*s',0], [0,'c+0.095*s',0], '0.04*s', 'ink', bone='glow'),
      cyl('cap_b', [0,'c-0.09*s',0], [0,'c-0.07*s',0], '0.04*s', 'ink', bone='glow'),
      ell('rib', [0,'c',0], ['0.084*s',0.01,'0.084*s'], 'ink', bone='glow', **{'if': "shape=='round' && px>=32"}),
      cap('tassel', [0,'c-0.1*s',0], [0,'c-0.17*s',0], 0.01, 'tas', bone='glow', **{'if': 'tassel'}),
      ell('tassel_end', [0,'c-0.18*s',0], [0.018,0.03,0.018], 'tas', bone='glow', **{'if': 'tassel'})]
    return recipe('light.paper_lantern', 'Farolillo de papel', p, {'root': {}, 'glow': {'parent': 'root', 'pos': [0, 0, 0]}}, parts,
      M(paper='$paper', ink='paint_black', wood='wood_light', tas='gold'), [anim('idle', 'flicker', 8, 6, bones=['glow'], amp=0.04, lean=1.2, shift=['paper'], shift_thr=0.4)],
      vars={'s': 'size', 'c': "pole ? 0.34*size+0.1 : 0.2*size+0.1"}, tags=['luz', 'farolillo'])

def oil_lamp():
    p = [E('style', 'Estilo', [('clay', 'Lámpara de barro'), ('hurricane', 'Quinqué de cristal'), ('brass', 'Lámpara de latón')], 'clay'),
         METAL('bronze'), FS(0.9), LIT]
    parts = [ell('clay_body', [0,0.03,0], [0.09,0.035,0.06], 'clay', **{'if': "style=='clay'"}),
      cap('clay_spout', [0.07,0.04,0], [0.14,0.07,0], 0.018, 'clay', **{'if': "style=='clay'"}),
      cap('clay_handle', [-0.07,0.04,0], [-0.12,0.1,0], 0.014, 'clay', **{'if': "style=='clay'"}),
      ell('clay_lid', [0,0.065,0], [0.04,0.015,0.03], 'clay', **{'if': "style=='clay'"}),
      cyl('h_base', [0,0,0], [0,0.03,0], 0.075, 'metal', **{'if': "style=='hurricane'"}),
      ell('h_tank', [0,0.07,0], [0.06,0.045,0.06], 'glass', **{'if': "style=='hurricane'"}),
      cyl('h_burner', [0,0.1,0], [0,0.125,0], 0.028, 'metal', **{'if': "style=='hurricane'"}),
      cyl('h_chimney', [0,0.125,0], [0,0.27,0], 0.034, 'glassx', **{'if': "style=='hurricane'"}),
      fru('h_chimney2', [0,0.125,0], [0,0.2,0], 0.05, 0.034, 'glassx', **{'if': "style=='hurricane'"}),
      cap('h_handle', [0.055,0.1,0], [0.075,0.22,0], 0.008, 'metal', **{'if': "style=='hurricane' && px>=32"}),
      fru('b_foot', [0,0,0], [0,0.04,0], 0.075, 0.04, 'metal', **{'if': "style=='brass'"}),
      cyl('b_stem', [0,0.04,0], [0,0.12,0], 0.018, 'metal', **{'if': "style=='brass'"}),
      fru('b_bowl', [0,0.12,0], [0,0.17,0], 0.025, 0.07, 'metal', **{'if': "style=='brass'"}),
      cyl('b_oil', [0,0.165,0], [0,0.175,0], 0.06, 'oil', **{'if': "style=='brass'"}),
      cap('b_wick', [0,0.17,0], [0,0.2,0], 0.012, 'ink', **{'if': "style=='brass'"})] + flames(s='f', cond='lit')
    return recipe('light.oil_lamp', 'Lámpara de aceite', p, {'root': {}, 'flame': {'parent': 'root', 'pos': ["style=='clay' ? 0.14 : 0", "style=='clay' ? 0.07 : (style=='hurricane' ? 0.13 : 0.19)", 0]}}, parts,
      M(clay='clay', metal='$metal', glass='glass', glassx=R(['#9a8a5a','#c4b27a','#e6d8a4','#faf2cc']), oil='dirt_rich', ink='ink', **FLAME), flick(0.14, 3, 8), vars={'f': 'flame_size'}, tags=['luz', 'lámpara', 'aceite'])

def lamp_modern():
    p = [E('style', 'Estilo', [('floor', 'De pie'), ('table', 'De mesa'), ('desk', 'Flexo')], 'floor'), CLOTH('cloth_linen', 'shade', 'Pantalla'),
         METAL('metal'), F('height', 'Altura', 1.0, 0.7, 1.4), LIT]
    parts = [cyl('f_base', [0,0,0], [0,0.02,0], 0.07, 'metal', **{'if': "style=='floor'"}),
      cyl('f_pole', [0,0.02,0], [0,'0.42*height',0], 0.011, 'metal', **{'if': "style=='floor'"}),
      fru('f_shade', [0,'0.42*height-0.01',0], [0,'0.42*height+0.1',0], 0.1, 0.065, 'shade', **{'if': "style=='floor'"}),
      cyl('t_base', [0,0,0], [0,0.025,0], 0.06, 'metal', **{'if': "style=='table'"}),
      ell('t_vase', [0,0.07,0], [0.045,0.06,0.045], 'metal', **{'if': "style=='table'"}),
      fru('t_shade', [0,0.12,0], [0,0.22,0], 0.095, 0.06, 'shade', **{'if': "style=='table'"}),
      cyl('d_base', [0,0,0], [0,0.02,0], 0.06, 'metal', **{'if': "style=='desk'"}),
      cap('d_arm1', [0,0.02,0], [-0.08,0.17,0], 0.01, 'metal', **{'if': "style=='desk'"}),
      cap('d_arm2', [-0.08,0.17,0], [0.03,0.26,0], 0.01, 'metal', **{'if': "style=='desk'"}),
      fru('d_shade', [0.03,0.26,0], [0.1,0.2,0], 0.03, 0.075, 'shade', **{'if': "style=='desk'"}),
      cyl('glow_f', [0,'0.42*height+0.095',0], [0,'0.42*height+0.1',0], 0.062, 'flame_core', bone='bulb', **{'if': "lit && style=='floor'"}),
      cyl('glow_t', [0,0.215,0], [0,0.222,0], 0.057, 'flame_core', bone='bulb', **{'if': "lit && style=='table'"}),
      ell('glow_d', [0.085,0.2,0], [0.045,0.015,0.045], 'flame_core', bone='bulb', **{'if': "lit && style=='desk'"})]
    return recipe('light.lamp_modern', 'Lámpara moderna', p, {'root': {}, 'bulb': {'parent': 'root', 'pos': [0, 0, 0]}}, parts,
      M(metal='$metal', shade='$shade', **FLAME), [anim('idle', 'flicker', 8, 6, bones=['bulb'], amp=0.02, lean=0.5, shift=['flame_core', 'shade'], shift_thr=0.5)], tags=['luz', 'lámpara', 'moderna'])

def campfire():
    p = [I('logs', 'Leños', 5, 3, 8), F('stack', 'Altura de la pila', 1.0, 0.4, 3.0), I('stones', 'Piedras del aro', 8, 0, 12), B('spit', 'Asador con olla', False),
         FS(1.5), LIT]
    a = "k*360/logs"
    parts = [cyl('log', ['0.19*cos(%s)' % a, 0.02, '0.19*sin(%s)' % a], [0, '0.04+0.06*stack', 0], 0.026, 'wood', repeat='logs', **{'as': 'k'}, jitter={'pos': 0.01}),
      ell('stone', ['0.25*cos(k*360/stones)', 0.015, '0.25*sin(k*360/stones)'], [0.04, 0.03, 0.04], 'stone', repeat='stones', **{'as': 'k', 'if': 'stones>0'}, jitter={'size': 0.15}),
      cyl('coals', [0,0,0], [0,0.025,0], 0.13, 'ember', **{'if': 'lit'}),
      cyl('ashes', [0,0,0], [0,0.02,0], 0.15, 'ash', **{'if': '!lit'}),
      cyl('post', [0.3,0,0], [0.3,0.32,0], 0.014, 'wood', mirror='x', **{'if': 'spit'}),
      cyl('bar', [-0.3,0.3,0], [0.3,0.3,0], 0.012, 'wood', **{'if': 'spit'}),
      fru('pot', [0,0.17,0], [0,0.27,0], 0.07, 0.1, 'iron', **{'if': 'spit'}),
      cap('hang', [0,0.27,0], [0,0.3,0], 0.01, 'iron', **{'if': 'spit'})]
    parts += flames(s='f') + [dict(x, id=x['id'] + '_b') for x in flames(s='f*0.7', x=0.07, z=0.05, suffix='2')] 
    return recipe('light.campfire', 'Fogata', p, {'root': {}, 'flame': {'parent': 'root', 'pos': [0, "0.03+0.03*stack", 0]}}, parts,
      M(wood='wood', stone='stone', ember='ember', ash='ash', iron='iron', **FLAME), flick(0.2, 5, 9), vars={'f': 'flame_size'}, tags=['luz', 'fogata', 'fuego', 'campamento'])

def brazier():
    p = [E('style', 'Estilo', [('tripod', 'Trípode'), ('pedestal', 'Pedestal'), ('basket', 'Cesta de barrotes')], 'tripod'), METAL('iron'),
         F('size', 'Tamaño', 1.0, 0.7, 1.5), FS(1.3), LIT]
    parts = [cap('t_leg', [0.1,0,0.1], [0.03,0.17,0.03], 0.013, 'metal', mirror='xz', **{'if': "style=='tripod'"}),
      fru('t_bowl', [0,0.15,0], [0,0.23,0], 0.06, 0.12, 'metal', **{'if': "style=='tripod'"}),
      fru('p_foot', [0,0,0], [0,0.05,0], 0.09, 0.04, 'metal', **{'if': "style=='pedestal'"}),
      cyl('p_stem', [0,0.05,0], [0,0.18,0], 0.028, 'metal', **{'if': "style=='pedestal'"}),
      fru('p_bowl', [0,0.17,0], [0,0.26,0], 0.05, 0.12, 'metal', **{'if': "style=='pedestal'"}),
      cyl('p_rim', [0,0.25,0], [0,0.265,0], 0.125, 'metal', **{'if': "style=='pedestal'"}),
      cap('b_leg', [0.07,0,0.07], [0.07,0.12,0.07], 0.014, 'metal', mirror='xz', **{'if': "style=='basket'"}),
      cyl('b_floor', [0,0.11,0], [0,0.13,0], 0.1, 'metal', **{'if': "style=='basket'"}),
      cap('b_bar', ['0.1*cos(k*45)', 0.12, '0.1*sin(k*45)'], ['0.12*cos(k*45)', 0.28, '0.12*sin(k*45)'], 0.01, 'metal', repeat=8, **{'as': 'k', 'if': "style=='basket'"}),
      cyl('b_ring', [0,0.27,0], [0,0.285,0], 0.125, 'metal', **{'if': "style=='basket'"}),
      cyl('coal', [0,'ty-0.02',0], [0,'ty',0], 0.09, 'ember', **{'if': 'lit'}), cyl('ashb', [0,'ty-0.02',0], [0,'ty',0], 0.09, 'ash', **{'if': '!lit'})] + flames(s='f')
    return recipe('light.brazier', 'Brasero', p, {'root': {}, 'flame': {'parent': 'root', 'pos': [0, 'ty', 0]}}, parts,
      M(metal='$metal', ember='ember', ash='ash', **FLAME), flick(0.18, 4, 9), vars={'f': 'flame_size', 'ty': "style=='tripod' ? 0.22 : (style=='pedestal' ? 0.255 : 0.24)"}, tags=['luz', 'brasero', 'fuego'])

def fireplace():
    p = [B('hood', 'Campana cónica', False), F('width', 'Anchura', 1.0, 0.7, 1.5), F('height', 'Altura', 1.0, 0.7, 1.4), B('mantel', 'Repisa', True),
         E('masonry', 'Mampostería', [('stone', 'Piedra'), ('wood_light', 'Madera clara'), ('bark', 'Corteza')], 'stone', 'material'), FS(1.9), LIT]
    parts = [box('hearth', [0,0.012,0.06], ['w+0.04',0.012,0.1], 'mason'),
      box('pillars', ['w-0.025','H*0.5',0], [0.05,'H*0.5',0.1], 'mason', mirror='x'),
      box('back', [0,'H*0.5',-0.08], ['w','H*0.5',0.03], 'dark'),
      box('lintel', [0,'H+0.03',0], ['w+0.05',0.04,0.11], 'mason'),
      box('mantel', [0,'H+0.08',0.02], ['w+0.08',0.015,0.13], 'wood', **{'if': 'mantel'}),
      box('stack', [0,'H+0.2',-0.04], ['w*0.7',0.12,0.07], 'mason', **{'if': '!hood'}),
      fru('hood_f', [0,'H+0.06',-0.02], [0,'H+0.3',-0.05], 'w*1.2', 0.05, 'mason', scale=[1, 0.55], **{'if': 'hood'}),
      box('log_a', [-0.04,0.045,0.0], [0.11,0.03,0.03], 'wood', rot=[0,10,0]),
      cyl('log_b', [-0.1,0.07,0.04], [0.1,0.07,-0.02], 0.03, 'wood'),
      cyl('coals', [0,0.02,0], [0,0.035,0], 0.12, 'ember', scale=[1,0.5], **{'if': 'lit'})] + flames(s='f', y=0)
    return recipe('light.fireplace', 'Chimenea', p, {'root': {}, 'flame': {'parent': 'root', 'pos': [0, 0.07, 0.0]}}, parts,
      M(mason='$masonry', dark='ink', wood='wood', ember='ember', **FLAME), flick(0.15, 3, 8), vars={'w': '0.2*width', 'H': '0.24*height', 'f': 'flame_size'}, tags=['luz', 'chimenea', 'fuego', 'hogar'])

def bonfire():
    p = [I('layers', 'Capas de leña', 3, 1, 6), F('width', 'Anchura', 1.0, 0.6, 1.6), B('stones', 'Aro de piedras', True), FS(2.0), LIT, B('charred', 'Chamuscada', False, 'desgaste')]
    parts = [cyl('base_log', ['0.2*width*(1-0.2*k)*cos(k*90)','0.03+0.052*k','0.2*width*(1-0.2*k)*sin(k*90)'], ['-0.2*width*(1-0.2*k)*cos(k*90)','0.03+0.052*k','-0.2*width*(1-0.2*k)*sin(k*90)'], 0.028, 'log', repeat='layers*2', **{'as': 'k'}),
      cyl('upright', ['0.14*width*cos(k*72)',0.02,'0.14*width*sin(k*72)'], [0,'0.1+0.05*layers',0], 0.024, 'log', repeat=5, **{'as': 'k'}, jitter={'pos': 0.01}),
      ell('stone', ['0.3*width*cos(k*360/10)',0.015,'0.3*width*sin(k*360/10)'], [0.045,0.035,0.045], 'stone', repeat=10, **{'as': 'k', 'if': 'stones'}, jitter={'size': 0.15}),
      cyl('coals', [0,0,0], [0,0.025,0], '0.22*width', 'ember', **{'if': 'lit'}),
      cyl('ashes', [0,0,0], [0,0.02,0], '0.24*width', 'ash', **{'if': '!lit'}),
      ell('spark', ['0.08*cos(k*137)', "0.2*f*0.18+0.02*k", '0.08*sin(k*137)'], [0.008,0.012,0.008], 'flame_core', bone='flame', repeat=4, **{'as': 'k', 'if': 'lit && px>=32'})]
    parts += flames(s='f', y=0) + flames(s='f*0.75', x=0.06, z=0.05, y=0, suffix='2') + flames(s='f*0.65', x=-0.06, z=-0.04, y=0, suffix='3')
    return recipe('light.bonfire', 'Hoguera', p, {'root': {}, 'flame': {'parent': 'root', 'pos': [0, '0.06+0.04*layers', 0]}}, parts,
      M(log='wood', stone='stone', ember='ember', ash='ash', **FLAME), flick(0.22, 6, 9), vars={'f': 'flame_size'}, tags=['luz', 'hoguera', 'fuego'])

RECS = [candle, candelabra, bottle_candle, torch_wall, torch_stand, lantern, paper_lantern, oil_lamp, lamp_modern, campfire, brazier, fireplace, bonfire]
SUB = {'candle': 'velas', 'candelabra': 'velas', 'bottle_candle': 'velas', 'torch_wall': 'antorchas', 'torch_stand': 'antorchas', 'lantern': 'faroles', 'paper_lantern': 'faroles',
       'oil_lamp': 'lamparas', 'lamp_modern': 'lamparas', 'campfire': 'fuego', 'brazier': 'fuego', 'fireplace': 'fuego', 'bonfire': 'fuego'}
for f in RECS:
    add_recipe(f(), f'{CAT}/{SUB[f.__name__]}', f.__name__)
