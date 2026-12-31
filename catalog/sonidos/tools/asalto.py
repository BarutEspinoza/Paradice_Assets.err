# © 2026 Byleem Codex.
# Compone las recetas de la etapa 6: campana de alarma, gritos, silbidos de orden, portón, golpes y roturas,
# bandidos, cuernos, perro, trampas, milicia, expediciones y la música de asalto en tres fases.
# Determinista:  python3 catalog/sonidos/tools/asalto.py
# (De musica.py solo toma las capas y `guardar`.)
import json
import random
import sys
from pathlib import Path

sys.dont_write_bytecode = True
import musica  # noqa: E402
from musica import bombo, campana, colchon, cuerda, hz, tambor  # noqa: E402

DIR = Path(__file__).resolve().parent.parent / "recetas"


def filtro(modo, corte, q=0.707):
    return {"tipo": "filtro", "modo": modo, "corte": corte, "q": q}


def reverb(sala, mezcla):
    return {"tipo": "reverb", "sala": sala, "mezcla": mezcla, "amortiguacion": 0.55}


def curva(pts):
    return {"puntos": [[round(t, 3), v] for t, v in pts]}


def ruido(t, dur, color, db, fx=(), ataque=0.1, cola=0.5):
    env = curva([(0, 0), (dur * ataque, 1), (dur * (1 - cola), 0.8), (dur, 0)])
    return {"tipo": "ruido", "color": color, "t": round(t, 3), "dur": round(dur, 3), "env": env, "ganancia_db": db,
            "fx": list(fx)}


def granos(t, dur, densidad, freq, ms, db, q=2.0):
    return {"tipo": "granos", "densidad": densidad, "freq_grano": freq, "dur_grano_ms": ms, "q": q, "grano": "ruido",
            "inicio": False, "ganancia_db": db, "t": round(t, 3), "dur": round(dur, 3)}


def golpe(t, material, freq, db, dec=1.0, dur=0.4, ms=3):
    return {"tipo": "modal", "material": material, "freq": freq, "t": round(t, 3), "dur": dur, "decaimiento": dec,
            "golpe_ms": ms, "ganancia_db": db}


def tono(t, dur, pts, db, forma="sine", fx=(), vib=None, ataque=0.1, cola=0.4):
    c = {"tipo": "osc", "forma": forma, "freq": curva([(p * dur, f) for p, f in pts]), "t": round(t, 3),
         "dur": round(dur, 3), "env": curva([(0, 0), (dur * ataque, 1), (dur * (1 - cola), 0.8), (dur, 0)]),
         "ganancia_db": db, "fx": list(fx)}
    if vib:
        c["vibrato"] = {"hz": vib[0], "semitonos": vib[1]}
    return c


def guardar(nombre, desc, dur, capas, fx, pico, variantes=1, categoria="asalto"):
    r = {"id": nombre, "categoria": categoria, "descripcion": desc, "duracion": dur, "variantes": variantes,
         "canales": 1, "pico_db": pico, "capas": capas, "fx": fx}
    (DIR / (nombre + ".json")).write_text(json.dumps(r, ensure_ascii=False, indent=1) + "\n")


# ---------------------------------------------------------------- voces, silbidos y cuernos
VOCAL = {"a": (730, 1150), "o": (500, 880), "e": (480, 1750), "u": (330, 750)}


def grito(t, dur, f, vocal, pts, db=0.0, esc=1.0, aire=-20):
    """Voz sin palabras: diente de sierra por dos formantes y algo de soplo."""
    f1, f2 = VOCAL[vocal]
    linea = [(p, f * k) for p, k in pts]
    capas = [tono(t, dur, linea, db + g, "saw", [filtro("bp", round(fm * esc), q)], (6.5, 0.45), 0.08, 0.35)
             for fm, q, g in ((f1, 3.0, 0), (f2, 4.0, -6), (2600, 5.0, -16))]
    capas.append(ruido(t, dur, "rosa", db + aire, [filtro("bp", round(f2 * esc), 1.2)], 0.1, 0.4))
    return capas


def pitido(t, dur, pts, db=0.0):
    """Silbido de dos dedos: tono puro con un soplo alrededor."""
    return [tono(t, dur, pts, db, "sine", (), None, 0.12, 0.25),
            ruido(t, dur, "blanco", db - 24, [filtro("bp", round(pts[0][1]), 6.0)], 0.15, 0.3)]


def cuerno(t, dur, f, db=0.0, sube=1.0):
    pts = [(0, f * 0.94), (0.12, f), (0.85, f * sube), (1, f * sube * 0.97)]
    return [tono(t, dur, pts, db, "saw", [filtro("lp", 900, 1.1)], (4.5, 0.12), 0.14, 0.3),
            tono(t, dur, [(p, x * 1.5) for p, x in pts], db - 11, "saw", [filtro("lp", 1500)], (4.5, 0.12), 0.2, 0.3),
            tono(t, dur, [(p, x * 0.5) for p, x in pts], db - 8, "tri", [filtro("lp", 500)], None, 0.14, 0.3),
            ruido(t, dur, "rosa", db - 26, [filtro("bp", 700, 1.0)], 0.2, 0.3)]


def campanas():
    r = random.Random(101)
    capas = []
    for i in range(9):      # rebato: rápido e irregular
        t = i * 0.3 + r.uniform(-0.015, 0.015)
        capas += [golpe(t, "campana", 587, -(i % 2) * 3, 0.9, 1.1, 2), golpe(t, "campana", 440, -9, 0.8, 1.0, 3),
                  golpe(t, "metal", 1760, -20, 0.2, 0.2, 1)]
    guardar("campana_alarma", "Campana de alarma a rebato", 3.6, capas, [filtro("lp", 6500), reverb(0.6, 0.2)], -7)
    guardar("campana_fin", "Fin de la alarma: tres campanadas lentas que se apagan", 3.6,
            [c for i, f in enumerate((440, 370, 294)) for c in
             (golpe(i * 0.75, "campana", f, -i * 2, 1.5, 2.0, 5), golpe(i * 0.75, "campana", f / 2, -12 - i, 1.3, 1.8, 6))],
            [filtro("lp", 4200), reverb(0.75, 0.28)], -11)


def gritos():
    guardar("grito_alarma", "Alguien da la voz: dos gritos agudos", 1.1,
            grito(0, 0.3, 270, "e", [(0, 1.0), (0.4, 1.35), (1, 1.2)])
            + grito(0.4, 0.55, 280, "a", [(0, 1.2), (0.25, 1.5), (1, 0.95)]), [filtro("lp", 3800), reverb(0.4, 0.14)], -9, 2)
    guardar("grito_milicia", "Grito de ánimo de la milicia", 1.0,
            grito(0, 0.7, 150, "o", [(0, 0.95), (0.3, 1.25), (1, 1.1)])
            + grito(0.05, 0.65, 188, "a", [(0, 1.0), (0.35, 1.2), (1, 0.95)], -5, 1.08), [filtro("lp", 3200), reverb(0.4, 0.14)], -10, 2)
    guardar("bandido_alerta", "Bandido: grito de aviso a los suyos", 0.7,
            grito(0, 0.5, 120, "e", [(0, 1.0), (0.35, 1.5), (1, 1.3)], 0, 0.88, -14), [filtro("lp", 3000), reverb(0.3, 0.1)], -9, 3)
    guardar("bandido_aviso", "Bandido: toma aire antes de golpear", 0.45,
            grito(0, 0.3, 100, "u", [(0, 0.9), (1, 1.25)], -6, 0.86, -4), [filtro("lp", 2600)], -12, 3)
    guardar("bandido_ataque", "Bandido: golpe de voz y filo que corta el aire", 0.45,
            grito(0, 0.22, 140, "a", [(0, 1.3), (1, 0.9)], -2, 0.9)
            + [ruido(0.03, 0.2, "rosa", -6, [filtro("bp", [1200, 2000], 1.4)], 0.5, 0.45)], [filtro("lp", 4000)], -10, 3)
    guardar("bandido_herido", "Bandido: quejido corto", 0.4,
            grito(0, 0.26, 150, "e", [(0, 1.35), (1, 0.85)], 0, 0.88), [filtro("lp", 2800), reverb(0.2, 0.06)], -11, 3)
    guardar("bandido_muerte", "Bandido: cae con un lamento y el golpe del cuerpo", 1.1,
            grito(0, 0.65, 135, "o", [(0, 1.2), (0.3, 1.05), (1, 0.6)], 0, 0.88)
            + [golpe(0.62, "madera_hueca", [75, 95], -4, 0.3, 0.25, 8), ruido(0.62, 0.3, "marron", -8, [filtro("lp", 500)], 0.05, 0.7)],
            [filtro("lp", 2600), reverb(0.25, 0.08)], -10, 2)
    guardar("bandido_rendido", "Bandido: se rinde, voz baja y arma al suelo", 1.2,
            grito(0, 0.5, 118, "u", [(0, 1.15), (1, 0.85)], -6, 0.9, -8)
            + [golpe(0.6, "metal", [900, 1100], -8, 0.4, 0.4, 2), golpe(0.75, "metal", [1100, 1300], -14, 0.3, 0.3, 1),
               golpe(0.62, "madera", [180, 220], -10, 0.2, 0.15, 3)], [filtro("lp", 4000), reverb(0.25, 0.1)], -12, 2)
    guardar("jefa_grito", "La jefa: grito largo y bronco que manda", 1.3,
            grito(0, 0.9, 175, "a", [(0, 0.9), (0.2, 1.35), (0.7, 1.25), (1, 0.8)], 0, 1.0, -10)
            + grito(0, 0.85, 88, "o", [(0, 1.0), (0.3, 1.2), (1, 0.85)], -7, 0.85), [filtro("lp", 3400), reverb(0.45, 0.16)], -8, 2)
    guardar("explorador_huye", "El explorador se asusta: chillido y pies que corren", 1.3,
            grito(0, 0.28, 210, "e", [(0, 1.0), (1, 1.5)])
            + [c for i in range(6) for c in (ruido(0.32 + i * 0.14, 0.08, "marron", -4 - i * 2, [filtro("lp", 900)], 0.1, 0.7),
                                             ruido(0.32 + i * 0.14, 0.05, "rosa", -16 - i * 2, [filtro("bp", 2200, 1.0)], 0.2, 0.6))],
            [filtro("lp", 4000), reverb(0.3, 0.1)], -11)
    guardar("celebracion", "La finca lo celebra: vítores y palmas", 2.6,
            [c for t, f, v, db in ((0.0, 180, "e", 0), (0.12, 250, "a", -3), (0.25, 140, "o", -2), (0.8, 270, "e", -4),
                                   (1.0, 165, "a", -1), (1.2, 215, "a", -3))
             for c in grito(t, 0.8, f, v, [(0, 1.0), (0.3, 1.45), (1, 1.15)], db)]
            + [ruido(0.3 + i * 0.13 + 0.02 * (i % 3), 0.05, "blanco", -10, [filtro("bp", 1600 + 300 * (i % 3), 1.5)], 0.05, 0.8)
               for i in range(15)], [filtro("lp", 4200), reverb(0.45, 0.18)], -9)


def ordenes():
    guardar("orden_reunir", "Silbido de reunir: sube dos veces", 0.85,
            pitido(0, 0.28, [(0, 1500), (1, 2300)]) + pitido(0.38, 0.34, [(0, 1600), (1, 2500)]), [reverb(0.35, 0.12)], -11)
    guardar("orden_mantener", "Silbido de mantener: una nota firme y larga", 0.85,
            pitido(0, 0.65, [(0, 1950), (0.1, 2050), (1, 2050)]), [reverb(0.35, 0.12)], -11)
    guardar("orden_replegar", "Silbido de replegar: tres que bajan", 1.0,
            [c for i in range(3) for c in pitido(i * 0.27, 0.22, [(0, 2500 - i * 220), (1, 1600 - i * 200)])],
            [reverb(0.35, 0.12)], -11)
    guardar("orden_atacar", "Silbido de atacar: corto, corto y arriba", 0.8,
            pitido(0, 0.09, [(0, 2100), (1, 2100)]) + pitido(0.14, 0.09, [(0, 2100), (1, 2100)])
            + pitido(0.28, 0.32, [(0, 2000), (0.3, 2900), (1, 2800)]), [reverb(0.35, 0.12)], -10)


def cuernos():
    guardar("cuerno_asalto", "Cuerno de guerra: el asalto llega", 2.8,
            cuerno(0, 0.7, 146.8) + cuerno(0.85, 1.6, 146.8, 0, 1.19) + [bombo(0, -4), bombo(0.85, -2)],
            [filtro("lp", 3200), reverb(0.8, 0.28)], -8)
    guardar("cuerno_retirada", "Cuerno de retirada: dos notas que caen", 2.4,
            cuerno(0, 0.75, 196.0) + cuerno(0.85, 1.2, 146.8, -2, 0.92), [filtro("lp", 2800), reverb(0.8, 0.3)], -10)
    guardar("aviso_asalto", "Aviso: tambor lejano y cuerno apagado", 2.8,
            [bombo(t, db) for t, db in ((0.0, -3), (0.45, -8), (1.3, -3), (1.75, -8))]
            + cuerno(0.9, 1.3, 110.0, -9, 0.97), [filtro("lp", 1500), reverb(0.85, 0.35)], -12)
    guardar("marcha_salida", "La tropa sale: redoble de marcha y pasos", 2.4,
            [c for i in range(8) for c in (tambor(190 if i % 2 else 150, i * 0.25, -4 if i % 4 == 0 else -9),
                                           ruido(i * 0.25 + 0.12, 0.08, "marron", -14, [filtro("lp", 900)], 0.1, 0.7))]
            + [tambor(230, 1.875, -10)] + cuerno(1.2, 0.9, 196.0, -12, 1.12), [filtro("lp", 3000), reverb(0.45, 0.16)], -11)
    guardar("expedicion_llega", "Vuelve la tropa: cuerno alegre y carro", 2.4,
            cuerno(0, 0.35, 196.0, -6) + cuerno(0.4, 0.35, 246.9, -6) + cuerno(0.8, 1.0, 293.7, -5)
            + [golpe(t, "madera_hueca", [110, 140], -12, 0.3, 0.2, 5) for t in (0.2, 0.75, 1.35, 1.9)],
            [filtro("lp", 3200), reverb(0.5, 0.18)], -11)
    guardar("derrota", "Golpe perdido: campanillas y cuerda que bajan", 2.6,
            [cuerda(hz(n), i * 0.35, 1.6, -6 - i, 0.0, 0.3) for i, n in enumerate(["E4", "C4", "A3", "E3"])]
            + [bombo(1.05, -8)], [filtro("lp", 3000), reverb(0.6, 0.22)], -13)


def maderas():
    guardar("porton_abrir", "Portón que se abre: bisagras de hierro y tablón pesado", 1.3,
            [tono(0.05, 0.8, [(0, 190), (0.4, 265), (1, 225)], -6, "saw", [filtro("bp", 900, 5.0)], (17, 0.9), 0.25, 0.3),
             ruido(0.0, 0.9, "marron", -8, [filtro("lp", 400)], 0.3, 0.4), golpe(0.0, "metal", [520, 640], -14, 0.2, 0.2, 2),
             golpe(0.95, "madera", [85, 105], -2, 0.4, 0.3, 6)], [filtro("lp", 3500), reverb(0.3, 0.1)], -10, 2)
    guardar("porton_cerrar", "Portón que se cierra con un golpe hondo", 1.0,
            [tono(0.0, 0.4, [(0, 250), (1, 180)], -10, "saw", [filtro("bp", 850, 5.0)], (19, 0.8), 0.3, 0.3),
             golpe(0.42, "madera", [78, 96], 0, 0.5, 0.45, 8), golpe(0.42, "madera_hueca", [130, 160], -5, 0.4, 0.3, 4),
             ruido(0.42, 0.18, "marron", -6, [filtro("lp", 700)], 0.05, 0.8)], [filtro("lp", 3500), reverb(0.35, 0.12)], -8, 2)
    guardar("porton_tranca", "La tranca cae en sus hierros", 0.6,
            [ruido(0.0, 0.14, "rosa", -12, [filtro("bp", 800, 2.0)], 0.6, 0.3), golpe(0.15, "madera", [210, 250], -2, 0.3, 0.25, 3),
             golpe(0.15, "metal", [700, 860], -9, 0.35, 0.3, 1), golpe(0.24, "metal", [760, 900], -15, 0.25, 0.2, 1)],
            [filtro("lp", 5000), reverb(0.25, 0.08)], -11, 2)
    guardar("golpe_porton", "Golpe en el portón: tablón grueso y herrajes que tiemblan", 0.8,
            [golpe(0, "madera", [68, 88], 0, 0.55, 0.5, 6), golpe(0, "madera_hueca", [120, 150], -6, 0.4, 0.3, 3),
             golpe(0.02, "metal", [480, 620], -15, 0.3, 0.3, 2), ruido(0, 0.09, "marron", -5, [filtro("lp", 1200)], 0.05, 0.8)],
            [filtro("lp", 3000), reverb(0.3, 0.12)], -6, 4)
    guardar("golpe_puerta", "Golpe en una puerta: la hoja retumba y el pestillo salta", 0.6,
            [golpe(0, "madera_hueca", [160, 200], 0, 0.35, 0.3, 3), golpe(0.03, "metal", [1200, 1500], -17, 0.12, 0.1, 1),
             golpe(0.05, "madera", [240, 290], -10, 0.2, 0.15, 2), ruido(0, 0.06, "rosa", -9, [filtro("lp", 2500)], 0.05, 0.8)],
            [filtro("lp", 4200), reverb(0.25, 0.09)], -8, 4)
    guardar("golpe_empalizada", "Golpe en troncos: seco y con astillas", 0.55,
            [golpe(0, "madera", [110, 140], 0, 0.3, 0.3, 5), ruido(0, 0.07, "marron", -4, [filtro("lp", 1600)], 0.05, 0.8),
             granos(0.02, 0.18, 70, [1800, 4200], [2, 7], -13)], [filtro("lp", 5000), reverb(0.2, 0.07)], -8, 4)
    guardar("golpe_fuerte", "Golpe de la jefa: tremendo, la madera cruje entera", 1.0,
            [bombo(0, -2), golpe(0, "madera", [60, 74], 0, 0.6, 0.6, 9), golpe(0.01, "madera_hueca", [105, 125], -4, 0.5, 0.4, 4),
             granos(0.03, 0.45, 110, [700, 3200], [3, 12], -9), ruido(0, 0.15, "marron", -3, [filtro("lp", 900)], 0.05, 0.8)],
            [filtro("lp", 4000), reverb(0.4, 0.15)], -4, 3)
    for nombre, desc, f, dur, hierro in (("porton_rompe", "El portón revienta y caen tablones y hierros", 62, 2.0, True),
                                         ("madera_rompe", "Madera que se parte y cae en astillas", 130, 1.3, False),
                                         ("empalizada_rompe", "La empalizada cede: troncos que crujen y ruedan", 90, 1.7, False)):
        r = random.Random(f)
        capas = [golpe(0, "madera", [f, round(f * 1.25)], 0, 0.5, 0.5, 7), granos(0.0, 0.5, 160, [500, 3800], [3, 16], -4),
                 ruido(0, 0.3, "marron", -3, [filtro("lp", 1400)], 0.03, 0.8)]
        for i in range(7):
            capas.append(golpe(0.18 + i * (dur - 0.7) / 7 + r.uniform(0, 0.06), "madera_hueca",
                               [r.randint(f, f * 3), r.randint(f * 3, f * 4)], -6 - i * 1.5, 0.3, 0.25, 3))
        if hierro:
            capas += [golpe(t, "metal", [430, 700], -12, 0.5, 0.45, 2) for t in (0.05, 0.5, 0.9)]
        guardar(nombre, desc, dur, capas, [filtro("lp", 5200), reverb(0.4, 0.14)], -5 if hierro else -7, 3)
    guardar("reparar_pieza", "Reparación: dos martillazos y una tabla que encaja", 0.8,
            [golpe(0, "madera", [280, 340], 0, 0.25, 0.18, 2), golpe(0.2, "madera", [320, 390], -3, 0.25, 0.18, 2),
             golpe(0.2, "metal", [2000, 2400], -16, 0.15, 0.12, 1), ruido(0.36, 0.2, "rosa", -14, [filtro("bp", 1300, 2.0)], 0.3, 0.4),
             golpe(0.58, "madera_hueca", [150, 180], -4, 0.3, 0.18, 3)], [filtro("lp", 5500), reverb(0.25, 0.08)], -11, 3)


def otros():
    ladrido = lambda t, f, db: (grito(t, 0.14, f, "a", [(0, 1.0), (0.3, 1.45), (1, 0.85)], db, 0.95, -8)
                                + [ruido(t, 0.05, "rosa", db - 6, [filtro("bp", 1400, 1.0)], 0.05, 0.6)])
    guardar("perro_ladra", "El perro guardián ladra la alarma", 1.3,
            ladrido(0, 290, 0) + ladrido(0.24, 310, -1) + ladrido(0.62, 280, 0) + ladrido(0.86, 300, -2),
            [filtro("lp", 3600), reverb(0.35, 0.12)], -8, 3)
    guardar("perro_grune", "El perro gruñe: ha olido algo", 1.0,
            [tono(0, 0.9, [(0, 72), (0.6, 92), (1, 80)], 0, "saw", [filtro("bp", 420, 1.4)], (27, 1.6), 0.25, 0.25),
             ruido(0, 0.9, "marron", -12, [filtro("lp", 500), {"tipo": "tremolo", "hz": 28, "prof": 0.7}], 0.3, 0.3)],
            [filtro("lp", 2200)], -13, 3)
    guardar("trampa_lazo", "El lazo salta: cuerda que silba y aprieta", 0.8,
            [golpe(0, "madera", [260, 310], -8, 0.15, 0.1, 2), ruido(0.02, 0.25, "rosa", 0, [filtro("bp", 2200, 2.0)], 0.6, 0.3),
             tono(0.24, 0.35, [(0, 160), (0.2, 240), (1, 150)], -6, "tri", (), (22, 0.8), 0.05, 0.5),
             granos(0.24, 0.3, 90, [500, 1300], [4, 10], -10)], [filtro("lp", 5000)], -9, 2)
    guardar("trampa_cepo", "El cepo se cierra de golpe", 0.7,
            [golpe(0, "metal", [950, 1150], 0, 0.45, 0.5, 1), golpe(0.008, "metal", [1700, 2100], -6, 0.25, 0.3, 1),
             golpe(0, "madera_hueca", [110, 130], -8, 0.2, 0.15, 4), ruido(0, 0.04, "blanco", -6, [filtro("hp", 2500)], 0.02, 0.8)],
            [filtro("lp", 7000), reverb(0.25, 0.1)], -7, 2)
    guardar("estacas_pincha", "Foso y estacas: pisotón, madera afilada y tierra", 0.7,
            [ruido(0, 0.2, "marron", 0, [filtro("lp", 800)], 0.1, 0.6), golpe(0.04, "madera", [330, 420], -6, 0.15, 0.12, 2),
             golpe(0.12, "madera", [280, 360], -10, 0.15, 0.12, 2), granos(0.08, 0.4, 50, [600, 2200], [4, 12], -12)],
            [filtro("lp", 4200), reverb(0.2, 0.07)], -10, 3)
    guardar("saqueo", "Manos que revuelven un cofre y se llevan cosas", 0.9,
            [golpe(0, "madera_hueca", [150, 190], -4, 0.3, 0.2, 4), granos(0.1, 0.6, 40, [500, 2000], [8, 20], -8)]
            + [golpe(t, "metal", [f, f + 400], -12, 0.15, 0.12, 1) for t, f in ((0.2, 2200), (0.34, 2800), (0.55, 2500))],
            [filtro("lp", 5500), reverb(0.25, 0.08)], -10, 3)
    guardar("botin_recuperado", "Lo robado vuelve: monedas y cuerda alegre", 1.8,
            [golpe(t, "metal", [f, f + 500], -10, 0.2, 0.2, 1) for t, f in ((0.0, 2500), (0.09, 3100), (0.17, 2800))]
            + [cuerda(hz(n), 0.25 + i * 0.16, 1.1, -5, 0.0, 0.45) for i, n in enumerate(["G4", "B4", "D5", "G5"])],
            [filtro("lp", 6000), reverb(0.4, 0.15)], -11)
    guardar("armar_equipo", "Coger armas del armero: hierro, correas y madera", 1.0,
            [golpe(0, "madera_hueca", [140, 170], -5, 0.25, 0.18, 4), golpe(0.14, "metal", [1400, 1800], -4, 0.35, 0.3, 1),
             ruido(0.32, 0.22, "rosa", -8, [filtro("bp", 900, 1.5)], 0.3, 0.4), golpe(0.6, "metal", [2000, 2600], -10, 0.2, 0.2, 1),
             ruido(0.62, 0.2, "marron", -10, [filtro("lp", 1200)], 0.2, 0.5)], [filtro("lp", 6000), reverb(0.25, 0.08)], -12, 3)
    guardar("alistar", "Alistamiento: golpe en el escudo y redoble corto", 1.1,
            [golpe(0, "madera_hueca", [120, 140], 0, 0.45, 0.35, 4), golpe(0, "metal", [620, 760], -8, 0.4, 0.4, 2)]
            + [tambor(200, 0.4 + i * 0.09, -12 + i * 2) for i in range(4)] + [bombo(0.8, -6)],
            [filtro("lp", 4500), reverb(0.4, 0.14)], -11)


# ---------------------------------------------------------------- música de asalto (tres fases)
def aviso_musica():
    """Re menor a 84: pedal grave, tambor que se acerca y llamadas de cuerda."""
    r = random.Random(131)
    capas, pulso = [], 60.0 / 84
    compas = pulso * 4
    ronda = [["D2", "D3", "A3", "D4"], ["D2", "D3", "A3", "E4"], ["D2", "F3", "A3", "D4"], ["C2", "E3", "G3", "C4"]]
    for i in range(12):
        bajo, *notas = ronda[i % 4]
        t = 0.1 + i * compas
        fuerza = min(i, 8)
        for k, n in enumerate(notas):
            capas.append(colchon(hz(n), t, compas + 0.8, -22 + fuerza * 0.4, (0.0, -0.4, 0.4)[k]))
        capas.append(cuerda(hz(bajo), t, compas, -9, 0.0, 0.2))
        capas += [bombo(t, -12 + fuerza * 0.7), bombo(t + 0.3, -18 + fuerza * 0.7), bombo(t + 2 * pulso, -15 + fuerza * 0.7)]
        if i >= 4:
            for j in range(8):
                capas.append(tambor(140 if j % 2 == 0 else 190, t + j * pulso / 2, -24 + fuerza + (3 if j == 0 else 0), 0.3 if j % 2 else -0.3))
        if i % 4 == 2:
            for j, n in zip((0, 1, 1.5), ("A4", "D5", "A4")):
                capas.append(campana(hz(n), t + j * pulso + r.uniform(-0.01, 0.01), 2.2, -16, r.uniform(-0.3, 0.3)))
    musica.guardar("musica_asalto_aviso", "Asalto, llegada: tambor que se acerca y pedal grave",
                   round(0.1 + 12 * compas + 1.8, 1), capas, 0.65)


def combate_musica():
    """Re frigio a 138: tambores en semicorcheas, bajo que empuja y motivo agudo."""
    r = random.Random(137)
    capas, pulso = [], 60.0 / 138
    compas = pulso * 4
    ronda = [["D2", "D3", "F3", "A3"], ["D2", "D3", "F3", "A3"], ["F2", "C3", "F3", "A3"], ["E2", "B3", "E3", "G3"]]
    motivo = [["D5", "D5", "F5", "E5", "D5"], ["A4", "D5", "F5", "A5", "F5"], ["C5", "F5", "A5", "G5", "F5"], ["E5", "G5", "F5", "E5", "D5"]]
    for i in range(24):
        bajo, *notas = ronda[i % 4]
        t = 0.1 + i * compas
        for k, n in enumerate(notas):
            capas.append(colchon(hz(n), t, compas + 0.3, -23, (-0.4, 0.0, 0.4)[k]))
        for j in range(8):
            capas.append(cuerda(hz(bajo) * (2 if j in (3, 6) else 1), t + j * pulso / 2, 0.35, -7 if j % 2 == 0 else -11, 0.0, 0.35))
        for j in (0, 1.5, 2, 3):
            capas.append(bombo(t + j * pulso, -6 if j in (0, 2) else -11))
        for j in range(16):
            if j % 4 == 2 or (j % 2 == 1 and i % 2 == 1):
                capas.append(tambor(230 if j % 4 == 2 else 170, t + j * pulso / 4, -12 if j % 4 == 2 else -18, 0.3 if j % 4 == 2 else -0.3))
        if 2 <= i and not 14 <= i < 16:
            for j, n in zip((0, 0.5, 1, 2, 3), motivo[i % 4]):
                capas.append(cuerda(hz(n), t + j * pulso + r.uniform(-0.008, 0.008), 0.7, -8 + r.uniform(-1.5, 0.5),
                                    0.2 if i % 8 < 4 else -0.2, 0.55))
        if i % 8 == 7:
            capas += [tambor(150 + 25 * j, t + (2 + j * 0.25) * pulso, -10 + j * 0.5) for j in range(8)]
    musica.guardar("musica_asalto_combate", "Asalto, combate: tambores rápidos y bajo que empuja",
                   round(0.1 + 24 * compas + 1.2, 1), capas, 0.4)


def fin_musica():
    """Re menor que resuelve en re mayor: los tambores se apagan y queda la cuerda."""
    capas, compas = [], 3.0
    ronda = [["A#1", "D3", "F3", "A#3"], ["C2", "E3", "G3", "C4"], ["D2", "D3", "A3", "D4"], ["G2", "D3", "G3", "B3"],
             ["D2", "D3", "F#3", "A3"]]
    frases = [["F5", "D5", "A#4"], ["E5", "C5", "G4"], ["D5", "A4", "F4"], ["D5", "B4", "G4"], ["A4", "D5", "F#5"]]
    for i, (bajo, *notas) in enumerate(ronda):
        t = 0.2 + i * compas
        for k, n in enumerate(notas):
            capas.append(colchon(_hz(n), t, compas + (3.0 if i == 4 else 1.0), -19, (-0.4, 0.0, 0.4)[k]))
        capas.append(cuerda(_hz(bajo), t, 3.5, -8, 0.0, 0.25))
        for j, n in enumerate(frases[i]):
            capas.append(cuerda(_hz(n), t + j * 0.7, 2.2, -9, 0.15, 0.4))
        if i < 3:
            capas += [bombo(t, -9 - i * 4), bombo(t + 1.5, -13 - i * 4)]
    capas += [campana(_hz(n), 0.2 + 4 * compas + 2.1 + k * 0.15, 3.0, -15, 0.0) for k, n in enumerate(["D5", "F#5", "A5"])]
    musica.guardar("musica_asalto_fin", "Asalto, rematada o retirada: los tambores se apagan y resuelve",
                   round(0.2 + 5 * compas + 3.0, 1), capas, 0.7)


def _hz(n):     # admite sostenidos: "A#3"
    return round(hz(n[0] + n[-1]) * 2 ** (1 / 12), 2) if "#" in n else hz(n)


if __name__ == "__main__":
    campanas()
    gritos()
    ordenes()
    cuernos()
    maderas()
    otros()
    aviso_musica()
    combate_musica()
    fin_musica()
