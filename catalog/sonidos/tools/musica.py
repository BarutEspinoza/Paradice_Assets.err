# © 2026 Byleem Codex.
# Compone las recetas de música (musica_*.json) con las capas del generador: cuerda pulsada, campanas FM y colchón.
# Determinista (semilla fija):  python3 catalog/sonidos/tools/musica.py
import json
import random
from pathlib import Path

DIR = Path(__file__).resolve().parent.parent / "recetas"
NOTAS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(n):  # "A4" -> 440
    return round(440 * 2 ** ((NOTAS[n[0]] + 12 * (int(n[1]) - 4) - 9) / 12), 2)


def cuerda(f, t, d, g, pan, brillo):
    return {"tipo": "cuerda", "freq": f, "t": round(t, 3), "dur": d, "decaimiento": d * 1.1, "brillo": brillo,
            "ganancia_db": round(g, 1), "pan": pan, "env": {"puntos": [[0, 0], [0.012, 1], [d * 0.6, 0.7], [d, 0]]}}


def campana(f, t, d, g, pan):
    return {"tipo": "fm", "freq": f, "ratio": 2, "indice": {"de": 0.7, "a": 0.05, "t": 0.5}, "t": round(t, 3), "dur": d,
            "env": {"a": 0.015, "caida": d}, "ganancia_db": round(g, 1), "pan": pan}


def colchon(f, t, d, g, pan):
    return {"tipo": "osc", "forma": "tri", "freq": f, "t": round(t, 3), "dur": d, "ganancia_db": g, "pan": pan,
            "vibrato": {"hz": 4.2, "semitonos": 0.06},
            "env": {"puntos": [[0, 0], [d * 0.4, 1], [d * 0.65, 0.8], [d, 0]]},
            "fx": [{"tipo": "filtro", "modo": "lp", "corte": 700, "q": 0.707}]}


def pieza(nombre, desc, semilla, compas, acordes, escala, voz, sala):
    r = random.Random(semilla)
    capas, t = [], 0.6
    idx = len(escala) // 2
    for i, (bajo, *notas) in enumerate(acordes):
        for k, n in enumerate(notas[:3]):
            capas.append(colchon(hz(n), t, compas + 2.0, -22, (-0.4, 0.0, 0.4)[k]))
        capas.append(cuerda(hz(bajo), t, 4.5, -8, -0.1, 0.25))
        paso = compas / 8
        for k, j in enumerate([0, 1, 2, 1] if i % 2 == 0 else [0, 2, 1]):   # arpegio espaciado
            capas.append(cuerda(hz(notas[j % len(notas)]), t + paso * (1 + 2 * k) + r.uniform(-0.02, 0.02), 3.0,
                                -11 + r.uniform(-2, 1), 0.3 if k % 2 else -0.3, 0.3))
        # melodía: pocas notas, por grados cercanos; el primer y el último compás y alguno intermedio quedan libres
        if 0 < i < len(acordes) - 1 and i % 4 != 3:
            for b in sorted(r.sample([0, 2, 3, 4, 6], r.choice([2, 2, 3]))):
                idx = max(0, min(len(escala) - 1, idx + r.choice([-2, -1, -1, 1, 1, 2])))
                n, tn = hz(escala[idx]), t + paso * b + r.uniform(-0.02, 0.03)
                if voz == "campana":
                    capas.append(campana(n, tn, 3.0, -15 + r.uniform(-1.5, 1), r.uniform(-0.25, 0.25)))
                else:
                    capas.append(cuerda(n, tn, 3.2, -7 + r.uniform(-2, 0.5), 0.1, 0.45))
        t += compas
    fin = t
    for k, n in enumerate(acordes[0]):
        capas.append(cuerda(hz(n), fin + 0.12 * k, 5.0, -11, (-0.3, 0.0, 0.25, 0.35)[k], 0.25))
    receta = {"id": nombre, "categoria": "musica", "descripcion": desc, "duracion": round(fin + 6.5, 1), "variantes": 1,
              "canales": 2, "pico_db": -6, "capas": capas,
              "fx": [{"tipo": "filtro", "modo": "lp", "corte": 5200, "q": 0.707},
                     {"tipo": "reverb", "sala": sala, "mezcla": 0.28, "amortiguacion": 0.5}]}
    (DIR / (nombre + ".json")).write_text(json.dumps(receta, ensure_ascii=False, indent=1) + "\n")


C, Am, F, G = ["C3", "E4", "G4", "C5"], ["A2", "C4", "E4", "A4"], ["F2", "A3", "C4", "F4"], ["G2", "B3", "D4", "G4"]
Em, Dm = ["E3", "G4", "B4", "E5"], ["D3", "F4", "A4", "D5"]
pieza("musica_exploracion_dia", "Exploración de día: arpa serena en do mayor", 11, 6.0,
      [C, Am, F, C, F, G, Am, F, C, G, F, C], ["G4", "A4", "C5", "D5", "E5", "G5", "A5"], "cuerda", 0.6)
pieza("musica_exploracion_tarde", "Exploración de tarde: cuerdas y campanillas, algo más pensativa", 29, 6.4,
      [Am, F, C, G, Am, Em, F, C, Dm, G, Am], ["E4", "G4", "A4", "C5", "D5", "E5", "G5"], "campana", 0.7)
pieza("musica_noche", "Noche: notas muy espaciadas, casi una nana", 5, 8.0,
      [Am, Em, F, C, Dm, Am, F, G, Am], ["A4", "C5", "D5", "E5", "G5"], "campana", 0.8)
