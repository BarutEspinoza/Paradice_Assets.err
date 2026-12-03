# © 2026 Byleem Codex.
"""Regenera las salidas de demostración en generator/out_demo/ (python -m generator.make_demo)."""
import os
import time
from . import export
from .pipeline import build_result

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out_demo")


def main():
    os.makedirs(OUT, exist_ok=True)
    jobs = min(4, os.cpu_count() or 1)
    jobs_cfg = [
        ("pig_paradice_8dir", dict(asset="pig", preset="paradice", anims=["walk", "idle", "run"])),
        ("humanoid_paradice_8dir", dict(asset="humanoid", preset="paradice", anims=["walk", "run", "walk_to_run"])),
        ("humanoid_rpg34_4dir_walk", dict(asset="humanoid", view="rpg34", ndirs=4, anims=["walk"], preset="default")),
        ("humanoid_side_walk", dict(asset="humanoid", view="side", ndirs=4, anims=["walk"], preset="default")),
        ("tree_sway", dict(asset="tree", view="rpg34", ndirs=4, anims=["idle"], preset="default")),
        ("chair_iso_8dir", dict(asset="chair", view="iso", ndirs=8, anims=["idle"], preset="default")),
    ]
    for name, kw in jobs_cfg:
        kw = dict(kw)
        t = time.time()
        res = build_result(kw.pop("asset"), jobs=jobs, **kw)
        export.contact_sheet(res, os.path.join(OUT, f"{name}_contact.png"))
        if name == "humanoid_paradice_8dir":
            export.write_all(res, os.path.join(OUT, "humanoid_paradice_sheets"), tres=True)
        print(name, f"{time.time() - t:.2f}s")
    from .cli import main as cli
    cli(["variants", "humanoid", "--count", "16", "--seed", "1", "--out", os.path.join(OUT, "variants"),
         "--anim", "idle", "--dirs", "4", "--preset", "paradice"])


if __name__ == "__main__":
    main()
