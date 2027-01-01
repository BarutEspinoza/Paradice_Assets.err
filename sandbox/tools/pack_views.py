#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Pone en un pack las vistas a 45° de unos pocos sprites, sacadas de un segundo pack hecho con más tope de tamaño.

Solo cambian la hoja, "views", "view_map" y la fila de cada animación; etiquetas, categoría y medidas se quedan.
Uso: python3 pack_views.py DIR_PACK DIR_VISTAS      (idempotente)
"""
import json, os, shutil, sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pack_split import palettize


def main(dst, src):
    mp = os.path.join(dst, "manifest.json")
    m = json.load(open(mp))
    new = {s["id"]: s for s in json.load(open(os.path.join(src, "manifest.json")))["sprites"]}
    for s in m["sprites"]:
        n = new.get(s["id"])
        if n is None:
            continue
        assert (s["frame_w"], s["frame_h"], list(s["anims"])) == (n["frame_w"], n["frame_h"], list(n["anims"])), s["id"]
        png = os.path.join(dst, s["png"])
        shutil.copyfile(os.path.join(src, n["png"]), png)
        palettize(png)
        s["views"], s["view_map"] = n["views"], n["view_map"]
        for a in s["anims"]:
            s["anims"][a]["row"] = n["anims"][a]["row"]
        print("%s: %d vistas" % (s["id"], s["views"]))
    json.dump(m, open(mp, "w"), separators=(",", ":"), ensure_ascii=False)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
