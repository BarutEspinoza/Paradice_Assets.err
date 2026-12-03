# © 2026 Byleem Codex.
"""Máquina de estados y clips de transición con sincronización de fase.

Convención de fase: en los clips de marcha, fase 0 = contacto del pie izquierdo (primer pie) y 0.5 = el derecho,
tanto en walk como en run, de modo que la pierna adelantada se conserva al cambiar de ritmo."""
import math
from ..mathutil import smoothstep
from ..skeleton import blend
from .common import ClipDef

DEFAULT_PAIRS = [("idle", "walk"), ("walk", "idle"), ("walk", "run"), ("run", "walk"), ("run", "idle"), ("idle", "run")]


def make_transition(a: ClipDef, b: ClipDef, K=3):
    """Clip 'a_to_b' de K frames. meta: from_frame (frame de a tras el que se inserta), to_frame (frame de b siguiente)."""
    ga, gb = a.kind == "gait", b.kind == "gait"
    Na, Nb = a.frames, b.frames
    if ga and gb:
        fs = (Na - (K + 1)) % Na
        ps = fs / Na
        phases = [ps + (1 - ps) * (k + 1) / (K + 1) for k in range(K)]
        pa = lambda ph: a.fn(ph % 1.0)
        pb = lambda ph: b.fn(ph % 1.0)
    elif gb:  # reposo -> marcha: la marcha llega a fase 1 (= 0) en el siguiente frame
        fs = 0
        phases = [(k - K) / Nb for k in range(K)]
        pa = lambda ph: a.fn(0.0)
        pb = lambda ph: b.fn(ph % 1.0)
    elif ga:  # marcha -> reposo: desde la fase de paso (mitad de apoyo)
        beta = a.meta.get("beta", 0.5)
        fs = int(round(beta / 2 * Na)) % Na
        ps = fs / Na
        phases = [ps + (k + 1) / Na for k in range(K)]
        pa = lambda ph: a.fn(ph % 1.0)
        pb = lambda ph: b.fn(0.0)
    else:
        fs, phases = 0, [0.0] * K
        pa, pb = (lambda ph: a.fn(0.0)), (lambda ph: b.fn(0.0))
    ws = [smoothstep((k + 1) / (K + 1)) for k in range(K)]
    poses = [blend(pa(ph), pb(ph), w) for ph, w in zip(phases, ws)]
    cl = ClipDef(f"{a.name}_to_{b.name}", K, max(a.fps, b.fps), False, None, "transition", [],
                 {"from": a.name, "to": b.name, "from_frame": fs, "to_frame": 0,
                  "phases": phases, "weights": ws})
    cl.fn = None
    cl.poses = lambda poses=poses: poses
    return cl


def build_transitions(clips, K=3, pairs=DEFAULT_PAIRS):
    out = {}
    for x, y in pairs:
        if x in clips and y in clips and clips[x].kind != "static":
            t = make_transition(clips[x], clips[y], K)
            out[t.name] = t
    return out


class StateMachine:
    """Plan de cambio de estado en tiempo de ejecución (usa metadatos exportados)."""

    def __init__(self, clips, transitions):
        self.clips, self.transitions = clips, transitions

    def plan(self, cur, frame, nxt):
        """Devuelve [(clip, frame_inicial, ...)]: seguir en 'cur' hasta from_frame, transición, entrar en 'nxt'."""
        t = self.transitions.get(f"{cur}_to_{nxt}")
        if t is None:
            return [(nxt, 0)]
        n = self.clips[cur].frames
        wait = (t.meta["from_frame"] - frame) % n
        return [(cur, "wait", wait), (t.name, 0), (nxt, t.meta["to_frame"])]
