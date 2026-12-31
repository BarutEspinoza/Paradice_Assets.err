# © 2026 Byleem Codex.
# Compone las recetas de la etapa 2 (lluvia, truenos, viento, nieve, hielo, fuego, ambientes y músicas de estación).
# Determinista:  python3 catalog/sonidos/tools/clima.py
import json
import random

from musica import DIR, pieza

PLANA = {"a": 0.01, "d": 0, "s": 1, "r": 0.01}


def filtro(modo, corte, q=0.707, lfo=None):
    f = {"tipo": "filtro", "modo": modo, "corte": corte, "q": q}
    if lfo:
        f["lfo"] = {"hz": lfo[0], "octavas": lfo[1], "azar": True}
    return f


def tremolo(hz, prof):
    return {"tipo": "tremolo", "hz": hz, "prof": prof, "azar": True}


def reverb(sala, mezcla, amort=0.55):
    return {"tipo": "reverb", "sala": sala, "mezcla": mezcla, "amortiguacion": amort}


def ruido(color, db, fx, pan=0.0, env=None, **k):
    return {"tipo": "ruido", "color": color, "ganancia_db": db, "env": env or PLANA, "fx": fx, "pan": pan, **k}


def granos(densidad, freq, ms, db, pan=0.0, q=2.0, grano="ruido", env=None, **k):
    c = {"tipo": "granos", "densidad": densidad, "freq_grano": freq, "dur_grano_ms": ms, "q": q, "grano": grano,
         "inicio": False, "ganancia_db": db, "pan": pan, **k}
    if env:
        c["env"] = env
    return c


def guardar(nombre, categoria, desc, dur, capas, fx, pico, bucle=0.0, variantes=1, canales=2):
    r = {"id": nombre, "categoria": categoria, "descripcion": desc, "duracion": dur, "variantes": variantes,
         "canales": canales, "pico_db": pico}
    if bucle:
        r.update(loop=True, crossfade=bucle)
    r.update(capas=capas, fx=fx)
    (DIR / (nombre + ".json")).write_text(json.dumps(r, ensure_ascii=False, indent=1) + "\n")


# ---------------------------------------------------------------- lluvia (sin brillo arriba de 5-6 kHz: suave)
guardar("lluvia_suave", "ambiente", "Lluvia fina sobre hojas y tierra (bucle)", 16, [
    ruido("rosa", -8, [filtro("hp", 900), filtro("lp", 4200)], -0.3),
    ruido("rosa", -11, [filtro("bp", 2600, 0.5), tremolo(0.7, 0.25)], 0.35),
    granos(45, [1400, 5000], [2, 8], -6, -0.25, 3.0),
    granos(14, [500, 1400], [6, 18], -10, 0.3, 5.0, "burbuja"),
], [filtro("lp", 6000)], -16, 2.0)

guardar("lluvia_fuerte", "ambiente", "Aguacero: cortina densa y salpicaduras (bucle)", 16, [
    ruido("rosa", -3, [filtro("hp", 450), filtro("lp", 5200), tremolo(0.45, 0.2)], -0.35),
    ruido("rosa", -4, [filtro("hp", 700), filtro("lp", 4500), tremolo(0.33, 0.2)], 0.35),
    ruido("marron", -9, [filtro("lp", 320)]),
    granos(220, [900, 4500], [2, 9], -7, 0.1, 2.0),
    granos(30, [350, 1100], [8, 24], -11, -0.2, 4.0, "burbuja"),
], [filtro("lp", 6000), reverb(0.2, 0.08)], -12, 2.0)

guardar("lluvia_tejado", "ambiente", "Lluvia oída bajo techo: repiqueteo apagado en el tejado (bucle)", 16, [
    ruido("rosa", -10, [filtro("lp", 900)]),
    ruido("marron", -8, [filtro("lp", 260), tremolo(0.5, 0.25)]),
    granos(42, [220, 750], [8, 26], -4, -0.3, 7.0),
    granos(28, [300, 1000], [6, 20], -6, 0.35, 6.0),
    granos(3, [180, 380], [20, 45], -9, 0.1, 9.0),
], [filtro("lp", 2200), reverb(0.3, 0.14)], -14, 2.0)

# ---------------------------------------------------------------- truenos (mono, para no pesar)
guardar("trueno_cercano", "clima", "Trueno cercano: chasquido y retumbo que rueda", [3.6, 4.2], [
    granos([500, 800], [600, 5000], [2, 12], -5, q=1.2, env={"puntos": [[0, 1], [0.12, 0.7], [0.45, 0]]}, dur=0.5),
    ruido("blanco", -6, [filtro("lp", {"de": 6000, "a": 500, "t": 0.5})], env={"a": 0.004, "caida": 0.5}),
    ruido("marron", 0, [filtro("lp", {"de": 900, "a": 110, "t": 3.0}), tremolo([4, 7], 0.55)],
          env={"puntos": [[0, 0], [0.03, 1], [0.5, 0.6], [[0.9, 1.3], 0.8], [3.5, 0]]}),
    ruido("marron", -4, [filtro("lp", 90)], env={"a": 0.05, "caida": 3.2}),
], [filtro("lp", 7000), reverb(0.7, 0.22)], -5, variantes=3, canales=1)

guardar("trueno_lejano", "clima", "Trueno lejano: retumbo grave y lento", [4.0, 4.6], [
    ruido("marron", 0, [filtro("lp", {"de": 260, "a": 90, "t": 3.5}), tremolo([2, 4], 0.6)],
          env={"puntos": [[0, 0], [[0.4, 0.8], 0.8], [[1.3, 1.8], 1], [4.0, 0]]}),
    ruido("rosa", -13, [filtro("bp", 210, 0.8), tremolo([3, 5], 0.7)],
          env={"puntos": [[0, 0], [0.9, 1], [3.6, 0]]}),
], [filtro("lp", 600), reverb(0.85, 0.35)], -10, variantes=3, canales=1)


# ---------------------------------------------------------------- viento (tres fuerzas y ventisca)
def viento(nombre, desc, corte, q, silbido, grave, pico, extra=()):
    capas = [
        ruido("rosa", 0, [filtro("bp", corte, q, (0.13, 0.7))], -0.4),
        ruido("rosa", -3, [filtro("bp", corte * 1.5, q, (0.19, 0.7)), tremolo(0.23, 0.5)], 0.4),
        ruido("marron", grave, [filtro("lp", 240, 0.8, (0.11, 0.6))]),
    ]
    if silbido is not None:
        capas.append(ruido("blanco", silbido, [filtro("bp", corte * 2.6, 9, (0.17, 0.5)), tremolo(0.31, 0.85)], 0.2))
    guardar(nombre, "ambiente", desc, 20, capas + list(extra), [filtro("lp", 4200), reverb(0.4, 0.14)], pico, 3.0)


viento("viento_brisa", "Brisa suave (bucle)", 340, 0.9, None, -9, -18)
viento("viento_fuerte", "Viento fuerte con rachas (bucle)", 480, 1.6, -20, -4, -13)
viento("viento_vendaval", "Vendaval: rachas, silbido y empuje grave (bucle)", 640, 2.0, -12, 0, -10)
viento("ventisca", "Ventisca: viento blanco, silbido y nieve que azota (bucle)", 760, 2.4, -9, -1, -10, [
    ruido("blanco", -10, [filtro("hp", 1800), filtro("lp", 6000), tremolo(0.6, 0.6)], -0.2),
    granos(160, [2000, 6000], [1, 5], -12, 0.3, 1.5),
])

# ---------------------------------------------------------------- nieve profunda, hielo, fuego y agua
guardar("paso_nieve_profunda", "pasos", "Paso hundido en nieve profunda: crujido largo y sordo", [0.42, 0.5], [
    granos([700, 1100], [400, 2400], [3, 10], 0, q=1.6,
           env={"puntos": [[0, 0], [0.07, 0.8], [0.15, 0.55], [[0.22, 0.28], 1], [0.42, 0]]},
           fx=[filtro("lp", [2600, 3400])]),
    ruido("rosa", [-8, -6], [filtro("bp", [550, 800], 0.9)], env={"puntos": [[0, 0], [0.08, 1], [0.24, 0.6], [0.4, 0]]}),
    ruido("marron", -3, [filtro("lp", 170)], env={"a": 0.03, "caida": 0.24}),
], [], -9, variantes=6, canales=1)

guardar("hielo_cruje", "clima", "Hielo que cruje: chasquidos y quejido grave", [1.3, 1.7], [
    granos([30, 60], [1500, 6000], [1, 5], -4, q=4.0, env={"puntos": [[0, 1], [0.3, 0.3], [0.7, 0.8], [1.0, 0]]}),
    {"tipo": "modal", "material": "cristal", "freq": [320, 520], "t": [0.02, 0.08], "decaimiento": 0.5, "golpe_ms": 2,
     "ganancia_db": -6},
    {"tipo": "osc", "forma": "sine", "freq": {"de": [280, 420], "a": [70, 110], "t": 0.5}, "t": 0.25, "dur": 0.8,
     "env": {"puntos": [[0, 0], [0.05, 1], [0.8, 0]]}, "ganancia_db": -8},
    ruido("marron", -10, [filtro("lp", 200)], env={"a": 0.01, "caida": 0.6}),
], [reverb(0.45, 0.2)], -8, variantes=4, canales=1)

guardar("fuego_grande", "ambiente", "Incendio: rugido, siseo y madera que estalla (bucle)", 10, [
    ruido("marron", -5, [filtro("lp", 420), tremolo(3.2, 0.45)], -0.2),
    ruido("marron", -7, [filtro("lp", 750), tremolo(1.3, 0.5)], 0.25),
    ruido("rosa", -17, [filtro("bp", 2100, 0.6), tremolo(2.1, 0.6)]),
    granos(28, [900, 6000], [1, 9], -4, -0.35, 1.6),
    granos(34, [2200, 7500], [0.5, 3], -11, 0.4, 2.5),
    granos(3, [200, 800], [12, 36], -4, 0.1, 4.0),
], [filtro("lp", 9000), reverb(0.25, 0.1)], -8, 1.2)

guardar("apagar_agua", "clima", "Apagar con agua: golpe de agua, siseo de vapor y goteo", [1.6, 1.9], [
    ruido("rosa", -3, [filtro("lp", 1400)], env={"a": 0.006, "caida": 0.22}),
    ruido("blanco", 0, [filtro("hp", 2200), filtro("lp", {"de": 8000, "a": 3500, "t": 1.4}), tremolo([9, 14], 0.45)],
          env={"puntos": [[0, 0], [0.04, 1], [0.5, 0.45], [1.5, 0]]}),
    granos([40, 70], [350, 1500], [8, 28], -8, q=5.0, grano="burbuja", env={"puntos": [[0, 1], [0.8, 0.2], [1.4, 0]]}),
], [filtro("lp", 7500)], -8, variantes=3, canales=1)


# ---------------------------------------------------------------- ambientes de estación (día y noche)
def brisa(db, corte):
    return [ruido("rosa", db, [filtro("lp", corte, 0.8, (0.11, 0.8)), tremolo(0.19, 0.3)], -0.5),
            ruido("rosa", db - 2, [filtro("lp", corte * 1.3, 0.8, (0.07, 0.8)), tremolo(0.12, 0.3)], 0.5)]


def nota(t, de, a, dur, db, pan, forma="sine"):
    return {"tipo": "osc", "forma": forma, "freq": {"de": round(de), "a": round(a), "t": round(dur * 0.8, 3)},
            "t": round(t, 3), "dur": dur, "env": {"puntos": [[0, 0], [dur * 0.25, 1], [dur, 0]]},
            "ganancia_db": db, "pan": pan}


def cantos(r, cuantos, dur, base, db, silabas, largo, paso, salto):
    """Grupos de sílabas cortas (pájaros, ranas...) repartidos por el bucle sin pisar los bordes."""
    capas = []
    for i in range(cuantos):
        t = 1.0 + (dur - 3.5) * (i + r.uniform(0.1, 0.8)) / cuantos
        f, pan = r.uniform(*base), round(r.uniform(-0.6, 0.6), 2)
        g = db + r.uniform(-4, 0)
        for k in range(r.randint(*silabas)):
            fk = f * (1 + 0.04 * k)
            capas.append(nota(t + k * paso, fk, fk * salto, largo, round(g, 1), pan))
    return capas


def graznidos(r, cuantos, dur, db):
    capas = []
    for i in range(cuantos):
        t = 2.0 + (dur - 5.0) * (i + r.uniform(0.1, 0.7)) / cuantos
        pan = round(r.uniform(-0.6, 0.6), 2)
        for k in range(r.randint(2, 3)):
            capas.append({"tipo": "fm", "freq": {"de": 620, "a": 470, "t": 0.2}, "ratio": 0.51, "indice": 2.2,
                          "t": round(t + 0.42 * k, 3), "dur": 0.24, "env": {"puntos": [[0, 0], [0.04, 1], [0.24, 0]]},
                          "ganancia_db": db, "pan": pan, "fx": [filtro("bp", 1100, 1.2)]})
    return capas


def ambiente(nombre, desc, capas, pico, lp=6500):
    guardar(nombre, "ambiente", desc, 24, capas, [reverb(0.5, 0.18), filtro("lp", lp)], pico, 3.0)


r = random.Random(41)
ambiente("ambiente_primavera_dia", "Primavera de día: brisa y muchos pájaros (bucle)",
         brisa(-6, 800) + cantos(r, 11, 24, (2100, 3600), -9, (2, 5), 0.11, 0.15, 0.84), -14)
r = random.Random(42)
ambiente("ambiente_primavera_noche", "Primavera de noche: ranas y aire quieto (bucle)",
         brisa(-8, 500) + cantos(r, 9, 24, (620, 980), -8, (2, 4), 0.09, 0.14, 1.25)
         + [granos(4, [500, 1100], [6, 16], -18, 0.2, 6.0, "burbuja")], -16)
r = random.Random(43)
ambiente("ambiente_verano_dia", "Verano de día: chicharras, aire cálido y algún pájaro (bucle)",
         brisa(-10, 600) + [
             ruido("blanco", -12, [filtro("bp", 4700, 9), tremolo(34, 0.8), tremolo(0.21, 0.85)], -0.45),
             ruido("blanco", -15, [filtro("bp", 5300, 10), tremolo(41, 0.8), tremolo(0.14, 0.9)], 0.5),
         ] + cantos(r, 3, 24, (1500, 2400), -12, (2, 3), 0.16, 0.24, 0.9), -15)
r = random.Random(44)
ambiente("ambiente_verano_noche", "Verano de noche: coro lejano de insectos y ranas graves (bucle)",
         brisa(-9, 450) + [
             ruido("blanco", -16, [filtro("bp", 3100, 14), tremolo(16, 0.9), tremolo(0.25, 0.6)], -0.4),
             ruido("blanco", -18, [filtro("bp", 3600, 14), tremolo(13, 0.9), tremolo(0.18, 0.7)], 0.4),
         ] + cantos(r, 5, 24, (260, 380), -10, (1, 3), 0.14, 0.3, 1.18), -16)
r = random.Random(45)
ambiente("ambiente_otono_dia", "Otoño de día: viento, hojas secas y cuervos lejanos (bucle)",
         brisa(-3, 650) + [
             granos(26, [1800, 5200], [2, 9], -14, -0.35, 1.4, env={"puntos": [[0, 0], [5, 1], [8, 0.1], [14, 0.9], [18, 0], [27, 0.2]]}),
             granos(18, [1400, 4200], [3, 11], -15, 0.4, 1.4, env={"puntos": [[0, 0.1], [9, 0], [12, 1], [16, 0.1], [21, 0.8], [27, 0]]}),
         ] + graznidos(r, 3, 24, -13), -15, 5500)
ambiente("ambiente_otono_noche", "Otoño de noche: viento entre ramas y alguna hoja (bucle)",
         brisa(-3, 480) + [
             ruido("rosa", -14, [filtro("bp", 700, 5, (0.09, 0.5)), tremolo(0.16, 0.8)], 0.25),
             granos(6, [1200, 3800], [3, 12], -16, -0.3, 1.5),
             granos(0.4, [180, 420], [25, 60], -14, 0.35, 9.0),
         ], -17, 4500)
r = random.Random(47)
ambiente("ambiente_invierno_dia", "Invierno de día: aire frío y delgado, algún pájaro suelto (bucle)",
         brisa(-6, 420) + [ruido("rosa", -11, [filtro("bp", 1300, 3, (0.08, 0.5)), tremolo(0.13, 0.7)], 0.2)]
         + cantos(r, 3, 24, (3200, 4100), -16, (1, 2), 0.09, 0.2, 0.93), -17, 5000)
ambiente("ambiente_invierno_noche", "Invierno de noche: casi silencio, viento helado y ramas que crujen (bucle)",
         brisa(-6, 300) + [
             ruido("rosa", -15, [filtro("bp", 950, 6, (0.07, 0.4)), tremolo(0.11, 0.85)], -0.25),
             granos(0.25, [220, 600], [20, 50], -12, 0.4, 10.0),
         ], -19, 3500)

# ---------------------------------------------------------------- una música por estación
C, Dm, Em = ["C3", "E4", "G4", "C5"], ["D3", "F4", "A4", "D5"], ["E3", "G4", "B4", "E5"]
F, G, Am = ["F2", "A3", "C4", "F4"], ["G2", "B3", "D4", "G4"], ["A2", "C4", "E4", "A4"]
pieza("musica_primavera", "Primavera: arpa ligera que sube", 61, 5.4,
      [C, G, Am, F, C, Em, F, G, Am, F, G, C], ["C5", "D5", "E5", "G5", "A5", "C6"], "cuerda", 0.6)
pieza("musica_verano", "Verano: campanillas cálidas en fa", 67, 6.0,
      [F, C, Dm, Am, F, G, C, Am, F, G, F], ["A4", "C5", "D5", "F5", "G5", "A5"], "campana", 0.6)
pieza("musica_otono", "Otoño: cuerdas en re dórico, pensativo", 73, 6.4,
      [Dm, Am, C, G, Dm, F, Em, Am, C, G, Dm], ["D4", "F4", "G4", "A4", "C5", "D5"], "cuerda", 0.72)
pieza("musica_invierno", "Invierno: campanas espaciadas en la menor", 79, 7.2,
      [Am, F, Dm, Em, Am, C, Dm, Am, F, Am], ["E5", "A5", "B5", "C6", "E6"], "campana", 0.82)
