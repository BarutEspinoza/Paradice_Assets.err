# © 2026 Byleem Codex.
"""Cámara ortográfica parametrizada: vista (pitch), dirección (azimut) y píxeles por unidad.

Convención de objeto: mira hacia +z, +y arriba, +x = su izquierda.
Azimut 0 = objeto de frente a la cámara ("down" en un RPG). Azimut +90 = mira a la izquierda de la pantalla.
"""
import math
import numpy as np

VIEWS = {"side": 0.0, "rpg34": 40.0, "iso": 35.264, "top": 90.0}

RING8 = ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]
AZ8 = {"down": 0, "down_right": -45, "right": -90, "up_right": -135, "up": 180,
       "up_left": 135, "left": 90, "down_left": 45}
LEGACY4 = ["down", "up", "left", "right"]


def view_pitch(v):
    if str(v) in VIEWS:
        return VIEWS[str(v)]
    return float(v)


def directions(n):
    """Lista [(nombre, azimut_grados)] para n direcciones.
    8 -> anillo down, down_right, right, up_right, up, up_left, left, down_left.
    4 -> orden legado del juego: down, up, left, right. Otro n -> dir0..dirN-1 uniformes."""
    n = int(n)
    if n == 8:
        return [(k, AZ8[k]) for k in RING8]
    if n == 4:
        return [(k, AZ8[k]) for k in LEGACY4]
    if n == 1:
        return [("down", 0.0)]
    return [(f"dir{i}", -360.0 * i / n) for i in range(n)]


class Camera:
    def __init__(self, azimuth, pitch, ppu, size, anchor, ss, roll=0.0):
        self.az = math.radians(azimuth)
        self.pitch = pitch
        e = math.radians(pitch)
        a = self.az
        c = np.array([math.cos(e) * math.sin(a), math.sin(e), math.cos(e) * math.cos(a)])
        up = np.array([-math.sin(e) * math.sin(a), math.cos(e), -math.sin(e) * math.cos(a)])
        self.c = c                    # hacia la cámara
        self.d = -c                   # dirección de los rayos
        self.up = up
        self.right = np.cross(up, c)
        if roll != 0.0:               # giro alrededor del eje de visión (iconos en diagonal)
            rr = math.radians(roll)
            cr, sr = math.cos(rr), math.sin(rr)
            self.right, self.up = cr * self.right + sr * self.up, -sr * self.right + cr * self.up
        self.ppu, self.size, self.anchor, self.ss = ppu, size, anchor, ss

    def project(self, p):
        """Punto mundo -> (px, py) en píxeles nativos (flotantes)."""
        p = np.asarray(p, float)
        return (self.anchor[0] + (p @ self.right) * self.ppu,
                self.anchor[1] - (p @ self.up) * self.ppu)

    def light_world(self, lc):
        lc = np.asarray(lc, float)
        lc = lc / np.linalg.norm(lc)
        return self.right * lc[0] + self.up * lc[1] + self.c * lc[2]
