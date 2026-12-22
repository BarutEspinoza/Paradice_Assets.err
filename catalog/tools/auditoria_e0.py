#!/usr/bin/env python3
"""Auditoria E0 del catalogo a escala real (res 64 = 32 px/m, res 32 = 16 px/m).

Para cada entrada del catalogo (y un persona de referencia de 1,75 m):
  1. Renderiza con `pixmotor-cli ... --scale real --res N --dirs 1` (vista down, animacion idle, semilla por defecto).
     Los renders se cachean en /tmp/claude-0/e0_cache/r<res>/<id>/.
  2. Mide la caja de pixeles opacos (alfa >= 128, la sombra queda fuera) y el numero de pixeles opacos.
  3. Compara con el tamano esperado en px: ancho = w*ppm; alto = (h*cos40 + fondo*sen40)*ppm.
     Usa size_m reportado por el motor (que ya aplica escala_real.json) y la proyeccion del cabeceo de 40 grados.
  4. Clasifica: se_queda / se_regenera / se_rescata_la_idea.
  5. Escribe en docs/orquestacion/e0/: auditoria_e0.csv, resumen.json, hojas de contacto y INFORME_E0.md.

Uso:
  python3 catalog/tools/auditoria_e0.py [--cli RUTA] [--jobs N] [--no-hojas]
Requiere Python 3 y Pillow. El CLI se toma de --cli, de $PIXMOTOR_CLI o de la ruta por defecto.
"""
import argparse
import csv
import io
import json
import math
import os
import subprocess
import sys
import time
from collections import Counter, defaultdict
from concurrent.futures import ProcessPoolExecutor, as_completed
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

REPO = Path(__file__).resolve().parents[2]
CATALOG = REPO / "catalog"
OUT = REPO / "docs" / "orquestacion" / "e0"
CACHE = Path("/tmp/claude-0/e0_cache")
DEFAULT_CLI = "/tmp/claude-0/pm-main-build/pixmotor-cli"

RES_LIST = [64, 32]
PERSONA_HEIGHT_PARAM = 0.97      # height=0.97 da 1,752 m de altura para un adulto de 30 anos
ALPHA_UMBRAL = 128               # pixel opaco a efectos de caja y conteo
MIN_LADO = {64: 6, 32: 4}        # lado minimo de la caja (px) para legibilidad
MIN_OPACOS_64 = 30               # pixeles opacos minimos a res 64
TOL_ASPECTO = 0.35               # tolerancia de relacion de aspecto frente a la real
COS40 = math.cos(math.radians(40))
SEN40 = math.sin(math.radians(40))
HOJA_MAX_BYTES = 4 * 1024 * 1024
CLASES = ("se_queda", "se_regenera", "se_rescata_la_idea")
COLOR_CLASE = {"se_queda": (46, 125, 50), "se_regenera": (198, 40, 40), "se_rescata_la_idea": (249, 168, 37)}
TEXTO_CLASE = {"se_queda": (255, 255, 255), "se_regenera": (255, 255, 255), "se_rescata_la_idea": (0, 0, 0)}
ETIQUETA_CLASE = {"se_queda": "SE QUEDA", "se_regenera": "SE REGENERA", "se_rescata_la_idea": "SE RESCATA"}


# ---------------------------------------------------------------- render (proceso hijo)

def run_render(job):
    """Renderiza un objeto (o el persona de referencia) y mide su celda idle, vista down."""
    res, name, outdir = job["res"], job["name"], Path(job["outdir"])
    outdir.mkdir(parents=True, exist_ok=True)
    meta_path = outdir / f"{name}.json"
    res_out = {"id": job["id"], "res": res, "error": None}
    try:
        if not (meta_path.exists() and (outdir / json.loads(meta_path.read_text(encoding="utf-8"))["combined_sheet"]).exists()):
            cmd = [job["cli"]] + job["cmd"] + ["--scale", "real", "--res", str(res), "--dirs", "1", "--out", str(outdir)]
            p = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
            if p.returncode != 0 or not meta_path.exists():
                res_out["error"] = (p.stderr or p.stdout or "sin salida").strip()[-300:]
                return res_out
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        scale = meta["scale"]
        fw, fh = meta["frame"]["width"], meta["frame"]["height"]
        anims = meta["animations"]
        anim = "idle" if "idle" in anims else next(iter(anims))
        row = anims[anim]["rows"].get("down", 0)
        sheet = Image.open(outdir / meta["combined_sheet"]).convert("RGBA")
        if sheet.height < (row + 1) * fh:
            raise ValueError("hoja combinada mas corta que la fila pedida")
        cell = sheet.crop((0, row * fh, fw, row * fh + fh))
        cell.save(outdir / "celda_idle_down.png")
        mask = cell.getchannel("A").point(lambda a: 255 if a >= ALPHA_UMBRAL else 0)
        bb = mask.getbbox()
        bw = bb[2] - bb[0] if bb else 0
        bh = bb[3] - bb[1] if bb else 0
        res_out.update({
            "bbox_w": bw, "bbox_h": bh, "opacos": mask.histogram()[255],
            "alfa_max": cell.getchannel("A").getextrema()[1],
            "ppm": scale["px_per_m"], "size_m": scale["size_m"],
            "anim": anim, "fw": fw, "fh": fh,
            "anchor": [meta["anchor"]["x"], meta["anchor"]["y"]],
            "cell": str(outdir / "celda_idle_down.png"),
            "meta_path": str(meta_path),
        })
    except Exception as exc:  # render o lectura fallida: se clasifica como error de render
        res_out["error"] = f"{type(exc).__name__}: {exc}"[:300]
    return res_out


# ---------------------------------------------------------------- clasificacion

def esperado_px(size_m, ppm):
    ancho, fondo, alto = size_m
    return ancho * ppm, (alto * COS40 + fondo * SEN40) * ppm


def clasificar(res, r, en_rango):
    """Devuelve (clase, motivo, etiqueta_motivo, error_aspecto, ratio_medido, ratio_esperado, ew, eh).

    El aspecto se compara con la caja sin el contorno de 1 px por lado del motor (selective outline).
    Si la diferencia en ambos lados es <= 2 px, se considera error de cuantizacion y no falla el aspecto.
    """
    ppm = r["ppm"]
    ew, eh = esperado_px(r["size_m"], ppm)
    bw, bh = r["bbox_w"], r["bbox_h"]
    cw, ch = max(bw - 2, 1), max(bh - 2, 1)          # caja sin contorno
    ratio_esp = ew / eh if eh > 0 else 0.0
    ratio_med = cw / ch if bw and bh else 0.0
    error = abs(ratio_med / ratio_esp - 1) if ratio_esp > 0 and ratio_med > 0 else float("inf")
    lado = min(bw, bh)
    if lado == 0:
        return ("se_rescata_la_idea", f"sin pixeles con alfa >= {ALPHA_UMBRAL} (alfa maxima {r.get('alfa_max', 0)})",
                "legibilidad", error, ratio_med, ratio_esp, ew, eh)
    if lado < MIN_LADO[res]:
        return ("se_rescata_la_idea",
                f"demasiado pequeno: lado minimo {lado} px < {MIN_LADO[res]} px", "legibilidad", error, ratio_med, ratio_esp, ew, eh)
    if res == 64 and r["opacos"] < MIN_OPACOS_64:
        return ("se_rescata_la_idea",
                f"{r['opacos']} px opacos < {MIN_OPACOS_64}", "legibilidad", error, ratio_med, ratio_esp, ew, eh)
    if not en_rango:
        return "se_regenera", "fuera del rango de escala real", "rango", error, ratio_med, ratio_esp, ew, eh
    desvio_px = max(abs(cw - ew), abs(ch - eh))
    if min(ew, eh) >= MIN_LADO[res] and error > TOL_ASPECTO and desvio_px > 2:
        return ("se_regenera",
                f"relacion de aspecto {ratio_med:.2f} frente a {ratio_esp:.2f} reales (error {error * 100:.0f} %)",
                "aspecto", error, ratio_med, ratio_esp, ew, eh)
    return "se_queda", "dentro de rango, legible y con aspecto correcto", "ok", error, ratio_med, ratio_esp, ew, eh


def rango_texto(e, esc):
    """Rango plausible de escala_real.json que aplica a la entrada (entradas > recetas > categorias > arquetipos)."""
    rec = e.get("recipe")
    top = e["category"].split("/")[0]
    fuentes = [
        esc.get("entries", {}).get(e["id"]),
        esc.get("recipes", {}).get(rec),
        esc.get("categories", {}).get(top) if rec not in esc.get("recipes", {}) else None,
        esc.get("archetypes", {}).get(rec) or esc.get("archetypes", {}).get(e["id"]),
    ]
    for f in fuentes:
        if f and "range" in f:
            return "; ".join(f"{k} {v[0]}-{v[1]} m" for k, v in f["range"].items())
    return "sin rango"


# ---------------------------------------------------------------- hojas de contacto

def fuente(size):
    for nombre in ("DejaVuSans.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(nombre, size)
        except OSError:
            continue
    return ImageFont.load_default()


def recortar_etiqueta(texto, fnt, ancho_max):
    if fnt.getlength(texto) <= ancho_max:
        return texto
    while texto and fnt.getlength(texto + "~") > ancho_max:
        texto = texto[:-1]
    return texto + "~"


def hoja_partes(celdas, ref, res, u, chunk):
    """Compone la hoja de una categoria en partes de `chunk` celdas. Devuelve lista de (bytes_png)."""
    ppm = int(round(ref["ppm"] * u))
    fnt_lab = fuente(10 * u)
    pad, gap, lb_h = 6 * u, 12 * u, 26 * u
    margen = 10 * u
    ref_img = Image.open(ref["cell"]).convert("RGBA").resize((ref["fw"] * u, ref["fh"] * u), Image.NEAREST)
    ref_anc = (ref["anchor"][0] * u, ref["anchor"][1] * u)
    partes = []
    for ini in range(0, len(celdas), chunk):
        grupo = celdas[ini:ini + chunk]
        datos = []
        for c in grupo:
            img = Image.open(c["cell"]).convert("RGBA").resize((c["fw"] * u, c["fh"] * u), Image.NEAREST)
            anc = (c["anchor"][0] * u, c["anchor"][1] * u)
            datos.append((c, img, anc))
        above = max(max(ref_anc[1], d[2][1]) for d in datos)
        below = max(max(ref_img.height - ref_anc[1], d[1].height - d[2][1]) for d in datos)
        h_cont = above + below + 2 * pad
        w_cont = max(ref_img.width + gap + d[1].width + 2 * pad for d in datos)
        # ancho de celda: suficiente para la etiqueta mas larga (acotado)
        etiquetas = [f"{d[0]['id']}" for d in datos]
        w_lab = max(int(fnt_lab.getlength(t)) + 8 * u for t in etiquetas)
        w_cell = max(w_cont, min(w_lab, 300 * u))
        cols = min(6, len(datos))
        filas = math.ceil(len(datos) / cols)
        ancho_lienzo = margen * 2 + cols * w_cell + (cols - 1) * gap
        alto_lienzo = margen * 2 + filas * (h_cont + lb_h) + (filas - 1) * gap
        lienzo = Image.new("RGBA", (ancho_lienzo, alto_lienzo), (255, 255, 255, 255))
        dib = ImageDraw.Draw(lienzo)
        for i, (c, img, anc) in enumerate(datos):
            fila, col = divmod(i, cols)
            x0 = margen + col * (w_cell + gap)
            y0 = margen + fila * (h_cont + lb_h + gap)
            # fondo de cuadricula de 1 m
            dib.rectangle([x0, y0, x0 + w_cell - 1, y0 + h_cont - 1], fill=(243, 239, 230, 255))
            ground = y0 + pad + above
            # cuadricula de 1 m alineada con la linea de suelo
            for gx in range(x0, x0 + w_cell, ppm):
                dib.line([(gx, y0), (gx, y0 + h_cont - 1)], fill=(214, 207, 191, 255))
            for gy in range(ground, y0 - 1, -ppm):
                dib.line([(x0, gy), (x0 + w_cell - 1, gy)], fill=(214, 207, 191, 255))
            for gy in range(ground + ppm, y0 + h_cont, ppm):
                dib.line([(x0, gy), (x0 + w_cell - 1, gy)], fill=(214, 207, 191, 255))
            # persona a la izquierda, elemento a la derecha, ambos apoyados en la misma linea de suelo
            lienzo.alpha_composite(ref_img, (x0 + pad, ground - ref_anc[1]))
            lienzo.alpha_composite(img, (x0 + pad + ref_img.width + gap, ground - anc[1]))
            # etiqueta bajo la celda, color de la clase
            ly0 = y0 + h_cont
            color = COLOR_CLASE[c["clase"]]
            dib.rectangle([x0, ly0, x0 + w_cell - 1, ly0 + lb_h - 1], fill=color + (255,))
            txt = recortar_etiqueta(f"{c['id']}", fnt_lab, w_cell - 8 * u)
            dib.text((x0 + 4 * u, ly0 + 2 * u), txt, font=fnt_lab, fill=TEXTO_CLASE[c["clase"]])
            dib.text((x0 + 4 * u, ly0 + 13 * u), ETIQUETA_CLASE[c["clase"]] + f"  res {res}", font=fuente(8 * u),
                     fill=TEXTO_CLASE[c["clase"]])
        buf = io.BytesIO()
        lienzo.convert("RGB").save(buf, format="PNG", optimize=True)
        partes.append(buf.getvalue())
    return partes


def escribir_hojas(celdas_por, ref_por_res, out_dir):
    """celdas_por[(res, top)] = lista de celdas; escribe hoja_<categoria>_<res>[_k].png con particion automatica."""
    escritas = []
    for (res, top), celdas in sorted(celdas_por.items(), key=lambda kv: (kv[0][0] * -1, kv[0][1])):
        u = 2 if res == 32 else 1
        chunk = 30
        while True:
            partes = hoja_partes(celdas, ref_por_res[res], res, u, chunk)
            if all(len(p) <= HOJA_MAX_BYTES for p in partes) or chunk == 1:
                break
            chunk = max(1, chunk // 2)
        for k, datos in enumerate(partes, 1):
            nombre = f"hoja_{top}_{res}.png" if len(partes) == 1 else f"hoja_{top}_{res}_{k}.png"
            (out_dir / nombre).write_bytes(datos)
            escritas.append(nombre)
    return escritas


# ---------------------------------------------------------------- principal

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--cli", default=os.environ.get("PIXMOTOR_CLI", DEFAULT_CLI))
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    ap.add_argument("--no-hojas", action="store_true", help="no generar hojas de contacto")
    args = ap.parse_args()
    t0 = time.time()
    OUT.mkdir(parents=True, exist_ok=True)
    CACHE.mkdir(parents=True, exist_ok=True)

    # 1. inventario del motor (tamano real de cada entrada, ya escalado por escala_real.json)
    audit_path = CACHE / "audit_motor.json"
    subprocess.run([args.cli, "catalog", "audit", "--catalog", str(CATALOG), "--out", str(audit_path)],
                   capture_output=True, text=True)
    entradas = json.loads(audit_path.read_text(encoding="utf-8"))
    esc = json.loads((CATALOG / "escala_real.json").read_text(encoding="utf-8"))
    fuera_motor = sum(1 for e in entradas if not e.get("ok", True))

    # 2. renders en paralelo: persona de referencia + todas las entradas, a cada res
    jobs = []
    for res in RES_LIST:
        jobs.append({"id": "_ref_persona", "name": "persona", "res": res, "cli": args.cli,
                     "cmd": ["render", "persona", "--param", f"height={PERSONA_HEIGHT_PARAM}"],
                     "outdir": str(CACHE / f"r{res}" / "_ref_persona")})
        for e in entradas:
            if e.get("origin") == "arquetipo":   # humanoid, dog, cat... se renderizan como arquetipo del motor
                cmd = ["render", e["id"]]
            else:
                cmd = ["catalog", "render", e["id"], "--catalog", str(CATALOG)]
            jobs.append({"id": e["id"], "name": e["id"], "res": res, "cli": args.cli, "cmd": cmd,
                         "outdir": str(CACHE / f"r{res}" / e["id"])})
    resultados = {}
    with ProcessPoolExecutor(max_workers=args.jobs) as ex:
        futuros = {ex.submit(run_render, j): j for j in jobs}
        for f in as_completed(futuros):
            r = f.result()
            resultados[(r["res"], r["id"])] = r
    t_render = time.time() - t0

    ref_por_res = {}
    for res in RES_LIST:
        r = resultados[(res, "_ref_persona")]
        if r["error"]:
            sys.exit(f"error en persona de referencia res {res}: {r['error']}")
        alto_persona = (r["size_m"][2])
        if abs(alto_persona - 1.75) > 0.02:
            sys.exit(f"persona de referencia mide {alto_persona} m, se esperaban 1,75 m")
        ref_por_res[res] = r

    # 3. clasificacion y CSV
    filas = []
    for res in RES_LIST:
        for e in entradas:
            r = resultados[(res, e["id"])]
            rango = rango_texto(e, esc)
            en_rango = bool(e.get("ok", True))
            if r["error"]:
                clase, motivo, tag = "se_rescata_la_idea", f"error de render: {r['error']}", "render"
                bw = bh = opac = 0
                err = ratio_med = ratio_esp = ew = eh = None
            else:
                clase, motivo, tag, err, ratio_med, ratio_esp, ew, eh = clasificar(res, r, en_rango)
                bw, bh, opac = r["bbox_w"], r["bbox_h"], r["opacos"]
            filas.append({
                "id": e["id"], "category": e["category"], "res": res, "bbox_w": bw, "bbox_h": bh,
                "expected_range": rango, "expected_w_px": None if ew is None else round(ew, 2),
                "expected_h_px": None if eh is None else round(eh, 2),
                "ratio_error_pct": None if err is None or err == float("inf") else round(err * 100, 1),
                "ratio_medido": None if ratio_med is None else round(ratio_med, 3),
                "ratio_esperado": None if ratio_esp is None else round(ratio_esp, 3),
                "opaque_px": opac, "lado_min_px": min(bw, bh), "en_rango_motor": en_rango,
                "clase": clase, "motivo": motivo, "motivo_tag": tag,
                "_cell": r.get("cell"), "_r": r,
            })

    columnas = ["id", "category", "res", "bbox_w", "bbox_h", "expected_range", "expected_w_px", "expected_h_px",
                "ratio_error_pct", "ratio_medido", "ratio_esperado", "opaque_px", "lado_min_px", "en_rango_motor",
                "clase", "motivo"]
    with open(OUT / "auditoria_e0.csv", "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=columnas, extrasaction="ignore")
        w.writeheader()
        for f in filas:
            w.writerow(f)

    # 4. resumen
    por_clase = {res: Counter() for res in RES_LIST}
    por_cat = {res: defaultdict(Counter) for res in RES_LIST}
    motivos = {res: Counter() for res in RES_LIST}
    for f in filas:
        por_clase[f["res"]][f["clase"]] += 1
        top = f["category"].split("/")[0]
        por_cat[f["res"]][top][f["clase"]] += 1
        motivos[f["res"]][f["motivo_tag"]] += 1
    resumen = {
        "entradas_auditadas": len(entradas),
        "entradas_fuera_de_rango_motor": fuera_motor,
        "referencia_persona": {str(res): {"size_m": ref_por_res[res]["size_m"], "ppm": ref_por_res[res]["ppm"],
                                          "bbox_px": [ref_por_res[res]["bbox_w"], ref_por_res[res]["bbox_h"]]}
                               for res in RES_LIST},
        "clases_por_res": {str(res): {c: por_clase[res][c] for c in CLASES} for res in RES_LIST},
        "motivos_por_res": {str(res): dict(motivos[res]) for res in RES_LIST},
        "clases_por_categoria": {str(res): {cat: {c: cnt[c] for c in CLASES} for cat, cnt in sorted(por_cat[res].items())}
                                 for res in RES_LIST},
        "parametros": {"alfa_umbral": ALPHA_UMBRAL, "lado_minimo_px": {str(k): v for k, v in MIN_LADO.items()},
                       "opacos_minimos_res64": MIN_OPACOS_64, "tolerancia_aspecto": TOL_ASPECTO,
                       "proyeccion": "ancho = w*ppm; alto = (h*cos40 + fondo*sen40)*ppm",
                       "vista": "down (acimut 0), animacion idle, semilla por defecto"},
    }
    (OUT / "resumen.json").write_text(json.dumps(resumen, ensure_ascii=False, indent=2), encoding="utf-8")

    # 5. hojas de contacto
    hojas = []
    if not args.no_hojas:
        celdas_por = defaultdict(list)
        for f in filas:
            if f["_cell"] is None:
                continue
            top = f["category"].split("/")[0]
            celdas_por[(f["res"], top)].append({"id": f["id"], "clase": f["clase"], "cell": f["_cell"],
                                                "fw": f["_r"]["fw"], "fh": f["_r"]["fh"],
                                                "anchor": f["_r"]["anchor"], "ppm": f["_r"]["ppm"]})
        # celdas con error de render no tienen imagen: se listan en el informe, no en la hoja
        hojas = escribir_hojas(celdas_por, ref_por_res, OUT)
        resumen["hojas"] = hojas
        (OUT / "resumen.json").write_text(json.dumps(resumen, ensure_ascii=False, indent=2), encoding="utf-8")

    # 6. informe
    escribir_informe(resumen, filas, args, time.time() - t0, t_render, hojas)
    print(f"listo: {len(filas)} filas, {len(hojas)} hojas, {time.time() - t0:.1f} s (render {t_render:.1f} s) -> {OUT}")


def escribir_informe(resumen, filas, args, total_s, render_s, hojas):
    nombres = {"se_queda": "se queda", "se_regenera": "se regenera", "se_rescata_la_idea": "se rescata la idea"}
    lineas = ["# Informe E0: auditoria del catalogo a escala real", "",
              f"Entradas auditadas: {resumen['entradas_auditadas']} (fuera de rango segun el motor: "
              f"{resumen['entradas_fuera_de_rango_motor']}). Resolucion 64 = 32 px/m y 32 = 16 px/m. "
              "Vista down, animacion idle, semilla por defecto. Persona de referencia: adulto de 1,75 m.", "",
              "## Recuento por clase", "", "| Clase | res 64 | res 32 |", "|---|---:|---:|"]
    for c in CLASES:
        lineas.append(f"| {nombres[c]} | {resumen['clases_por_res']['64'][c]} | {resumen['clases_por_res']['32'][c]} |")
    lineas += ["", "## Motivos principales", "", "| Motivo | res 64 | res 32 |", "|---|---:|---:|"]
    for tag in ("ok", "legibilidad", "aspecto", "rango", "render"):
        lineas.append(f"| {tag} | {resumen['motivos_por_res']['64'].get(tag, 0)} | {resumen['motivos_por_res']['32'].get(tag, 0)} |")
    lineas += ["", "## Categorias con mas problemas (res 32)", ""]
    cats = resumen["clases_por_categoria"]["32"]
    orden = sorted(cats.items(), key=lambda kv: -(kv[1]["se_regenera"] + kv[1]["se_rescata_la_idea"]))
    for cat, cnt in orden[:6]:
        lineas.append(f"- {cat}: regenera {cnt['se_regenera']}, rescata {cnt['se_rescata_la_idea']}, queda {cnt['se_queda']}")
    # 10 peores ejemplos: primero los rescatables mas pequenos, luego los regenerables con mayor error
    malos = [f for f in filas if f["clase"] != "se_queda"]
    malos.sort(key=lambda f: (0, f["bbox_w"] + f["bbox_h"]) if f["clase"] == "se_rescata_la_idea"
               else (1, -(f["ratio_error_pct"] or 1e9)))
    lineas += ["", "## Diez peores ejemplos", "", "| id | res | clase | motivo |", "|---|---:|---|---|"]
    for f in malos[:10]:
        lineas.append(f"| {f['id']} | {f['res']} | {nombres[f['clase']]} | {f['motivo']} |")
    lineas += ["", "## Metodo y limitaciones", "",
               "- Caja de pixeles con alfa >= 128 (la sombra semitransparente queda fuera).",
               "- Alto esperado = (alto*cos40 + fondo*sen40)*ppm; ancho esperado = ancho*ppm, con los size_m del motor.",
               "- Rango: el motor ya marca fuera de rango (`ok`); aqui se recoge el rango aplicado de escala_real.json.",
               "- El aspecto compara la caja sin el contorno de 1 px por lado del motor; si la desviacion en ambos lados es <= 2 px "
               "(cuantizacion) no falla, y solo se evalua si el lado esperado llega al minimo de legibilidad.",
               "- Los arboles usan la escala de juego aprobada (no se marcan por altura).",
               "- Las entradas de tiles (`tiles entries`) no se auditan aqui: se renderizan con `tiles render`, no a escala real.",
               "- Prioridad de clase: error de render o legibilidad, despues fuera de rango, despues aspecto.", "",
               "## Como reejecutar", "",
               "```",
               "python3 catalog/tools/auditoria_e0.py            # render (cache en /tmp/claude-0/e0_cache), CSV, resumen, hojas, informe",
               "python3 catalog/tools/auditoria_e0.py --no-hojas  # sin hojas de contacto",
               "```",
               "",
               f"Tiempo total: {total_s:.0f} s (render en paralelo: {render_s:.0f} s, {args.jobs} procesos). "
               f"Hojas generadas: {len(hojas)}.", ""]
    (OUT / "INFORME_E0.md").write_text("\n".join(lineas), encoding="utf-8")


if __name__ == "__main__":
    main()
