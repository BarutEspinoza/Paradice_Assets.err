# © 2026 Byleem Codex.
# Compone las recetas de la granja (etapa 3): voces de animales y crías, oficios, enjambres, comedero, cancela y vagón.
# Determinista:  python3 catalog/sonidos/tools/granja.py
# Las voces usan números fijos (sin rangos): todas las capas de una voz comparten exactamente el mismo tono.
# (No importa clima.py para no reescribir sus recetas al ejecutarse.)
import json
from pathlib import Path

DIR = Path(__file__).resolve().parent.parent / "recetas"


def filtro(modo, corte, q=0.707):
    return {"tipo": "filtro", "modo": modo, "corte": corte, "q": q}


def reverb(sala, mezcla):
    return {"tipo": "reverb", "sala": sala, "mezcla": mezcla, "amortiguacion": 0.55}


def ruido(color, db, fx, env):
    return {"tipo": "ruido", "color": color, "ganancia_db": db, "env": env, "fx": fx}


def granos(densidad, freq, ms, db, q=2.0, env=None, **k):
    c = {"tipo": "granos", "densidad": densidad, "freq_grano": freq, "dur_grano_ms": ms, "q": q, "grano": "ruido",
         "inicio": False, "ganancia_db": db, **k}
    if env:
        c["env"] = env
    return c


def guardar(nombre, categoria, desc, dur, capas, fx, pico, bucle=0.0, variantes=1, canales=1):
    r = {"id": nombre, "categoria": categoria, "descripcion": desc, "duracion": dur, "variantes": variantes,
         "canales": canales, "pico_db": pico}
    if bucle:
        r.update(loop=True, crossfade=bucle)
    r.update(capas=capas, fx=fx)
    (DIR / (nombre + ".json")).write_text(json.dumps(r, ensure_ascii=False, indent=1) + "\n")


def curva(pts):
    return {"puntos": [[round(t, 3), round(v, 1)] for t, v in pts]}


def fade(dur, ataque=0.12, cola=0.3):
    return {"puntos": [[0, 0], [round(dur * ataque, 3), 1], [round(dur * (1 - cola), 3), 0.8], [round(dur, 3), 0]]}


def tono(t, dur, pts, db, fx=(), forma="saw", vib=None, ataque=0.12, cola=0.3):
    c = {"tipo": "osc", "forma": forma, "freq": curva(pts), "t": round(t, 3), "dur": round(dur, 3),
         "env": fade(dur, ataque, cola), "ganancia_db": db, "fx": list(fx)}
    if vib:
        c["vibrato"] = {"hz": vib[0], "semitonos": vib[1]}
    return c


def trino(hz, prof):
    return {"tipo": "tremolo", "hz": hz, "prof": prof}


def soplo(t, dur, corte, q, db, fx=(), color="rosa", ataque=0.2, cola=0.4):
    return {"tipo": "ruido", "color": color, "t": round(t, 3), "dur": round(dur, 3), "env": fade(dur, ataque, cola),
            "ganancia_db": db, "fx": [filtro("bp", corte, q)] + list(fx)}


def voz(t, dur, puntos, formantes, cuerpo=-8, fx=(), vib=None, ataque=0.12, cola=0.3):
    """Cuerda vocal (sierra) pasada por los formantes de la garganta, más un cuerpo redondo (triángulo).
    puntos: [(fracción de dur, Hz)]; formantes: [(Hz, q, dB)]."""
    pts = [(f * dur, hz) for f, hz in puntos]
    capas = [tono(t, dur, pts, db, list(fx) + [filtro("bp", hz, q)], vib=vib, ataque=ataque, cola=cola)
             for hz, q, db in formantes]
    capas.append(tono(t, dur, pts, cuerpo, list(fx) + [filtro("lp", 900)], "tri", vib, ataque, cola))
    return capas


def animal(nombre, desc, capas, pico, lp=3800):
    dur = max(c.get("t", 0) + c["dur"] for c in capas) + 0.25
    guardar(nombre, "animales", desc, round(dur, 2), capas, [filtro("lp", lp), reverb(0.3, 0.1)], pico, canales=1)


# ---------------------------------------------------------------- vaca y buey
MU = [(330, 2.5, 0), (800, 4, -9), (2300, 6, -22)]
animal("vaca_voz", "Vaca: muu largo", voz(0, 1.3, [(0, 115), (0.25, 152), (0.7, 145), (1, 108)], MU, -5, vib=(5, 0.2),
       ataque=0.18), -10)
animal("vaca_bajo", "Vaca: mugido corto con la boca cerrada",
       voz(0, 0.6, [(0, 120), (0.5, 134), (1, 110)], [(280, 3, 0), (650, 4, -16)], -3, ataque=0.25), -15, 1800)
animal("vaca_cria", "Ternero: muu agudo y breve",
       voz(0, 0.7, [(0, 230), (0.3, 300), (1, 235)], [(520, 3, 0), (1200, 4, -8), (2700, 6, -20)], -7, vib=(7, 0.35)), -12)

BU = [(250, 2.5, 0), (600, 4, -10), (1800, 6, -24)]
animal("buey_voz", "Buey: mugido grave y pesado", voz(0, 1.5, [(0, 80), (0.3, 104), (0.75, 98), (1, 72)], BU, -4,
       vib=(4, 0.2), ataque=0.22), -10, 2800)
animal("buey_bajo", "Buey: resoplido y gruñido", [soplo(0, 0.38, 700, 0.9, -4, ataque=0.08)]
       + voz(0.42, 0.45, [(0, 85), (1, 70)], [(240, 3, 0)], -4, fx=[trino(24, 0.4)]), -14, 2200)
animal("buey_cria", "Becerro: muu nasal",
       voz(0, 0.75, [(0, 185), (0.35, 235), (1, 180)], [(430, 3, 0), (1000, 4, -9), (2400, 6, -22)], -6, vib=(6, 0.3)), -12)


# ---------------------------------------------------------------- caballo
def relincho(dur, base, trem):
    pts = [(0, base * 1.5), (0.18, base * 2.1), (0.45, base * 1.55), (1, base)]
    return voz(0, dur, pts, [(1100, 2, 0), (2200, 3, -9)], -12, fx=[trino(trem, 0.5)], vib=(trem, 1.4),
               ataque=0.08, cola=0.45)


animal("caballo_voz", "Caballo: relincho", relincho(1.15, 430, 11), -12)


def resoplido(t, db, corte):
    return [soplo(t, 0.5, corte, 0.8, db, [trino(27, 0.85)], ataque=0.08),
            soplo(t, 0.45, 250, 1.0, db - 6, [trino(27, 0.85)], "marron")]


animal("caballo_bajo", "Caballo: resoplido por los belfos", resoplido(0, 0, 900), -14, 3000)
animal("caballo_cria", "Potro: relincho fino", relincho(0.7, 640, 14), -13, 4200)


# ---------------------------------------------------------------- cerdo
def oinc(t, dur, f, db_cuerpo=-8, trem=36):
    return voz(t, dur, [(0, f), (0.35, f * 1.35), (1, f * 0.8)], [(450, 3, 0), (1100, 5, -6), (2300, 6, -18)],
               db_cuerpo, fx=[trino(trem, 0.7)], cola=0.35)


animal("cerdo_voz", "Cerdo: oinc oinc", oinc(0, 0.22, 140) + oinc(0.3, 0.3, 125), -12, 3200)
animal("cerdo_bajo", "Cerdo: gruñidos de hozar", oinc(0, 0.15, 95, -5, 30) + oinc(0.2, 0.13, 88, -5, 30)
       + oinc(0.42, 0.2, 100, -5, 30) + [soplo(0.1, 0.4, 1300, 1.2, -14)], -15, 2400)
animal("cerdo_cria", "Lechón: chillidito", voz(0, 0.16, [(0, 420), (0.5, 640), (1, 500)], [(1200, 3, 0), (2500, 5, -10)], -12)
       + voz(0.22, 0.24, [(0, 470), (0.4, 720), (1, 450)], [(1200, 3, 0), (2500, 5, -10)], -12), -14, 4200)


# ---------------------------------------------------------------- oveja y cabra (balido = temblor rápido)
def balido(dur, f, trem, formantes, semitonos=0.8):
    return voz(0, dur, [(0, f * 0.92), (0.2, f), (1, f * 0.9)], formantes, -9, fx=[trino(trem, 0.6)],
               vib=(trem, semitonos), ataque=0.1)


OV = [(650, 3, 0), (1600, 5, -6), (2600, 6, -16)]
CAB = [(900, 4, 0), (2100, 6, -4), (3100, 7, -14)]
animal("oveja_voz", "Oveja: beee", balido(0.95, 250, 8, OV), -12)
animal("oveja_bajo", "Oveja: balido corto y bajo", balido(0.45, 215, 9, [(420, 3, 0), (1000, 5, -12)], 0.5), -15, 2400)
animal("oveja_cria", "Cordero: bee agudo", balido(0.6, 430, 10, [(900, 3, 0), (2000, 5, -7)]), -13, 4200)
animal("cabra_voz", "Cabra: meee nasal y tembloroso", balido(0.75, 360, 13, CAB, 1.3), -12, 4200)
animal("cabra_bajo", "Cabra: me-mé corto", voz(0, 0.16, [(0, 310), (1, 330)], CAB, -10)
       + voz(0.24, 0.32, [(0, 340), (1, 300)], CAB, -10, fx=[trino(14, 0.6)], vib=(14, 1.0)), -14, 4200)
animal("cabra_cria", "Cabrito: meee finito", balido(0.45, 580, 16, [(1300, 4, 0), (2700, 6, -8)], 1.0), -14, 4800)


# ---------------------------------------------------------------- gallina y pato
def cloc(t, dur, de, a, db=0):
    return voz(t, dur, [(0, de), (1, a)], [(900, 3, db), (1900, 5, db - 8)], db - 12, ataque=0.15, cola=0.45)


animal("gallina_voz", "Gallina: co-co-co-cooó", cloc(0, 0.09, 520, 470) + cloc(0.17, 0.09, 530, 480)
       + cloc(0.34, 0.09, 540, 490) + cloc(0.52, 0.32, 600, 820) + cloc(0.86, 0.16, 800, 560, -3), -13, 4200)
animal("gallina_bajo", "Gallina: cacareo quedo", cloc(0, 0.1, 420, 380) + cloc(0.22, 0.08, 400, 360, -3)
       + cloc(0.5, 0.18, 390, 450, -2), -16, 2800)


def pio(t, f, dur=0.09, db=0):
    return tono(t, dur, [(0, f), (dur * 0.4, f * 1.35), (dur, f * 1.1)], db, forma="sine", ataque=0.2, cola=0.4)


animal("gallina_cria", "Pollito: pío pío", [pio(0, 2600), pio(0.17, 2700, db=-2), pio(0.42, 2500, 0.11)], -17, 5000)


def cuac(t, dur, f, db=0):
    return voz(t, dur, [(0, f * 1.15), (0.3, f), (1, f * 0.82)], [(1000, 4, db), (1700, 5, db - 4), (2700, 7, db - 14)],
               db - 14, ataque=0.1, cola=0.35)


animal("pato_voz", "Pato: cuac cuac cuac", cuac(0, 0.22, 310) + cuac(0.3, 0.2, 290, -2) + cuac(0.57, 0.18, 275, -5), -13)
animal("pato_bajo", "Pato: parpeo corto", cuac(0, 0.09, 240) + cuac(0.13, 0.09, 250, -2) + cuac(0.3, 0.12, 230, -3),
       -16, 2800)
animal("pato_cria", "Patito: pip pip", [pio(0, 1500, 0.11), pio(0.2, 1400, 0.11, -2)]
       + [pio(0.45, 1550, 0.13, -1)], -17, 4500)


# ---------------------------------------------------------------- conejo (casi mudo: olfateo, patada y gruñidito)
def olfateo(t, db):
    return soplo(t, 0.06, 3200, 1.5, db, ataque=0.4, cola=0.5)


def patada(t, db):
    return [tono(t, 0.14, [(0, 130), (0.12, 60)], db, forma="sine", ataque=0.03, cola=0.8),
            soplo(t, 0.09, 300, 0.8, db - 6, color="marron", ataque=0.05, cola=0.8)]


animal("conejo_voz", "Conejo: olfateo y patada en el suelo",
       [olfateo(0, -12), olfateo(0.11, -14), olfateo(0.22, -12)] + patada(0.45, 0) + patada(0.68, -3), -14)
animal("conejo_bajo", "Conejo: gruñidito", voz(0, 0.12, [(0, 280), (1, 240)], [(700, 3, 0), (1600, 5, -12)], -6)
       + voz(0.2, 0.14, [(0, 270), (1, 330)], [(700, 3, 0), (1600, 5, -12)], -6), -18, 2600)
animal("conejo_cria", "Gazapo: chillidito muy suave",
       [olfateo(0, -14), olfateo(0.1, -14), pio(0.24, 1900, 0.07, -3), pio(0.36, 2100, 0.07, -5)], -20, 4800)


# ---------------------------------------------------------------- zorro
def guau(t, dur, f, db=0):
    return voz(t, dur, [(0, f * 0.8), (0.25, f * 1.25), (1, f * 0.7)], [(1000, 3, db), (2000, 5, db - 8)], db - 10,
               ataque=0.08, cola=0.45) + [soplo(t, dur, 1500, 1.0, db - 14)]


animal("zorro_voz", "Zorro: ladrido agudo", guau(0, 0.2, 620) + guau(0.36, 0.24, 580, -2), -13)
animal("zorro_bajo", "Zorro: cacareo entre dientes", sum((voz(0.1 * i, 0.07, [(0, 420 - 15 * i), (1, 340 - 15 * i)],
       [(800, 3, 0), (1700, 5, -9)], -8) for i in range(6)), []), -17, 3000)
animal("zorro_cria", "Cachorro de zorro: gañido", guau(0, 0.14, 900) + guau(0.22, 0.18, 980, -2), -16, 4500)


# ---------------------------------------------------------------- oficios y objetos
def chorro(t, db):
    return [soplo(t, 0.22, 2600, 1.1, db, color="blanco", ataque=0.15, cola=0.5),
            tono(t + 0.01, 0.2, [(0, 500), (0.2, 900)], db - 9, forma="sine", vib=(31, 1.5), ataque=0.1, cola=0.6)]


guardar("ordenar", "granja", "Ordeñar: chorros de leche en el cubo", 1.5,
        chorro(0, -2) + chorro(0.34, 0) + chorro(0.68, -3) + chorro(1.02, -1),
        [filtro("lp", 4500), reverb(0.25, 0.1)], -13, variantes=2, canales=1)


def corte(t):
    return [{"tipo": "modal", "material": "metal", "freq": 1700, "t": t, "dur": 0.09, "decaimiento": 0.12,
             "golpe_ms": 1, "ganancia_db": -9},
            soplo(t, 0.1, 3800, 1.3, 0, color="blanco", ataque=0.35, cola=0.5),
            {"tipo": "clic", "freq": 2600, "t": t + 0.09, "dur": 0.02, "dur_ms": 4, "ganancia_db": -5}]


guardar("esquilar", "granja", "Esquilar: tijeretazos en la lana", 1.0,
        corte(0) + corte(0.27) + corte(0.56) + [soplo(0.1, 0.7, 800, 0.7, -9)],
        [filtro("lp", 6000), reverb(0.2, 0.08)], -14, variantes=2, canales=1)

guardar("lazo", "granja", "Lazo: vuelta de cuerda en el aire y tirón", 0.9, [
    {"tipo": "ruido", "color": "rosa", "t": 0, "dur": 0.55, "ganancia_db": 0, "env": fade(0.55, 0.3, 0.3),
     "fx": [filtro("bp", {"de": 500, "a": 2200, "t": 0.5}, 2.0), trino(5.5, 0.7)]},
    soplo(0.56, 0.1, 1200, 1.0, -3, ataque=0.05, cola=0.7),
    granos([200, 280], [250, 900], [3, 12], -7, q=5.0, t=0.6, dur=0.22),
], [filtro("lp", 5000), reverb(0.2, 0.08)], -12, variantes=2, canales=1)

guardar("comedero", "granja", "Comedero: forraje removido y masticado sobre madera", 1.2, [
    granos(90, [700, 3200], [3, 12], -3, q=1.5, env={"puntos": [[0, 0], [0.1, 1], [0.35, 0.1], [0.55, 0.9], [0.75, 0.1],
                                                               [0.9, 0.7], [1.1, 0]]}),
    {"tipo": "modal", "material": "madera_hueca", "freq": 190, "t": 0.02, "dur": 0.3, "decaimiento": 0.5,
     "golpe_ms": 4, "ganancia_db": -8},
    {"tipo": "modal", "material": "madera_hueca", "freq": 170, "t": 0.6, "dur": 0.3, "decaimiento": 0.4,
     "golpe_ms": 4, "ganancia_db": -12},
], [filtro("lp", 4200), reverb(0.2, 0.08)], -14, variantes=3, canales=1)

guardar("cancela", "granja", "Cancela: chirrido de madera y golpe del pestillo", 1.0, [
    tono(0, 0.55, [(0, 240), (0.25, 330), (0.55, 280)], -5, [trino(38, 0.9), filtro("bp", 1100, 3)], ataque=0.2),
    {"tipo": "modal", "material": "madera", "freq": 240, "t": 0.6, "dur": 0.3, "decaimiento": 0.7, "golpe_ms": 2,
     "ganancia_db": 0},
    {"tipo": "clic", "freq": 1800, "t": 0.68, "dur": 0.02, "dur_ms": 5, "ganancia_db": -9},
], [filtro("lp", 4500), reverb(0.3, 0.12)], -12, variantes=2, canales=1)

vias = []
for i in range(6):   # las ruedas pasan las juntas de dos en dos, cada vez más despacio
    for k in (0, 0.09):
        vias.append({"tipo": "modal", "material": "metal", "freq": 310 + 40 * (k > 0), "t": round(0.15 + 0.27 * i + k + 0.008 * i * i, 3),
                     "dur": 0.16, "decaimiento": 0.15, "golpe_ms": 3, "ganancia_db": -9 - i})
guardar("vagon", "granja", "Vagón: sale cargado rodando por las vías", 2.4, vias + [
    ruido("marron", 0, [filtro("lp", 280), trino(13, 0.4)], env={"puntos": [[0, 0], [0.4, 1], [1.5, 0.7], [2.4, 0]]}),
    granos(22, [500, 2000], [4, 14], -14, env={"puntos": [[0, 0.3], [0.5, 1], [2.2, 0]]}),
], [filtro("lp", 3500), reverb(0.4, 0.14)], -13, canales=1)


# ---------------------------------------------------------------- enjambres (bucles)
def enjambre(nombre, desc, tonos, lp, pico):
    capas = []
    for i, hz in enumerate(tonos):
        capas.append({"tipo": "osc", "forma": "saw", "freq": hz, "ganancia_db": -2 * (i % 3),
                      "vibrato": {"hz": round(5 + 1.3 * i, 1), "semitonos": 0.5},
                      "fx": [filtro("bp", hz * 3, 1.2), {"tipo": "tremolo", "hz": round(0.6 + 0.35 * i, 2), "prof": 0.6,
                                                        "azar": True}]})
    guardar(nombre, "granja", desc, 8, capas, [filtro("lp", lp), reverb(0.2, 0.08)], pico, 1.0, canales=1)


enjambre("abejas_loop", "Abejas: zumbido sereno del panal (bucle)", [196, 208, 221, 233, 247], 2600, -18)
enjambre("avispones_loop", "Avispones: zumbido áspero y nervioso (bucle)", [138, 147, 163, 310, 332], 3800, -12)
