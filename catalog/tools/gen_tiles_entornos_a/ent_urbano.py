from common import *
e = mk("t_urb_")
A, S, T = "urx.asphalt", "urx.sidewalk", "urx.tiles"
def build():
    a = [
     e("asphalt_new", "Asfalto nuevo", A, ["asfalto","calle","nuevo"], {}, {"ramp":["asphalt","slate"]}),
     e("asphalt_worn", "Asfalto gastado", A, ["asfalto","calle","gastado"], {"dirt":0.6,"ramp":"concrete"}),
     e("asphalt_cracked", "Asfalto agrietado", A, ["asfalto","calle","grietas"], {"cracks":0.8}),
     e("asphalt_potholes", "Asfalto con baches", A, ["asfalto","calle","baches"], {"cracks":1.0,"dirt":0.6}),
     e("asphalt_light", "Asfalto claro", A, ["asfalto","claro"], {"ramp":"concrete","dirt":0.2}),
     e("road_center_h", "Calle con línea central", A, ["calle","señal","marca"], {"marks":"center","dir":"h"}),
     e("road_center_v", "Calle con línea central vertical", A, ["calle","señal","marca"], {"marks":"center","dir":"v"}),
     e("road_double_h", "Doble línea amarilla", A, ["calle","señal","marca"], {"marks":"double","dir":"h"}),
     e("road_double_v", "Doble línea amarilla vertical", A, ["calle","señal","marca"], {"marks":"double","dir":"v"}),
     e("road_dashed_h", "Línea discontinua", A, ["calle","señal","marca"], {"marks":"dashed","dir":"h"}, {"lane_width":[0.4,0.6]}),
     e("road_dashed_v", "Línea discontinua vertical", A, ["calle","señal","marca"], {"marks":"dashed","dir":"v"}),
     e("road_edges_h", "Líneas de borde", A, ["calle","señal","marca"], {"marks":"edges","dir":"h"}),
     e("road_edges_v", "Líneas de borde vertical", A, ["calle","señal","marca"], {"marks":"edges","dir":"v"}),
     e("road_crosswalk_h", "Paso peatonal", A, ["calle","señal","peatón"], {"marks":"crosswalk","dir":"h"}),
     e("road_crosswalk_v", "Paso peatonal vertical", A, ["calle","señal","peatón"], {"marks":"crosswalk","dir":"v"}),
     e("road_crosswalk_worn", "Paso peatonal desgastado", A, ["calle","señal","gastado"], {"marks":"crosswalk","dir":"v","wear":0.7,"dirt":0.2}),
     e("road_stop_h", "Línea de alto", A, ["calle","señal","alto"], {"marks":"stopline","dir":"h"}),
     e("road_stop_v", "Línea de alto vertical", A, ["calle","señal","alto"], {"marks":"stopline","dir":"v"}),
     e("road_parking_h", "Estacionamiento en batería", A, ["calle","estacionamiento"], {"marks":"parking","dir":"h"}),
     e("road_parking_v", "Estacionamiento en batería vertical", A, ["calle","estacionamiento"], {"marks":"parking","dir":"v"}),
     e("road_parking_yellow", "Estacionamiento con pintura amarilla", A, ["calle","estacionamiento"], {"marks":"parking","dir":"h","mark_ramp":"paint_yellow"}),
     e("road_center_faded", "Línea central borrada", A, ["calle","marca","gastado"], {"marks":"center","dir":"h","wear":0.8,"dirt":0.25}),
     e("road_center_cracked", "Línea central con grietas", A, ["calle","marca","grietas"], {"marks":"center","dir":"v","cracks":0.7,"wear":0.4}),
     e("road_concrete_dashed", "Carretera de hormigón con línea", A, ["calle","hormigón"], {"ramp":"concrete","marks":"dashed","mark_ramp":"paint_yellow"}),
    ]
    s = [
     e("sidewalk_plain", "Acera de losas", S, ["acera","ciudad"], {}, {"slabs":[2,3]}),
     e("sidewalk_kerb_n", "Acera con bordillo norte", S, ["acera","bordillo"], {"kerb":"n"}),
     e("sidewalk_kerb_s", "Acera con bordillo sur", S, ["acera","bordillo"], {"kerb":"s"}),
     e("sidewalk_kerb_e", "Acera con bordillo este", S, ["acera","bordillo"], {"kerb":"e"}),
     e("sidewalk_kerb_w", "Acera con bordillo oeste", S, ["acera","bordillo"], {"kerb":"w"}),
     e("sidewalk_cracked", "Acera agrietada", S, ["acera","grietas"], {"slabs":3,"cracks":0.7}),
     e("sidewalk_dirty", "Acera sucia", S, ["acera","gastado"], {"cracks":0.4,"dirt":0.45}),
     e("sidewalk_cream", "Acera de losas claras", S, ["acera","claro"], {"ramp":"cream","slabs":2,"gap_ramp":"sandstone"}),
     e("sidewalk_flag", "Acera de piedra", S, ["acera","piedra"], {"ramp":"flag","slabs":3,"gap_ramp":"mortar"}),
     e("sidewalk_big", "Acera de losas grandes", S, ["acera","moderno"], {"slabs":1,"tone_var":0.1}),
     e("sidewalk_small", "Acera de baldosín", S, ["acera","antiguo"], {"slabs":4,"cracks":0.2}),
     e("sidewalk_kerb_s_cream", "Bordillo claro sur", S, ["bordillo","claro"], {"kerb":"s","ramp":"cream","gap_ramp":"sandstone"}),
    ]
    g = [
     e("grate_fine", "Rejilla de desagüe fina", T, ["rejilla","desagüe","metal"], {"n":4,"ramp":"iron","ramp2":"iron","gap_ramp":"shadow","grout":0.12,"bevel":0.05,"tone_var":0.1}),
     e("grate_offset", "Rejilla desfasada", T, ["rejilla","desagüe","metal"], {"n":3,"ramp":"metal","ramp2":"iron","gap_ramp":"shadow","grout":0.1,"pattern":"offset"}),
     e("grate_diamond", "Rejilla de barrotes", T, ["rejilla","metal","alcantarilla"], {"n":3,"ramp":"iron","ramp2":"metal","gap_ramp":"shadow","grout":0.08,"pattern":"offset"}),
     e("grate_rusty", "Rejilla oxidada", T, ["rejilla","metal","oxidado"], {"n":4,"ramp":"bronze","ramp2":"brick_brown","gap_ramp":"shadow","grout":0.1,"pattern":"checker","tone2":0.8}),
     e("drain_plate", "Placa de alcantarilla", T, ["alcantarilla","metal","calle"], {"n":1,"ramp":"iron","ramp2":"iron","gap_ramp":"shadow","grout":0.12,"bevel":0.3}),
     e("grate_checker", "Rejilla de cuadros", T, ["rejilla","metal"], {"n":4,"ramp":"concrete","ramp2":"concrete","gap_ramp":"slate","grout":0.1,"pattern":"checker","tone2":0.8}),
    ]
    p = [
     e("plaza_cobble_flag", "Plaza adoquinada clara", "urx.cobble", ["plaza","adoquín"], {"ramp":"flag","cells":4,"jitter":0.2,"gap_ramp":"mortar"}),
     e("plaza_cobble_dark", "Plaza adoquinada oscura", "urx.cobble", ["plaza","adoquín","oscuro"], {"ramp":"wall_stone","cells":4,"jitter":0.25,"gap_ramp":"wall_dark"}),
     e("plaza_bricks_cream", "Plaza de ladrillo claro", "urx.bricks", ["plaza","ladrillo"], {"ramp":"cream","bond":"running","rows":6,"cols":2,"gap_ramp":"sandstone"}),
     e("plaza_bricks_red", "Plaza de ladrillo rojo", "urx.bricks", ["plaza","ladrillo"], {"ramp":"brick","bond":"stack","rows":4,"cols":4}),
     e("plaza_bricks_flemish", "Plaza de ladrillo flamenco", "urx.bricks", ["plaza","ladrillo"], {"ramp":"brick_brown","bond":"flemish","rows":5,"cols":2}),
     e("plaza_slabs_cream", "Plaza de losas grandes", "urx.slabs", ["plaza","losa"], {"ramp":"cream","cells":2,"jitter":0.1,"gap_ramp":"sandstone"}),
     e("plaza_checker", "Plaza ajedrezada", T, ["plaza","baldosa"], {"n":2,"ramp":"cream","ramp2":"flag","pattern":"checker","gap_ramp":"mortar"}),
     e("plaza_offset", "Plaza de baldosas desfasadas", T, ["plaza","baldosa"], {"n":3,"ramp":"concrete","ramp2":"concrete","pattern":"offset","gap_ramp":"slate","grout":0.05}),
     e("plaza_diamond", "Plaza de baldosas bicolor", T, ["plaza","baldosa"], {"n":3,"ramp":"cream","ramp2":"brick_brown","pattern":"checker","gap_ramp":"mortar"}),
     e("plaza_marble", "Plaza de mármol", T, ["plaza","mármol","lujo"], {"n":2,"ramp":"marble","ramp2":"marble_dark","pattern":"checker","gap_ramp":"marble_dark","grout":0.03}),
    ]
    f = [
     e("lot_concrete", "Hormigón de gasolinera", "urx.flat", ["gasolinera","hormigón"], {"ramp":"concrete","speckle":0.5}),
     e("lot_concrete_slabs", "Losas de hormigón con juntas", T, ["gasolinera","hormigón","estacionamiento"], {"n":2,"ramp":"concrete","ramp2":"concrete","grout":0.07,"gap_ramp":"slate","tone_var":0.2,"speckle":0.5}),
     e("lot_concrete_stained", "Hormigón manchado de aceite", T, ["gasolinera","manchas"], {"n":2,"ramp":"concrete","ramp2":"slate","pattern":"offset","grout":0.05,"gap_ramp":"slate","dirt":0.5,"tone2":0.9}),
     e("lot_asphalt_flat", "Asfalto de estacionamiento", "urx.flat", ["estacionamiento","asfalto"], {"ramp":"asphalt","speckle":0.6}),
     e("lot_gravel", "Estacionamiento de gravilla", "urx.gravel", ["estacionamiento","grava"], {"ramp":"gravel","cells":6,"gap_ramp":"gravel","mortar":0.03}),
     e("lot_checker_gas", "Piso de gasolinera ajedrezado", T, ["gasolinera","baldosa"], {"n":4,"ramp":"concrete","ramp2":"slate","pattern":"checker","gap_ramp":"slate","grout":0.03}),
     e("ind_steel_plate", "Plancha de acero", T, ["industrial","metal"], {"n":2,"ramp":"iron","ramp2":"metal","gap_ramp":"shadow","grout":0.04,"bevel":0.25,"tone2":0.3}),
     e("ind_concrete_rough", "Hormigón industrial rugoso", "urx.flat", ["industrial","hormigón"], {"ramp":"concrete","speckle":0.8,"tone":0.4}),
    ]
    return {"urbano/asfalto_marcas.json": a, "urbano/aceras_bordillos.json": s, "urbano/rejillas_alcantarillas.json": g, "urbano/plazas.json": p, "urbano/gasolinera_industrial.json": f}
