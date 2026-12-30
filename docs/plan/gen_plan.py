#!/usr/bin/env python3
"""Genera plan_juego_completo.html y la copia docs/PLAN_JUEGO.md desde PLAN_JUEGO_COMPLETO.md."""
import html, json, pathlib, re

AQUI = pathlib.Path(__file__).resolve().parent
md = (AQUI / "PLAN_JUEGO_COMPLETO.md").read_text(encoding="utf-8")
(AQUI.parent / "PLAN_JUEGO.md").write_text(md, encoding="utf-8")

def inline(t):
    t = html.escape(t, quote=False)
    t = re.sub(r"`([^`]+)`", r"<code>\1</code>", t)
    return re.sub(r"\*\*([^*]+)\*\*", r"<b>\1</b>", t)

def bloques(texto):
    out, ls, i = [], texto.split("\n"), 0
    while i < len(ls):
        l = ls[i]
        if not l.strip():
            i += 1
        elif l.startswith("```"):
            j = i + 1
            while not ls[j].startswith("```"):
                j += 1
            out.append("<pre tabindex=0>%s</pre>" % html.escape("\n".join(ls[i+1:j]), quote=False))
            i = j + 1
        elif l.startswith("|"):
            filas = []
            while i < len(ls) and ls[i].startswith("|"):
                filas.append([c.strip() for c in ls[i].strip("|").split("|")]); i += 1
            h = "".join("<th>%s</th>" % inline(c) for c in filas[0])
            b = "".join("<tr>%s</tr>" % "".join("<td>%s</td>" % inline(c) for c in f) for f in filas[2:])
            ancha = " class=ancha" if len(filas[0]) >= 4 else ""
            out.append("<div class=tabla tabindex=0><table%s><thead><tr>%s</tr></thead><tbody>%s</tbody></table></div>" % (ancha, h, b))
        elif l.startswith("### "):
            out.append("<h3>%s</h3>" % inline(l[4:])); i += 1
        elif re.match(r"(- |\d+\. )", l):
            tag = "ul" if l.startswith("-") else "ol"
            it = []
            while i < len(ls) and re.match(r"(- |\d+\. )", ls[i]):
                it.append("<li>%s</li>" % inline(re.sub(r"^(- |\d+\. )", "", ls[i]))); i += 1
            out.append("<%s>%s</%s>" % (tag, "".join(it), tag))
        else:
            out.append("<p>%s</p>" % inline(l)); i += 1
    return "\n".join(out)

partes = re.split(r"^## ", md, flags=re.M)
secs = [(p.split("\n", 1)[0], p.split("\n", 1)[1].strip()) for p in partes[1:]]
D = dict(secs)

def subs(texto):
    t = re.split(r"^### ", texto, flags=re.M)
    return t[0].strip(), [(x.split("\n", 1)[0], x.split("\n", 1)[1].strip()) for x in t[1:]]

etapas, linea = [], []
peso = {"S": 1, "M": 2, "L": 3, "XL": 4}
depende = {f[0]: f[3] for f in ([c.strip() for c in l.strip("|").split("|")] for l in D["Las etapas de un vistazo"].split("\n") if l.startswith("|")) if f[0].isdigit()}
for titulo, cuerpo in secs:
    m = re.match(r"Etapa (\d+)\. (.+)", titulo)
    if not m:
        continue
    n, nombre = m.group(1), m.group(2)
    cab, ss = subs(cuerpo)
    s = dict(ss)
    tam = re.search(r"Tamaño:\*\* (XL|L|M|S)", cab).group(1)
    det = "".join("<details><summary>%s</summary>%s</details>" % (inline(k), bloques(v))
                  for k, v in ss if k not in ("Meta", "Hecho cuando"))
    etapas.append(f"""<section class=etapa id=e{n}><h2><span class=num>{n}</span> {inline(nombre)} <span class="tam t{tam}">{tam}</span></h2>
<p class=meta><b>Meta:</b> {inline(s["Meta"])}</p><h3>Hecho cuando</h3><div class=checks>{bloques(s["Hecho cuando"])}</div>{det}</section>""")
    linea.append(f'<li><a href="#e{n}"><span class=num>{n}</span><span class=nom>{inline(nombre)}</span>'
                 f'<span class=barra><i class=t{tam} style="width:{peso[tam]*25}%"></i></span><b>{tam}</b><small>Depende de: {inline(depende[n])}</small></a></li>')

decis = []
_, ds = subs(D["Decisiones pendientes del propietario"])
datos = []
for tit, cuerpo in ds:
    k, preg = tit.split(". ", 1)
    ops = [l[2:] for l in cuerpo.split("\n") if l.startswith("- ")]
    porque = next(l for l in cuerpo.split("\n") if l.startswith("Por qué:"))
    decidida = next((l.strip("*") for l in cuerpo.split("\n") if l.startswith("**Decidida por el propietario")), "")
    botones = ""
    limpias = []
    for i, o in enumerate(ops):
        rec = o.startswith("[recomendada] ")
        o = o.replace("[recomendada] ", "")
        limpias.append(o)
        botones += '<button type=button data-d="%s" data-i="%d" aria-pressed=false>%s%s</button>' % (
            k, i, inline(o), " <em>recomendada</em>" if rec else "")
    datos.append([k, preg, limpias])
    decis.append(f'<fieldset class=card><legend><b>{k}.</b> {inline(preg)}</legend>{botones}<p class=nota>{inline(porque)}</p>' + (f'<p class=nota><b>{inline(decidida)}</b></p>' if decidida else '') + '</fieldset>')

def seccion(ident, titulo, claves):
    cuerpo = "".join("<h2>%s</h2>%s" % (inline(k.replace(" (transversal)", "")), bloques(D[k])) for k in claves)
    return f'<section id={ident}>{cuerpo}</section>'

intro = seccion("vision", "", ["Visión", "El pilar: «No eres el único que juega en este mundo»", "El ciclo del juego", "Novedades: aprobado y propuesto"])
hoy = seccion("hoy", "", ["Estado real de hoy"])
reparto = seccion("reparto", "", ["Cómo repartir el trabajo entre equipos"])
trans = "".join('<section><details class=trans id=x%d><summary>%s</summary>%s</details></section>' % (
    i, inline(k.replace(" (transversal)", "")), bloques(v)) for i, (k, v) in enumerate((k, v) for k, v in secs if k.endswith("(transversal)")))

CSS = """:root{--tierra:#3b2517;--madera:#7a4a24;--madera2:#a96c34;--perga:#f7e8c3;--perga2:#efd9a6;--tinta:#2e1d10;--suave:#6b4f33;--hoja:#35751f;--pasto:#6cbf3c;--barro:#a84a26;--oro:#f2b632;--cielo:#8fd0e8}
*{box-sizing:border-box}html{scroll-behavior:smooth;scroll-padding-top:64px}
body{margin:0;background:#2b4a22;background-image:linear-gradient(45deg,#31561f 25%,transparent 25%,transparent 75%,#31561f 75%),linear-gradient(45deg,#31561f 25%,transparent 25%,transparent 75%,#31561f 75%);background-size:16px 16px;background-position:0 0,8px 8px;color:var(--tinta);font:16px/1.45 system-ui,-apple-system,"Segoe UI",sans-serif;overflow-wrap:break-word}
h1,h2,h3,nav a,button,summary,.num,.tam,legend{font-family:ui-monospace,"Cascadia Mono",Menlo,Consolas,"DejaVu Sans Mono",monospace}
header{background:var(--cielo);border-bottom:6px solid var(--tierra);text-align:center;padding:18px 12px 0;overflow:hidden}
h1{margin:0;font-size:clamp(24px,5vw,40px);letter-spacing:2px;color:#fff6da;text-shadow:3px 3px 0 var(--tierra),-2px -2px 0 var(--tierra),2px -2px 0 var(--tierra),-2px 2px 0 var(--tierra)}
header p{margin:8px auto 12px;max-width:640px;font-weight:600}
.suelo{height:14px;background:var(--pasto);margin:0 -12px;border-top:4px solid var(--hoja)}
nav{position:sticky;top:0;z-index:9;background:var(--tierra);display:flex;gap:6px;overflow-x:auto;padding:8px;justify-content:safe center}
nav a{flex:none;color:var(--perga);text-decoration:none;font-weight:700;font-size:13px;padding:8px 11px;background:var(--madera);border:2px solid #000;box-shadow:inset 0 -3px 0 rgba(0,0,0,.35),inset 0 2px 0 rgba(255,255,255,.2)}
nav a:hover,nav a.on{background:var(--oro);color:var(--tinta)}
main{max-width:1060px;margin:0 auto;padding:0 10px 40px}
section{background:var(--perga);border:4px solid var(--tierra);box-shadow:0 0 0 4px var(--madera2),0 0 0 8px var(--tierra);margin:26px 8px;padding:16px;min-width:0}
h2{margin:14px 0 6px;font-size:clamp(18px,3.2vw,25px);color:var(--madera);border-bottom:4px dotted var(--madera2);padding-bottom:6px}
h2:first-child{margin-top:0}h3{margin:14px 0 6px;font-size:16px}
.num{display:inline-block;white-space:nowrap;background:var(--madera);color:var(--perga);padding:0 7px;border:2px solid var(--tierra)}
.etapa>h2{display:flex;gap:10px;align-items:flex-start}.etapa>h2 .tam{margin-left:auto}.tam{font-size:15px;padding:1px 9px;border:2px solid var(--tierra);color:var(--tinta)}
.tS,.tM{background:var(--pasto)}.tL{background:var(--oro)}.tXL{background:#ef8a5a}
.meta{background:#dcebb4;border:3px solid var(--hoja);padding:9px 11px;margin:8px 0}
.checks ul{list-style:none;padding:0}.checks li{position:relative;padding:3px 0 3px 26px}
.checks li::before{content:"";position:absolute;left:2px;top:6px;width:13px;height:13px;border:3px solid var(--tierra);background:#fff6df}
details{border:3px solid var(--tierra);background:var(--perga2);margin:8px 0;padding:0 10px}
summary{cursor:pointer;font-weight:700;padding:9px 0}details[open]>summary{border-bottom:3px dotted var(--madera2);margin-bottom:8px}
.trans{border:0;background:none;padding:0;margin:0}.trans>summary{font-size:18px;color:var(--madera);padding:0}
.tabla{overflow-x:auto;margin:8px 0}table{border-collapse:collapse;width:100%;font-size:14px;background:#fff6df}
th,td{border:2px solid var(--madera2);padding:5px 8px;text-align:left;vertical-align:top;overflow-wrap:normal}th{background:var(--madera);color:#fff6da}
code{font-size:.88em;background:#fff6df;padding:0 3px;overflow-wrap:anywhere}
pre{background:var(--tierra);color:var(--perga);padding:10px;overflow-x:auto;font-size:13px}
.linea{list-style:none;padding:0;margin:8px 0}.linea a{display:grid;grid-template-columns:36px minmax(0,230px) 1fr 30px;gap:8px;align-items:center;color:var(--tinta);text-decoration:none;padding:4px}
.linea small{grid-column:2/-1;color:var(--suave);font-size:12px}.linea a:hover{background:#ffe9a8}.linea .num{text-align:center}.barra{height:18px;background:#e3c98f;border:2px solid var(--tierra)}
.barra i{display:block;height:100%;box-shadow:inset 0 -5px 0 rgba(0,0,0,.2)}
.grid{display:grid;gap:12px;grid-template-columns:repeat(auto-fit,minmax(min(100%,420px),1fr))}
fieldset.card{background:var(--perga2);border:3px solid var(--tierra);padding:10px;margin:0;min-width:0}legend{background:var(--perga);border:2px solid var(--tierra);padding:3px 8px;font-size:14px}
button{cursor:pointer;background:var(--perga);color:var(--tinta);border:2px solid var(--tierra);padding:8px 10px;font-size:13px;font-weight:700;box-shadow:inset 0 -3px 0 rgba(59,37,23,.25);text-align:left}
fieldset button{display:block;width:100%;margin:5px 0}button:hover{background:#ffe9a8}
button[aria-pressed=true]{background:var(--hoja);color:#fff}button[aria-pressed=true]::before{content:"\\2714  "}
em{font-size:11px;font-style:normal;background:var(--oro);color:var(--tinta);padding:0 5px;border:1px solid var(--tierra);white-space:nowrap}
.nota{color:var(--suave);font-size:14px;margin:6px 0}
#copiar{background:var(--barro);color:#fff;font-size:16px;padding:12px 16px;margin:12px 0}
textarea{width:100%;min-height:220px;font:13px ui-monospace,monospace}
a:focus-visible,button:focus-visible,summary:focus-visible{outline:3px solid #1463c9;outline-offset:1px}
@media(max-width:600px){section{padding:11px;margin:22px 8px}.linea a{grid-template-columns:34px 1fr 26px}.linea .nom{grid-column:2/4}.linea .barra{grid-column:2}
th,td{padding:4px 5px;font-size:13px}table.ancha{min-width:520px}}
@media(prefers-reduced-motion:reduce){html{scroll-behavior:auto}}"""

JS = """const D=__D__;let G={};try{G=JSON.parse(localStorage.getItem("fb_plan")||"{}")||{}}catch(e){}
const $=s=>document.querySelector(s),B=[...document.querySelectorAll("button[data-d]")];
function pintar(){B.forEach(b=>b.setAttribute("aria-pressed",String(G[b.dataset.d]===+b.dataset.i)));
$("#cuenta").textContent=D.filter(d=>d[0] in G).length+" de "+D.length+" respondidas"}
B.forEach(b=>b.addEventListener("click",()=>{const k=b.dataset.d,i=+b.dataset.i;if(G[k]===i)delete G[k];else G[k]=i;
try{localStorage.setItem("fb_plan",JSON.stringify(G))}catch(e){}pintar()}));pintar();
$("#copiar").addEventListener("click",async()=>{const t="Mis respuestas sobre el plan de Paradice\\n"+D.map(d=>d[0]+". "+d[1]+" -> "+(d[0] in G?d[2][G[d[0]]]:"(sin responder)")).join("\\n"),r=$("#resumen");
r.hidden=false;r.value=t;let ok=false;try{await navigator.clipboard.writeText(t);ok=true}catch(e){r.focus();r.select();try{ok=document.execCommand("copy")}catch(_){}}
$("#estado").textContent=ok?"Copiado. Pégalo en el chat.":"No se pudo copiar solo: selecciona el texto de abajo y cópialo."});
function abrir(){const e=document.getElementById(location.hash.slice(1));if(e&&e.tagName==="DETAILS"){e.open=true}}addEventListener("hashchange",abrir);abrir();"""

nav = [("vision", "Visión"), ("hoy", "Hoy"), ("linea", "Etapas")] + [("e%d" % i, str(i)) for i in range(1, len(etapas) + 1)] + [("reparto", "Equipos"), ("temas", "Sistemas"), ("decisiones", "Decisiones")]
pagina = f"""<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Paradice · Plan del juego completo</title><link rel="icon" href="data:,"><style>{CSS}</style></head><body>
<header><h1>PARADICE</h1><p>Plan del juego completo en {len(etapas)} etapas. No eres el único que juega en este mundo.</p><div class=suelo></div></header>
<nav aria-label="Secciones">{"".join('<a href="#%s">%s</a>' % x for x in nav)}</nav><main>
{intro}
<section id=linea><h2>Línea de etapas</h2><p class=nota>El largo de la barra es el tamaño relativo (M, L, XL). Debajo, de qué etapas depende. No son fechas.</p><ol class=linea>{"".join(linea)}</ol></section>
{hoy}
{"".join(etapas)}
{reparto}
<div id=temas>{trans}</div>
<section id=decisiones><h2>Decisiones (todas tomadas: las recomendadas)</h2><p class=nota>Toca una respuesta (otra vez para quitarla). Se guarda en este navegador. <b id=cuenta></b></p>
<div class=grid>{"".join(decis)}</div><button id=copiar type=button>Copiar mis respuestas</button> <span id=estado role=status></span>
<textarea id=resumen hidden readonly aria-label="Mis respuestas"></textarea></section>
</main><script>{JS.replace("__D__", json.dumps(datos, ensure_ascii=False))}</script></body></html>"""
(AQUI / "plan_juego_completo.html").write_text(pagina, encoding="utf-8")
print(len(etapas), "etapas,", len(datos), "decisiones,", len(pagina.encode()), "bytes")
