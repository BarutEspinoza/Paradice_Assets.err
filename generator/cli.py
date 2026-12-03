# © 2026 Byleem Codex.
"""CLI: render / variants / preview / export-asset."""
import argparse
import json
import os
import sys
import time
from . import archetypes, export
from .pipeline import build_result


def _kv(items, cast):
    out = {}
    for it in items or []:
        k, v = it.split("=", 1)
        out[k] = cast(v)
    return out


def _auto(v):
    for f in (int, float):
        try:
            return f(v)
        except ValueError:
            pass
    return {"true": True, "false": False}.get(v.lower(), v)


def _common(p):
    p.add_argument("--view", default=None, help="rpg34 | side | iso | top | <pitch en grados>")
    p.add_argument("--dirs", type=int, default=None, help="número de direcciones: 1, 4, 8, N")
    p.add_argument("--size", type=int, default=None, help="tamaño del frame cuadrado en px")
    p.add_argument("--preset", default="default", help="paradice | default")
    p.add_argument("--seed", type=int, default=None)
    p.add_argument("--anim", default="all", help="lista separada por comas, p. ej. walk,idle (o all)")
    p.add_argument("--frames", action="append", metavar="ANIM=N", help="frames por animación (repetible)")
    p.add_argument("--param", action="append", metavar="K=V", help="parámetro del arquetipo (repetible)")
    p.add_argument("--mirror", action="store_true", help="espejar izquierda/derecha en vez de renderizar (ahorra tiempo; invierte la luz)")
    p.add_argument("--jobs", type=int, default=0, help="procesos paralelos (0 = auto)")
    p.add_argument("--ss", type=int, default=4, help="factor de supersampling")
    p.add_argument("--outline", choices=["selective", "global", "none"], default=None)
    p.add_argument("--no-shadow", action="store_true")
    p.add_argument("--transition-frames", type=int, default=None)
    p.add_argument("--yaw-offset", type=float, default=None)
    p.add_argument("--roll", type=float, default=None, help="giro de cámara en grados (iconos)")
    p.add_argument("--icon", action="store_true", help="modo icono: preset 'icon' (objeto al ~85 %% del frame, sin sombra, 1 dirección)")
    p.add_argument("--ppu", type=float, default=None, help="píxeles por unidad (por defecto auto)")
    p.add_argument("--fill", type=float, default=None, help="fracción del frame que ocupa el asset")
    p.add_argument("--anchor", default=None, help="x,y del pivote en px")


def _jobs(a):
    return a.jobs if a.jobs else min(4, os.cpu_count() or 1)


def _render(a, spec):
    anchor = tuple(float(x) for x in a.anchor.split(",")) if a.anchor else None
    return build_result(
        spec, view=a.view, ndirs=a.dirs, size=a.size, anims=a.anim.split(","), seed=a.seed, preset="icon" if a.icon else a.preset,
        frames=_kv(a.frames, int), mirror=a.mirror, jobs=_jobs(a), ss=a.ss, outline=a.outline,
        shadow=False if a.no_shadow else None, transition_frames=a.transition_frames, yaw_offset=a.yaw_offset,
        extra_params=_kv(a.param, _auto), ppu=a.ppu, fill=a.fill, anchor=anchor, roll=a.roll)


def cmd_render(a):
    t = time.time()
    res = _render(a, a.asset)
    meta = export.write_all(res, a.out, name=a.name, tres=not a.no_tres, res_path=a.res_path)
    if a.contact:
        export.contact_sheet(res, os.path.join(a.out, f"{a.name or res.name}_contact.png"))
    nf = sum(len(f) for d in res.frames.values() for f in d.values())
    print(f"{res.name}: {nf} frames, {len(res.dirs)} direcciones, {time.time() - t:.2f}s -> {a.out}")
    return 0


def cmd_preview(a):
    res = _render(a, a.asset)
    os.makedirs(a.out, exist_ok=True)
    name = a.name or res.name
    export.contact_sheet(res, os.path.join(a.out, f"{name}_contact.png"))
    files = export.write_gifs(res, a.out, name=name)
    print(f"{len(files)} GIF + hoja de contacto en {a.out}")
    return 0


def cmd_variants(a):
    t = time.time()
    results = []
    os.makedirs(a.out, exist_ok=True)
    base = 0 if a.seed is None else a.seed
    log = []
    for i in range(a.count):
        seed = base * 1000 + i
        params = archetypes.sample(a.archetype, seed)
        params.update(_kv(a.param, _auto))
        res = build_result({"archetype": a.archetype, "params": params}, view=a.view, ndirs=a.dirs, size=a.size,
                           anims=a.anim.split(","), seed=seed, preset="icon" if a.icon else a.preset, frames=_kv(a.frames, int),
                           mirror=a.mirror, jobs=_jobs(a), ss=a.ss, outline=a.outline,
                           shadow=False if a.no_shadow else None, ppu=a.ppu, fill=a.fill)
        results.append(res)
        log.append({"index": i, "seed": seed, "params": params})
        if a.sheets:
            export.write_all(res, os.path.join(a.out, f"{a.archetype}_{i:02d}"), name=f"{a.archetype}_{i:02d}")
    export.variants_sheet(results, os.path.join(a.out, f"{a.archetype}_variants.png"), cols=a.cols,
                          frame_anim=results[0].order[0] if "idle" not in results[0].frames else "idle")
    with open(os.path.join(a.out, f"{a.archetype}_variants.json"), "w", encoding="utf-8") as f:
        json.dump(log, f, indent=1)
    print(f"{a.count} variantes de '{a.archetype}' en {time.time() - t:.2f}s -> {a.out}")
    return 0


def cmd_export_asset(a):
    params = archetypes.sample(a.archetype, a.seed) if a.seed is not None else {}
    params.update(_kv(a.param, _auto))
    data = archetypes.build(a.archetype, params)
    with open(a.out, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=1)
    print(f"asset escrito en {a.out}")
    return 0


def cmd_schema(a):
    """Esquema de parámetros (JSON) de un arquetipo, idéntico al de `pixmotor-cli schema`."""
    from . import schema
    sys.stdout.write(schema.schema_json(a.archetype) + "\n")
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser(prog="python -m generator", description="Motor procedural de sprites pixel-art.")
    sp = ap.add_subparsers(dest="cmd", required=True)
    for nm, fn in (("render", cmd_render), ("preview", cmd_preview)):
        p = sp.add_parser(nm)
        p.add_argument("asset", help=f"ruta .json o arquetipo ({', '.join(archetypes.names())})")
        _common(p)
        p.add_argument("--out", default="out")
        p.add_argument("--name", default=None)
        p.add_argument("--no-tres", action="store_true")
        p.add_argument("--res-path", default="res://")
        p.add_argument("--contact", action="store_true", help="escribe además la hoja de contacto")
        p.set_defaults(fn=fn)
    p = sp.add_parser("variants")
    p.add_argument("archetype", choices=archetypes.names())
    _common(p)
    p.add_argument("--count", type=int, default=16)
    p.add_argument("--cols", type=int, default=2)
    p.add_argument("--sheets", action="store_true", help="exporta también los sheets de cada variante")
    p.add_argument("--out", default="out")
    p.set_defaults(fn=cmd_variants)
    p = sp.add_parser("export-asset", help="escribe el asset de un arquetipo como JSON")
    p.add_argument("archetype", choices=archetypes.names())
    p.add_argument("--seed", type=int, default=None)
    p.add_argument("--param", action="append", metavar="K=V", help="parámetro del arquetipo (repetible)")
    p.add_argument("--out", required=True)
    p.set_defaults(fn=cmd_export_asset)
    p = sp.add_parser("schema", help="esquema de parámetros de un arquetipo (JSON para la interfaz de sliders)")
    p.add_argument("archetype", choices=archetypes.names())
    p.set_defaults(fn=cmd_schema)
    a = ap.parse_args(argv)
    return a.fn(a)
