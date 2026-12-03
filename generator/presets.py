# © 2026 Byleem Codex.
"""Presets de salida. 'paradice' reproduce la convención de los sprites existentes del juego."""

PRESETS = {
    "paradice": dict(
        size=32, view="rpg34", dirs=8,
        frames={"idle": 4, "walk": 6, "run": 6},
        fps={"idle": 4, "walk": 8, "run": 12},
        anim_order=["walk", "idle", "run"],       # filas del sheet combinado: como el cerdito (walk primero, luego idle)
        outline="selective", shadow=True, fill=0.78,
        shadow_core=(60, 56, 66, 90), shadow_edge=(60, 56, 66, 48),
        transition_frames=3,
    ),
    # iconos de objetos: 1 dirección, ligero 3/4, el objeto llena ~85 % del frame (caja proyectada), sin sombra
    "icon": dict(
        size=32, view="28", dirs=1, yaw_offset=28.0, fit="bounds",
        frames={"idle": 1}, fps={}, anim_order=None,
        outline="selective", shadow=False, fill=0.85,
        shadow_core=(60, 56, 66, 90), shadow_edge=(60, 56, 66, 48),
        transition_frames=3,
    ),
    "default": dict(
        size=32, view="rpg34", dirs=4,
        frames={}, fps={}, anim_order=None,
        outline="selective", shadow=True, fill=0.78,
        shadow_core=(60, 56, 66, 90), shadow_edge=(60, 56, 66, 48),
        transition_frames=3,
    ),
}


def get(name):
    if name not in PRESETS:
        raise KeyError(f"preset desconocido: {name} (disponibles: {', '.join(PRESETS)})")
    d = dict(PRESETS[name])
    d["name"] = name
    return d
