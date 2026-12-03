# © 2026 Byleem Codex.
"""Genera tests/data/prng_extended.json a partir de la referencia Python (generator/archetypes.py):
muestras de parámetros para muchas semillas y huellas numéricas de los assets construidos.
Uso (desde la raíz del repo): python3 engine/tests/tools/make_prng_extended.py"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, ROOT)
from generator import archetypes as A  # noqa: E402

SEEDS = list(range(100)) + [1000, 123456789, 2 ** 32, 2 ** 53 + 1, 2 ** 63 - 1, 2 ** 63, 2 ** 64 - 1]
FP_SEEDS = list(range(12)) + [7000, 2 ** 63 + 5]


def fingerprint(obj):
    """(nodos numéricos, cadenas, suma de números en orden DFS, suma de longitudes de cadenas)."""
    st = {"n": 0, "s": 0, "sum": 0.0, "len": 0}

    def walk(o):
        if isinstance(o, bool) or o is None:
            return
        if isinstance(o, (int, float)):
            st["n"] += 1
            st["sum"] += float(o)
        elif isinstance(o, str):
            st["s"] += 1
            st["len"] += len(o.encode("utf-8"))
        elif isinstance(o, dict):
            for k, v in o.items():
                st["s"] += 1
                st["len"] += len(k.encode("utf-8"))
                walk(v)
        elif isinstance(o, (list, tuple)):
            for v in o:
                walk(v)
    walk(obj)
    return [st["n"], st["s"], repr(st["sum"]), st["len"], len(obj["parts"]), len(obj["bones"]), len(obj["materials"])]


def extremes(name):
    """Huellas de assets con cada parámetro numérico en su mínimo, máximo y fuera de rango, y cada opción de enum."""
    from generator import schema
    res = []
    for s in schema.schema(name):
        if s["type"] in ("float", "int"):
            vals = [s["min"], s["max"], s["max"] + 5, s["min"] - 5]
        elif s["type"] == "bool":
            vals = [True, False]
        else:
            vals = [o["id"] for o in s["options"]] + ["__invalido__"]
        for v in vals:
            res.append([s["id"], v, fingerprint(A.build(name, {s["id"]: v}))])
    return res


out = {"samples": {}, "fingerprints": {}, "extremes": {}}
for name in A.names():
    out["samples"][name] = {str(s): A.sample(name, s) for s in SEEDS}
    out["extremes"][name] = extremes(name)
    out["fingerprints"][name] = {str(s): fingerprint(A.build(name, A.sample(name, s))) for s in FP_SEEDS}
dest = os.path.join(ROOT, "engine", "tests", "data", "prng_extended.json")
with open(dest, "w", encoding="utf-8") as f:
    json.dump(out, f, sort_keys=True, separators=(",", ":"))
print("escrito", dest, os.path.getsize(dest), "bytes")
