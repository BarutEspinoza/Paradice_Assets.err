# © 2026 Byleem Codex.
# Compone las recetas de la etapa 5: murmullos sin palabras, mercado, taberna, yunque, pasos interiores, monedas,
# campana, oficios y las músicas de pueblo.
# Determinista:  python3 catalog/sonidos/tools/pueblo.py
# (De musica.py solo toma las capas y `pieza`. Las capas sueltas son las de explorar.py.)
import json
import random
import sys
from pathlib import Path

sys.dont_write_bytecode = True      # importar musica.py no deja __pycache__ (y no reescribe sus recetas)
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


def fondo(color, db, fx):
    return {"tipo": "ruido", "color": color, "ganancia_db": db, "fx": list(fx)}


def granos(t, dur, densidad, freq, ms, db, q=2.0, grano="ruido", **k):
    return {"tipo": "granos", "densidad": densidad, "freq_grano": freq, "dur_grano_ms": ms, "q": q, "grano": grano,
            "inicio": False, "ganancia_db": db, "t": round(t, 3), "dur": round(dur, 3), **k}


def golpe(t, material, freq, db, dec=1.0, dur=0.4, ms=3):
    return {"tipo": "modal", "material": material, "freq": freq, "t": round(t, 3), "dur": dur, "decaimiento": dec,
            "golpe_ms": ms, "ganancia_db": db}


def tono(t, dur, pts, db, forma="sine", fx=(), vib=None, ataque=0.1, cola=0.4):
    c = {"tipo": "osc", "forma": forma, "freq": curva(pts), "t": round(t, 3), "dur": round(dur, 3),
         "env": curva([(0, 0), (dur * ataque, 1), (dur * (1 - cola), 0.8), (dur, 0)]), "ganancia_db": db, "fx": list(fx)}
    if vib:
        c["vibrato"] = {"hz": vib[0], "semitonos": vib[1]}
    return c


def guardar(nombre, desc, dur, capas, fx, pico, variantes=1, categoria="exploracion", bucle=0.0):
    r = {"id": nombre, "categoria": categoria, "descripcion": desc, "duracion": dur, "variantes": variantes,
         "canales": 1, "pico_db": pico}
    if bucle:
        r.update(loop=True, crossfade=bucle)
    r.update(capas=capas, fx=fx)
    (DIR / (nombre + ".json")).write_text(json.dumps(r, ensure_ascii=False, indent=1) + "\n")


# ---------------------------------------------------------------- murmullos: 6 voces × 5 emociones
# (tono base, escala de formantes, temblor hz, temblor semitonos, soplo dB)
VOCES = [(105, 0.86, 5.0, 0.2, -30),    # 1 grave
         (135, 0.96, 5.5, 0.2, -30),    # 2 media
         (205, 1.10, 5.5, 0.25, -28),   # 3 clara
         (245, 1.18, 6.0, 0.3, -28),    # 4 aguda
         (122, 0.92, 7.5, 0.6, -22),    # 5 mayor, con temblor y aire
         (300, 1.34, 6.0, 0.3, -28)]    # 6 de criatura
VOCAL = {"a": (730, 1150), "o": (500, 880), "e": (480, 1750), "u": (330, 750), "m": (270, 1000)}
# sílabas: (inicio, duración, vocal, [(fracción, factor de tono)])
EMOCION = {
    "saludo": [(0.0, 0.2, "o", [(0, 1.0), (1, 1.18)]), (0.24, 0.34, "a", [(0, 1.3), (0.3, 1.36), (1, 1.02)])],
    "duda": [(0.0, 0.26, "m", [(0, 1.0), (1, 0.96)]), (0.34, 0.46, "m", [(0, 0.98), (0.55, 1.02), (1, 1.45)])],
    "alegria": [(0.0, 0.13, "e", [(0, 1.15), (1, 1.3)]), (0.17, 0.13, "e", [(0, 1.3), (1, 1.45)]),
                (0.34, 0.32, "a", [(0, 1.45), (0.35, 1.7), (1, 1.35)])],
    "queja": [(0.0, 0.3, "u", [(0, 1.12), (1, 0.98)]), (0.38, 0.55, "o", [(0, 1.08), (0.3, 1.05), (1, 0.72)])],
    "miedo": [(0.0, 0.12, "a", [(0, 1.5), (1, 1.75)]), (0.17, 0.4, "e", [(0, 1.7), (0.4, 1.85), (1, 1.4)])],
}


def silaba(t, dur, f, vocal, puntos, esc, vib, db=0.0):
    pts = [(p * dur, f * k) for p, k in puntos]
    f1, f2 = VOCAL[vocal]
    capas = [tono(t, dur, pts, db + g, "saw", [filtro("bp", round(fm * esc), q)], vib, 0.18, 0.4)
             for fm, q, g in ((f1, 3.0, 0), (f2, 5.0, -9), (2600, 6.0, -22))]
    capas.append(tono(t, dur, pts, db - 7, "tri", [filtro("lp", 900)], vib, 0.18, 0.4))
    return capas


def murmullos():
    for n, (f, esc, vh, vs, aire) in enumerate(VOCES, 1):
        for emocion, silabas in EMOCION.items():
            vib = (vh, vs * (2.5 if emocion == "miedo" else 1.0))
            capas = []
            for t, dur, vocal, puntos in silabas:
                capas += silaba(t, dur, f, vocal, puntos, esc, vib)
                capas.append(ruido(t, dur, "rosa", aire, [filtro("bp", round(VOCAL[vocal][1] * esc), 1.2)], 0.2, 0.5))
            fin = max(t + d for t, d, _v, _p in silabas)
            guardar("voz%d_%s" % (n, emocion), "Murmullo sin palabras, voz %d: %s" % (n, emocion), round(fin + 0.15, 2),
                    capas, [filtro("lp", 3400), reverb(0.25, 0.08)], -13 if emocion != "miedo" else -11, 1, "gente")


# ---------------------------------------------------------------- mercado y taberna (bucles)
def gentio(r, dur, cuantos, db):
    capas = []
    for _ in range(cuantos):
        f, esc = r.choice(VOCES[:5])[:2]
        t = r.uniform(0, dur - 1.0)
        pan = []
        for k in range(r.randint(2, 4)):
            d = r.uniform(0.09, 0.22)
            v = r.choice("aoeum")
            pts = [(0, r.uniform(0.95, 1.15)), (1, r.uniform(0.85, 1.1))]
            pan += silaba(t, d, f, v, pts, esc, None, db + r.uniform(-4, 2))[:2]
            t += d + r.uniform(0.02, 0.1)
            if t > dur - 0.4:
                break
        capas += pan
    return capas


def bucles():
    r = random.Random(61)
    cajas = sum([[golpe(t, "madera_hueca", r.randint(120, 220), -10, 0.4, 0.25, 4)] for t in (2.1, 7.4, 7.7, 13.2, 18.6)], [])
    monedas_ = [golpe(t + 0.06 * i, "metal", r.randint(2600, 3800), -18, 0.12, 0.1, 1) for t in (4.6, 11.0, 16.3) for i in range(3)]
    guardar("mercado_loop", "Mercado: gentío sin palabras, cajas y alguna moneda (bucle)", 20,
            [fondo("rosa", -24, [filtro("bp", 500, 0.8), {"tipo": "tremolo", "hz": 0.3, "prof": 0.4, "azar": True}])]
            + gentio(r, 20, 34, -6) + cajas + monedas_,
            [filtro("lp", 3200), reverb(0.35, 0.16)], -16, 1, "ambiente", 2.0)
    r = random.Random(67)
    jarras = [golpe(t + 0.09 * i, "cristal", r.randint(900, 1500), -17, 0.25, 0.2, 2) for t in (3.2, 9.8, 15.5) for i in range(2)]
    jarras += [golpe(t, "madera", r.randint(150, 230), -11, 0.3, 0.2, 3) for t in (1.0, 6.3, 12.4, 17.9)]
    laud = [dict(cuerda(hz(n), 0.8 + 0.72 * i, 1.6, -15, 0.0, 0.3)) for i, n in
            enumerate(["D4", "F4", "A4", "G4", "F4", "E4", "D4", "A3", "C4", "E4", "G4", "F4", "E4", "D4", "C4", "D4",
                       "F4", "A4", "C5", "A4", "G4", "E4", "F4", "D4", "D4"])]
    for c in laud:
        c.pop("pan", None)
    guardar("taberna_loop", "Taberna: charla baja, jarras y un laúd (bucle)", 20,
            [fondo("marron", -20, [filtro("lp", 350)])] + gentio(r, 20, 26, -7) + jarras + laud,
            [filtro("lp", 2800), reverb(0.45, 0.18)], -15, 1, "ambiente", 2.0)


# ---------------------------------------------------------------- pueblo y oficios
def sueltos():
    guardar("yunque_lejano", "Yunque lejano: dos o tres martillazos que llegan apagados", 2.0,
            [c for i, t in enumerate((0.0, 0.42, 0.62)) for c in
             (golpe(t, "metal", [820, 900], -2 - 4 * (i == 2), 0.7, 0.8, 1), golpe(t, "madera_hueca", [150, 180], -14, 0.2, 0.1, 3))],
            [filtro("lp", 2400), reverb(0.8, 0.3)], -13, 3, "pueblo")
    guardar("paso_interior", "Paso dentro de casa: tarima apagada y eco de cuarto", 0.45,
            [golpe(0, "madera", [110, 165], 0, 0.25, 0.14, 5), ruido(0, 0.07, "marron", -6, [filtro("lp", [500, 800])], 0.1, 0.7),
             ruido(0.02, 0.09, "rosa", -17, [filtro("bp", [900, 1400], 1.2)], 0.3, 0.5)],
            [filtro("lp", 2200), reverb(0.3, 0.22)], -13, 6, "movimiento")
    guardar("monedas", "Monedas que cambian de mano", 0.75,
            [golpe(t, "metal", [f, f + 500], db, 0.18, 0.18, 1) for t, f, db in
             ((0.0, 2500, 0), (0.07, 3100, -4), (0.13, 2800, -2), (0.24, 3400, -7), (0.3, 2300, -5))]
            + [ruido(0.34, 0.14, "rosa", -18, [filtro("bp", 1200, 1.0)], 0.2, 0.6)],
            [filtro("lp", 8000), reverb(0.25, 0.08)], -12, 3, "pueblo")
    guardar("campana_hora", "Campana de la hora: dos campanadas suaves a lo lejos", 3.6,
            [c for t in (0.0, 1.3) for c in (golpe(t, "campana", 392, 0, 1.6, 2.2, 4), golpe(t, "campana", 196, -11, 1.4, 2.0, 6))],
            [filtro("lp", 5000), reverb(0.75, 0.25)], -10, 1, "pueblo")
    guardar("oficio_azada", "Azada que abre tierra y arrastra terrones", 0.6,
            [golpe(0, "madera_hueca", [95, 130], -6, 0.25, 0.15, 6), ruido(0, 0.16, "marron", 0, [filtro("lp", [600, 900])], 0.1, 0.6),
             granos(0.08, 0.35, 70, [700, 2400], [4, 14], -10)], [filtro("lp", 4500), reverb(0.2, 0.06)], -12, 3, "oficios")
    guardar("oficio_martillo", "Martillo sobre clavo y madera", 0.6,
            [golpe(0, "madera", [260, 340], 0, 0.3, 0.2, 2), golpe(0, "metal", [1900, 2300], -14, 0.2, 0.15, 1),
             golpe(0.22, "madera", [300, 380], -5, 0.25, 0.18, 2), golpe(0.22, "metal", [2100, 2500], -18, 0.2, 0.15, 1)],
            [filtro("lp", 6000), reverb(0.25, 0.08)], -11, 3, "oficios")
    guardar("oficio_serrucho", "Serrucho: ida y vuelta en la tabla", 0.9,
            [ruido(t, 0.34, "rosa", db, [filtro("bp", f, 2.2), {"tipo": "tremolo", "hz": h, "prof": 0.85}], 0.25, 0.35)
             for t, f, h, db in ((0.0, [1500, 1800], 42, 0), (0.42, [1100, 1400], 36, -4))],
            [filtro("lp", 4500), reverb(0.2, 0.06)], -15, 2, "oficios")
    guardar("oficio_cocina", "Cocina: cuchillo en la tabla y cuchara en la olla", 1.1,
            [golpe(t, "madera", [420, 520], -3, 0.1, 0.08, 1) for t in (0.0, 0.17, 0.34)]
            + [golpe(0.62, "metal", [700, 950], -12, 0.3, 0.25, 2), golpe(0.8, "metal", [800, 1050], -15, 0.3, 0.25, 2),
               granos(0.45, 0.6, 14, [300, 800], [20, 50], -12, q=6.0, grano="burbuja")],
            [filtro("lp", 5000), reverb(0.25, 0.08)], -14, 3, "oficios")
    guardar("oficio_vendas", "Vendas: tela que se rasga y se aprieta", 0.9,
            [ruido(0, 0.3, "blanco", -8, [filtro("bp", [1800, 2600], 1.2), {"tipo": "tremolo", "hz": 55, "prof": 0.7}], 0.15, 0.3),
             ruido(0.42, 0.35, "rosa", -4, [filtro("bp", [700, 900], 1.0)], 0.4, 0.45)],
            [filtro("lp", 4500), reverb(0.2, 0.05)], -18, 2, "oficios")
    guardar("oficio_armas", "Guardia: la contera de la lanza y el roce del metal", 0.8,
            [golpe(0, "madera_hueca", [140, 170], 0, 0.3, 0.2, 4), golpe(0.28, "metal", [1300, 1700], -13, 0.3, 0.25, 1),
             ruido(0.26, 0.22, "rosa", -14, [filtro("bp", 2400, 2.0)], 0.4, 0.5)],
            [filtro("lp", 5000), reverb(0.3, 0.1)], -16, 2, "oficios")


# ---------------------------------------------------------------- músicas de pueblo
def fiesta():
    """Sol mayor a 112 pulsos: pandero de madera, bajo que salta y melodía de baile."""
    r = random.Random(89)
    capas, pulso = [], 60.0 / 112
    compas = pulso * 4
    ronda = [["G2", "G3", "B3", "D4"], ["C3", "G3", "C4", "E4"], ["D3", "F4", "A3", "D4"], ["G2", "G3", "B3", "D4"]]
    frases = [["D5", "B4", "G4", "B4", "D5", "E5", "D5", "B4"], ["E5", "C5", "G4", "C5", "E5", "G5", "E5", "C5"],
              ["F4", "A4", "D5", "A4", "E5", "D5", "C5", "A4"], ["B4", "D5", "G5", "D5", "B4", "A4", "G4", "G4"]]
    for i in range(24):
        bajo, *notas = ronda[i % 4]
        t = 0.2 + i * compas
        for k, n in enumerate(notas):
            capas.append(colchon(hz(n), t, compas + 0.4, -25, (-0.4, 0.0, 0.4)[k]))
        for j in range(4):
            capas.append(cuerda(hz(bajo) * (1.5 if j % 2 else 1), t + j * pulso, 0.6, -10, -0.1, 0.3))
            capas.append(tambor(170, t + j * pulso, -15 if j % 2 == 0 else -18, 0.25))
            capas.append(tambor(260, t + (j + 0.5) * pulso, -21, -0.25))
        capas.append(bombo(t, -12))
        if 2 <= i < 22 and not 10 <= i < 12:
            for j, n in enumerate(frases[i % 4]):
                capas.append(cuerda(hz(n), t + j * pulso / 2 + r.uniform(-0.008, 0.008), 0.9, -9 + r.uniform(-1.5, 0.5),
                                    0.15, 0.45))
                if i >= 12 and j % 2 == 0:
                    capas.append(campana(hz(n) * 2, t + j * pulso / 2, 0.8, -24, -0.2))
    musica.guardar("musica_fiesta", "Fiesta del pueblo: baile en sol mayor con pandero", round(0.2 + 24 * compas + 1.6, 1),
                   capas, 0.5)


def musicas():
    C, Am, F, G = musica.C, musica.Am, musica.F, musica.G
    Em, Dm = musica.Em, musica.Dm
    musica.pieza("musica_pueblo_dia", "Pueblo de día: cuerda ligera en do mayor", 71, 4.4,
                 [C, G, Am, F, C, F, G, C, Am, Em, F, G, C], ["C5", "D5", "E5", "G5", "A5", "G5", "E5"], "cuerda", 0.45)
    musica.pieza("musica_pueblo_noche", "Pueblo de noche: cajita de música junto a la lumbre", 83, 6.6,
                 [F, C, Dm, Am, F, G, Em, Am, F, C], ["A4", "C5", "D5", "F5", "G5", "A5"], "campana", 0.65)
    fiesta()


murmullos()
bucles()
sueltos()
musicas()
