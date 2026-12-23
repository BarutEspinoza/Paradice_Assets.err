#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Genera mapa_fabricacion.html a partir de recetas.json."""
import json, os, html
AQUI = os.path.dirname(os.path.abspath(__file__))
R = json.load(open(os.path.join(AQUI, "recetas.json"), encoding="utf-8"))["recetas"]
EST = {"mano": ("Mano", "#d9d3c4"), "mesa_trabajo": ("Mesa de trabajo", "#c98d4f"), "horno": ("Horno", "#e2643f"),
       "fundicion": ("Fundición", "#b9404a"), "yunque": ("Yunque", "#7f93a8"), "telar": ("Telar", "#9a6fc4"),
       "curtidor": ("Tina de curtido", "#a3733d"), "cocina": ("Cocina", "#d9a521"), "mesa_cantero": ("Mesa de cantero", "#8b8b86")}
CAT = [("estaciones", "Estaciones"), ("herramientas", "Herramientas"), ("armas", "Armas"), ("armaduras", "Armaduras"),
       ("mochilas", "Mochilas"), ("edificios", "Edificios de producción"), ("construccion", "Construcción y caminos"),
       ("muebles_y_luz", "Muebles y luz"), ("agricultura_y_ganaderia", "Agricultura y ganadería"),
       ("comida_y_remedios", "Comida y remedios")]
ORIGEN = [("Árboles y plantas", "tronco resina semilla_arbol fibra bayas flor semilla_cultivo trigo verdura"),
          ("Piedra y vetas", "piedra mineral_hierro mineral_cobre mineral_estano mineral_oro cuarzo"),
          ("Pala", "tierra arena grava arcilla sal"),
          ("Desplantador", "musgo insecto lombriz caracol"),
          ("Animales y agua", "piel carne_cruda pluma pescado leche huevo lana miel cera cubo_agua cubo_agua_mar")]
NOM = {"tronco": "Tronco", "resina": "Resina", "semilla_arbol": "Semilla de árbol", "fibra": "Fibra", "bayas": "Bayas",
       "flor": "Flor", "semilla_cultivo": "Semilla de cultivo", "trigo": "Trigo", "verdura": "Verdura", "piedra": "Piedra",
       "mineral_hierro": "Mineral de hierro", "mineral_cobre": "Mineral de cobre", "mineral_estano": "Mineral de estaño",
       "mineral_oro": "Mineral de oro", "cuarzo": "Cuarzo", "tierra": "Tierra", "arena": "Arena", "grava": "Grava",
       "arcilla": "Arcilla", "sal": "Sal", "musgo": "Musgo", "insecto": "Insectos", "lombriz": "Lombriz",
       "caracol": "Caracol", "piel": "Piel", "carne_cruda": "Carne cruda", "pluma": "Pluma", "pescado": "Pescado",
       "leche": "Leche", "huevo": "Huevo", "lana": "Lana", "miel": "Miel", "cera": "Cera", "cubo_agua": "Agua dulce",
       "cubo_agua_mar": "Agua de mar", "carbon": "Carbón", "pienso": "Pienso"}
for r in R:
    NOM.setdefault(r["resultado"], r["nombre"])
CORTO = {"carbon": "Carbón", "tela": "Tela", "antorcha": "Antorchas", "vidrio": "Vidrio", "argamasa": "Argamasa"}
NOM.update(CORTO)
crudos = [i for _, s in ORIGEN for i in s.split()]
faltan = {k for r in R for k in r["ingredientes"]} - set(crudos) - {r["resultado"] for r in R}
assert not faltan, faltan

# materiales procesados: un nodo por resultado, ordenados por profundidad
proc = {}
for r in R:
    if r["categoria"] == "materiales":
        proc.setdefault(r["resultado"], []).append(r)
def prof(i, visto=()):
    if i not in proc or i in visto: return 0
    return 1 + max(prof(k, visto + (i,)) for k in proc[i][0]["ingredientes"])
cols = [["tablones", "palos", "cuerda", "forraje", "tela", "carbon", "compost", "tinte_verde", "tinte_rojo", "sal", "tablillas", "adobe"],
        ["cal", "lingote_hierro", "lingote_cobre", "lingote_estano", "lingote_oro", "vidrio", "ladrillo", "teja", "vasija", "piedra_cortada", "pizarra"],
        ["clavos", "lingote_bronce", "argamasa", "cuero"]]
assert set(proc) == {x for c in cols for x in c}, set(proc) ^ {x for c in cols for x in c}

def nodo(i, color="#efe3c2", sub="", pref="n"):
    return (f'<div class="nodo" id="{pref}_{i}" style="border-left-color:{color}">{html.escape(NOM[i])}'
            + (f'<small>{sub}</small>' if sub else "") + "</div>")

h = ['''<!doctype html><html lang="es"><meta charset="utf-8"><title>Paradice · Mapa de fabricación</title><style>
*{box-sizing:border-box}body{margin:0;width:1920px;background:#1f1a16;color:#2b2018;font:15px/1.3 system-ui,"DejaVu Sans",sans-serif}
h1{color:#f3e6c4;margin:0;padding:24px 40px 4px;font-size:34px}h2{color:#f3e6c4;margin:28px 40px 12px;font-size:23px}
p{color:#cdbd97;margin:4px 40px}.ley{display:flex;gap:12px;margin:14px 40px;flex-wrap:wrap}
.ley span{padding:5px 12px;border-radius:5px;font-weight:600;background:#efe3c2;border-left:14px solid}
#grafo{position:relative;margin:0 40px;display:flex;justify-content:space-between;align-items:stretch}
#grafo svg{position:absolute;left:0;top:0;width:100%;height:100%;pointer-events:none}
.col{display:flex;flex-direction:column;justify-content:space-around;padding-top:44px;position:relative;z-index:1;width:230px;gap:5px}
.col h3{color:#f3e6c4;font-size:16px;margin:0 0 4px}.col>h3:first-child{position:absolute;top:0;left:0;white-space:nowrap}.grupo h3{margin-top:10px}
.nodo{background:#efe3c2;border-left:12px solid;border-radius:5px;padding:4px 10px;font-weight:600;min-height:28px}
.nodo small{display:block;font-weight:400;color:#6b5840;font-size:12px}
.cats{margin:0 40px}.cats h3{color:#f3e6c4;margin:20px 0 8px;font-size:18px}
.rej{display:grid;grid-template-columns:repeat(6,1fr);gap:10px}
.carta{background:#efe3c2;border-radius:6px;overflow:hidden}
.carta b{display:flex;justify-content:space-between;gap:6px;padding:5px 9px;color:#1b140e}
.carta div{padding:5px 8px;display:flex;flex-wrap:wrap;gap:4px}
.ch{background:#fff8e4;border:1px solid #c9b584;border-radius:4px;padding:0 6px;font-size:13px}
.ch.p{background:#cfe0b8;border-color:#8fa86b}
.pie{margin:24px 40px;padding-bottom:30px}</style><body>
<h1>Paradice · Mapa de fabricación</h1>
<p>Materia prima → material procesado → objeto. El color indica la estación donde se fabrica.</p><p>El carbón alimenta horno, fundición y cocina: sus líneas se omiten y aparece en la fórmula de cada material.</p><div class="ley">''']
for k, (n, c) in EST.items():
    h.append(f'<span style="border-color:{c}">{n}</span>')
h.append('</div><h2>1. De la materia prima a los materiales</h2><div id="grafo"><svg id="lineas"></svg><div class="col" style="justify-content:flex-start">')
h.append("<h3>Materias primas (por origen)</h3>")
for g, s in ORIGEN:
    h.append(f'<div class="grupo"><h3>{g}</h3></div>' + "".join(nodo(i, "#6f9a55", pref="r") for i in s.split()))
h.append("</div>")
for t, c in zip(["Primer procesado", "Con horno y fundición", "Avanzados"], cols):
    h.append(f'<div class="col"><h3>{t}</h3>')
    for i in c:
        r = proc[i][0]
        sub = " + ".join(f"{v} {NOM[k].lower()}" for k, v in r["ingredientes"].items()) + f" → {r['cantidad']}"
        h.append(nodo(i, EST[r["estacion"]][1], sub))
    h.append("</div>")
h.append("</div><h2>2. Orden de las estaciones</h2><div class=\"cats\"><div class=\"rej\" style=\"grid-template-columns:repeat(8,1fr)\">")
for k in ["mesa_trabajo", "telar", "horno", "cocina", "curtidor", "fundicion", "yunque"]:
    r = next(x for x in R if x["resultado"] == k)
    d = r["desbloqueo"]
    ant = "desde el inicio" if d == "inicio" else "tras: " + NOM[d].lower()
    h.append(f'<div class="carta"><b style="background:{EST[k][1]}">{EST[k][0]}</b><div>'
             + "".join(f'<span class="ch">{v} {NOM[i]}</span>' for i, v in r["ingredientes"].items())
             + f'<span class="ch">{ant}</span><span class="ch">se hace en: {EST[r["estacion"]][0].lower()}</span></div></div>')
h.append('</div></div><h2>3. Objetos (en verde, ingredientes que ya son procesados)</h2><div class="cats">')
for cat, titulo in CAT:
    lista = [r for r in R if r["categoria"] == cat]
    h.append(f'<h3>{titulo} ({len(lista)})</h3><div class="rej">')
    for r in lista:
        cant = f"×{r['cantidad']}" if r["cantidad"] > 1 else ""
        h.append(f'<div class="carta"><b style="background:{EST[r["estacion"]][1]}"><span>{html.escape(r["nombre"])}</span><span>{cant}</span></b><div>'
                 + "".join(f'<span class="ch{" p" if i in proc else ""}">{v} {html.escape(NOM[i])}</span>' for i, v in r["ingredientes"].items())
                 + "</div></div>")
    h.append("</div>")
aristas = [[("n_" if k in proc else "r_") + k, "n_" + i, EST[rs[0]["estacion"]][1]]
           for i, rs in proc.items() for k in rs[0]["ingredientes"] if k != "carbon"]
h.append('</div><p class="pie">Generado con gen_mapa.py desde recetas.json. Edificios, niveles y producción: ECONOMIA.md, sección 3.</p><script>')
h.append("const A=" + json.dumps(aristas) + ''';
const g=document.getElementById('grafo'),s=document.getElementById('lineas');
function dibuja(){const b=g.getBoundingClientRect();s.innerHTML=A.map(([a,z,c])=>{
const p=document.getElementById(a).getBoundingClientRect(),q=document.getElementById(z).getBoundingClientRect();
const y1=p.top+p.height/2-b.top,y2=q.top+q.height/2-b.top;let x1=p.right-b.left,x2=q.left-b.left,d;
if(x2<=x1){x1=p.left-b.left;d=`M${x1} ${y1}C${x1-60} ${y1} ${x2-60} ${y2} ${x2} ${y2}`}
else{const m=(x2-x1)/2;d=`M${x1} ${y1}C${x1+m} ${y1} ${x2-m} ${y2} ${x2} ${y2}`}
return `<path d="${d}" fill="none" stroke="${c}" stroke-width="2" opacity=".75"/><circle cx="${x2}" cy="${y2}" r="4" fill="${c}"/>`}).join('')}
dibuja();</script></body></html>''')
open(os.path.join(AQUI, "mapa_fabricacion.html"), "w", encoding="utf-8").write("".join(h))
print("ok", len(R), "recetas,", len(aristas), "enlaces")
