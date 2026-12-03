# © 2026 Byleem Codex.
"""Barrido de paridad Python <-> C++: renderiza N configuraciones aleatorias con la CLI de referencia
(generator/) y con pixmotor-cli y compara píxel a píxel (PNG decodificados), JSON y .tres.

Uso (desde la raíz del repo):
  python3 engine/tests/tools/parity_sweep.py --cli build/pixmotor-cli --n 40 --seed 1234 [--jobs 3]
Solo para desarrollo: requiere Python 3 + numpy + Pillow."""
import argparse
import json
import multiprocessing as mp
import os
import random
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
ARCH = ["humanoid", "pig", "dog", "cat", "tree", "chair", "item"]
ITEMS = ["sword", "axe", "potion", "chest", "coin", "shield", "bow"]
VIEWS = ["rpg34", "side", "iso", "top", "25", "60", "90"]


def random_params(rng, arch):
    """Parámetros del esquema (incluye extremos y valores fuera de rango que deben recortarse)."""
    ps = []

    def f(k, lo, hi):
        if rng.random() < 0.3:
            ps.append(f"{k}={rng.choice([lo, hi, lo - 0.7, hi + 0.9])}")
        else:
            ps.append(f"{k}={rng.uniform(lo, hi):.3f}")

    def pick(k, opts):
        ps.append(f"{k}={rng.choice(opts)}")

    if arch == "humanoid":
        for k, lo, hi in (("height", 0.8, 1.25), ("build", 0.7, 1.4), ("muscle", 0, 1), ("belly", 0, 1),
                          ("shoulders", 0.8, 1.3), ("torso_len", 0.8, 1.2), ("legs", 0.8, 1.3), ("arm_len", 0.8, 1.2),
                          ("hand", 0.7, 1.4), ("foot", 0.7, 1.6), ("head", 0.8, 1.3), ("neck", 0.5, 1.5)):
            if rng.random() < 0.35:
                f(k, lo, hi)
        if rng.random() < 0.5:
            pick("hat", ["none", "straw", "hood", "cap"])
        if rng.random() < 0.4:
            pick("hair_style", ["short", "long", "bald"])
        if rng.random() < 0.3:
            pick("backpack", ["true", "false"])
        if rng.random() < 0.3:
            pick("beard", ["true", "false"])
    elif arch in ("pig", "dog", "cat"):
        for k, lo, hi in (("size", 0.6, 1.4), ("fat", 0.6, 1.5), ("body_len", 0.8, 1.3), ("leg_len", 0.7, 1.4),
                          ("head", 0.8, 1.3), ("snout_len", 0.5, 1.5), ("ear_size", 0.6, 1.5), ("tail_len", 0.4, 1.6)):
            if rng.random() < 0.35:
                f(k, lo, hi)
        if rng.random() < 0.4:
            pick("ears", ["floppy", "pointed", "small"])
    elif arch == "tree":
        for k, lo, hi in (("height", 0.7, 1.4), ("trunk_width", 0.6, 1.5), ("lean", -1, 1), ("canopy", 0.6, 1.5),
                          ("blobs", 3, 8), ("wind", 0, 2.5)):
            if rng.random() < 0.4:
                f(k, lo, hi)
        if rng.random() < 0.4:
            pick("canopy_shape", ["round", "oval", "wide", "cone"])
    elif arch == "item":
        pick("kind", ITEMS)
        for k, lo, hi in (("size", 0.7, 1.3), ("length", 0.7, 1.4), ("width", 0.7, 1.4)):
            if rng.random() < 0.5:
                f(k, lo, hi)
        if rng.random() < 0.5:
            ps.append(f"style={rng.randint(0, 3)}")
        if rng.random() < 0.4:
            pick("metal", ["metal", "iron", "bronze", "gold"])
    return ps or None


def make_config(rng):
    a = rng.choice(ARCH)
    cfg = {"arch": a, "seed": rng.choice([None, 0, 1, 3, 7, 11, 42, 123456789]),
           "view": rng.choice(VIEWS), "preset": rng.choice(["paradice", "default"]),
           "dirs": rng.choice([None, 1, 4, 8, 5]), "size": rng.choice([None, 32, 32, 48, 64]),
           "outline": rng.choice([None, None, "global", "none"]), "no_shadow": rng.random() < 0.15,
           "yaw": rng.choice([0, 0, 17.5]), "anim": rng.choice(["all", "all", "walk,idle", "idle,walk_to_run,run"]),
           "mirror": rng.random() < 0.2, "frames": rng.choice([None, None, "walk=5", "walk=10", "run=7"]),
           "tframes": rng.choice([None, None, 2, 4]), "ss": rng.choice([None, None, 2, 3]),
           "fill": rng.choice([None, None, 0.6, 0.9]), "anchor": rng.choice([None, None, "10.5,20"]),
           "ppu": rng.choice([None, None, None, 18.25]), "param": None}
    cfg["param"] = random_params(rng, a)
    cfg["icon"] = False
    if a == "item":
        cfg["icon"] = rng.random() < 0.75
        cfg["anim"] = "idle"
        cfg["frames"] = None
    if cfg["anim"] != "all" and a in ("tree", "chair"):
        cfg["anim"] = "idle"
    if cfg["frames"] and a in ("tree", "chair"):
        cfg["frames"] = None
    return cfg


def args_for(cfg):
    a = ["--preset", cfg["preset"], "--view", cfg["view"], "--anim", cfg["anim"]]
    if cfg["seed"] is not None:
        a += ["--seed", str(cfg["seed"])]
    if cfg["dirs"]:
        a += ["--dirs", str(cfg["dirs"])]
    if cfg["size"]:
        a += ["--size", str(cfg["size"])]
    if cfg["outline"]:
        a += ["--outline", cfg["outline"]]
    if cfg["no_shadow"]:
        a += ["--no-shadow"]
    if cfg["yaw"]:
        a += ["--yaw-offset", str(cfg["yaw"])]
    if cfg.get("mirror"):
        a += ["--mirror"]
    if cfg.get("frames"):
        a += ["--frames", cfg["frames"]]
    if cfg.get("tframes"):
        a += ["--transition-frames", str(cfg["tframes"])]
    if cfg.get("ss"):
        a += ["--ss", str(cfg["ss"])]
    if cfg.get("fill"):
        a += ["--fill", str(cfg["fill"])]
    if cfg.get("anchor"):
        a += ["--anchor", cfg["anchor"]]
    if cfg.get("ppu"):
        a += ["--ppu", str(cfg["ppu"])]
    if cfg.get("icon"):
        a += ["--icon"]
    for p in cfg.get("param") or []:
        a += ["--param", p]
    return a


def run(job):
    idx, cfg, cli = job
    tmp = tempfile.mkdtemp(prefix="pmsweep")
    try:
        py_out, cpp_out = os.path.join(tmp, "py"), os.path.join(tmp, "cpp")
        a = args_for(cfg)
        subprocess.run([sys.executable, "-m", "generator", "render", cfg["arch"], *a, "--jobs", "1", "--out", py_out,
                        "--name", "x"], cwd=ROOT, check=True, stdout=subprocess.DEVNULL)
        subprocess.run([cli, "render", cfg["arch"], *a, "--jobs", "1", "--out", cpp_out, "--name", "x"], check=True,
                       stdout=subprocess.DEVNULL)
        diffs, total, files, text_bad = 0, 0, 0, []
        for fn in sorted(os.listdir(py_out)):
            p, c = os.path.join(py_out, fn), os.path.join(cpp_out, fn)
            if fn.endswith(".png"):
                A = np.array(Image.open(p).convert("RGBA"))
                B = np.array(Image.open(c).convert("RGBA"))
                files += 1
                if A.shape != B.shape:
                    diffs += A.shape[0] * A.shape[1]
                    continue
                diffs += int((A != B).any(-1).sum())
                total += A.shape[0] * A.shape[1]
            elif open(p, "rb").read() != open(c, "rb").read():
                text_bad.append(fn)
        return idx, cfg, diffs, total, files, text_bad
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", required=True)
    ap.add_argument("--n", type=int, default=30)
    ap.add_argument("--seed", type=int, default=1234)
    ap.add_argument("--jobs", type=int, default=3)
    a = ap.parse_args()
    cli = os.path.abspath(a.cli)
    rng = random.Random(a.seed)
    jobs = [(i, make_config(rng), cli) for i in range(a.n)]
    bad = 0
    tot_d = tot_p = 0
    with mp.Pool(a.jobs) as pool:
        for idx, cfg, d, t, f, tb in pool.imap_unordered(run, jobs):
            tot_d += d
            tot_p += t
            flag = "OK " if d == 0 and not tb else "DIF"
            if flag == "DIF":
                bad += 1
            print(f"{flag} #{idx:02d} px distintos={d}/{t} png={f} texto_distinto={tb} cfg={json.dumps(cfg)}", flush=True)
    print(f"\nconfiguraciones con diferencias: {bad}/{a.n}; píxeles distintos totales: {tot_d}/{tot_p}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
