# © 2026 Byleem Codex.
from .biped import Biped
from .tree import Sway, Static
from .quadruped import Quadruped

TYPES = {"biped": Biped, "quadruped": Quadruped, "sway": Sway, "tree": Sway, "static": Static}


def make_animator(asset, upp):
    return TYPES[asset.animator.get("type", "static")](asset, upp)
