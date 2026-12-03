# © 2026 Byleem Codex.
"""Rampas de color (sombra -> base -> luz -> brillo) agrupadas en familias. Paleta cálida."""


def _h(s):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


_RAW = {
    # pieles
    "skin_1": ["#a85d4a", "#d98e6a", "#efb58c", "#fbd9b3"],
    "skin_2": ["#8e4a35", "#c0764f", "#dc9a6a", "#f0bc8c"],
    "skin_3": ["#5c3226", "#8a5238", "#ac6f4c", "#c98c63"],
    "skin_4": ["#b87b73", "#e0a592", "#f3c7ae", "#fde6cf"],
    # pelo
    "hair_black": ["#1c1620", "#2f2631", "#463a48", "#6b5a66"],
    "hair_brown": ["#3a2218", "#5a3822", "#7d5230", "#a0723f"],
    "hair_blond": ["#a8782e", "#d0a24a", "#ecc968", "#f8e39a"],
    "hair_red": ["#6e2418", "#a03a20", "#c9582a", "#e88438"],
    "hair_grey": ["#59525c", "#847c86", "#aaa3aa", "#d2ccd0"],
    # ropa
    "cloth_red": ["#6a1f2a", "#9b3240", "#c4505a", "#e07c80"],
    "cloth_blue": ["#1f2f5a", "#32508a", "#4f78b8", "#83a6dc"],
    "cloth_green": ["#233f2a", "#3a6838", "#5b9248", "#8cbf68"],
    "cloth_ochre": ["#7a4a14", "#b0762a", "#d6a043", "#f0cc74"],
    "cloth_purple": ["#3a2450", "#5e3b80", "#8559a8", "#ad86d0"],
    "cloth_teal": ["#1d4144", "#2f6b6a", "#4a9890", "#7cc4b4"],
    "cloth_linen": ["#8a7560", "#b9a285", "#d9c8a6", "#efe4c8"],
    "leather": ["#3b2518", "#5e3b25", "#835638", "#a77a52"],
    "pants_brown": ["#33221a", "#503a2a", "#6e5238", "#8d6d4c"],
    "pants_blue": ["#1c2540", "#2d3d6a", "#44588e", "#6a80b4"],
    "pants_grey": ["#2b2830", "#46434c", "#656169", "#88838a"],
    # animales
    "pig_pink": ["#9a5f63", "#d68981", "#f09a8c", "#ffc3b4"],
    "pig_pale": ["#b27a78", "#e8a898", "#f6c8b8", "#ffe8dc"],
    "pig_dark": ["#4a2c32", "#7a4a4c", "#9b6660", "#be8a80"],
    "snout": ["#8a4252", "#c8687a", "#e892a0", "#fcc4c8"],
    "fur_brown": ["#4a2c1a", "#7a4c2c", "#a56f42", "#cf9b66"],
    "fur_black": ["#1a1620", "#2c2733", "#433c4a", "#665e6c"],
    "fur_grey": ["#494650", "#716e78", "#98959e", "#c0bdc4"],
    "fur_cream": ["#a2825a", "#cfae80", "#e8cfa2", "#f8e8c6"],
    "fur_orange": ["#8a3c18", "#c0642a", "#e08a3e", "#f4b468"],
    "fur_white": ["#8f8a9a", "#bdb8c6", "#dcd8e2", "#f6f4fa"],
    "feather_red": ["#6a1f1a", "#a03528", "#cc5638", "#ea8a50"],
    "feather_blue": ["#1c3050", "#2e5a8c", "#4a86bc", "#82b4dc"],
    "beak": ["#9a5a14", "#d08a22", "#eeae3a", "#fcd470"],
    # entorno
    "wood": ["#3d2514", "#5f3b20", "#85572e", "#aa7a46"],
    "wood_light": ["#5a3c20", "#8a6234", "#b88a4e", "#dcb272"],
    "bark": ["#2e1c12", "#4a2e1c", "#6a4428", "#8a6038"],
    "leaf_green": ["#1f3d26", "#2f6030", "#478a3c", "#78b858"],
    "leaf_dark": ["#17301e", "#245028", "#367a34", "#5ea84c"],
    "leaf_autumn": ["#6e2410", "#a8481c", "#d27a2a", "#eeae48"],
    "stone": ["#3c3a44", "#5e5c68", "#827f8c", "#aaa7b2"],
    "metal": ["#4a4e60", "#7e849a", "#b8c0d4", "#f2f6ff"],
    "iron": ["#34343e", "#5c5e6c", "#8c90a0", "#c4c8d4"],
    "bronze": ["#5a3418", "#9a5e2a", "#cf8a3e", "#f0b866"],
    "gold": ["#8a5a10", "#d09a1c", "#f2c93a", "#fff0a0"],
    "glass": ["#6a88a0", "#9cc0d6", "#c8e4f0", "#f4fcff"],
    "cushion": ["#5a1f24", "#8a3238", "#b4505a", "#d87a80"],
    # detalles de un solo tono
    "eye": ["#1a1218"],
    "white": ["#e8e2dc"],
    "ink": ["#2a1e24"],
}
RAMPS = {k: [_h(c) for c in v] for k, v in _RAW.items()}

FAMILIES = {
    "skin": ["skin_1", "skin_2", "skin_3", "skin_4"],
    "hair": ["hair_black", "hair_brown", "hair_blond", "hair_red", "hair_grey"],
    "cloth": ["cloth_red", "cloth_blue", "cloth_green", "cloth_ochre", "cloth_purple",
              "cloth_teal", "cloth_linen"],
    "pants": ["pants_brown", "pants_blue", "pants_grey", "leather"],
    "pig": ["pig_pink", "pig_pale", "pig_dark"],
    "fur": ["fur_brown", "fur_black", "fur_grey", "fur_cream", "fur_orange", "fur_white"],
    "leaf": ["leaf_green", "leaf_dark", "leaf_autumn"],
    "feather": ["feather_red", "feather_blue", "fur_orange"],
    "metal": ["metal", "iron", "bronze", "gold"],
}

DEFAULT_OUTLINE = (30, 18, 24)


def ramp_colors(spec):
    """spec: nombre de rampa, lista de '#hex' o lista de tuplas -> lista de (r,g,b)."""
    if isinstance(spec, str):
        if spec not in RAMPS:
            raise KeyError(f"rampa desconocida: {spec}")
        return list(RAMPS[spec])
    return [_h(c) if isinstance(c, str) else tuple(int(x) for x in c) for c in spec]


def outline_of(ramp):
    """Color de contorno selectivo: la sombra de la rampa mezclada con tinta. Las rampas claras (piel, cerdo, metal)
    conservan más su tono (contorno cálido y suave, como dibujado a mano); las oscuras se acercan a la tinta."""
    r, g, b = ramp[0]
    lr, lg, lb = ramp[min(2, len(ramp) - 1)]
    lum = (0.299 * lr + 0.587 * lg + 0.114 * lb) / 255.0
    k = 0.62 - 0.30 * lum
    return (int(r * (1 - k) + DEFAULT_OUTLINE[0] * k), int(g * (1 - k) + DEFAULT_OUTLINE[1] * k),
            int(b * (1 - k) + DEFAULT_OUTLINE[2] * k))


def hex_color(s):
    return _h(s)
