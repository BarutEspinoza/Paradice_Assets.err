from common import *
e = mk("t_road_")
def build():
    o = {}
    d = []
    d += [
     e("dirt_path", "Sendero de tierra", "rdx.dirt", ["tierra","sendero","rural"], {"pebbles":3,"mottle":0.3}, {"pebbles":[2,5],"mottle":[0.2,0.4]}),
     e("dirt_cart_ruts", "Camino de carreta con surcos", "rdx.dirt", ["tierra","carreta","surcos"], {"ruts":0.85,"pebbles":4}, {"ruts":[0.6,1.0]}),
     e("dirt_cart_ruts_wet", "Surcos de carreta con barro", "rdx.dirt", ["tierra","carreta","barro"], {"ruts":0.8,"wet":0.55,"ramp":"mud"}, {"wet":[0.4,0.7]}),
     e("dirt_forest_leaves", "Sendero de bosque con hojas", "rdx.dirt", ["tierra","bosque","hojas"], {"litter":14,"pebbles":3}, {"litter":[10,18],"litter_ramp":["leaf_autumn","leaf_dark"]}),
     e("dirt_clay", "Camino de arcilla", "rdx.dirt", ["tierra","arcilla"], {"ramp":"sandstone","pebbles":2,"mottle":0.25}, {"ruts":[0,0.4]}),
     e("dirt_red_dry", "Camino de tierra roja seca", "rdx.dirt", ["tierra","árido","desierto"], {"ramp":"sandstone","pebbles":6,"ruts":0.35,"mottle":0.4}),
     e("dirt_humus", "Sendero de humus oscuro", "rdx.dirt", ["tierra","bosque","oscuro"], {"ramp":"dirt","pebbles":2,"litter":6,"mottle":0.35}),
     e("dirt_pebbly", "Camino de tierra pedregoso", "rdx.dirt", ["tierra","piedras"], {"pebbles":14,"mottle":0.3}, {"pebbles":[10,16]}),
     e("dirt_muddy", "Camino embarrado", "rdx.dirt", ["tierra","barro"], {"ramp":"mud","wet":0.8,"pebbles":2,"ruts":0.3}),
     e("dirt_trampled_bog", "Sendero de turba pisada", "rdx.dirt", ["tierra","pantano"], {"ramp":"bog","wet":0.45,"pebbles":2}),
     e("gravel_fine", "Camino de gravilla fina", "rdx.gravel", ["grava","jardín"], {"cells":9,"gap_ramp":"gravel","mortar":0.02,"tone_var":0.35}, {"tone_var":[0.25,0.5]}),
     e("gravel_coarse", "Camino de grava gruesa", "rdx.gravel", ["grava","rural"], {"cells":6,"gap_ramp":"gravel","mortar":0.03,"tone_var":0.45}),
     e("gravel_pale", "Gravilla clara", "rdx.gravel", ["grava","claro"], {"ramp":"cream","cells":8,"gap_ramp":"cream","mortar":0.02,"tone_var":0.3}),
     e("gravel_slate", "Grava de pizarra", "rdx.gravel", ["grava","oscuro"], {"ramp":"slate","cells":8,"gap_ramp":"slate","mortar":0.03,"tone_var":0.4}),
     e("gravel_red", "Grava rojiza", "rdx.gravel", ["grava","rojizo"], {"ramp":"brick_brown","cells":8,"gap_ramp":"brick_brown","mortar":0.03,"tone_var":0.4}),
     e("gravel_railbed", "Balasto suelto", "rdx.gravel", ["grava","balasto"], {"cells":6,"gap_ramp":"gravel","mortar":0.04,"tone_var":0.5}),
     e("sand_path", "Sendero de arena", "rdx.sand", ["arena","playa"], {"ripples":1,"contrast":0.18}),
     e("sand_dunes", "Camino de arena con ondas", "rdx.sand", ["arena","desierto"], {"ripples":4,"contrast":0.32}, {"slope":[-0.5,0.5]}),
     e("sand_red", "Camino de arena roja", "rdx.sand", ["arena","cañón"], {"ramp":"sandstone","ripples":3,"contrast":0.25}),
     e("sand_wet", "Arena húmeda del paseo", "rdx.sand", ["arena","humedad"], {"ramp":"sandstone","ripples":2,"contrast":0.14,"speckle":0.1,"dirt":0.3}),
     e("sand_beach_boardwalk_gap", "Arena pisada", "rdx.sand", ["arena","pisada"], {"ripples":0,"speckle":0.45,"contrast":0.12}),
     e("snow_packed", "Camino de nieve pisada", "rdx.snow", ["nieve","invierno"], {"drifts":0.15,"sparkle":0.3}),
     e("snow_trodden", "Nieve pisada con tierra", "rdx.snow", ["nieve","tierra"], {"drifts":0.3,"sparkle":0.2,"dirt":0.55}),
     e("snow_ice_path", "Camino helado", "rdx.snow", ["nieve","hielo"], {"ramp":"ice","drifts":0.1,"sparkle":0.8}),
     e("snow_deep", "Nieve profunda con ventiscas", "rdx.snow", ["nieve","tundra"], {"drifts":0.9,"sparkle":0.6}),
     e("leaves_autumn", "Camino de hojas otoñales", "rdx.dirt", ["hojas","otoño"], {"litter":26,"pebbles":1,"litter_ramp":"leaf_autumn"}),
     e("leaves_green", "Camino de hojas verdes", "rdx.dirt", ["hojas","bosque"], {"litter":22,"ramp":"dirt","litter_ramp":"leaf_green"}),
     e("leaves_dark_enchanted", "Sendero de hojas oscuras", "rdx.dirt", ["hojas","bosque","encantado"], {"litter":20,"ramp":"dirt","litter_ramp":"leaf_dark"}),
     e("leaves_pine", "Sendero de agujas de pino", "rdx.dirt", ["hojas","pinar"], {"litter":30,"ramp":"earth","litter_ramp":"bark","pebbles":0}),
    ]
    c = []
    c += [
     e("cobble_std", "Calzada empedrada", "rdx.cobble", ["empedrado","calle"], {"cells":4}, {"jitter":[0.4,0.7]}),
     e("cobble_large", "Empedrado de cantos grandes", "rdx.cobble", ["empedrado","rústico"], {"cells":3,"jitter":0.8,"mortar":0.07}),
     e("cobble_small", "Empedrado menudo", "rdx.cobble", ["empedrado","fino"], {"cells":6,"mortar":0.04}),
     e("cobble_dark", "Empedrado oscuro", "rdx.cobble", ["empedrado","oscuro"], {"ramp":"wall_stone","cells":4,"gap_ramp":"wall_dark"}),
     e("cobble_mossy", "Empedrado con musgo", "rdx.cobble", ["empedrado","musgo"], {"cells":4,"gap_ramp":"moss","age":0.4,"mortar":0.06}),
     e("cobble_worn", "Empedrado gastado", "rdx.cobble", ["empedrado","gastado"], {"cells":4,"age":0.5,"dome":0.1,"tone_var":0.4}),
     e("cobble_broken", "Empedrado roto", "rdx.cobble", ["empedrado","ruinas"], {"cells":4,"cracks":0.9,"age":0.6,"dirt":0.3}),
     e("cobble_red", "Empedrado rojizo", "rdx.cobble", ["empedrado","ladrillo"], {"ramp":"brick_brown","cells":5,"gap_ramp":"mortar"}),
     e("cobble_sandstone", "Empedrado de arenisca", "rdx.cobble", ["empedrado","desierto"], {"ramp":"sandstone","cells":4,"gap_ramp":"earth"}),
     e("cobble_irregular", "Empedrado irregular", "rdx.cobble", ["empedrado","medieval"], {"cells":5,"jitter":0.95,"mortar":0.08}, {"cells":[4,6]}),
     e("roman_slabs", "Calzada romana", "rdx.slabs", ["calzada","romano","antiguo"], {"ramp":"flag","cells":3,"jitter":0.25,"mortar":0.06,"bevel":0.15}),
     e("roman_big", "Calzada de grandes losas", "rdx.slabs", ["calzada","romano","antiguo"], {"ramp":"flag","cells":2,"jitter":0.4,"mortar":0.07}),
     e("roman_worn", "Calzada romana gastada", "rdx.slabs", ["calzada","romano","gastado"], {"ramp":"flag","cells":3,"jitter":0.3,"age":0.5,"cracks":0.3}),
     e("roman_mossy", "Calzada romana con musgo", "rdx.slabs", ["calzada","romano","musgo"], {"ramp":"flag","cells":3,"jitter":0.3,"gap_ramp":"moss","mortar":0.1,"age":0.4}),
     e("roman_basalt", "Calzada de basalto", "rdx.slabs", ["calzada","oscuro","antiguo"], {"ramp":"slate","cells":3,"jitter":0.5,"gap_ramp":"wall_dark"}),
     e("roman_pale", "Calzada de piedra clara", "rdx.slabs", ["calzada","claro","templo"], {"ramp":"cream","cells":3,"jitter":0.35,"gap_ramp":"sandstone"}),
     e("planks_path_h", "Pasarela de tablas", "rdx.planks", ["pasarela","madera"], {"dir":"h","boards":4}),
     e("planks_path_v", "Pasarela de tablas vertical", "rdx.planks", ["pasarela","madera"], {"dir":"v","boards":4}),
     e("planks_path_dark", "Pasarela de madera oscura", "rdx.planks", ["pasarela","madera","oscuro"], {"ramp":"wood","gap_ramp":"bark","boards":4}),
     e("planks_path_wide", "Pasarela de tablones anchos", "rdx.planks", ["pasarela","madera"], {"boards":3,"segments":1,"nails":0.7}),
     e("planks_path_narrow", "Pasarela de tablillas", "rdx.planks", ["pasarela","madera"], {"boards":6,"segments":2,"nails":0.2}),
     e("planks_path_weathered", "Pasarela envejecida", "rdx.planks", ["pasarela","madera","gastado"], {"boards":4,"age":0.7,"dirt":0.3}),
     e("planks_path_rotten", "Pasarela podrida", "rdx.planks", ["pasarela","madera","ruinas"], {"ramp":"wood","gap_ramp":"wood","boards":4,"age":0.8,"cracks":0.7,"dirt":0.3}),
     e("planks_path_wet", "Muelle de tablas mojadas", "rdx.planks", ["pasarela","muelle","madera"], {"ramp":"wood","gap_ramp":"bark","boards":4,"dirt":0.5}),
     e("brick_road_run", "Camino de ladrillo", "rdx.bricks", ["ladrillo","camino"], {"rows":5,"cols":2}),
     e("brick_road_stack", "Camino de ladrillo a hilo", "rdx.bricks", ["ladrillo","camino"], {"bond":"stack","rows":5,"cols":3}),
     e("brick_road_flemish", "Camino de ladrillo flamenco", "rdx.bricks", ["ladrillo","camino"], {"bond":"flemish","rows":5,"cols":2}),
     e("brick_road_cream", "Camino de ladrillo claro", "rdx.bricks", ["ladrillo","claro"], {"ramp":"cream","rows":5,"cols":2,"gap_ramp":"sandstone"}),
    ]
    o["caminos/senderos_tierra.json"] = d
    o["caminos/calzadas_piedra_madera.json"] = c
    p = []
    P = lambda *a, **k: pair("t_road_", *a, **k)
    p += [
     P("pair_dirt_grass", "Sendero de tierra sobre hierba", "t_road_dirt_path", "floor.grass", "grass", ["transición","sendero"], trim_ramp="grass"),
     P("pair_ruts_grass", "Surcos sobre hierba", "t_road_dirt_cart_ruts", "floor.grass", "grass", ["transición","carreta"], trim_ramp="grass"),
     P("pair_cobble_grass", "Empedrado con borde de hierba", "t_road_cobble_std", "floor.grass", "curb", ["transición","empedrado"], trim_ramp="cobble"),
     P("pair_roman_grass", "Calzada romana con borde", "t_road_roman_slabs", "floor.grass", "curb", ["transición","calzada"], trim_ramp="wall_stone"),
     P("pair_gravel_grass", "Gravilla sobre hierba", "t_road_gravel_coarse", "floor.grass", "grass", ["transición","grava"], trim_ramp="grass"),
     P("pair_sand_grass", "Camino de arena sobre hierba seca", "t_road_sand_path", "floor.grass_dry", "grass", ["transición","arena"], trim_ramp="grass_dry"),
     P("pair_snow_dirt", "Nieve pisada sobre tierra", "t_road_snow_packed", "floor.dirt", "shadow", ["transición","nieve"], trim_ramp="snow"),
     P("pair_planks_water", "Pasarela sobre agua", "t_road_planks_path_h", "liquid.water", "rim", ["transición","pasarela"], trim_ramp="wood"),
    ]
    o["caminos/parejas_caminos.json"] = p
    return o
if __name__ == '__main__':
    for k, v in build().items():
        cat, name = k.split('/'); write(cat, name, v)
