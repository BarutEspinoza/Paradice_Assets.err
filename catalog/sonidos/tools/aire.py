# © 2026 Byleem Codex.
# Compone las recetas de la etapa 8: quemador, tela, cuerdas, amarre y ancla, hélices, crujidos, gas, rayo y
# tormenta en el aire, piratas del cielo, sus dos bucles y la música de vuelo y de tormenta.
# Determinista:  python3 catalog/sonidos/tools/aire.py
import json
import random
import sys

sys.dont_write_bytecode = True
import musica  # noqa: E402
from asalto import DIR, cuerno, filtro, golpe, granos, grito, guardar, pitido, reverb, ruido, tono  # noqa: E402
from musica import bombo, campana, colchon, cuerda, hz, tambor  # noqa: E402

CAT = "aire"


def g(nombre, desc, dur, capas, fx, pico, variantes=1):
    guardar(nombre, desc, dur, capas, fx, pico, variantes, CAT)


def llama(t, dur, db=0.0):
    """Soplido de fuego: rugido grave, siseo y chisporroteo de carbón."""
    return [ruido(t, dur, "marron", db, [filtro("lp", 620)], 0.15, 0.45),
            ruido(t, dur, "rosa", db - 7, [filtro("bp", [900, 1300], 0.9), {"tipo": "tremolo", "hz": 13, "prof": 0.35}], 0.2, 0.45),
            granos(t, dur, 45, [1800, 5200], [2, 6], db - 15)]


def lona(t, db=0.0, f=520):
    """Un golpe de lona grande."""
    return [ruido(t, 0.16, "rosa", db, [filtro("bp", f, 0.9)], 0.08, 0.7),
            ruido(t, 0.09, "marron", db - 3, [filtro("lp", 380)], 0.05, 0.8)]


def chirrido(t, dur, f, db=0.0, rapido=22):
    """Fibra o madera tensa que roza."""
    return [tono(t, dur, [(0, f), (0.5, f * 1.22), (1, f * 1.08)], db, "saw", [filtro("bp", round(f * 3.2), 6.0)],
                 (rapido, 1.1), 0.25, 0.3),
            granos(t, dur, 55, [700, 2600], [3, 9], db - 9)]


def quemador():
    g("quemador_encender", "Quemador: chispa de pedernal y la llama que prende de golpe", 1.4,
      [golpe(0, "metal", [2600, 3200], -10, 0.1, 0.08, 1), golpe(0.14, "metal", [2900, 3400], -8, 0.1, 0.08, 1),
       granos(0.14, 0.2, 90, [3000, 7000], [2, 4], -10)] + llama(0.28, 1.0),
      [filtro("lp", 7000), reverb(0.2, 0.06)], -8, 2)
    g("quemador_llama", "Quemador: una bocanada larga que hace subir el globo", 1.6, llama(0, 1.45),
      [filtro("lp", 6000), reverb(0.2, 0.06)], -11, 3)
    g("quemador_apagado", "Sin carbón: la llama se ahoga, dos toses y ascuas", 1.8,
      llama(0, 0.35, -2) + llama(0.55, 0.18, -8) + llama(0.9, 0.12, -13)
      + [granos(0.7, 1.0, 22, [1500, 4500], [2, 5], -9), ruido(0.3, 0.9, "blanco", -22, [filtro("hp", 3000)], 0.05, 0.9)],
      [filtro("lp", 6000)], -10)
    g("carbon_echar", "Paladas de carbón al quemador", 0.9,
      [c for t in (0.0, 0.32) for c in (granos(t, 0.26, 130, [500, 2600], [5, 14], 0),
                                        golpe(t + 0.02, "piedra", [220, 320], -7, 0.3, 0.15, 3),
                                        ruido(t, 0.22, "marron", -9, [filtro("lp", 800)], 0.1, 0.6))]
      + llama(0.55, 0.3, -14), [filtro("lp", 5500), reverb(0.2, 0.06)], -10, 3)


def tela():
    g("tela_inflar", "La tela se hincha y el globo se despega del suelo", 2.4,
      [ruido(0, 2.0, "marron", -2, [filtro("lp", {"de": 220, "a": 900, "t": 1.6})], 0.6, 0.25),
       ruido(0.2, 1.7, "rosa", -10, [filtro("bp", {"de": 300, "a": 800, "t": 1.5}, 1.0)], 0.6, 0.3)]
      + lona(0.5, -5) + lona(1.05, -3, 430) + lona(1.6, 0, 380) + chirrido(1.6, 0.6, 140, -14),
      [filtro("lp", 4000), reverb(0.3, 0.1)], -9)
    g("tela_desinflar", "La tela se vacía y cae en pliegues", 2.2,
      [ruido(0, 1.6, "rosa", -4, [filtro("bp", {"de": 1100, "a": 260, "t": 1.5}, 1.1)], 0.08, 0.6)]
      + lona(0.7, -6, 420) + lona(1.15, -3, 340) + lona(1.55, 0, 260), [filtro("lp", 3800), reverb(0.25, 0.08)], -11)
    g("tela_flamea", "La tela da dos o tres latigazos con el viento", 1.2,
      lona(0, 0, [420, 620]) + lona(0.24, -4, [500, 720]) + lona(0.62, -2, [380, 560])
      + [ruido(0, 1.0, "rosa", -18, [filtro("bp", 700, 0.8)], 0.3, 0.4)], [filtro("lp", 3600), reverb(0.3, 0.09)], -13, 4)
    g("tela_rasga", "La tela se rasga: desgarrón largo y el aire que escapa", 1.3,
      [granos(0, 0.55, 300, [900, 4000], [2, 8], 0),
       ruido(0, 0.55, "blanco", -6, [filtro("bp", {"de": 1400, "a": 3800, "t": 0.5}, 2.0)], 0.05, 0.3),
       ruido(0.45, 0.75, "rosa", -9, [filtro("bp", {"de": 1800, "a": 600, "t": 0.7}, 1.2)], 0.05, 0.8)]
      + lona(0.6, -6), [filtro("lp", 8000), reverb(0.2, 0.07)], -6, 3)
    g("tela_remendar", "Remiendo: la aguja pasa el hilo encerado y se aprieta", 1.4,
      [c for i in range(3) for c in
       (ruido(i * 0.38, 0.22, "rosa", -2, [filtro("bp", {"de": 1500, "a": 3000, "t": 0.2}, 3.0)], 0.5, 0.2),
        golpe(i * 0.38 + 0.23, "madera", [420, 520], -12, 0.1, 0.08, 2))] + lona(1.15, -8),
      [filtro("lp", 6000), reverb(0.2, 0.06)], -13, 2)


def cuerdas():
    g("cuerda_embarcar", "Subir a la cesta: la cuerda se tensa y el mimbre cede", 1.0,
      chirrido(0, 0.45, 160, -4) + [golpe(0.42, "madera_hueca", [120, 150], 0, 0.3, 0.25, 5),
                                    granos(0.42, 0.3, 90, [600, 2400], [3, 9], -8)],
      [filtro("lp", 4500), reverb(0.25, 0.08)], -10, 2)
    g("cuerda_bajar", "Bajar: la cuerda corre entre las manos y dos pies en tierra", 1.2,
      [ruido(0, 0.7, "rosa", -4, [filtro("bp", {"de": 2400, "a": 1100, "t": 0.6}, 2.5),
                                  {"tipo": "tremolo", "hz": 24, "prof": 0.5}], 0.15, 0.3),
       golpe(0.72, "madera_hueca", [85, 105], -3, 0.3, 0.2, 7), golpe(0.9, "madera_hueca", [95, 115], -6, 0.3, 0.2, 7),
       ruido(0.72, 0.2, "marron", -8, [filtro("lp", 600)], 0.05, 0.8)], [filtro("lp", 4200)], -11, 2)
    g("cuerda_cruje", "Amarras tensas que crujen con el vaivén", 1.3,
      chirrido(0, 0.55, 132, -2, 17) + chirrido(0.7, 0.45, 112, -6, 14),
      [filtro("lp", 3200), reverb(0.25, 0.09)], -15, 3)
    g("amarre_mastil", "Amarre al mástil: gancho de hierro, nudo y madera que aguanta", 1.6,
      [golpe(0, "metal", [640, 760], 0, 0.6, 0.6, 2), golpe(0.02, "madera", [95, 115], -3, 0.4, 0.35, 6)]
      + chirrido(0.35, 0.5, 150, -7) + [golpe(0.95, "madera", [150, 180], -5, 0.3, 0.2, 4),
                                        golpe(1.0, "metal", [900, 1100], -13, 0.3, 0.3, 1)],
      [filtro("lp", 5500), reverb(0.4, 0.14)], -8)
    g("amarre_soltar", "Se suelta la amarra: el gancho salta y la cuerda azota", 1.1,
      [golpe(0, "metal", [820, 980], -3, 0.35, 0.3, 1),
       ruido(0.12, 0.35, "rosa", 0, [filtro("bp", {"de": 500, "a": 2600, "t": 0.3}, 2.0)], 0.6, 0.25),
       golpe(0.5, "madera", [190, 230], -8, 0.2, 0.15, 3)], [filtro("lp", 5000), reverb(0.3, 0.1)], -10)
    g("ancla_echar", "Ancla desde el aire: cadena que corre y golpe lejano abajo", 2.6,
      [golpe(i * 0.09, "metal", [500 + (i % 4) * 90, 700 + (i % 4) * 90], -4 - i * 0.6, 0.18, 0.15, 1) for i in range(12)]
      + [ruido(0, 1.1, "rosa", -12, [filtro("bp", 1600, 1.0)], 0.2, 0.3),
         golpe(1.65, "piedra", [70, 90], -2, 0.6, 0.5, 9), ruido(1.65, 0.4, "marron", -6, [filtro("lp", 500)], 0.03, 0.85)]
      + chirrido(1.8, 0.6, 105, -10, 13), [filtro("lp", 4800), reverb(0.5, 0.18)], -9)
    g("ancla_subir", "Se recoge el ancla: torno con trinquete y cadena", 2.2,
      [c for i in range(9) for c in (golpe(i * 0.2, "madera", [300, 340], -3, 0.12, 0.09, 2),
                                     golpe(i * 0.2 + 0.07, "metal", [560 + (i % 3) * 110, 800], -10, 0.15, 0.12, 1))]
      + chirrido(0.1, 1.7, 98, -12, 9) + [golpe(1.9, "metal", [420, 520], -5, 0.45, 0.3, 3)],
      [filtro("lp", 4500), reverb(0.35, 0.12)], -11)
    g("lastre_soltar", "Saco de lastre: nudo que se abre, arena que cae y el tirón hacia arriba", 1.6,
      [golpe(0, "madera", [240, 300], -10, 0.1, 0.08, 2),
       ruido(0.08, 1.2, "blanco", 0, [filtro("bp", {"de": 4200, "a": 1600, "t": 1.1}, 1.0)], 0.1, 0.7),
       granos(0.08, 1.0, 240, [2000, 6000], [1, 4], -6)] + lona(1.1, -7) + chirrido(1.1, 0.4, 150, -14),
      [filtro("lp", 8000)], -10, 2)


def helices():
    g("helices_arranca", "Las hélices echan a andar: pedales y palas que cogen ritmo", 2.4,
      [c for t, dur, db in ((0.0, 0.34, -6), (0.5, 0.28, -4), (0.9, 0.23, -3), (1.22, 0.19, -2), (1.48, 0.16, -1),
                            (1.7, 0.15, 0), (1.9, 0.14, 0), (2.08, 0.14, 0))
       for c in (ruido(t, dur, "rosa", db, [filtro("bp", 340, 1.3)], 0.45, 0.4),
                 golpe(t, "madera_hueca", [190, 220], db - 12, 0.15, 0.1, 3))]
      + chirrido(0.0, 0.7, 92, -10, 11), [filtro("lp", 3200), reverb(0.2, 0.06)], -9)
    g("helices_para", "Las hélices frenan: cada vuelta más lenta y un último golpe", 2.2,
      [c for t, dur, db in ((0.0, 0.14, 0), (0.18, 0.16, -2), (0.4, 0.2, -3), (0.68, 0.26, -5), (1.05, 0.34, -7))
       for c in (ruido(t, dur, "rosa", db, [filtro("bp", 320, 1.3)], 0.45, 0.4),)]
      + [golpe(1.55, "madera", [130, 160], -5, 0.35, 0.25, 4)] + chirrido(1.4, 0.45, 84, -12, 8),
      [filtro("lp", 3000), reverb(0.2, 0.06)], -11)
    g("helices_pedaleo", "Un tripulante pedalea: cadena, madera y un resoplido", 0.9,
      [golpe(0, "madera", [260, 310], -6, 0.12, 0.1, 3), golpe(0.34, "madera", [230, 280], -8, 0.12, 0.1, 3),
       granos(0.05, 0.6, 60, [1200, 3600], [2, 5], -12)]
      + grito(0.36, 0.26, 105, "u", [(0, 1.1), (1, 0.85)], -8, 0.9, -2), [filtro("lp", 3600)], -16, 4)
    g("timon_vira", "Virar: la caña del timón gime y la vela de cola restalla", 1.1,
      chirrido(0, 0.6, 122, -3, 12) + lona(0.62, -2, 600) + [golpe(0.6, "madera", [170, 210], -9, 0.25, 0.2, 4)],
      [filtro("lp", 3800), reverb(0.25, 0.08)], -12, 2)


def crujidos():
    g("casco_aire_cruje", "La barquilla y el costillar del dirigible crujen en el aire", 1.6,
      chirrido(0, 0.75, 72, 0, 19) + chirrido(0.9, 0.5, 96, -7, 23)
      + [golpe(0.8, "madera_hueca", [70, 90], -9, 0.4, 0.3, 8)], [filtro("lp", 2400), reverb(0.45, 0.16)], -14, 3)
    g("cesta_cruje", "La cesta de mimbre cruje bajo los pies", 0.8,
      [granos(0, 0.5, 130, [700, 2800], [3, 10], 0), golpe(0.05, "madera_hueca", [210, 280], -10, 0.15, 0.12, 4)]
      + chirrido(0.25, 0.4, 175, -12), [filtro("lp", 4200), reverb(0.15, 0.05)], -16, 4)


def gas():
    g("gas_alarma", "Alarma de gas: tres golpes de triángulo y el siseo de la bolsa", 1.7,
      [c for i in range(3) for c in (golpe(i * 0.28, "campana", 990, 0, 0.35, 0.35, 1),
                                     golpe(i * 0.28, "metal", 1485, -8, 0.25, 0.25, 1))]
      + [ruido(0.7, 0.9, "blanco", -14, [filtro("bp", {"de": 5200, "a": 2800, "t": 0.9}, 2.0)], 0.2, 0.6)],
      [filtro("lp", 7500), reverb(0.35, 0.12)], -8)
    g("gas_cargar", "Gas de pantano a la bolsa: espita, siseo y borboteo", 1.8,
      [golpe(0, "metal", [720, 840], -8, 0.25, 0.2, 2),
       ruido(0.12, 1.4, "rosa", 0, [filtro("bp", {"de": 900, "a": 2600, "t": 1.3}, 1.6)], 0.2, 0.3)]
      + [tono(0.25 + i * 0.17, 0.11, [(0, 140 + (i % 3) * 40), (1, 330 + (i % 3) * 60)], -8, "sine", (), None, 0.2, 0.4)
         for i in range(7)] + [golpe(1.55, "metal", [600, 700], -10, 0.25, 0.2, 2)],
      [filtro("lp", 6000), reverb(0.2, 0.07)], -10, 2)
    g("gas_barril", "El barril se llena en el pantano: burbujas gordas y tapón", 1.8,
      [tono(t, 0.13, [(0, f), (1, f * 2.3)], db, "sine", (), None, 0.2, 0.35) for t, f, db in
       ((0.0, 110, 0), (0.19, 150, -4), (0.33, 95, -1), (0.55, 170, -5), (0.68, 120, -2), (0.9, 190, -6), (1.02, 105, -1))]
      + [ruido(0, 1.2, "marron", -14, [filtro("lp", 600)], 0.2, 0.3), golpe(1.35, "madera_hueca", [130, 160], -3, 0.3, 0.25, 4)],
      [filtro("lp", 3000), reverb(0.3, 0.1)], -11, 2)


def cielo():
    g("toma_tierra", "Tocar tierra con suavidad: cesta que roza la hierba y se asienta", 1.3,
      [ruido(0, 0.55, "rosa", -6, [filtro("bp", 1800, 0.8)], 0.2, 0.5), golpe(0.32, "madera_hueca", [75, 95], 0, 0.4, 0.3, 9),
       granos(0.32, 0.45, 80, [600, 2200], [3, 9], -10), golpe(0.62, "madera_hueca", [110, 130], -9, 0.3, 0.2, 6)],
      [filtro("lp", 3800), reverb(0.2, 0.06)], -10, 2)
    g("golpe_tierra", "Mal aterrizaje: porrazo, arrastre, ramas y lona rota", 2.0,
      [golpe(0, "madera", [58, 74], 0, 0.6, 0.6, 9), ruido(0, 0.9, "marron", -3, [filtro("lp", 900)], 0.04, 0.7),
       granos(0.05, 0.9, 130, [500, 3600], [3, 14], -6), golpe(0.5, "madera_hueca", [100, 125], -6, 0.4, 0.3, 5),
       granos(0.8, 0.5, 260, [1200, 4000], [2, 7], -8)] + lona(1.3, -6), [filtro("lp", 5200), reverb(0.3, 0.1)], -6, 2)
    g("rayo_aire", "Un rayo alcanza la nave: chasquido seco, estallido y lona que arde", 3.4,
      [ruido(0, 0.09, "blanco", 0, [filtro("hp", 900)], 0.02, 0.8),
       ruido(0.03, 0.5, "rosa", -1, [filtro("lp", 3800)], 0.03, 0.85),
       tono(0, 0.3, [(0, 2400), (1, 180)], -9, "saw", [filtro("bp", 1500, 1.0)], (60, 2.0), 0.02, 0.6),
       ruido(0.06, 3.1, "marron", -2, [filtro("lp", {"de": 900, "a": 140, "t": 2.6})], 0.03, 0.85),
       granos(0.35, 2.4, 40, [1600, 5600], [2, 6], -13)],
      [filtro("lp", 9000), reverb(0.6, 0.2)], -3, 2)
    g("racha_tormenta", "Racha de tormenta que silba entre las cuerdas y sacude la tela", 2.6,
      [ruido(0, 2.4, "rosa", 0, [filtro("bp", {"puntos": [[0, 350], [1.1, 1100], [2.4, 420]]}, 1.6)], 0.4, 0.45),
       tono(0.4, 1.6, [(0, 520), (0.4, 760), (1, 560)], -17, "sine", (), (7.0, 0.35), 0.4, 0.4)]
      + lona(0.9, -5) + lona(1.15, -8) + chirrido(1.4, 0.7, 108, -13), [filtro("lp", 4200), reverb(0.4, 0.14)], -10, 3)


def piratas():
    g("piratas_cuerno", "Piratas del cielo: cuerno ronco que desafina y tambor", 2.8,
      cuerno(0, 0.55, 155.6) + cuerno(0.6, 0.4, 164.8, -1) + cuerno(1.05, 1.4, 130.8, 0, 0.9)
      + [bombo(0, -3), bombo(0.6, -5), bombo(1.05, -1), golpe(1.05, "metal", [380, 460], -15, 0.5, 0.5, 2)],
      [filtro("lp", 2600), reverb(0.7, 0.26)], -7)
    g("piratas_flecha", "Flechas de los piratas: silbido, impacto y desgarrón", 0.9,
      [c for t, db in ((0.0, 0), (0.17, -4)) for c in
       (ruido(t, 0.22, "blanco", db - 3, [filtro("bp", {"de": 4200, "a": 2000, "t": 0.2}, 4.0)], 0.7, 0.15),
        golpe(t + 0.22, "madera", [240, 300], db - 4, 0.15, 0.1, 2),
        granos(t + 0.22, 0.22, 220, [1200, 3800], [2, 6], db - 6))],
      [filtro("lp", 7500), reverb(0.25, 0.08)], -8, 3)
    g("piratas_gritos", "Los piratas berrean desde su nave", 1.6,
      grito(0, 0.45, 135, "e", [(0, 1.0), (0.4, 1.45), (1, 1.1)], 0, 0.9, -12)
      + grito(0.3, 0.6, 105, "o", [(0, 1.15), (0.3, 1.3), (1, 0.8)], -3, 0.85, -10)
      + grito(0.75, 0.45, 170, "a", [(0, 1.0), (0.35, 1.35), (1, 0.9)], -6),
      [filtro("lp", 2500), reverb(0.6, 0.24)], -12, 3)
    g("piratas_huyen", "Los piratas se van: cuerno que se apaga y silbidos burlones lejos", 2.4,
      cuerno(0, 0.5, 146.8, -2, 0.9) + cuerno(0.55, 1.2, 110.0, -6, 0.85)
      + pitido(1.1, 0.22, [(0, 1900), (1, 2500)], -14) + pitido(1.4, 0.34, [(0, 2500), (1, 1500)], -17),
      [filtro("lp", 2400), reverb(0.85, 0.36)], -12)


def bucle(nombre, desc, dur, capas, fx, pico, cruce):
    r = {"id": nombre, "categoria": CAT, "descripcion": desc, "duracion": dur, "variantes": 1, "canales": 1,
         "pico_db": pico, "loop": True, "crossfade": cruce, "capas": capas, "fx": fx}
    (DIR / (nombre + ".json")).write_text(json.dumps(r, ensure_ascii=False, indent=1) + "\n")


def bucles():
    fijo = {"a": 0.01, "d": 0, "s": 1, "r": 0.01}

    def aire(color, db, modo, corte, q, lfo, octavas):
        return {"tipo": "ruido", "color": color, "ganancia_db": db, "env": fijo,
                "fx": [{"tipo": "filtro", "modo": modo, "corte": corte, "q": q,
                        "lfo": {"hz": lfo, "octavas": octavas, "azar": True}}]}

    bucle("viento_altura_loop", "Viento en altura: hondo y ancho, con un silbido fino (bucle)", 18,
          [aire("rosa", 0, "bp", 290, 0.8, 0.11, 0.8), aire("marron", -6, "lp", 200, 0.8, 0.07, 0.5),
           aire("blanco", -22, "bp", 1900, 7.0, 0.17, 0.5)], [filtro("lp", 3800), reverb(0.55, 0.18)], -14, 3.0)
    # ocho vueltas de pala por cada 3,2 s y el traqueteo del eje
    capas = []
    for i in range(8):
        capas += [ruido(i * 0.4, 0.3, "rosa", 0 if i % 2 == 0 else -3, [filtro("bp", 300, 1.2)], 0.45, 0.45),
                  golpe(i * 0.4 + 0.02, "madera", [210, 230], -17, 0.1, 0.08, 3),
                  golpe(i * 0.4 + 0.22, "madera_hueca", [150, 165], -21, 0.1, 0.08, 3)]
    capas.append(aire("marron", -16, "lp", 260, 0.7, 0.3, 0.3))
    bucle("helices_loop", "Hélices girando: palas que baten el aire y eje de madera (bucle)", 3.2, capas,
          [filtro("lp", 2800)], -13, 0.05)


# ---------------------------------------------------------------- música
def vuelo_musica():
    """Re mayor, 3/4 lento: arpa que sube, colchón abierto y campanas como luz entre nubes."""
    r = random.Random(181)
    capas, pulso = [], 60.0 / 76
    compas = pulso * 6
    ronda = [["D2", "D4", "A4", "D5"], ["G2", "D4", "G4", "B4"], ["B2", "D4", "F4", "B4"], ["A2", "C4", "E4", "A4"]]
    frases = [["A4", "D5", "E5"], ["G4", "B4", "D5"], ["B4", "D5", "A5"], ["E5", "C5", "A4"]]
    for i in range(10):
        bajo, *notas = ronda[i % 4]
        t = 0.3 + i * compas
        for k, n in enumerate(notas):
            capas.append(colchon(hz(n), t, compas + 2.0, -20, (-0.45, 0.0, 0.45)[k]))
        capas.append(cuerda(hz(bajo), t, 4.5, -9, 0.0, 0.2))
        for j, n in enumerate([notas[0], notas[1], notas[2], notas[1], notas[2], notas[1]]):
            capas.append(cuerda(hz(n), t + j * pulso + r.uniform(-0.015, 0.015), 2.2, -13 + r.uniform(-1.5, 1),
                                -0.3 if j % 2 else 0.3, 0.3))
        if 1 <= i < 9:
            for j, n in zip((0, 2, 3.5), frases[i % 4]):
                if i % 2 == 1:
                    capas.append(campana(hz(n), t + j * pulso, 3.2, -15, r.uniform(-0.3, 0.3)))
                else:
                    capas.append(cuerda(hz(n), t + j * pulso, 3.0, -8, 0.1, 0.45))
    musica.guardar("musica_vuelo", "Vuelo: arpa que sube, colchón abierto y campanas entre nubes",
                   round(0.3 + 10 * compas + 3.0, 1), capas, 0.8)


def tormenta_musica():
    """Do menor a 100: tambores que ruedan, pedal grave y una llamada que se repite."""
    r = random.Random(187)
    capas, pulso = [], 60.0 / 100
    compas = pulso * 4
    ronda = [["C2", "C3", "E3", "G3"], ["C2", "C3", "F3", "A3"], ["A2", "C3", "E3", "A3"], ["B2", "D3", "F3", "B3"]]
    for i in range(16):
        bajo, *notas = ronda[i % 4]
        t = 0.1 + i * compas
        for k, n in enumerate(notas):
            capas.append(colchon(hz(n), t, compas + 0.6, -21, (-0.4, 0.0, 0.4)[k]))
        for j in range(8):
            capas.append(cuerda(hz(bajo) * (2 if j == 6 else 1), t + j * pulso / 2, 0.5, -9 if j % 4 == 0 else -13, 0.0, 0.25))
        capas += [bombo(t, -7), bombo(t + 1.5 * pulso, -12), bombo(t + 2.5 * pulso, -10)]
        for j in range(16):
            if j >= 12 or (i % 4 == 3 and j >= 8):
                capas.append(tambor(110 + (j % 3) * 20, t + j * pulso / 4, -21 + (j - 8) * 0.8, 0.35 if j % 2 else -0.35))
        if i >= 2 and i % 2 == 0:
            for j, n in zip((0, 0.75, 1.5, 3), ["G4", "C5", "B4", "F4"] if i % 4 == 2 else ["E5", "D5", "C5", "G4"]):
                capas.append(campana(hz(n), t + j * pulso + r.uniform(-0.01, 0.01), 2.0, -15, r.uniform(-0.3, 0.3)))
    musica.guardar("musica_tormenta_aire", "Tormenta en el aire: tambores que ruedan y pedal grave",
                   round(0.1 + 16 * compas + 1.8, 1), capas, 0.65)


if __name__ == "__main__":
    quemador()
    tela()
    cuerdas()
    helices()
    crujidos()
    gas()
    cielo()
    piratas()
    bucles()
    vuelo_musica()
    tormenta_musica()
