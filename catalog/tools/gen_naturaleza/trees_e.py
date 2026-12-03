from lib import *
V = {
 "tree.broadleaf": {"height":0.12,"canopy":0.12,"lobes":1.5,"trunk_width":0.12,"crown_flat":0.1,"lean":0.2,"leaf_shade":0.1},
 "tree.birch": {"height":0.12,"canopy":0.1,"lobes":1.2,"lean":0.3},
 "tree.conifer": {"height":0.12,"tiers":1.0,"width":0.1,"gap":0.05,"droop":0.15},
 "tree.cypress": {"height":0.15,"width":0.1,"flame":0.3},
 "tree.cedar": {"height":0.1,"pads":1.0,"spread":0.12,"lean":0.4},
 "tree.sequoia": {"height":0.15,"trunk_width":0.12,"crown":0.12},
 "tree.palm": {"height":0.12,"lean":0.3,"fronds":1.5,"frond_len":0.1,"droop":0.15},
 "tree.fanpalm": {"height":0.1,"fans":1.2,"fan_size":0.1},
 "tree.banana": {"height":0.1,"leaves":1.2},
 "tree.willow": {"height":0.1,"canopy":0.1,"strands":2,"droop":0.15},
 "tree.baobab": {"height":0.1,"girth":0.1,"branches":1.2},
 "tree.acacia": {"height":0.1,"lean":0.4,"umbrella":0.12},
 "tree.olive": {"height":0.1,"gnarl":0.25,"canopy":0.1},
 "tree.jungle": {"height":0.15,"canopy":0.12,"vines":1.5,"buttress":0.3},
 "tree.mangrove": {"height":0.1,"roots":1.5,"canopy":0.1},
 "tree.bamboo": {"height":0.15,"culms":1.5,"spread":0.2},
 "tree.sapling": {"growth":0.08},
 "tree.stump": {"height":0.15,"width":0.12,"roots":1.0},
 "tree.log": {"length":0.15,"thick":0.1},
 "tree.branches": {"sticks":1.5,"spread":0.15},
 "tree.dead": {"height":0.12,"twist":0.3,"branches":1.2},
 "tree.burnt": {"height":0.12,"twist":0.3,"branches":1.2},
}
def T(id, rec, label, params=None, var=None, tags=(), sub="arboles/x"):
    v = dict(V[rec]); 
    if var is not None: v = var if var == {} else {**v, **var}
    entry("nat_"+id, rec, sub, label, params or {}, v, tags)
BL = "tree.broadleaf"; S = "arboles/frondosas"
# frondosas
T("oak", BL, "Roble", {}, tags=["roble"], sub=S)
T("oak_old", BL, "Roble viejo con musgo", {"height":1.1,"trunk_width":1.5,"canopy":1.25,"lobes":7,"leaf":"leaf_dark","moss":0.55,"age":0.4,"hollow":True}, tags=["roble","viejo"], sub=S)
T("oak_giant", BL, "Roble gigante", {"height":1.5,"trunk_width":1.8,"canopy":1.45,"lobes":8}, tags=["roble"], sub=S)
T("oak_young", BL, "Roble joven", {"height":0.7,"trunk_width":0.7,"canopy":0.7,"lobes":4}, tags=["roble","joven"], sub=S)
T("oak_winter", BL, "Roble desnudo (invierno)", {"bare":True,"height":1.1,"trunk_width":1.2}, tags=["roble","invierno"], sub=S)
T("oak_snowy", BL, "Roble nevado", {"snow":True,"leaf":"leaf_dark","canopy":1.1}, tags=["roble","nieve"], sub=S)
T("oak_bare_snowy", BL, "Árbol desnudo nevado", {"bare":True,"snow":True,"height":1.2}, tags=["invierno","nieve"], sub=S)
T("oak_hollow", BL, "Roble hueco", {"hollow":True,"trunk_width":1.6,"age":0.5,"cracks":0.3,"canopy":0.9}, tags=["roble","hueco"], sub=S)
T("oak_ruin", BL, "Roble en ruinas", {"age":0.9,"cracks":0.7,"damage":0.4,"dirt":0.4,"leaf":"leaf_autumn","leaf_shade":"leaf_dark","canopy":0.8,"hollow":True}, tags=["viejo","ruina"], sub=S)
T("oak_leaning", BL, "Roble inclinado", {"lean":0.9,"height":1.1,"canopy":1.1,"crown_flat":0.9}, tags=["roble"], sub=S)
T("beech", BL, "Haya", {"height":1.3,"trunk_width":1.1,"canopy":0.95,"crown_flat":1.3,"lobes":6,"bark":"pants_grey","leaf":"leaf_green","leaf_shade":"leaf_green"}, tags=["haya"], sub=S)
T("beech_copper", BL, "Haya cobriza", {"height":1.3,"trunk_width":1.1,"canopy":0.95,"crown_flat":1.3,"lobes":6,"bark":"pants_grey","leaf":"leather","leaf_shade":"leaf_autumn"} if False else {"height":1.3,"trunk_width":1.1,"canopy":0.95,"crown_flat":1.3,"lobes":6,"bark":"pants_grey","leaf":"cloth_red","leaf_shade":"leaf_autumn"}, tags=["haya"], sub=S)
T("maple", BL, "Arce", {"leaf":"leaf_green","leaf_shade":"cloth_green","canopy":1.2,"crown_flat":0.9,"lobes":7,"height":1.0}, tags=["arce"], sub=S)
T("maple_red", BL, "Arce rojo", {"leaf":"cloth_red","leaf_shade":"leaf_autumn","canopy":1.2,"crown_flat":0.9,"lobes":7}, tags=["arce","otoño"], sub=S)
T("maple_orange", BL, "Arce anaranjado", {"leaf":"leaf_autumn","leaf_shade":"cloth_red","canopy":1.15,"lobes":6}, tags=["arce","otoño"], sub=S)
T("maple_sugar", BL, "Arce de savia", {"leaf":"cloth_ochre","leaf_shade":"leaf_autumn","canopy":1.3,"height":1.1,"lobes":8,"trunk_width":1.3}, tags=["arce","otoño"], sub=S)
T("autumn_yellow", BL, "Árbol amarillo de otoño", {"leaf":"cloth_ochre","leaf_shade":"cloth_ochre","canopy":1.0}, tags=["otoño"], sub=S)
T("autumn_mixed", BL, "Árbol de otoño mixto", {"leaf":"cloth_ochre","leaf_shade":"leaf_autumn","canopy":1.1,"lobes":6}, tags=["otoño"], sub=S)
T("autumn_tree", BL, "Árbol de otoño", {"leaf":"leaf_autumn","leaf_shade":"leaf_autumn","canopy":1.1}, tags=["otoño"], sub=S)
T("autumn_sparse", BL, "Árbol de otoño casi pelado", {"leaf":"leaf_autumn","leaf_shade":"cloth_red","canopy":0.7,"lobes":3,"crown_flat":0.7,"height":1.1}, tags=["otoño"], sub=S)
T("poplar", BL, "Álamo", {"height":1.3,"canopy":0.9,"crown_flat":1.5,"lobes":4,"trunk_width":0.8,"leaf":"leaf_green","leaf_shade":"cloth_green"}, tags=["álamo"], sub=S)
T("poplar_tall", BL, "Álamo alto", {"height":1.45,"canopy":0.8,"crown_flat":1.5,"lobes":4,"trunk_width":0.7,"leaf":"leaf_dark","leaf_shade":"leaf_green"}, tags=["álamo"], sub=S)
T("elm", BL, "Olmo", {"height":1.2,"canopy":1.35,"crown_flat":0.8,"lobes":7,"trunk_width":1.2,"leaf":"leaf_green","leaf_shade":"leaf_dark"}, tags=["olmo"], sub=S)
T("chestnut", BL, "Castaño", {"height":1.05,"canopy":1.3,"crown_flat":0.95,"lobes":7,"trunk_width":1.4,"leaf":"leaf_dark","leaf_shade":"leaf_dark"}, tags=["castaño"], sub=S)
T("cherry_blossom", BL, "Cerezo en flor", {"height":0.85,"canopy":1.15,"crown_flat":0.9,"lobes":6,"leaf":"pig_pink","leaf_shade":"pig_pale","bark":"wood"}, tags=["cerezo","flor"], sub=S)
T("cherry_pale", BL, "Cerezo en flor pálido", {"height":0.8,"canopy":1.2,"crown_flat":0.8,"lobes":6,"leaf":"pig_pale","leaf_shade":"pig_pink","bark":"wood","lean":0.6}, tags=["cerezo","flor"], sub=S)
T("cherry_fruit", BL, "Cerezo con fruta", {"height":0.9,"canopy":1.0,"leaf":"leaf_green","leaf_shade":"leaf_dark","fruit":True,"fruit_color":"cloth_red","fruit_count":9}, tags=["cerezo","fruta"], sub=S)
T("cherry_bare", BL, "Cerezo invernal", {"height":0.85,"bare":True,"bark":"wood","lean":0.6,"trunk_width":0.9}, tags=["cerezo","invierno"], sub=S)
T("apple", BL, "Manzano con fruto", {"height":0.8,"canopy":1.1,"crown_flat":0.9,"fruit":True,"fruit_color":"cloth_red","fruit_count":7}, tags=["manzano","fruta"], sub=S)
T("apple_green", BL, "Manzano sin fruto", {"height":0.8,"canopy":1.1,"crown_flat":0.9,"fruit":False,"lean":0.3}, tags=["manzano"], sub=S)
T("apple_old", BL, "Manzano viejo", {"height":0.75,"canopy":0.95,"trunk_width":1.4,"lean":0.7,"fruit":True,"fruit_count":4,"hollow":True,"age":0.4,"moss":0.3}, tags=["manzano","viejo"], sub=S)
T("orange_tree", BL, "Naranjo", {"height":0.75,"canopy":1.0,"crown_flat":0.95,"leaf":"leaf_dark","leaf_shade":"leaf_green","fruit":True,"fruit_color":"leaf_autumn","fruit_count":8}, tags=["naranjo","fruta"], sub=S)
T("lemon_tree", BL, "Limonero", {"height":0.7,"canopy":0.95,"crown_flat":0.9,"lobes":6,"leaf":"leaf_green","leaf_shade":"cloth_green","fruit":True,"fruit_color":"cloth_ochre","fruit_count":7}, tags=["limonero","fruta"], sub=S)
T("plum_tree", BL, "Ciruelo", {"height":0.8,"canopy":1.0,"leaf":"cloth_purple","leaf_shade":"leaf_dark","fruit":True,"fruit_color":"cloth_purple","fruit_count":6}, tags=["ciruelo","fruta"], sub=S)
T("peach_tree", BL, "Melocotonero", {"height":0.75,"canopy":1.0,"leaf":"leaf_green","leaf_shade":"cloth_green","fruit":True,"fruit_color":"pig_pink","fruit_count":6}, tags=["melocotón","fruta"], sub=S)
T("jacaranda", BL, "Jacaranda", {"height":1.0,"canopy":1.3,"crown_flat":0.85,"lobes":7,"leaf":"cloth_purple","leaf_shade":"cloth_blue" if False else "leaf_dark"}, tags=["jacaranda","flor"], sub=S)
T("swamp_tree", BL, "Árbol de pantano", {"height":0.9,"canopy":1.1,"leaf":"moss","leaf_shade":"leaf_dark","trunk_width":1.3,"lean":-0.6,"moss":0.6,"dirt":0.5,"bark":"wood"}, tags=["pantano","musgo"], sub=S)
T("tree_golden", BL, "Árbol dorado", {"leaf":"cloth_ochre","leaf_shade":"cloth_ochre","canopy":1.2,"height":1.2,"trunk_width":1.2,"bark":"wood_light"}, tags=["fantasía"], sub=S)
T("tree_teal", BL, "Árbol de hoja turquesa", {"leaf":"cloth_teal","leaf_shade":"leaf_dark","canopy":1.1,"bark":"pants_grey"}, tags=["fantasía"], sub=S)
T("tree_round_small", BL, "Arbolillo redondo", {"height":0.6,"canopy":0.85,"crown_flat":1.1,"lobes":4,"trunk_width":0.7}, tags=["arbolillo"], sub=S)
T("tree_tall_slim", BL, "Árbol alto y esbelto", {"height":1.6,"canopy":0.75,"crown_flat":1.3,"lobes":4,"trunk_width":0.7}, tags=["árbol"], sub=S)
T("tree_wide_low", BL, "Árbol ancho y bajo", {"height":0.65,"canopy":1.5,"crown_flat":0.65,"lobes":8,"trunk_width":1.4}, tags=["árbol"], sub=S)
# abedul
B_ = "tree.birch"; S = "arboles/abedules"
T("birch", B_, "Abedul", {}, tags=["abedul"], sub=S)
T("birch_young", B_, "Abedul joven", {"height":0.7,"canopy":0.7,"trunk_width":0.7,"lobes":4}, tags=["abedul"], sub=S)
T("birch_tall", B_, "Abedul alto", {"height":1.25,"canopy":0.95,"crown_flat":1.3,"trunk_width":0.8,"lobes":5}, tags=["abedul"], sub=S)
T("birch_autumn", B_, "Abedul de otoño", {"leaf":"cloth_ochre","leaf_shade":"leaf_autumn"}, tags=["abedul","otoño"], sub=S)
T("birch_bare", B_, "Abedul desnudo", {"bare":True,"height":1.2}, tags=["abedul","invierno"], sub=S)
T("birch_snowy", B_, "Abedul nevado", {"snow":True,"bare":True,"height":1.1}, tags=["abedul","nieve"], sub=S)
T("birch_leaning", B_, "Abedul inclinado", {"lean":0.9,"height":1.1,"canopy":0.9}, tags=["abedul"], sub=S)
T("birch_old", B_, "Abedul viejo", {"height":1.1,"trunk_width":1.4,"age":0.5,"moss":0.3,"hollow":True,"canopy":0.9}, tags=["abedul","viejo"], sub=S)
# coníferas
C_ = "tree.conifer"; S = "arboles/coniferas"
T("pine", C_, "Pino", {"tiers":4,"gap":0.12}, tags=["pino"], sub=S)
T("pine_tall", C_, "Pino alto", {"height":1.55,"tiers":3,"gap":0.3,"width":0.65,"droop":0.2}, tags=["pino"], sub=S)
T("pine_sparse", C_, "Pino ralo", {"tiers":3,"gap":0.25,"width":0.8,"droop":0.8,"height":1.2,"leaf":"leaf_dark"}, tags=["pino"], sub=S)
T("pine_cones", C_, "Pino con piñas", {"tiers":4,"gap":0.1,"cones":True,"width":1.1}, tags=["pino"], sub=S)
T("pine_giant", C_, "Pino gigante", {"height":1.7,"tiers":6,"gap":0.15,"width":1.3}, tags=["pino"], sub=S)
T("pine_old_mossy", C_, "Pino viejo con musgo", {"height":1.2,"tiers":4,"gap":0.2,"moss":0.5,"age":0.4,"droop":0.9,"leaf":"leaf_dark"}, tags=["pino","viejo"], sub=S)
T("pine_snowy", C_, "Pino nevado", {"tiers":4,"gap":0.1,"snow":True,"leaf":"leaf_dark"}, tags=["pino","nieve"], sub=S)
T("fir", C_, "Abeto", {"tiers":6,"width":1.1,"height":1.2,"droop":0.2}, tags=["abeto"], sub=S)
T("fir_snowy", C_, "Abeto nevado", {"tiers":5,"snow":True,"leaf":"leaf_dark","height":1.2}, tags=["abeto","nieve"], sub=S)
T("fir_dark", C_, "Abeto del bosque oscuro", {"tiers":6,"width":1.2,"height":1.3,"leaf":"leaf_dark","leaf_shade":"leaf_dark","droop":0.1}, tags=["abeto"], sub=S)
T("fir_young", C_, "Abeto joven", {"tiers":3,"width":0.7,"height":0.65}, tags=["abeto","joven"], sub=S)
T("spruce", C_, "Pícea", {"tiers":7,"width":0.7,"height":1.5,"droop":0.9,"leaf":"leaf_dark","leaf_shade":"leaf_green"}, tags=["pícea"], sub=S)
T("spruce_snowy", C_, "Pícea nevada", {"tiers":7,"width":0.75,"height":1.5,"droop":0.9,"snow":True,"leaf":"leaf_dark"}, tags=["pícea","nieve"], sub=S)
T("larch_autumn", C_, "Alerce dorado", {"tiers":5,"width":0.9,"height":1.2,"leaf":"cloth_ochre","leaf_shade":"leaf_autumn","droop":0.4}, tags=["alerce","otoño"], sub=S)
T("pine_ruin", C_, "Pino quebrado", {"tiers":3,"gap":0.3,"droop":0.9,"age":0.8,"cracks":0.5,"damage":0.5,"leaf":"leaf_autumn","leaf_shade":"leaf_dark","height":1.2}, tags=["pino","ruina"], sub=S)
# ciprés / cedro / secuoya
Y = "tree.cypress"; S = "arboles/singulares"
T("cypress", Y, "Ciprés", {}, tags=["ciprés"], sub=S)
T("cypress_narrow", Y, "Ciprés estrecho", {"width":0.4,"height":1.5}, tags=["ciprés"], sub=S)
T("cypress_wide", Y, "Ciprés ancho", {"width":1.2,"height":1.0,"flame":0.1,"leaf":"leaf_dark","leaf_shade":"leaf_green"}, tags=["ciprés"], sub=S)
T("cypress_old", Y, "Ciprés viejo", {"width":0.8,"height":1.4,"age":0.6,"moss":0.3,"cracks":0.3}, tags=["ciprés","viejo"], sub=S)
T("cypress_autumn", Y, "Ciprés calvo de otoño", {"width":0.7,"leaf":"leaf_autumn","leaf_shade":"cloth_red"}, tags=["ciprés","otoño"], sub=S)
Ce = "tree.cedar"
T("cedar", Ce, "Cedro", {}, tags=["cedro"], sub=S)
T("cedar_snowy", Ce, "Cedro nevado", {"snow":True}, tags=["cedro","nieve"], sub=S)
T("cedar_old", Ce, "Cedro viejo", {"pads":5,"spread":1.3,"height":1.2,"trunk_width":1.5,"moss":0.4,"age":0.4,"lean":0.5}, tags=["cedro","viejo"], sub=S)
T("umbrella_pine", Ce, "Pino piñonero (parasol)", {"pads":2,"spread":1.4,"height":1.2,"lean":0.4,"leaf":"leaf_green","leaf_shade":"cloth_green"}, tags=["pino","parasol"], sub=S)
T("cloud_tree", Ce, "Árbol nube (bonsái)", {"pads":3,"spread":0.8,"height":0.6,"trunk_width":1.4,"lean":0.8,"leaf":"leaf_green","leaf_shade":"leaf_dark"}, tags=["bonsái"], sub=S)
Se = "tree.sequoia"
T("sequoia", Se, "Secuoya", {}, tags=["secuoya"], sub=S)
T("sequoia_giant", Se, "Secuoya gigante", {"height":2.2,"trunk_width":2.0,"crown":0.8}, tags=["secuoya","gigante"], sub=S)
T("sequoia_hollow", Se, "Secuoya hueca", {"hollow":True,"trunk_width":1.8,"age":0.4,"moss":0.3}, tags=["secuoya","hueca"], sub=S)
T("sequoia_young", Se, "Secuoya joven", {"height":1.0,"trunk_width":0.9,"crown":0.8}, tags=["secuoya","joven"], sub=S)
# palmeras
P_ = "tree.palm"; S = "arboles/tropicales"
T("palm_tropical", P_, "Palmera tropical", {}, tags=["palmera"], sub=S)
T("palm_coconut", P_, "Cocotero", {"lean":0.8,"height":1.2,"fronds":8,"droop":0.45,"coconuts":True}, tags=["coco","palmera"], sub=S)
T("palm_coconut_lean", P_, "Cocotero inclinado", {"lean":-1.0,"height":1.1,"fronds":8,"droop":0.5}, tags=["coco","palmera"], sub=S)
T("palm_date", P_, "Palmera datilera", {"trunk_w":1.5,"fronds":11,"nut_color":"cloth_ochre","droop":0.15,"lean":0.1,"frond_len":1.2,"height":1.1}, tags=["dátil","palmera"], sub=S)
T("palm_short", P_, "Palmera baja", {"height":0.7,"lean":-0.5,"frond_len":1.2,"coconuts":False}, tags=["palmera"], sub=S)
T("palm_tall", P_, "Palmera alta", {"height":1.6,"lean":0.2,"fronds":6,"trunk_w":0.7,"frond_len":0.9,"droop":0.2}, tags=["palmera"], sub=S)
T("palm_dead", P_, "Palmera seca", {"leaf":"leaf_autumn","droop":0.9,"coconuts":False,"fronds":6,"age":0.6}, tags=["palmera","seca"], sub=S)
T("palm_young", P_, "Palmera joven", {"height":0.55,"fronds":8,"frond_len":1.0,"droop":0.1,"coconuts":False,"trunk_w":0.8}, tags=["palmera","joven"], sub=S)
T("palm_windswept", P_, "Palmera de costa (azotada)", {"lean":1.0,"droop":0.8,"fronds":7,"height":1.0,"frond_len":1.3}, tags=["palmera","costa"], sub=S)
T("palm_oasis", P_, "Palmera de oasis", {"lean":0.3,"fronds":9,"leaf":"leaf_dark","nut_color":"cloth_ochre","height":1.2,"droop":0.25}, tags=["palmera","oasis"], sub=S)
F_ = "tree.fanpalm"
T("fanpalm", F_, "Palmito de abanico", {}, tags=["palmera","abanico"], sub=S)
T("fanpalm_tall", F_, "Washingtonia alta", {"height":1.4,"fans":6,"fan_size":0.9}, tags=["palmera","abanico"], sub=S)
T("fanpalm_small", F_, "Palmito pequeño", {"height":0.5,"fans":8,"fan_size":1.2,"skirt":False}, tags=["palmera","abanico"], sub=S)
T("fanpalm_dark", F_, "Palmito oscuro", {"leaf":"leaf_dark","height":0.9,"fan_size":1.3}, tags=["palmera","abanico"], sub=S)
Ba = "tree.banana"
T("banana", Ba, "Bananero con racimo", {}, tags=["banana","fruta"], sub=S)
T("banana_green", Ba, "Bananero con racimo verde", {"fruit_color":"cloth_green"}, tags=["banana"], sub=S)
T("banana_plain", Ba, "Bananero sin racimo", {"bunch":False,"leaves":7,"height":1.1}, tags=["banana"], sub=S)
T("banana_young", Ba, "Bananero joven", {"bunch":False,"leaves":4,"height":0.6}, tags=["banana","joven"], sub=S)
J = "tree.jungle"
T("jungle_tree", J, "Árbol de selva", {}, tags=["selva"], sub=S)
T("jungle_giant", J, "Árbol gigante de selva", {"height":2.0,"buttress":1.5,"canopy":1.4,"vines":6}, tags=["selva","gigante"], sub=S)
T("jungle_flowering", J, "Árbol de selva florido", {"flowers":True,"canopy":1.1,"vines":3}, tags=["selva","flor"], sub=S)
T("jungle_vines", J, "Árbol de selva con lianas", {"vines":7,"height":1.3,"leaf":"leaf_green","leaf_shade":"leaf_dark"}, tags=["selva","lianas"], sub=S)
M = "tree.mangrove"
T("mangrove", M, "Mangle", {}, tags=["manglar"], sub=S)
T("mangrove_dry", M, "Mangle en seco", {"water":False,"roots":7}, tags=["manglar"], sub=S)
T("mangrove_tall", M, "Mangle alto", {"height":1.2,"roots":8,"canopy":1.2}, tags=["manglar"], sub=S)
Bm = "tree.bamboo"
T("bamboo", Bm, "Bambú", {}, tags=["bambú"], sub=S)
T("bamboo_yellow", Bm, "Bambú amarillo", {"stalk":"cloth_ochre","leaf":"leaf_green"}, tags=["bambú"], sub=S)
T("bamboo_thick", Bm, "Bambú grueso", {"culms":8,"spread":0.9,"height":1.3,"stalk":"moss"}, tags=["bambú"], sub=S)
T("bamboo_small", Bm, "Bambú pequeño", {"culms":3,"height":0.6,"spread":1.0}, tags=["bambú","joven"], sub=S)
T("bamboo_dry", Bm, "Bambú seco", {"stalk":"leaf_autumn","leaf":"cloth_ochre","culms":6}, tags=["bambú","seco"], sub=S)
# sauce, baobab, acacia, olivo
W = "tree.willow"; S = "arboles/singulares"
T("willow", W, "Sauce llorón", {}, tags=["sauce","llorón"], sub=S)
T("willow_autumn", W, "Sauce llorón de otoño", {"leaf":"cloth_ochre","leaf_shade":"leaf_autumn"}, tags=["sauce","otoño"], sub=S)
T("willow_old", W, "Sauce llorón viejo", {"canopy":1.3,"height":1.2,"strands":13,"droop":1.3,"moss":0.4,"age":0.3}, tags=["sauce","viejo"], sub=S)
T("willow_small", W, "Sauce llorón joven", {"canopy":0.7,"height":0.65,"strands":8,"droop":0.8}, tags=["sauce","joven"], sub=S)
Bo = "tree.baobab"
T("baobab", Bo, "Baobab", {}, tags=["baobab"], sub=S)
T("baobab_bare", Bo, "Baobab sin hojas", {"bare":True,"branches":7}, tags=["baobab"], sub=S)
T("baobab_fat", Bo, "Baobab panzón", {"girth":1.5,"height":0.8,"branches":5}, tags=["baobab"], sub=S)
T("baobab_young", Bo, "Baobab joven", {"girth":0.7,"height":0.7,"branches":4}, tags=["baobab","joven"], sub=S)
A = "tree.acacia"
T("acacia", A, "Acacia", {}, tags=["acacia","sabana"], sub=S)
T("acacia_wide", A, "Acacia ancha", {"umbrella":1.4,"height":0.8}, tags=["acacia"], sub=S)
T("acacia_dry", A, "Acacia seca", {"leaf":"cloth_ochre","leaf_shade":"leaf_autumn","age":0.4}, tags=["acacia","seca"], sub=S)
T("acacia_small", A, "Acacia joven", {"umbrella":0.7,"height":0.6,"lean":0.2}, tags=["acacia","joven"], sub=S)
O = "tree.olive"
T("olive", O, "Olivo", {}, tags=["olivo"], sub=S)
T("olive_old", O, "Olivo milenario", {"gnarl":1.0,"hollow":True,"height":0.7,"age":0.5,"cracks":0.3}, tags=["olivo","viejo"], sub=S)
T("olive_fruit", O, "Olivo con aceitunas", {"olives":True,"canopy":1.15}, tags=["olivo","fruta"], sub=S)
# plántulas, tocones, troncos, ramas, muertos
Sp = "tree.sapling"; S = "arboles/pequenos"
T("seedling", Sp, "Plántula", {"growth":0.08}, {"growth":0.04}, tags=["plántula"], sub=S)
T("sapling", Sp, "Árbol joven", {"growth":0.4}, tags=["joven"], sub=S)
T("young_tree", Sp, "Arbolito", {"growth":0.8}, tags=["joven"], sub=S)
T("sapling_conifer", Sp, "Abetito", {"growth":0.6,"kind":"conifer"}, tags=["joven","conífera"], sub=S)
T("sapling_staked", Sp, "Árbol joven con tutor", {"growth":0.5,"stake":True}, tags=["joven"], sub=S)
T("sapling_autumn", Sp, "Arbolito de otoño", {"growth":0.7,"leaf":"leaf_autumn"}, tags=["joven","otoño"], sub=S)
St = "tree.stump"
T("stump", St, "Tocón", {}, tags=["tocón"], sub=S)
T("stump_big", St, "Tocón grande", {"height":1.2,"width":1.5,"roots":5}, tags=["tocón"], sub=S)
T("stump_small", St, "Tocón pequeño", {"height":0.6,"width":0.7,"roots":3}, tags=["tocón"], sub=S)
T("stump_mossy", St, "Tocón con musgo", {"moss":0.5,"age":0.3,"dirt":0.2}, tags=["tocón","musgo"], sub=S)
T("stump_hollow", St, "Tocón hueco", {"hollow":True,"width":1.3,"height":1.3}, tags=["tocón","hueco"], sub=S)
T("stump_sprout", St, "Tocón con brote", {"shoot":True}, tags=["tocón","brote"], sub=S)
T("stump_mushroom", St, "Tocón con hongos", {"mushroom":True,"moss":0.3}, tags=["tocón","hongos"], sub=S)
T("stump_old", St, "Tocón podrido", {"age":0.9,"cracks":0.7,"damage":0.5,"moss":0.4,"dirt":0.3,"cut":"fur_cream"}, tags=["tocón","viejo"], sub=S)
T("stump_burnt", St, "Tocón quemado", {"bark":"fur_black","cut":"wood","dirt":0.5}, tags=["tocón","quemado"], sub=S)
L = "tree.log"
T("log", L, "Tronco caído", {}, tags=["tronco"], sub=S)
T("log_long", L, "Tronco largo", {"length":1.7,"thick":1.2,"stubs":2}, tags=["tronco"], sub=S)
T("log_thin", L, "Tronco delgado", {"length":1.2,"thick":0.65,"stubs":0}, tags=["tronco"], sub=S)
T("log_hollow", L, "Tronco hueco", {"hollow":True,"thick":1.5,"length":1.1}, tags=["tronco","hueco"], sub=S)
T("log_mossy", L, "Tronco con musgo", {"moss":0.5,"age":0.4,"dirt":0.2,"stubs":2}, tags=["tronco","musgo"], sub=S)
T("log_rotten", L, "Tronco podrido", {"age":0.9,"cracks":0.7,"damage":0.5,"moss":0.3}, tags=["tronco","viejo"], sub=S)
T("log_burnt", L, "Tronco quemado", {"bark":"fur_black","cut":"wood","dirt":0.5}, tags=["tronco","quemado"], sub=S)
Br = "tree.branches"
T("branches", Br, "Ramas caídas", {}, tags=["ramas"], sub=S)
T("firewood", Br, "Leña", {"sticks":10,"spread":0.55,"wood":"wood"}, tags=["leña"], sub=S)
T("branches_leafy", Br, "Rama con hojas", {"leaves":True,"sticks":4}, tags=["ramas"], sub=S)
T("branches_autumn", Br, "Ramas con hojas secas", {"leaves":True,"leaf":"leaf_autumn","sticks":5}, tags=["ramas","otoño"], sub=S)
D_ = "tree.dead"; Bt = "tree.burnt"; S = "arboles/muertos"
T("dead_tree", D_, "Árbol muerto", {}, tags=["muerto"], sub=S)
T("dead_tall", D_, "Árbol muerto alto", {"height":1.5,"branches":4,"trunk_width":0.8}, tags=["muerto"], sub=S)
T("dead_twisted", D_, "Árbol muerto retorcido", {"twist":1.0,"branches":7,"height":1.1}, tags=["muerto"], sub=S)
T("dead_snow", D_, "Árbol muerto nevado", {"snow":True,"branches":6}, tags=["muerto","nieve"], sub=S)
T("dead_hollow", D_, "Árbol muerto hueco", {"hollow":True,"trunk_width":1.5,"branches":3,"age":0.4,"moss":0.2}, tags=["muerto","hueco"], sub=S)
T("dead_old", D_, "Árbol muerto en ruinas", {"age":0.8,"cracks":0.6,"damage":0.4,"branches":3,"height":0.8}, tags=["muerto","ruina"], sub=S)
T("burnt_tree", Bt, "Árbol quemado", {"embers":False}, tags=["quemado"], sub=S)
T("burnt_embers", Bt, "Árbol quemado con brasas", {"embers":True}, tags=["quemado","brasas"], sub=S)
T("burnt_small", Bt, "Tocón de árbol quemado", {"height":0.6,"branches":3,"trunk_width":1.3,"embers":True}, tags=["quemado"], sub=S)
