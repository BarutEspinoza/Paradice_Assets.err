from lib import *
def A(s): return {'if': s}
IDLE = anim('idle', 'static')
SW = lambda bones, amp=2.5, preset='gentle', fps=6, name='idle': anim(name, 'sway', 8, fps, bones=bones, amp=amp, preset=preset)

def planter():
    p = [E('pot', 'Maceta', [('round', 'Redonda'), ('tall', 'Alta'), ('box', 'Jardinera'), ('bowl', 'Cuenco ancho')], 'round'),
         E('plant', 'Planta', [('leafy', 'Follaje'), ('flower', 'Flores'), ('cactus', 'Cactus'), ('sapling', 'Arbolito'), ('herb', 'Hierbas'), ('bamboo', 'Bambú')], 'leafy'),
         E('leaf', 'Hoja', 'leaf', 'leaf_green', 'color'), CLOTH('cloth_red', 'bloom', 'Flor'), E('pottery', 'Barro', [('leather', 'Barro'), ('cloth_ochre', 'Ocre'), ('stone', 'Piedra'), ('white', 'Blanco'), ('cloth_blue', 'Azul')], 'leather', 'material'),
         F('size', 'Tamaño de la planta', 1.0, 0.6, 1.5)]
    parts = [fru('r_pot', [0,0,0], [0,0.14,0], 0.07, 0.1, 'pot', **A("pot=='round'")), cyl('r_rim', [0,0.13,0], [0,0.16,0], 0.108, 'pot2', **A("pot=='round'")),
      fru('t_pot', [0,0,0], [0,0.22,0], 0.07, 0.085, 'pot', **A("pot=='tall'")), cyl('t_rim', [0,0.21,0], [0,0.235,0], 0.09, 'pot2', **A("pot=='tall'")),
      box('b_pot', [0,0.07,0], [0.2,0.07,0.07], 'pot', **A("pot=='box'")), box('b_rim', [0,0.145,0], [0.205,0.01,0.075], 'pot2', **A("pot=='box'")),
      fru('w_pot', [0,0,0], [0,0.09,0], 0.08, 0.14, 'pot', **A("pot=='bowl'")), cyl('w_rim', [0,0.08,0], [0,0.1,0], 0.145, 'pot2', **A("pot=='bowl'")),
      cyl('soil', [0,'ph-0.01',0], [0,'ph+0.003',0], 0.085, 'soil', **A("pot!='box'")), box('soil_b', [0,'ph-0.01',0], [0.19,0.006,0.062], 'soil', **A("pot=='box'")),
      ell('leaf', ['0.06*size*cos(k*72)','ph+0.07*size+0.03*(k%2)','0.06*size*sin(k*72)'], ['0.05*size','0.09*size','0.05*size'], 'leaf', bone='plant', repeat=6, **{'as': 'k', 'if': "plant=='leafy'"}, jitter={'pos': 0.01}),
      ell('leaf_c', [0,'ph+0.11*size',0], ['0.05*size','0.1*size','0.05*size'], 'leaf', bone='plant', **A("plant=='leafy'")),
      cap('stem', ['0.05*size*cos(k*72)','ph','0.05*size*sin(k*72)'], ['0.06*size*cos(k*72)','ph+0.13*size+0.03*(k%2)','0.06*size*sin(k*72)'], 0.006, 'leaf', bone='plant', repeat=5, **{'as': 'k', 'if': "plant=='flower'"}),
      ell('bloom', ['0.06*size*cos(k*72)','ph+0.15*size+0.03*(k%2)','0.06*size*sin(k*72)'], [0.03,0.025,0.03], 'bloom', bone='plant', repeat=5, **{'as': 'k', 'if': "plant=='flower'"}),
      ell('bloom_c', ['0.06*size*cos(k*72)','ph+0.15*size+0.03*(k%2)+0.012','0.06*size*sin(k*72)'], [0.012,0.012,0.012], 'gold', bone='plant', repeat=5, **{'as': 'k', 'if': "plant=='flower' && px>=32"}),
      ell('flower_leaf', ['0.07*cos(k*120+20)','ph+0.03','0.07*sin(k*120+20)'], [0.035,0.03,0.035], 'leaf', bone='plant', repeat=3, **{'as': 'k', 'if': "plant=='flower'"}),
      cyl('cac', [0,'ph','0'], [0,'ph+0.22*size',0], 0.04, 'leaf', bone='plant', **A("plant=='cactus'")),
      ell('cac_top', [0,'ph+0.22*size',0], [0.04,0.025,0.04], 'leaf', bone='plant', **A("plant=='cactus'")),
      cap('cac_arm', [0.035,'ph+0.1*size',0], [0.09,'ph+0.12*size',0], 0.022, 'leaf', bone='plant', **A("plant=='cactus'")),
      cap('cac_arm_u', [0.09,'ph+0.12*size',0], [0.09,'ph+0.2*size',0], 0.022, 'leaf', bone='plant', **A("plant=='cactus'")),
      cap('cac_arm2', [-0.035,'ph+0.07*size',0], [-0.075,'ph+0.09*size',0], 0.02, 'leaf', bone='plant', **A("plant=='cactus'")),
      cap('cac_arm2u', [-0.075,'ph+0.09*size',0], [-0.075,'ph+0.15*size',0], 0.02, 'leaf', bone='plant', **A("plant=='cactus'")),
      ell('cac_flower', [0,'ph+0.255*size',0], [0.018,0.018,0.018], 'bloom', bone='plant', **A("plant=='cactus'")),
      cap('trunk', [0,'ph','0'], [0.01,'ph+0.15*size',0], 0.016, 'bark', bone='plant', **A("plant=='sapling'")),
      ell('can', ['0.06*size*cos(k*120)','ph+0.17*size+0.03*(k%2)','0.06*size*sin(k*120)'], ['0.07*size','0.055*size','0.07*size'], 'leaf', bone='plant', repeat=3, **{'as': 'k', 'if': "plant=='sapling'"}),
      ell('can_top', [0.01,'ph+0.24*size',0], ['0.06*size','0.05*size','0.06*size'], 'leaf', bone='plant', **A("plant=='sapling'")),
      ell('herb', ['0.05*size*cos(k*51)','ph+0.03+0.012*(k%3)','0.05*size*sin(k*51)'], ['0.03*size','0.035*size','0.03*size'], 'leaf', bone='plant', repeat=7, **{'as': 'k', 'if': "plant=='herb'"}, jitter={'pos': 0.01}),
      cyl('bamboo', ['0.05*cos(k*72)','ph','0.05*sin(k*72)'], ['0.05*cos(k*72)','ph+(0.2+0.06*(k%3))*size','0.05*sin(k*72)'], 0.014, 'leaf', bone='plant', repeat=5, **{'as': 'k', 'if': "plant=='bamboo'"}),
      cyl('node', ['0.05*cos(k*72)','ph+0.1*size','0.05*sin(k*72)'], ['0.05*cos(k*72)','ph+0.112*size','0.05*sin(k*72)'], 0.017, 'leaf2', bone='plant', repeat=5, **{'as': 'k', 'if': "plant=='bamboo' && px>=32"}),
      ell('bam_leaf', ['0.05*cos(k*72)','ph+(0.22+0.06*(k%3))*size','0.05*sin(k*72)'], [0.03,0.02,0.03], 'leaf', bone='plant', repeat=5, **{'as': 'k', 'if': "plant=='bamboo'"})]
    return recipe('deco.planter', 'Maceta con planta', p, {'root': {}, 'plant': {'parent': 'root', 'pos': [0, 0, 0]}}, parts, M(pot='$pottery', pot2='$pottery', soil='dirt_rich', leaf='$leaf', leaf2='leaf_dark', bloom='$bloom', gold='gold', bark='bark'),
      [anim('idle', 'sway', 8, 6, bones=['plant'], amp=2.5, preset='gentle')], vars={'ph': "pot=='round' ? 0.14 : (pot=='tall' ? 0.22 : (pot=='box' ? 0.14 : 0.09))"}, tags=['maceta', 'planta', 'jardín'])

def rug():
    p = [E('shape', 'Forma', [('rect', 'Rectangular'), ('round', 'Redonda'), ('runner', 'Pasillera')], 'rect'), CLOTH('cloth_red', 'main', 'Color principal'), CLOTH('cloth_ochre', 'accent', 'Color del borde'),
         E('pattern', 'Dibujo', [('border', 'Solo borde'), ('diamond', 'Rombos'), ('stripes', 'Rayas'), ('medallion', 'Medallón')], 'border'), B('fringe', 'Flecos', True)]
    parts = [box('r_base', [0,0.006,0], ['rw','0.006','rl'], 'accent', **A("shape!='round'")),
      box('r_in', [0,0.0095,0], ['rw-0.025','0.005','rl-0.025'], 'main', **A("shape!='round'")),
      cyl('o_base', [0,0,0], [0,0.012,0], 0.2, 'accent', **A("shape=='round'")),
      cyl('o_in', [0,0.012,0], [0,0.017,0], 0.17, 'main', **A("shape=='round'")),
      box('p_diamond', [0,0.0145,0], ['rw*0.5','0.003','rl*0.5'], 'accent', rot=[0,45,0], **A("pattern=='diamond' && shape!='round'")),
      box('p_diamond2', [0,0.0175,0], ['rw*0.28','0.003','rl*0.28'], 'main', rot=[0,45,0], **A("pattern=='diamond' && shape!='round'")),
      box('p_stripe', [0,0.0145,'rl*(k-1)*0.55'], ['rw-0.04','0.003',0.016], 'accent', repeat=3, **{'as': 'k', 'if': "pattern=='stripes' && shape!='round'"}),
      ell('p_med', [0,0.0145,0], ['rw*0.55',0.003,'rl*0.5'], 'accent', **A("pattern=='medallion' && shape!='round'")),
      ell('p_med2', [0,0.0175,0], ['rw*0.3',0.003,'rl*0.28'], 'main', **A("pattern=='medallion' && shape!='round'")),
      cyl('o_ring', [0,0.017,0], [0,0.02,0], 0.1, 'accent', **A("shape=='round' && pattern!='border'")),
      cyl('o_ring2', [0,0.02,0], [0,0.023,0], 0.06, 'main', **A("shape=='round' && pattern!='border'")),
      cap('fr', ['rw*(k/4-1)*1.0','0.005','rl+0.015'], ['rw*(k/4-1)*1.0',0.005,'rl+0.04'], 0.004, 'accent', repeat=9, mirror='z', **{'as': 'k', 'if': "fringe && shape!='round'"})]
    return recipe('deco.rug', 'Alfombra', p, {'root': {}}, parts, M(main='$main', accent='$accent'), vars={'rw': "shape=='runner' ? 0.1 : 0.22", 'rl': "shape=='runner' ? 0.34 : 0.3"}, tags=['alfombra', 'suelo', 'decoración'])

def painting():
    p = [E('style', 'Estilo', [('easel', 'Caballete con lienzo'), ('frame', 'Cuadro apoyado'), ('mirror', 'Espejo de pie'), ('wall', 'Cuadro en muro')], 'easel'), WOOD(), METAL('gold', 'frame_m'),
         E('scene', 'Escena', [('cloth_blue', 'Cielo'), ('cloth_green', 'Paisaje'), ('cloth_red', 'Atardecer'), ('cloth_purple', 'Retrato')], 'cloth_green', 'contenido')]
    parts = [cap('e_leg', [0.0,0.4,-0.08], [0.0,0.0,-0.14], 0.012, 'wood', **A("style=='easel'")),
      cap('e_leg2', [-0.1,0.0,0.07], [0.0,0.42,0.0], 0.012, 'wood', mirror='x', **A("style=='easel'")),
      box('e_shelf', [0,0.18,0.06], [0.11,0.008,0.03], 'wood', **A("style=='easel'")),
      box('e_canvas', [0,0.3,0.05], [0.1,0.11,0.008], 'canvas', rot=[-8,0,0], **A("style=='easel'")),
      box('e_scene', [0,0.28,0.06], [0.085,0.09,0.004], 'scene', rot=[-8,0,0], **A("style=='easel'")),
      ell('e_sun', [0.03,0.34,0.065], [0.02,0.02,0.01], 'gold', rot=[-8,0,0], **A("style=='easel' && scene!='cloth_purple'")),
      ell('e_face', [0,0.3,0.065], [0.025,0.035,0.01], 'skin', rot=[-8,0,0], **A("style=='easel' && scene=='cloth_purple'")),
      box('f_frame', [0,0.2,0], [0.12,0.16,0.012], 'fm', rot=[-12,0,0], **A("style=='frame'")),
      box('f_scene', [0,0.2,0.013], [0.1,0.14,0.004], 'scene', rot=[-12,0,0], **A("style=='frame'")),
      ell('f_sun', [0.04,0.28,0.02], [0.02,0.02,0.008], 'gold', rot=[-12,0,0], **A("style=='frame' && scene!='cloth_purple'")),
      ell('f_face', [0,0.22,0.02], [0.035,0.05,0.008], 'skin', rot=[-12,0,0], **A("style=='frame' && scene=='cloth_purple'")),
      box('f_foot', [0,0.02,-0.12], [0.11,0.02,0.02], 'wood', **A("style=='frame'")),
      box('m_frame', [0,0.26,0], [0.1,0.24,0.012], 'fm', **A("style=='mirror'")),
      box('m_glass', [0,0.26,0.013], [0.085,0.22,0.004], 'glass', **A("style=='mirror'")),
      box('m_shine', [0.03,0.3,0.017], [0.012,0.1,0.002], 'white', rot=[0,0,12], **A("style=='mirror'")),
      box('m_foot', [0.1,0.03,0.0], [0.012,0.03,0.07], 'wood', mirror='x', **A("style=='mirror'")),
      box('w_wall', [0,0.18,-0.05], [0.2,0.18,0.04], 'stone', **A("style=='wall'")),
      box('w_frame', [0,0.22,-0.005], [0.12,0.1,0.012], 'fm', **A("style=='wall'")),
      box('w_scene', [0,0.22,0.008], [0.1,0.082,0.004], 'scene', **A("style=='wall'")),
      ell('w_sun', [0.04,0.26,0.012], [0.02,0.02,0.006], 'gold', **A("style=='wall' && scene!='cloth_purple'"))]
    return recipe('deco.painting', 'Cuadro y espejo', p, {'root': {}}, parts, M(wood='$wood', fm='$frame_m', canvas='cloth_linen', scene='$scene', gold='gold', skin='skin_1', glass='glass', white='white', stone='stone'), tags=['cuadro', 'espejo', 'caballete'])

def clock():
    p = [E('style', 'Estilo', [('grandfather', 'Reloj de pie'), ('mantel', 'Reloj de sobremesa'), ('sundial', 'Reloj de sol'), ('tower', 'Reloj de torre')], 'grandfather'), WOOD(), METAL('gold', 'face_m')]
    parts = [box('g_base', [0,0.04,0], [0.075,0.04,0.065], 'wood', **A("style=='grandfather'")),
      box('g_body', [0,0.24,0], [0.06,0.18,0.055], 'wood', **A("style=='grandfather'")),
      box('g_glass', [0,0.2,0.056], [0.04,0.1,0.003], 'glass', **A("style=='grandfather'")),
      cyl('pend', [0,0.0,0], [0,-0.1,0], 0.001, 'face', bone='pend', **A('false')),
      cap('pend_rod', [0,0,0], [0,-0.14,0], 0.005, 'face', bone='pend', **A("style=='grandfather'")),
      ell('pend_bob', [0,-0.14,0], [0.022,0.022,0.01], 'face', bone='pend', **A("style=='grandfather'")),
      box('g_head', [0,0.46,0.0], [0.07,0.05,0.06], 'wood', **A("style=='grandfather'")),
      cyl('g_face', [0,0.46,0.06], [0,0.46,0.064], 0.045, 'dial', rot=[90,0,0], **A("style=='grandfather'")),
      ell('g_top', [0,0.53,0.0], [0.07,0.03,0.055], 'wood', **A("style=='grandfather'")),
      box('h_hand', [0,0.475,0.066], [0.004,0.022,0.002], 'ink', **A("style=='grandfather'")),
      box('h_hand2', [0.012,0.46,0.066], [0.016,0.004,0.002], 'ink', **A("style=='grandfather'")),
      box('m_body', [0,0.08,0], [0.11,0.08,0.05], 'wood', **A("style=='mantel'")),
      ell('m_top', [0,0.17,0], [0.1,0.04,0.045], 'wood', **A("style=='mantel'")),
      cyl('m_face', [0,0.1,0.05], [0,0.1,0.054], 0.06, 'dial', rot=[90,0,0], **A("style=='mantel'")),
      box('m_hand', [0,0.12,0.056], [0.004,0.025,0.002], 'ink', **A("style=='mantel'")),
      box('m_hand2', [0.014,0.1,0.056], [0.018,0.004,0.002], 'ink', **A("style=='mantel'")),
      ell('m_foot', [0.08,0.0,0.0], [0.02,0.012,0.03], 'face', mirror='x', **A("style=='mantel'")),
      cyl('s_base', [0,0,0], [0,0.12,0], 0.07, 'stone', **A("style=='sundial'")),
      cyl('s_plate', [0,0.12,0], [0,0.14,0], 0.13, 'face', **A("style=='sundial'")),
      cyl('s_ring', [0,0.14,0], [0,0.145,0], 0.11, 'dial', **A("style=='sundial'")),
      box('s_gnomon', [0,0.17,-0.02], [0.004,0.04,0.07], 'face', rot=[-30,0,0], **A("style=='sundial'")),
      box('t_tower', [0,0.3,0], [0.1,0.3,0.1], 'stone', **A("style=='tower'")),
      cyl('t_face', [0,0.45,0.1], [0,0.45,0.106], 0.075, 'dial', rot=[90,0,0], **A("style=='tower'")),
      box('t_hand', [0,0.47,0.108], [0.005,0.03,0.002], 'ink', **A("style=='tower'")),
      box('t_hand2', [0.02,0.45,0.108], [0.022,0.005,0.002], 'ink', **A("style=='tower'")),
      cone('t_roof', [0,0.6,0], [0,0.82,0], 0.13, 'roofc', **A("style=='tower'")),
      box('t_door', [0,0.08,0.1], [0.03,0.07,0.004], 'wood', **A("style=='tower'"))]
    parts = [q for q in parts if q['id'] != 'pend']
    return recipe('deco.clock', 'Reloj', p, {'root': {}, 'pend': {'parent': 'root', 'pos': [0, 0.28, 0.04]}}, parts, M(wood='$wood', face='$face_m', dial='cloth_linen', ink='ink', glass='glass', stone='stone', roofc='terracotta'),
      [anim('idle', 'bob', 8, 6, bones=['pend'], amp=0.0, roll=10, freq=1)], tags=['reloj', 'decoración'])

def statue():
    p = [E('style', 'Estatua', [('knight', 'Caballero'), ('angel', 'Ángel con alas'), ('bust', 'Busto sobre columna'), ('column', 'Columna rota'), ('obelisk', 'Obelisco'), ('hero', 'Héroe con espada')], 'knight'),
         E('mat', 'Material', [('stone', 'Piedra'), ('cloth_linen', 'Mármol'), ('bronze', 'Bronce'), ('gold', 'Oro'), ('iron', 'Hierro')], 'stone', 'material'), B('pedestal', 'Con pedestal', True)]
    parts = [box('ped', [0,0.05,0], [0.1,0.05,0.1], 'mat2', **A('pedestal && style!="column" && style!="obelisk"')),
      box('ped_top', [0,0.105,0], [0.11,0.012,0.11], 'mat2', **A('pedestal && style!="column" && style!="obelisk"')),
      cyl('k_legs', [0,'py',0], [0,'py+0.1',0], 0.045, 'mat', **A("style=='knight'")),
      cyl('k_body', [0,'py+0.1',0], [0,'py+0.2',0], 0.055, 'mat', **A("style=='knight'")),
      ell('k_head', [0,'py+0.24',0], [0.035,0.04,0.035], 'mat', **A("style=='knight'")),
      cone('k_plume', [0,'py+0.26',0], [0,'py+0.32',-0.02], 0.02, 'mat2', **A("style=='knight'")),
      cap('k_arm', [0.06,'py+0.18',0], [0.08,'py+0.08',0.04], 0.018, 'mat', mirror='x', **A("style=='knight'")),
      box('k_shield', [-0.09,'py+0.12',0.05], [0.012,0.05,0.035], 'mat2', **A("style=='knight'")),
      cap('k_sword', [0.08,'py+0.06',0.04], [0.08,'py+0.3',0.04], 0.008, 'mat2', **A("style=='knight'")),
      box('k_guard', [0.08,'py+0.12',0.04], [0.03,0.006,0.008], 'mat2', **A("style=='knight'")),
      cyl('a_body', [0,'py',0], [0,'py+0.2',0], 0.045, 'mat', **A("style=='angel'")),
      ell('a_head', [0,'py+0.24',0], [0.035,0.04,0.035], 'mat', **A("style=='angel'")),
      ell('a_wing', [0.08,'py+0.18',-0.05], [0.015,0.12,0.06], 'mat2', mirror='x', rot=[0,0,-15], **A("style=='angel'")),
      ell('a_wing2', [0.12,'py+0.26',-0.05], [0.012,0.07,0.05], 'mat2', mirror='x', rot=[0,0,-35], **A("style=='angel'")),
      cap('a_arm', [0.05,'py+0.17',0], [0.06,'py+0.1',0.05], 0.014, 'mat', mirror='x', **A("style=='angel'")),
      cyl('a_halo', [0,'py+0.3',0], [0,'py+0.306',0], 0.035, 'gold', **A("style=='angel'")),
      cyl('b_col', [0,0,0], [0,0.25,0], 0.055, 'mat2', **A("style=='bust'")),
      cyl('b_cap', [0,0.25,0], [0,0.27,0], 0.07, 'mat2', **A("style=='bust'")),
      ell('b_head', [0,0.33,0], [0.04,0.05,0.04], 'mat', **A("style=='bust'")),
      ell('b_shoulder', [0,0.28,0], [0.07,0.025,0.04], 'mat', **A("style=='bust'")),
      cyl('c_col', [0,0.0,0], [0,'0.32+0.1*0',0], 0.065, 'mat', **A("style=='column'")),
      cyl('c_base', [0,0,0], [0,0.04,0], 0.09, 'mat2', **A("style=='column'")),
      ell('c_broken', [0.0,0.33,0], [0.06,0.03,0.06], 'mat', **A("style=='column'")),
      ell('c_rubble', [0.1,0.02,0.07], [0.035,0.025,0.03], 'mat', **A("style=='column'")),
      cyl('c_drum', [0.12,0.03,-0.02], [0.2,0.03,0.0], 0.04, 'mat', **A("style=='column'")),
      fru('o_obe', [0,0.04,0], [0,0.5,0], 0.07, 0.03, 'mat', **A("style=='obelisk'")), cone('o_tip', [0,0.5,0], [0,0.58,0], 0.03, 'mat2', **A("style=='obelisk'")),
      box('o_base', [0,0.02,0], [0.1,0.02,0.1], 'mat2', **A("style=='obelisk'")),
      cyl('h_legs', [0,'py',0], [0,'py+0.1',0], 0.04, 'mat', **A("style=='hero'")),
      cyl('h_body', [0,'py+0.1',0], [0,'py+0.2',0], 0.05, 'mat', **A("style=='hero'")),
      ell('h_head', [0,'py+0.24',0], [0.033,0.038,0.033], 'mat', **A("style=='hero'")),
      cap('h_arm', [0.05,'py+0.19',0], [0.08,'py+0.28',0.0], 0.016, 'mat', **A("style=='hero'")),
      cap('h_sword', [0.08,'py+0.28',0], [0.08,'py+0.42',0.0], 0.008, 'mat2', **A("style=='hero'")),
      cap('h_cape', [0,'py+0.2',-0.05], [0.0,'py+0.04',-0.08], 0.03, 'cape', **A("style=='hero'")),
      cap('h_arm2', [-0.05,'py+0.19',0], [-0.06,'py+0.1',0.0], 0.016, 'mat', **A("style=='hero'"))]
    return recipe('deco.statue', 'Estatua', p, {'root': {}}, parts, M(mat='$mat', mat2='$mat', gold='gold', cape='cloth_red'), vars={'py': "pedestal ? 0.11 : 0.0"}, tags=['estatua', 'monumento', 'decoración'])

def fountain():
    p = [E('style', 'Estilo', [('tiered', 'De tres pilas'), ('basin', 'Pila baja con surtidor'), ('birdbath', 'Bebedero de aves')], 'tiered'), E('mat', 'Piedra', [('stone', 'Piedra'), ('cloth_linen', 'Mármol'), ('bronze', 'Bronce')], 'stone', 'material'), I('tiers', 'Pilas', 3, 1, 3), B('water', 'Con agua', True)]
    parts = [cyl('t_base', [0,0,0], [0,0.05,0], 0.22, 'mat', **A("style=='tiered'")), cyl('t_wat', [0,0.045,0], [0,0.056,0], 0.2, 'water', bone='water', **A("style=='tiered' && water")),
      cyl('t_col1', [0,0.05,0], [0,0.16,0], 0.04, 'mat', **A("style=='tiered'")),
      fru('t_bowl2', [0,0.14,0], [0,0.19,0], 0.05, 0.13, 'mat', **A("style=='tiered' && tiers>=2")), cyl('t_wat2', [0,0.185,0], [0,0.195,0], 0.115, 'water', bone='water', **A("style=='tiered' && tiers>=2 && water")),
      cyl('t_col2', [0,0.19,0], [0,0.28,0], 0.03, 'mat', **A("style=='tiered' && tiers>=2")),
      fru('t_bowl3', [0,0.26,0], [0,0.3,0], 0.04, 0.08, 'mat', **A("style=='tiered' && tiers>=3")), cyl('t_wat3', [0,0.295,0], [0,0.304,0], 0.07, 'water', bone='water', **A("style=='tiered' && tiers>=3 && water")),
      ell('t_top', [0,'0.2+0.1*(tiers-1)+0.04',0], [0.025,0.05,0.025], 'water', bone='water', **A("style=='tiered' && water")),
      cyl('b_rim', [0,0,0], [0,0.1,0], 0.25, 'mat', **A("style=='basin'")), cyl('b_in', [0,0.09,0], [0,0.1,0], 0.22, 'water', bone='water', **A("style=='basin' && water")),
      cyl('b_in2', [0,0.09,0], [0,0.105,0], 0.22, 'dark', **A("style=='basin' && !water")),
      cyl('b_col', [0,0.1,0], [0,0.2,0], 0.03, 'mat', **A("style=='basin'")), ell('b_ball', [0,0.22,0], [0.04,0.04,0.04], 'mat', **A("style=='basin'")),
      ell('b_jet', [0,0.3,0], [0.02,0.07,0.02], 'water', bone='water', **A("style=='basin' && water")),
      fru('r_bath', [0,0.2,0], [0,0.26,0], 0.04, 0.1, 'mat', **A("style=='birdbath'")), cyl('r_col', [0,0.04,0], [0,0.2,0], 0.03, 'mat', **A("style=='birdbath'")),
      cyl('r_base', [0,0,0], [0,0.04,0], 0.06, 'mat', **A("style=='birdbath'")), cyl('r_wat', [0,0.255,0], [0,0.265,0], 0.085, 'water', bone='water', **A("style=='birdbath' && water")),
      ell('r_bird', [0.04,0.285,0.0], [0.02,0.02,0.03], 'bird', **A("style=='birdbath'"))]
    return recipe('deco.fountain', 'Fuente', p, {'root': {}, 'water': {'parent': 'root', 'pos': [0, 0, 0]}}, parts, M(mat='$mat', water='water', dark='ink', bird='cloth_blue'),
      [anim('idle', 'pulse', 8, 6, bones=['water'], amp=0.04, freq=2, shift=['water'], shift_thr=0.5)], tags=['fuente', 'agua', 'decoración'])

def well():
    p = [E('style', 'Estilo', [('roofed', 'Con tejadillo'), ('simple', 'Brocal con cubo'), ('wishing', 'Pozo de los deseos')], 'roofed'), E('stone', 'Piedra', [('stone', 'Piedra'), ('bark', 'Troncos')], 'stone', 'material'), WOOD(), B('moss_on', 'Musgoso', False)]
    parts = [cyl('ring', [0,0,0], [0,0.17,0], 0.13, 'stone'), cyl('ring_in', [0,0.16,0], [0,0.175,0], 0.1, 'ink'), cyl('ring_cap', [0,0.17,0], [0,0.19,0], 0.14, 'stone2'),
      box('post', [0.12,0.28,0], [0.014,0.12,0.014], 'wood', mirror='x', **A("style=='roofed'")),
      box('beam', [0,0.4,0], [0.14,0.014,0.014], 'wood', **A("style=='roofed'")),
      box('roof', [0.0,0.44,'0.05*0'], [0.16,0.012,0.12], 'roofc', rot=[0,0,0], **A("style=='roofed'")),
      box('roof_a', [0,0.47,-0.07], [0.16,0.012,0.09], 'roofc', rot=[-30,0,0], **A("style=='roofed'")),
      box('roof_b', [0,0.47,0.07], [0.16,0.012,0.09], 'roofc', rot=[30,0,0], **A("style=='roofed'")),
      cyl('crank', [-0.14,0.38,0.0], [0.14,0.38,0.0], 0.008, 'wood', **A("style=='roofed'")),
      cap('rope', [0,0,0], [0,-0.14,0], 0.004, 'rope', bone='bucket', **A("style=='roofed' || style=='simple'")),
      fru('bucket', [0,-0.21,0], [0,-0.14,0], 0.026, 0.034, 'wood', bone='bucket', **A("style=='roofed' || style=='simple'")),
      cap('s_post', [0.12,0.19,0], [0.12,0.35,0.0], 0.012, 'wood', mirror='x', **A("style=='simple'")),
      cap('s_bar', [-0.12,0.35,0], [0.12,0.35,0], 0.01, 'wood', **A("style=='simple'")),
      ell('w_coin', ['0.05*cos(k*120)',0.168,'0.05*sin(k*120)'], [0.012,0.004,0.012], 'gold', repeat=3, **{'as': 'k', 'if': "style=='wishing'"}),
      cone('w_roof', [0,0.35,0], [0,0.5,0], 0.18, 'roofc', **A("style=='wishing' && false")),
      cap('w_arch', [0.12,0.19,0], [0.0,0.4,0.0], 0.012, 'wood', mirror='x', **A("style=='wishing'")),
      cap('w_arch2', [0.0,0.19,0.12], [0.0,0.4,0.0], 0.012, 'wood', mirror='z', **A("style=='wishing'")),
      ell('w_top', [0,0.42,0], [0.03,0.03,0.03], 'gold', **A("style=='wishing'"))]
    parts = [q for q in parts if q['id'] != 'w_roof']
    return recipe('deco.well', 'Pozo', p, {'root': {}, 'bucket': {'parent': 'root', 'pos': [0, 0.38, 0]}}, parts, M(stone='$stone', stone2='stone', ink='ink', wood='$wood', roofc='terracotta', rope='rope', gold='gold'),
      [IDLE, anim('swing', 'bob', 8, 6, bones=['bucket'], amp=0.0, roll=4, freq=1)], tags=['pozo', 'agua', 'decoración'])

def sign():
    p = [E('style', 'Estilo', [('post', 'Poste con flechas'), ('hanging', 'Cartel colgante de tienda'), ('board', 'Tablón de anuncios'), ('tavern', 'Cartel de taberna')], 'post'), WOOD(), I('arrows', 'Flechas', 2, 1, 3),
         CLOTH('cloth_red', 'paper', 'Colorido'), METAL('iron')]
    parts = [cyl('p_post', [0,0,0], [0,0.4,0], 0.018, 'wood', **A("style=='post'")),
      box('p_board', ['0.06*(k%2*2-1)*0+0.02*(k%2*2-1)','0.38-0.075*k',0], [0.09,0.025,0.008], 'wood2', rot=[0,'-8*(k%2*2-1)',0], repeat='arrows', **{'as': 'k', 'if': "style=='post'"}),
      cone('p_tip', ['0.11*(k%2*2-1)+0.02*(k%2*2-1)','0.38-0.075*k',0], ['0.15*(k%2*2-1)+0.02*(k%2*2-1)','0.38-0.075*k',0], 0.025, 'wood2', repeat='arrows', **{'as': 'k', 'if': "style=='post' && false"}),
      cyl('h_post', [-0.12,0,0], [-0.12,0.45,0], 0.02, 'wood', **A("style=='hanging' || style=='tavern'")),
      cap('h_arm', [-0.12,0.42,0], [0.16,0.42,0], 0.012, 'wood', **A("style=='hanging' || style=='tavern'")),
      cap('h_brace', [-0.12,0.3,0], [-0.02,0.42,0], 0.01, 'wood', **A("style=='hanging' || style=='tavern'")),
      box('h_board', [0,-0.1,0], [0.07,0.07,0.01], 'wood2', bone='board', **A("style=='hanging'")),
      box('h_symbol', [0,-0.1,0.011], [0.04,0.04,0.003], 'paper', bone='board', **A("style=='hanging'")),
      cap('h_chain', [-0.04,0,0], [-0.04,-0.03,0], 0.004, 'iron', bone='board', **A("style=='hanging' || style=='tavern'")),
      cap('h_chain2', [0.04,0,0], [0.04,-0.03,0], 0.004, 'iron', bone='board', **A("style=='hanging' || style=='tavern'")),
      ell('t_board', [0,-0.12,0], [0.08,0.075,0.012], 'wood2', bone='board', **A("style=='tavern'")),
      ell('t_symbol', [0,-0.12,0.013], [0.04,0.04,0.003], 'paper', bone='board', **A("style=='tavern'")),
      ell('t_mug', [0,-0.12,0.016], [0.02,0.02,0.003], 'white', bone='board', **A("style=='tavern'")),
      box('n_post', [0.14,0.2,0], [0.014,0.2,0.014], 'wood', mirror='x', **A("style=='board'")),
      box('n_board', [0,0.27,0], [0.16,0.12,0.012], 'wood2', **A("style=='board'")),
      box('n_cork', [0,0.27,0.013], [0.14,0.1,0.003], 'cork', **A("style=='board'")),
      box('n_note', ['0.05*(k-1)*2','0.27+0.03*(k%2)',0.016], [0.025,0.03,0.002], 'note', repeat=3, **{'as': 'k', 'if': "style=='board'"}),
      box('n_roof', [0,0.41,0.0], [0.17,0.01,0.04], 'wood', **A("style=='board'"))]
    return recipe('deco.sign', 'Letrero', p, {'root': {}, 'board': {'parent': 'root', 'pos': [0.08, 0.42, 0]}}, parts, M(wood='$wood', wood2='wood_light', paper='$paper', iron='$metal', cork='leather', note='paper' if False else 'cloth_linen', white='white'),
      [anim('idle', 'sway', 8, 6, bones=['board'], amp=4, preset='gentle')], tags=['letrero', 'cartel', 'señal'])

def mailbox():
    p = [E('style', 'Estilo', [('rural', 'Buzón rural'), ('pillar', 'Buzón de columna'), ('wall', 'Buzón de pared con poste')], 'rural'), CLOTH('cloth_blue', 'paint', 'Color'), B('flag_up', 'Bandera levantada', False), WOOD()]
    parts = [box('r_post', [0,0.16,0], [0.014,0.16,0.014], 'wood', **A("style=='rural'")),
      box('r_arm', [0,0.3,0.05], [0.012,0.012,0.05], 'wood', **A("style=='rural'")),
      box('r_box', [0,0.37,0.08], [0.06,0.04,0.12], 'paint', **A("style=='rural'")),
      ell('r_top', [0,0.4,0.08], [0.06,0.03,0.12], 'paint', **A("style=='rural'")),
      box('r_door', [0,0.37,0.205], [0.052,0.034,0.004], 'ink', **A("style=='rural'")),
      box('r_flag_p', [0.065,'fh',0.04], [0.006,0.05,0.006], 'redf', bone='flag', **A("style=='rural'")),
      box('r_flag', [0.065,'fh+0.04',0.06], [0.006,0.016,0.024], 'redf', bone='flag', **A("style=='rural'")),
      fru('p_col', [0,0,0], [0,0.4,0], 0.065, 0.055, 'paint', **A("style=='pillar'")),
      ell('p_dome', [0,0.4,0], [0.055,0.04,0.055], 'paint', **A("style=='pillar'")),
      box('p_slot', [0,0.32,0.058], [0.035,0.008,0.004], 'ink', **A("style=='pillar'")),
      box('p_door', [0,0.14,0.062], [0.03,0.04,0.004], 'gold', **A("style=='pillar'")),
      cyl('p_base', [0,0,0], [0,0.03,0], 0.075, 'paint2', **A("style=='pillar'")),
      box('w_post', [0,0.18,0], [0.014,0.18,0.014], 'wood', **A("style=='wall'")),
      box('w_box', [0,0.37,0.02], [0.07,0.045,0.03], 'paint', **A("style=='wall'")),
      box('w_lid', [0,0.42,0.025], [0.075,0.012,0.04], 'paint2', rot=[-20,0,0], **A("style=='wall'")),
      box('w_slot', [0,0.37,0.052], [0.05,0.008,0.003], 'ink', **A("style=='wall'")),
      box('w_roof', [0,0.46,0.0], [0.08,0.008,0.05], 'wood', **A("style=='wall'"))]
    return recipe('deco.mailbox', 'Buzón', p, {'root': {}, 'flag': {'parent': 'root', 'pos': [0, 0, 0]}}, parts, M(paint='$paint', paint2='metal', wood='$wood', ink='ink', redf='cloth_red', gold='gold'),
      [anim('idle', 'sway', 8, 6, bones=['flag'], amp=0.3, preset='gentle')], vars={'fh': "flag_up ? 0.42 : 0.37"}, tags=['buzón', 'correo'])

def scarecrow():
    p = [E('style', 'Estilo', [('classic', 'Clásico con sombrero'), ('pumpkin', 'Cabeza de calabaza'), ('ragged', 'Andrajoso')], 'classic'), CLOTH('cloth_blue', 'shirt', 'Camisa'), CLOTH('cloth_red', 'patch', 'Parche'), B('crow', 'Con cuervo', False)]
    parts = [cyl('pole', [0,0,0], [0,0.5,0], 0.018, 'wood'), cap('arms', [-0.2,0.38,0], [0.2,0.38,0], 0.016, 'wood'),
      ell('body', [0,0.32,0], [0.075,0.12,0.055], 'shirtm'), ell('belly', [0,0.22,0.0], [0.065,0.06,0.05], 'straw'),
      cap('sleeve', [0.07,0,0], [0.2,-0.01,0], 0.03, 'shirtm', bone='arms', mirror='x'),
      ell('hand', [0.215,-0.01,0], [0.03,0.025,0.025], 'straw', bone='arms', mirror='x'),
      box('patch_r', [0.03,0.33,0.054], [0.02,0.025,0.004], 'patchm', **A("style!='pumpkin'")),
      ell('head', [0,0.47,0], [0.055,0.055,0.055], 'sack', **A("style!='pumpkin'")),
      ell('p_head', [0,0.47,0], [0.07,0.06,0.07], 'orange', **A("style=='pumpkin'")),
      ell('p_eye', [0.025,0.48,0.065], [0.012,0.012,0.006], 'ink', mirror='x', **A("style=='pumpkin'")),
      ell('p_mouth', [0,0.45,0.068], [0.03,0.008,0.006], 'ink', **A("style=='pumpkin'")),
      ell('eye', [0.02,0.48,0.052], [0.008,0.008,0.006], 'ink', mirror='x', **A("style!='pumpkin'")),
      cyl('hat', [0,0.505,0], [0,0.54,0], 0.05, 'hatc', **A("style=='classic'")), cyl('hat_brim', [0,0.5,0], [0,0.51,0], 0.1, 'hatc', **A("style=='classic'")),
      cone('hat_r', [0,0.51,0], [0,0.6,-0.02], 0.05, 'hatc', **A("style=='ragged'")),
      cap('straw_a', [0.04,0.2,0.0], [0.09,0.14,0.02], 0.01, 'straw', mirror='x'),
      ell('crow_b', [0.2,0.43,0], [0.03,0.03,0.04], 'ink', **A('crow')), ell('crow_h', [0.2,0.46,0.04], [0.018,0.018,0.018], 'ink', **A('crow')), cone('crow_beak', [0.2,0.46,0.055], [0.2,0.455,0.085], 0.008, 'gold', **A('crow'))]
    return recipe('deco.scarecrow', 'Espantapájaros', p, {'root': {}, 'arms': {'parent': 'root', 'pos': [0, 0.38, 0]}}, parts, M(wood='wood', shirtm='$shirt', patchm='$patch', straw='straw', sack='canvas' if False else 'cloth_linen', orange='paint_orange' if False else 'cloth_ochre', ink='ink', hatc='leather', gold='gold'),
      [anim('idle', 'sway', 8, 6, bones=['arms'], amp=5, preset='gusty')], tags=['espantapájaros', 'granja', 'decoración'])

def swing():
    p = [E('style', 'Estilo', [('plank', 'De tabla'), ('tire', 'De neumático'), ('bench', 'De banco doble')], 'plank'), WOOD(), F('amp', 'Balanceo', 1.0, 0.3, 2.0, 'animación')]
    parts = [cap('leg', [0.2,0.0,0.1], [0.0,0.5,0.0], 0.018, 'wood', mirror='xz'),
      cyl('beam', [-0.22,0.5,0], [0.22,0.5,0], 0.02, 'wood'),
      cap('rope', ['0.08*(2*k-1)','0.0','0'], ['0.08*(2*k-1)','-0.3','0'], 0.006, 'rope', bone='seat', repeat=2, **{'as': 'k'}),
      box('plank', [0,-0.31,0], [0.1,0.01,0.04], 'wood2', bone='seat', **A("style=='plank'")),
      cyl('tire', [0,-0.31,-0.03], [0,-0.31,0.03], 0.075, 'rubber', bone='seat', rot=[90,0,0], **A("style=='tire'")),
      box('b_seat', [0,-0.31,0], [0.16,0.01,0.05], 'wood2', bone='seat', **A("style=='bench'")),
      box('b_back', [0,-0.24,-0.05], [0.16,0.04,0.008], 'wood2', bone='seat', **A("style=='bench'"))]
    parts = [q for q in parts if q['id'] != 'rope']
    parts += [cap('rope_a', [0.08,0,0], [0.08,-0.3,0], 0.006, 'rope', bone='seat'), cap('rope_b', [-0.08,0,0], [-0.08,-0.3,0], 0.006, 'rope', bone='seat')]
    parts += [box('b_back2', [0,0,0.0], [0.001,0.001,0.001], 'wood', bone='seat', **A('false'))]
    parts = [q for q in parts if q['id'] != 'b_back2']
    return recipe('deco.swing', 'Columpio', p, {'root': {}, 'seat': {'parent': 'root', 'pos': [0, 0.5, 0]}}, parts, M(wood='$wood', wood2='wood_light', rope='rope', rubber='rubber'),
      [IDLE, anim('swing', 'bob', 12, 8, bones=['seat'], amp=0.0, roll='14*amp', pitch=0, freq=1)], tags=['columpio', 'parque', 'jardín'])

def flag():
    p = [E('style', 'Estilo', [('flag', 'Bandera rectangular'), ('pennant', 'Banderín triangular'), ('swallow', 'Bandera de cola de golondrina')], 'flag'), CLOTH('cloth_red', 'cloth', 'Color'), CLOTH('cloth_linen', 'accent', 'Dibujo'),
         E('pattern', 'Dibujo', [('plain', 'Lisa'), ('stripe', 'Franja'), ('cross', 'Cruz'), ('emblem', 'Emblema')], 'plain'), F('height', 'Altura del mástil', 1.0, 0.6, 1.6), METAL('iron'), F('wind', 'Viento', 1.0, 0.3, 2.0, 'animación')]
    parts = [cyl('pole', [0,0,0], [0,'pt',0], 0.012, 'metal'), ell('knob', [0,'pt+0.012',0], [0.018,0.018,0.018], 'gold'), cyl('base', [0,0,0], [0,0.02,0], 0.05, 'stone'),
      box('f0', ['fl/2+0.012','0',0], ['fl/2', 'fh0', 0.004], 'cloth', bone='f0'),
      box('f1', ['fl/2','0',0], ['fl/2', 'fh1', 0.004], 'cloth', bone='f1'),
      box('f2', ['fl/2','0',0], ['fl/2', 'fh2', 0.004], 'cloth', bone='f2'),
      box('f0_s', ['fl/2+0.012','0',0.003], ['fl/2','fh0*0.3',0.002], 'accent', bone='f0', **A("pattern=='stripe'")),
      box('f1_s', ['fl/2','0',0.003], ['fl/2','fh1*0.3',0.002], 'accent', bone='f1', **A("pattern=='stripe'")),
      box('f2_s', ['fl/2','0',0.003], ['fl/2','fh2*0.3',0.002], 'accent', bone='f2', **A("pattern=='stripe'")),
      box('f0_c', ['fl/2+0.012','0',0.003], [0.012,'fh0*0.9',0.002], 'accent', bone='f0', **A("pattern=='cross'")),
      box('f1_c', ['fl/2','0',0.003], ['fl/2','fh1*0.22',0.002], 'accent', bone='f1', **A("pattern=='cross'")),
      ell('f1_e', ['fl/2','0',0.003], ['fl*0.28','fh1*0.55',0.002], 'accent', bone='f1', **A("pattern=='emblem'")),
      ell('f1_e2', ['fl/2','0',0.005], ['fl*0.14','fh1*0.28',0.002], 'cloth', bone='f1', **A("pattern=='emblem'"))]
    bones = {'root': {}, 'f0': {'parent': 'root', 'pos': [0.0, 'pt-fh0-0.02', 0]}, 'f1': {'parent': 'f0', 'pos': ['fl+0.012', 0, 0]}, 'f2': {'parent': 'f1', 'pos': ['fl', 0, 0]}}
    return recipe('deco.flag', 'Bandera', p, bones, parts, M(metal='$metal', gold='gold', stone='stone', cloth='$cloth', accent='$accent'),
      [anim('idle', 'sway', 8, 8, bones=['f0', 'f1', 'f2'], amp='6*wind', preset='gusty', lag=0.15)],
      vars={'pt': '0.55*height', 'fl': "style=='pennant' ? 0.1 : 0.1", 'fh0': "style=='pennant' ? 0.09 : 0.13", 'fh1': "style=='pennant' ? 0.06 : 0.13", 'fh2': "style=='pennant' ? 0.025 : (style=='swallow' ? 0.07 : 0.13)"}, tags=['bandera', 'estandarte', 'viento'])

def banner():
    p = [E('style', 'Estilo', [('banner', 'Estandarte vertical'), ('standard', 'Estandarte de guerra'), ('tapestry', 'Tapiz en bastidor')], 'banner'), CLOTH('cloth_blue', 'cloth', 'Color'), CLOTH('cloth_ochre', 'accent', 'Dibujo'),
         E('pattern', 'Dibujo', [('plain', 'Liso'), ('stripe', 'Franjas'), ('emblem', 'Emblema'), ('diamond', 'Rombos')], 'emblem'), WOOD('wood'), B('tails', 'Colas', True), F('wind', 'Viento', 1.0, 0.3, 2.0, 'animación')]
    parts = [cyl('pole_l', [-0.1,0,0], [-0.1,'pt',0], 0.012, 'wood', **A("style!='standard'")), cyl('pole_r', [0.1,0,0], [0.1,'pt',0], 0.012, 'wood', **A("style=='tapestry'")),
      cyl('bar', [-0.13,'pt-0.01',0], [0.13,'pt-0.01',0], 0.01, 'wood', **A("style!='standard'")),
      ell('finial', [-0.1,'pt+0.01',0], [0.018,0.018,0.018], 'gold', **A("style=='banner'")), ell('finial_r', [0.1,'pt+0.01',0], [0.018,0.018,0.018], 'gold', **A("style=='tapestry'")),
      cyl('s_pole', [0,0,0], [0,0.6,0], 0.014, 'wood', **A("style=='standard'")), cone('s_tip', [0,0.6,0], [0,0.68,0], 0.02, 'iron', **A("style=='standard'")),
      cyl('s_bar', [-0.1,0.5,0], [0.1,0.5,0], 0.009, 'wood', **A("style=='standard'")),
      box('base', [0,0.015,0], [0.12,0.015,0.05], 'wood', **A("style!='standard'")), cyl('s_base', [0,0,0], [0,0.03,0], 0.05, 'stone', **A("style=='standard'")),
      box('c0', [0,'-bh0',0], ['cw','bh0',0.004], 'cloth', bone='c0'), box('c1', [0,'-bh1',0], ['cw','bh1',0.004], 'cloth', bone='c1'), box('c2', [0,'-bh2',0], ['cw*tw','bh2',0.004], 'cloth', bone='c2'),
      cone('tail', [0,'-bh2*2',0], [0,'-bh2*2-0.05',0], 'cw*0.8', 'cloth', bone='c2', **A("tails && style!='tapestry'")),
      box('c0_s', [0,'-bh0',0.003], ['cw','bh0*0.28',0.002], 'accent', bone='c0', **A("pattern=='stripe'")), box('c1_s', [0,'-bh1',0.003], ['cw','bh1*0.28',0.002], 'accent', bone='c1', **A("pattern=='stripe'")),
      box('c2_s', [0,'-bh2',0.003], ['cw*tw','bh2*0.28',0.002], 'accent', bone='c2', **A("pattern=='stripe'")),
      ell('c1_e', [0,'-bh1',0.003], ['cw*0.6','bh1*0.75',0.002], 'accent', bone='c1', **A("pattern=='emblem'")), ell('c1_e2', [0,'-bh1',0.005], ['cw*0.3','bh1*0.4',0.002], 'cloth', bone='c1', **A("pattern=='emblem'")),
      box('c1_d', [0,'-bh1',0.003], ['cw*0.7','bh1*0.7',0.002], 'accent', bone='c1', rot=[0,0,45], **A("pattern=='diamond'")),
      cap('fringe', ['cw*(k-2.5)*0.4','-bh2*2-0.0','0'], ['cw*(k-2.5)*0.4','-bh2*2-0.03','0'], 0.005, 'gold', bone='c2', repeat=6, **{'as': 'k', 'if': "style=='tapestry'"})]
    bones = {'root': {}, 'c0': {'parent': 'root', 'pos': [0, 'pt-0.02', 0]}, 'c1': {'parent': 'c0', 'pos': [0, '-bh0*2', 0]}, 'c2': {'parent': 'c1', 'pos': [0, '-bh1*2', 0]}}
    return recipe('deco.banner', 'Estandarte y tapiz', p, bones, parts, M(wood='$wood', gold='gold', iron='iron', stone='stone', cloth='$cloth', accent='$accent'),
      [anim('idle', 'sway', 8, 6, bones=['c0', 'c1', 'c2'], amp='4*wind', preset='gentle', lag=0.2)],
      vars={'pt': "style=='tapestry' ? 0.5 : (style=='standard' ? 0.5 : 0.55)", 'cw': "style=='tapestry' ? 0.1 : (style=='standard' ? 0.1 : 0.07)", 'bh0': 0.06, 'bh1': 0.06, 'bh2': 0.05, 'tw': "tails && style!='tapestry' ? 0.6 : 1.0"}, tags=['estandarte', 'tapiz', 'pendón'])

def gravestone():
    p = [E('style', 'Lápida', [('slab', 'Losa redondeada'), ('cross', 'Cruz de piedra'), ('celtic', 'Cruz celta'), ('wood', 'Cruz de madera'), ('obelisk', 'Obelisco pequeño'), ('angel', 'Ángel doliente')], 'slab'),
         E('mat', 'Piedra', [('stone', 'Piedra'), ('cloth_linen', 'Mármol'), ('slate', 'Pizarra' if False else 'iron')], 'stone', 'material'), B('mound', 'Con túmulo', True), B('flowers', 'Con flores', False)]
    parts = [ell('mound', [0,0.012,-0.12], [0.07,0.03,0.14], 'dirt', **A('mound')),
      box('s_slab', [0,0.12,0], [0.08,0.12,0.02], 'mat', **A("style=='slab'")), ell('s_top', [0,0.24,0], [0.08,0.045,0.02], 'mat', **A("style=='slab'")),
      box('s_text', [0,0.15,0.021], [0.04,0.004,0.002], 'mat2', **A("style=='slab'")), box('s_text2', [0,0.12,0.021], [0.03,0.004,0.002], 'mat2', **A("style=='slab'")),
      box('s_base', [0,0.02,0], [0.095,0.02,0.04], 'mat', **A("style=='slab'")),
      box('c_v', [0,0.16,0], [0.03,0.16,0.02], 'mat', **A("style=='cross'")), box('c_h', [0,0.24,0], [0.08,0.03,0.02], 'mat', **A("style=='cross'")), box('c_b', [0,0.03,0], [0.07,0.03,0.04], 'mat', **A("style=='cross'")),
      box('t_v', [0,0.17,0], [0.026,0.17,0.018], 'mat', **A("style=='celtic'")), box('t_h', [0,0.24,0], [0.08,0.026,0.018], 'mat', **A("style=='celtic'")),
      cyl('t_ring', [0,0.24,-0.0], [0,0.24,0.0], 0.001, 'mat', **A('false')),
      cyl('t_ring2', [0,0.24,-0.012], [0,0.24,0.012], 0.065, 'mat', rot=[90,0,0], **A("style=='celtic'")), cyl('t_hole', [0,0.24,-0.014], [0,0.24,0.014], 0.04, 'ink', rot=[90,0,0], **A("style=='celtic' && false")),
      box('t_b', [0,0.03,0], [0.07,0.03,0.04], 'mat', **A("style=='celtic'")),
      box('w_v', [0,0.14,0], [0.012,0.14,0.012], 'wood', **A("style=='wood'")), box('w_h', [0,0.2,0], [0.05,0.012,0.012], 'wood', rot=[0,0,0], **A("style=='wood'")),
      fru('o_o', [0,0.04,0], [0,0.26,0], 0.05, 0.02, 'mat', **A("style=='obelisk'")), cone('o_t', [0,0.26,0], [0,0.32,0], 0.02, 'mat', **A("style=='obelisk'")), box('o_b', [0,0.02,0], [0.07,0.02,0.07], 'mat', **A("style=='obelisk'")),
      cyl('a_b', [0,0.04,0], [0,0.2,0], 0.04, 'mat', **A("style=='angel'")), ell('a_h', [0,0.235,0.01], [0.03,0.035,0.03], 'mat', rot=[20,0,0], **A("style=='angel'")),
      ell('a_w', [0.05,0.2,-0.03], [0.012,0.09,0.05], 'mat', mirror='x', rot=[0,0,-12], **A("style=='angel'")), box('a_base', [0,0.02,0], [0.07,0.02,0.07], 'mat', **A("style=='angel'")),
      ell('flower', ['0.03*(k-1)*2',0.03,'-0.04-0.07*k'], [0.015,0.015,0.015], 'fl', repeat=3, **{'as': 'k', 'if': 'flowers'}), ell('flower2', ['0.04*(1-k)',0.04,'-0.1-0.05*k'], [0.013,0.013,0.013], 'fl2', repeat=2, **{'as': 'k', 'if': 'flowers'})]
    parts = [q for q in parts if q['id'] != 't_ring']
    return recipe('deco.gravestone', 'Lápida', p, {'root': {}}, parts, M(mat='$mat', mat2='iron', dirt='dirt_rich', wood='wood', ink='ink', fl='cloth_red', fl2='cloth_ochre'), tags=['lápida', 'tumba', 'cementerio'])

def coffin():
    p = [E('style', 'Estilo', [('coffin', 'Ataúd de madera'), ('sarcophagus', 'Sarcófago de piedra'), ('crypt', 'Tumba de cripta')], 'coffin'), F('ajar', 'Tapa desplazada', 0, 0, 1, 'estado'), WOOD()]
    parts = [box('c_body', [0,0.06,0], [0.08,0.06,0.2], 'wood', **A("style=='coffin'")), box('c_head', [0,0.06,-0.2], [0.11,0.06,0.0], 'wood', **A('false')),
      box('c_lid', [0,0.125,'0.2*ajar*0.8'], [0.085,0.012,0.2], 'wood2', rot=[0,'ajar*20',0], **A("style=='coffin'")), box('c_cross', [0,0.14,'0.2*ajar*0.8'], [0.012,0.003,0.1], 'gold', rot=[0,'ajar*20',0], **A("style=='coffin'")),
      box('c_cross2', [0,0.14,'0.2*ajar*0.8+0.05'], [0.04,0.003,0.012], 'gold', rot=[0,'ajar*20',0], **A("style=='coffin'")),
      box('s_body', [0,0.08,0], [0.1,0.08,0.22], 'stone', **A("style=='sarcophagus'")), box('s_lid', [0,0.17,'0.22*ajar*0.6'], [0.105,0.02,0.225], 'stone2', rot=[0,'ajar*14',0], **A("style=='sarcophagus'")),
      ell('s_figure', [0,0.2,'0.22*ajar*0.6'], [0.05,0.015,0.16], 'stone', rot=[0,'ajar*14',0], **A("style=='sarcophagus'")), ell('s_head', [0,0.21,'0.22*ajar*0.6-0.13'], [0.03,0.02,0.03], 'stone2', **A("style=='sarcophagus' && ajar<0.01")),
      box('t_slab', [0,0.04,0], [0.12,0.04,0.22], 'stone', **A("style=='crypt'")), box('t_top', [0,0.1,'0.22*ajar*0.6'], [0.1,0.02,0.2], 'stone2', rot=[0,'ajar*10',0], **A("style=='crypt'")),
      box('t_cr1', [0,0.125,0.0], [0.012,0.004,0.12], 'iron', **A("style=='crypt'")), box('t_cr2', [0,0.125,-0.06], [0.05,0.004,0.012], 'iron', **A("style=='crypt'")), cone('t_cone', [0,0.25,-0.2], [0,0.3,-0.2], 0.03, 'stone2', **A("style=='crypt' && false")),
      cyl('t_candle', [0.1,0.05,-0.18], [0.1,0.1,-0.18], 0.012, 'cloth_linen', **A("style=='crypt'"))]
    parts = [q for q in parts if q['id'] not in ('c_head', 't_cone')]
    return recipe('deco.coffin', 'Ataúd y sarcófago', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', gold='gold', stone='stone', stone2='stone', iron='iron', cloth_linen='cloth_linen'), tags=['ataúd', 'sarcófago', 'cripta'])

def fence():
    p = [E('style', 'Estilo', [('picket', 'Valla de estacas'), ('rail', 'Valla de postes y travesaños'), ('stone', 'Muro bajo de piedra'), ('iron', 'Verja de hierro'), ('wicker', 'Cercado de mimbre'), ('rope', 'Soga y postes')], 'picket'), WOOD('wood_light'), METAL('iron'), F('length', 'Largo', 1.0, 0.7, 1.5)]
    parts = [box('k_post', ['L*(k-1)',0.1,0], [0.014,0.1,0.014], 'wood', repeat=3, **{'as': 'k', 'if': "style=='picket'"}),
      box('k_rail', [0,'0.07+0.08*k',0.0], ['L+0.01',0.01,0.01], 'wood', repeat=2, **{'as': 'k', 'if': "style=='picket'"}),
      box('k_slat', ['L*(k-5)/5',0.1,0.016], [0.018,0.1,0.005], 'wood2', repeat=11, **{'as': 'k', 'if': "style=='picket'"}),
      cone('k_tip', ['L*(k-5)/5',0.2,0.016], ['L*(k-5)/5',0.225,0.016], 0.018, 'wood2', repeat=11, **{'as': 'k', 'if': "style=='picket' && px>=32"}),
      box('r_post', ['L*(k-1)',0.12,0], [0.016,0.12,0.016], 'wood', repeat=3, **{'as': 'k', 'if': "style=='rail'"}),
      cyl('r_rail', ['-L','0.1+0.09*k',0], ['L','0.11+0.09*k',0], 0.012, 'wood2', repeat=2, **{'as': 'k', 'if': "style=='rail'"}),
      box('s_wall', [0,0.07,0], ['L',0.07,0.05], 'stone', **A("style=='stone'")), ell('s_cap', ['L*(k-2)/2.5',0.15,0.0], [0.07,0.022,0.056], 'stone2', repeat=5, **{'as': 'k', 'if': "style=='stone'"}),
      box('s_line', [0,0.07,0.051], ['L-0.01',0.003,0.002], 'dark', **A("style=='stone' && px>=32")),
      box('i_post', ['L*(k-1)',0.14,0], [0.012,0.14,0.012], 'metal', repeat=3, **{'as': 'k', 'if': "style=='iron'"}), box('i_rail', [0,'0.06+0.15*k',0], ['L',0.008,0.008], 'metal', repeat=2, **{'as': 'k', 'if': "style=='iron'"}),
      box('i_bar', ['L*(k-5)/5',0.12,0], [0.006,0.12,0.006], 'metal', repeat=11, **{'as': 'k', 'if': "style=='iron'"}), cone('i_spike', ['L*(k-5)/5',0.24,0], ['L*(k-5)/5',0.28,0], 0.012, 'metal', repeat=11, **{'as': 'k', 'if': "style=='iron'"}),
      ell('i_finial', ['L*(k-1)',0.29,0], [0.02,0.02,0.02], 'gold', repeat=3, **{'as': 'k', 'if': "style=='iron'"}),
      cyl('w_stake', ['L*(k-5)/5',0,0], ['L*(k-5)/5','0.16+0.02*(k%2)',0], 0.012, 'wick', repeat=11, **{'as': 'k', 'if': "style=='wicker'"}),
      box('w_weave', [0,'0.05+0.045*k',0.0], ['L',0.012,0.016], 'wick2', repeat=3, **{'as': 'k', 'if': "style=='wicker'"}),
      box('o_post', ['L*(k-1)',0.1,0], [0.016,0.1,0.016], 'wood', repeat=3, **{'as': 'k', 'if': "style=='rope'"}), cap('o_rope', ['L*(k-1)','0.18',0.0], ['L*(k-0)','0.15',0.0], 0.006, 'rope', repeat=2, **{'as': 'k', 'if': "style=='rope' && false"}),
      cap('o_rope1', [-0.0,0.17,0], ['-L',0.14,0], 0.007, 'rope', **A("style=='rope'")), cap('o_rope2', [0.0,0.17,0], ['L',0.14,0], 0.007, 'rope', **A("style=='rope'")), cap('o_rope3', [-0.0,0.1,0], ['-L',0.08,0], 0.007, 'rope', **A("style=='rope'")), cap('o_rope4', [0.0,0.1,0], ['L',0.08,0], 0.007, 'rope', **A("style=='rope'"))]
    parts = [q for q in parts if q['id'] not in ('o_rope_{k}',)]
    return recipe('deco.fence', 'Valla y cercado', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', stone='stone', stone2='stone', dark='slate', metal='$metal', gold='gold', wick='wicker', wick2='wicker', rope='rope'), vars={'L': '0.24*length'}, tags=['valla', 'cerca', 'muro'])

def streetlamp():
    p = [E('style', 'Estilo', [('victorian', 'Farola victoriana'), ('modern', 'Farola moderna'), ('garden', 'Farol de jardín'), ('lantern_post', 'Poste con farol colgante')], 'victorian'), METAL('iron'), B('lit', 'Encendida', True), F('height', 'Altura', 1.0, 0.7, 1.4)]
    parts = [fru('v_base', [0,0,0], [0,0.1,0], 0.06, 0.03, 'metal', **A("style=='victorian'")), cyl('v_pole', [0,0.1,0], [0,'0.5*height',0], 0.018, 'metal', **A("style=='victorian'")),
      cyl('v_collar', [0,'0.5*height-0.02',0], [0,'0.5*height+0.02',0], 0.03, 'metal', **A("style=='victorian'")),
      box('v_glass', [0,'0.5*height+0.08',0], [0.05,0.06,0.05], 'warm', **A("style=='victorian' && lit")), box('v_glass2', [0,'0.5*height+0.08',0], [0.05,0.06,0.05], 'glass', **A("style=='victorian' && !lit")),
      box('v_posts', [0.052,'0.5*height+0.08',0.052], [0.006,0.06,0.006], 'metal', mirror='xz', **A("style=='victorian'")),
      cone('v_top', [0,'0.5*height+0.14',0], [0,'0.5*height+0.2',0], 0.07, 'metal', **A("style=='victorian'")), ell('v_fin', [0,'0.5*height+0.205',0], [0.012,0.012,0.012], 'metal', **A("style=='victorian'")),
      cyl('m_pole', [0,0,0], [0,'0.55*height',0], 0.014, 'metal', **A("style=='modern'")), cyl('m_base', [0,0,0], [0,0.05,0], 0.035, 'metal', **A("style=='modern'")),
      cap('m_arm', [0,'0.55*height',0], [0.1,'0.58*height',0], 0.012, 'metal', **A("style=='modern'")), box('m_head', [0.11,'0.58*height',0], [0.05,0.012,0.025], 'metal', **A("style=='modern'")),
      box('m_light', [0.11,'0.58*height-0.012',0], [0.045,0.004,0.02], 'warm', **A("style=='modern' && lit")),
      cyl('g_pole', [0,0,0], [0,0.22,0], 0.012, 'metal', **A("style=='garden'")), cyl('g_base', [0,0,0], [0,0.025,0], 0.04, 'metal', **A("style=='garden'")),
      ell('g_globe', [0,0.29,0], [0.055,0.055,0.055], 'warm', **A("style=='garden' && lit")), ell('g_globe2', [0,0.29,0], [0.055,0.055,0.055], 'glass', **A("style=='garden' && !lit")),
      cone('g_hat', [0,0.33,0], [0,0.38,0], 0.06, 'metal', **A("style=='garden'")),
      cyl('l_pole', [0,0,0], [0,'0.52*height',0], 0.016, 'metal', **A("style=='lantern_post'")), cap('l_arm', [0,'0.5*height',0], [0.1,'0.5*height',0], 0.01, 'metal', **A("style=='lantern_post'")),
      cap('l_brace', [0,'0.38*height',0], [0.08,'0.5*height',0], 0.008, 'metal', **A("style=='lantern_post'")), cap('l_chain', [0,0,0], [0,-0.04,0], 0.004, 'metal', bone='lantern', **A("style=='lantern_post'")),
      box('l_body', [0,-0.08,0], [0.03,0.04,0.03], 'warm', bone='lantern', **A("style=='lantern_post' && lit")), box('l_body2', [0,-0.08,0], [0.03,0.04,0.03], 'glass', bone='lantern', **A("style=='lantern_post' && !lit")),
      cone('l_top', [0,-0.04,0], [0,-0.01,0], 0.04, 'metal', bone='lantern', **A("style=='lantern_post'")), box('l_bot', [0,-0.125,0], [0.034,0.006,0.034], 'metal', bone='lantern', **A("style=='lantern_post'"))]
    return recipe('deco.streetlamp', 'Farola', p, {'root': {}, 'lantern': {'parent': 'root', 'pos': [0.1, '0.5*height', 0]}}, parts, M(metal='$metal', warm=R(['#b8923a', '#e8c25a', '#f6dc86', '#fff2b8']) | {'keep': True, 'outline': False}, glass='glass'),
      [anim('idle', 'flicker', 8, 6, bones=['lantern'], amp=0.0, lean=2, shift=['warm'], shift_thr=0.4)], tags=['farola', 'luz', 'calle'])

for f, c in [(planter, 'interior'), (rug, 'interior'), (painting, 'interior'), (clock, 'interior'), (statue, 'urbano'), (fountain, 'urbano'), (well, 'jardin'), (sign, 'urbano'), (mailbox, 'urbano'),
             (scarecrow, 'jardin'), (swing, 'jardin'), (flag, 'estandartes'), (banner, 'estandartes'), (gravestone, 'cementerio'), (coffin, 'cementerio'), (fence, 'jardin'), (streetlamp, 'urbano')]:
    add_recipe(f(), 'decoracion/' + c, f.__name__)
