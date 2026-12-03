from lib import *
SNOW = ["#8ea0bc", "#c4d2e6", "#f2f8ff"]
EMBER = ["#7a1a0a", "#c8400f", "#f08a20", "#ffd060"]
CHAR = ["#0f0d0d", "#241f1e", "#3b3432", "#574c47"]
DEADW = ["#2a2622", "#47403a", "#6d645a", "#948a7c"]
BIRCH = ["#6a6460", "#a29c94", "#dcd6cc", "#f4f0e8"]
SILVER = ["#34503f", "#56806a", "#86a98f", "#b8d0b8"]
SPOT = ["#1c1814", "#2e2822", "#40382f", "#554a3e"]
cat = "arboles"

# ---------- broadleaf (rich)
bl_params = [
  F("height","Altura",0.6,1.6,1.0,"tronco"), F("trunk_width","Grosor del tronco",0.6,1.8,1.0,"tronco"),
  E("bark","Corteza",BARKS,"bark","tronco"), F("lean","Inclinación",-1,1,0.0,"tronco"),
  F("canopy","Copa",0.5,1.5,1.0,"copa"), F("crown_flat","Copa achatada",0.6,1.5,1.0,"copa"), I("lobes","Lóbulos de la copa",3,8,5,"copa"),
  E("leaf","Hoja",LEAFS,"leaf_green","copa"), E("leaf_shade","Hoja (sombra)",LEAFS,"leaf_dark","copa"),
  B("bare","Sin hojas",False,"estado"), B("snow","Nieve",False,"estado"), B("hollow","Hueco en el tronco",False,"estado"),
  B("fruit","Con fruto",False,"fruto"), I("fruit_count","Cantidad de fruto",3,10,6,"fruto"),
  E("fruit_color","Color del fruto",[("cloth_red","Rojo"),("cloth_ochre","Amarillo"),("leaf_autumn","Naranja"),("cloth_purple","Morado"),("pig_pink","Rosa")],"cloth_red","fruto"),
  WIND(0.6)]
bl_bones = {"root": {}, "trunk": {"parent": "root", "pos": [0,0,0]},
  "trunk2": {"parent": "trunk", "pos": ["h*0.35*lean*0.3", "h*0.35", 0]},
  "top": {"parent": "trunk2", "pos": ["h*0.3*lean*0.3", "h*0.3", 0]}}
bl_parts = [
  {"id":"trunk","bone":"trunk","shape":"frustum","from":[0,0,0],"to":["h*0.35*lean*0.3","h*0.38",0],"radius":"0.075*tw","radius2":"0.055*tw","material":"bark"},
  {"id":"trunk2","bone":"trunk2","shape":"frustum","from":[0,0,0],"to":["h*0.3*lean*0.3","h*0.34",0],"radius":"0.055*tw","radius2":"0.035*tw","material":"bark"},
  {"id":"flare","bone":"trunk","shape":"cone","from":[0,0,0],"to":[0,0.1,0],"radius":"0.12*tw","material":"bark"},
  {"if":"hollow","id":"hole","bone":"trunk","shape":"ellipsoid","pos":[0,"h*0.13","0.07*tw"],"size":["0.03*tw","0.05*tw","0.02*tw"],"material":"hole","mirror":"z"},
  {"if":"bare","repeat":6,"as":"i","bone":"top","shape":"capsule","from":[0,"h*0.02",0],
   "to":["sin(i*60+10)*0.2*c","h*0.16+0.07*c*(i%2)","cos(i*60+10)*0.2*c"],"radius":0.016,"material":"bark","jitter":{"pos":0.02}},
  {"if":"bare","repeat":6,"as":"i","bone":"top","shape":"capsule",
   "from":["sin(i*60+10)*0.12*c","h*0.1+0.03*c*(i%2)","cos(i*60+10)*0.12*c"],
   "to":["sin(i*60+40)*0.24*c","h*0.2+0.06*c*(i%2)","cos(i*60+40)*0.24*c"],"radius":0.011,"material":"bark","jitter":{"pos":0.02}},
  {"if":"!bare","id":"crown","bone":"top","shape":"ellipsoid","pos":[0,"h*0.18","0"],"size":["0.30*c","0.26*c*crown_flat","0.30*c"],"material":"m_0"},
  {"if":"!bare","repeat":"lobes","as":"i","bone":"top","shape":"ellipsoid",
   "pos":["sin(i*360/lobes)*0.2*c","h*0.16+0.05*c*(i%2)*crown_flat","cos(i*360/lobes)*0.2*c"],
   "size":["0.19*c","0.16*c*crown_flat","0.19*c"],"material":"m_{i%2}","jitter":{"pos":0.02,"size":0.12}},
  {"if":"snow&&!bare","id":"snowcap","bone":"top","shape":"ellipsoid","pos":[0,"h*0.18+0.2*c*crown_flat","0"],"size":["0.2*c","0.07*c","0.2*c"],"material":"snowm"},
  {"if":"snow&&!bare","repeat":3,"as":"i","bone":"top","shape":"ellipsoid",
   "pos":["sin(i*120)*0.2*c","h*0.16+0.14*c*crown_flat","cos(i*120)*0.2*c"],"size":["0.09*c","0.04*c","0.09*c"],"material":"snowm"},
  {"if":"fruit&&!bare","repeat":"fruit_count","as":"i","bone":"top","shape":"ellipsoid",
   "pos":["sin(i*360/fruit_count+17)*0.27*c","h*0.16+0.08*c*(i%3)*crown_flat","cos(i*360/fruit_count+17)*0.27*c"],
   "size":[0.032,0.032,0.032],"material":"fruitm","jitter":{"pos":0.02}},
]
recipe("tree.broadleaf", cat, "Árbol de hoja ancha", bl_params, bl_bones, bl_parts,
  {"bark":{"ramp":"$bark"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"$leaf_shade"},"hole":{"ramp":"ink"},"snowm":{"ramp":SNOW},"fruitm":{"ramp":"$fruit_color"}},
  [sway("idle","gentle","0.8+wind*1.6"), sway("windy","gusty","2+wind*3",frames=8,fps=8), shake(amp=6), fall()],
  tags=["árbol","bosque","hoja ancha"], vars={"h":"0.9*height","c":"canopy","tw":"trunk_width"})

# ---------- birch
birch = {"extends":"tree.broadleaf","id":"tree.birch","label_es":"Abedul","tags":["árbol","abedul"],
  "materials":{"bark":{"ramp":BIRCH}},
  "parts":[{"repeat":7,"as":"i","id":"mark_{i}","bone":"trunk","shape":"ellipsoid",
            "pos":["sin(i*137)*0.066*tw","h*(0.03+0.05*i)","cos(i*137)*0.066*tw"],"size":["0.022*tw","0.01","0.022*tw"],"material":"spot"},
           {"repeat":4,"as":"i","id":"mark2_{i}","bone":"trunk2","shape":"ellipsoid",
            "pos":["sin(i*211+50)*0.048*tw","h*(0.03+0.07*i)","cos(i*211+50)*0.048*tw"],"size":["0.018*tw","0.009","0.018*tw"],"material":"spot"}]}
birch["materials"]["spot"] = {"ramp": SPOT}
RECIPES["tree.birch"] = (cat, birch)

# ---------- conifer
cf_params = [F("height","Altura",0.6,1.8,1.0,"tronco"), E("bark","Corteza",BARKS,"bark","tronco"),
  F("gap","Tronco visible",0,0.5,0.0,"tronco"),
  I("tiers","Pisos",2,8,4,"copa"), F("width","Anchura",0.5,1.5,1.0,"copa"), F("droop","Caída del piso",0.0,1.0,0.5,"copa"),
  E("leaf","Follaje",LEAFS,"leaf_green","copa"), E("leaf_shade","Follaje (sombra)",LEAFS,"leaf_dark","copa"),
  B("snow","Nieve",False,"estado"), B("cones","Piñas",False,"estado"), WIND(0.5)]
cf_parts = [
  {"id":"trunk","bone":"trunk","shape":"frustum","from":[0,0,0],"to":[0,"h*(0.34+gap)",0],"radius":0.06,"radius2":0.042,"material":"bark"},
  {"repeat":"tiers","as":"i","bone":"mid","shape":"frustum",
   "from":[0,"h*(gap*0.9+0.5*i/tiers)",0],"to":[0,"h*(gap*0.9+0.5*i/tiers+0.16+0.1*droop)",0],
   "radius":"w*0.36*(1-0.8*i/tiers)","radius2":"w*0.36*(1-0.8*i/tiers)*(0.45-0.3*droop)","material":"m_{i%2}","jitter":{"pos":0.012,"size":0.05}},
  {"id":"tip","bone":"mid","shape":"cone","from":[0,"h*(0.5*(tiers-1)/tiers+0.1*droop+gap*0.9)",0],"to":[0,"h*(0.5*(tiers-1)/tiers+0.1*droop+gap*0.9+0.3)",0],"radius":"w*0.1","material":"m_0"},
  {"if":"snow","repeat":"tiers","as":"i","bone":"mid","shape":"frustum",
   "from":[0,"h*(gap*0.9+0.5*i/tiers+0.07)",0],"to":[0,"h*(gap*0.9+0.5*i/tiers+0.16+0.1*droop)+0.003",0],
   "radius":"w*0.36*(1-0.8*i/tiers)*0.7","radius2":"w*0.36*(1-0.8*i/tiers)*0.3","material":"snowm"},
  {"if":"cones","repeat":3,"as":"i","bone":"mid","shape":"ellipsoid",
   "pos":["sin(i*120+30)*w*0.2","h*(gap*0.9+0.08*i+0.02)","cos(i*120+30)*w*0.2"],"size":[0.022,0.04,0.022],"material":"cone","jitter":{"pos":0.03}},
]
recipe("tree.conifer", cat, "Conífera", cf_params,
  {"root":{},"trunk":{"parent":"root","pos":[0,0,0]},"mid":{"parent":"trunk","pos":[0,"h*0.3",0]},"top":{"parent":"mid","pos":[0,"h*0.3",0]}},
  cf_parts, {"bark":{"ramp":"$bark"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"$leaf_shade"},"snowm":{"ramp":SNOW},"cone":{"ramp":"wood"}},
  [sway("idle","gentle","0.5+wind*1.2",["mid","top"]), sway("windy","gusty","1.8+wind*2.5",["mid","top"],fps=8), shake(["mid","top"],5), fall(85)],
  tags=["árbol","pino","abeto","conífera"], vars={"h":"0.95*height","w":"width"})

# ---------- cypress
recipe("tree.cypress", cat, "Ciprés",
  [F("height","Altura",0.7,1.8,1.2,"tronco"), F("width","Anchura",0.4,1.5,0.6,"copa"), E("leaf","Follaje",LEAFS,"leaf_dark","copa"),
   E("leaf_shade","Follaje (sombra)",LEAFS,"leaf_green","copa"), F("flame","Forma de llama",0,1,0.5,"copa"), WIND(0.4)],
  {"root":{},"trunk":{"parent":"root"},"top":{"parent":"trunk","pos":[0,"h*0.3",0]}},
  [{"id":"trunk","bone":"trunk","shape":"frustum","from":[0,0,0],"to":[0,"h*0.25",0],"radius":0.045,"radius2":0.035,"material":"bark"},
   {"id":"body","bone":"top","shape":"ellipsoid","pos":[0,"h*0.2",0],"size":["0.17*width","h*0.34","0.17*w"],"material":"m_0"},
   {"id":"body2","bone":"top","shape":"ellipsoid","pos":["0.03*w","h*0.12","0.02*w"],"size":["0.14*width","h*0.27","0.14*w"],"material":"m_1"},
   {"id":"tipc","bone":"top","shape":"cone","from":[0,"h*0.3",0],"to":[0,"h*(0.43+0.1*flame)",0],"radius":"0.08*width","material":"m_0"}],
  {"bark":{"ramp":"bark"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"$leaf_shade"}},
  [sway("idle","gentle","0.4+wind*0.9",["top"]), sway("windy","gusty","1.5+wind*2",["top"],fps=8), shake(["top"],4), fall(85)],
  tags=["árbol","ciprés"], vars={"h":"height*0.9","w":"width"})

# ---------- cedar (layered pads)
recipe("tree.cedar", cat, "Cedro (copa por capas)",
  [F("height","Altura",0.6,1.6,1.0,"tronco"), F("trunk_width","Grosor",0.6,1.8,1.0,"tronco"), E("bark","Corteza",BARKS,"bark","tronco"),
   I("pads","Capas",2,6,4,"copa"), F("spread","Anchura",0.6,1.5,1.0,"copa"), F("lean","Inclinación",-1,1,0.0,"tronco"),
   E("leaf","Follaje",LEAFS,"leaf_dark","copa"), E("leaf_shade","Follaje (sombra)",LEAFS,"leaf_green","copa"), B("snow","Nieve",False,"estado"), WIND(0.5)],
  {"root":{},"trunk":{"parent":"root"},"top":{"parent":"trunk","pos":["h*0.3*lean*0.3","h*0.4",0]}},
  [{"id":"trunk","bone":"trunk","shape":"frustum","from":[0,0,0],"to":["h*0.3*lean*0.3","h*0.7",0],"radius":"0.07*tw","radius2":"0.04*tw","material":"bark"},
   {"repeat":"pads","as":"i","bone":"top","shape":"ellipsoid",
    "pos":["sin(i*140)*0.05*s","h*(-0.12+0.8*i/pads*0.4)","cos(i*140)*0.05*s"],
    "size":["s*0.3*(1-0.5*i/pads)","0.05+0.015*s","s*0.28*(1-0.5*i/pads)"],"material":"m_{i%2}","jitter":{"pos":0.015,"size":0.1}},
   {"id":"topb","bone":"top","shape":"ellipsoid","pos":[0,"h*0.26",0],"size":["s*0.1","0.08","s*0.1"],"material":"m_0"},
   {"if":"snow","repeat":"pads","as":"i","bone":"top","shape":"ellipsoid",
    "pos":["sin(i*140)*0.05*s","h*(-0.12+0.8*i/pads*0.4)+0.04","cos(i*140)*0.05*s"],
    "size":["s*0.22*(1-0.5*i/pads)","0.02","s*0.2*(1-0.5*i/pads)"],"material":"snowm"}],
  {"bark":{"ramp":"$bark"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"$leaf_shade"},"snowm":{"ramp":SNOW}},
  [sway("idle","gentle","0.6+wind*1.3",["top"]), sway("windy","gusty","2+wind*2.5",["top"],fps=8), shake(["top"],5), fall(85)],
  tags=["árbol","cedro","pino parasol"], vars={"h":"0.9*height","tw":"trunk_width","s":"spread"})

# ---------- sequoia
recipe("tree.sequoia", cat, "Secuoya",
  [F("height","Altura",0.9,2.2,1.6,"tronco"), F("trunk_width","Grosor del tronco",0.8,2.2,1.4,"tronco"), E("bark","Corteza",BARKS,"leather","tronco"),
   F("crown","Copa",0.5,1.5,1.0,"copa"), E("leaf","Follaje",LEAFS,"leaf_dark","copa"), B("hollow","Hueco",False,"estado"), WIND(0.35)],
  {"root":{},"trunk":{"parent":"root"},"top":{"parent":"trunk","pos":[0,"h*0.55",0]}},
  [{"id":"trunk","bone":"trunk","shape":"frustum","from":[0,0,0],"to":[0,"h*0.58",0],"radius":"0.1*tw","radius2":"0.06*tw","material":"bark"},
   {"id":"flare","bone":"trunk","shape":"cone","from":[0,0,0],"to":[0,"h*0.1",0],"radius":"0.17*tw","material":"bark"},
   {"if":"hollow","id":"hole","bone":"trunk","shape":"ellipsoid","pos":[0,"h*0.08","0.1*tw"],"size":["0.04*tw","0.07*tw","0.03*tw"],"material":"hole","mirror":"z"},
   {"repeat":3,"as":"i","bone":"top","shape":"frustum","from":[0,"h*(0.0+0.11*i)",0],"to":[0,"h*(0.0+0.11*i+0.16)",0],
    "radius":"0.2*crown*(1-0.3*i)","radius2":"0.06*crown*(1-0.3*i)","material":"m_{i%2}"},
   {"id":"tipc","bone":"top","shape":"cone","from":[0,"h*0.28",0],"to":[0,"h*0.4",0],"radius":0.04,"material":"m_0"}],
  {"bark":{"ramp":"$bark"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"leaf_green"},"hole":{"ramp":"ink"}},
  [sway("idle","gentle","0.3+wind*0.8",["top"]), sway("windy","gusty","1.2+wind*1.8",["top"],fps=8), shake(["top"],3), fall(85)],
  tags=["árbol","secuoya","gigante"], vars={"h":"0.9*height","tw":"trunk_width"})

# ---------- palm (refined)
palm_params = [F("height","Altura",0.6,1.6,1.0,"tronco"), F("lean","Inclinación",-1,1,0.4,"tronco"), F("trunk_w","Grosor",0.6,1.8,1.0,"tronco"),
  I("fronds","Hojas",4,12,7,"copa"), F("frond_len","Largo de hoja",0.6,1.5,1.0,"copa"), F("droop","Caída de hojas",0,1,0.3,"copa"),
  E("leaf","Follaje",LEAFS,"leaf_green","copa"), B("coconuts","Cocos / dátiles",True,"copa"),
  E("nut_color","Fruto",[("bark","Coco"),("cloth_ochre","Dátil"),("leaf_autumn","Naranja")],"bark","copa"), WIND(0.7)]
recipe("tree.palm", cat, "Palmera", palm_params,
  {"root":{},"t1":{"parent":"root"},"t2":{"parent":"t1","pos":["bx*0.5","h*0.4",0]},"crown":{"parent":"t2","pos":["bx*0.5","h*0.4",0]},
   "frond_{i}":{"repeat":"fronds","as":"i","parent":"crown","pos":[0,0.02,0],"rot":[0,"i*360/fronds",0]}},
  [{"id":"t1","bone":"t1","shape":"frustum","from":[0,0,0],"to":["bx*0.5","h*0.4",0],"radius":"0.055*trunk_w","radius2":"0.045*trunk_w","material":"bark"},
   {"id":"t2","bone":"t2","shape":"frustum","from":[0,0,0],"to":["bx*0.5","h*0.4",0],"radius":"0.045*trunk_w","radius2":"0.038*trunk_w","material":"bark"},
   {"id":"knob","bone":"crown","shape":"ellipsoid","pos":[0,0.01,0],"size":["0.05*trunk_w",0.04,"0.05*trunk_w"],"material":"leaf"},
   {"if":"coconuts","id":"nuts","bone":"crown","shape":"ellipsoid","pos":[0.03,-0.02,0.025],"size":[0.028,0.028,0.028],"material":"nut","mirror":"xz"},
   {"repeat":"fronds","as":"i","bone":"frond_{i}","shape":"capsule","from":[0,0,0],"to":[0,"0.07*frond_len*(1-droop)+0.03","L*0.55"],"radius":0.018,"material":"leaf"},
   {"repeat":"fronds","as":"i","bone":"frond_{i}","shape":"capsule","from":[0,"0.07*frond_len*(1-droop)+0.03","L*0.55"],"to":[0,"-0.02-0.1*droop","L"],"radius":0.016,"material":"leaf2"},
   {"repeat":"fronds","as":"i","bone":"frond_{i}","shape":"ellipsoid","pos":[0,"0.04*frond_len*(1-droop)","L*0.62"],"size":[0.06,0.012,"L*0.5"],"material":"leaf"}],
  {"bark":{"ramp":"wood_light"},"leaf":{"ramp":"$leaf"},"leaf2":{"ramp":"leaf_dark"},"nut":{"ramp":"$nut_color"}},
  [sway("idle","palm","1.5+wind*2.5",["t2","crown","frond_*"]), sway("windy","gusty","3+wind*3",["t2","crown","frond_*"],fps=8,power=1.6),
   shake(["t2","crown","frond_*"],5), fall(85)],
  tags=["árbol","palmera","tropical"], vars={"h":"0.95*height","L":"0.42*frond_len","bx":"0.12*lean*h"})

# ---------- fan palm
recipe("tree.fanpalm", cat, "Palmito de abanico",
  [F("height","Altura",0.5,1.4,0.8,"tronco"), I("fans","Abanicos",5,10,7,"copa"), F("fan_size","Tamaño de abanico",0.7,1.5,1.0,"copa"),
   E("leaf","Follaje",LEAFS,"leaf_green","copa"), B("skirt","Falda seca",True,"copa"), WIND(0.6)],
  {"root":{},"t":{"parent":"root"},"crown":{"parent":"t","pos":[0,"h*0.7",0]},
   "fan_{i}":{"repeat":"fans","as":"i","parent":"crown","pos":[0,0.02,0],"rot":[0,"i*360/fans",0]}},
  [{"id":"trunk","bone":"t","shape":"frustum","from":[0,0,0],"to":[0,"h*0.72",0],"radius":0.06,"radius2":0.045,"material":"bark"},
   {"if":"skirt","id":"skirt","bone":"crown","shape":"frustum","from":[0,-0.16,0],"to":[0,0,0],"radius":0.07,"radius2":0.095,"material":"dry"},
   {"repeat":"fans","as":"i","bone":"fan_{i}","shape":"ellipsoid","pos":[0,"0.05+0.02*(i%2)","0.1*fan_size"],"size":["0.11*fan_size",0.016,"0.12*fan_size"],"rot":[-12,0,0],"material":"m_{i%2}"},
   {"id":"bud","bone":"crown","shape":"ellipsoid","pos":[0,0.04,0],"size":[0.05,0.06,0.05],"material":"m_0"}],
  {"bark":{"ramp":"wood_light"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"leaf_dark"},"dry":{"ramp":"wood"}},
  [sway("idle","palm","1+wind*2",["crown","fan_*"]), sway("windy","gusty","2.5+wind*3",["crown","fan_*"],fps=8), shake(["crown","fan_*"],5), fall(85)],
  tags=["árbol","palmera","abanico"], vars={"h":"0.9*height"})

# ---------- banana
recipe("tree.banana", cat, "Bananero",
  [F("height","Altura",0.6,1.4,0.9,"tronco"), I("leaves","Hojas",4,9,6,"copa"), B("bunch","Racimo",True,"fruto"),
   E("fruit_color","Fruto",[("cloth_ochre","Maduro"),("cloth_green","Verde")],"cloth_ochre","fruto"), E("leaf","Follaje",LEAFS,"leaf_green","copa"), WIND(0.7)],
  {"root":{},"t":{"parent":"root"},"crown":{"parent":"t","pos":[0,"h*0.6",0]},
   "lf_{i}":{"repeat":"leaves","as":"i","parent":"crown","pos":[0,0,0],"rot":[0,"i*360/leaves+20",0]}},
  [{"id":"stem","bone":"t","shape":"frustum","from":[0,0,0],"to":[0,"h*0.62",0],"radius":0.07,"radius2":0.05,"material":"stem"},
   {"repeat":"leaves","as":"i","bone":"lf_{i}","shape":"ellipsoid","pos":[0,"0.04-0.05*(i%2)","0.14"],"size":[0.085,0.012,0.2],"rot":["-18-12*(i%2)",0,0],"material":"m_{i%2}"},
   {"repeat":"leaves","as":"i","bone":"lf_{i}","shape":"capsule","from":[0,0,0],"to":[0,"0.05-0.04*(i%2)",0.26],"radius":0.012,"material":"stem"},
   {"if":"bunch","id":"heart","bone":"crown","shape":"ellipsoid","pos":[0.08,-0.06,0],"size":[0.035,0.05,0.035],"material":"heart"},
   {"if":"bunch","repeat":6,"as":"i","bone":"crown","shape":"capsule","from":["0.07+0.012*(i%3)",-0.1,"-0.02+0.016*(i%2)"],"to":["0.07+0.012*(i%3)",-0.17,"-0.02+0.016*(i%2)"],"radius":0.014,"material":"fruitm"}],
  {"stem":{"ramp":"cloth_green"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"leaf_dark"},"heart":{"ramp":"cloth_purple"},"fruitm":{"ramp":"$fruit_color"}},
  [sway("idle","palm","1.2+wind*2.2",["crown","lf_*"]), sway("windy","gusty","3+wind*3",["crown","lf_*"],fps=8), shake(["crown","lf_*"],5), fall(85)],
  tags=["árbol","bananero","tropical"], vars={"h":"0.95*height"})

# ---------- willow
recipe("tree.willow", cat, "Sauce llorón",
  [F("height","Altura",0.6,1.5,1.0,"tronco"), F("canopy","Copa",0.6,1.5,1.0,"copa"), I("strands","Ramas colgantes",6,14,10,"copa"), F("droop","Largo de ramas",0.5,1.5,1.0,"copa"),
   E("leaf","Follaje",LEAFS,"leaf_green","copa"), E("leaf_shade","Follaje (sombra)",LEAFS,"cloth_green","copa"), WIND(0.6)],
  {"root":{},"trunk":{"parent":"root"},"top":{"parent":"trunk","pos":[0,"h*0.5",0]},
   "strand_{i}":{"repeat":"strands","as":"i","parent":"top","pos":["sin(i*360/strands)*0.2*c","h*0.2-0.02*(i%2)","cos(i*360/strands)*0.2*c"]}},
  [{"id":"trunk","bone":"trunk","shape":"frustum","from":[0,0,0],"to":[0,"h*0.55",0],"radius":0.075,"radius2":0.05,"material":"bark"},
   {"id":"flare","bone":"trunk","shape":"cone","from":[0,0,0],"to":[0,0.1,0],"radius":0.11,"material":"bark"},
   {"id":"dome","bone":"top","shape":"ellipsoid","pos":[0,"h*0.2",0],"size":["0.25*c","0.13*c","0.25*c"],"material":"m_0"},
   {"repeat":"strands","as":"i","bone":"strand_{i}","shape":"capsule","from":[0,0,0],"to":[0,"-0.36*droop*h-0.05*(i%3)",0],"radius":0.026,"material":"m_{i%2}"},
   {"repeat":"strands","as":"i","bone":"strand_{i}","shape":"ellipsoid","pos":[0,"-0.15*droop*h",0],"size":[0.04,"0.1*droop*h",0.04],"material":"m_{(i+1)%2}"}],
  {"bark":{"ramp":"bark"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"$leaf_shade"}},
  [sway("idle","gentle","0.6+wind*1.2",["top"]), sway("strands","gusty","3+wind*4",["strand_*"],power=0.8),
   {"name":"windy","animator":"sway","params":{"preset":"gusty","amp":"2+wind*3","bones":["top","strand_*"]},"frames":8,"fps":8},
   shake(["top","strand_*"],6), fall(85)],
  tags=["árbol","sauce","llorón"], vars={"h":"0.9*height","c":"canopy"})

# ---------- baobab
recipe("tree.baobab", cat, "Baobab",
  [F("height","Altura",0.6,1.4,1.0,"tronco"), F("girth","Panza del tronco",0.7,1.5,1.0,"tronco"), I("branches","Ramas",4,8,6,"copa"),
   B("bare","Sin hojas",False,"estado"), E("leaf","Follaje",LEAFS,"leaf_green","copa"), E("bark","Corteza",BARKS,"fur_brown","tronco"), WIND(0.4)],
  {"root":{},"trunk":{"parent":"root"},"top":{"parent":"trunk","pos":[0,"h*0.5",0]}},
  [{"id":"belly","bone":"trunk","shape":"ellipsoid","pos":[0,"h*0.22",0],"size":["0.2*girth","h*0.27","0.2*girth"],"material":"bark"},
   {"id":"neck","bone":"trunk","shape":"frustum","from":[0,"h*0.3",0],"to":[0,"h*0.55",0],"radius":"0.12*girth","radius2":0.09,"material":"bark"},
   {"repeat":"branches","as":"i","bone":"top","shape":"capsule","from":[0,"h*0.05",0],"to":["sin(i*360/branches)*0.2","h*0.16+0.05*(i%2)","cos(i*360/branches)*0.2"],"radius":0.03,"material":"bark"},
   {"if":"!bare","repeat":"branches","as":"i","bone":"top","shape":"ellipsoid","pos":["sin(i*360/branches)*0.23","h*0.19+0.05*(i%2)","cos(i*360/branches)*0.23"],"size":[0.11,0.07,0.11],"material":"m_{i%2}","jitter":{"pos":0.02}},
   {"if":"!bare","id":"mid","bone":"top","shape":"ellipsoid","pos":[0,"h*0.2",0],"size":[0.14,0.08,0.14],"material":"m_0"}],
  {"bark":{"ramp":"$bark"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"leaf_dark"}},
  [sway("idle","gentle","0.4+wind*0.9",["top"]), sway("windy","gusty","1.5+wind*2",["top"],fps=8), shake(["top"],3), fall(85)],
  tags=["árbol","baobab","sabana"], vars={"h":"0.9*height"})

# ---------- acacia
recipe("tree.acacia", cat, "Acacia",
  [F("height","Altura",0.6,1.4,1.0,"tronco"), F("lean","Inclinación",-1,1,0.5,"tronco"), F("umbrella","Anchura de la sombrilla",0.6,1.5,1.0,"copa"),
   E("leaf","Follaje",LEAFS,"leaf_green","copa"), E("leaf_shade","Follaje (sombra)",LEAFS,"leaf_dark","copa"), WIND(0.6)],
  {"root":{},"trunk":{"parent":"root"},"top":{"parent":"trunk","pos":["h*0.5*lean*0.25","h*0.5",0]}},
  [{"id":"trunk","bone":"trunk","shape":"frustum","from":[0,0,0],"to":["h*0.5*lean*0.25","h*0.55",0],"radius":0.05,"radius2":0.034,"material":"bark"},
   {"id":"fork_a","bone":"top","shape":"capsule","from":[0,"h*0.02",0],"to":["0.12*u","h*0.12",0.04],"radius":0.022,"material":"bark"},
   {"id":"fork_b","bone":"top","shape":"capsule","from":[0,"h*0.02",0],"to":["-0.12*u","h*0.11",-0.04],"radius":0.022,"material":"bark"},
   {"id":"pad","bone":"top","shape":"ellipsoid","pos":[0,"h*0.15",0],"size":["0.34*u",0.055,"0.3*u"],"material":"m_0"},
   {"id":"pad_b","bone":"top","shape":"ellipsoid","pos":["0.1*u","h*0.19",0.03],"size":["0.2*u",0.045,"0.18*u"],"material":"m_1"},
   {"id":"pad_c","bone":"top","shape":"ellipsoid","pos":["-0.14*u","h*0.17","-0.05"],"size":["0.16*u",0.04,"0.15*u"],"material":"m_1"}],
  {"bark":{"ramp":"bark"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"$leaf_shade"}},
  [sway("idle","gentle","0.9+wind*1.6",["top"]), sway("windy","gusty","2.2+wind*3",["top"],fps=8), shake(["top"],6), fall(85)],
  tags=["árbol","acacia","sabana"], vars={"h":"0.9*height","u":"umbrella"})

# ---------- olive
recipe("tree.olive", cat, "Olivo",
  [F("height","Altura",0.5,1.3,0.8,"tronco"), F("gnarl","Retorcido",0,1,0.6,"tronco"), F("canopy","Copa",0.6,1.5,1.0,"copa"),
   B("olives","Aceitunas",False,"fruto"), B("hollow","Tronco hueco",False,"estado"), WIND(0.5)],
  {"root":{},"trunk":{"parent":"root"},"top":{"parent":"trunk","pos":["0.08*gnarl","h*0.35",0]}},
  [{"id":"t1","bone":"trunk","shape":"frustum","from":[0,0,0],"to":["0.08*gnarl","h*0.38",0],"radius":0.075,"radius2":0.058,"material":"bark"},
   {"id":"flare","bone":"trunk","shape":"cone","from":[0,0,0],"to":[0,0.09,0],"radius":0.12,"material":"bark"},
   {"if":"hollow","id":"hole","bone":"trunk","shape":"ellipsoid","pos":[0,"h*0.15",0.065],"size":[0.03,0.06,0.02],"material":"hole","mirror":"z"},
   {"id":"fork_a","bone":"top","shape":"capsule","from":[0,0,0],"to":["0.12*gnarl+0.04","h*0.14",0.03],"radius":0.034,"material":"bark"},
   {"id":"fork_b","bone":"top","shape":"capsule","from":[0,0,0],"to":["-0.1*gnarl-0.03","h*0.15",-0.04],"radius":0.03,"material":"bark"},
   {"id":"crown","bone":"top","shape":"ellipsoid","pos":[0,"h*0.2",0],"size":["0.3*c","0.17*c","0.28*c"],"material":"m_0"},
   {"repeat":5,"as":"i","bone":"top","shape":"ellipsoid","pos":["sin(i*72+10)*0.2*c","h*0.16+0.04*(i%2)","cos(i*72+10)*0.19*c"],"size":["0.15*c","0.1*c","0.15*c"],"material":"m_{i%2}","jitter":{"pos":0.02,"size":0.15}},
   {"if":"olives","repeat":6,"as":"i","bone":"top","shape":"ellipsoid","pos":["sin(i*60+25)*0.28*c","h*0.18+0.03*(i%2)","cos(i*60+25)*0.26*c"],"size":[0.024,0.03,0.024],"material":"olive","jitter":{"pos":0.02}}],
  {"bark":{"ramp":"bark"},"m_0":{"ramp":SILVER},"m_1":{"ramp":"moss"},"olive":{"ramp":"fur_black"},"hole":{"ramp":"ink"}},
  [sway("idle","gentle","0.8+wind*1.4",["top"]), sway("windy","gusty","2+wind*3",["top"],fps=8), shake(["top"],6), fall(85)],
  tags=["árbol","olivo","mediterráneo"], vars={"h":"0.9*height","c":"canopy"})

# ---------- jungle
recipe("tree.jungle", cat, "Árbol de selva",
  [F("height","Altura",0.8,2.0,1.5,"tronco"), F("buttress","Contrafuertes",0,1.5,1,"tronco"), F("canopy","Copa",0.6,1.6,1.0,"copa"), I("vines","Lianas",0,7,4,"copa"),
   E("leaf","Follaje",LEAFS,"leaf_dark","copa"), E("leaf_shade","Follaje (sombra)",LEAFS,"leaf_green","copa"), B("flowers","Flores",False,"copa"), WIND(0.5)],
  {"root":{},"trunk":{"parent":"root"},"top":{"parent":"trunk","pos":[0,"h*0.55",0]},
   "vine_{i}":{"repeat":"vines","as":"i","parent":"top","pos":["sin(i*360/vines+20)*0.24*c","h*0.2","cos(i*360/vines+20)*0.24*c"]}},
  [{"id":"trunk","bone":"trunk","shape":"frustum","from":[0,0,0],"to":[0,"h*0.6",0],"radius":0.065,"radius2":0.042,"material":"bark"},
   {"repeat":4,"as":"i","bone":"trunk","shape":"box","pos":["sin(i*90+45)*0.07*buttress","h*0.07","cos(i*90+45)*0.07*buttress"],"size":[0.015,"h*0.13",0.075],"rot":[0,"i*90+45",0],"material":"bark"},
   {"id":"crown","bone":"top","shape":"ellipsoid","pos":[0,"h*0.2",0],"size":["0.42*c","0.2*c","0.42*c"],"material":"m_0"},
   {"repeat":6,"as":"i","bone":"top","shape":"ellipsoid","pos":["sin(i*60)*0.32*c","h*0.18+0.05*(i%2)","cos(i*60)*0.32*c"],"size":["0.22*c","0.13*c","0.22*c"],"material":"m_{i%2}","jitter":{"pos":0.02,"size":0.12}},
   {"if":"flowers","repeat":5,"as":"i","bone":"top","shape":"ellipsoid","pos":["sin(i*72+30)*0.3*c","h*0.2+0.06","cos(i*72+30)*0.3*c"],"size":[0.035,0.03,0.035],"material":"bloom","jitter":{"pos":0.03}},
   {"repeat":"vines","as":"i","bone":"vine_{i}","shape":"capsule","from":[0,0,0],"to":[0,"-0.3-0.03*(i%3)",0],"radius":0.012,"material":"m_1"}],
  {"bark":{"ramp":"bark"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"$leaf_shade"},"bloom":{"ramp":"cloth_red"}},
  [sway("idle","gentle","0.5+wind*1.1",["top","vine_*"]), sway("windy","gusty","1.8+wind*2.5",["top","vine_*"],fps=8), shake(["top","vine_*"],5), fall(85)],
  tags=["árbol","selva","tropical"], vars={"h":"0.9*height","c":"canopy"})

# ---------- mangrove
recipe("tree.mangrove", cat, "Mangle",
  [F("height","Altura",0.5,1.3,0.8,"tronco"), I("roots","Raíces aéreas",4,9,6,"tronco"), F("canopy","Copa",0.6,1.5,1.0,"copa"),
   B("water","Con agua",True,"estado"), E("leaf","Follaje",LEAFS,"leaf_green","copa"), WIND(0.5)],
  {"root":{},"trunk":{"parent":"root","pos":[0,"0.12*h",0]},"top":{"parent":"trunk","pos":[0,"h*0.28",0]}},
  [{"if":"water","id":"water","bone":"root","shape":"ellipsoid","pos":[0,0.005,0],"size":[0.34,0.018,0.34],"material":"water"},
   {"id":"trunk","bone":"trunk","shape":"frustum","from":[0,0,0],"to":[0,"h*0.3",0],"radius":0.045,"radius2":0.038,"material":"bark"},
   {"repeat":"roots","as":"i","bone":"root","shape":"capsule","from":["sin(i*360/roots)*0.05","0.13*h+0.02","cos(i*360/roots)*0.05"],"to":["sin(i*360/roots+14)*0.2","0.0","cos(i*360/roots+14)*0.2"],"radius":0.016,"material":"bark","jitter":{"pos":0.02}},
   {"id":"crown","bone":"top","shape":"ellipsoid","pos":[0,"h*0.12",0],"size":["0.28*c","0.17*c","0.28*c"],"material":"m_0"},
   {"repeat":5,"as":"i","bone":"top","shape":"ellipsoid","pos":["sin(i*72)*0.2*c","h*0.09+0.03*(i%2)","cos(i*72)*0.2*c"],"size":["0.15*c","0.1*c","0.15*c"],"material":"m_{i%2}","jitter":{"pos":0.02}}],
  {"bark":{"ramp":"wood"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"leaf_dark"},"water":{"ramp":["#2a5a6a","#3f7f8a","#63a3a8","#9ccbc4"]}},
  [sway("idle","gentle","0.7+wind*1.3",["top"]), sway("windy","gusty","2+wind*2.5",["top"],fps=8), shake(["top"],6), fall(85,"0.4*h")],
  tags=["árbol","manglar","pantano"], vars={"h":"0.9*height","c":"canopy"})

# ---------- bamboo
recipe("tree.bamboo", cat, "Bambú",
  [F("height","Altura",0.6,1.6,1.0,"tallos"), I("culms","Tallos",2,8,5,"tallos"), F("spread","Dispersión",0.5,1.8,1.3,"tallos"),
   E("stalk","Tallo",[("leaf_green","Verde"),("cloth_ochre","Amarillo"),("moss","Verde musgo"),("leaf_autumn","Dorado")],"leaf_green","tallos"),
   E("leaf","Hojas",LEAFS,"leaf_green","hojas"), WIND(0.7)],
  {"root":{},"culm_{i}":{"repeat":"culms","as":"i","parent":"root","pos":["sin(i*137)*0.1*spread","0","cos(i*137)*0.1*spread"]}},
  [{"repeat":"culms","as":"i","bone":"culm_{i}","shape":"frustum","from":[0,0,0],"to":[0,"h*(0.75+0.25*((i*7)%5)/4)",0],"radius":0.026,"radius2":0.02,"material":"stalk"},
   {"repeat":"culms","as":"i","bone":"culm_{i}","shape":"ellipsoid","pos":[0,"h*(0.75+0.25*((i*7)%5)/4)",0],"size":[0.07,0.05,0.07],"material":"leaf"},
   {"repeat":"culms","as":"i","bone":"culm_{i}","shape":"ellipsoid","pos":["0.05","h*(0.6+0.2*((i*7)%5)/4)",0.02],"size":[0.06,0.025,0.04],"rot":[0,0,20],"material":"leaf2"},
   {"if":"px>=32","repeat":"culms","as":"i","bone":"culm_{i}","shape":"cylinder","from":[0,"h*0.25",0],"to":[0,"h*0.27",0],"radius":0.03,"material":"node"},
   {"if":"px>=32","repeat":"culms","as":"i","bone":"culm_{i}","shape":"cylinder","from":[0,"h*0.5",0],"to":[0,"h*0.52",0],"radius":0.027,"material":"node"}],
  {"stalk":{"ramp":"$stalk"},"leaf":{"ramp":"$leaf"},"leaf2":{"ramp":"leaf_dark"},"node":{"ramp":"leaf_dark"}},
  [sway("idle","grass","1+wind*2",["culm_*"],power=1.2), sway("windy","gusty","3+wind*3",["culm_*"],fps=8), shake(["culm_*"],5)],
  tags=["bambú","planta","selva"], vars={"h":"0.95*height"})

# ---------- sapling
recipe("tree.sapling", cat, "Árbol joven / plántula",
  [F("growth","Crecimiento",0,1,0.6,"forma"), E("leaf","Hoja",LEAFS,"leaf_green","color"), B("stake","Tutor",False,"forma"),
   E("kind","Tipo",[("broad","Hoja ancha"),("conifer","Conífera")],"broad","forma"), WIND(0.7)],
  {"root":{},"stem":{"parent":"root"},"top":{"parent":"stem","pos":[0,"0.05+0.5*g",0]}},
  [{"id":"mound","bone":"root","shape":"ellipsoid","pos":[0,0,0],"size":[0.1,0.025,0.1],"material":"soil"},
   {"id":"stem","bone":"stem","shape":"frustum","from":[0,0,0],"to":[0,"0.06+0.5*g",0],"radius":"0.018+0.02*g","radius2":0.012,"material":"bark"},
   {"if":"growth<0.25","repeat":2,"as":"i","bone":"top","shape":"ellipsoid","pos":["(i*2-1)*0.04",0.0,0],"size":[0.05,0.015,0.03],"rot":[0,0,"(i*2-1)*-20"],"material":"m_0"},
   {"if":"growth>=0.25&&kind=='broad'","id":"crown","bone":"top","shape":"ellipsoid","pos":[0,"0.03+0.08*g",0],"size":["0.06+0.14*g","0.05+0.1*g","0.06+0.14*g"],"material":"m_0"},
   {"if":"growth>=0.25&&kind=='broad'","repeat":3,"as":"i","bone":"top","shape":"ellipsoid","pos":["sin(i*120)*(0.04+0.09*g)","0.03*(i+1)","cos(i*120)*(0.04+0.09*g)"],"size":["0.04+0.08*g","0.03+0.06*g","0.04+0.08*g"],"material":"m_1"},
   {"if":"growth>=0.25&&kind=='conifer'","repeat":3,"as":"i","bone":"top","shape":"frustum","from":[0,"0.1*g*i-0.03",0],"to":[0,"0.1*g*i+0.07*g+0.04",0],"radius":"(0.05+0.1*g)*(1-0.28*i)","radius2":"0.01","material":"m_{i%2}"},
   {"if":"stake","id":"stake","bone":"root","shape":"cylinder","from":[0.05,0,0.02],"to":[0.05,0.3,0.02],"radius":0.01,"material":"wood"}],
  {"bark":{"ramp":"bark"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"leaf_dark"},"soil":{"ramp":"dirt"},"wood":{"ramp":"wood_light"}},
  [sway("idle","gentle","1+wind*2",["top"]), {"name":"grow","animator":"stages","params":{"param":"growth","from":0,"to":1},"frames":5,"fps":2}],
  tags=["árbol","plántula","joven"], vars={"g":"growth"})

# ---------- stump
recipe("tree.stump", cat, "Tocón",
  [F("height","Altura",0.5,1.8,1.0,"forma"), F("width","Anchura",0.6,1.6,1.0,"forma"), I("roots","Raíces",0,6,4,"forma"),
   E("bark","Corteza",BARKS,"bark","color"), E("cut","Madera cortada",[("wood_light","Clara"),("wood","Oscura"),("fur_cream","Pálida")],"wood_light","color"),
   B("hollow","Hueco",False,"forma"), B("shoot","Brote",False,"forma"), B("mushroom","Hongos",False,"forma")],
  {"root":{},"s":{"parent":"root"}},
  [{"id":"body","bone":"s","shape":"frustum","from":[0,0,0],"to":[0,"0.14*height",0],"radius":"0.11*width","radius2":"0.09*width","material":"bark"},
   {"id":"cut","bone":"s","shape":"cylinder","from":[0,"0.14*height",0],"to":[0,"0.14*height+0.012",0],"radius":"0.09*width","material":"cut"},
   {"if":"px>=32","id":"ring","bone":"s","shape":"cylinder","from":[0,"0.14*height+0.012",0],"to":[0,"0.14*height+0.016",0],"radius":"0.05*width","material":"cut2"},
   {"if":"hollow","id":"hole","bone":"s","shape":"cylinder","from":[0,"0.14*height+0.008",0],"to":[0,"0.14*height+0.02",0],"radius":"0.05*width","material":"hole"},
   {"repeat":"roots","as":"i","bone":"s","shape":"capsule","from":["sin(i*360/roots+20)*0.08*width",0.015,"cos(i*360/roots+20)*0.08*width"],"to":["sin(i*360/roots+20)*0.16*width",0.0,"cos(i*360/roots+20)*0.16*width"],"radius":0.022,"material":"bark"},
   {"if":"shoot","id":"shoot","bone":"s","shape":"capsule","from":["0.05*width","0.14*height",0],"to":["0.07*width","0.14*height+0.1",0],"radius":0.01,"material":"leaf"},
   {"if":"shoot","id":"shoot_l","bone":"s","shape":"ellipsoid","pos":["0.08*width","0.14*height+0.1",0],"size":[0.035,0.015,0.025],"material":"leaf"},
   {"if":"mushroom","repeat":2,"as":"i","bone":"s","shape":"ellipsoid","pos":["(i*2-1)*0.1*width","0.05+0.04*i","0.07*width"],"size":[0.04,0.018,0.03],"material":"shelf"}],
  {"bark":{"ramp":"$bark"},"cut":{"ramp":"$cut"},"cut2":{"ramp":"wood"},"hole":{"ramp":"ink"},"leaf":{"ramp":"leaf_green"},"shelf":{"ramp":"cloth_ochre"}},
  [{"name":"idle","animator":"static"},{"name":"hit","animator":"shake","params":{"amp":2,"shift":0.01,"cycles":3,"decay":4},"frames":6,"fps":14}],
  tags=["tocón","madera","tala"])

# ---------- log
recipe("tree.log", cat, "Tronco caído",
  [F("length","Largo",0.5,1.8,1.0,"forma"), F("thick","Grosor",0.6,1.6,1.0,"forma"), E("bark","Corteza",BARKS,"bark","color"),
   E("cut","Madera cortada",[("wood_light","Clara"),("wood","Oscura")],"wood_light","color"), B("hollow","Hueco",False,"forma"),
   I("stubs","Muñones de rama",0,3,1,"forma"), B("birch","Abedul",False,"color")],
  {"root":{},"l":{"parent":"root"}},
  [{"id":"body","bone":"l","shape":"cylinder","from":["-0.16*length","0.075*thick",0],"to":["0.16*length","0.075*thick",0],"radius":"0.075*thick","material":"bark"},
   {"id":"endA","bone":"l","shape":"cylinder","from":["0.16*length","0.075*thick",0],"to":["0.16*length+0.012","0.075*thick",0],"radius":"0.068*thick","material":"cut"},
   {"if":"!hollow","id":"endB","bone":"l","shape":"cylinder","from":["-0.16*length-0.012","0.075*thick",0],"to":["-0.16*length","0.075*thick",0],"radius":"0.068*thick","material":"cut"},
   {"if":"hollow","id":"endBh","bone":"l","shape":"cylinder","from":["-0.16*length-0.012","0.075*thick",0],"to":["-0.16*length","0.075*thick",0],"radius":"0.062*thick","material":"hole"},
   {"repeat":"stubs","as":"i","bone":"l","shape":"capsule","from":["(i-1)*0.1*length","0.1*thick","0.05*thick"],"to":["(i-1)*0.1*length+0.02","0.1*thick+0.05","0.1*thick+0.03"],"radius":0.014,"material":"bark"},
   {"if":"px>=32","id":"cut_line","bone":"l","shape":"ellipsoid","pos":["0.03*length","0.145*thick",0],"size":["0.07*length",0.008,"0.04*thick"],"material":"cut"}],
  {"bark":{"ramp":"$bark"},"cut":{"ramp":"$cut"},"hole":{"ramp":"ink"}},
  [{"name":"idle","animator":"static"},{"name":"hit","animator":"shake","params":{"amp":2,"shift":0.012,"cycles":3,"decay":4},"frames":6,"fps":14},
   {"name":"break","animator":"shatter","params":{"chunks":7,"debris":18,"speed":0.9},"frames":10,"fps":12}],
  tags=["tronco","madera","leña"])

# ---------- branches pile
recipe("tree.branches", cat, "Ramas y leña",
  [I("sticks","Ramas",3,10,6,"forma"), F("spread","Extensión",0.5,1.5,1.0,"forma"), E("wood","Madera",BARKS,"bark","color"),
   B("leaves","Con hojas",False,"forma"), E("leaf","Hojas",LEAFS,"leaf_green","color")],
  {"root":{},"b":{"parent":"root"}},
  [{"repeat":"sticks","as":"i","bone":"b","shape":"capsule","from":["sin(i*137)*0.03*spread","0.02+0.015*(i%3)","cos(i*137)*0.03*spread"],
    "to":["sin(i*137)*0.2*spread+sin(i*61)*0.04","0.025+0.02*(i%3)","cos(i*137)*0.2*spread+cos(i*61)*0.04"],"radius":"0.012+0.004*(i%3)","material":"w"},
   {"repeat":"sticks","as":"i","bone":"b","shape":"capsule","from":["sin(i*137+180)*0.02","0.03","cos(i*137+180)*0.02"],
    "to":["sin(i*137+200)*0.17*spread","0.04+0.02*(i%2)","cos(i*137+200)*0.17*spread"],"radius":0.011,"material":"w2"},
   {"if":"leaves","repeat":4,"as":"i","bone":"b","shape":"ellipsoid","pos":["sin(i*90+40)*0.17*spread","0.05","cos(i*90+40)*0.17*spread"],"size":[0.05,0.015,0.035],"rot":[0,"i*90",0],"material":"leaf"}],
  {"w":{"ramp":"$wood"},"w2":{"ramp":"wood_light"},"leaf":{"ramp":"$leaf"}},
  [{"name":"idle","animator":"static"},{"name":"break","animator":"shatter","params":{"chunks":6,"debris":16,"speed":0.9},"frames":10,"fps":12}],
  tags=["ramas","leña","madera"])

# ---------- dead / burnt tree
recipe("tree.dead", cat, "Árbol muerto / quemado",
  [F("height","Altura",0.6,1.6,1.0,"tronco"), F("trunk_width","Grosor",0.6,1.8,1.0,"tronco"), I("branches","Ramas",3,8,5,"ramas"), F("twist","Retorcido",0,1,0.5,"tronco"),
   B("embers","Brasas",False,"estado"), B("snow","Nieve",False,"estado"), B("hollow","Hueco",False,"estado"), WIND(0.4)],
  {"root":{},"trunk":{"parent":"root"},"top":{"parent":"trunk","pos":["0.1*twist","h*0.38",0]}},
  [{"id":"t1","bone":"trunk","shape":"frustum","from":[0,0,0],"to":["0.1*twist","h*0.4",0],"radius":"0.07*tw","radius2":"0.05*tw","material":"bark"},
   {"id":"flare","bone":"trunk","shape":"cone","from":[0,0,0],"to":[0,0.1,0],"radius":"0.11*tw","material":"bark"},
   {"id":"t2","bone":"top","shape":"frustum","from":[0,0,0],"to":["-0.06*twist","h*0.28",0],"radius":"0.05*tw","radius2":"0.025*tw","material":"bark"},
   {"if":"hollow","id":"hole","bone":"trunk","shape":"ellipsoid","pos":[0,"h*0.14","0.065*tw"],"size":["0.03*tw","0.05*tw","0.02*tw"],"material":"hole","mirror":"z"},
   {"repeat":"branches","as":"i","bone":"top","shape":"capsule","from":[0,"h*(0.05+0.04*(i%3))",0],
    "to":["sin(i*360/branches+20)*(0.15+0.05*(i%2))","h*(0.15+0.07*(i%3))+0.03","cos(i*360/branches+20)*(0.15+0.05*(i%2))"],"radius":"0.02-0.003*(i%3)","material":"bark"},
   {"repeat":"branches","as":"i","bone":"top","shape":"capsule","from":["sin(i*360/branches+20)*0.1","h*(0.1+0.05*(i%3))","cos(i*360/branches+20)*0.1"],
    "to":["sin(i*360/branches+55)*0.2","h*(0.22+0.06*(i%3))+0.04","cos(i*360/branches+55)*0.2"],"radius":0.011,"material":"bark"},
   {"if":"embers","repeat":4,"as":"i","bone":"top","shape":"ellipsoid","pos":["sin(i*90+30)*0.09","h*(0.08+0.05*i)","cos(i*90+30)*0.09"],"size":[0.022,0.022,0.022],"material":"ember"},
   {"if":"snow","repeat":3,"as":"i","bone":"top","shape":"ellipsoid","pos":["sin(i*120+20)*0.12","h*(0.12+0.06*i)+0.04","cos(i*120+20)*0.12"],"size":[0.05,0.015,0.04],"material":"snowm"}],
  {"bark":{"ramp":DEADW},"hole":{"ramp":"ink"},"ember":{"ramp":EMBER},"snowm":{"ramp":SNOW}},
  [sway("idle","gentle","0.4+wind*0.9",["top"]), sway("windy","gusty","1.5+wind*2",["top"],fps=8),
   {"name":"smolder","animator":"flicker","params":{"bones":["top"],"amp":0.05,"lean":0.5,"shift":["ember"],"shift_thr":0.4},"frames":8,"fps":8},
   shake(["top"],5), fall(85)],
  tags=["árbol","muerto","quemado","seco"], vars={"h":"0.9*height","tw":"trunk_width"})

RECIPES["tree.burnt"] = (cat, {"extends":"tree.dead","id":"tree.burnt","label_es":"Árbol quemado","tags":["árbol","quemado","carbón"],
  "materials":{"bark":{"ramp":CHAR}},"params":[B("embers","Brasas",True,"estado")]})
