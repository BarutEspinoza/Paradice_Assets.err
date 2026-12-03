# © 2026 Byleem Codex.
"""Genera las salidas de referencia (golden) que el port a C++ debe reproducir byte a byte.
Uso: python -m generator.tests.make_golden"""
import json
import os
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))

from generator import archetypes, export                  # noqa: E402
from generator.pipeline import build_result               # noqa: E402

GOLDEN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "golden")

CASES = {
    "humanoid_paradice": dict(asset="humanoid", preset="paradice", anims=["walk", "walk_to_run"]),
    "pig_paradice": dict(asset="pig", preset="paradice", anims=["walk", "idle"]),
    "chair_iso8": dict(asset="chair", view="iso", ndirs=8, anims=["idle"]),
    "tree_side": dict(asset="tree", view="side", ndirs=4, anims=["idle"]),
    "humanoid_seed7_top": dict(asset="humanoid", seed=7, view="top", ndirs=4, anims=["idle"]),
}


def prng_golden():
    r = archetypes.PCG32(42, 54)
    out = {"pcg32_seed42_stream54_first8": [r.next_u32() for _ in range(8)],
           "fnv1a64_humanoid": archetypes.fnv1a64("humanoid"), "samples": {}}
    for name in archetypes.names():
        out["samples"][name] = {str(s): archetypes.sample(name, s) for s in (0, 1, 7)}
    return out


def generate(dest=GOLDEN):
    if os.path.isdir(dest):
        shutil.rmtree(dest)
    os.makedirs(dest)
    for name, kw in CASES.items():
        kw = dict(kw)
        res = build_result(kw.pop("asset"), jobs=1, **kw)
        export.write_all(res, os.path.join(dest, name), name=name, tres=True, res_path="res://")
    with open(os.path.join(dest, "prng.json"), "w", encoding="utf-8") as f:
        json.dump(prng_golden(), f, indent=1, sort_keys=True)


if __name__ == "__main__":
    generate()
    print("golden en", GOLDEN)
