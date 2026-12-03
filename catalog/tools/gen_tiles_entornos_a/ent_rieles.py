from common import *
e = mk("t_rail_")
R = "railx.track"
def build():
    v = [
     e("mine_wood", "Vía de mina con traviesas de madera", R, ["vía","mina","madera"], {"ramp":"iron","sleeper_ramp":"wood","sleepers":5,"gauge":0.4}),
     e("mine_wood_dark", "Vía de mina oscura", R, ["vía","mina","oscuro"], {"ramp":"metal","sleeper_ramp":"bark","sleepers":5,"gauge":0.4,"bed":1,"bed_ramp":"cave_rock"}),
     e("mine_iron", "Vía de mina con traviesas de hierro", R, ["vía","mina","hierro"], {"ramp":"metal","sleeper_ramp":"iron","sleepers":6,"gauge":0.4}),
     e("mine_bed_gravel", "Vía de mina sobre grava", R, ["vía","mina","grava"], {"ramp":"iron","sleeper_ramp":"wood","sleepers":4,"gauge":0.45,"bed":1,"bed_ramp":"gravel"}),
     e("mine_narrow", "Vía estrecha de vagoneta", R, ["vía","mina","estrecha"], {"ramp":"metal","sleeper_ramp":"wood_light","sleepers":6,"gauge":0.3}),
     e("mine_rusty", "Vía de mina oxidada", R, ["vía","mina","oxidado"], {"ramp":"brick_brown","sleeper_ramp":"bark","sleepers":5,"gauge":0.4,"dirt":0.5}),
     e("mine_broken", "Vía de mina rota", R, ["vía","mina","ruinas"], {"ramp":"bronze","sleeper_ramp":"bark","sleepers":4,"gauge":0.4,"cracks":0.9,"dirt":0.6}),
     e("train_ballast", "Vía de tren con balasto", R, ["vía","tren","balasto"], {"ramp":"metal","sleeper_ramp":"wood","sleepers":4,"gauge":0.55,"bed":1,"bed_ramp":"gravel"}),
     e("train_ballast_dark", "Vía de tren con balasto oscuro", R, ["vía","tren","balasto"], {"ramp":"metal","sleeper_ramp":"bark","sleepers":4,"gauge":0.55,"bed":1,"bed_ramp":"slate"}),
     e("train_concrete", "Vía moderna con durmientes de hormigón", R, ["vía","tren","moderno"], {"ramp":"metal","sleeper_ramp":"concrete","sleepers":5,"gauge":0.55,"bed":1,"bed_ramp":"gravel"}),
     e("train_wide", "Vía ancha de tren", R, ["vía","tren","ancha"], {"ramp":"iron","sleeper_ramp":"wood","sleepers":4,"gauge":0.75,"bed":1,"bed_ramp":"gravel"}),
     e("train_bare", "Vía de tren sin balasto", R, ["vía","tren"], {"ramp":"iron","sleeper_ramp":"wood","sleepers":4,"gauge":0.55}),
     e("train_snow", "Vía nevada", R, ["vía","tren","nieve"], {"ramp":"metal","sleeper_ramp":"bark","sleepers":4,"gauge":0.55,"bed":1,"bed_ramp":"snow"}),
     e("train_desert", "Vía sobre arena", R, ["vía","tren","desierto"], {"ramp":"iron","sleeper_ramp":"wood_light","sleepers":4,"gauge":0.55,"bed":1,"bed_ramp":"sand"}),
     e("train_overgrown", "Vía entre hierba", R, ["vía","tren","abandonado"], {"ramp":"brick_brown","sleeper_ramp":"moss","sleepers":4,"gauge":0.55,"bed":1,"bed_ramp":"grass_dark"}),
     e("train_rusty", "Vía de tren oxidada", R, ["vía","tren","oxidado"], {"ramp":"brick_brown","sleeper_ramp":"bark","sleepers":4,"gauge":0.55,"bed":1,"bed_ramp":"earth","dirt":0.4}),
     e("train_broken", "Vía de tren rota", R, ["vía","tren","ruinas"], {"ramp":"bronze","sleeper_ramp":"bark","sleepers":4,"gauge":0.55,"bed":1,"bed_ramp":"gravel","cracks":0.9,"dirt":0.5}),
     e("tram_cobble", "Tranvía empotrado en adoquín", R, ["vía","tranvía","ciudad"], {"ramp":"metal","sleeper_ramp":"cobble","sleepers":3,"gauge":0.6,"bed":1,"bed_ramp":"cobble"}),
     e("tram_asphalt", "Tranvía empotrado en asfalto", R, ["vía","tranvía","moderno"], {"ramp":"metal","sleeper_ramp":"asphalt","sleepers":3,"gauge":0.6,"bed":1,"bed_ramp":"asphalt"}),
     e("tram_concrete", "Tranvía en losa de hormigón", R, ["vía","tranvía","moderno"], {"ramp":"iron","sleeper_ramp":"concrete","sleepers":3,"gauge":0.6,"bed":1,"bed_ramp":"concrete"}),
     e("tram_old", "Tranvía antiguo en piedra", R, ["vía","tranvía","antiguo"], {"ramp":"bronze","sleeper_ramp":"flag","sleepers":3,"gauge":0.6,"bed":1,"bed_ramp":"flag"}),
     e("factory_rail", "Vía de fábrica sobre hormigón", R, ["vía","fábrica","industrial"], {"ramp":"iron","sleeper_ramp":"iron","sleepers":5,"gauge":0.5,"bed":1,"bed_ramp":"concrete"}),
    ]
    return {"rieles/vias_variadas.json": v}
