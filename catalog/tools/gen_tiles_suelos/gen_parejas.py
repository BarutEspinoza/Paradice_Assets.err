#!/usr/bin/env python3
"""Parejas/transiciones t_pair_ (autotile A sobre B). Usa los ids de gen_suelos.py. Uso: python3 gen_parejas.py"""
import json, os
import gen_suelos as G
G.write()
ids = {e["id"] for l in G.FINAL.values() for e in l}
ids |= {"suelo.cesped_florido", "suelo.tierra_rodadas"}
OUT = os.path.join(G.OUT, "parejas")
os.makedirs(OUT, exist_ok=True)
FILES = {}
def P(file, slug, label, a, b, style, trim=None, trim2=None, tags=(), mode=None):
    a = a if "." in a else "t_flo_" + a if not a.startswith("t_") else a
    b = b if b == "none" or "." in b or b.startswith("t_") else "t_flo_" + b
    for x in (a, b):
        assert x == "none" or x in ids, x
    e = {"id": "t_pair_" + slug, "label_es": label, "pair": [a, b], "style": style, "tags": ["transición"] + list(tags)}
    if trim: e["trim_ramp"] = trim
    if trim2: e["trim2_ramp"] = trim2
    if mode: e["mode"] = mode
    FILES.setdefault(file, []).append(e)
def L(x): return x if x.startswith("t_") else "t_liq_" + x
T = "terrenos"
P(T, "pasto_tierra_seca", "Pasto sobre tierra seca", "pasto_medio", "tierra_seca", "grass", "grass", tags=["hierba", "tierra"])
P(T, "pasto_seco_tierra_seca", "Pasto seco sobre tierra", "pasto_seco", "tierra_seca", "grass", "grass_dry", tags=["hierba", "seca"])
P(T, "pasto_arena", "Pasto sobre arena", "pasto_medio", "arena_playa", "grass", "grass", tags=["hierba", "arena"])
P(T, "pasto_seco_arena_desierto", "Pasto seco sobre arena de desierto", "pasto_seco", "arena_desierto", "grass", "grass_dry", tags=["sabana", "arena"])
P(T, "pasto_pantano_barro", "Pasto de pantano sobre barro", "pasto_pantano", "barro", "grass", "grass_swamp", tags=["pantano", "barro"])
P(T, "pasto_grava", "Pasto sobre grava", "pasto_corto", "grava_media", "grass", "grass", tags=["hierba", "grava"])
P(T, "pasto_alto_tierra_humeda", "Pasto alto sobre tierra húmeda", "pasto_alto", "tierra_humeda", "grass", "grass_dark", tags=["hierba", "húmeda"])
P(T, "pasto_oscuro_hojarasca", "Pasto oscuro sobre hojarasca", "pasto_oscuro", "hojarasca_otono", "grass", "grass_dark", tags=["bosque", "hojas"])
P(T, "pasto_montana_roca", "Pasto de montaña sobre roca", "pasto_montana", "roca_desnuda", "grass", "grass", tags=["montaña", "roca"])
P(T, "pasto_trebol_tierra", "Tréboles sobre tierra", "pasto_trebol", "tierra_comun", "grass", "grass", tags=["hierba", "tréboles"])
P(T, "pasto_quemado_ceniza", "Pasto quemado sobre ceniza", "pasto_quemado", "ceniza", "grass", "grass_dry", tags=["quemado", "ceniza"])
P(T, "ceniza_pasto", "Ceniza sobre pasto", "ceniza", "pasto_medio", "grass", "gravel", tags=["quemado", "ceniza"])
P(T, "nieve_pasto", "Nieve sobre pasto", "nieve_fresca", "pasto_medio", "grass", "snow", tags=["nieve", "hierba"])
P(T, "nieve_tierra", "Nieve sobre tierra", "nieve_fresca", "tierra_comun", "grass", "snow", tags=["nieve", "tierra"])
P(T, "nieve_roca", "Nieve sobre roca", "nieve_fresca", "roca_desnuda", "grass", "snow", tags=["nieve", "roca"])
P(T, "nieve_pisada_fresca", "Nieve pisada sobre nieve fresca", "nieve_pisada", "nieve_fresca", "shadow", None, "snow", tags=["nieve", "camino"])
P(T, "nieve_hielo", "Nieve sobre hielo", "nieve_fresca", "hielo_liso", "shadow", None, "ice", tags=["nieve", "hielo"])
P(T, "hielo_nieve", "Hielo sobre nieve", "hielo_liso", "nieve_fresca", "rim", "ice", "shadow", tags=["hielo", "nieve"])
P(T, "tierra_barro", "Tierra sobre barro", "tierra_comun", "barro", "grass", "earth", tags=["tierra", "barro"])
P(T, "barro_tierra_humeda", "Barro sobre tierra húmeda", "barro", "tierra_humeda", "grass", "mud", tags=["barro", "tierra"])
P(T, "tierra_arena", "Tierra sobre arena", "tierra_comun", "arena_playa", "grass", "earth", tags=["tierra", "arena"])
P(T, "grava_tierra", "Grava sobre tierra", "grava_media", "tierra_comun", "grass", "gravel", tags=["grava", "camino"])
P(T, "arena_dunas_desierto", "Dunas sobre arena", "arena_dunas_ondas", "arena_desierto", "shadow", None, "sandstone", tags=["desierto", "dunas"])
P(T, "arena_humeda_playa", "Arena húmeda sobre arena seca", "arena_humeda", "arena_playa", "shadow", None, "sandstone", tags=["playa", "orilla"])
P(T, "musgo_roca", "Musgo sobre roca", "musgo_denso", "roca_desnuda", "grass", "moss", tags=["musgo", "roca"])
P(T, "hojarasca_pasto", "Hojarasca sobre pasto", "hojarasca_otono", "pasto_medio", "grass", "leaf_autumn", tags=["hojas", "otoño"])
P(T, "selva_pasto_tropical", "Suelo de selva sobre pasto tropical", "suelo_selva", "pasto_tropical", "grass", "leaf_dark", tags=["selva"])
P(T, "pasto_corrupto_pasto", "Pasto corrupto sobre pasto", "pasto_corrupto", "pasto_medio", "grass", "grass_dark", tags=["corrupto", "mágico"])
P(T, "arada_pasto", "Tierra arada sobre pasto", "farm:arada_h", "pasto_medio", "grass", "earth", tags=["cultivo", "granja"]) if False else None

C = "construidos"
P(C, "empedrado_tierra", "Empedrado sobre tierra", "adoquin_comun", "tierra_comun", "curb", "cobble", tags=["empedrado", "camino"])
P(C, "empedrado_pasto", "Empedrado sobre pasto", "adoquin_comun", "pasto_medio", "curb", "cobble", tags=["empedrado", "hierba"])
P(C, "adoquin_regular_pisada", "Adoquín regular sobre tierra pisada", "adoquin_regular", "tierra_pisada", "curb", "flag", tags=["adoquín", "plaza"])
P(C, "losas_pasto", "Losas sobre pasto", "losa_gris_corte", "pasto_medio", "curb", "flag", tags=["losas", "hierba"])
P(C, "losas_oscuras_pasto", "Losas de pizarra sobre pasto", "losa_pizarra_cuadrada", "pasto_oscuro", "curb", "wall_stone", tags=["losas", "hierba"])
P(C, "pasto_losas", "Pasto sobre losas", "pasto_medio", "losa_gris_corte", "grass", "grass", tags=["losas", "hierba", "ruinas"])
P(C, "pasto_empedrado", "Pasto sobre empedrado", "pasto_corto", "adoquin_comun", "grass", "grass", tags=["empedrado", "hierba", "ruinas"])
P(C, "ladrillo_pasto", "Ladrillo sobre pasto", "ladrillo_soga", "pasto_medio", "curb", "brick_brown", tags=["ladrillo", "hierba"])
P(C, "ladrillo_rojo_tierra", "Ladrillo rojo sobre tierra", "ladrillo_rojo", "tierra_comun", "curb", "brick", tags=["ladrillo", "tierra"])
P(C, "tablas_pasto", "Tablas sobre pasto", "tablas_claras", "pasto_medio", "curb", "wood", tags=["madera", "hierba"])
P(C, "tablas_tierra", "Tablas sobre tierra", "tablas_oscuras", "tierra_comun", "curb", "bark", tags=["madera", "tierra"])
P(C, "tablas_agua", "Muelle de tablas sobre agua", "tablas_muelle", "t_liq_lago", "rim", "wood", "shadow", tags=["muelle", "agua"])
P(C, "marmol_pasto", "Mármol sobre pasto", "marmol_blanco", "pasto_corto", "curb", "marble", tags=["mármol", "jardín"])
P(C, "marmol_losas", "Mármol sobre losas", "marmol_blanco", "losa_gris_corte", "rim", "marble", "shadow", tags=["mármol", "palacio"])
P(C, "terracota_arena", "Terracota sobre arena", "terracota_cuadrada", "arena_playa", "curb", "sandstone", tags=["terracota", "arena"])
P(C, "hormigon_pasto", "Hormigón sobre pasto", "fabrica_hormigon", "pasto_medio", "curb", "concrete", tags=["fábrica", "hierba"])
P(C, "templo_arena", "Piso de templo sobre arena", "templo_antiguo_losas", "arena_desierto", "rim", "sandstone", "shadow", tags=["templo", "desierto"])
P(C, "cripta_cueva", "Losas de cripta sobre cueva", "losa_cripta", "cueva_roca", "dark", "wall_dark", tags=["cripta", "cueva"])
P(C, "cueva_cripta_sombra", "Roca de cueva sobre losas oscuras", "cueva_roca", "losa_cripta", "shadow", None, "shadow", tags=["cueva", "mazmorra"])
P(C, "arada_pasto", "Tierra arada sobre pasto", "t_farm_arada_h", "pasto_medio", "grass", "earth", tags=["cultivo", "granja"])
P(C, "arada_humeda_tierra", "Tierra arada húmeda sobre tierra", "t_farm_arada_humeda", "tierra_comun", "shadow", None, "shadow", tags=["cultivo", "granja"])

W = "liquidos"
P(W, "agua_somera_arena", "Aguas someras sobre arena", L("aguas_someras"), "arena_playa", "shore", "sand", "foam", tags=["playa", "agua"])
P(W, "mar_arena", "Mar sobre arena", L("mar"), "arena_playa", "shore", "sand", "foam", tags=["mar", "playa"])
P(W, "mar_tropical_arena_blanca", "Mar tropical sobre arena blanca", L("mar_tropical"), "arena_blanca", "shore", "sand", "foam", tags=["mar", "tropical"])
P(W, "mar_arena_negra", "Mar sobre arena negra", L("mar"), "arena_negra", "shore", "gravel", "foam", tags=["mar", "volcán"])
P(W, "lago_pasto", "Lago sobre pasto", L("lago"), "pasto_medio", "shore", "grass", "foam", tags=["lago", "hierba"])
P(W, "estanque_pasto_oscuro", "Estanque sobre pasto oscuro", L("estanque_oscuro"), "pasto_oscuro", "shore", "grass_dark", "foam", tags=["estanque", "bosque"])
P(W, "rio_tierra", "Río sobre tierra", L("rio"), "tierra_comun", "shore", "earth", "foam", tags=["río", "tierra"])
P(W, "arroyo_grava", "Arroyo sobre grava", L("arroyo"), "grava_media", "shore", "gravel", "foam", tags=["arroyo", "grava"])
P(W, "agua_pantano_barro", "Agua de pantano sobre barro", L("agua_pantano"), "barro_profundo", "shore", "mud", "foam", tags=["pantano", "barro"])
P(W, "agua_toxica_tierra", "Agua tóxica sobre tierra", L("agua_toxica"), "tierra_seca", "dark", "earth", tags=["tóxica", "peligro"])
P(W, "agua_glacial_nieve", "Agua glacial sobre nieve", L("agua_glacial"), "nieve_fresca", "shore", "snow", "foam", tags=["frío", "nieve"])
P(W, "lago_profundo_somera", "Agua profunda sobre aguas someras", L("lago_profundo"), L("aguas_someras"), "shadow", None, "shadow", tags=["agua", "profundidad"])
P(W, "hielo_agua", "Hielo sobre agua", L("hielo_sobre_agua"), L("lago"), "rim", "ice", "shadow", tags=["hielo", "lago"])
P(W, "lava_basalto", "Lava sobre basalto", L("lava_calma"), "roca_basalto", "dark", "lava_crust", tags=["lava", "volcán"])
P(W, "lava_viva_obsidiana", "Lava viva sobre obsidiana", L("lava_viva"), "roca_obsidiana", "rim", "lava_crust", "shadow", tags=["lava", "volcán"])
P(W, "lava_tierra_volcanica", "Lava sobre tierra volcánica", L("lava_calma"), "tierra_volcanica", "dark", "lava_crust", tags=["lava", "volcán"])
P(W, "magma_ceniza", "Magma enfriándose sobre ceniza", L("magma_enfriandose"), "ceniza", "dark", "lava_crust", tags=["magma", "ceniza"])
P(W, "arenas_movedizas_arena", "Arenas movedizas sobre arena", L("arenas_movedizas"), "arena_desierto", "shadow", None, "sandstone", tags=["arenas movedizas", "peligro"])
P(W, "cieno_pantano", "Cieno sobre suelo de pantano", L("cieno_burbujeante"), "suelo_pantano", "dark", "bog", tags=["pantano", "cieno"])
P(W, "aceite_losas", "Aceite sobre losas", L("aceite"), "losa_gris_corte", "dark", "shadow", tags=["aceite", "industrial"])
P(W, "agua_magica_cristal", "Agua mágica sobre cristal", L("agua_magica"), "cristal_azul", "rim", "foam", "shadow", tags=["mágica", "cristal"])

for f, lst in FILES.items():
    with open(os.path.join(OUT, f + ".json"), "w", encoding="utf-8") as fh:
        fh.write("[\n" + ",\n".join(" " + json.dumps(e, ensure_ascii=False) for e in lst) + "\n]\n")
print("parejas:", sum(len(v) for v in FILES.values()))
