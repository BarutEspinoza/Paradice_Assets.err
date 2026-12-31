# © 2026 Byleem Codex.
# Compone las recetas de la etapa 4: cuevas y minería, mar y barcos, pesca, caballo, ruinas y sus músicas.
# Determinista:  python3 catalog/sonidos/tools/explorar.py
# (De musica.py solo toma las capas y `pieza`: importarlo no reescribe sus recetas.)
import json
from pathlib import Path

from musica import pieza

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


# ---------------------------------------------------------------- cuevas y minería
guardar("pico_pared", "Pico contra la pared de roca, con eco de galería", 0.8,
        [golpe(0, "piedra", [420, 560], 0, 0.8), golpe(0, "metal", [1500, 1900], -13, 0.25, 0.2, 1),
         ruido(0, 0.06, "blanco", -8, [filtro("hp", 1800)], 0.05), granos(0.04, 0.25, 60, [900, 2600], [3, 10], -12)],
        [filtro("lp", 6500), reverb(0.6, 0.18)], -5, 5)

guardar("excavar", "La pared cede: rocas que caen y gravilla", 1.6,
        [golpe(0, "piedra", [140, 180], 0, 1.4, 0.6, 6), golpe(0.17, "piedra", [220, 320], -5),
         golpe(0.34, "piedra", [300, 420], -9), ruido(0, 0.9, "marron", -2, [filtro("lp", 500)], 0.05, 0.7),
         granos(0.05, 1.1, 90, [500, 3000], [4, 18], -8, env=curva([(0, 1), (1.1, 0)]))],
        [filtro("lp", 5000), reverb(0.6, 0.2)], -5, 3)

guardar("cuerda_usar", "Cuerda: roce en las manos y crujido del anclaje", 1.3,
        [ruido(0, 0.45, "rosa", -2, [filtro("bp", 1500, 1.4), {"tipo": "tremolo", "hz": 17, "prof": 0.7}]),
         ruido(0.55, 0.45, "rosa", -4, [filtro("bp", 1200, 1.4), {"tipo": "tremolo", "hz": 15, "prof": 0.7}]),
         tono(0.2, 0.3, [(0, 190), (0.3, 240)], -9, "saw", [filtro("bp", 800, 4), {"tipo": "tremolo", "hz": 34, "prof": 0.9}]),
         golpe(1.02, "metal", 900, -16, 0.2, 0.15, 1)],
        [filtro("lp", 4500), reverb(0.45, 0.14)], -12, 2)

guardar("escalera_usar", "Escalera de mano: peldaños de madera", 1.3,
        sum([[golpe(0.3 * i, "madera", [200 + 25 * i, 240 + 25 * i], -2 * (i % 2), 0.45, 0.25, 2),
              tono(0.3 * i + 0.08, 0.14, [(0, 320), (0.14, 390)], -16, "saw", [filtro("bp", 1000, 4)])]
             for i in range(4)], []),
        [filtro("lp", 4200), reverb(0.45, 0.14)], -12, 2)

guardar("montacargas_usar", "Montacargas: torno de madera, cadena y tope", 2.6,
        [tono(0, 2.1, [(0, 90), (0.4, 120), (2.1, 100)], -6, "saw",
              [filtro("bp", 500, 3), {"tipo": "tremolo", "hz": 11, "prof": 0.9}]),
         granos(0.05, 2.0, 14, [1800, 3200], [8, 24], -8, q=9.0),
         ruido(0, 2.1, "marron", -8, [filtro("lp", 260)], 0.15, 0.2),
         golpe(2.15, "madera_hueca", 120, 0, 0.8, 0.4, 6)],
        [filtro("lp", 4000), reverb(0.55, 0.18)], -10, 2)

vueltas = []
for i in range(5):
    vueltas += [ruido(0.34 * i, 0.3, "rosa", -3, [filtro("bp", 750 + 60 * (i % 2), 2.5), {"tipo": "tremolo", "hz": 27, "prof": 0.8}]),
                golpe(0.34 * i + 0.27, "madera", 310, -9, 0.2, 0.1, 1)]
guardar("taladro", "Taladro de tornillo: vueltas de barrena que muerde la piedra", 1.9,
        vueltas + [granos(0, 1.7, 55, [600, 2400], [4, 14], -12)], [filtro("lp", 4500), reverb(0.4, 0.14)], -10, 2)

guardar("carga_explosion", "Carga de minería: mecha, estallido sordo y piedras que caen", 3.2,
        [ruido(0, 0.55, "blanco", -14, [filtro("hp", 3500)], 0.1, 0.1),
         tono(0.55, 0.7, [(0, 110), (0.6, 32)], 0, ataque=0.01, cola=0.8),
         ruido(0.55, 1.7, "marron", 0, [filtro("lp", 420)], 0.01, 0.85),
         ruido(0.55, 0.35, "blanco", -7, [filtro("lp", 3200)], 0.02, 0.85),
         golpe(0.95, "piedra", 180, -8), golpe(1.25, "piedra", 260, -12), golpe(1.5, "piedra", 340, -15),
         granos(0.8, 2.0, 60, [500, 2600], [5, 20], -13, env=curva([(0, 1), (2.0, 0)]))],
        [{"tipo": "saturar", "drive": 1.8, "mezcla": 0.4}, filtro("lp", 5000), reverb(0.8, 0.22)], -3, 2)

guardar("goteo", "Gota que cae en un charco de la cueva, con eco", 1.4,
        [tono(0, 0.09, [(0, [700, 1000]), (0.09, [1800, 2300])], 0, ataque=0.05, cola=0.7)],
        [{"tipo": "delay", "tiempo": 0.23, "realimentacion": 0.3, "mezcla": 0.3}, reverb(0.85, 0.35)], -14, 5)

# ---------------------------------------------------------------- ambientes por capa (bucles)
CUEVA = [("ambiente_subsuelo", "Subsuelo: aire quieto, raíces y goteras cercanas (bucle)", 700, 0.55, -22,
          [granos(0, 16, 0.9, [900, 1900], [30, 80], -8, q=14.0, grano="tono")]),
         ("ambiente_cavernas", "Cavernas: sala grande, agua y eco (bucle)", 500, 0.85, -21,
          [fondo("rosa", -20, [filtro("bp", 900, 1.0, ), {"tipo": "tremolo", "hz": 0.23, "prof": 0.7, "azar": True}]),
           granos(0, 16, 1.4, [600, 1600], [30, 90], -9, q=14.0, grano="tono")]),
         ("ambiente_profundo", "Profundo: zumbido grave y roca que se asienta (bucle)", 220, 0.9, -19,
          [{"tipo": "osc", "forma": "sine", "freq": 48, "ganancia_db": -5},
           {"tipo": "osc", "forma": "sine", "freq": 51, "ganancia_db": -7},
           golpe(4.0, "piedra", 90, -13, 2.0, 1.5, 9), golpe(11.5, "piedra", 70, -16, 2.0, 1.5, 9)]),
         ("ambiente_corazon", "Corazón: lava que borbotea y retumba (bucle)", 320, 0.6, -17,
          [granos(0, 16, 5, [80, 260], [60, 200], -4, q=4.0, grano="burbuja"),
           fondo("rosa", -22, [filtro("hp", 2500), {"tipo": "tremolo", "hz": 0.4, "prof": 0.8, "azar": True}])])]
for nombre, desc, lp, sala, pico, extra in CUEVA:
    aire = fondo("marron", -6, [filtro("lp", lp), {"tipo": "tremolo", "hz": 0.13, "prof": 0.45, "azar": True}])
    guardar(nombre, desc, 16, [aire] + extra, [reverb(sala, 0.25)], pico, 1, "ambiente", 2.0)

guardar("ambiente_submarino", "Bajo el agua: presión grave y burbujas lejanas (bucle)", 16,
        [fondo("marron", 0, [filtro("lp", 320), {"tipo": "tremolo", "hz": 0.19, "prof": 0.5, "azar": True}]),
         fondo("rosa", -17, [{"tipo": "filtro", "modo": "bp", "corte": 480, "q": 2.0,
                              "lfo": {"hz": 0.11, "octavas": 0.8, "azar": True}}]),
         granos(0, 16, 2.5, [250, 700], [25, 80], -15, q=6.0, grano="burbuja")],
        [filtro("lp", 1400), reverb(0.6, 0.2)], -17, 1, "ambiente", 2.0)

# ---------------------------------------------------------------- mar, barcos y pesca
guardar("burbujas", "Burbujas al soltar el aire", 1.2,
        [granos(0, 0.8, 26, [350, 1100], [20, 60], 0, q=8.0, grano="burbuja", env=curva([(0, 0.4), (0.2, 1), (0.8, 0)]))],
        [filtro("lp", 2200), reverb(0.35, 0.12)], -13, 4)

guardar("remo", "Remo: la pala entra en el agua, empuja y gotea", 1.3,
        [golpe(0, "madera_hueca", 160, -13, 0.35, 0.2, 3),
         ruido(0.04, 0.55, "rosa", 0, [filtro("bp", 800, 0.9)], 0.25, 0.6),
         granos(0.1, 0.5, 40, [300, 900], [15, 45], -7, q=6.0, grano="burbuja"),
         granos(0.6, 0.45, 18, [1200, 2800], [8, 22], -15, q=9.0, grano="burbuja")],
        [filtro("lp", 4500), reverb(0.2, 0.08)], -12, 4)

guardar("vela_flamea", "Vela: la lona se hincha y restalla", 1.4,
        [ruido(0, 0.8, "rosa", -2, [filtro("bp", 420, 0.8), {"tipo": "tremolo", "hz": 9, "prof": 0.85, "azar": True}], 0.3, 0.4),
         ruido(0.55, 0.09, "blanco", -4, [filtro("lp", 2600)], 0.05, 0.8),
         ruido(0.82, 0.08, "blanco", -8, [filtro("lp", 2000)], 0.05, 0.8)],
        [reverb(0.2, 0.06)], -13, 3)

guardar("casco_cruje", "Casco: cuadernas que crujen y agua contra la madera", 1.6,
        [tono(0, 0.8, [(0, 130), (0.3, 175), (0.8, 120)], -4, "saw",
              [filtro("bp", 620, 4), {"tipo": "tremolo", "hz": 29, "prof": 0.95}]),
         golpe(0.85, "madera_hueca", [110, 140], -9, 0.6, 0.4, 7),
         ruido(0.7, 0.7, "rosa", -12, [filtro("bp", 600, 0.9)], 0.3, 0.5)],
        [filtro("lp", 3000), reverb(0.3, 0.12)], -14, 3)

guardar("cana_lanzar", "Caña: latigazo, sedal que corre y plof del corcho", 1.2,
        [ruido(0, 0.25, "rosa", -3, [filtro("bp", {"de": 700, "a": 3200, "t": 0.2}, 2.0)], 0.6, 0.3),
         granos(0.2, 0.45, 130, [2800, 5200], [1, 4], -14, q=8.0),
         tono(0.75, 0.1, [(0, 260), (0.1, 760)], 0, ataque=0.05, cola=0.6),
         ruido(0.75, 0.2, "rosa", -9, [filtro("bp", 1100, 1.0)], 0.05, 0.7)],
        [reverb(0.2, 0.08)], -13, 2)

guardar("pez_pica", "Picada: el corcho se hunde a tirones", 0.8,
        sum([[tono(t, 0.09, [(0, 240), (0.09, 620)], db, ataque=0.05, cola=0.6),
              ruido(t, 0.12, "rosa", db - 8, [filtro("bp", 1400, 1.0)], 0.05, 0.7)] for t, db in ((0, 0), (0.17, -3), (0.38, 0))], []),
        [reverb(0.2, 0.08)], -8, 2)

guardar("cana_recoger", "Recoger el sedal: carrete de madera", 0.9,
        [golpe(0.07 * i, "madera", 620 + 12 * i, -4, 0.12, 0.06, 1) for i in range(9)],
        [filtro("lp", 3800), reverb(0.2, 0.06)], -16, 2)

guardar("pez_sacado", "El pez sale del agua y colea", 1.1,
        [ruido(0, 0.45, "blanco", 0, [filtro("bp", 1600, 0.8)], 0.05, 0.8),
         granos(0.05, 0.5, 30, [500, 1800], [10, 35], -7, q=6.0, grano="burbuja")]
        + [ruido(0.5 + 0.13 * i, 0.07, "rosa", -6 - 2 * i, [filtro("bp", 900, 1.2)], 0.1, 0.6) for i in range(4)],
        [reverb(0.2, 0.08)], -10, 2)


# ---------------------------------------------------------------- caballo
def casco(t, db, f):
    return [golpe(t, "madera_hueca", f, db, 0.18, 0.12, 2), ruido(t, 0.07, "marron", db - 2, [filtro("lp", 650)], 0.05, 0.7),
            granos(t + 0.01, 0.06, 90, [1500, 3500], [2, 7], db - 16)]


guardar("galope", "Galope: un tranco de tres tiempos y el aire", 0.55,
        casco(0, -4, [150, 180]) + casco(0.11, -2, [170, 200]) + casco(0.18, -5, [140, 170]) + casco(0.29, 0, [120, 150]),
        [filtro("lp", 4000)], -8, 5)
guardar("caballo_paso", "Caballo al paso: dos apoyos sobre tierra", 0.6,
        casco(0, -2, [160, 190]) + casco(0.27, -4, [145, 175]), [filtro("lp", 3500)], -12, 5)
guardar("silbido", "Silbido para llamar al caballo", 1.1,
        [tono(0, 0.28, [(0, 1500), (0.2, 2300), (0.28, 2250)], 0, vib=(6, 0.15), ataque=0.15, cola=0.25),
         tono(0.4, 0.45, [(0, 1700), (0.15, 2600), (0.45, 1500)], 0, vib=(6, 0.15), ataque=0.1, cola=0.4),
         ruido(0, 0.85, "blanco", -26, [filtro("bp", 2100, 4)], 0.1, 0.3)],
        [reverb(0.6, 0.18)], -10, 2)

# ---------------------------------------------------------------- ruinas
guardar("losa_pisar", "Losa que se hunde y se ilumina", 1.3,
        [golpe(0, "piedra", 160, 0, 0.7, 0.3, 6), ruido(0, 0.3, "marron", -6, [filtro("lp", 600)], 0.1, 0.6),
         golpe(0.14, "campana", 660, -12, 0.6, 1.0, 4)],
        [filtro("lp", 5000), reverb(0.7, 0.22)], -9, 2)
guardar("losa_apaga", "Las losas se apagan: nota que cae y piedra", 1.2,
        [tono(0, 0.7, [(0, 420), (0.7, 150)], -5, "tri", vib=(8, 0.3)), golpe(0.05, "piedra", 120, 0, 0.8, 0.4, 8)],
        [filtro("lp", 2500), reverb(0.7, 0.22)], -11)
guardar("losa_sello", "El sello del cofre se rompe: piedra que corre y acorde", 2.6,
        [ruido(0, 1.1, "marron", -2, [filtro("lp", 500), {"tipo": "tremolo", "hz": 14, "prof": 0.6}], 0.15, 0.3),
         golpe(1.0, "piedra", 130, -4, 1.2, 0.5, 8)]
        + [golpe(1.05 + 0.14 * i, "campana", f, -8, 1.0, 1.4, 4) for i, f in enumerate([392, 494, 587, 784])],
        [filtro("lp", 6000), reverb(0.75, 0.25)], -8)
guardar("cofre_ruina", "Cofre antiguo: bisagra oxidada, tapa pesada y tesoro", 2.4,
        [tono(0, 0.75, [(0, 180), (0.4, 320), (0.75, 260)], -6, "saw",
              [filtro("bp", 1200, 4), {"tipo": "tremolo", "hz": 37, "prof": 0.95}]),
         golpe(0.8, "madera_hueca", 100, 0, 0.9, 0.5, 7), golpe(0.82, "metal", 520, -14, 0.5, 0.4, 2)]
        + [golpe(1.05 + 0.11 * i, "cristal", f, -13, 0.8, 0.8, 2) for i, f in enumerate([1047, 1319, 1568, 2093, 1760])],
        [filtro("lp", 7000), reverb(0.6, 0.2)], -7)

# ---------------------------------------------------------------- músicas
Am, F, G, Em = ["A2", "C4", "E4", "A4"], ["F2", "A3", "C4", "F4"], ["G2", "B3", "D4", "G4"], ["E2", "G3", "B3", "E4"]
Dm, C = ["D3", "F4", "A4", "D5"], ["C3", "E4", "G4", "C5"]
pieza("musica_cueva", "Cueva: campanas que resuenan sobre acordes graves", 41, 8.0,
      [Am, Am, F, Em, Am, Dm, Em, Am], ["E4", "A4", "B4", "C5", "E5"], "campana", 0.9)
pieza("musica_mar", "Mar: arpa que se mece en fa mayor", 53, 6.0,
      [F, C, Dm, F, G, C, Am, F, G, C, F], ["F4", "A4", "C5", "D5", "F5", "G5"], "cuerda", 0.75)
