# © 2026 Byleem Codex.
"""Análisis de animación: deslizamiento de pies en contacto (con datos de FK/IK, no de imagen)."""
import numpy as np


def _legs(animator, kind):
    if isinstance(animator.legs, dict):
        i = 0 if kind == "walk" else 1
        return [(n, l[i]) for n, l in animator.legs.items()]
    return [(l.name, l) for l in animator.legs]


def foot_slide(animator, kind, samples=48):
    """Para cada pierna, desplazamiento máx. (unidades) del tobillo y la punta del pie en el suelo
    durante el contacto, en el marco del suelo (el cuerpo avanza a la velocidad de la zancada)."""
    g = animator.gaits[kind]
    out = {}
    for name, lg in _legs(animator, kind):
        pts = []
        for i in range(samples):
            phi = i / samples
            pose = animator.gait_pose(kind, phi)
            fk = animator.skel.fk(pose)
            Rf, tf = fk[lg.foot]
            toe = Rf @ np.array([0.0, 0.0, 0.05]) + tf        # punta aproximada
            pl = (phi + lg.phase) % 1.0
            if pl < g.beta - 1e-9:                            # en contacto
                # posición en el suelo: z_personaje + avance del cuerpo desde el inicio del apoyo
                adv = g.stride * pl
                pts.append((tf[2] - lg.z0 + adv, tf[1], toe[2] - lg.z0 + adv, toe[1]))
        pts = np.array(pts)
        out[name] = {
            "n_contact": len(pts),
            "ankle_dz": float(np.ptp(pts[:, 0])), "ankle_dy": float(np.ptp(pts[:, 1])),
            "toe_dz": float(np.ptp(pts[:, 2])), "toe_dy": float(np.ptp(pts[:, 3])),
        }
    return out
