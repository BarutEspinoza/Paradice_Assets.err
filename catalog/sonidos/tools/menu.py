# © 2026 Byleem Codex.
# Compone el tema principal del menú (musica_menu.json): una melodía escrita a mano en forma A-B-A', en bucle.
#   python3 catalog/sonidos/tools/menu.py
import json

from musica import DIR, Am, C, Dm, Em, F, G, bombo, campana, colchon, cuerda, hz

PULSO = 60.0 / 76
COMPAS = PULSO * 4
CRUCE = 2.5
# melodía por compás: (pulso en el que entra, nota)
A = [[(0, "E4"), (1, "G4"), (2, "C5"), (3.5, "B4")], [(0, "D5"), (2, "B4"), (3, "G4")],
     [(0, "C5"), (1, "E5"), (2, "D5"), (3, "C5")], [(0, "A4"), (2, "F4"), (3, "G4")],
     [(0, "E4"), (1, "G4"), (2, "C5"), (3.5, "D5")], [(0, "E5"), (2, "D5"), (3, "B4")],
     [(0, "C5"), (1, "A4"), (2, "F4"), (3, "A4")], [(0, "G4"), (2, "C5")]]
B = [[(0, "E5"), (1.5, "D5"), (2, "C5")], [(0, "B4"), (2, "G4")],
     [(0, "A4"), (1, "C5"), (2, "F5"), (3, "E5")], [(0, "E5"), (2, "C5")],
     [(0, "D5"), (1.5, "C5"), (2, "A4")], [(0, "C5"), (2, "A4"), (3, "C5")],
     [(0, "D5"), (1, "B4"), (2, "G4"), (3, "A4")], [(0, "B4"), (2, "D5")]]


def menu():
    partes = [([C, G, Am, F, C, G, F, C], A, 0), ([Am, Em, F, C, Dm, F, G, G], B, 1), ([C, G, Am, F, C, G, F, C], A, 2)]
    capas, t = [], 0.1
    for acordes, melodia, vuelta in partes:
        for i, (bajo, *notas) in enumerate(acordes):
            for k, n in enumerate(notas):
                capas.append(colchon(hz(n), t, COMPAS + 1.2, -21, (-0.4, 0.0, 0.4)[k]))
            capas.append(cuerda(hz(bajo), t, 3.0, -9, -0.1, 0.25))
            capas.append(cuerda(hz(bajo), t + 2 * PULSO, 2.0, -13, -0.1, 0.25))
            for j in range(8):   # arpegio en corcheas
                n = notas[(0, 1, 2, 1)[j % 4]]
                capas.append(cuerda(hz(n), t + j * PULSO / 2, 1.2, -15 - (j % 2), 0.3 if j % 2 else -0.3, 0.3))
            for b, n in melodia[i]:
                capas.append(cuerda(hz(n), t + b * PULSO, 2.4, -6, 0.08, 0.5))
                if vuelta == 2:
                    capas.append(campana(hz(n) * 2, t + b * PULSO, 2.2, -21, -0.2))
            if vuelta > 0:       # latido suave desde la parte central
                capas.append(bombo(t, -15))
                capas.append(bombo(t + 2 * PULSO, -18))
            t += COMPAS
    receta = {"id": "musica_menu", "categoria": "musica", "descripcion": "Tema principal: el del menú, en bucle",
              "duracion": round(t - 0.1 + CRUCE, 2), "variantes": 1, "canales": 2, "pico_db": -6, "loop": True,
              "crossfade": CRUCE, "capas": capas,
              "fx": [{"tipo": "filtro", "modo": "lp", "corte": 5200, "q": 0.707},
                     {"tipo": "reverb", "sala": 0.65, "mezcla": 0.26, "amortiguacion": 0.5}]}
    (DIR / "musica_menu.json").write_text(json.dumps(receta, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    menu()
