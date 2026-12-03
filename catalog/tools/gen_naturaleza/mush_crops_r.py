from lib import *
from plants_r import SNOW, FLW
hg="hongos"; cu="cultivos"
CAPS=[("cloth_red","Rojo"),("cloth_ochre","Amarillo"),("leather","Pardo"),("fur_cream","Crema"),("cloth_purple","Morado"),("cloth_linen","Blanco"),("fur_orange","Naranja"),("pig_pink","Rosa"),("fur_grey","Gris")]
GLOW1=["#14506a","#1f8aa8","#40d0d8","#b8fff0"]
GLOW2=["#4a1a6a","#8a30b0","#d060e8","#ffc0ff"]
GLOW3=["#1a5a2a","#38a840","#80e860","#e8ffa0"]
def pulse(shift=("cap",)):
    return {"name":"pulse","animator":"pulse","params":{"bones":["m"],"amp":0.04,"freq":1,"squash":0.3,"shift":list(shift),"shift_thr":0.3},"frames":8,"fps":6}
recipe("fungi.mushroom", hg, "Seta",
 [F("size","Tamaño",0.5,1.6,1.0,"forma"), E("shape","Forma del sombrero",[("dome","Cúpula"),("flat","Plano"),("cone","Cónico"),("bell","Campana")],"dome","forma"),
  F("stem_h","Altura del pie",0.5,1.8,1.0,"forma"), F("cap_w","Ancho del sombrero",0.6,1.6,1.0,"forma"), E("cap","Sombrero",CAPS,"cloth_red","color"),
  E("stem","Pie",[("cloth_linen","Blanco"),("fur_cream","Crema"),("leather","Pardo")],"cloth_linen","color"), B("spots","Manchas",True,"color"), B("skirt","Anillo",False,"forma")],
 {"root":{},"m":{"parent":"root"}},
 [{"id":"stem","bone":"m","shape":"frustum","from":[0,0,0],"to":[0,"0.2*s*stem_h",0],"radius":"0.035*s","radius2":"0.028*s","material":"stem"},
  {"if":"skirt","id":"skirt","bone":"m","shape":"cylinder","from":[0,"0.1*s*stem_h",0],"to":[0,"0.11*s*stem_h",0],"radius":"0.05*s","material":"stem"},
  {"if":"shape=='dome'","id":"capd","bone":"m","shape":"ellipsoid","pos":[0,"0.2*s*stem_h",0],"size":["0.11*s*cap_w","0.075*s","0.11*s*cap_w"],"material":"cap"},
  {"if":"shape=='flat'","id":"capf","bone":"m","shape":"ellipsoid","pos":[0,"0.2*s*stem_h",0],"size":["0.14*s*cap_w","0.04*s","0.14*s*cap_w"],"material":"cap"},
  {"if":"shape=='cone'","id":"capc","bone":"m","shape":"cone","from":[0,"0.18*s*stem_h",0],"to":[0,"0.36*s*stem_h",0],"radius":"0.07*s*cap_w","material":"cap"},
  {"if":"shape=='bell'","id":"capb","bone":"m","shape":"frustum","from":[0,"0.15*s*stem_h",0],"to":[0,"0.27*s*stem_h",0],"radius":"0.085*s*cap_w","radius2":"0.03*s*cap_w","material":"cap"},
  {"if":"shape=='bell'","id":"capb2","bone":"m","shape":"ellipsoid","pos":[0,"0.2*s*stem_h",0],"size":["0.04*s*cap_w","0.03*s","0.04*s*cap_w"],"material":"cap"},
  {"if":"spots&&shape=='dome'","repeat":4,"as":"i","bone":"m","shape":"ellipsoid","pos":["sin(i*95+20)*0.065*s*cap_w","0.2*s*stem_h+0.06*s*(1-0.5*(i%2))","cos(i*95+20)*0.065*s*cap_w"],"size":["0.03*s","0.018*s","0.03*s"],"material":"dots"},
  {"if":"spots&&shape=='flat'","repeat":4,"as":"i","bone":"m","shape":"ellipsoid","pos":["sin(i*95+20)*0.08*s*cap_w","0.2*s*stem_h+0.035*s","cos(i*95+20)*0.08*s*cap_w"],"size":["0.032*s","0.016*s","0.032*s"],"material":"dots"},
  {"if":"spots&&shape=='cone'","repeat":3,"as":"i","bone":"m","shape":"ellipsoid","pos":["sin(i*120+20)*0.05*s*cap_w","(0.2+0.04*i)*s*stem_h","cos(i*120+20)*0.05*s*cap_w"],"size":["0.02*s","0.014*s","0.02*s"],"material":"dots"}],
 {"stem":{"ramp":"$stem"},"cap":{"ramp":"$cap"},"dots":{"ramp":"cloth_linen"}},
 [{"name":"idle","animator":"static"},{"name":"sway","animator":"sway","params":{"preset":"grass","amp":1.0,"bones":["m"]},"frames":8,"fps":6},
  {"name":"hit","animator":"shake","params":{"amp":3,"shift":0.01,"cycles":3,"decay":4},"frames":6,"fps":14}],
 tags=["seta","hongo"], vars={"s":"size"}, fit=0.5)
glow = {"extends":"fungi.mushroom","id":"fungi.mushroom_glow","label_es":"Seta luminosa","tags":["seta","brillante"],
 "params":[E("glow","Luz",[("a","Cian"),("b","Violeta"),("c","Verde")],"a","color")],
 "materials":{"cap":{"ramp":GLOW1},"dots":{"ramp":GLOW1},"stem":{"ramp":"cloth_linen"}},
 "animations":[pulse()]}
RECIPES["fungi.mushroom_glow"]=(hg,glow)
glow2 = {"extends":"fungi.mushroom_glow","id":"fungi.mushroom_glow_violet","label_es":"Seta luminosa violeta","tags":["seta","brillante"],"materials":{"cap":{"ramp":GLOW2},"dots":{"ramp":GLOW2}}}
glow3 = {"extends":"fungi.mushroom_glow","id":"fungi.mushroom_glow_green","label_es":"Seta luminosa verde","tags":["seta","brillante"],"materials":{"cap":{"ramp":GLOW3},"dots":{"ramp":GLOW3}}}
RECIPES["fungi.mushroom_glow_violet"]=(hg,glow2); RECIPES["fungi.mushroom_glow_green"]=(hg,glow3)

recipe("fungi.cluster", hg, "Grupo de setas",
 [I("count","Cantidad",2,7,4,"forma"), F("size","Tamaño",0.6,1.5,1.0,"forma"), E("cap","Sombrero",CAPS,"leather","color"), E("cap2","Sombrero 2",CAPS,"fur_cream","color"), B("spots","Manchas",False,"color")],
 {"root":{},"m":{"parent":"root"}},
 [{"repeat":"count","as":"i","bone":"m","shape":"frustum","from":["sin(i*137)*0.08*s",0,"cos(i*137)*0.08*s"],"to":["sin(i*137)*0.08*s","(0.07+0.05*((i*5)%3))*s","cos(i*137)*0.08*s"],"radius":"(0.025-0.003*(i%3))*s","radius2":"0.02*s","material":"stem"},
  {"repeat":"count","as":"i","bone":"m","shape":"ellipsoid","pos":["sin(i*137)*0.08*s","(0.075+0.05*((i*5)%3))*s","cos(i*137)*0.08*s"],"size":["(0.06+0.015*((i*5)%3))*s","(0.035+0.008*((i*5)%3))*s","(0.06+0.015*((i*5)%3))*s"],"material":"c{i%2}"},
  {"if":"spots","repeat":"count","as":"i","bone":"m","shape":"ellipsoid","pos":["sin(i*137)*0.08*s+0.012*s","(0.075+0.05*((i*5)%3))*s+0.03*s","cos(i*137)*0.08*s"],"size":["0.014*s","0.008*s","0.014*s"],"material":"dots"}],
 {"stem":{"ramp":"cloth_linen"},"c0":{"ramp":"$cap"},"c1":{"ramp":"$cap2"},"dots":{"ramp":"cloth_linen"}},
 [{"name":"idle","animator":"static"},{"name":"hit","animator":"shake","params":{"amp":3,"shift":0.01,"cycles":3,"decay":4,"bones":["m"]},"frames":6,"fps":14}],
 tags=["seta","grupo"], vars={"s":"size"}, fit=0.5)
RECIPES["fungi.cluster_glow"]=(hg,{"extends":"fungi.cluster","id":"fungi.cluster_glow","label_es":"Grupo de setas luminosas","tags":["seta","brillante"],
 "materials":{"c0":{"ramp":GLOW1},"c1":{"ramp":GLOW3},"dots":{"ramp":GLOW1}},"animations":[pulse(("c0","c1"))]})

recipe("fungi.giant", hg, "Seta gigante",
 [F("height","Altura",0.6,1.5,1.0,"forma"), F("cap_w","Ancho del sombrero",0.6,1.5,1.0,"forma"), E("cap","Sombrero",CAPS,"cloth_purple","color"), B("spots","Manchas",True,"color"), B("gills","Láminas visibles",True,"forma"), B("vines","Con enredadera",False,"forma"), WIND(0.3)],
 {"root":{},"s":{"parent":"root"},"top":{"parent":"s","pos":[0,"h*0.7",0]}},
 [{"id":"stem","bone":"s","shape":"frustum","from":[0,0,0],"to":[0,"h*0.72",0],"radius":0.07,"radius2":0.045,"material":"stem"},
  {"id":"flare","bone":"s","shape":"cone","from":[0,0,0],"to":[0,0.08,0],"radius":0.11,"material":"stem"},
  {"if":"gills","id":"gill","bone":"top","shape":"cylinder","from":[0,-0.01,0],"to":[0,0.01,0],"radius":"0.25*cap_w","material":"gill"},
  {"id":"cap","bone":"top","shape":"ellipsoid","pos":[0,"0.06",0],"size":["0.3*cap_w","0.14","0.3*cap_w"],"material":"cap"},
  {"if":"spots","repeat":6,"as":"i","bone":"top","shape":"ellipsoid","pos":["sin(i*60+15)*0.17*cap_w","0.13+0.05*(1-0.6*(i%2))","cos(i*60+15)*0.17*cap_w"],"size":[0.05,0.022,0.05],"material":"dots"},
  {"if":"vines","repeat":3,"as":"i","bone":"s","shape":"capsule","from":["sin(i*120)*0.06",0.02,"cos(i*120)*0.06"],"to":["sin(i*120+30)*0.05","h*(0.3+0.12*i)","cos(i*120+30)*0.05"],"radius":0.012,"material":"vine"}],
 {"stem":{"ramp":"cloth_linen"},"cap":{"ramp":"$cap"},"gill":{"ramp":"fur_cream"},"dots":{"ramp":"cloth_linen"},"vine":{"ramp":"leaf_green"}},
 [sway("idle","gentle","0.4+wind*1.0",["top"]), shake(["top"],3)],
 tags=["seta","gigante"], vars={"h":"0.9*height"})
RECIPES["fungi.giant_glow"]=(hg,{"extends":"fungi.giant","id":"fungi.giant_glow","label_es":"Seta gigante luminosa","tags":["seta","gigante","brillante"],
 "materials":{"cap":{"ramp":GLOW1},"dots":{"ramp":GLOW3},"gill":{"ramp":GLOW1}},
 "animations":[{"name":"pulse","animator":"pulse","params":{"bones":["top"],"amp":0.03,"freq":1,"squash":0.2,"shift":["cap","gill","dots"],"shift_thr":0.3},"frames":8,"fps":6}]})

recipe("fungi.bracket", hg, "Hongo de repisa",
 [I("shelves","Repisas",2,5,3,"forma"), F("size","Tamaño",0.6,1.5,1.0,"forma"), E("cap","Color",CAPS,"fur_orange","color"), B("log","Sobre tronco",True,"forma"), B("rings","Con borde claro",True,"color")],
 {"root":{},"l":{"parent":"root"}},
 [{"if":"log","id":"log","bone":"l","shape":"cylinder","from":[0,0.01,0],"to":[0,"0.28*size",0],"radius":0.1,"material":"bark"},
  {"if":"log","id":"top","bone":"l","shape":"cylinder","from":[0,"0.28*size",0],"to":[0,"0.28*size+0.012",0],"radius":0.085,"material":"cut"},
  {"repeat":"shelves","as":"i","bone":"l","shape":"ellipsoid","pos":["sin(i*110+25)*0.1","(0.06+0.07*i)*size","cos(i*110+25)*0.1"],"rot":[0,"i*110+25",0],"size":["0.09*size","0.022*size","0.06*size"],"material":"cap"},
  {"if":"rings","repeat":"shelves","as":"i","bone":"l","shape":"ellipsoid","pos":["sin(i*110+25)*0.13","(0.06+0.07*i)*size-0.008","cos(i*110+25)*0.13"],"rot":[0,"i*110+25",0],"size":["0.07*size","0.012*size","0.04*size"],"material":"rim"}],
 {"bark":{"ramp":"bark"},"cut":{"ramp":"wood_light"},"cap":{"ramp":"$cap"},"rim":{"ramp":"cloth_linen"}},
 [{"name":"idle","animator":"static"},{"name":"hit","animator":"shake","params":{"amp":2,"shift":0.01,"cycles":3,"decay":4},"frames":6,"fps":14}],
 tags=["hongo","repisa"], fit=0.5)

recipe("fungi.ring", hg, "Corro de hadas",
 [I("count","Setas",6,12,9,"forma"), F("radius","Radio",0.6,1.4,1.0,"forma"), E("cap","Sombrero",CAPS,"cloth_linen","color"), B("grass","Con hierba",True,"forma")],
 {"root":{},"r":{"parent":"root"}},
 [{"if":"grass","id":"mat","bone":"r","shape":"ellipsoid","pos":[0,0.004,0],"size":["0.2*radius",0.01,"0.2*radius"],"material":"turf"},
  {"repeat":"count","as":"i","bone":"r","shape":"capsule","from":["sin(i*360/count)*0.15*radius",0.0,"cos(i*360/count)*0.15*radius"],"to":["sin(i*360/count)*0.15*radius","0.04+0.015*(i%3)","cos(i*360/count)*0.15*radius"],"radius":0.012,"material":"stem"},
  {"repeat":"count","as":"i","bone":"r","shape":"ellipsoid","pos":["sin(i*360/count)*0.15*radius","0.05+0.015*(i%3)","cos(i*360/count)*0.15*radius"],"size":["0.03+0.006*(i%3)","0.02","0.03+0.006*(i%3)"],"material":"cap"}],
 {"stem":{"ramp":"cloth_linen"},"cap":{"ramp":"$cap"},"turf":{"ramp":"leaf_dark"}},
 [{"name":"idle","animator":"static"}], tags=["seta","corro","hadas"], fit=1.1)

# ================= cultivos
G = {"id":"growth","label_es":"Crecimiento","type":"float","min":0,"max":1,"step":0.01,"default":1.0,"group":"forma"}
GROW = {"name":"grow","animator":"stages","params":{"param":"growth","from":0,"to":1},"frames":5,"fps":2}
SOIL = {"id":"soil","bone":"root","shape":"ellipsoid","pos":[0,0.0,0],"size":[0.13,0.025,0.13],"material":"soil"}
SM = {"soil":{"ramp":"pants_brown"},"stem":{"ramp":"leaf_green"},"stem2":{"ramp":"leaf_dark"}}
def cm(**k): d=dict(SM); d.update(k); return d
recipe("crop.grain", cu, "Cultivo de cereal",
 [G, I("stalks","Tallos",5,14,9,"forma"), F("height","Altura",0.5,1.5,1.0,"forma"), E("grain","Espiga",[("cloth_ochre","Trigo"),("fur_cream","Cebada"),("leaf_autumn","Centeno"),("cloth_green","Verde"),("hair_blond","Avena")],"cloth_ochre","color"), B("paddy","Arrozal (agua)",False,"forma"), WIND(0.8)],
 {"root":{},"crop":{"parent":"root","pos":[0,0.02,0]}},
 [{"if":"!paddy","id":"soil","bone":"root","shape":"ellipsoid","pos":[0,0,0],"size":[0.13,0.025,0.13],"material":"soil"},
  {"if":"paddy","id":"water","bone":"root","shape":"ellipsoid","pos":[0,0.0,0],"size":[0.2,0.02,0.2],"material":"water"},
  {"repeat":"stalks","as":"i","bone":"crop","shape":"capsule","from":["sin(i*137)*0.1*(0.4+0.6*g)",0,"cos(i*137)*0.1*(0.4+0.6*g)"],"to":["sin(i*137)*0.1*(0.4+0.6*g)*1.15","0.04+0.3*g*H*(0.8+0.2*(i%3)/2)","cos(i*137)*0.1*(0.4+0.6*g)*1.15"],"radius":0.013,"material":"stem"},
  {"if":"growth>0.5","repeat":"stalks","as":"i","bone":"crop","shape":"ellipsoid","pos":["sin(i*137)*0.1*(0.4+0.6*g)*1.15","0.04+0.3*g*H*(0.8+0.2*(i%3)/2)+0.03","cos(i*137)*0.1*(0.4+0.6*g)*1.15"],"size":["0.02+0.006*ripe","0.07+0.02*ripe","0.02+0.006*ripe"],"material":"fruit"},
  {"if":"growth>0.5&&px>=32","repeat":"stalks","as":"i","bone":"crop","shape":"cone","from":["sin(i*137)*0.1*(0.4+0.6*g)*1.15","0.04+0.3*g*H*(0.8+0.2*(i%3)/2)+0.09","cos(i*137)*0.1*(0.4+0.6*g)*1.15"],"to":["sin(i*137)*0.1*(0.4+0.6*g)*1.15","0.04+0.3*g*H*(0.8+0.2*(i%3)/2)+0.14","cos(i*137)*0.1*(0.4+0.6*g)*1.15"],"radius":0.004,"material":"fruit"}],
 cm(fruit={"ramp":"$grain"},water={"ramp":["#2a5a6a","#3f7f8a","#63a3a8","#9ccbc4"]}),
 [sway("idle","grass","1+wind*2",["crop"]), GROW], tags=["cultivo","cereal"], vars={"g":"0.1+0.9*growth","H":"height","ripe":"clamp((growth-0.5)*2,0,1)"})

recipe("crop.corn", cu, "Maíz",
 [G, I("plants","Plantas",1,4,2,"forma"), E("cob","Mazorca",[("cloth_ochre","Amarillo"),("cloth_linen","Blanco"),("cloth_purple","Morado")],"cloth_ochre","color"), WIND(0.7)],
 {"root":{},"crop":{"parent":"root","pos":[0,0.02,0]}},
 [SOIL,
  {"repeat":"plants","as":"i","bone":"crop","shape":"capsule","from":["(i-(plants-1)/2)*0.1",0,"(i%2)*0.05"],"to":["(i-(plants-1)/2)*0.1","0.05+0.4*g*(0.85+0.15*(i%2))","(i%2)*0.05"],"radius":0.02,"material":"stem"},
  {"repeat":"plants*3","as":"i","bone":"crop","shape":"ellipsoid","pos":["((i%plants)-(plants-1)/2)*0.1+0.06*((i%2)*2-1)*g","0.08+0.34*g*(0.3+0.25*floor(i/plants))","((i%plants)%2)*0.05"],"rot":[0,0,"((i%2)*2-1)*-35"],"size":["0.08*g",0.012,0.03],"material":"stem2"},
  {"if":"growth>0.6","repeat":"plants","as":"i","bone":"crop","shape":"ellipsoid","pos":["(i-(plants-1)/2)*0.1+0.03","0.05+0.4*g*(0.85+0.15*(i%2))*0.6","(i%2)*0.05"],"size":[0.025,0.06,0.025],"material":"cobm"},
  {"if":"growth>0.8","repeat":"plants","as":"i","bone":"crop","shape":"capsule","from":["(i-(plants-1)/2)*0.1","0.05+0.4*g*(0.85+0.15*(i%2))","(i%2)*0.05"],"to":["(i-(plants-1)/2)*0.1","0.05+0.4*g*(0.85+0.15*(i%2))+0.05","(i%2)*0.05"],"radius":0.008,"material":"tassel"}],
 cm(cobm={"ramp":"$cob"},tassel={"ramp":"cloth_ochre"}),
 [sway("idle","grass","1+wind*2",["crop"]), GROW], tags=["cultivo","maíz"], vars={"g":"0.12+0.88*growth"}, fit=0.8)

recipe("crop.staked", cu, "Cultivo de enrame",
 [G, E("fruit","Fruto",FLW+[("cloth_green","Verde"),("leaf_dark","Verde oscuro")],"cloth_red","color"), I("fruits","Frutos",3,9,6,"forma"),
  E("kind","Tipo",[("round","Redondo (tomate)"),("pod","Vaina (judía)"),("bunch","Racimo (uva)"),("long","Alargado (pepino)")],"round","forma"), B("trellis","Con espaldera",False,"forma"), WIND(0.5)],
 {"root":{},"crop":{"parent":"root","pos":[0,0.02,0]}},
 [SOIL,
  {"if":"!trellis","id":"pole","bone":"root","shape":"cylinder","from":[0,0,0],"to":[0,0.42,0],"radius":0.012,"material":"wood"},
  {"if":"trellis","id":"post","bone":"root","shape":"cylinder","from":["0.14",0,0],"to":["0.14",0.4,0],"radius":0.012,"material":"wood","mirror":"x"},
  {"if":"trellis","repeat":2,"as":"i","bone":"root","shape":"box","pos":[0,"0.18+0.18*i",0],"size":[0.14,0.006,0.006],"material":"wood"},
  {"id":"vine","bone":"crop","shape":"capsule","from":[0,0,0],"to":["0.02*sin(g*400)","0.4*g",0],"radius":0.012,"material":"stem"},
  {"repeat":6,"as":"i","bone":"crop","shape":"ellipsoid","pos":["((i%2)*2-1)*0.045*g","0.06+0.06*i*g","0.015*(i%2)"],"size":["0.05*g",0.014,"0.03*g"],"rot":[0,0,"((i%2)*2-1)*-25"],"material":"stem2"},
  {"if":"growth>0.55&&kind=='round'","repeat":"fruits","as":"i","bone":"crop","shape":"ellipsoid","pos":["((i%2)*2-1)*0.05*g","0.05+0.055*i*g","0.03+0.012*(i%3)"],"size":[0.03,0.03,0.03],"material":"fruit"},
  {"if":"growth>0.55&&kind=='pod'","repeat":"fruits","as":"i","bone":"crop","shape":"capsule","from":["((i%2)*2-1)*0.04*g","0.08+0.05*i*g",0.02],"to":["((i%2)*2-1)*0.05*g","0.03+0.05*i*g",0.02],"radius":0.01,"material":"fruit"},
  {"if":"growth>0.55&&kind=='bunch'","repeat":"fruits","as":"i","bone":"crop","shape":"ellipsoid","pos":["((i%2)*2-1)*0.05*g","0.06+0.05*i*g","0.02*(i%3)"],"size":[0.028,0.045,0.028],"material":"fruit"},
  {"if":"growth>0.55&&kind=='long'","repeat":"fruits","as":"i","bone":"crop","shape":"capsule","from":["((i%2)*2-1)*0.05*g","0.1+0.05*i*g",0.03],"to":["((i%2)*2-1)*0.05*g","0.04+0.05*i*g",0.03],"radius":0.014,"material":"fruit"}],
 cm(fruit={"ramp":"$fruit"},wood={"ramp":"wood_light"}),
 [sway("idle","grass","0.8+wind*1.5",["crop"]), GROW], tags=["cultivo","enrame"], vars={"g":"0.15+0.85*growth"}, fit=0.8)

recipe("crop.root", cu, "Hortaliza de raíz",
 [G, E("root","Raíz",[("fur_orange","Zanahoria"),("leather","Papa"),("cloth_linen","Cebolla / ajo"),("cloth_red","Remolacha"),("cloth_purple","Rábano morado"),("pig_pink","Rábano")],"fur_orange","color"),
  E("shape","Forma",[("cone","Cónica"),("round","Redonda"),("long","Alargada")],"cone","forma"), I("tufts","Hojas",3,9,6,"forma"), F("leafy","Follaje",0.5,1.6,1.0,"forma"), WIND(0.6)],
 {"root":{},"crop":{"parent":"root","pos":[0,0.02,0]}},
 [{"id":"soil","bone":"root","shape":"ellipsoid","pos":[0,0,0],"size":[0.13,0.025,0.13],"material":"soil"},
  {"if":"growth>0.4&&shape=='cone'","id":"rc","bone":"crop","shape":"cone","from":[0,-0.03,0],"to":[0,0.03,0],"radius":"0.02+0.025*g","material":"rootm"},
  {"if":"growth>0.4&&shape=='round'","id":"rr","bone":"crop","shape":"ellipsoid","pos":[0,0.01,0],"size":["0.02+0.04*g","0.02+0.03*g","0.02+0.04*g"],"material":"rootm"},
  {"if":"growth>0.4&&shape=='long'","id":"rl","bone":"crop","shape":"capsule","from":[0,0.045,0],"to":[0,"0.0",0],"radius":"0.015+0.015*g","material":"rootm"},
  {"repeat":"tufts","as":"i","bone":"crop","shape":"capsule","from":["sin(i*137)*0.015",0.03,"cos(i*137)*0.015"],"to":["sin(i*137)*0.1*g*leafy","0.03+(0.12+0.08*(i%3))*g*leafy","cos(i*137)*0.1*g*leafy"],"radius":0.011,"material":"m_{i%2}"},
  {"repeat":"tufts","as":"i","bone":"crop","shape":"ellipsoid","pos":["sin(i*137)*0.105*g*leafy","0.03+(0.13+0.08*(i%3))*g*leafy","cos(i*137)*0.105*g*leafy"],"size":["0.035*g*leafy",0.02,"0.035*g*leafy"],"material":"m_{i%2}"}],
 cm(rootm={"ramp":"$root"},m_0={"ramp":"leaf_green"},m_1={"ramp":"leaf_dark"}),
 [sway("idle","grass","1+wind*1.8",["crop"]), GROW], tags=["cultivo","raíz","hortaliza"], vars={"g":"0.15+0.85*growth"}, fit=0.78)

recipe("crop.melon", cu, "Cucurbitácea (calabaza / sandía)",
 [G, E("fruit","Fruto",[("fur_orange","Calabaza"),("cloth_green","Sandía"),("cloth_ochre","Melón"),("leaf_dark","Calabacín")],"fur_orange","color"), F("fsize","Tamaño del fruto",0.6,1.8,1.0,"forma"),
  I("count","Frutos",1,3,1,"forma"), B("stripes","Rayas",False,"color"), B("ribs","Gajos",True,"forma"), WIND(0.4)],
 {"root":{},"crop":{"parent":"root","pos":[0,0.02,0]}},
 [{"id":"soil","bone":"root","shape":"ellipsoid","pos":[0,0,0],"size":[0.13,0.025,0.13],"material":"soil"},
  {"repeat":4,"as":"i","bone":"crop","shape":"capsule","from":[0,0.01,0],"to":["sin(i*90+30)*0.17*g",0.012,"cos(i*90+30)*0.17*g"],"radius":0.008,"material":"stem"},
  {"repeat":6,"as":"i","bone":"crop","shape":"ellipsoid","pos":["sin(i*60+15)*(0.07+0.07*(i%2))*g",0.03,"cos(i*60+15)*(0.07+0.07*(i%2))*g"],"size":["0.07*g",0.012,"0.06*g"],"rot":[0,"i*60",0],"material":"stem2"},
  {"if":"growth>0.4","repeat":"count","as":"i","bone":"crop","shape":"ellipsoid","pos":["((count>1)?(i-(count-1)/2)*0.13*fsize:0)","0.04*fsize*g2","(i%2)*0.04"],"size":["0.09*fsize*g2","0.075*fsize*g2","0.09*fsize*g2"],"material":"fruitm"},
  {"if":"growth>0.4&&ribs","repeat":"count*2","as":"i","bone":"crop","shape":"ellipsoid","pos":["((count>1)?(floor(i/2)-(count-1)/2)*0.13*fsize:0)+(i%2*2-1)*0.05*fsize*g2","0.04*fsize*g2","(floor(i/2)%2)*0.04+0.02"],"size":["0.03*fsize*g2","0.07*fsize*g2","0.06*fsize*g2"],"material":"fruit2"},
  {"if":"growth>0.4&&stripes","repeat":"count*3","as":"i","bone":"crop","shape":"ellipsoid","pos":["((count>1)?(floor(i/3)-(count-1)/2)*0.13*fsize:0)+(i%3-1)*0.03*fsize","0.075*fsize*g2","(floor(i/3)%2)*0.04+0.015"],"size":["0.012*fsize","0.01","0.06*fsize*g2"],"material":"strip"},
  {"if":"growth>0.4","repeat":"count","as":"i","bone":"crop","shape":"cylinder","from":["((count>1)?(i-(count-1)/2)*0.13*fsize:0)","0.09*fsize*g2","(i%2)*0.04"],"to":["((count>1)?(i-(count-1)/2)*0.13*fsize:0)","0.105*fsize*g2","(i%2)*0.04"],"radius":0.008,"material":"stem2"}],
 cm(fruitm={"ramp":"$fruit"},fruit2={"ramp":"$fruit"},strip={"ramp":"leaf_dark"}),
 [sway("idle","grass","0.6+wind*1.0",["crop"]), GROW], tags=["cultivo","calabaza","sandía"], vars={"g":"0.15+0.85*growth","g2":"0.4+0.6*growth"}, fit=0.78)

recipe("crop.bushfruit", cu, "Cultivo bajo con fruto",
 [G, E("fruit","Fruto",FLW+[("cloth_green","Verde")],"cloth_red","color"), I("fruits","Frutos",3,10,6,"forma"),
  E("kind","Tipo",[("berry","Baya (fresa)"),("chili","Chile colgante"),("long","Alargado (berenjena)"),("puff","Algodón / bola")],"berry","forma"), F("height","Altura",0.6,1.5,1.0,"forma"), WIND(0.6)],
 {"root":{},"crop":{"parent":"root","pos":[0,0.02,0]}},
 [SOIL,
  {"repeat":6,"as":"i","bone":"crop","shape":"ellipsoid","pos":["sin(i*60)*0.08*g","(0.05+0.04*(i%2))*g*height","cos(i*60)*0.08*g"],"size":["0.06*g","0.04*g*height","0.06*g"],"material":"m_{i%2}"},
  {"id":"core","bone":"crop","shape":"ellipsoid","pos":[0,"0.08*g*height",0],"size":["0.07*g","0.07*g*height","0.07*g"],"material":"m_0"},
  {"if":"growth>0.55&&kind=='berry'","repeat":"fruits","as":"i","bone":"crop","shape":"ellipsoid","pos":["sin(i*137)*0.1","0.025+0.012*(i%3)","cos(i*137)*0.1"],"size":[0.028,0.034,0.028],"material":"fm"},
  {"if":"growth>0.55&&kind=='chili'","repeat":"fruits","as":"i","bone":"crop","shape":"capsule","from":["sin(i*137)*0.07","0.13*height","cos(i*137)*0.07"],"to":["sin(i*137)*0.08","0.07*height","cos(i*137)*0.08"],"radius":0.014,"material":"fm"},
  {"if":"growth>0.55&&kind=='long'","repeat":"fruits","as":"i","bone":"crop","shape":"capsule","from":["sin(i*137)*0.07","0.13*height","cos(i*137)*0.07"],"to":["sin(i*137)*0.09","0.06*height","cos(i*137)*0.09"],"radius":0.022,"material":"fm"},
  {"if":"growth>0.55&&kind=='puff'","repeat":"fruits","as":"i","bone":"crop","shape":"ellipsoid","pos":["sin(i*137)*0.09","(0.08+0.04*(i%3))*height","cos(i*137)*0.09"],"size":[0.035,0.035,0.035],"material":"puff"}],
 cm(fm={"ramp":"$fruit"},puff={"ramp":"cloth_linen"},m_0={"ramp":"leaf_green"},m_1={"ramp":"leaf_dark"}),
 [sway("idle","grass","1+wind*2",["crop"]), GROW], tags=["cultivo","fruto"], vars={"g":"0.2+0.8*growth"}, fit=0.78)

recipe("crop.leafy", cu, "Hortaliza de hoja (lechuga / col)",
 [G, E("leaf","Hoja",[("leaf_green","Verde"),("cloth_green","Verde claro"),("cloth_purple","Morada"),("leaf_dark","Oscura")],"cloth_green","color"), I("leaves","Hojas",5,10,7,"forma"), B("head","Cabeza cerrada",False,"forma")],
 {"root":{},"c":{"parent":"root","pos":[0,0.02,0]}},
 [{"id":"soil","bone":"root","shape":"ellipsoid","pos":[0,0,0],"size":[0.13,0.025,0.13],"material":"soil"},
  {"repeat":"leaves","as":"i","bone":"c","shape":"ellipsoid","pos":["sin(i*137.5)*0.07*g","0.03+0.02*g","cos(i*137.5)*0.07*g"],"rot":["cos(i*137.5)*35",0,"-sin(i*137.5)*35"],"size":["0.06*g",0.014,"0.08*g"],"material":"m_{i%2}"},
  {"if":"growth>0.4","id":"heart","bone":"c","shape":"ellipsoid","pos":[0,0.04,0],"size":["0.06*g","0.05*g","0.06*g"],"material":"m_1"},
  {"if":"head&&growth>0.5","id":"ball","bone":"c","shape":"ellipsoid","pos":[0,"0.05*g+0.02",0],"size":["0.085*g","0.08*g","0.085*g"],"material":"m_0"}],
 cm(m_0={"ramp":"$leaf"},m_1={"ramp":"leaf_green"}),
 [{"name":"idle","animator":"static"}, GROW], tags=["cultivo","lechuga","col"], vars={"g":"0.2+0.8*growth"}, fit=0.65)

recipe("crop.cane", cu, "Caña / carrizo",
 [G, I("canes","Cañas",3,9,6,"forma"), F("height","Altura",0.6,1.5,1.0,"forma"), E("cane","Caña",[("leaf_green","Verde"),("cloth_ochre","Amarilla"),("cloth_purple","Morada"),("moss","Musgo")],"leaf_green","color"), WIND(0.8)],
 {"root":{},"crop":{"parent":"root","pos":[0,0.02,0]}},
 [SOIL,
  {"repeat":"canes","as":"i","bone":"crop","shape":"capsule","from":["sin(i*137)*0.09",0,"cos(i*137)*0.09"],"to":["sin(i*137)*0.1","0.06+0.4*g*height*(0.75+0.25*((i*5)%3)/2)","cos(i*137)*0.1"],"radius":0.016,"material":"cane"},
  {"if":"px>=32","repeat":"canes*3","as":"i","bone":"crop","shape":"cylinder","from":["sin((i%canes)*137)*0.092","0.06+0.4*g*height*0.2*(floor(i/canes)+1)","cos((i%canes)*137)*0.092"],"to":["sin((i%canes)*137)*0.092","0.07+0.4*g*height*0.2*(floor(i/canes)+1)","cos((i%canes)*137)*0.092"],"radius":0.019,"material":"stem2"},
  {"repeat":"canes","as":"i","bone":"crop","shape":"ellipsoid","pos":["sin(i*137)*0.1+0.03","0.06+0.4*g*height*(0.75+0.25*((i*5)%3)/2)","cos(i*137)*0.1"],"size":[0.07,0.012,0.025],"rot":[0,0,25],"material":"stem"},
  {"repeat":"canes","as":"i","bone":"crop","shape":"ellipsoid","pos":["sin(i*137)*0.1-0.03","0.04+0.4*g*height*(0.75+0.25*((i*5)%3)/2)","cos(i*137)*0.1"],"size":[0.07,0.012,0.025],"rot":[0,0,-25],"material":"stem2"}],
 cm(cane={"ramp":"$cane"}),
 [sway("idle","grass","1.2+wind*2.2",["crop"],power=1.3), GROW], tags=["cultivo","caña"], vars={"g":"0.15+0.85*growth"}, fit=0.8)

recipe("crop.plot", cu, "Bancal / surcos",
 [G, I("rows","Surcos",2,4,3,"forma"), E("crop","Brote",[("leaf_green","Verde"),("cloth_green","Verde claro"),("leaf_autumn","Rojizo")],"leaf_green","color"), B("watered","Regado",False,"estado"), B("fence","Con valla",False,"forma")],
 {"root":{},"p":{"parent":"root"}},
 [{"id":"bed","bone":"p","shape":"box","pos":[0,0.015,0],"size":[0.19,0.015,0.17],"material":"soil"},
  {"repeat":"rows","as":"i","bone":"p","shape":"box","pos":[0,0.035,"(i-(rows-1)/2)*0.11"],"size":[0.17,0.012,0.022],"material":"ridge"},
  {"if":"growth>0.15","repeat":"rows*4","as":"i","bone":"p","shape":"capsule","from":["((i%4)-1.5)*0.09",0.04,"(floor(i/4)-(rows-1)/2)*0.11"],"to":["((i%4)-1.5)*0.09","0.045+0.1*growth","(floor(i/4)-(rows-1)/2)*0.11"],"radius":0.009,"material":"sp"},
  {"if":"growth>0.3","repeat":"rows*4","as":"i","bone":"p","shape":"ellipsoid","pos":["((i%4)-1.5)*0.09","0.05+0.1*growth","(floor(i/4)-(rows-1)/2)*0.11"],"size":["0.03*growth+0.01",0.012,"0.025*growth+0.01"],"material":"sp"},
  {"if":"fence","id":"rail","bone":"p","shape":"box","pos":[0,0.07,"-0.19"],"size":[0.19,0.01,0.008],"material":"wood"},
  {"if":"fence","id":"post","bone":"p","shape":"box","pos":["0.19",0.06,"-0.19"],"size":[0.012,0.06,0.012],"material":"wood","mirror":"x"}],
 {"soil":{"ramp":"pants_brown"},"ridge":{"ramp":"dirt"},"sp":{"ramp":"$crop"},"wood":{"ramp":"wood_light"}},
 [{"name":"idle","animator":"static"}, GROW], tags=["cultivo","bancal","surco"], fit=0.86)
