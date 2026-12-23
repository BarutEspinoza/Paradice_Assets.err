#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Simulación sencilla (valores esperados, sin azar) del progreso de un jugador.
Lee recetas.json. Uso: python3 sim_economia.py [--tablas] [--factor 1.0]
--factor multiplica el tiempo de recolección (1.5 = jugador tranquilo, 0.8 = jugador experto)."""
import argparse, json, math, os, sys
from collections import defaultdict

AQUI = os.path.dirname(os.path.abspath(__file__))
RECETAS = json.load(open(os.path.join(AQUI, "recetas.json"), encoding="utf-8"))["recetas"]
REC = {}
for x in RECETAS:                      # la primera receta de cada resultado es la que usa la simulación
    REC.setdefault(x["resultado"], x)

GOLPE_S = 0.6                          # segundos por golpe (animación)
EXPLORAR = 1.35                        # caminar, buscar, pelear, ordenar inventario
COLOCAR_S = 3.0                        # segundos por pieza de construcción puesta en el mundo

# Casas de referencia: planta 4x4 (16 suelos), 36 bloques de muro (la puerta ocupa 2) y 20 de tejado.
CASAS = {
    "madera":   {"suelo_tablas": 16, "pared_madera": 33, "puerta": 1, "ventana_madera": 1, "techo_paja": 20},
    "troncos":  {"suelo_troncos": 16, "muro_troncos": 33, "puerta_troncos": 1, "ventana_troncos": 1, "techo_tablillas": 20},
    "adobe":    {"suelo_adobe": 16, "muro_adobe": 33, "puerta_adobe": 1, "ventana_adobe": 1, "techo_paja": 20},
    "piedra":   {"suelo_piedra": 16, "pared_piedra": 32, "puerta_piedra": 1, "ventana_piedra": 2, "techo_pizarra": 20},
    "ladrillo": {"suelo_ladrillo": 16, "pared_ladrillo": 30, "puerta_ladrillo": 1, "ventana_ladrillo": 4, "techo_teja": 20},
}
NIVELES = ["mano", "madera", "piedra", "hierro"]
GOLPES = {"arbol": [14, 11, 8, 4], "roca": [14, 11, 8, 4], "mena": [0, 0, 10, 5], "cavar": [0, 4, 3, 2]}
DURAB = {"madera": 40, "piedra": 90, "hierro": 300}
FAMILIA = {"arbol": "hacha", "roca": "pico", "mena": "pico", "cavar": "pala"}

# materia: (actividad, unidades por acción, s de viaje por acción, subproductos por acción)
GOLPEAR = {
    "tronco": ("arbol", 5, 5, {"resina": .3, "semilla_arbol": 1.0, "pluma": .2}),
    "piedra": ("roca", 3, 7, {}),
    "mineral_hierro": ("mena", 3, 25, {}), "mineral_cobre": ("mena", 3, 25, {}),
    "mineral_estano": ("mena", 3, 35, {}), "mineral_oro": ("mena", 1.5, 90, {}), "cuarzo": ("mena", 1.5, 45, {}),
    "tierra": ("cavar", 2, 1, {"lombriz": .15}), "arena": ("cavar", 2, 3, {}),
    "grava": ("cavar", 2, 3, {}), "arcilla": ("cavar", 2, 4, {}),
}
# materia: (unidades, segundos, herramienta necesaria)
RECOGER = {
    "fibra": (3, 4, None), "bayas": (3, 6, None), "resina": (1, 15, None), "pluma": (2, 15, None),
    "semilla_arbol": (2, 8, None), "semilla_cultivo": (1, 10, None), "flor": (1, 8, None),
    "musgo": (2, 6, "pala_jardinero"), "insecto": (1, 8, "pala_jardinero"), "lombriz": (1, 6, "pala_jardinero"),
    "caracol": (1, 10, None), "sal": (2, 15, "pala_madera"), "trigo": (2, 20, None), "verdura": (2, 20, None),
    "piel": (2, 75, "lanza_piedra"), "carne_cruda": (3, 75, "lanza_piedra"), "pescado": (1, 30, "cana_pescar"),
    "cubo_agua": (1, 8, "cubo"), "cubo_agua_mar": (1, 40, "cubo"),
    "leche": (2, 20, "corral"), "lana": (2, 20, "corral"), "huevo": (2, 15, "corral"),
    "miel": (1, 20, "colmenar"), "cera": (1, 20, "colmenar"),
    "buey": (1, 360, "lazo"),
}
HORNOS = {"horno", "fundicion", "cocina", "curtidor"}   # trabajan solos: el jugador solo pierde media espera

# Edificios productivos. Nivel 1 se fabrica con su receta; 'coste' es la mejora para LLEGAR a ese nivel.
# ciclo en s; prob = probabilidad por ciclo de cada secundario; insumo por hora.
EDIFICIOS = {
 "aserradero": {"principal": "tronco", "insumo": "forraje 20/h (1 buey o vaca)", "niveles": [
   {"coste": {}, "ciclo": 15, "n": 1, "alm": 120, "prob": {"resina": .05, "semilla_arbol": .08}},
   {"coste": {"tablones": 30, "lingote_hierro": 8, "cuerda": 4}, "ciclo": 10, "n": 1, "alm": 240, "prob": {"resina": .07, "semilla_arbol": .10}},
   {"coste": {"tablones": 60, "piedra": 40, "lingote_hierro": 14, "clavos": 16}, "ciclo": 8, "n": 1, "alm": 360, "prob": {"resina": .10, "semilla_arbol": .12}},
   {"coste": {"tablones": 100, "ladrillo": 40, "lingote_hierro": 20, "clavos": 32}, "ciclo": 6, "n": 1, "alm": 480, "prob": {"resina": .13, "semilla_arbol": .14}},
   {"coste": {"tablones": 160, "ladrillo": 80, "lingote_hierro": 30, "lingote_bronce": 12, "lingote_oro": 2}, "ciclo": 5, "n": 1, "alm": 600, "prob": {"resina": .16, "semilla_arbol": .16}}]},
 "mina": {"principal": "piedra", "insumo": "forraje 20/h; carbón opcional (funde solo: 2 mineral + 2 carbón = 1 lingote)", "niveles": [
   {"coste": {}, "ciclo": 20, "n": 1, "alm": 240, "prob": {"carbon": .10, "mineral_hierro": .05}},
   {"coste": {"tablones": 20, "piedra": 60, "lingote_hierro": 6}, "ciclo": 15, "n": 1, "alm": 480, "prob": {"carbon": .12, "mineral_hierro": .07, "mineral_cobre": .06, "mineral_estano": .03}},
   {"coste": {"tablones": 50, "piedra": 120, "lingote_hierro": 14, "cuerda": 8}, "ciclo": 12, "n": 1, "alm": 720, "prob": {"carbon": .14, "mineral_hierro": .09, "mineral_cobre": .07, "mineral_estano": .04, "cuarzo": .02}},
   {"coste": {"tablones": 80, "ladrillo": 60, "lingote_hierro": 24, "lingote_bronce": 8}, "ciclo": 10, "n": 1, "alm": 960, "prob": {"carbon": .16, "mineral_hierro": .11, "mineral_cobre": .08, "mineral_estano": .05, "cuarzo": .03, "mineral_oro": .01}},
   {"coste": {"tablones": 120, "ladrillo": 100, "lingote_hierro": 32, "lingote_oro": 2}, "ciclo": 8, "n": 1, "alm": 1200, "prob": {"carbon": .18, "mineral_hierro": .14, "mineral_cobre": .10, "mineral_estano": .06, "cuarzo": .04, "mineral_oro": .02}}]},
 "huerto": {"principal": "trigo", "insumo": "riego (cubo o pozo); compost opcional +50 % velocidad. Se elige cultivo: trigo, verdura o bayas", "niveles": [
   {"coste": {}, "ciclo": 60, "n": 1, "alm": 30, "prob": {"semilla_cultivo": .15, "fibra": .5}},
   {"coste": {"tablones": 20, "piedra": 10, "compost": 6}, "ciclo": 45, "n": 1, "alm": 60, "prob": {"semilla_cultivo": .18, "fibra": .6}},
   {"coste": {"tablones": 40, "piedra": 30, "compost": 12, "vasija": 2}, "ciclo": 40, "n": 2, "alm": 90, "prob": {"semilla_cultivo": .2, "fibra": .8}},
   {"coste": {"tablones": 60, "ladrillo": 20, "compost": 20, "clavos": 16}, "ciclo": 35, "n": 2, "alm": 140, "prob": {"semilla_cultivo": .22, "fibra": 1.0}},
   {"coste": {"tablones": 80, "ladrillo": 40, "compost": 30, "lingote_bronce": 8}, "ciclo": 30, "n": 3, "alm": 200, "prob": {"semilla_cultivo": .25, "fibra": 1.2}}]},
 "corral": {"principal": "huevo", "insumo": "forraje o pienso 10/h por animal. Con vaca/cabra da leche; con oveja, lana", "niveles": [
   {"coste": {}, "ciclo": 120, "n": 1, "alm": 12, "prob": {"pluma": .3}},
   {"coste": {"tablones": 30, "cuerda": 6, "forraje": 10}, "ciclo": 100, "n": 1, "alm": 24, "prob": {"pluma": .4}},
   {"coste": {"tablones": 50, "piedra": 30, "clavos": 16}, "ciclo": 90, "n": 2, "alm": 36, "prob": {"pluma": .5, "piel": .03}},
   {"coste": {"tablones": 70, "ladrillo": 30, "clavos": 24}, "ciclo": 75, "n": 2, "alm": 60, "prob": {"pluma": .6, "piel": .05}},
   {"coste": {"tablones": 100, "ladrillo": 60, "lingote_hierro": 10}, "ciclo": 60, "n": 3, "alm": 90, "prob": {"pluma": .7, "piel": .08}}]},
 "colmenar": {"principal": "miel", "insumo": "ninguno (flores cerca: +25 %)", "niveles": [
   {"coste": {}, "ciclo": 180, "n": 1, "alm": 6, "prob": {"cera": .30}},
   {"coste": {"tablones": 16, "resina": 3}, "ciclo": 150, "n": 1, "alm": 12, "prob": {"cera": .35}},
   {"coste": {"tablones": 30, "resina": 6, "tela": 2}, "ciclo": 120, "n": 1, "alm": 18, "prob": {"cera": .40}},
   {"coste": {"tablones": 45, "resina": 10, "clavos": 16}, "ciclo": 100, "n": 1, "alm": 24, "prob": {"cera": .45}},
   {"coste": {"tablones": 60, "resina": 14, "lingote_bronce": 4}, "ciclo": 90, "n": 2, "alm": 36, "prob": {"cera": .50}}]},
}

class Juego:
    def __init__(s, factor=1.0, fabrica=1.0):
        s.t = 0.0; s.f = factor; s.fc = fabrica      # fc multiplica los tiempos de fabricación
        s.inv = defaultdict(float); s.hechos = set(); s.dur = {}
        s.edif = {}                     # nombre -> {nivel, buf}
        s.forraje = 0.0; s.ocupado = set(); s.roturas = defaultdict(int); s.gasto = defaultdict(float)

    # ---- tiempo y producción pasiva
    def pasa(s, dt, motivo="otros"):
        s.t += dt; s.gasto[motivo] += dt
        for nom, e in s.edif.items():
            L = EDIFICIOS[nom]["niveles"][e["nivel"] - 1]
            if nom in ("aserradero", "mina"):
                if s.forraje <= 0: continue
                s.forraje -= 20 / 3600 * dt
            ciclos = dt / L["ciclo"]
            buf = e["buf"]; libre = L["alm"] - sum(buf.values())
            sale = {EDIFICIOS[nom]["principal"]: L["n"] * ciclos}
            for k, p in L["prob"].items(): sale[k] = sale.get(k, 0) + p * ciclos
            total = sum(sale.values()); r = min(1.0, max(0.0, libre) / total) if total else 0
            for k, v in sale.items(): buf[k] = buf.get(k, 0) + v * r

    def recoger_edificios(s, item):
        for e in s.edif.values():
            if e["buf"].get(item, 0) >= 5:
                s.pasa(30, "recoger producción")
                for k, v in e["buf"].items(): s.inv[k] += v
                e["buf"].clear()
                return True
        return False

    # ---- herramientas
    def mejor(s, fam):
        for i in (3, 2, 1):
            if f"{fam}_{NIVELES[i]}" in s.dur: return i
        return 0

    def gastar(s, fam, i, golpes):
        k = f"{fam}_{NIVELES[i]}"
        s.dur[k] -= golpes
        if s.dur[k] <= 0:
            del s.dur[k]; s.inv[k] = 0; s.roturas[k] += 1
            if k not in s.ocupado and not (set(REC[k]["ingredientes"]) & s.ocupado): s.asegura(k, 1)

    # ---- obtención
    def asegura(s, item, n):
        while s.inv[item] < n - 1e-9:
            if s.recoger_edificios(item): continue
            if item in ("mineral_hierro", "lingote_hierro") and s.edif.get("mina", {}).get("buf", {}).get("mineral_hierro", 0) >= 2:
                for e in [s.edif["mina"]]:
                    s.pasa(30, "recoger producción")
                    for k, v in e["buf"].items(): s.inv[k] += v
                    e["buf"].clear()
                continue
            if item in GOLPEAR: s.golpear(item)
            elif item in RECOGER: s.recoger(item)
            elif item in REC: s.fabricar(item)
            else: raise SystemExit("sin fuente para " + item)

    def golpear(s, item):
        act, rinde, viaje, sub = GOLPEAR[item]
        fam = FAMILIA[act]
        i = s.mejor(fam)
        if GOLPES[act][i] == 0:
            nec = f"{fam}_piedra" if act == "mena" else f"{fam}_madera"
            if nec in s.ocupado: raise SystemExit("ciclo de herramienta en " + item)
            s.asegura(nec, 1); i = s.mejor(fam)
        if item == "piedra" and i == 0:          # piedras sueltas del suelo
            s.pasa(5 * EXPLORAR * s.f, "piedra"); s.inv["piedra"] += 1; return
        g = GOLPES[act][i]
        s.pasa((viaje + g * GOLPE_S + 1.5) * EXPLORAR * s.f, item)
        s.inv[item] += rinde
        for k, v in sub.items(): s.inv[k] += v
        if i: s.gastar(fam, i, g)

    def recoger(s, item):
        rinde, seg, req = RECOGER[item]
        if req:
            if req in EDIFICIOS: s.construir(req)
            else: s.asegura(req, 1)
        s.pasa(seg * EXPLORAR * s.f, item); s.inv[item] += rinde

    def fabricar(s, item):
        r = REC[item]
        if r["id"] in s.ocupado: raise SystemExit("receta circular: " + item)
        s.ocupado.add(r["id"])
        if r["estacion"] != "mano": s.estacion(r["estacion"])
        d = r["desbloqueo"]
        if d != "inicio" and d not in s.hechos: s.asegura(d, 1)
        # reunir todos los ingredientes a la vez (una sub-fabricación puede consumir los ya reunidos)
        for _ in range(20):
            for k, v in r["ingredientes"].items(): s.asegura(k, v)
            if all(s.inv[k] >= v - 1e-9 for k, v in r["ingredientes"].items()): break
        for k, v in r["ingredientes"].items(): s.inv[k] -= v
        ts = r["tiempo_s"]
        s.pasa((max(3, ts / 2) if r["estacion"] in HORNOS else ts) * s.fc, "fabricar")
        s.inv[item] += r["cantidad"]; s.hechos.add(item)
        for niv, du in DURAB.items():
            if item.endswith("_" + niv) and item.split("_")[0] in ("hacha", "pico", "pala"): s.dur[item] = du
        s.ocupado.discard(r["id"])

    def estacion(s, est):
        if est == "fogata" or est in REC:
            if est not in s.hechos: s.asegura(est, 1)

    def construir(s, nom):
        if nom in s.edif: return
        s.asegura(nom, 1)
        if nom in ("aserradero", "mina"):
            if "buey" not in s.hechos: s.asegura("buey", 1); s.hechos.add("buey")
        s.edif[nom] = {"nivel": 1, "buf": {}}
        if nom in ("aserradero", "mina"): s.alimentar()

    def alimentar(s):
        if any(n in s.edif for n in ("aserradero", "mina")) and s.forraje < 10:
            s.asegura("forraje", 30); s.inv["forraje"] -= 30; s.forraje += 30

    def mejorar(s, nom, nivel):
        s.construir(nom)
        while s.edif[nom]["nivel"] < nivel:
            coste = EDIFICIOS[nom]["niveles"][s.edif[nom]["nivel"]]["coste"]
            for _ in range(20):
                for k, v in coste.items(): s.alimentar(); s.asegura(k, v)
                if all(s.inv[k] >= v - 1e-9 for k, v in coste.items()): break
            for k, v in coste.items(): s.inv[k] -= v
            s.edif[nom]["nivel"] += 1

# (nombre, objetos a tener, edificios {nombre: nivel}, objetivo en minutos (mín, máx))
def mochila(n): return {n: 1}
HITOS = [
 ("Hacha y pico de madera", {"hacha_madera": 1, "pico_madera": 1}, {}, (0.5, 3)),
 ("Mesa de trabajo y fogata", {"mesa_trabajo": 1, "fogata": 1}, {}, (1.5, 6)),
 ("Hacha y pico de piedra", {"hacha_piedra": 1, "pico_piedra": 1}, {}, (3, 10)),
 ("Cofre y lanza", {"cofre": 1, "lanza_piedra": 1}, {}, (5, 15)),
 ("Pala, desplantador y mochila básica", {"pala_piedra": 1, "pala_jardinero": 1, "mochila_basica": 1}, {}, (8, 20)),
 ("Primera casa de madera 4x4 y cama", dict(CASAS["madera"], cama=1), {}, (15, 20)),
 ("Horno y antorchas", {"horno": 1, "antorcha": 6}, {}, (15, 35)),
 ("Huerto, cocina y primer pan", {"cocina": 1, "pan": 4}, {"huerto": 1}, (25, 50)),
 ("Fundición y primer lingote de hierro", {"fundicion": 1, "lingote_hierro": 1}, {}, (30, 65)),
 ("Yunque", {"yunque": 1}, {}, (35, 75)),
 ("Hacha, pico y pala de hierro", {"hacha_hierro": 1, "pico_hierro": 1, "pala_hierro": 1}, {}, (45, 100)),
 ("Casa de piedra 4x4", CASAS["piedra"], {}, (55, 110)),
 ("Telar, curtidor y mochila intermedia", {"mochila_intermedia": 1}, {}, (60, 130)),
 ("Buey y aserradero-vivero N1", {}, {"aserradero": 1}, (75, 150)),
 ("Mina N1 y corral", {}, {"mina": 1, "corral": 1}, (85, 170)),
 ("Espada y escudo de hierro, armadura de cuero", {"espada_hierro": 1, "escudo_hierro": 1, "peto_cuero": 1}, {}, (95, 190)),
 ("Aserradero N2 y mina N2", {}, {"aserradero": 2, "mina": 2}, (110, 220)),
 ("Armadura de hierro completa", {"casco_hierro": 1, "peto_hierro": 1, "grebas_hierro": 1}, {}, (130, 250)),
 ("Mochila de viajero", {"mochila_viajero": 1}, {}, (150, 270)),
 ("Casa de ladrillo 4x4", CASAS["ladrillo"], {}, (170, 290)),
 ("Aserradero N3 y mina N3", {}, {"aserradero": 3, "mina": 3, "huerto": 2, "colmenar": 1}, (200, 330)),
 ("Largo plazo: aserradero y mina N5", {"lampara_cuarzo": 2}, {"aserradero": 5, "mina": 5}, (330, 900)),
]

def simular(factor=1.0, fabrica=1.0, hasta=None):
    """Recorre los hitos; 'hasta' corta antes del hito cuyo nombre empiece así."""
    j = Juego(factor, fabrica); filas = []; ant = 0.0
    for nom, objs, edifs, (lo, hi) in HITOS:
        if hasta and nom.startswith(hasta): break
        for _ in range(10):
            for e, n in edifs.items(): j.mejorar(e, n)
            for k, v in objs.items(): j.alimentar(); j.asegura(k, v)
            if all(j.inv[k] >= v - 1e-9 for k, v in objs.items()): break
        for k, v in objs.items():
            if not k.startswith(("hacha_", "pico_", "pala_", "mochila_")) and k not in REC_ESTACIONES:
                j.inv[k] -= v      # colocado o consumido
                if k in PIEZAS: j.pasa(COLOCAR_S * v, "colocar")
        m = j.t / 60
        estado = "rápido" if m < lo else ("lento" if m > hi else "ok")
        filas.append((nom, m, m - ant, lo, hi, estado)); ant = m
    return j, filas

PIEZAS = {x["resultado"] for x in RECETAS if "pieza" in x}

# cada casa se mide construyéndola en su momento de la partida (justo antes del hito indicado)
ANTES_DE = {"madera": "Primera casa", "troncos": "Primera casa", "adobe": "Fundición", "piedra": "Casa de piedra", "ladrillo": "Casa de ladrillo"}

def casa(nombre, factor=1.0, fabrica=1.0):
    """Minutos (recolectar, fabricar, colocar) que añade construir una casa."""
    j, _ = simular(factor, fabrica, hasta=ANTES_DE[nombre])
    ant = dict(j.gasto); plan = CASAS[nombre]
    for _ in range(10):
        for k, v in plan.items(): j.asegura(k, v)
        if all(j.inv[k] >= v - 1e-9 for k, v in plan.items()): break
    j.pasa(COLOCAR_S * sum(plan.values()), "colocar")
    d = {k: (v - ant.get(k, 0)) / 60 for k, v in j.gasto.items()}
    fab, col = d.pop("fabricar", 0), d.pop("colocar", 0)
    return sum(d.values()), fab, col

REC_ESTACIONES = {x["resultado"] for x in RECETAS if x["categoria"] == "estaciones"}

def validar():
    fallos = []
    res = {x["resultado"] for x in RECETAS}
    for x in RECETAS:
        for k in x["ingredientes"]:
            if k not in res and k not in GOLPEAR and k not in RECOGER: fallos.append(f"{x['id']}: ingrediente sin fuente {k}")
        d = x["desbloqueo"]
        if d != "inicio" and d not in res: fallos.append(f"{x['id']}: desbloqueo desconocido {d}")
        if x["estacion"] != "mano" and x["estacion"] not in res: fallos.append(f"{x['id']}: estación desconocida {x['estacion']}")
    for x in RECETAS:                                  # cada receta se puede llegar a fabricar
        try:
            j = Juego()
            if x["resultado"] == REC[x["resultado"]]["resultado"]:
                j.fabricar(x["resultado"])
        except (SystemExit, RecursionError) as e:
            fallos.append(f"{x['id']}: {e}")
    return fallos

def tablas():
    def c(d): return ", ".join(f"{v} {k}" for k, v in d.items()) or "receta"
    out = []
    for nom, e in EDIFICIOS.items():
        out.append(f"\n### {nom.capitalize()} (principal: {e['principal']}; insumo: {e['insumo']})\n")
        out.append("| Nivel | Coste de la mejora | Ciclo (s) | Sale | Principal/h | Secundarios (prob. por ciclo) | Almacén |\n|---|---|---|---|---|---|---|")
        for i, L in enumerate(e["niveles"], 1):
            coste = c(L["coste"]) if L["coste"] else "receta `%s`: %s" % (nom, c(REC[nom]["ingredientes"]))
            prob = ", ".join(f"{k} {round(p*100)} %" for k, p in L["prob"].items())
            out.append(f"| {i} | {coste} | {L['ciclo']} | {L['n']} | {round(3600/L['ciclo']*L['n'])} | {prob} | {L['alm']} |")
    return "\n".join(out)

if __name__ == "__main__":
    ap = argparse.ArgumentParser(); ap.add_argument("--tablas", action="store_true"); ap.add_argument("--factor", type=float, default=1.0)
    a = ap.parse_args()
    if a.tablas: print(tablas()); sys.exit()
    fallos = validar()
    print(f"Recetas: {len(RECETAS)}; fallos de integridad: {len(fallos)}")
    for f in fallos: print("  " + f)
    j, filas = simular(a.factor)
    print(f"\n{'Hito':62} {'min':>6} {'tramo':>6} {'objetivo':>10}  estado")
    for nom, m, d, lo, hi, e in filas:
        print(f"{nom:62} {m:6.1f} {d:6.1f} {f'{lo:g}-{hi:g}':>10}  {e}")
    print("\nHerramientas rotas y rehechas:", dict(j.roturas))
    top = sorted(j.gasto.items(), key=lambda x: -x[1])[:8]
    print("Dónde se va el tiempo (min):", ", ".join(f"{k} {v/60:.0f}" for k, v in top))
    print("\nCasas 4x4 (min)          recolectar  fabricar  colocar  total")
    for c in CASAS:
        r_, f_, p_ = casa(c)
        print(f"  {c:22} {r_:10.1f} {f_:9.1f} {p_:8.1f} {r_ + f_ + p_:6.1f}")
    _, lento = simular(1.6); _, rapido = simular(0.75)
    print("\nSensibilidad (min)       experto x0.75   medio x1   tranquilo x1.6")
    for a_, b_, c_ in zip(rapido, filas, lento):
        if b_[0].startswith(("Hacha y pico de piedra", "Fundición", "Buey", "Armadura de hierro", "Aserradero N3", "Largo")):
            print(f"  {b_[0][:36]:36} {a_[1]:8.0f} {b_[1]:10.0f} {c_[1]:12.0f}")
