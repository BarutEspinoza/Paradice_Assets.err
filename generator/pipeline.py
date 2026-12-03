# © 2026 Byleem Codex.
"""Orquesta: asset + vista + direcciones + clips -> frames renderizados (todas las animaciones en todas las direcciones)."""
import multiprocessing as mp
import os
from dataclasses import dataclass, field
import numpy as np
from . import presets as presets_mod
from .asset import build_asset
from .camera import directions, view_pitch, VIEWS
from .render import Renderer, RenderConfig
from .anim import make_animator
from .anim.machine import build_transitions, StateMachine


@dataclass
class Result:
    asset: object
    renderer: object
    preset: dict
    view: str
    dirs: list                 # [(nombre, azimut)]
    clips: dict                # nombre -> ClipDef (incluye transiciones)
    frames: dict               # anim -> dir -> [ndarray RGBA]
    order: list
    machine: object = None
    seed: object = None
    name: str = "asset"
    mirrored: bool = False


_G = {}


def _work(task):
    cname, di = task
    rd, clip, (dname, az) = _G["rd"], _G["clips"][cname], _G["dirs"][di]
    poses = clip.poses()
    return cname, di, [rd.render(p, az) for p in poses]


def _mirror_pairs(dirs):
    idx = {n: i for i, (n, a) in enumerate(dirs)}
    pairs = {}
    for a, b in (("left", "right"), ("down_left", "down_right"), ("up_left", "up_right")):
        if a in idx and b in idx:
            pairs[idx[b]] = idx[a]     # right = espejo de left
    return pairs


def build_result(asset_spec, view=None, ndirs=None, size=None, anims=None, seed=None, preset="default",
                 frames=None, mirror=False, jobs=1, ss=4, outline=None, shadow=None, transition_frames=None,
                 yaw_offset=None, extra_params=None, ppu=None, fill=None, anchor=None, roll=None):
    pr = presets_mod.get(preset)
    if isinstance(asset_spec, str) and not os.path.exists(asset_spec):
        from . import archetypes
        params = archetypes.sample(asset_spec, seed) if seed is not None else {}
        params.update(extra_params or {})
        asset = build_asset({"archetype": asset_spec, "params": params})
    else:
        asset = build_asset(asset_spec)
    view = view or pr["view"]
    size = size or pr["size"]
    ndirs = int(ndirs or pr["dirs"])
    if yaw_offset is None:
        yaw_offset = pr.get("yaw_offset", 0.0)
    cfg = RenderConfig(size=size, pitch=view_pitch(view), ss=ss, outline=outline or pr["outline"],
                       shadow=pr["shadow"] if shadow is None else shadow, fill=fill or pr["fill"],
                       shadow_core=pr["shadow_core"], shadow_edge=pr["shadow_edge"], yaw_offset=yaw_offset,
                       ppu=ppu, anchor=anchor, fit=pr.get("fit", "frame"), roll=roll)
    rd = Renderer(asset, cfg)
    an = make_animator(asset, 1.0 / rd.cfg.ppu)
    fr = dict(pr["frames"])
    fr.update(frames or {})
    base = an.clips(fr)
    for k, v in pr["fps"].items():
        if k in base:
            base[k].fps = v
    trans = build_transitions(base, transition_frames or pr["transition_frames"])
    allc = dict(base)
    allc.update(trans)
    sel = list(allc) if not anims or anims == ["all"] else anims
    for a in sel:
        if a not in allc:
            raise KeyError(f"animación desconocida '{a}' (hay: {', '.join(allc)})")
    allc = {k: allc[k] for k in sel}
    order = pr["anim_order"]
    order = [k for k in order if k in allc] + [k for k in allc if k not in order] if order else list(allc)
    dirs = directions(ndirs)
    mp_pairs = _mirror_pairs(dirs) if mirror else {}
    tasks = [(c, di) for c in order for di in range(len(dirs)) if di not in mp_pairs]
    out = {c: {} for c in order}
    _G.update(rd=rd, clips=allc, dirs=dirs)
    if jobs and jobs > 1 and "fork" in mp.get_all_start_methods():
        with mp.get_context("fork").Pool(jobs) as pool:
            res = pool.map(_work, tasks, chunksize=1)
    else:
        res = [_work(t) for t in tasks]
    for c, di, ims in res:
        out[c][dirs[di][0]] = ims
    for c in order:
        for di, src in mp_pairs.items():
            out[c][dirs[di][0]] = [im[:, ::-1].copy() for im in out[c][dirs[src][0]]]
    machine = StateMachine(base, trans)
    return Result(asset, rd, pr, str(view), dirs, allc, {c: {d[0]: out[c][d[0]] for d in dirs} for c in order},
                  order, machine, seed, asset.name, bool(mirror))
