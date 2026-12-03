from lib import *
SNOW = ["#8ea0bc", "#c4d2e6", "#f2f8ff"]
THORN = ["#3a2a1c","#5e4630","#8a6c48","#b99a6c"]
DRYB = ["#4a3a22","#7a6234","#a8904c","#d0b868"]
FLW = [("cloth_red","Rojo"),("cloth_purple","Morado"),("cloth_blue","Azul"),("cloth_ochre","Amarillo"),("cloth_linen","Blanco"),("pig_pink","Rosa"),("fur_orange","Naranja"),("hair_red","Rojo cálido"),("cloth_teal","Turquesa")]
FLWH = {"cloth_red":1}
a = "arbustos"; fl = "flores"; hb = "hierbas"

# ===== arbustos
recipe("plant.bush", a, "Arbusto",
 [F("size","Tamaño",0.5,1.6,1.0,"forma"), I("blobs","Masas",3,9,5,"forma"), F("flat","Achatado",0.5,1.5,1.0,"forma"),
  E("leaf","Hoja",LEAFS,"leaf_green","color"), E("leaf_shade","Hoja (sombra)",LEAFS,"leaf_dark","color"),
  B("berries","Bayas",False,"fruto"), E("berry_color","Color de bayas",FLW,"cloth_red","fruto"),
  B("blooms","Florecido",False,"fruto"), E("bloom_color","Color de flor",FLW,"cloth_linen","fruto"),
  B("thorns","Espinoso",False,"forma"), B("snow","Nieve",False,"estado"), WIND(0.6)],
 {"root":{},"b":{"parent":"root","pos":[0,"s*0.5",0]}},
 [{"id":"core","bone":"b","shape":"ellipsoid","pos":[0,"s*0.3*flat",0],"size":["s*1.0","s*0.8*flat","s*1.0"],"material":"m_0"},
  {"repeat":"blobs","as":"i","bone":"b","shape":"ellipsoid","pos":["sin(i*360/blobs)*s*0.85","s*flat*(0.05+0.25*(i%2))","cos(i*360/blobs)*s*0.85"],
   "size":["s*0.62","s*0.5*flat","s*0.62"],"material":"m_{i%2}","jitter":{"pos":"s*0.1","size":0.15}},
  {"if":"berries","repeat":6,"as":"k","bone":"b","shape":"ellipsoid","pos":["sin(k*60+20)*s*1.0","s*flat*(0.3+0.25*(k%2))","cos(k*60+20)*s*1.0"],"size":["s*0.27","s*0.27","s*0.27"],"material":"berry","jitter":{"pos":"s*0.15"}},
  {"if":"blooms","repeat":7,"as":"k","bone":"b","shape":"ellipsoid","pos":["sin(k*51+10)*s*0.95","s*flat*(0.35+0.3*(k%3)/2)","cos(k*51+10)*s*0.95"],"size":["s*0.34","s*0.2","s*0.34"],"material":"bloom","jitter":{"pos":"s*0.15"}},
  {"if":"thorns","repeat":8,"as":"k","bone":"b","shape":"cone","from":["sin(k*45)*s*0.9","s*flat*0.4","cos(k*45)*s*0.9"],"to":["sin(k*45)*s*1.6","s*flat*(0.55+0.3*(k%2))","cos(k*45)*s*1.6"],"radius":"s*0.1","material":"thorn"},
  {"if":"snow","id":"snowc","bone":"b","shape":"ellipsoid","pos":[0,"s*0.3*flat+s*0.55*flat",0],"size":["s*0.75","s*0.2","s*0.75"],"material":"snowm"}],
 {"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"$leaf_shade"},"berry":{"ramp":"$berry_color"},"bloom":{"ramp":"$bloom_color"},"thorn":{"ramp":THORN},"snowm":{"ramp":SNOW}},
 [sway("idle","grass","1+wind*2"), sway("windy","gusty","3+wind*3",fps=8), shake(amp=5)],
 tags=["arbusto","planta"], vars={"s":"0.2*size"})

recipe("plant.hedge", a, "Seto",
 [F("length","Largo",0.6,2.0,1.0,"forma"), F("height","Altura",0.6,1.6,1.0,"forma"), B("trimmed","Podado",True,"forma"),
  E("leaf","Hoja",LEAFS,"leaf_green","color"), E("leaf_shade","Hoja (sombra)",LEAFS,"leaf_dark","color"),
  B("blooms","Florecido",False,"fruto"), E("bloom_color","Flor",FLW,"cloth_red","fruto"), B("snow","Nieve",False,"estado"), B("gap","Hueco / puerta",False,"forma"), WIND(0.4)],
 {"root":{},"b":{"parent":"root"}},
 [{"if":"trimmed&&!gap","id":"box","bone":"b","shape":"box","pos":[0,"0.09*height",0],"size":["0.17*length","0.09*height",0.075],"material":"m_0"},
  {"if":"trimmed&&gap","id":"boxl","bone":"b","shape":"box","pos":["-0.13*length","0.09*height",0],"size":["0.05*length","0.09*height",0.075],"material":"m_0","mirror":"x"},
  {"if":"trimmed&&gap","id":"arch","bone":"b","shape":"box","pos":[0,"0.15*height",0],"size":["0.09*length","0.03*height",0.07],"material":"m_1"},
  {"if":"!trimmed","repeat":"floor(length*4)+2","as":"i","bone":"b","shape":"ellipsoid","pos":["(i-(floor(length*4)+1)/2)*0.1*length*1.3","0.09*height+0.02*(i%2)","0.015*(i%2)"],"size":["0.1","0.1*height","0.085"],"material":"m_{i%2}","jitter":{"pos":0.012,"size":0.1}},
  {"if":"trimmed","id":"top","bone":"b","shape":"box","pos":[0,"0.18*height",0],"size":["0.16*length","0.008",0.065],"material":"m_1"},
  {"if":"blooms","repeat":8,"as":"i","bone":"b","shape":"ellipsoid","pos":["(i-3.5)*0.04*length","0.09*height+0.05*((i*3)%3)*height","0.08*(i%2*2-1)*0.75"],"size":[0.022,0.022,0.02],"material":"bloom"},
  {"if":"snow","id":"snowt","bone":"b","shape":"box","pos":[0,"0.19*height",0],"size":["0.16*length","0.014",0.06],"material":"snowm"}],
 {"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"$leaf_shade"},"bloom":{"ramp":"$bloom_color"},"snowm":{"ramp":SNOW}},
 [sway("idle","grass","0.5+wind*1.0"), shake(amp=3), {"name":"break","animator":"shatter","params":{"chunks":6,"debris":16,"speed":0.9},"frames":10,"fps":12}],
 tags=["seto","jardín"], fit=0.85)

recipe("plant.topiary", a, "Topiaria",
 [E("shape","Forma",[("ball","Bola"),("cone","Cono"),("tiers","Pisos"),("cube","Cubo"),("duck","Ave")],"ball","forma"),
  F("size","Tamaño",0.6,1.5,1.0,"forma"), E("leaf","Hoja",LEAFS,"leaf_green","color"), E("leaf_shade","Hoja (sombra)",LEAFS,"leaf_dark","color"),
  B("pot","Maceta",True,"forma"), B("blooms","Florecido",False,"forma")],
 {"root":{},"b":{"parent":"root"}},
 [{"if":"pot","id":"pot","bone":"b","shape":"frustum","from":[0,0,0],"to":[0,"0.09*size",0],"radius":"0.07*size","radius2":"0.09*size","material":"clay"},
  {"if":"pot","id":"rim","bone":"b","shape":"cylinder","from":[0,"0.09*size",0],"to":[0,"0.105*size",0],"radius":"0.1*size","material":"clay"},
  {"id":"trunk","bone":"b","shape":"cylinder","from":[0,"0.1*size",0],"to":[0,"0.2*size",0],"radius":0.02,"material":"bark"},
  {"if":"shape=='ball'","id":"ball","bone":"b","shape":"ellipsoid","pos":[0,"0.3*size",0],"size":["0.14*size","0.14*size","0.14*size"],"material":"m_0"},
  {"if":"shape=='cone'","id":"cone","bone":"b","shape":"cone","from":[0,"0.13*size",0],"to":[0,"0.52*size",0],"radius":"0.14*size","material":"m_0"},
  {"if":"shape=='tiers'","repeat":3,"as":"i","bone":"b","shape":"ellipsoid","pos":[0,"(0.2+0.12*i)*size",0],"size":["(0.14-0.035*i)*size","0.06*size","(0.14-0.035*i)*size"],"material":"m_{i%2}"},
  {"if":"shape=='cube'","id":"cube","bone":"b","shape":"box","pos":[0,"0.3*size",0],"size":["0.12*size","0.12*size","0.12*size"],"rot":[0,30,0],"material":"m_0"},
  {"if":"shape=='duck'","id":"body","bone":"b","shape":"ellipsoid","pos":[0,"0.26*size",0],"size":["0.15*size","0.1*size","0.1*size"],"material":"m_0"},
  {"if":"shape=='duck'","id":"neck","bone":"b","shape":"capsule","from":["0.08*size","0.28*size",0],"to":["0.13*size","0.42*size",0],"radius":"0.04*size","material":"m_1"},
  {"if":"shape=='duck'","id":"head","bone":"b","shape":"ellipsoid","pos":["0.15*size","0.44*size",0],"size":["0.06*size","0.05*size","0.05*size"],"material":"m_0"},
  {"if":"shape=='duck'","id":"tail","bone":"b","shape":"cone","from":["-0.1*size","0.27*size",0],"to":["-0.2*size","0.36*size",0],"radius":"0.04*size","material":"m_1"},
  {"if":"blooms","repeat":4,"as":"i","bone":"b","shape":"ellipsoid","pos":["sin(i*90+20)*0.12*size","(0.28+0.03*(i%2))*size","cos(i*90+20)*0.12*size"],"size":[0.025,0.025,0.025],"material":"bloom"}],
 {"clay":{"ramp":"leather"},"bark":{"ramp":"bark"},"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"$leaf_shade"},"bloom":{"ramp":"cloth_red"}},
 [sway("idle","gentle","0.4"), shake(amp=3), {"name":"break","animator":"shatter","params":{"chunks":6,"debris":16,"speed":0.9},"frames":10,"fps":12}],
 tags=["topiaria","jardín"])

recipe("plant.bramble", a, "Zarza / espinos",
 [F("size","Tamaño",0.5,1.6,1.0,"forma"), I("canes","Tallos",4,10,7,"forma"), B("berries","Moras",False,"fruto"),
  E("berry_color","Fruto",[("cloth_purple","Mora"),("cloth_red","Frambuesa"),("cloth_blue","Arándano")],"cloth_purple","fruto"),
  E("leaf","Hoja",LEAFS,"leaf_dark","color"), B("dry","Seca",False,"estado"), WIND(0.5)],
 {"root":{},"b":{"parent":"root"}},
 [{"repeat":"canes","as":"i","bone":"b","shape":"capsule","from":["sin(i*360/canes)*0.03*s","0","cos(i*360/canes)*0.03*s"],
   "to":["sin(i*360/canes+25)*0.28*s","0.13*s*(1+(i%3)*0.5)+0.02","cos(i*360/canes+25)*0.28*s"],"radius":0.014,"material":"cane"},
  {"repeat":"canes","as":"i","bone":"b","shape":"capsule","from":["sin(i*360/canes+25)*0.28*s","0.13*s*(1+(i%3)*0.5)+0.02","cos(i*360/canes+25)*0.28*s"],
   "to":["sin(i*360/canes+55)*0.4*s","0.02","cos(i*360/canes+55)*0.4*s"],"radius":0.011,"material":"cane"},
  {"if":"!dry","repeat":"canes","as":"i","bone":"b","shape":"ellipsoid","pos":["sin(i*360/canes+25)*0.26*s","0.13*s*(1+(i%3)*0.5)+0.03","cos(i*360/canes+25)*0.26*s"],"size":["0.07*s","0.04*s","0.07*s"],"material":"leaf","jitter":{"pos":0.02}},
  {"if":"!dry","repeat":"canes","as":"i","bone":"b","shape":"ellipsoid","pos":["sin(i*360/canes+45)*0.34*s","0.06*s","cos(i*360/canes+45)*0.34*s"],"size":["0.06*s","0.035*s","0.06*s"],"material":"leaf2"},
  {"if":"berries","repeat":6,"as":"i","bone":"b","shape":"ellipsoid","pos":["sin(i*60+10)*0.3*s","0.1*s+0.02*(i%3)","cos(i*60+10)*0.3*s"],"size":[0.026,0.026,0.026],"material":"berry"},
  {"repeat":"canes","as":"i","bone":"b","shape":"cone","from":["sin(i*360/canes+10)*0.15*s","0.07*s","cos(i*360/canes+10)*0.15*s"],"to":["sin(i*360/canes+10)*0.2*s","0.12*s","cos(i*360/canes+10)*0.2*s"],"radius":0.01,"material":"cane"}],
 {"cane":{"ramp":THORN},"leaf":{"ramp":"$leaf"},"leaf2":{"ramp":"leaf_green"},"berry":{"ramp":"$berry_color"}},
 [sway("idle","grass","0.8+wind*1.5"), shake(amp=4)],
 tags=["zarza","espinoso","arbusto"], vars={"s":"size*0.9"})
