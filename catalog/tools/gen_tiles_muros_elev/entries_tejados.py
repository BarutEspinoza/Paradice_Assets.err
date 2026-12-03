from lib import *
PT = 'tejados/tejados'
PIECE = {"surface": "superficie", "ridge": "cumbrera", "eave": "alero", "edge_l": "borde izquierdo", "edge_r": "borde derecho"}
def T(slug, label, rec, tags, pieces, params=None, gen=None, var=None, suffix=None):
    for pc in pieces:
        p = {"piece": pc}; p.update(params or {})
        eid = f"t_roof_{slug}_{pc}" + (f"_{suffix}" if suffix else '')
        entry(PT, eid, f"{label}: {PIECE[pc]}", rec, tags + ['tejado', PIECE[pc]], p, var if pc == 'surface' else None, gen)
ALL = ["surface", "ridge", "eave", "edge_l", "edge_r"]
T('paja', 'Tejado de paja', 'roof.thatch', ['paja', 'rústico'], ALL, {"rows": 4, "cols": 2}, var={"rows": [3, 5], "cols": [1, 3]})
T('paja_vieja', 'Tejado de paja vieja', 'roof.thatch', ['paja', 'vieja'], ['surface'], {"rows": 4, "cols": 2, "age": 0.8}, suffix='gastado')
T('teja', 'Tejado de teja curva', 'roof.clay', ['teja', 'arcilla'], ALL, {"rows": 2, "cols": 2}, var={"rows": [2, 3]})
T('teja_plana', 'Tejado de teja plana', 'roof.clay', ['teja', 'arcilla'], ['surface'], {"rows": 3, "cols": 3}, suffix='plana')
T('pizarra', 'Tejado de pizarra', 'roof.slate', ['pizarra', 'castillo'], ALL, {"rows": 5, "cols": 2}, var={"rows": [4, 6]})
T('tablillas', 'Tejado de tejamanil', 'roof.shingle', ['tejamanil', 'madera', 'aldea'], ALL, {"rows": 4, "cols": 3}, var={"rows": [4, 5], "cols": [2, 3]})
T('cobre', 'Tejado de cobre con pátina', 'roof.slate', ['cobre', 'pátina', 'verde'], ['surface', 'ridge', 'eave'], {"rows": 5, "cols": 2}, {"ramp": "cloth_teal", "trim_ramp": "bronze"})
T('hojalata', 'Tejado de hojalata ondulada', 'roof.shingle', ['hojalata', 'chapa', 'industrial'], ['surface', 'ridge', 'eave', 'edge_l'], {"rows": 6, "cols": 1}, {"ramp": "metal", "trim_ramp": "iron"})
T('chapa_oxidada', 'Tejado de chapa oxidada', 'roof.shingle', ['chapa', 'oxidado', 'industrial'], ['surface'], {"rows": 6, "cols": 1}, {"ramp": "brick_brown", "trim_ramp": "bark"}, suffix='oxidado')
T('palma', 'Tejado de hojas de palma', 'roof.thatch', ['palma', 'hojas', 'tropical'], ['surface', 'ridge', 'eave', 'edge_l'], {"rows": 4, "cols": 2}, {"ramp": "leaf_green", "trim_ramp": "wood"})
T('nevado', 'Tejado de tablillas nevado', 'roof.shingle', ['nieve', 'tejamanil'], ['surface', 'ridge', 'eave'], {"rows": 4, "cols": 3}, {"ramp": "snow", "trim_ramp": "wood"})
T('musgo', 'Tejado de tablillas con musgo', 'roof.shingle', ['musgo', 'tejamanil', 'abandono'], ['surface', 'eave'], {"rows": 4, "cols": 3}, {"ramp": "moss", "trim_ramp": "bark"}, suffix='musgoso')
T('teja_rota', 'Tejado de teja agrietado', 'roof.clay', ['teja', 'roto', 'ruina'], ['surface'], {"rows": 2, "cols": 2, "cracks": 0.7}, suffix='ruinas')
T('paja_rota', 'Tejado de paja agujereado', 'roof.thatch', ['paja', 'roto', 'ruina'], ['surface'], {"rows": 4, "cols": 2, "cracks": 0.7}, suffix='ruinas')
