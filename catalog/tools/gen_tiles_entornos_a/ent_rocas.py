from common import *
e = mk("t_rock_")
STAGES = [("0", 0.0, "intacto"), ("1", 0.35, "agrietado"), ("2", 0.7, "muy agrietado"), ("3", 1.0, "a punto de romper")]
def build():
    b = []
    def stages(key, label, recipe, tags, base):
        for s, c, lab in STAGES:
            p = dict(base)
            if c: p["cracks"] = c
            b.append(e("%s_s%s" % (key, s), "%s (%s)" % (label, lab), recipe, tags + ["etapa" + s], p))
    stones = {"ramp":"wall_stone","cells":2,"jitter":0.3,"bevel":0.25,"dome":0.5,"gap_ramp":"wall_dark"}
    stages("stone", "Bloque de piedra", "blkx.slabs", ["bloque","piedra","rompible"], stones)
    stages("hard", "Piedra dura", "blkx.slabs", ["bloque","piedra dura","rompible"], {"ramp":"slate","cells":2,"jitter":0.2,"bevel":0.3,"dome":0.6,"gap_ramp":"shadow","mortar":0.07})
    stages("dirt", "Tierra compacta", "blkx.dirt", ["bloque","tierra","rompible"], {"ramp":"earth","pebbles":6,"mottle":0.5})
    stages("ice", "Bloque de hielo", "blkx.ice", ["bloque","hielo","rompible"], {"fissures":0.2})
    stages("crystal", "Bloque de cristal", "blkx.tiles", ["bloque","cristal","rompible"], {"pattern":"plain","n":2,"ramp":"glass","ramp2":"glass","bevel":0.3,"grout":0.02,"gap_ramp":"ice"})
    stages("sandstone", "Bloque de arenisca", "blkx.slabs", ["bloque","arenisca","rompible"], {"ramp":"sandstone","cells":2,"jitter":0.25,"bevel":0.25,"dome":0.4,"gap_ramp":"earth"})
    ores = [
     ("gold", "Mena de oro", "gold", "slate"), ("iron", "Mena de hierro", "flag", "cave_rock"), ("ice", "Mena de cristal azul", "ice", "slate"),
     ("copper", "Mena de cobre", "bronze", "slate"), ("lava", "Mena de fuego", "lava", "cave_rock"), ("emerald", "Mena verde", "grass", "slate"),
     ("coal", "Veta de carbón", "wall_dark", "wall_stone"), ("silver", "Mena de plata", "metal", "slate"), ("ruby", "Mena de rubí", "brick", "slate"),
    ]
    for k, lab, r, g in ores:
        b.append(e("ore_" + k, lab, "blkx.gravel", ["mena","bloque","mineral","rompible"], {"ramp":r,"cells":5,"gap_ramp":g,"mortar":0.05}, {"cells":[4,6]}))
    b.append(e("ore_gold_cracked", "Mena de oro agrietada", "blkx.gravel", ["mena","bloque","etapa2"], {"ramp":"gold","cells":5,"gap_ramp":"slate","mortar":0.05,"cracks":0.8}))
    b.append(e("ore_iron_cracked", "Mena de hierro agrietada", "blkx.gravel", ["mena","bloque","etapa2"], {"ramp":"flag","cells":5,"gap_ramp":"cave_rock","mortar":0.05,"cracks":0.8}))
    b.append(e("scoria", "Escoria volcánica", "blkx.gravel", ["bloque","volcán"], {"ramp":"slate","cells":6,"gap_ramp":"lava_crust","mortar":0.04}))
    b.append(e("obsidian", "Obsidiana", "blkx.tiles", ["bloque","volcán","oscuro"], {"pattern":"plain","n":2,"ramp":"marble_dark","ramp2":"marble_dark","bevel":0.35,"grout":0.02,"gap_ramp":"shadow"}))
    r = [
     e("boulder_big", "Roca grande", "rockx.boulder", ["roca","cueva","grande"], {"size":0.95,"lumps":1,"ramp":"stone"}, {"rough":[0.3,0.7]}),
     e("boulder_cave", "Roca grande de cueva", "rockx.boulder", ["roca","cueva","grande"], {"size":0.95,"lumps":3,"ramp":"cave_rock"}),
     e("boulder_slate", "Peñasco de pizarra", "rockx.boulder", ["roca","cueva","oscuro"], {"size":0.9,"lumps":2,"ramp":"slate","rough":0.8}),
     e("boulder_sand", "Roca de arenisca", "rockx.boulder", ["roca","desierto","cañón"], {"size":0.9,"lumps":2,"ramp":"sandstone"}),
     e("boulder_ice", "Bloque de hielo suelto", "rockx.boulder", ["roca","hielo","tundra"], {"size":0.9,"lumps":1,"ramp":"ice"}),
     e("boulder_mossy", "Roca musgosa", "rockx.boulder", ["roca","bosque","musgo"], {"size":0.85,"lumps":2,"ramp":"moss"}),
     e("boulder_dark", "Roca volcánica", "rockx.boulder", ["roca","volcán"], {"size":0.9,"lumps":2,"ramp":"lava_crust"}),
     e("boulder_small", "Roca pequeña", "rockx.boulder", ["roca","decoración"], {"size":0.5,"lumps":1,"ramp":"stone"}, {"size":[0.4,0.6]}),
     e("boulder_pair", "Par de rocas", "rockx.boulder", ["roca","decoración"], {"size":0.55,"lumps":2,"ramp":"wall_stone"}),
     e("boulder_cluster", "Montón de rocas grandes", "rockx.boulder", ["roca","grande"], {"size":0.9,"lumps":5,"ramp":"stone","rough":0.7}),
     e("boulder_gold", "Pepita de oro", "rockx.boulder", ["roca","mena","oro"], {"size":0.7,"lumps":3,"ramp":"gold"}),
     e("boulder_crystal", "Cristales en roca", "rockx.boulder", ["roca","cristal"], {"size":0.8,"lumps":3,"ramp":"glass"}),
     e("rubble_stone", "Escombros de piedra", "rockx.rubble", ["escombros","derrumbe","piedra"], {"count":10,"size":0.5}),
     e("rubble_fine", "Gravilla de derrumbe", "rockx.rubble", ["escombros","derrumbe"], {"count":16,"size":0.35}),
     e("rubble_brick", "Escombros de ladrillo", "rockx.rubble", ["escombros","ladrillo","ruinas"], {"count":6,"size":0.3,"ramp":"brick"}),
     e("rubble_cave", "Derrumbe de cueva", "rockx.rubble", ["escombros","derrumbe","cueva"], {"count":24,"size":0.25,"ramp":"cave_rock"}),
     e("rubble_sand", "Derrumbe de arenisca", "rockx.rubble", ["escombros","derrumbe","desierto"], {"count":12,"size":0.6,"ramp":"sandstone"}),
     e("rubble_marble", "Escombros de mármol", "rockx.rubble", ["escombros","ruinas","templo"], {"count":4,"size":0.4,"ramp":"cream"}),
     e("rubble_ice", "Hielo roto", "rockx.rubble", ["escombros","hielo"], {"count":8,"size":0.35,"ramp":"ice"}),
     e("rubble_slate", "Derrumbe de pizarra", "rockx.rubble", ["escombros","derrumbe","oscuro"], {"count":14,"size":0.45,"ramp":"slate"}),
     e("rubble_big", "Gran derrumbe", "rockx.rubble", ["escombros","derrumbe"], {"count":30,"size":0.6,"ramp":"wall_stone"}),
     e("rubble_gold", "Escombros con mineral", "rockx.rubble", ["escombros","mena"], {"count":6,"size":0.3,"ramp":"gold"}),
    ]
    return {"rocas/bloques_rompibles.json": b, "rocas/rocas_escombros.json": r}
