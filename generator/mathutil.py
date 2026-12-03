# © 2026 Byleem Codex.
"""Utilidades de rotaciones y matrices 3x3 (ejes: x derecha, y arriba, z hacia adelante)."""
import math
import numpy as np


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], float)


def rot_y(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], float)


def rot_z(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], float)


def euler_deg(v):
    """Euler en grados (rx, ry, rz) -> matriz R = Rz @ Ry @ Rx."""
    rx, ry, rz = (math.radians(float(x)) for x in v)
    return rot_z(rz) @ rot_y(ry) @ rot_x(rx)


def align_y(v):
    """Matriz de rotación mínima que lleva +Y al vector v (se normaliza)."""
    v = np.asarray(v, float)
    n = np.linalg.norm(v)
    if n < 1e-12:
        return np.eye(3)
    v = v / n
    y = np.array([0.0, 1.0, 0.0])
    c = float(y @ v)
    if c > 1 - 1e-9:
        return np.eye(3)
    if c < -1 + 1e-9:
        return rot_x(math.pi)
    ax = np.cross(y, v)
    s = np.linalg.norm(ax)
    ax = ax / s
    K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
    return np.eye(3) + s * K + (1 - c) * (K @ K)


def smoothstep(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3 - 2 * x)


def lerp(a, b, w):
    return a + (b - a) * w
