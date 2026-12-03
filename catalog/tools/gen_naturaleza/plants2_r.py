from lib import *
from plants_r import SNOW, THORN, FLW
fl="flores"; hb="hierbas"
FIT = 0.5
STEM = {"stem":{"ramp":"leaf_green"},"stem2":{"ramp":"leaf_dark"}}
def mats(**k): d=dict(STEM); d.update(k); return d

# ===== daisy-like generic
recipe("plant.flower", fl, "Flor (margarita / amapola)",
 [F("height","Altura",0.5,1.6,1.0,"forma"), I("petals","Pétalos",4,12,6,"forma"), F("petal_len","Largo de pétalo",0.6,1.6,1.0,"forma"),
  E("petal_color","Color de pétalo",FLW,"cloth_red","color"), E("center_color","Centro",[("gold","Dorado"),("fur_black","Oscuro"),("cloth_ochre","Ocre")],"gold","color"),
  B("pair","Dos flores",False,"forma"), WIND(0.7)],
 {"root":{},"stem":{"parent":"root","pos":[0,"H*0.5",0]},"head":{"parent":"stem","pos":[0,"H*0.5",0]}},
 [{"id":"stem","bone":"stem","shape":"frustum","from":[0,"-H*0.5",0],"to":[0,"H*0.5",0],"radius":0.014,"radius2":0.011,"material":"stem"},
  {"id":"leaves","bone":"stem","shape":"ellipsoid","pos":[0.05,"-H*0.2",0],"size":[0.06,0.016,0.03],"rot":[0,0,25],"material":"stem","mirror":"x"},
  {"repeat":"petals","as":"i","bone":"head","shape":"ellipsoid","pos":["sin(i*360/petals)*P*0.8","0.01","cos(i*360/petals)*P*0.8"],"rot":[0,"i*360/petals",0],
   "size":["P*0.42","P*0.2","P*0.62"],"material":"petal"},
  {"id":"center","bone":"head","shape":"ellipsoid","pos":[0,0.022,0],"size":["P*0.42","P*0.3","P*0.42"],"material":"center"},
  {"if":"pair","id":"stem2","bone":"stem","shape":"capsule","from":[0,"-H*0.4",0],"to":["0.07","H*0.1",0.02],"radius":0.011,"material":"stem"},
  {"if":"pair","id":"head2","bone":"stem","shape":"ellipsoid","pos":["0.075","H*0.15",0.02],"size":["P*0.7","P*0.35","P*0.7"],"material":"petal"},
  {"if":"pair","id":"center2","bone":"stem","shape":"ellipsoid","pos":["0.075","H*0.15+0.015",0.02],"size":["P*0.3","P*0.2","P*0.3"],"material":"center"}],
 {"stem":{"ramp":"leaf_green"},"petal":{"ramp":"$petal_color"},"center":{"ramp":"$center_color"}},
 [sway("idle","grass","2+wind*3",["stem","head"])], tags=["flor","planta"], vars={"H":"0.3*height","P":"0.075*petal_len"}, fit=FIT)

recipe("flower.tulip", fl, "Tulipán",
 [F("height","Altura",0.6,1.5,1.0,"forma"), I("stems","Tallos",1,4,2,"forma"), F("open","Apertura",0,1,0.4,"forma"),
  E("color","Color",FLW,"cloth_red","color"), WIND(0.7)],
 {"root":{},"stem":{"parent":"root","pos":[0,"H*0.5",0]},"head":{"parent":"stem","pos":[0,"H*0.5",0]}},
 [{"repeat":"stems","as":"i","bone":"stem","shape":"capsule","from":["(i-(stems-1)/2)*0.03","-H*0.5","(i%2)*0.02"],"to":["(i-(stems-1)/2)*0.06","H*0.45+0.04*(i%2)","(i%2)*0.03"],"radius":0.012,"material":"stem"},
  {"repeat":"stems","as":"i","bone":"stem","shape":"ellipsoid","pos":["(i-(stems-1)/2)*0.06","H*0.5+0.04*(i%2)+0.01","(i%2)*0.03"],"size":[0.035,0.05,0.035],"material":"cup"},
  {"repeat":"stems","as":"i","bone":"stem","shape":"ellipsoid","pos":["(i-(stems-1)/2)*0.06+0.022*open","H*0.5+0.04*(i%2)+0.04","(i%2)*0.03"],"size":[0.016,0.04,0.026],"rot":[0,0,"-open*35"],"material":"cup2"},
  {"repeat":"stems","as":"i","bone":"stem","shape":"ellipsoid","pos":["(i-(stems-1)/2)*0.06-0.022*open","H*0.5+0.04*(i%2)+0.04","(i%2)*0.03"],"size":[0.016,0.04,0.026],"rot":[0,0,"open*35"],"material":"cup2"},
  {"id":"leaf","bone":"stem","shape":"ellipsoid","pos":["0.04","-H*0.15",0],"size":[0.015,"H*0.5",0.04],"rot":[0,0,-15],"material":"stem","mirror":"x"}],
 mats(cup={"ramp":"$color"},cup2={"ramp":"$color"}),
 [sway("idle","grass","2+wind*3",["stem","head"])], tags=["flor","tulipán"], vars={"H":"0.34*height"}, fit=FIT)

recipe("flower.rose", fl, "Rosa",
 [F("height","Altura",0.6,1.5,1.0,"forma"), I("blooms","Flores",1,4,2,"forma"), B("buds","Capullos",True,"forma"), E("color","Color",FLW,"cloth_red","color"), WIND(0.6)],
 {"root":{},"stem":{"parent":"root","pos":[0,"H*0.5",0]}},
 [{"id":"main","bone":"stem","shape":"capsule","from":[0,"-H*0.5",0],"to":[0,"H*0.5",0],"radius":0.014,"material":"stem"},
  {"repeat":"blooms","as":"i","bone":"stem","shape":"capsule","from":[0,"-H*0.2",0],"to":["sin(i*140)*0.07","H*0.3+0.02*i","cos(i*140)*0.07"],"radius":0.011,"material":"stem"},
  {"id":"head0","bone":"stem","shape":"ellipsoid","pos":[0,"H*0.52",0],"size":[0.05,0.045,0.05],"material":"bloom"},
  {"id":"head0b","bone":"stem","shape":"ellipsoid","pos":[0,"H*0.52+0.022",0],"size":[0.03,0.025,0.03],"material":"bloom2"},
  {"repeat":"blooms","as":"i","bone":"stem","shape":"ellipsoid","pos":["sin(i*140)*0.07","H*0.32+0.02*i","cos(i*140)*0.07"],"size":[0.04,0.036,0.04],"material":"bloom"},
  {"repeat":"blooms","as":"i","bone":"stem","shape":"ellipsoid","pos":["sin(i*140)*0.07","H*0.32+0.02*i+0.016","cos(i*140)*0.07"],"size":[0.022,0.02,0.022],"material":"bloom2"},
  {"if":"buds","id":"bud","bone":"stem","shape":"ellipsoid","pos":["-0.06","H*0.1",0.03],"size":[0.02,0.03,0.02],"material":"bloom"},
  {"id":"leaves","bone":"stem","shape":"ellipsoid","pos":["0.05","-H*0.05",0],"size":[0.055,0.015,0.035],"rot":[0,0,20],"material":"stem2","mirror":"x"},
  {"if":"px>=32","repeat":3,"as":"i","bone":"stem","shape":"cone","from":[0,"-H*0.3+H*0.2*i",0],"to":["0.025*(i%2*2-1)","-H*0.3+H*0.2*i+0.015",0.01],"radius":0.006,"material":"stem2"}],
 mats(bloom={"ramp":"$color"},bloom2={"ramp":"cloth_red"}),
 [sway("idle","grass","1.5+wind*2.5",["stem"])], tags=["flor","rosa"], vars={"H":"0.34*height"}, fit=FIT)

recipe("flower.sunflower", fl, "Girasol",
 [F("growth","Crecimiento",0,1,1.0,"forma"), F("height","Altura",0.6,1.4,1.0,"forma"), F("droop","Marchitez",0,1,0.0,"forma"),
  E("petal_color","Pétalos",[("cloth_ochre","Amarillo"),("fur_orange","Naranja"),("hair_red","Rojizo")],"cloth_ochre","color"), WIND(0.6)],
 {"root":{},"stem":{"parent":"root","pos":[0,"0.5*H",0]},"head":{"parent":"stem","pos":["0.1*droop*H","0.5*H",0],"rot":["-60*droop",0,0]}},
 [{"id":"stem","bone":"stem","shape":"capsule","from":[0,"-0.5*H",0],"to":[0,"0.5*H",0],"radius":"0.018","material":"stem"},
  {"repeat":2,"as":"i","bone":"stem","shape":"ellipsoid","pos":["(i*2-1)*0.07","-0.15*H+0.2*H*i",0],"size":[0.08,0.012,0.045],"rot":[0,0,"(i*2-1)*-22"],"material":"stem2"},
  {"if":"growth>0.35","repeat":12,"as":"i","bone":"head","shape":"ellipsoid","pos":["sin(i*30)*0.1*g2",0.0,"cos(i*30)*0.1*g2"],"rot":[0,"i*30",0],"size":["0.03*g2","0.014","0.06*g2"],"material":"petal"},
  {"if":"growth>0.35","id":"disc","bone":"head","shape":"ellipsoid","pos":[0,0.012,0],"size":["0.085*g2","0.03","0.085*g2"],"material":"disc"},
  {"if":"growth>0.35","id":"disc2","bone":"head","shape":"ellipsoid","pos":[0,0.03,0],"size":["0.05*g2","0.014","0.05*g2"],"material":"disc2"},
  {"if":"growth<=0.35","id":"bud","bone":"head","shape":"ellipsoid","pos":[0,0.02,0],"size":[0.04,0.03,0.04],"material":"stem2"}],
 mats(petal={"ramp":"$petal_color"},disc={"ramp":"wood"},disc2={"ramp":"bark"}),
 [sway("idle","grass","1+wind*2",["stem"]), {"name":"grow","animator":"stages","params":{"param":"growth","from":0,"to":1},"frames":5,"fps":2}],
 tags=["flor","girasol","cultivo"], vars={"H":"0.15+0.36*height*growth","g2":"0.4+0.6*growth"}, fit=0.85)

recipe("flower.lavender", fl, "Lavanda",
 [F("height","Altura",0.6,1.5,1.0,"forma"), I("spikes","Espigas",3,10,6,"forma"), E("color","Color",[("cloth_purple","Lavanda"),("cloth_blue","Azulada"),("cloth_linen","Blanca"),("pig_pink","Rosa")],"cloth_purple","color"), WIND(0.7)],
 {"root":{},"c":{"parent":"root"}},
 [{"repeat":"spikes","as":"i","bone":"c","shape":"capsule","from":["sin(i*137)*0.02","0.0","cos(i*137)*0.02"],"to":["sin(i*137)*0.08","H*(0.7+0.3*(i%3)/2)","cos(i*137)*0.08"],"radius":0.008,"material":"stem"},
  {"repeat":"spikes","as":"i","bone":"c","shape":"ellipsoid","pos":["sin(i*137)*0.082","H*(0.82+0.3*(i%3)/2)","cos(i*137)*0.082"],"size":[0.024,"0.09*height",0.024],"material":"spike"},
  {"repeat":"spikes","as":"i","bone":"c","shape":"ellipsoid","pos":["sin(i*137)*0.075","H*(0.62+0.3*(i%3)/2)","cos(i*137)*0.075"],"size":[0.02,"0.04*height",0.02],"material":"spike2"},
  {"id":"tuft","bone":"c","shape":"ellipsoid","pos":[0,0.02,0],"size":[0.1,0.035,0.1],"material":"stem2"}],
 mats(spike={"ramp":"$color"},spike2={"ramp":"cloth_purple"}),
 [sway("idle","grass","2+wind*3",["c"],power=1.4)], tags=["flor","lavanda","aromática"], vars={"H":"0.3*height"}, fit=FIT)

recipe("flower.lily", fl, "Lirio",
 [F("height","Altura",0.6,1.5,1.0,"forma"), I("petals","Pétalos",5,8,6,"forma"), F("flare","Apertura",0.3,1.2,0.8,"forma"), E("color","Color",FLW,"cloth_linen","color"), WIND(0.6)],
 {"root":{},"stem":{"parent":"root","pos":[0,"H*0.5",0]},"head":{"parent":"stem","pos":[0,"H*0.5",0]}},
 [{"id":"stem","bone":"stem","shape":"capsule","from":[0,"-H*0.5",0],"to":[0,"H*0.5",0],"radius":0.014,"material":"stem"},
  {"id":"leaves","bone":"stem","shape":"ellipsoid","pos":["0.04","-H*0.1",0],"size":[0.015,"H*0.5",0.03],"rot":[0,0,-18],"material":"stem","mirror":"x"},
  {"repeat":"petals","as":"i","bone":"head","shape":"ellipsoid","pos":["sin(i*360/petals)*0.04*flare","0.04","cos(i*360/petals)*0.04*flare"],"rot":["cos(i*360/petals)*40*flare",0,"-sin(i*360/petals)*40*flare"],"size":[0.022,0.065,0.022],"material":"petal"},
  {"id":"core","bone":"head","shape":"cone","from":[0,0,0],"to":[0,0.06,0],"radius":0.03,"material":"core"},
  {"repeat":3,"as":"i","bone":"head","shape":"capsule","from":[0,0.03,0],"to":["sin(i*120)*0.03",0.09,"cos(i*120)*0.03"],"radius":0.005,"material":"anther"}],
 mats(petal={"ramp":"$color"},core={"ramp":"cloth_ochre"},anther={"ramp":"hair_red"}),
 [sway("idle","grass","1.5+wind*2.5",["stem","head"])], tags=["flor","lirio"], vars={"H":"0.34*height"}, fit=FIT)

recipe("flower.orchid", fl, "Orquídea",
 [F("height","Altura",0.6,1.4,1.0,"forma"), I("blossoms","Flores",2,6,4,"forma"), E("color","Color",FLW,"cloth_purple","color"), B("pot","Maceta",False,"forma"), WIND(0.5)],
 {"root":{},"stem":{"parent":"root","pos":[0,"H*0.4",0]}},
 [{"if":"pot","id":"pot","bone":"root","shape":"frustum","from":[0,0,0],"to":[0,0.08,0],"radius":0.05,"radius2":0.065,"material":"clay"},
  {"repeat":2,"as":"i","bone":"root","shape":"ellipsoid","pos":["(i*2-1)*0.05","0.07+(pot?0.06:0)",0],"size":[0.015,0.04,0.075],"rot":[0,"(i*2-1)*50",0],"material":"stem"} if False else
  {"id":"lv","bone":"root","shape":"ellipsoid","pos":["0.05",0.04,0],"size":[0.07,0.014,0.03],"rot":[0,0,15],"material":"stem","mirror":"x"},
  {"id":"arc1","bone":"stem","shape":"capsule","from":[0,"-H*0.4",0],"to":["0.02","H*0.45",0],"radius":0.01,"material":"stem"},
  {"id":"arc2","bone":"stem","shape":"capsule","from":["0.02","H*0.45",0],"to":["0.11","H*0.4",0],"radius":0.009,"material":"stem"},
  {"repeat":"blossoms","as":"i","bone":"stem","shape":"ellipsoid","pos":["0.03+0.022*i","H*(0.46-0.05*i)",0.02],"size":[0.04,0.012,0.045],"rot":[0,"i*25",15],"material":"petal"},
  {"repeat":"blossoms","as":"i","bone":"stem","shape":"ellipsoid","pos":["0.03+0.022*i","H*(0.46-0.05*i)-0.012",0.02],"size":[0.018,0.018,0.02],"material":"lip"}],
 mats(petal={"ramp":"$color"},lip={"ramp":"cloth_ochre"},clay={"ramp":"leather"}),
 [sway("idle","grass","1.5+wind*2",["stem"])], tags=["flor","orquídea"], vars={"H":"0.34*height"}, fit=FIT)

recipe("flower.bellflower", fl, "Campanilla",
 [F("height","Altura",0.6,1.4,1.0,"forma"), I("bells","Campanas",2,5,3,"forma"), E("color","Color",FLW,"cloth_blue","color"), WIND(0.7)],
 {"root":{},"stem":{"parent":"root","pos":[0,"H*0.4",0]}},
 [{"id":"s1","bone":"stem","shape":"capsule","from":[0,"-H*0.4",0],"to":["0.03","H*0.5",0],"radius":0.01,"material":"stem"},
  {"id":"lv","bone":"stem","shape":"ellipsoid","pos":["0.04","-H*0.25",0],"size":[0.05,0.012,0.025],"rot":[0,0,20],"material":"stem2","mirror":"x"},
  {"repeat":"bells","as":"i","bone":"stem","shape":"capsule","from":["0.03","H*(0.5-0.12*i)",0],"to":["0.03+0.04*(i%2*2-1)","H*(0.5-0.12*i)-0.01",0.01],"radius":0.006,"material":"stem"},
  {"repeat":"bells","as":"i","bone":"stem","shape":"cone","from":["0.03+0.04*(i%2*2-1)","H*(0.5-0.12*i)-0.06",0.01],"to":["0.03+0.04*(i%2*2-1)","H*(0.5-0.12*i)-0.01",0.01],"radius":0.028,"material":"bell"},
  {"repeat":"bells","as":"i","bone":"stem","shape":"ellipsoid","pos":["0.03+0.04*(i%2*2-1)","H*(0.5-0.12*i)-0.065",0.01],"size":[0.03,0.01,0.03],"material":"bell2"}],
 mats(bell={"ramp":"$color"},bell2={"ramp":"$color"}),
 [sway("idle","grass","2+wind*3",["stem"])], tags=["flor","campanilla"], vars={"H":"0.34*height"}, fit=FIT)

recipe("flower.dandelion", fl, "Diente de león",
 [F("height","Altura",0.6,1.4,1.0,"forma"), B("puff","Vilano (blanco)",True,"forma"), I("heads","Flores",1,3,2,"forma"), WIND(0.8)],
 {"root":{},"stem":{"parent":"root","pos":[0,"H*0.4",0]}},
 [{"id":"rosette","bone":"root","shape":"ellipsoid","pos":[0,0.015,0],"size":[0.09,0.02,0.09],"material":"stem2"},
  {"repeat":"heads","as":"i","bone":"stem","shape":"capsule","from":["(i-0.5)*0.02","-H*0.4",0],"to":["(i-0.5)*0.1","H*(0.45+0.1*i)",0],"radius":0.009,"material":"stem"},
  {"if":"puff","repeat":"heads","as":"i","bone":"stem","shape":"ellipsoid","pos":["(i-0.5)*0.1","H*(0.5+0.1*i)",0],"size":[0.05,0.05,0.05],"material":"fluff"},
  {"if":"!puff","repeat":"heads","as":"i","bone":"stem","shape":"ellipsoid","pos":["(i-0.5)*0.1","H*(0.5+0.1*i)",0],"size":[0.045,0.025,0.045],"material":"yellow"}],
 mats(fluff={"ramp":"fur_white"},yellow={"ramp":"cloth_ochre"}),
 [sway("idle","grass","3+wind*4",["stem"],gust=0.7)], tags=["flor","diente de león"], vars={"H":"0.3*height"}, fit=FIT)

recipe("flower.bouquet", fl, "Ramillete / macizo",
 [I("heads","Flores",3,9,6,"forma"), F("height","Altura",0.6,1.4,1.0,"forma"), E("color_a","Color A",FLW,"cloth_red","color"), E("color_b","Color B",FLW,"cloth_ochre","color"),
  E("form","Tipo",[("posy","Ramillete envuelto"),("tuft","Mata silvestre"),("pot","Maceta")],"posy","forma"), WIND(0.5)],
 {"root":{},"c":{"parent":"root"}},
 [{"if":"form=='pot'","id":"pot","bone":"c","shape":"frustum","from":[0,0,0],"to":[0,0.1,0],"radius":0.065,"radius2":0.085,"material":"clay"},
  {"if":"form=='posy'","id":"wrap","bone":"c","shape":"cone","from":[0,0,0],"to":[0,0.14,0],"radius":0.01,"radius2":0.07,"material":"paper"} if False else
  {"if":"form=='posy'","id":"wrap","bone":"c","shape":"frustum","from":[0,0,0],"to":[0,0.14,0],"radius":0.012,"radius2":0.08,"material":"paper"},
  {"if":"form=='posy'","id":"ribbon","bone":"c","shape":"cylinder","from":[0,0.04,0],"to":[0,0.055,0],"radius":0.03,"material":"ribbon"},
  {"repeat":"heads","as":"i","bone":"c","shape":"capsule","from":[0,"(form=='tuft'?0.01:0.12)",0],"to":["sin(i*137)*0.09*(0.4+0.6*((i*5)%3)/2)","(form=='tuft'?0.1:0.2)+0.08*height*(0.5+0.5*((i*7)%4)/3)","cos(i*137)*0.09*(0.4+0.6*((i*5)%3)/2)"],"radius":0.008,"material":"stem"},
  {"repeat":"heads","as":"i","bone":"c","shape":"ellipsoid","pos":["sin(i*137)*0.09*(0.4+0.6*((i*5)%3)/2)","(form=='tuft'?0.1:0.2)+0.08*height*(0.5+0.5*((i*7)%4)/3)+0.01","cos(i*137)*0.09*(0.4+0.6*((i*5)%3)/2)"],"size":[0.05,0.03,0.05],"material":"a{i%2}"},
  {"repeat":"heads","as":"i","bone":"c","shape":"ellipsoid","pos":["sin(i*137)*0.09*(0.4+0.6*((i*5)%3)/2)","(form=='tuft'?0.1:0.2)+0.08*height*(0.5+0.5*((i*7)%4)/3)+0.028","cos(i*137)*0.09*(0.4+0.6*((i*5)%3)/2)"],"size":[0.02,0.012,0.02],"material":"ctr"},
  {"id":"green","bone":"c","shape":"ellipsoid","pos":[0,"(form=='tuft'?0.04:0.15)",0],"size":[0.09,0.04,0.09],"material":"stem2"}],
 mats(a0={"ramp":"$color_a"},a1={"ramp":"$color_b"},ctr={"ramp":"gold"},paper={"ramp":"cloth_linen"},ribbon={"ramp":"cloth_red"},clay={"ramp":"leather"}),
 [sway("idle","grass","1.2+wind*2.2",["c"])], tags=["flor","ramillete","macizo"], fit=FIT)

recipe("flower.bed", fl, "Macizo de flores",
 [F("length","Largo",0.6,1.6,1.0,"forma"), I("rows","Filas",1,3,2,"forma"), E("color_a","Color A",FLW,"cloth_red","color"), E("color_b","Color B",FLW,"cloth_ochre","color"),
  B("border","Borde de piedra",True,"forma"), WIND(0.5)],
 {"root":{},"c":{"parent":"root"}},
 [{"id":"soil","bone":"root","shape":"box","pos":[0,0.015,0],"size":["0.17*length","0.015","0.04*rows+0.03"],"material":"soil"},
  {"if":"border","id":"edge1","bone":"root","shape":"box","pos":[0,0.025,"0.04*rows+0.035"],"size":["0.18*length",0.025,0.015],"material":"stone","mirror":"z"},
  {"if":"border","id":"edge2","bone":"root","shape":"box","pos":["0.18*length",0.025,0],"size":[0.015,0.025,"0.04*rows+0.05"],"material":"stone","mirror":"x"},
  {"repeat":"floor(length*4)*rows","as":"i","bone":"c","shape":"capsule","from":["((i%floor(length*4))-(floor(length*4)-1)/2)*0.2*length/(floor(length*4)/4)*0.25*1.0","0.02","(floor(i/floor(length*4))-(rows-1)/2)*0.08"],
   "to":["((i%floor(length*4))-(floor(length*4)-1)/2)*0.2*length/(floor(length*4)/4)*0.25*1.0","0.08+0.02*(i%3)","(floor(i/floor(length*4))-(rows-1)/2)*0.08"],"radius":0.008,"material":"stem"},
  {"repeat":"floor(length*4)*rows","as":"i","bone":"c","shape":"ellipsoid","pos":["((i%floor(length*4))-(floor(length*4)-1)/2)*0.2*length/(floor(length*4)/4)*0.25*1.0","0.09+0.02*(i%3)","(floor(i/floor(length*4))-(rows-1)/2)*0.08"],"size":[0.04,0.03,0.04],"material":"a{i%2}"}],
 mats(a0={"ramp":"$color_a"},a1={"ramp":"$color_b"},soil={"ramp":"dirt"},stone={"ramp":"stone"}),
 [sway("idle","grass","1+wind*1.5",["c"])], tags=["flor","macizo","jardín"], fit=0.95)

# ===== hierbas
recipe("herb.grass", hb, "Hierba / pasto",
 [I("blades","Hojas",5,18,10,"forma"), F("height","Altura",0.4,2.0,1.0,"forma"), F("spread","Dispersión",0.5,1.6,1.0,"forma"),
  E("leaf","Color",LEAFS,"leaf_green","color"), B("seeds","Espigas",False,"forma"), B("flowers","Florecillas",False,"forma"), E("flower_color","Flor",FLW,"cloth_ochre","forma"), B("snow","Nieve",False,"estado"), WIND(0.8)],
 {"root":{},"g":{"parent":"root"}},
 [{"repeat":"blades","as":"i","bone":"g","shape":"cone","from":["sin(i*137)*0.04*spread",0,"cos(i*137)*0.04*spread"],"to":["sin(i*137)*0.07*spread*(1+(i%3)*0.4)","H*(0.5+0.5*((i*7)%5)/4)","cos(i*137)*0.07*spread*(1+(i%3)*0.4)"],"radius":0.016,"material":"m_{i%2}"},
  {"if":"seeds","repeat":"min(blades,6)","as":"i","bone":"g","shape":"ellipsoid","pos":["sin(i*137)*0.07*spread*(1+(i%3)*0.4)","H*(0.52+0.5*((i*7)%5)/4)","cos(i*137)*0.07*spread*(1+(i%3)*0.4)"],"size":[0.014,0.04,0.014],"material":"seed"},
  {"if":"flowers","repeat":3,"as":"i","bone":"g","shape":"ellipsoid","pos":["sin(i*120+30)*0.07","H*0.7","cos(i*120+30)*0.07"],"size":[0.025,0.02,0.025],"material":"fl"},
  {"if":"snow","id":"snowm","bone":"g","shape":"ellipsoid","pos":[0,0.015,0],"size":[0.11,0.02,0.11],"material":"snowm"}],
 {"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"leaf_dark"},"seed":{"ramp":"cloth_ochre"},"fl":{"ramp":"$flower_color"},"snowm":{"ramp":SNOW}},
 [sway("idle","grass","3+wind*4",["g"],power=1.3), sway("windy","gusty","6+wind*5",["g"],fps=8)],
 tags=["hierba","pasto"], vars={"H":"0.22*height"}, fit=0.5)

recipe("herb.reed", hb, "Junco / espadaña",
 [I("stems","Tallos",3,10,6,"forma"), F("height","Altura",0.6,1.6,1.0,"forma"), B("cattails","Espadañas",True,"forma"), B("water","Agua",False,"forma"),
  E("leaf","Color",LEAFS,"leaf_green","color"), WIND(0.8)],
 {"root":{},"r":{"parent":"root"}},
 [{"if":"water","id":"water","bone":"root","shape":"ellipsoid","pos":[0,0.004,0],"size":[0.12,0.012,0.12],"material":"water"},
  {"repeat":"stems","as":"i","bone":"r","shape":"capsule","from":["sin(i*137)*0.03",0,"cos(i*137)*0.03"],"to":["sin(i*137)*0.07","H*(0.65+0.35*((i*5)%4)/3)","cos(i*137)*0.07"],"radius":0.009,"material":"m_{i%2}"},
  {"if":"cattails","repeat":"floor(stems/2)+1","as":"i","bone":"r","shape":"capsule","from":["sin(i*137)*0.07","H*(0.6+0.35*((i*5)%4)/3)","cos(i*137)*0.07"],"to":["sin(i*137)*0.07","H*(0.78+0.35*((i*5)%4)/3)","cos(i*137)*0.07"],"radius":0.016,"material":"cat"},
  {"repeat":3,"as":"i","bone":"r","shape":"cone","from":["sin(i*120+60)*0.03",0,"cos(i*120+60)*0.03"],"to":["sin(i*120+60)*0.1","H*0.5","cos(i*120+60)*0.1"],"radius":0.016,"material":"m_1"}],
 {"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"leaf_dark"},"cat":{"ramp":"bark"},"water":{"ramp":["#2a5a6a","#3f7f8a","#63a3a8","#9ccbc4"]}},
 [sway("idle","grass","2+wind*3",["r"],power=1.3), sway("windy","gusty","5+wind*4",["r"],fps=8)],
 tags=["junco","espadaña","pantano"], vars={"H":"0.34*height"}, fit=0.72)

recipe("herb.fern", hb, "Helecho",
 [I("fronds","Frondas",4,12,7,"forma"), F("size","Tamaño",0.5,1.6,1.0,"forma"), E("leaf","Color",LEAFS,"leaf_green","color"), F("arch","Arqueo",0.2,1.0,0.6,"forma"), WIND(0.6)],
 {"root":{},"c":{"parent":"root","pos":[0,0.02,0]},"fr_{i}":{"repeat":"fronds","as":"i","parent":"c","pos":[0,0,0],"rot":[0,"i*137.5",0]}},
 [{"repeat":"fronds","as":"i","bone":"fr_{i}","shape":"capsule","from":[0,0,0],"to":[0,"0.06*s*(1-arch*0.5)+0.03","0.12*s*(0.7+0.3*(i%3)/2)"],"radius":0.008,"material":"m_0"},
  {"repeat":"fronds","as":"i","bone":"fr_{i}","shape":"capsule","from":[0,"0.06*s*(1-arch*0.5)+0.03","0.12*s*(0.7+0.3*(i%3)/2)"],"to":[0,"-0.02*arch","0.22*s*(0.7+0.3*(i%3)/2)"],"radius":0.007,"material":"m_0"},
  {"repeat":"fronds","as":"i","bone":"fr_{i}","shape":"ellipsoid","pos":[0,"0.04*s*(1-arch*0.4)","0.13*s*(0.7+0.3*(i%3)/2)"],"size":["0.05*s",0.01,"0.1*s"],"material":"m_{i%2}"},
  {"if":"px>=32","repeat":"fronds","as":"i","bone":"fr_{i}","shape":"ellipsoid","pos":[0,"-0.005","0.2*s*(0.7+0.3*(i%3)/2)"],"size":["0.035*s",0.008,"0.05*s"],"material":"m_{i%2}"}],
 {"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"leaf_dark"}},
 [sway("idle","palm","1.5+wind*2.5",["fr_*"]), sway("windy","gusty","4+wind*3",["fr_*"],fps=8)],
 tags=["helecho","bosque"], vars={"s":"size"}, fit=1.3)

recipe("herb.creeper", hb, "Enredadera / cubresuelos",
 [F("size","Tamaño",0.6,1.6,1.0,"forma"), I("tendrils","Zarcillos",3,8,5,"forma"), B("trellis","Con espaldera",False,"forma"), B("blooms","Florecida",False,"forma"),
  E("flower_color","Flor",FLW,"cloth_purple","color"), E("leaf","Hoja",LEAFS,"leaf_green","color"), WIND(0.5)],
 {"root":{},"v":{"parent":"root"}},
 [{"if":"trellis","id":"post","bone":"root","shape":"box","pos":["0.1*size","0.14",0],"size":[0.012,0.14,0.012],"material":"wood","mirror":"x"},
  {"if":"trellis","id":"bars","bone":"root","shape":"box","pos":[0,0.2,0],"size":["0.1*size",0.008,0.008],"material":"wood"},
  {"if":"trellis","id":"bars2","bone":"root","shape":"box","pos":[0,0.1,0],"size":["0.1*size",0.008,0.008],"material":"wood"},
  {"if":"trellis","repeat":"tendrils","as":"i","bone":"v","shape":"capsule","from":["(i-(tendrils-1)/2)*0.04*size",0,0],"to":["(i-(tendrils-1)/2)*0.04*size+0.02*(i%2*2-1)","0.1+0.04*(i%3)",0],"radius":0.008,"material":"m_1"},
  {"if":"!trellis","repeat":"tendrils","as":"i","bone":"v","shape":"capsule","from":["sin(i*360/tendrils)*0.03",0.01,"cos(i*360/tendrils)*0.03"],"to":["sin(i*360/tendrils+20)*0.16*size",0.012,"cos(i*360/tendrils+20)*0.16*size"],"radius":0.008,"material":"m_1"},
  {"if":"!trellis","repeat":"tendrils*2","as":"i","bone":"v","shape":"ellipsoid","pos":["sin(i*360/tendrils/2*1.0+10)*(0.06+0.04*(i%3))*size",0.015,"cos(i*360/tendrils/2*1.0+10)*(0.06+0.04*(i%3))*size"],"size":[0.05,0.012,0.04],"rot":[0,"i*47",0],"material":"m_{i%2}"},
  {"if":"trellis","repeat":"tendrils*3","as":"i","bone":"v","shape":"ellipsoid","pos":["((i%tendrils)-(tendrils-1)/2)*0.04*size+0.02*((i%2)*2-1)","0.03+0.04*(i%3)+0.03*floor(i/tendrils)","0.02"],"size":[0.04,0.025,0.015],"material":"m_{i%2}"},
  {"if":"blooms","repeat":4,"as":"i","bone":"v","shape":"ellipsoid","pos":["sin(i*90+20)*0.1*size","0.05+(trellis?0.08:0)","cos(i*90+20)*0.1*size"],"size":[0.025,0.02,0.025],"material":"fl"}],
 {"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"leaf_dark"},"fl":{"ramp":"$flower_color"},"wood":{"ramp":"wood_light"}},
 [sway("idle","grass","1+wind*1.5",["v"])], tags=["enredadera","trepadora"], fit=0.85)

recipe("herb.moss", hb, "Musgo / alfombra",
 [F("size","Tamaño",0.6,1.6,1.0,"forma"), I("mounds","Montículos",2,7,4,"forma"), E("tone","Tono",[("moss","Musgo"),("leaf_green","Verde"),("leaf_dark","Oscuro")],"moss","color"), B("mushrooms","Con setitas",False,"forma"), B("flowers","Con flores",False,"forma")],
 {"root":{},"m":{"parent":"root"}},
 [{"id":"base","bone":"m","shape":"ellipsoid","pos":[0,0.01,0],"size":["0.17*size",0.03,"0.15*size"],"material":"m_0"},
  {"repeat":"mounds","as":"i","bone":"m","shape":"ellipsoid","pos":["sin(i*137)*0.1*size",0.02,"cos(i*137)*0.09*size"],"size":["0.08*size","0.04","0.07*size"],"material":"m_{i%2}","jitter":{"pos":0.02,"size":0.2}},
  {"if":"mushrooms","repeat":3,"as":"i","bone":"m","shape":"capsule","from":["sin(i*120)*0.08",0.02,"cos(i*120)*0.08"],"to":["sin(i*120)*0.08",0.06,"cos(i*120)*0.08"],"radius":0.008,"material":"cream"},
  {"if":"mushrooms","repeat":3,"as":"i","bone":"m","shape":"ellipsoid","pos":["sin(i*120)*0.08",0.065,"cos(i*120)*0.08"],"size":[0.025,0.015,0.025],"material":"cap"},
  {"if":"flowers","repeat":4,"as":"i","bone":"m","shape":"ellipsoid","pos":["sin(i*90+40)*0.09",0.055,"cos(i*90+40)*0.08"],"size":[0.015,0.012,0.015],"material":"fl"}],
 {"m_0":{"ramp":"$tone"},"m_1":{"ramp":"moss"},"cream":{"ramp":"cloth_linen"},"cap":{"ramp":"cloth_red"},"fl":{"ramp":"cloth_linen"}},
 [{"name":"idle","animator":"static"}], tags=["musgo","suelo"], fit=1.05)

recipe("herb.leafpile", hb, "Hojas caídas",
 [I("leaves","Hojas",5,18,10,"forma"), F("spread","Dispersión",0.5,1.5,1.0,"forma"), E("c1","Color 1",LEAFS,"leaf_autumn","color"), E("c2","Color 2",LEAFS,"cloth_red","color"), B("pile","Montón",False,"forma")],
 {"root":{},"p":{"parent":"root"}},
 [{"if":"pile","id":"mound","bone":"p","shape":"ellipsoid","pos":[0,0.03,0],"size":["0.12*spread",0.05,"0.1*spread"],"material":"m_0"},
  {"repeat":"leaves","as":"i","bone":"p","shape":"ellipsoid","pos":["sin(i*137)*(0.03+0.14*((i*3)%5)/4)*spread","0.012+(pile?0.05*(1-((i*3)%5)/4):0)+0.004*(i%3)","cos(i*137)*(0.03+0.12*((i*3)%5)/4)*spread"],"size":[0.05,0.008,0.03],"rot":[0,"i*53",0],"material":"m_{i%2}"}],
 {"m_0":{"ramp":"$c1"},"m_1":{"ramp":"$c2"}},
 [{"name":"idle","animator":"static"},sway("blow","grass","3",["p"])], tags=["hojas","otoño","suelo"], fit=0.85)

recipe("herb.rosette", hb, "Mata de hojas / hierba aromática",
 [I("leaves","Hojas",5,12,8,"forma"), F("size","Tamaño",0.5,1.6,1.0,"forma"), E("leaf","Color",LEAFS,"leaf_green","color"), F("upright","Verticalidad",0,1,0.3,"forma"), B("flowers","Florecida",False,"forma"), E("flower_color","Flor",FLW,"cloth_purple","color"), WIND(0.6)],
 {"root":{},"r":{"parent":"root"}},
 [{"repeat":"leaves","as":"i","bone":"r","shape":"ellipsoid","pos":["sin(i*137.5)*0.07*size*(1-upright*0.5)","0.03+0.06*upright*size","cos(i*137.5)*0.07*size*(1-upright*0.5)"],"rot":["cos(i*137.5)*(25+55*upright)",0,"-sin(i*137.5)*(25+55*upright)"],
   "size":["0.04*size","0.012+0.03*upright","0.075*size"],"material":"m_{i%2}"},
  {"id":"heart","bone":"r","shape":"ellipsoid","pos":[0,0.03,0],"size":["0.04*size","0.03","0.04*size"],"material":"m_0"},
  {"if":"flowers","repeat":3,"as":"i","bone":"r","shape":"ellipsoid","pos":["sin(i*120)*0.03","0.11*size+0.02*i","cos(i*120)*0.03"],"size":[0.025,0.025,0.025],"material":"fl"}],
 {"m_0":{"ramp":"$leaf"},"m_1":{"ramp":"leaf_dark"},"fl":{"ramp":"$flower_color"}},
 [sway("idle","grass","1.5+wind*2.5",["r"])], tags=["hierba","hojas"], fit=0.65)
