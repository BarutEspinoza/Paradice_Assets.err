from lib import *
def A(s): return {'if': s}
IDLE = anim('idle', 'static')

def bed():
    p = [E('style', 'Estilo', [('plain', 'Sencilla'), ('poster', 'Con dosel de postes'), ('canopy', 'Con cortinas'), ('carved', 'De cabecero tallado')], 'plain'),
         F('width', 'Anchura', 1.0, 0.7, 1.7), F('length', 'Largo', 1.0, 0.8, 1.3), WOOD(), CLOTH('cloth_blue', 'blanket', 'Manta'), CLOTH('cloth_linen', 'sheet', 'Sábana'), B('made', 'Hecha', True)]
    parts = [box('frame', [0,0.06,0], ['w','0.035','L'], 'wood'),
      box('mattress', [0,0.115,0.0], ['w-0.012',0.03,'L-0.012'], 'sheet', round=0.008),
      box('blanket', [0,0.13,'L*0.22'], ['w-0.004',0.026,'L*0.68'], 'blanket', round=0.008, **A('made')),
      box('fold', [0,0.14,'-L*0.46'], ['w-0.004',0.02,0.02], 'sheet', **A('made')),
      ell('pillow', ['(2*k+1-pill)*w/pill*0.85','0.158','-L+0.07'], ['w/pill*0.8',0.022,0.05], 'sheet', repeat='pill', **{'as': 'k'}),
      box('head', [0,'0.15+hh*0.5','-L-0.012'], ['w+0.012','0.1+hh*0.5',0.014], 'wood', round=0.006),
      box('foot', [0,0.1,'L+0.012'], ['w+0.012',0.06,0.012], 'wood', **A("style!='canopy'")),
      box('leg', ['w-0.01',0.0,'L-0.01'], [0.016,0.03,0.016], 'wood', mirror='xz'),
      cyl('post', ['w+0.002',0.06,'L'], ['w+0.002',0.46,'L'], 0.016, 'wood', mirror='x', **A("style=='poster' || style=='canopy'")),
      cyl('post_h', ['w+0.002',0.06,'-L'], ['w+0.002',0.46,'-L'], 0.016, 'wood', mirror='x', **A("style=='poster' || style=='canopy'")),
      box('top_f', [0,0.46,0], ['w+0.015',0.012,0.012], 'wood', **A("style=='poster' || style=='canopy'")),
      box('top_s', ['w+0.002',0.46,0], [0.012,0.012,'L+0.015'], 'wood', mirror='x', **A("style=='poster' || style=='canopy'")),
      box('top_cloth', [0,0.47,0], ['w+0.01',0.006,'L+0.01'], 'blanket', **A("style=='canopy'")),
      box('drape', ['w+0.002',0.34,'L*0.7'], [0.008,0.12,'L*0.28'], 'blanket', mirror='x', **A("style=='canopy'")),
      ell('finial', ['w+0.002',0.49,'L'], [0.02,0.022,0.02], 'gold', mirror='x', **A("style=='carved'")),
      ell('finial_h', ['w+0.002',0.49 - 0.0 + 0.0,'-L-0.012'], [0.02,0.022,0.02], 'gold', mirror='x', **A("style=='carved'")),
      ell('crest', [0,'0.2+hh',"-L-0.012"], ['w*0.5',0.05,0.016], 'wood', **A("style=='carved'"))]
    return recipe('furniture.bed', 'Cama', p, {'root': {}}, parts, M(wood='$wood', blanket='$blanket', sheet='$sheet', gold='gold'),
      vars={'w': '0.2*width', 'L': '0.3*length', 'pill': 'width>1.3 ? 2 : 1', 'hh': "style=='plain' ? 0.04 : (style=='carved' ? 0.16 : 0.08)"}, tags=['cama', 'dormitorio'])

def bunk():
    p = [E('frame', 'Estructura', [('wood', 'Madera'), ('iron', 'Hierro')], 'wood'), CLOTH('cloth_green', 'blanket', 'Manta'), CLOTH('cloth_linen', 'sheet', 'Sábana')]
    parts = [box('post', ['w+0.01',0.24,'L'], [0.016,0.24,0.016], 'fr', mirror='x'),
      box('post_h', ['w+0.01',0.24,'-L'], [0.016,0.24,0.016], 'fr', mirror='x'),
      box('rail_low', [0,0.1,0], ['w',0.016,'L'], 'fr'), box('rail_up', [0,0.3,0], ['w',0.016,'L'], 'fr'),
      box('mat_low', [0,0.13,0], ['w-0.012',0.026,'L-0.012'], 'sheet'), box('mat_up', [0,0.33,0], ['w-0.012',0.026,'L-0.012'], 'sheet'),
      box('blanket_low', [0,0.15,'L*0.2'], ['w-0.004',0.022,'L*0.65'], 'blanket'), box('blanket_up', [0,0.35,'L*0.2'], ['w-0.004',0.022,'L*0.65'], 'blanket'),
      ell('pillow_low', [0,0.17,'-L+0.07'], ['w*0.7',0.02,0.05], 'sheet'), ell('pillow_up', [0,0.37,'-L+0.07'], ['w*0.7',0.02,0.05], 'sheet'),
      box('guard', ['w+0.002',0.38,0], [0.008,0.04,'L*0.8'], 'fr', mirror='x'),
      box('rung', ['w+0.014','0.06+0.1*k','L*0.55'], [0.008,0.012,0.04], 'fr', repeat=3, **{'as': 'k'})]
    return recipe('furniture.bunk', 'Litera', p, {'root': {}}, parts, M(fr='$frame', blanket='$blanket', sheet='$sheet'), vars={'w': '0.14', 'L': '0.28'}, tags=['litera', 'cama'])

def cot():
    p = [E('style', 'Estilo', [('canvas', 'Catre de lona'), ('hospital', 'Camilla de hierro'), ('hammock', 'Hamaca')], 'canvas'), CLOTH('cloth_linen', 'canvas_c', 'Lona'), CLOTH('cloth_blue', 'blanket', 'Manta'), WOOD()]
    parts = [box('c_top', [0,0.1,0], [0.1,0.012,0.26], 'canvas_c', **A("style=='canvas'")),
      cap('c_leg_a', [0.11,0,0.24], [-0.11,0.1,0.24], 0.012, 'wood', **A("style=='canvas'")),
      cap('c_leg_b', [-0.11,0,0.24], [0.11,0.1,0.24], 0.012, 'wood', **A("style=='canvas'")),
      cap('c_leg_c', [0.11,0,-0.24], [-0.11,0.1,-0.24], 0.012, 'wood', **A("style=='canvas'")),
      cap('c_leg_d', [-0.11,0,-0.24], [0.11,0.1,-0.24], 0.012, 'wood', **A("style=='canvas'")),
      box('c_side', [0.108,0.1,0], [0.012,0.012,0.26], 'wood', mirror='x', **A("style=='canvas'")),
      box('h_frame', [0,0.12,0], [0.1,0.014,0.26], 'metal', **A("style=='hospital'")),
      box('h_mat', [0,0.146,0.01], [0.092,0.026,0.24], 'sheet', **A("style=='hospital'")),
      box('h_blanket', [0,0.165,0.1], [0.094,0.012,0.14], 'blanket', **A("style=='hospital'")),
      box('h_leg', [0.1,0.06,0.24], [0.01,0.06,0.01], 'metal', mirror='xz', **A("style=='hospital'")),
      box('h_head', [0,0.2,-0.26], [0.1,0.07,0.01], 'metal', **A("style=='hospital'")),
      ell('h_pillow', [0,0.175,-0.2], [0.07,0.016,0.045], 'sheet', **A("style=='hospital'")),
      cyl('m_post', [0.17,0,0.0], [0.17,0.4,0.0], 0.016, 'wood', **A("style=='hammock'")),
      cyl('m_post2', [-0.17,0,0.0], [-0.17,0.4,0.0], 0.016, 'wood', **A("style=='hammock'")),
      ell('m_body', [0,0.24,0], [0.17,0.045,0.08], 'blanket', **A("style=='hammock'")),
      cap('m_rope', [0.17,0.38,0], [0.1,0.25,0], 0.006, 'rope', mirror='x', **A("style=='hammock'")),
      ell('m_pillow', [-0.1,0.28,0], [0.04,0.02,0.04], 'canvas_c', **A("style=='hammock'")),
      cyl('m_base', [0.17,0,0], [0.17,0.012,0], 0.04, 'wood', mirror='x', **A("style=='hammock'"))]
    return recipe('furniture.cot', 'Catre', p, {'root': {}}, parts, M(wood='$wood', metal='iron', canvas_c='$canvas_c', sheet='white', blanket='$blanket', rope='rope'),
      tags=['catre', 'camilla', 'hamaca'])

def crib():
    p = [E('style', 'Tipo', [('crib', 'Cuna de barrotes'), ('cradle', 'Moisés de balancín')], 'crib'), WOOD('wood_light'), CLOTH('cloth_linen', 'cloth', 'Ropa'), B('rocking', 'Balanceo', True)]
    parts = [box('c_base', [0,0.08,0], [0.1,0.01,0.17], 'wood', bone='cradle', **A("style=='crib'")),
      box('c_post', [0.1,0.14,0.17], [0.012,0.14,0.012], 'wood', bone='cradle', mirror='xz', **A("style=='crib'")),
      box('c_rail', [0.1,0.2,0.0], [0.008,0.008,0.17], 'wood', bone='cradle', mirror='x', **A("style=='crib'")),
      box('c_rail_e', [0,0.2,0.17], [0.1,0.008,0.008], 'wood', bone='cradle', mirror='z', **A("style=='crib'")),
      box('c_bar', ['-0.08+0.04*k',0.14,0.17], [0.006,0.06,0.006], 'wood2', bone='cradle', mirror='z', repeat=5, **{'as': 'k', 'if': "style=='crib'"}),
      box('c_bar_s', [0.1,0.14,'-0.14+0.07*k'], [0.006,0.06,0.006], 'wood2', bone='cradle', mirror='x', repeat=5, **{'as': 'k', 'if': "style=='crib'"}),
      box('c_mat', [0,0.1,0], [0.09,0.015,0.16], 'cloth', bone='cradle', **A("style=='crib'")),
      cap('c_leg', [0.1,0,0.17], [0.1,0.1,0.17], 0.014, 'wood', **A("style=='crib'"), mirror='xz'),
      ell('r_body', [0,0.11,0], [0.1,0.06,0.17], 'wood', bone='cradle', **A("style=='cradle'")),
      ell('r_in', [0,0.15,0.02], [0.08,0.03,0.15], 'cloth', bone='cradle', **A("style=='cradle'")),
      ell('r_hood', [0,0.18,-0.1], [0.095,0.09,0.06], 'wood2', bone='cradle', **A("style=='cradle'")),
      box('r_rock', [0.07,0.015,0], [0.012,0.015,0.2], 'wood', mirror='x', **A("style=='cradle'")),
      ell('baby', [0,0.19,0.03], [0.04,0.025,0.05], 'skin', bone='cradle', **A("style=='cradle'"))]
    return recipe('furniture.crib', 'Cuna', p, {'root': {}, 'cradle': {'parent': 'root', 'pos': [0, 0.05, 0]}}, parts, M(wood='$wood', wood2='wood_light', cloth='$cloth', skin='skin_1'),
      [IDLE, anim('rock', 'bob', 12, 6, bones=['cradle'], amp=0.0, roll=5, freq=1)], tags=['cuna', 'bebé'])

def straw_bed():
    p = [E('style', 'Tipo', [('straw', 'Jergón de paja'), ('bedroll', 'Saco de dormir'), ('pile', 'Montón de heno')], 'straw'), CLOTH('cloth_ochre', 'blanket', 'Manta'), B('blanket_on', 'Con manta', True)]
    parts = [box('s_pal', [0,0.015,0], [0.12,0.015,0.26], 'wood', **A("style=='straw'")),
      ell('s_straw', [0,0.05,0], [0.13,0.04,0.27], 'straw', **A("style=='straw'")),
      ell('s_blanket', [0,0.075,0.08], [0.11,0.022,0.16], 'blanket', **A("style=='straw' && blanket_on")),
      ell('s_pillow', [0,0.085,-0.19], [0.07,0.022,0.045], 'sheet', **A("style=='straw'")),
      cyl('b_roll', [-0.12,0.07,0], [0.12,0.07,0], 0.07, 'blanket', **A("style=='bedroll'")),
      cyl('b_inner', [0.12,0.07,0], [0.125,0.07,0], 0.05, 'sheet', **A("style=='bedroll'")),
      cyl('b_strap', [-0.05,0.07,0], [-0.035,0.07,0], 0.075, 'rope', **A("style=='bedroll'")),
      cyl('b_strap2', [0.05,0.07,0], [0.065,0.07,0], 0.075, 'rope', **A("style=='bedroll'")),
      ell('h_pile', [0,0.09,0], [0.17,0.09,0.17], 'straw', **A("style=='pile'")),
      ell('h_top', [0.03,0.17,0.02], [0.1,0.05,0.1], 'straw', **A("style=='pile'")),
      ell('h_sheet', [0,0.16,0.03], [0.09,0.03,0.12], 'blanket', rot=[0,20,0], **A("style=='pile' && blanket_on"))]
    return recipe('furniture.straw_bed', 'Jergón y petate', p, {'root': {}}, parts, M(wood='wood', straw='straw', blanket='$blanket', sheet='cloth_linen', rope='rope'), tags=['jergón', 'paja', 'cama'])

def shelf():
    p = [E('style', 'Estilo', [('bookcase', 'Librería'), ('ladder', 'Estante escalera'), ('winerack', 'Botellero'), ('display', 'Estante de objetos')], 'bookcase'),
         I('tiers', 'Baldas', 4, 2, 6), F('width', 'Anchura', 1.0, 0.6, 1.5), WOOD(), B('items', 'Con contenido', True)]
    parts = [box('side', ['w','H*0.5',0], [0.014,'H*0.5','d'], 'wood', mirror='x', **A("style!='ladder' && style!='winerack'")),
      box('back', [0,'H*0.5',"-d+0.006"], ['w',"H*0.5",0.008], 'wood2', **A("style=='bookcase' || style=='display'")),
      box('top', [0,'H+0.01',0], ['w+0.02',0.012,'d+0.01'], 'wood', **A("style=='bookcase' || style=='display'")),
      box('board', [0,'0.02+(H-0.02)*k/(tiers-1)',0], ['w','0.009','d'], 'wood', repeat='tiers', **{'as': 'k', 'if': "style=='bookcase' || style=='display'"}),
      box('book_a', ['-w+0.04+0.045*j','0.02+(H-0.02)*k/(tiers-1)+0.04',0.0], [0.016,0.034,'d*0.7'], 'b1', repeat='floor(2*w/0.045)-1', **{'as': 'j', 'let': {'k': '1'}, 'if': "style=='bookcase' && items"}),
      box('book_b', ['-w+0.06+0.045*j','0.02+(H-0.02)*k/(tiers-1)+0.04',0.0], [0.014,0.032,'d*0.7'], 'b2', repeat='floor(2*w/0.045)-2', **{'as': 'j', 'let': {'k': '2'}, 'if': "style=='bookcase' && items && tiers>=3"}),
      box('book_c', ['-w+0.05+0.045*j','0.02+(H-0.02)*k/(tiers-1)+0.04',0.0], [0.016,0.034,'d*0.7'], 'b3', repeat='floor(2*w/0.045)-2', **{'as': 'j', 'let': {'k': '3'}, 'if': "style=='bookcase' && items && tiers>=4"}),
      cyl('d_vase', ['-w*0.5',"0.02+(H-0.02)*k/(tiers-1)+0.006",0], ['-w*0.5',"0.02+(H-0.02)*k/(tiers-1)+0.07",0], 0.026, 'b1', repeat='tiers-1', **{'as': 'k', 'let': {}, 'if': "style=='display' && items"}),
      ell('d_ball', ['w*0.4',"0.02+(H-0.02)*k/(tiers-1)+0.03",0], [0.03,0.03,0.03], 'b2', repeat='tiers-1', **{'as': 'k', 'if': "style=='display' && items"}),
      box('l_post', ['w','H*0.5','-0.01+0.1*0'], [0.012,'H*0.5',0.012], 'wood', mirror='x', rot=[-10,0,0], **A("style=='ladder'")),
      box('l_post_f', ['w','H*0.45','0.1'], [0.012,'H*0.45',0.012], 'wood', mirror='x', rot=[10,0,0], **A("style=='ladder'")),
      box('l_step', [0,'0.04+(H*0.85)*k/(tiers-1)',"0.04-0.05*k/(tiers-1)"], ['w','0.008','0.1-0.04*k/(tiers-1)'], 'wood2', repeat='tiers', **{'as': 'k', 'if': "style=='ladder'"}),
      cyl('l_pot', ['-w*0.4','0.04+(H*0.85)*k/(tiers-1)+0.016',"0.04-0.05*k/(tiers-1)"], ['-w*0.4','0.04+(H*0.85)*k/(tiers-1)+0.06',"0.04-0.05*k/(tiers-1)"], 0.024, 'b1', repeat='tiers', **{'as': 'k', 'if': "style=='ladder' && items"}),
      ell('l_leaf', ['-w*0.4','0.04+(H*0.85)*k/(tiers-1)+0.075',"0.04-0.05*k/(tiers-1)"], [0.03,0.03,0.03], 'leaf', repeat='tiers', **{'as': 'k', 'if': "style=='ladder' && items"}),
      box('w_frame', ['w','H*0.5',0], [0.014,'H*0.5','d'], 'wood', mirror='x', **A("style=='winerack'")),
      box('w_bar', [0,'0.03+(H-0.04)*k/(tiers-1)',0], ['w',0.008,'d'], 'wood2', repeat='tiers', **{'as': 'k', 'if': "style=='winerack'"}),
      box('w_back', [0,'H*0.5',"-d+0.006"], ['w','H*0.5',0.006], 'wood2', **A("style=='winerack'")),
      cyl('w_bottle', ['-w+0.04+0.052*j','0.03+(H-0.04)*(k+0.5)/(tiers-1)','-d+0.02'], ['-w+0.04+0.052*j','0.03+(H-0.04)*(k+0.5)/(tiers-1)','d'], 0.02, 'b1', repeat='floor(2*w/0.052)', **{'as': 'j', 'let': {'k': '0'}, 'if': "style=='winerack' && items"}),
      cyl('w_bottle2', ['-w+0.066+0.052*j','0.03+(H-0.04)*(k+0.5)/(tiers-1)','-d+0.02'], ['-w+0.066+0.052*j','0.03+(H-0.04)*(k+0.5)/(tiers-1)','d'], 0.02, 'b2', repeat='floor(2*w/0.052)-1', **{'as': 'j', 'let': {'k': '1'}, 'if': "style=='winerack' && items && tiers>=3"}),
      cyl('w_cap', ['-w+0.04+0.052*j','0.03+(H-0.04)*(k+0.5)/(tiers-1)','d'], ['-w+0.04+0.052*j','0.03+(H-0.04)*(k+0.5)/(tiers-1)','d+0.004'], 0.015, 'cork', repeat='floor(2*w/0.052)', **{'as': 'j', 'let': {'k': '0'}, 'if': "style=='winerack' && items"})]
    return recipe('furniture.shelf', 'Estantería', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', b1='cloth_red', b2='cloth_blue', b3='cloth_green', leaf='leaf_green', cork='wood_light'),
      vars={'w': '0.2*width', 'H': '0.12+0.06*tiers', 'd': "style=='ladder' ? 0.1 : 0.08"}, tags=['estante', 'librería'])

def wardrobe():
    p = [E('style', 'Estilo', [('wardrobe', 'Armario'), ('armoire', 'Armario con espejo'), ('locker', 'Taquilla metálica')], 'wardrobe'), WOOD(), METAL('bronze'), F('height', 'Altura', 1.0, 0.7, 1.3), F('ajar', 'Apertura', 0, 0, 100, 'estado', 1)]
    parts = [box('body', [0,'H*0.5+0.03',0], ['w','H*0.5','d'], 'wood', **A("style!='locker'")),
      box('base', [0,0.015,0.0], ['w+0.012',0.015,'d+0.012'], 'wood2', **A("style!='locker'")),
      box('cornice', [0,'H+0.045',0.0], ['w+0.015',0.015,'d+0.015'], 'wood2', **A("style!='locker'")),
      ell('crown', [0,'H+0.075',0.0], ['w*0.6',0.025,'d*0.6'], 'wood2', **A("style=='wardrobe'")),
      box('door_l', ['w*0.5-0.002','H*0.5-0.0',0], ['w*0.5-0.004','H*0.45',0.008], 'wood2', bone='door_l', **A("style!='locker'")),
      box('door_r', ['-w*0.5+0.002','H*0.5-0.0',0], ['w*0.5-0.004','H*0.45',0.008], 'wood2', bone='door_r', **A("style!='locker'")),
      box('panel_l', ['w*0.5','H*0.5',0.008], ['w*0.33','H*0.33',0.004], 'wood', bone='door_l', **A("style=='wardrobe'")),
      box('panel_r', ['-w*0.5','H*0.5',0.008], ['w*0.33','H*0.33',0.004], 'wood', bone='door_r', **A("style=='wardrobe'")),
      box('mirror_l', ['w*0.5','H*0.5',0.008], ['w*0.33','H*0.36',0.004], 'glass', bone='door_l', **A("style=='armoire'")),
      box('mirror_r', ['-w*0.5','H*0.5',0.008], ['w*0.33','H*0.36',0.004], 'glass', bone='door_r', **A("style=='armoire'")),
      ell('knob_l', ['w*0.08','H*0.5',0.016], [0.012,0.012,0.008], 'metal', bone='door_l', **A("style!='locker'")),
      ell('knob_r', ['-w*0.08','H*0.5',0.016], [0.012,0.012,0.008], 'metal', bone='door_r', **A("style!='locker'")),
      box('inside', [0,'H*0.5+0.03',-0.005], ['w-0.02','H*0.45','d-0.02'], 'ink', **A("style!='locker'")),
      box('l_body', [0,'H*0.5+0.02',0], ['w*0.8','H*0.5','d'], 'steel', **A("style=='locker'")),
      box('l_door', ['w*0.4*(2*k-1)','H*0.5+0.02',0.0], ['w*0.4-0.004','H*0.47',0.008], 'steel2', bone='door_l', mirror='z', **A("false")),
      box('l_dl', ['w*0.4-0.002','H*0.5+0.02',"d"], ['w*0.4-0.004','H*0.47',0.006], 'steel2', **A("style=='locker'")),
      box('l_dr', ['-w*0.4+0.002','H*0.5+0.02',"d"], ['w*0.4-0.004','H*0.47',0.006], 'steel2', **A("style=='locker'")),
      box('l_vent', ['w*0.4*(2*k-1)','H*0.85+0.02',"d+0.007"], ['w*0.25',0.004,0.002], 'ink', repeat=2, **{'as': 'k', 'if': "style=='locker'"}),
      box('l_vent2', ['w*0.4*(2*k-1)','H*0.75+0.02',"d+0.007"], ['w*0.25',0.004,0.002], 'ink', repeat=2, **{'as': 'k', 'if': "style=='locker'"}),
      box('l_handle', ['w*0.08*(2*k-1)','H*0.5+0.02',"d+0.01"], [0.006,0.03,0.004], 'metal', repeat=2, **{'as': 'k', 'if': "style=='locker'"})]
    for x in parts:
        if x['id'] == 'l_door': parts.remove(x); break
    return recipe('furniture.wardrobe', 'Armario', p, {'root': {}, 'door_l': {'parent': 'root', 'pos': ['-w', 0.03, 'd'], 'rot': [0, 'ajar', 0]}, 'door_r': {'parent': 'root', 'pos': ['w', 0.03, 'd'], 'rot': [0, '-ajar', 0]}}, parts,
      M(wood='$wood', wood2='wood_light', metal='$metal', glass='glass', ink='ink', steel='steel_blue', steel2='iron'), 
      [IDLE, anim('open', 'hinge', 6, 10, bones=['door_l'], axis='y', angle=-95), anim('close', 'hinge', 6, 10, bones=['door_l'], axis='y', angle=-95, reverse=True)],
      vars={'w': "style=='locker' ? 0.1 : 0.14", 'd': "style=='locker' ? 0.09 : 0.1", 'H': "0.36*height"}, tags=['armario', 'ropero'])

def dresser():
    p = [E('style', 'Estilo', [('drawers', 'Cómoda de cajones'), ('sideboard', 'Aparador con puertas'), ('tallboy', 'Cajonera alta')], 'drawers'), WOOD(), METAL('bronze'), I('rows', 'Cajones', 3, 2, 5)]
    parts = [box('body', [0,'H*0.5+0.015',0], ['w','H*0.5','d'], 'wood'),
      box('top', [0,'H+0.03',0.004], ['w+0.012',0.012,'d+0.012'], 'wood2'),
      box('plinth', [0,0.015,0.004], ['w-0.008',0.015,'d'], 'wood2'),
      box('front', ['0','0.03+(H-0.01)*(2*k+1)/(2*n)',"d+0.004"], ['w-0.014','(H-0.01)/(2*n)-0.004',0.004], 'wood2', repeat='n', **{'as': 'k', 'if': "style!='sideboard'"}),
      box('gap', [0,'0.03+(H-0.01)*k/n',"d+0.0065"], ['w-0.01',0.0025,0.0025], 'ink', repeat='n+1', **{'as': 'k', 'if': "style!='sideboard'"}),
      box('gap_v', [0,'H*0.5+0.015',"d+0.0065"], [0.0025,'H*0.43',0.0025], 'ink', **A("style=='sideboard'")),
      ell('knob', ['-w*0.3','0.03+(H-0.01)*(2*k+1)/(2*n)',"d+0.012"], [0.014,0.012,0.008], 'metal', repeat='n', **{'as': 'k', 'if': "style!='sideboard'"}),
      ell('knob2', ['w*0.3','0.03+(H-0.01)*(2*k+1)/(2*n)',"d+0.012"], [0.014,0.012,0.008], 'metal', repeat='n', **{'as': 'k', 'if': "style=='drawers'"}),
      box('door', ['w*0.5*(2*k-1)','H*0.5+0.015',"d+0.004"], ['w*0.5-0.01','H*0.42',0.004], 'wood2', repeat=2, **{'as': 'k', 'if': "style=='sideboard'"}),
      ell('door_knob', ['w*0.08*(2*k-1)','H*0.5+0.015',"d+0.012"], [0.012,0.016,0.008], 'metal', repeat=2, **{'as': 'k', 'if': "style=='sideboard'"}),
      box('mirror', [0,'H+0.17',"-d+0.01"], ['w*0.7',0.12,0.006], 'glass', **A("style=='sideboard' && mirror_on")),
      box('mirror_f', [0,'H+0.17',"-d+0.004"], ['w*0.7+0.012',0.132,0.004], 'wood2', **A("style=='sideboard' && mirror_on"))]
    return recipe('furniture.dresser', 'Cómoda', p + [B('mirror_on', 'Con espejo', False)], {'root': {}}, parts, M(wood='$wood', wood2='wood_light', metal='$metal', glass='glass', ink='ink'),
      vars={'w': "style=='tallboy' ? 0.1 : (style=='sideboard' ? 0.26 : 0.17)", 'd': '0.09', 'H': "style=='tallboy' ? 0.38 : (style=='sideboard' ? 0.18 : 0.2)", 'n': "style=='tallboy' ? rows+2 : rows"}, tags=['cómoda', 'aparador'])

def vitrine():
    p = [E('style', 'Estilo', [('cabinet', 'Vitrina alta'), ('case', 'Vitrina mostrador'), ('curio', 'Vitrina de rincón con patas')], 'cabinet'), WOOD(), B('items', 'Con objetos', True), F('width', 'Anchura', 1.0, 0.7, 1.4)]
    parts = [box('post', ['w','H*0.5',"d"], [0.012,'H*0.5',0.012], 'wood', mirror='xz', **A("style!='case'")),
      box('back', [0,'H*0.5',"-d"], ['w','H*0.5',0.008], 'wood2', **A("style!='case'")),
      box('side_glass', ['w','H*0.5+0.02',0.0], [0.004,'H*0.45','d'], 'glass', mirror='x', **A("style!='case'")),
      box('base', [0,0.05,0], ['w+0.01',0.05,'d+0.01'], 'wood', **A("style!='case'")),
      box('top', [0,'H+0.01',0], ['w+0.015',0.012,'d+0.015'], 'wood', **A("style!='case'")),
      box('shelf', [0,'0.1+(H-0.1)*k/3',0], ['w',0.006,'d'], 'glass', repeat=3, **{'as': 'k', 'if': "style=='cabinet'"}),
      ell('obj', ['w*0.5*(k%2*2-1)','0.1+(H-0.1)*(floor(k/2)+1)/3+0.03',0.0], [0.03,0.032,0.03], 'o1', repeat=4, **{'as': 'k', 'if': "style!='case' && items"}),
      cyl('obj2', ['w*0.05','0.1+(H-0.1)*(k+1)/3+0.004',0], ['w*0.05','0.1+(H-0.1)*(k+1)/3+0.06',0], 0.016, 'o2', repeat=2, **{'as': 'k', 'if': "style=='cabinet' && items"}),
      box('c_body', [0,0.07,0], ['w*1.6',0.07,'d'], 'wood', **A("style=='case'")),
      box('c_glass', [0,0.16,0], ['w*1.6-0.01',0.032,'d-0.008'], 'glass', **A("style=='case'")),
      box('c_frame', [0,0.2,0], ['w*1.6+0.006',0.006,'d+0.006'], 'wood2', **A("style=='case'")),
      box('c_floor', [0,0.142,0], ['w*1.6-0.012',0.004,'d-0.01'], 'cloth', **A("style=='case'")),
      ell('c_obj', ['w*0.6*(k-1)*1.2',0.17,0.0], [0.03,0.025,0.03], 'o1', repeat=3, **{'as': 'k', 'if': "style=='case' && items"}),
      cap('c_leg', ['w*0.5','0.0',"d*0.7"], ['w*0.45','0.07',"d*0.6"], 0.014, 'wood', mirror='xz', **A("style=='curio'"))]
    return recipe('furniture.vitrine', 'Vitrina', p, {'root': {}}, parts, M(wood='$wood', wood2='wood_light', glass='glass', cloth='cloth_red', o1='gold', o2='cloth_blue'),
      vars={'w': '0.13*width', 'd': "style=='case' ? 0.09 : 0.08", 'H': "style=='curio' ? 0.3 : 0.4"}, tags=['vitrina', 'expositor'])

for f, c in [(bed, 'camas'), (bunk, 'camas'), (cot, 'camas'), (crib, 'camas'), (straw_bed, 'camas'), (shelf, 'almacenaje'), (wardrobe, 'almacenaje'), (dresser, 'almacenaje'), (vitrine, 'almacenaje')]:
    add_recipe(f(), 'mobiliario/' + c, f.__name__)
