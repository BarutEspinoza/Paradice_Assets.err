# © 2026 Byleem Codex.
# Compone las recetas de la etapa 7: cuerno, silbido y tema de cada facción, trabajos a lo lejos, campamentos,
# carreta, fiesta y avisos de la diplomacia. Cada facción tiene su timbre: Rastrojeros (cuerno bronco y latas),
# Gente del río (caracola, flauta y agua), Grises (cuerno hondo, piedra y hierro).
# Determinista:  python3 catalog/sonidos/tools/facciones.py
import random
import sys

sys.dont_write_bytecode = True
import musica  # noqa: E402
from asalto import cuerno, filtro, golpe, granos, grito, guardar, pitido, reverb, ruido, tono  # noqa: E402
from musica import bombo, campana, colchon, cuerda, hz, tambor  # noqa: E402

CAT = "facciones"


def g(nombre, desc, dur, capas, fx, pico, variantes=1):
    guardar(nombre, desc, dur, capas, fx, pico, variantes, CAT)


def flauta(t, dur, f, db=0.0):
    return [tono(t, dur, [(0, f * 0.98), (0.1, f), (1, f)], db, "sine", (), (5.0, 0.18), 0.12, 0.3),
            tono(t, dur, [(0, f * 2), (1, f * 2)], db - 18, "tri", (), None, 0.15, 0.35),
            ruido(t, dur, "blanco", db - 30, [filtro("bp", round(f * 2), 3.0)], 0.15, 0.3)]


def palmada(t, db, f=1700):
    return ruido(t, 0.05, "blanco", db, [filtro("bp", f, 1.5)], 0.05, 0.8)


def cuernos():
    g("cuerno_rastrojeros", "Rastrojeros: cuerno de res, bronco, dos toques cortos y uno largo", 2.4,
      cuerno(0, 0.3, 174.6) + cuerno(0.38, 0.3, 174.6) + cuerno(0.78, 1.2, 207.7, 0, 0.96)
      + [golpe(0, "metal", [700, 900], -18, 0.2, 0.2, 2)], [filtro("lp", 2600), reverb(0.6, 0.22)], -9)
    g("cuerno_rio", "Gente del río: caracola que sube, limpia y larga", 2.6,
      [c for t, d, f, db in ((0.0, 0.8, 293.7, 0), (0.85, 1.5, 392.0, -1))
       for c in (tono(t, d, [(0, f * 0.9), (0.2, f), (1, f * 1.01)], db, "tri", [filtro("lp", 1800)], (5.0, 0.2), 0.2, 0.3),
                 tono(t, d, [(0, f * 2), (1, f * 2)], db - 14, "sine", (), (5.0, 0.2), 0.3, 0.3),
                 ruido(t, d, "rosa", db - 20, [filtro("bp", round(f * 3), 2.0)], 0.2, 0.3))],
      [reverb(0.75, 0.3)], -9)
    g("cuerno_grises", "Grises: cuerno de piedra muy grave con su eco en la montaña", 3.2,
      cuerno(0, 1.4, 87.3) + cuerno(1.6, 0.9, 87.3, -9, 0.97) + [bombo(0, -3), bombo(1.6, -12)],
      [filtro("lp", 1600), reverb(0.92, 0.38)], -8)


def silbidos():
    g("silbido_rastrojeros", "Rastrojeros: silbido de tres notas, la última arriba", 0.9,
      pitido(0, 0.14, [(0, 1700), (1, 1750)]) + pitido(0.2, 0.14, [(0, 1700), (1, 1750)])
      + pitido(0.42, 0.34, [(0, 1900), (0.4, 2600), (1, 2500)]), [reverb(0.35, 0.12)], -11, 2)
    g("silbido_rio", "Gente del río: trino de pájaro de ribera", 1.0,
      [c for i in range(6) for c in pitido(i * 0.11, 0.09, [(0, 2500 + (i % 2) * 500), (1, 3000 - (i % 2) * 400)], -i * 0.6)]
      + pitido(0.68, 0.22, [(0, 2200), (1, 3300)]), [reverb(0.45, 0.18)], -12, 2)
    g("silbido_grises", "Grises: dos silbidos graves y secos, que bajan", 1.1,
      pitido(0, 0.32, [(0, 1250), (1, 950)]) + pitido(0.45, 0.45, [(0, 1100), (0.2, 1150), (1, 720)]),
      [reverb(0.7, 0.26)], -11, 2)


def trabajos():
    g("hacha_lejana", "Hachazos lejanos en el bosque", 2.0,
      [c for i in range(3) for c in (golpe(i * 0.55, "madera", [130, 165], -i, 0.35, 0.35, 4),
                                     ruido(i * 0.55, 0.06, "marron", -8, [filtro("lp", 1200)], 0.05, 0.8))],
      [filtro("lp", 1500), reverb(0.85, 0.42)], -10, 3)
    g("pico_lejano", "Picos en la cantera, muy lejos", 2.0,
      [c for i, t in enumerate((0.0, 0.5, 1.15)) for c in (golpe(t, "metal", [820, 980], -6 - i, 0.25, 0.3, 1),
                                                           golpe(t, "piedra", [240, 300], -2 - i, 0.3, 0.25, 3))],
      [filtro("lp", 2200), reverb(0.9, 0.45)], -11, 3)
    g("remos_lejanos", "Remos y chapoteo río arriba", 2.2,
      [c for t in (0.0, 1.0) for c in (ruido(t + 0.1, 0.55, "rosa", -4, [filtro("bp", [500, 1100], 1.0)], 0.4, 0.5),
                                       golpe(t, "madera_hueca", [120, 150], -8, 0.25, 0.2, 6),
                                       granos(t + 0.35, 0.35, 45, [900, 2600], [8, 18], -12))],
      [filtro("lp", 2600), reverb(0.7, 0.3)], -12, 3)


def campamentos():
    g("campamento_rastrojeros", "Campamento rastrojero: sierra, latas y una risa", 2.6,
      [c for i in range(3) for c in (ruido(i * 0.36, 0.3, "rosa", -6, [filtro("bp", 1900 if i % 2 else 1400, 2.5)], 0.5, 0.3),)]
      + [golpe(t, "metal", [f, f + 300], -8, 0.2, 0.2, 2) for t, f in ((1.3, 1100), (1.45, 1400))]
      + [c for i in range(3) for c in grito(1.75 + i * 0.16, 0.13, 150 - i * 8, "a", [(0, 1.15), (1, 0.9)], -9)],
      [filtro("lp", 3200), reverb(0.4, 0.14)], -11, 2)
    g("campamento_rio", "Campamento del río: agua, redes y una tonadilla silbada", 2.8,
      [ruido(0, 2.6, "rosa", -14, [filtro("bp", [500, 800], 0.8), {"tipo": "tremolo", "hz": 3, "prof": 0.5}], 0.3, 0.4),
       granos(0.2, 0.6, 50, [1200, 3200], [6, 14], -10)]
      + [c for i, n in enumerate(("G5", "E5", "A5")) for c in flauta(1.1 + i * 0.35, 0.32, hz(n), -8)],
      [filtro("lp", 4500), reverb(0.45, 0.16)], -12, 2)
    g("campamento_grises", "Campamento gris: martillo en piedra y voces hondas", 2.8,
      [c for t in (0.0, 0.4, 0.8) for c in (golpe(t, "piedra", [200, 260], 0, 0.3, 0.3, 3),
                                            golpe(t, "metal", [1300, 1600], -14, 0.15, 0.15, 1))]
      + grito(1.5, 0.5, 80, "o", [(0, 1.0), (1, 0.9)], -6, 0.85, -12) + grito(2.05, 0.45, 72, "u", [(0, 1.1), (1, 0.85)], -8, 0.85, -12),
      [filtro("lp", 2800), reverb(0.65, 0.24)], -11, 2)


def carretas():
    def rueda(t, f):
        return [golpe(t, "madera_hueca", [f, round(f * 1.3)], -3, 0.25, 0.2, 6),
                ruido(t, 0.3, "marron", -7, [filtro("lp", 500)], 0.3, 0.4)]

    def chirrido(t, db):
        return tono(t, 0.3, [(0, 520), (0.5, 690), (1, 600)], db, "saw", [filtro("bp", 1500, 7.0)], (23, 0.7), 0.3, 0.4)

    def cascabel(t, db):
        return [golpe(t + k * 0.04, "metal", [2600 + k * 300, 3300 + k * 200], db - k * 3, 0.15, 0.12, 1) for k in range(3)]

    g("carreta_rueda", "Carreta en marcha: ruedas, tablas y un eje que chirría", 1.8,
      [c for i in range(4) for c in rueda(i * 0.4, 90 + (i % 2) * 25)] + [chirrido(0.25, -13), chirrido(1.05, -16)],
      [filtro("lp", 3200), reverb(0.3, 0.1)], -11, 3)
    g("carreta_sale", "La caravana arranca: restallido, cascabeles y ruedas", 2.0,
      [ruido(0.0, 0.08, "blanco", -2, [filtro("bp", 2600, 1.2)], 0.02, 0.8)] + cascabel(0.25, -9) + cascabel(0.6, -11)
      + [c for i in range(3) for c in rueda(0.75 + i * 0.36, 95)] + [chirrido(0.7, -12)],
      [filtro("lp", 6000), reverb(0.35, 0.12)], -10)
    g("carreta_llega", "La caravana llega: cascabeles, freno y un golpe de carga", 2.0,
      cascabel(0, -6) + cascabel(0.3, -8) + [chirrido(0.6, -10), golpe(1.15, "madera", [80, 100], 0, 0.45, 0.4, 8),
                                             golpe(1.25, "madera_hueca", [150, 180], -7, 0.3, 0.2, 4)]
      + [cuerda(hz(n), 1.3 + i * 0.12, 0.6, -10, 0.0, 0.5) for i, n in enumerate(["C5", "E5", "G5"])],
      [filtro("lp", 6000), reverb(0.35, 0.12)], -10)
    g("carreta_emboscada", "Emboscan la caravana: mugido ahogado, gritos y madera", 1.6,
      grito(0, 0.3, 200, "e", [(0, 1.0), (1, 1.4)]) + grito(0.3, 0.6, 85, "u", [(0, 1.2), (1, 0.8)], -2, 0.8)
      + [golpe(0.15, "madera", [90, 115], -2, 0.4, 0.3, 5), golpe(0.55, "metal", [900, 1200], -8, 0.3, 0.3, 2),
         granos(0.6, 0.6, 90, [600, 2800], [4, 14], -9)], [filtro("lp", 4000), reverb(0.3, 0.12)], -8)
    g("carreta_asaltada", "La carga por los suelos: cajas rotas y rueda que rueda sola", 2.2,
      [golpe(0, "madera", [75, 95], 0, 0.5, 0.45, 7), granos(0.02, 0.7, 130, [500, 3400], [3, 15], -6)]
      + [c for i, t in enumerate((0.5, 0.85, 1.15, 1.4, 1.6)) for c in (golpe(t, "madera_hueca", [110, 135], -6 - i * 3,
                                                                              0.3, 0.2, 5),)],
      [filtro("lp", 4200), reverb(0.4, 0.14)], -9)


def fiestas():
    r = random.Random(701)
    g("fiesta_vitores", "Fiesta: vítores de la plaza", 2.2,
      [c for t, f, v, db in ((0.0, 190, "e", 0), (0.1, 260, "a", -4), (0.3, 150, "o", -2), (0.9, 230, "e", -5),
                             (1.0, 175, "a", -3))
       for c in grito(t, 0.8, f, v, [(0, 1.0), (0.3, 1.35), (1, 1.05)], db)], [filtro("lp", 3600), reverb(0.55, 0.22)], -11, 2)
    g("fiesta_palmas", "Fiesta: palmas a compás y pandero", 2.4,
      [palmada(i * 0.3 + k * 0.012, -3 - k * 3 - (i % 2) * 3, 1400 + 300 * k + r.randint(-60, 60))
       for i in range(8) for k in range(3)] + [tambor(200, i * 0.6, -6) for i in range(4)],
      [filtro("lp", 5000), reverb(0.4, 0.15)], -11, 2)
    g("fiesta_brindis", "Te sirven la ración: jarras que chocan y una nota alegre", 1.4,
      [golpe(t, "metal", [f, f + 500], -4, 0.25, 0.25, 1) for t, f in ((0.0, 1900), (0.07, 2400))]
      + [golpe(0.02, "madera_hueca", [220, 260], -6, 0.2, 0.15, 3)]
      + [cuerda(hz(n), 0.25 + i * 0.13, 0.8, -6, 0.0, 0.5) for i, n in enumerate(["D5", "G5", "B5"])],
      [filtro("lp", 6500), reverb(0.3, 0.1)], -11)


def avisos():
    r = random.Random(707)
    g("faccion_trato", "Trato cerrado: palmada de manos y cuentas", 0.9,
      [palmada(0, 0, 900), golpe(0.02, "madera", [200, 240], -8, 0.15, 0.1, 3)]
      + [golpe(t, "metal", [f, f + 420], -9, 0.15, 0.12, 1) for t, f in ((0.22, 2300), (0.33, 2900), (0.47, 2600))],
      [filtro("lp", 6500), reverb(0.25, 0.08)], -11, 2)
    g("faccion_regalo", "Aceptan el regalo: fardo que cambia de manos y dos notas cálidas", 1.4,
      [ruido(0, 0.2, "marron", -6, [filtro("lp", 1200)], 0.2, 0.6)]
      + [cuerda(hz(n), 0.25 + i * 0.22, 0.9, -4, 0.0, 0.4) for i, n in enumerate(["E4", "A4"])],
      [filtro("lp", 4500), reverb(0.35, 0.12)], -11)
    g("faccion_saqueo", "Saqueas su campamento: lona rasgada, cacharros y un grito", 1.6,
      [ruido(0, 0.35, "rosa", -3, [filtro("bp", [900, 3000], 1.2)], 0.3, 0.3),
       golpe(0.3, "metal", [600, 800], -6, 0.4, 0.35, 2), golpe(0.45, "madera_hueca", [150, 190], -4, 0.3, 0.2, 4)]
      + grito(0.75, 0.55, 165, "e", [(0, 1.1), (0.3, 1.4), (1, 0.9)], -3), [filtro("lp", 4200), reverb(0.3, 0.12)], -9)
    g("faccion_tregua", "Tregua: hierro que se envaina y una flauta", 2.4,
      [ruido(0, 0.3, "blanco", -16, [filtro("bp", [4000, 2200], 4.0)], 0.3, 0.4), golpe(0.3, "metal", [900, 1100], -12, 0.2, 0.2, 1)]
      + [c for i, n in enumerate(("A4", "C5", "E5")) for c in flauta(0.55 + i * 0.4, 0.8, hz(n), -4)],
      [reverb(0.55, 0.22)], -11)
    g("rival_nombre", "Nace un rival: golpe de tambor y cuerda que se tensa", 2.0,
      [bombo(0, 0), tambor(120, 0.0, -4)] + [cuerda(hz(n), 0.35 + i * 0.05, 1.5, -5, 0.0, 0.35) for i, n in enumerate(["D3", "F3"])]
      + [tono(0.6, 1.1, [(0, 150), (1, 240)], -12, "saw", [filtro("lp", 1200)], (7, 0.3), 0.3, 0.3)],
      [filtro("lp", 3200), reverb(0.6, 0.22)], -10)
    g("rival_vuelve", "Vuelve un rival: tres golpes en el escudo cada vez más cerca", 1.8,
      [c for i in range(3) for c in (golpe(i * 0.42, "madera_hueca", [115, 135], -6 + i * 3, 0.35, 0.3, 4),
                                     golpe(i * 0.42, "metal", [620, 780], -14 + i * 3, 0.3, 0.3, 2))]
      + grito(1.2, 0.4, 125, "a", [(0, 1.0), (0.3, 1.35), (1, 1.1)], -2, 0.9), [filtro("lp", 3600), reverb(0.4, 0.15)], -9)
    g("guerra_tambores", "Entran en guerra: tambores graves a lo lejos", 2.6,
      [c for t, db in ((0.0, 0), (0.25, -4), (0.5, 0), (1.1, -2), (1.35, -5), (1.6, -1))
       for c in (bombo(t, db), tambor(95, t, db - 6))], [filtro("lp", 1400), reverb(0.85, 0.34)], -10)
    g("alianza_sellada", "Alianza: campanas y cuerda en mayor", 2.8,
      [campana(hz(n), i * 0.22, 2.0, -6 - i, 0.0) for i, n in enumerate(["C5", "E5", "G5"])]
      + [cuerda(hz(n), 0.8, 1.8, -8, 0.0, 0.4) for n in ("C3", "G3", "E4")], [filtro("lp", 6000), reverb(0.7, 0.26)], -11)
    g("paz_vuelve", "Vuelve la paz: flauta que desciende y descansa", 2.6,
      [c for i, n in enumerate(("G5", "E5", "D5", "C5")) for c in flauta(i * 0.4, 1.0 if i == 3 else 0.42, hz(n))],
      [reverb(0.7, 0.28)], -12)
    g("asalto_lejano", "Dos campamentos se pelean a lo lejos: cuerno apagado, hierros y voces", 2.8,
      cuerno(0, 0.9, 130.8, -4, 1.05)
      + [golpe(t, "metal", [f, f + 250], -12, 0.25, 0.25, 2) for t, f in ((0.9, 700), (1.25, 900), (1.5, 640), (2.0, 820))]
      + grito(1.1, 0.5, 140, "a", [(0, 1.0), (0.4, 1.3), (1, 0.9)], -10) + [bombo(1.8, -8)],
      [filtro("lp", 1300), reverb(0.9, 0.42)], -12, 2)
    g("vasallo_jura", "Un pueblo jura vasallaje: campana lenta y toque de cuerno", 3.0,
      [golpe(0, "campana", 392, 0, 1.3, 1.6, 4), golpe(0.7, "campana", 494, -3, 1.3, 1.6, 4)]
      + cuerno(1.2, 0.4, 196.0, -8) + cuerno(1.65, 1.0, 293.7, -8), [filtro("lp", 4200), reverb(0.7, 0.26)], -10)
    g("tributo_entrega", "Entregan el tributo: arcón que se abre, sacos y monedas", 1.6,
      [golpe(0, "madera_hueca", [100, 125], 0, 0.45, 0.35, 6), ruido(0.3, 0.3, "marron", -6, [filtro("lp", 800)], 0.2, 0.6)]
      + [golpe(0.6 + i * 0.09, "metal", [2100 + (i % 3) * 350, 2900 + (i % 3) * 300], -9, 0.15, 0.12, 1) for i in range(8)],
      [filtro("lp", 6500), reverb(0.3, 0.1)], -11)
    g("manada_paso", "Pasa una manada: trote de muchas pezuñas", 2.6,
      [golpe(max(0.0, i * 0.085 + r.uniform(-0.02, 0.02)), "madera", [r.randint(70, 110), r.randint(120, 170)],
             round(-10 + 8 * (1 - abs(i - 13) / 13.0), 1), 0.15, 0.12, 8) for i in range(27)]
      + [ruido(0, 2.4, "marron", -10, [filtro("lp", 350)], 0.45, 0.45)], [filtro("lp", 1800), reverb(0.5, 0.2)], -11, 2)


# ---------------------------------------------------------------- un tema por facción
def tema_rastrojeros():
    """La menor a 96, a trompicones: bordón, latas y tonada de cuerda áspera."""
    r = random.Random(711)
    capas, pulso = [], 60.0 / 96
    compas = pulso * 4
    ronda = [["A2", "A3", "C4", "E4"], ["A2", "A3", "C4", "E4"], ["G2", "G3", "B3", "D4"], ["E2", "G3", "B3", "E4"]]
    tonada = [["A4", "C5", "E5", "D5", "C5"], ["E5", "D5", "C5", "A4", "A4"], ["B4", "D5", "G5", "D5", "B4"],
              ["E5", "B4", "D5", "C5", "B4"]]
    for i in range(16):
        bajo, *notas = ronda[i % 4]
        t = 0.2 + i * compas
        for k, n in enumerate(notas):
            capas.append(colchon(hz(n), t, compas + 0.6, -25, (-0.4, 0.0, 0.4)[k]))
        for j in (0, 1.5, 2, 3):
            capas.append(cuerda(hz(bajo), t + j * pulso, 0.6, -8, -0.1, 0.3))
        for j in (0, 2):
            capas.append(bombo(t + j * pulso, -12))
        for j in (1, 2.75, 3.5):
            capas.append(tambor(310 if j == 2.75 else 250, t + j * pulso, -17, 0.35 if j > 2 else -0.35))
        if i >= 2:
            for j, n in zip((0, 0.75, 1.5, 2.5, 3), tonada[i % 4]):
                capas.append(cuerda(hz(n), t + j * pulso + r.uniform(-0.015, 0.015), 0.9, -7 + r.uniform(-2, 0.5), 0.15, 0.7))
    musica.guardar("musica_rastrojeros", "Tema de los Rastrojeros: cuerda áspera, latas y paso a trompicones",
                   round(0.2 + 16 * compas + 1.8, 1), capas, 0.45)


def tema_rio():
    """Fa mayor en compás de vaivén: arpa que ondula y flauta."""
    capas, pulso = [], 60.0 / 150
    compas = pulso * 6
    ronda = [["F2", "A3", "C4", "F4"], ["C3", "G3", "C4", "E4"], ["D3", "A3", "D4", "F4"], ["A#1", "A#3", "D4", "F4"]]
    frases = [[("A5", 0, 3), ("C6", 3, 3)], [("G5", 0, 2), ("E5", 2, 1), ("G5", 3, 3)], [("F5", 0, 3), ("A5", 3, 2)],
              [("D5", 0, 2), ("F5", 2, 1), ("C5", 3, 3)]]
    for i in range(16):
        bajo, *notas = ronda[i % 4]
        t = 0.2 + i * compas
        nb = hz("A1") * 2 ** (1 / 12) if bajo == "A#1" else hz(bajo)
        notas = [hz("A3") * 2 ** (1 / 12) if n == "A#3" else hz(n) for n in notas]
        for k, f in enumerate(notas):
            capas.append(colchon(round(f, 2), t, compas + 0.8, -24, (-0.4, 0.0, 0.4)[k]))
        capas.append(cuerda(round(nb, 2), t, 2.4, -8, 0.0, 0.25))
        for j, k in enumerate((0, 1, 2, 2, 1, 0)):
            capas.append(cuerda(round(notas[k] * (2 if j in (2, 3) else 1), 2), t + j * pulso, 1.0, -13, -0.3 if j < 3 else 0.3, 0.35))
        if 2 <= i < 15:
            for n, ini, d in frases[i % 4]:
                capas.append({"tipo": "osc", "forma": "sine", "freq": hz(n[0] + n[1]), "t": round(t + ini * pulso, 3),
                              "dur": round(d * pulso + 0.15, 3), "ganancia_db": -15, "pan": 0.1,
                              "vibrato": {"hz": 5.0, "semitonos": 0.15},
                              "env": {"puntos": [[0, 0], [0.09, 1], [round(d * pulso, 3), 0.7], [round(d * pulso + 0.15, 3), 0]]}})
    musica.guardar("musica_rio", "Tema de la Gente del río: arpa que ondula y flauta", round(0.2 + 16 * compas + 2.0, 1), capas, 0.7)


def tema_grises():
    """Do menor a 60: voces de piedra, yunque y tambor hondo."""
    r = random.Random(719)
    capas, compas = [], 4.0
    ronda = [["C2", "C3", "G3", "C4"], ["C2", "C3", "G3", "D4"], ["F2", "C3", "F3", "C4"], ["G2", "D3", "G3", "B3"]]
    canto = [["G3", "C4", "D4"], ["D4", "C4", "G3"], ["F4", "D4", "C4"], ["D4", "B3", "G3"]]
    for i in range(12):
        bajo, *notas = ronda[i % 4]
        t = 0.3 + i * compas
        for k, n in enumerate(notas):
            capas.append(colchon(hz(n), t, compas + 1.2, -17 - k, (0.0, -0.4, 0.4)[k]))
        capas.append(cuerda(hz(bajo), t, 3.8, -7, 0.0, 0.2))
        capas += [bombo(t, -8), bombo(t + 2.0, -13), tambor(80, t + 2.0, -14)]
        for j in (1.0, 3.0):
            capas.append(campana(hz("C6") if j == 1.0 else hz("G5"), t + j + r.uniform(-0.01, 0.01), 0.7, -24, 0.3))
        if 1 <= i < 11:
            for j, n in enumerate(canto[i % 4]):
                capas.append(cuerda(hz(n), t + j * 1.2, 1.8, -9, -0.15, 0.3))
    musica.guardar("musica_grises", "Tema de los Grises: bordón hondo, yunque y canto lento", round(0.3 + 12 * compas + 2.5, 1), capas, 0.85)


if __name__ == "__main__":
    cuernos()
    silbidos()
    trabajos()
    campamentos()
    carretas()
    fiestas()
    avisos()
    tema_rastrojeros()
    tema_rio()
    tema_grises()
