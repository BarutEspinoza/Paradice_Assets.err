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


# ---- Etapa 1: noche tensa y combate (con tambores suaves).
def tambor(f, t, g, pan=0.0):
    return {"tipo": "modal", "material": "madera_hueca", "freq": f, "t": round(t, 3), "decaimiento": 1.0, "golpe_ms": 4,
            "ganancia_db": round(g, 1), "pan": pan}


def bombo(t, g):
    return {"tipo": "osc", "forma": "sine", "freq": {"de": 110, "a": 48, "t": 0.12}, "t": round(t, 3), "dur": 0.4,
            "env": {"a": 0.006, "caida": 0.38}, "ganancia_db": round(g, 1)}


def guardar(nombre, desc, dur, capas, sala):
    receta = {"id": nombre, "categoria": "musica", "descripcion": desc, "duracion": dur, "variantes": 1, "canales": 2,
              "pico_db": -6, "capas": capas, "fx": [{"tipo": "filtro", "modo": "lp", "corte": 4800, "q": 0.707},
                                                    {"tipo": "reverb", "sala": sala, "mezcla": 0.24, "amortiguacion": 0.55}]}
    (DIR / (nombre + ".json")).write_text(json.dumps(receta, ensure_ascii=False, indent=1) + "\n")


def noche_tensa():
    """La menor con sextas y segundas: pedal grave, latido y campanas sueltas."""
    r = random.Random(17)
    capas, compas = [], 6.0
    acordes = [["A2", "E3", "C4"], ["A2", "F3", "C4"], ["A2", "E3", "B3"], ["G2", "D3", "A3"],
               ["F2", "C3", "A3"], ["E2", "B2", "G3"], ["A2", "E3", "C4"], ["A2", "E3", "B3"]]
    for i, ac in enumerate(acordes):
        t = 0.4 + i * compas
        for k, n in enumerate(ac):
            capas.append(colchon(hz(n), t, compas + 2.0, -16 - 2 * k, (0.0, -0.4, 0.4)[k]))
        for j in range(4):   # latido
            capas.append(bombo(t + j * 1.5, -13))
            capas.append(bombo(t + j * 1.5 + 0.28, -17))
        for j in range(8):   # cuerda que insiste
            capas.append(cuerda(hz(ac[1]) if j % 4 != 3 else hz(ac[2]), t + j * 0.75, 0.8, -15 + r.uniform(-2, 0), -0.25, 0.2))
        if i % 2 == 1:
            for b, n in zip((1.5, 3.7), r.sample(["E5", "F5", "B4", "C5"], 2)):
                capas.append(campana(hz(n), t + b, 2.6, -16, r.uniform(-0.3, 0.3)))
    guardar("musica_noche_tensa", "Noche tensa: latido grave, cuerda que insiste y campanas sueltas",
            round(0.4 + len(acordes) * compas + 3.0, 1), capas, 0.75)


def combate():
    """Mi menor a 116 pulsos: tambores de madera, bajo en corcheas y una melodía corta."""
    r = random.Random(23)
    capas, pulso = [], 60.0 / 116
    compas = pulso * 4
    acordes = [["E2", "E3", "G3", "B3"], ["E2", "E3", "G3", "B3"], ["C2", "C3", "E3", "G3"], ["D2", "D3", "F3", "A3"]] * 5
    motivo = [["E4", "G4", "A4", "B4"], ["B4", "A4", "G4", "E4"], ["C5", "B4", "G4", "E4"], ["D5", "B4", "A4", "D4"]]
    for i, (bajo, *notas) in enumerate(acordes):
        t = 0.1 + i * compas
        for k, n in enumerate(notas):
            capas.append(colchon(hz(n), t, compas + 0.4, -23, (-0.4, 0.0, 0.4)[k]))
        for j in range(8):
            capas.append(cuerda(hz(bajo) * (2 if j in (3, 7) else 1), t + j * pulso / 2, 0.5, -9 if j % 2 == 0 else -13, 0.0, 0.3))
        for j in (0, 2):
            capas.append(bombo(t + j * pulso, -7))
        capas.append(bombo(t + 2.5 * pulso, -12))
        for j, f in ((1, 190), (3, 200), (3.5, 150)):
            capas.append(tambor(f, t + j * pulso, -13 if j != 3.5 else -17, 0.25 if f > 160 else -0.25))
        if i >= 4:
            for j, n in zip((0, 1.5, 2, 3), motivo[i % 4]):
                capas.append(cuerda(hz(n), t + j * pulso + r.uniform(-0.01, 0.01), 0.9, -9 + r.uniform(-1.5, 0.5),
                                    0.2 if i % 8 < 4 else -0.2, 0.45))
    guardar("musica_combate", "Combate: tambores de madera, bajo vivo y arpa corta", round(0.1 + len(acordes) * compas + 1.2, 1), capas, 0.45)


if __name__ == "__main__":
    pieza("musica_exploracion_dia", "Exploración de día: arpa serena en do mayor", 11, 6.0,
          [C, Am, F, C, F, G, Am, F, C, G, F, C], ["G4", "A4", "C5", "D5", "E5", "G5", "A5"], "cuerda", 0.6)
    pieza("musica_exploracion_tarde", "Exploración de tarde: cuerdas y campanillas, algo más pensativa", 29, 6.4,
          [Am, F, C, G, Am, Em, F, C, Dm, G, Am], ["E4", "G4", "A4", "C5", "D5", "E5", "G5"], "campana", 0.7)
    pieza("musica_noche", "Noche: notas muy espaciadas, casi una nana", 5, 8.0,
          [Am, Em, F, C, Dm, Am, F, G, Am], ["A4", "C5", "D5", "E5", "G5"], "campana", 0.8)
    noche_tensa()
    combate()
