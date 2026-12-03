from lib import *
E_ = entry
def L(sub, fname, lst): add_entries('iluminacion/' + sub, fname, lst)
L('velas', 'velas', [
 E_('lit_candle_white', 'light.candle', 'Vela blanca', {}, {'height': 0.3, 'flame_size': 0.15}),
 E_('lit_candle_red_short', 'light.candle', 'Vela roja corta sin platillo', {'wax': 'cloth_red', 'height': 0.5, 'holder': False}, {'flame_size': 0.15, 'height': 0.1}),
 E_('lit_candle_tall_melted', 'light.candle', 'Vela alta derretida', {'wax': 'cloth_ochre', 'height': 1.8, 'drips': True}, {'height': 0.2, 'flame_size': 0.1}),
 E_('lit_candle_stub', 'light.candle', 'Cabo de vela', {'height': 0.35, 'drips': True, 'flame_size': 0.8, 'age': 0.4, 'dirt': 0.3}, {'flame_size': 0.1}),
 E_('lit_candle_out', 'light.candle', 'Vela apagada', {'lit': False, 'drips': True}, {'height': 0.2}),
 E_('lit_candelabra_gold', 'light.candelabra', 'Candelabro de tres brazos', {'metal': 'gold', 'candles': 3}, {'height': 0.1}),
 E_('lit_candelabra_iron5', 'light.candelabra', 'Candelabro de hierro de cinco', {'metal': 'iron', 'candles': 5, 'height': 1.3, 'age': 0.3}, {'candles': 0.0, 'height': 0.1}),
 E_('lit_candelabra_ring', 'light.candelabra', 'Corona de velas', {'layout': 'ring', 'candles': 6, 'metal': 'metal', 'height': 0.7}, {'candles': 1.0}),
 E_('lit_candelabra_out', 'light.candelabra', 'Candelabro apagado', {'metal': 'gold', 'lit': False, 'candles': 3, 'age': 0.5, 'dirt': 0.3}, {}),
 E_('lit_bottle_green', 'light.bottle_candle', 'Vela en botella verde', {}, {'glass': 0.3, 'height': 0.2}),
 E_('lit_bottle_amber', 'light.bottle_candle', 'Vela en botella ámbar', {'glass': 'leather', 'wax': 'cloth_ochre', 'height': 0.7}, {'height': 0.2}),
 E_('lit_bottle_blue', 'light.bottle_candle', 'Vela en botella turquesa', {'glass': 'cloth_teal', 'wax': 'cloth_red', 'height': 1.4, 'drips': False}, {}),
])
L('antorchas', 'antorchas', [
 E_('lit_torch_wall', 'light.torch_wall', 'Antorcha de pared sobre piedra', {}, {'flame_size': 0.15}),
 E_('lit_sconce_iron', 'light.torch_wall', 'Aplique de hierro con vela', {'style': 'sconce', 'wallmat': 'wood_light', 'flame_size': 0.8}, {'flame_size': 0.1}),
 E_('lit_torch_ring', 'light.torch_wall', 'Aro de fuego ornamental', {'style': 'ring', 'metal': 'gold', 'wallmat': 'bark'}, {}),
 E_('lit_torch_wall_out', 'light.torch_wall', 'Antorcha de pared apagada', {'lit': False, 'age': 0.5}, {}),
 E_('lit_torch_post', 'light.torch_stand', 'Antorcha clavada en el suelo', {}, {'height': 0.15, 'flame_size': 0.15}),
 E_('lit_torch_tripod', 'light.torch_stand', 'Antorcha con trípode', {'base': 'tripod', 'height': 0.8}, {'height': 0.1}),
 E_('lit_torch_block', 'light.torch_stand', 'Antorcha sobre bloque de piedra', {'base': 'block', 'head': 'bowl', 'height': 1.3, 'metal': 'bronze'}, {'height': 0.1}),
 E_('lit_torch_stand_out', 'light.torch_stand', 'Antorcha de pie apagada', {'lit': False, 'age': 0.4, 'dirt': 0.3}, {}),
])
L('faroles', 'faroles', [
 E_('lit_lantern_iron', 'light.lantern', 'Farol de hierro', {}, {'height': 0.2, 'glow': 0.15}),
 E_('lit_lantern_gold', 'light.lantern', 'Farol dorado', {'metal': 'gold', 'height': 1.2, 'hanging': False}, {'glow': 0.15}),
 E_('lit_lantern_round', 'light.lantern', 'Farol redondo de marinero', {'style': 'round', 'metal': 'bronze', 'height': 1.0}, {'height': 0.15}),
 E_('lit_lantern_out', 'light.lantern', 'Farol apagado', {'lit': False, 'age': 0.4, 'dirt': 0.3, 'cracks': 0.3}, {}),
 E_('lit_paper_red', 'light.paper_lantern', 'Farolillo rojo', {}, {'size': 0.15}),
 E_('lit_paper_drum', 'light.paper_lantern', 'Farolillo cilíndrico amarillo', {'shape': 'drum', 'paper': 'cloth_ochre', 'size': 1.2}, {'size': 0.15, 'paper': 0.3}),
 E_('lit_paper_hex_pole', 'light.paper_lantern', 'Farolillo hexagonal con vara', {'shape': 'hex', 'paper': 'cloth_linen', 'pole': True, 'tassel': False}, {'paper': 0.3}),
])
L('lamparas', 'lamparas', [
 E_('lit_oil_clay', 'light.oil_lamp', 'Lámpara de aceite de barro', {}, {'flame_size': 0.15}),
 E_('lit_oil_hurricane', 'light.oil_lamp', 'Quinqué de cristal', {'style': 'hurricane', 'metal': 'iron', 'flame_size': 1.2}, {'flame_size': 0.15}),
 E_('lit_oil_brass', 'light.oil_lamp', 'Lámpara de latón', {'style': 'brass', 'metal': 'bronze'}, {}),
 E_('lit_oil_hurricane_out', 'light.oil_lamp', 'Quinqué apagado', {'style': 'hurricane', 'lit': False, 'age': 0.4}, {}),
 E_('lit_modern_floor', 'light.lamp_modern', 'Lámpara de pie', {}, {'height': 0.1, 'shade': 0.3}),
 E_('lit_modern_table', 'light.lamp_modern', 'Lámpara de mesa', {'style': 'table', 'shade': 'cloth_ochre', 'metal': 'gold'}, {'shade': 0.3}),
 E_('lit_modern_desk', 'light.lamp_modern', 'Flexo de escritorio', {'style': 'desk', 'shade': 'cloth_green', 'metal': 'iron'}, {}),
 E_('lit_modern_floor_off', 'light.lamp_modern', 'Lámpara de pie apagada', {'lit': False}, {}),
])
L('fuego', 'fuego', [
 E_('lit_campfire', 'light.campfire', 'Fogata de campamento', {}, {'logs': 1.0, 'stack': 0.15, 'stones': 2}),
 E_('lit_campfire_logs', 'light.campfire', 'Fogata de leños sin piedras', {'stones': 0, 'logs': 4}, {'logs': 1.0}),
 E_('lit_campfire_pot', 'light.campfire', 'Fogata con olla', {'spit': True, 'flame_size': 1.2, 'logs': 4, 'stack': 0.7}, {}),
 E_('lit_campfire_teepee', 'light.campfire', 'Fogata en tipi', {'logs': 7, 'stack': 2.8, 'stones': 6, 'flame_size': 1.7}, {'logs': 0.5}),
 E_('lit_campfire_ashes', 'light.campfire', 'Fogata apagada', {'lit': False, 'logs': 3, 'stack': 0.4}, {}),
 E_('lit_brazier_tripod', 'light.brazier', 'Brasero de trípode', {}, {'size': 0.1}),
 E_('lit_brazier_pedestal', 'light.brazier', 'Brasero de pedestal dorado', {'style': 'pedestal', 'metal': 'gold'}, {'size': 0.1}),
 E_('lit_brazier_basket', 'light.brazier', 'Cesta de fuego', {'style': 'basket', 'metal': 'iron', 'flame_size': 1.5}, {}),
 E_('lit_brazier_out', 'light.brazier', 'Brasero apagado', {'lit': False, 'age': 0.4, 'dirt': 0.4}, {}),
 E_('lit_fireplace_stone', 'light.fireplace', 'Chimenea de piedra', {}, {'width': 0.1}),
 E_('lit_fireplace_hood', 'light.fireplace', 'Chimenea con campana', {'hood': True, 'masonry': 'wood_light', 'width': 1.2}, {}),
 E_('lit_fireplace_manor', 'light.fireplace', 'Gran chimenea señorial', {'width': 1.45, 'height': 1.3, 'masonry': 'stone', 'moss': 0.2}, {}),
 E_('lit_fireplace_cold', 'light.fireplace', 'Chimenea apagada', {'lit': False, 'dirt': 0.5, 'age': 0.4, 'cracks': 0.3}, {}),
 E_('lit_bonfire_big', 'light.bonfire', 'Hoguera', {}, {'layers': 1, 'width': 0.1}),
 E_('lit_bonfire_pyre', 'light.bonfire', 'Pira alta', {'layers': 6, 'width': 0.8, 'stones': False, 'flame_size': 2.4}, {}),
 E_('lit_bonfire_signal', 'light.bonfire', 'Hoguera de señales', {'layers': 2, 'width': 0.7, 'flame_size': 2.3}, {}),
 E_('lit_bonfire_burnt', 'light.bonfire', 'Restos de hoguera', {'lit': False, 'charred': True, 'dirt': 0.6, 'age': 0.5}, {}),
])
