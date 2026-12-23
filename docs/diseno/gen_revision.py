#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Genera economia_revision.html (página autónoma para revisar la economía) desde recetas.json y sim_economia.py."""
import json, os
import sim_economia as S

AQUI = os.path.dirname(os.path.abspath(__file__))
FG = [0.5, 0.6, 0.75, 1.0, 1.25, 1.6, 2.0]      # multiplicadores del tiempo de recolección
FF = [0.25, 0.5, 0.75, 1.0, 1.5, 2.0]           # multiplicadores del tiempo de fabricación

NOM = dict(tronco="Tronco", resina="Resina", semilla_arbol="Semilla de árbol", fibra="Fibra", bayas="Bayas", flor="Flor",
    semilla_cultivo="Semilla de cultivo", trigo="Trigo", verdura="Verdura", piedra="Piedra", mineral_hierro="Mineral de hierro",
    mineral_cobre="Mineral de cobre", mineral_estano="Mineral de estaño", mineral_oro="Mineral de oro", cuarzo="Cuarzo",
    tierra="Tierra", arena="Arena", grava="Grava", arcilla="Arcilla", sal="Sal", musgo="Musgo", insecto="Insectos",
    lombriz="Lombriz", caracol="Caracol", piel="Piel", carne_cruda="Carne cruda", pluma="Pluma", pescado="Pescado",
    leche="Leche", huevo="Huevo", lana="Lana", miel="Miel", cera="Cera", cubo_agua="Agua dulce (cubo)",
    cubo_agua_mar="Agua de mar (cubo)", buey="Buey (se captura)", carbon="Carbón", tela="Tela", antorcha="Antorchas",
    vidrio="Vidrio", argamasa="Argamasa", pienso="Pienso")
for r in S.RECETAS:
    NOM.setdefault(r["resultado"], r["nombre"])

grid, casas = [], {c: [] for c in S.CASAS}
for g in FG:
    fila = []
    for f in FF:
        _, filas = S.simular(g, f)
        fila.append([round(x[1], 1) for x in filas])
    grid.append(fila)
    for c in S.CASAS:
        casas[c].append([[round(v, 1) for v in S.casa(c, g, f)] for f in FF])

# comparación de la durabilidad del pico de piedra
def pico(d):
    ant = S.DURAB["piedra"]; S.DURAB["piedra"] = d
    j, filas = S.simular(); S.DURAB["piedra"] = ant
    return {"rotos": j.roturas["pico_piedra"], "casaPiedra": round(next(x[1] for x in filas if x[0].startswith("Casa de piedra")))}

DATA = dict(rec=S.RECETAS, nom=NOM, golpear=S.GOLPEAR, recoger=S.RECOGER, golpes=S.GOLPES, golpeS=S.GOLPE_S,
    explorar=S.EXPLORAR, edificios=S.EDIFICIOS, casas=S.CASAS, hitos=[h[0] for h in S.HITOS], fg=FG, ff=FF,
    grid=grid, casaT=casas, pico={"90": pico(90), "60": pico(60)})

tpl = open(os.path.join(AQUI, "revision_plantilla.html"), encoding="utf-8").read()
out = tpl.replace("/*DATOS*/null", json.dumps(DATA, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/"))
p = os.path.join(AQUI, "economia_revision.html")
open(p, "w", encoding="utf-8").write(out)
print(p, round(len(out.encode()) / 1024), "KB")
