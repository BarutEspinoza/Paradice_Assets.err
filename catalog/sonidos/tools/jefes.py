# © 2026 Byleem Codex.
# Compone las recetas de la etapa 9: voz, ataques, cambio de fase y caída de los seis jefes, piezas, Gran Faro,
# fiesta, logro, una música por jefe en tres intensidades (una por fase) y la música del final.
# Determinista:  python3 catalog/sonidos/tools/jefes.py
import json
import random
import sys

sys.dont_write_bytecode = True
from asalto import DIR, cuerno, filtro, golpe, granos, grito, guardar, pitido, reverb, ruido, tono  # noqa: E402
from musica import bombo, campana, colchon, cuerda, hz, tambor  # noqa: E402

CAT = "jefes"


def g(nombre, desc, dur, capas, fx, pico=-8, variantes=1):
    guardar(nombre, desc, dur, capas, fx, pico, variantes, CAT)


def lejos(corte, sala=0.5, mezcla=0.18):
    return [filtro("lp", corte), reverb(sala, mezcla)]


def estruendo(t, dur, db=0.0, corte=500):
    return [ruido(t, dur, "marron", db, [filtro("lp", corte)], 0.05, 0.75),
            golpe(t, "piedra", [48, 62], db - 2, 0.8, min(dur, 0.8), 9)]


def silbo(t, dur, a, b, db=0.0, q=3.0):
    """Algo que corta el aire: ruido por una banda que se desliza."""
    return ruido(t, dur, "rosa", db, [filtro("bp", {"de": a, "a": b, "t": dur}, q)], 0.55, 0.3)


def pompa(t, f, db=0.0, dur=0.13):
    return tono(t, dur, [(0, f), (1, f * 2.3)], db, "sine", (), None, 0.2, 0.35)


# ---------------------------------------------------------------- voces (también las usan fase y caída)
def voz(jefe, t=0.0, db=0.0, k=1.0):
    """La garganta de cada jefe. k estira o sube el tono."""
    if jefe == "bosque":
        return ([tono(t, 1.3, [(0, 92 * k), (0.5, 118 * k), (1, 80 * k)], db, "saw", [filtro("bp", 430, 4.0)], (5, 0.5), 0.3, 0.35),
                 tono(t, 1.3, [(0, 138 * k), (0.5, 176 * k), (1, 121 * k)], db - 8, "tri", [filtro("lp", 1200)], (4, 0.3), 0.35, 0.35),
                 ruido(t, 1.3, "rosa", db - 12, [filtro("bp", 1500, 0.9)], 0.35, 0.4),
                 granos(t + 0.1, 0.9, 40, [400, 1500], [6, 18], db - 8, 4.0)])
    if jefe == "montana":
        return (grito(t, 1.1, 58 * k, "o", [(0, 1.0), (0.35, 1.25), (1, 0.75)], db, 0.7, -8)
                + [ruido(t, 1.2, "marron", db - 3, [filtro("lp", 420), {"tipo": "tremolo", "hz": 17, "prof": 0.6}], 0.15, 0.4),
                   granos(t, 1.0, 70, [200, 900], [8, 24], db - 9), golpe(t, "piedra", [70 * k, 95 * k], db - 6, 0.5, 0.4, 6)])
    if jefe == "cuevas":
        return ([ruido(t, 0.9, "blanco", db - 4, [filtro("bp", {"de": 5200 * k, "a": 2900 * k, "t": 0.8}, 2.5)], 0.1, 0.45),
                 tono(t, 0.8, [(0, 620 * k), (0.3, 980 * k), (1, 430 * k)], db - 13, "saw", [filtro("bp", 1900, 2.0)], (31, 1.5), 0.1, 0.4)]
                + [golpe(t + i * 0.055 + (i % 3) * 0.012, "madera", [900 * k, 1300 * k], db - 6 - (i % 4), 0.06, 0.05, 1)
                   for i in range(11)])
    if jefe == "nieve":
        return (grito(t, 1.6, 190 * k, "u", [(0, 0.85), (0.25, 1.55), (0.7, 1.45), (1, 0.95)], db, 0.9, -16)
                + grito(t, 0.5, 80 * k, "o", [(0, 1.0), (0.4, 1.2), (1, 0.8)], db - 5, 0.75, -6)
                + [ruido(t, 1.4, "blanco", db - 22, [filtro("bp", 2600, 1.0)], 0.3, 0.5)])
    if jefe == "pantano":
        return ([tono(t + d, 0.42, [(0, 74 * k), (0.3, 112 * k), (1, 66 * k)], db + a, "saw",
                      [filtro("bp", 520, 2.2), {"tipo": "tremolo", "hz": 27, "prof": 0.85}], None, 0.12, 0.3)
                 for d, a in ((0.0, 0), (0.55, -2))]
                + [pompa(t + 0.3, 120 * k, db - 9), pompa(t + 0.95, 96 * k, db - 7),
                   ruido(t, 1.1, "marron", db - 12, [filtro("lp", 500)], 0.2, 0.4)])
    return ([tono(t, 1.9, [(0, 105 * k), (0.3, 190 * k), (0.65, 84 * k), (1, 66 * k)], db, "tri", [filtro("lp", 900)], (3.2, 0.7), 0.25, 0.35),
             tono(t + 0.1, 1.6, [(0, 320 * k), (0.4, 470 * k), (1, 210 * k)], db - 12, "sine", (), (5.5, 0.5), 0.3, 0.45),
             ruido(t, 1.8, "marron", db - 9, [filtro("lp", 340)], 0.3, 0.45),
             pompa(t + 0.5, 210 * k, db - 14), pompa(t + 1.2, 160 * k, db - 12)])


ATAQUES = {
    "bosque": {
        "raices": ("Raíces que revientan el suelo", 1.2,
                   estruendo(0, 0.5, -4) + [granos(0, 0.6, 180, [300, 1800], [5, 18], 0, 3.0)]
                   + [golpe(t, "madera", [110, 160], -3, 0.2, 0.18, 4) for t in (0.02, 0.14, 0.31)]),
        "rama": ("Latigazo de rama", 1.0,
                 [silbo(0, 0.36, 300, 2600, 0), golpe(0.3, "madera", [130, 175], 0, 0.45, 0.4, 7),
                  granos(0.3, 0.45, 160, [1500, 6000], [2, 8], -8)]),
        "bosque_vivo": ("Todo el bosque se sacude", 1.9,
                        [ruido(0, 1.6, "rosa", -4, [filtro("bp", {"puntos": [[0, 900], [0.8, 2600], [1.6, 800]]}, 0.9)], 0.2, 0.5),
                         granos(0, 1.3, 240, [600, 4200], [3, 12], -3)]
                        + [golpe(t, "madera_hueca", [70, 130], -4, 0.35, 0.3, 6) for t in (0.0, 0.27, 0.55, 0.9, 1.15)]),
    },
    "montana": {
        "punetazo": ("Puño de piedra contra el suelo", 1.2,
                     estruendo(0, 0.8, 0) + [golpe(0, "piedra", [130, 190], -3, 0.35, 0.3, 5),
                                             granos(0.04, 0.6, 130, [500, 2600], [4, 16], -7)]),
        "temblor": ("Temblor: la tierra entera retumba", 2.2,
                    [ruido(0, 2.0, "marron", 0, [filtro("lp", {"de": 700, "a": 120, "t": 1.8}),
                                                 {"tipo": "tremolo", "hz": 11, "prof": 0.55}], 0.04, 0.6),
                     golpe(0, "piedra", [40, 52], 0, 1.0, 0.9, 12), granos(0.1, 1.5, 70, [200, 1100], [8, 30], -8)]),
        "derrumbe": ("Rocas que caen y se parten", 2.0,
                     [c for t, f, db in ((0.0, 95, 0), (0.22, 150, -3), (0.38, 75, -1), (0.66, 180, -6), (0.82, 110, -2), (1.15, 135, -8))
                      for c in (golpe(t, "piedra", [f, f * 1.4], db, 0.35, 0.3, 5), granos(t, 0.3, 120, [600, 3200], [3, 12], db - 9))]
                     + [ruido(0, 1.5, "marron", -8, [filtro("lp", 500)], 0.05, 0.6)]),
    },
    "cuevas": {
        "mordisco": ("Mordisco de quelíceros", 0.8,
                     [golpe(0, "madera", [700, 950], -1, 0.1, 0.08, 1), golpe(0.09, "metal", [1700, 2300], -8, 0.1, 0.08, 1),
                      golpe(0.1, "madera_hueca", [160, 200], 0, 0.2, 0.18, 4),
                      ruido(0.1, 0.4, "rosa", -6, [filtro("bp", 1100, 1.4)], 0.03, 0.8), granos(0.12, 0.3, 160, [900, 3000], [2, 7], -8)]),
        "seda": ("Disparo de seda que silba y se pega", 1.1,
                 [silbo(0, 0.42, 6500, 1800, 0, 4.0), tono(0, 0.4, [(0, 1500), (1, 3100)], -15, "saw", [filtro("bp", 2400, 3.0)]),
                  ruido(0.4, 0.35, "rosa", -4, [filtro("lp", 1400)], 0.03, 0.8), granos(0.42, 0.5, 90, [1800, 4500], [3, 9], -12)]),
        "telaranas": ("Llueven telarañas desde el techo", 1.8,
                      [c for t, a in ((0.0, 5200), (0.19, 4300), (0.42, 6000), (0.7, 4700), (0.98, 5500))
                       for c in (silbo(t, 0.26, a, 1600, -3, 4.0), ruido(t + 0.25, 0.14, "rosa", -7, [filtro("lp", 1100)], 0.03, 0.8),
                                 golpe(t + 0.25, "madera_hueca", [260, 340], -12, 0.1, 0.08, 2))]),
    },
    "nieve": {
        "zarpazo": ("Zarpazo: aire rasgado y nieve", 0.9,
                    [silbo(0, 0.2, 900, 4200, -2), silbo(0.07, 0.2, 800, 3800, -5),
                     golpe(0.2, "madera_hueca", [120, 160], 0, 0.3, 0.25, 6), granos(0.22, 0.45, 200, [2200, 6500], [2, 7], -8)]),
        "embestida": ("Embestida: carrera, bufido y choque", 1.6,
                      [golpe(t, "madera_hueca", [85, 105], -6 + i, 0.2, 0.16, 7) for i, t in enumerate((0.0, 0.16, 0.3, 0.42, 0.52))]
                      + grito(0.05, 0.5, 90, "o", [(0, 0.9), (0.6, 1.3), (1, 1.0)], -7, 0.8, -6)
                      + estruendo(0.66, 0.8, 0, 900) + [granos(0.68, 0.55, 220, [2000, 6000], [2, 8], -9)]),
        "aullido": ("Aullido helado que barre en anillo", 2.4,
                    voz("nieve", 0.0, 0.0, 1.22)
                    + [ruido(0.3, 1.9, "blanco", -10, [filtro("bp", {"de": 800, "a": 4200, "t": 1.4}, 1.6)], 0.45, 0.4),
                       granos(0.5, 1.4, 90, [3500, 8000], [2, 5], -16)]),
    },
    "pantano": {
        "lengua": ("La lengua sale disparada y restalla", 0.9,
                   [silbo(0, 0.24, 300, 2100, 0), tono(0, 0.22, [(0, 130), (1, 520)], -8, "sine"),
                    ruido(0.22, 0.14, "blanco", -3, [filtro("bp", 1700, 1.2)], 0.02, 0.8),
                    pompa(0.3, 150, -5), ruido(0.3, 0.4, "marron", -5, [filtro("lp", 800)], 0.05, 0.8)]),
        "salto": ("Salto del gigante: panzazo en el fango", 1.7,
                  estruendo(0.0, 1.0, 0) + [ruido(0.02, 0.9, "rosa", -2, [filtro("lp", {"de": 2600, "a": 350, "t": 0.7})], 0.03, 0.8),
                                            granos(0.1, 0.9, 110, [500, 2400], [6, 20], -6)]
                  + [pompa(0.55 + i * 0.13, 90 + (i % 3) * 40, -10) for i in range(5)]),
        "burbujas": ("El fango hierve y revienta", 1.9,
                     [pompa(t, f, db) for t, f, db in ((0.0, 110, 0), (0.17, 160, -3), (0.3, 90, -1), (0.52, 180, -4), (0.66, 125, -1),
                                                      (0.85, 200, -5), (1.0, 100, -2), (1.21, 150, -4), (1.4, 85, -2))]
                     + [ruido(0, 1.6, "marron", -9, [filtro("lp", 600)], 0.15, 0.35), granos(0.1, 1.5, 45, [700, 2200], [4, 10], -10)]),
    },
    "mar": {
        "dentellada": ("Dentellada bajo el agua y salpicón", 1.3,
                       [golpe(0, "madera_hueca", [95, 120], 0, 0.3, 0.3, 6), golpe(0.03, "metal", [820, 1100], -12, 0.15, 0.12, 1),
                        ruido(0.04, 0.9, "blanco", -5, [filtro("lp", {"de": 4200, "a": 700, "t": 0.8})], 0.05, 0.75),
                        granos(0.1, 0.8, 90, [900, 3600], [3, 12], -9)]),
        "coletazo": ("Coletazo que levanta una pared de agua", 1.8,
                     [silbo(0, 0.4, 200, 1200, -3, 1.4)] + estruendo(0.36, 0.9, 0, 700)
                     + [ruido(0.36, 1.3, "blanco", -4, [filtro("bp", {"de": 2600, "a": 900, "t": 1.2}, 0.8)], 0.05, 0.75),
                        granos(0.5, 1.0, 120, [1200, 4800], [2, 9], -11)]),
        "remolino": ("Remolino que sorbe y gira", 2.6,
                     [ruido(0, 2.4, "rosa", 0, [filtro("bp", {"puntos": [[0, 250], [1.6, 1100], [2.4, 400]]}, 1.4),
                                               {"tipo": "tremolo", "hz": 5, "prof": 0.5}], 0.3, 0.3),
                      ruido(0, 2.4, "marron", -4, [filtro("lp", 320)], 0.3, 0.3)]
                     + [pompa(0.3 + i * 0.27, 110 + i * 22, -11) for i in range(7)]),
    },
}
CORTE = {"bosque": 4200, "montana": 3000, "cuevas": 8000, "nieve": 5200, "pantano": 3400, "mar": 2600}
SALA = {"bosque": 0.45, "montana": 0.55, "cuevas": 0.8, "nieve": 0.6, "pantano": 0.35, "mar": 0.75}
NOMBRE = {"bosque": "Espíritu del bosque", "montana": "Gólem de piedra", "cuevas": "Araña madre",
          "nieve": "Gran alfa blanco", "pantano": "El Viejo Fangal", "mar": "La Farolera del abismo"}


def jefes():
    for j, nombre in NOMBRE.items():
        fx = lejos(CORTE[j], SALA[j], 0.16)
        g("jefe_%s_voz" % j, nombre + ": su voz", 2.6, voz(j), fx, -8, 2)
        for a, (desc, dur, capas) in ATAQUES[j].items():
            g("jefe_%s_%s" % (j, a), "%s: %s" % (nombre, desc.lower()), dur + 0.6, capas, fx, -6)
        g("jefe_%s_fase" % j, nombre + ": cambia de fase (se crece, ruge y suena el metal)", 3.4,
          [ruido(0, 0.9, "rosa", -8, [filtro("bp", {"de": 200, "a": 2400, "t": 0.85}, 1.4)], 0.9, 0.08)]
          + voz(j, 0.75, 0.0, 0.82) + voz(j, 0.95, -6.0, 1.26) + estruendo(0.8, 1.2, -3)
          + [golpe(0.8, "campana", 147, -7, 1.0, 1.6, 4), golpe(0.8, "campana", 208, -11, 1.0, 1.4, 4)], fx, -4)
        if j == "bosque":
            caida = voz(j, 0.0, -6.0, 1.3) + [campana(hz(n), 0.5 + i * 0.22, 2.2, -6, 0.0) for i, n in enumerate(["C5", "E5", "G5", "C6"])]
            caida += [colchon(hz(n), 0.4, 3.0, -10, 0.0) for n in ["C4", "G4"]]
            desc = "El Espíritu del bosque se calma: suspiro y campanas claras"
        else:
            caida = voz(j, 0.0, 0.0, 0.9) + voz(j, 0.6, -7.0, 0.6) + estruendo(1.6, 1.2, -1)
            desc = nombre + ": se desploma"
        g("jefe_%s_caida" % j, desc, 3.8, caida, fx, -6)


def faro():
    def acorde(t, notas, db, paso=0.12, d=1.8):
        return [campana(hz(n), t + i * paso, d, db, 0.0) for i, n in enumerate(notas)]

    def obra(t, material, f):
        return [golpe(t + i * 0.19, material, [f, f * 1.2], -3 - i, 0.25, 0.2, 4) for i in range(3)]

    g("pieza_faro", "Pieza de jefe conseguida: destello y nota cálida", 2.4,
      [granos(0, 0.5, 90, [3500, 8000], [2, 5], -12)] + acorde(0.05, ["E5", "A5", "C6", "E6"], -6, 0.09)
      + [cuerda(hz("A3"), 0.05, 1.8, -6, 0.0, 0.3), golpe(0, "metal", [520, 660], -12, 0.6, 0.6, 2)], lejos(7000, 0.6, 0.22))
    g("faro_primera_piedra", "Primera piedra del Gran Faro: sillar que asienta y campana", 2.8,
      [ruido(0, 0.35, "marron", -5, [filtro("lp", 900)], 0.3, 0.4), golpe(0.3, "piedra", [72, 95], 0, 0.6, 0.5, 9),
       golpe(0.75, "campana", 392, -8, 1.0, 1.6, 2)], lejos(5000, 0.6, 0.2))
    g("faro_entrega", "Material entregado a la obra: carga que se apila", 1.1,
      [golpe(0, "madera", [180, 230], -2, 0.2, 0.18, 4), golpe(0.16, "piedra", [160, 210], -4, 0.2, 0.18, 4),
       golpe(0.3, "madera_hueca", [120, 150], -1, 0.3, 0.25, 6), granos(0.02, 0.45, 80, [600, 2600], [3, 9], -12)],
      lejos(5000, 0.25, 0.08), -10)
    g("faro_cimientos", "Terminados los cimientos: mazazos y acorde bajo", 3.0,
      obra(0, "piedra", 110) + [cuerno(0.65, 1.5, 130.8, -4)[0]] + acorde(0.65, ["C4", "G4", "C5"], -8), lejos(5200, 0.6, 0.22))
    g("faro_fuste", "Terminado el fuste: martillos y acorde que sube", 3.0,
      obra(0, "madera", 230) + acorde(0.65, ["D4", "A4", "D5", "F5"], -7, 0.16) + [golpe(0.65, "campana", 294, -9, 1.0, 1.6, 2)],
      lejos(5600, 0.6, 0.22))
    g("faro_reinos", "Terminado el salón de los reinos: ocho campanas, una por reino", 3.4,
      [campana(hz(n), i * 0.17, 1.8, -7, 0.0) for i, n in enumerate(["D5", "E5", "F5", "A5", "B5", "A5", "D6", "F6"])]
      + [colchon(hz(n), 0.2, 2.8, -12, 0.0) for n in ["D4", "A4", "F5"]], lejos(6800, 0.75, 0.26))
    g("faro_encendido", "El Gran Faro se enciende: la llama prende y la campana grande", 4.6,
      [ruido(0, 1.6, "rosa", -6, [filtro("bp", {"de": 200, "a": 3200, "t": 1.4}, 1.2)], 0.85, 0.1),
       ruido(1.3, 2.2, "marron", -4, [filtro("lp", 700)], 0.05, 0.7), granos(1.35, 2.0, 60, [1800, 5200], [2, 6], -14),
       golpe(1.35, "campana", 196, 0, 1.0, 3.0, 4)]
      + acorde(1.35, ["C5", "E5", "G5", "C6", "E6"], -9, 0.08, 2.8) + [colchon(hz(n), 1.3, 3.0, -12, 0.0) for n in ["C4", "G4", "E5"]],
      lejos(7000, 0.85, 0.3), -4)
    r = random.Random(191)
    g("faro_fiesta", "Fiesta del faro: vítores, palmas y silbidos", 3.6,
      [c for t, f, v in ((0.0, 190, "e"), (0.12, 240, "a"), (0.3, 150, "o"), (0.9, 210, "e"), (1.4, 170, "a"), (1.9, 260, "e"))
       for c in grito(t, 0.8, f, v, [(0, 0.9), (0.35, 1.3), (1, 1.0)], -4, 1.0, -12)]
      + [ruido(i * 0.14 + r.uniform(-0.04, 0.04), 0.06, "blanco", -6, [filtro("bp", r.randint(1100, 2400), 1.6)], 0.02, 0.8)
         for i in range(1, 22)]
      + pitido(1.1, 0.3, [(0, 1800), (1, 2700)], -12) + pitido(2.3, 0.4, [(0, 2600), (1, 1700)], -14), lejos(5000, 0.6, 0.2), -9)
    g("faro_cohete", "Cohete de la fiesta: silbido, estallido y chisporroteo", 2.4,
      pitido(0, 0.55, [(0, 700), (1, 2300)], -12)
      + [ruido(0.6, 0.3, "rosa", 0, [filtro("lp", 2600)], 0.02, 0.85), golpe(0.6, "piedra", [85, 110], -4, 0.5, 0.4, 6),
         granos(0.72, 1.2, 110, [2500, 7500], [2, 5], -8)], lejos(7500, 0.7, 0.25), -7, 3)
    g("logro", "Logro: cuatro notas que suben y un brillo", 2.2,
      [cuerda(hz(n), i * 0.11, 1.4, -4, 0.0, 0.5) for i, n in enumerate(["G4", "C5", "E5", "G5"])]
      + [campana(hz("C6"), 0.44, 1.5, -8, 0.0), campana(hz("G6"), 0.5, 1.2, -14, 0.0),
         granos(0.44, 0.6, 60, [4500, 9000], [2, 4], -18)], lejos(7500, 0.5, 0.18), -8)


# ---------------------------------------------------------------- música
# jefe -> (pulsos por minuto, compases como [bajo, tres notas], motivo de dos compases, timbre, tambores)
TEMAS = {
    "bosque": (88, [["D2", "D4", "F4", "A4"], ["C2", "C4", "E4", "G4"], ["B2", "D4", "G4", "B4"], ["A2", "C4", "E4", "A4"]],
               [["D5", "F5", "E5", "A4"], ["G4", "B4", "A4", "D5"]], "cuerda", (130, 175)),
    "montana": (80, [["C2", "C3", "E3", "G3"], ["C2", "C3", "F3", "A3"], ["A2", "C3", "E3", "A3"], ["G2", "B2", "D3", "G3"]],
                [["C4", "G3", "A3", "E3"], ["D4", "C4", "A3", "G3"]], "cuerno", (80, 105)),
    "cuevas": (116, [["E2", "E4", "G4", "B4"], ["E2", "F4", "A4", "C5"], ["E2", "E4", "G4", "B4"], ["D2", "D4", "F4", "A4"]],
               [["E5", "F5", "E5", "B4"], ["G5", "F5", "D5", "B4"]], "campana", (260, 340)),
    "nieve": (132, [["A2", "C4", "E4", "A4"], ["F2", "C4", "F4", "A4"], ["G2", "B3", "D4", "G4"], ["E2", "B3", "E4", "G4"]],
              [["A4", "E5", "D5", "C5"], ["B4", "G4", "A4", "E4"]], "cuerno", (150, 200)),
    "pantano": (92, [["F2", "C3", "F3", "A3"], ["F2", "D3", "F3", "B3"], ["E2", "B2", "E3", "G3"], ["F2", "C3", "F3", "A3"]],
                [["F4", "E4", "F4", "B3"], ["C4", "B3", "A3", "F3"]], "cuerda", (110, 95)),
    "mar": (74, [["B2", "D4", "F4", "B4"], ["G2", "D4", "G4", "B4"], ["E2", "E4", "G4", "B4"], ["F2", "C4", "F4", "A4"]],
            [["F5", "D5", "B4", "D5"], ["E5", "G5", "F5", "B4"]], "campana", (90, 140)),
}


def musica_jefe(jefe, fase, semilla):
    """Bucle de 8 compases. Cada fase va algo más deprisa y suma capas: 2 = bajo y tambores, 3 = tresillo y octava."""
    bpm, ronda, motivo, timbre, (grave, agudo) = TEMAS[jefe]
    r = random.Random(semilla)
    pulso = 60.0 / (bpm * (1.0, 1.08, 1.17)[fase - 1])
    compas, n, capas = pulso * 4, 8, []
    for i in range(n + 1):      # el noveno repite el primero: es el que se funde con el comienzo
        bajo, *notas = ronda[i % n % 4]
        t = i * compas
        for k, nota in enumerate(notas):
            capas.append(colchon(hz(nota), t, compas + pulso, -21, (-0.4, 0.0, 0.4)[k]))
        capas += [bombo(t, -8), bombo(t + 2 * pulso, -10)]
        for j in (1, 3):
            capas.append(tambor(agudo, t + j * pulso, -14, 0.25))
        for j in range(8 if fase > 1 else 2):
            paso = pulso / 2 if fase > 1 else pulso * 2
            capas.append(cuerda(hz(bajo) * (2 if j in (3, 7) else 1), t + j * paso, 0.5, -9 if j % 2 == 0 else -13, 0.0, 0.3))
        if fase > 1:
            capas += [bombo(t + 2.5 * pulso, -12), tambor(grave, t + 1.5 * pulso, -15, -0.3), tambor(grave, t + 3.5 * pulso, -16, -0.3)]
        if fase > 2:
            for j in range(12):
                capas.append(cuerda(hz(notas[j % 3]) * 2, t + j * pulso / 3, 0.35, -16 + r.uniform(-1.5, 0), 0.4 if j % 2 else -0.4, 0.4))
            capas += [tambor(agudo * 1.3, t + (3 + j / 4) * pulso, -18 + j, 0.35) for j in range(4)]
        if i % n >= (2 if fase == 1 else 0):
            for j, nota in zip((0, 1.5, 2, 3), motivo[i % 2]):
                tn = t + j * pulso
                if timbre == "campana":
                    capas.append(campana(hz(nota), tn, 1.6, -13, r.uniform(-0.3, 0.3)))
                elif timbre == "cuerno":
                    capas.append(dict(cuerno(tn, pulso * 0.9, hz(nota), -13 - (j == 1.5) * 3)[0], pan=-0.15))
                else:
                    capas.append(cuerda(hz(nota), tn, 1.2, -9 + r.uniform(-1, 0.5), 0.2, 0.45))
                if fase > 2:
                    capas.append(campana(hz(nota) * 2, tn, 0.9, -20, r.uniform(-0.4, 0.4)))
    nombre = "musica_jefe_%s_%d" % (jefe, fase)
    receta = {"id": nombre, "categoria": "musica", "descripcion": "%s: música de su combate, fase %d" % (NOMBRE[jefe], fase),
              "duracion": round(n * compas + pulso, 4), "variantes": 1, "canales": 2, "pico_db": -6, "loop": True,
              "crossfade": round(pulso, 4), "capas": capas,
              "fx": [filtro("lp", 5200), {"tipo": "reverb", "sala": SALA[jefe], "mezcla": 0.18, "amortiguacion": 0.55}]}
    (DIR / (nombre + ".json")).write_text(json.dumps(receta, ensure_ascii=False, indent=1) + "\n")


def musica_final():
    """Do mayor, amplia: colchón, arpa, campanas y tambor de fiesta. Dura lo que la fiesta del faro."""
    r = random.Random(197)
    capas, pulso = [], 60.0 / 96
    compas = pulso * 4
    ronda = [["C2", "C4", "E4", "G4"], ["G2", "B3", "D4", "G4"], ["A2", "C4", "E4", "A4"], ["F2", "C4", "F4", "A4"]]
    temas = [["C5", "E5", "G5", "C6"], ["B4", "D5", "G5", "D5"], ["A4", "C5", "E5", "A5"], ["G5", "F5", "E5", "D5"]]
    for i in range(16):
        bajo, *notas = ronda[i % 4]
        t = 0.3 + i * compas
        for k, n in enumerate(notas):
            capas.append(colchon(hz(n), t, compas + 1.2, -20, (-0.45, 0.0, 0.45)[k]))
        capas.append(cuerda(hz(bajo), t, 2.4, -8, 0.0, 0.25))
        for j in range(8):
            capas.append(cuerda(hz(notas[(0, 1, 2, 1)[j % 4]]), t + j * pulso / 2, 1.4, -15 + r.uniform(-1.5, 0.5),
                                0.3 if j % 2 else -0.3, 0.3))
        if i >= 4:
            capas += [bombo(t, -9), bombo(t + 2 * pulso, -11), tambor(190, t + pulso, -15, 0.3), tambor(190, t + 3 * pulso, -15, 0.3),
                      tambor(150, t + 3.5 * pulso, -17, -0.3)]
        if i >= 2:
            for j, n in enumerate(temas[i % 4]):
                capas.append(campana(hz(n), t + j * pulso, 2.4, -14, r.uniform(-0.3, 0.3)))
                if i >= 8:
                    capas.append(cuerda(hz(n) / 2, t + j * pulso, 1.8, -9, 0.1, 0.45))
    fin = 0.3 + 16 * compas
    capas += [campana(hz(n), fin + 0.1 * k, 4.0, -11, 0.0) for k, n in enumerate(["C5", "E5", "G5", "C6"])]
    capas += [colchon(hz(n), fin, 4.5, -17, 0.0) for n in ["C3", "G3", "E4"]]
    receta = {"id": "musica_final", "categoria": "musica", "descripcion": "Final: el Gran Faro encendido",
              "duracion": round(fin + 5.0, 1), "variantes": 1, "canales": 2, "pico_db": -6, "capas": capas,
              "fx": [filtro("lp", 6000), {"tipo": "reverb", "sala": 0.75, "mezcla": 0.26, "amortiguacion": 0.5}]}
    (DIR / "musica_final.json").write_text(json.dumps(receta, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    jefes()
    faro()
    for i, jefe in enumerate(TEMAS):
        for fase in (1, 2, 3):
            musica_jefe(jefe, fase, 300 + i)
    musica_final()
