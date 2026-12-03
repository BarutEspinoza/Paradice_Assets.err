# © 2026 Byleem Codex.
"""Esquema de parámetros de los arquetipos (fuente única de valores por defecto, rangos y etiquetas).

Cada arquetipo tiene una lista de parámetros {id, label_es, type, min, max, step, default, options, group}.
Sirve para (1) construir la interfaz de sliders del creador de personajes, (2) rellenar los valores por defecto y
(3) acotar (clamp) cualquier valor fuera de rango antes de construir el asset. El JSON del esquema se vuelca de forma
canónica (`schema_json`) y es idéntico byte a byte en la implementación C++ (que lo incrusta desde
`engine/src/schema_data.hpp`, generado con `python -m generator.tools.gen_schema_header`)."""
import json

from .palette import FAMILIES


def F(id, label, group, lo, hi, step, default):
    return {"id": id, "label_es": label, "type": "float", "min": lo, "max": hi, "step": step, "default": default,
            "options": [], "group": group}


def I(id, label, group, lo, hi, default):
    return {"id": id, "label_es": label, "type": "int", "min": lo, "max": hi, "step": 1, "default": default,
            "options": [], "group": group}


def B(id, label, group, default):
    return {"id": id, "label_es": label, "type": "bool", "min": None, "max": None, "step": None, "default": default,
            "options": [], "group": group}


def E(id, label, group, options, default):
    return {"id": id, "label_es": label, "type": "enum", "min": None, "max": None, "step": None, "default": default,
            "options": [{"id": i, "label_es": l} for i, l in options], "group": group}


LBL = {
    "skin_1": "Beige", "skin_2": "Bronceada", "skin_3": "Oscura", "skin_4": "Pálida",
    "hair_black": "Negro", "hair_brown": "Castaño", "hair_blond": "Rubio", "hair_red": "Pelirrojo", "hair_grey": "Canoso",
    "cloth_red": "Rojo", "cloth_blue": "Azul", "cloth_green": "Verde", "cloth_ochre": "Ocre", "cloth_purple": "Morado",
    "cloth_teal": "Turquesa", "cloth_linen": "Lino",
    "pants_brown": "Marrón", "pants_blue": "Azul", "pants_grey": "Gris", "leather": "Cuero",
    "pig_pink": "Rosa", "pig_pale": "Rosa pálido", "pig_dark": "Oscuro",
    "fur_brown": "Marrón", "fur_black": "Negro", "fur_grey": "Gris", "fur_cream": "Crema", "fur_orange": "Naranja",
    "fur_white": "Blanco",
    "leaf_green": "Verde", "leaf_dark": "Verde oscuro", "leaf_autumn": "Otoño",
    "bark": "Corteza", "wood": "Madera", "wood_light": "Madera clara",
    "metal": "Acero", "iron": "Hierro", "bronze": "Bronce", "gold": "Oro", "stone": "Piedra", "glass": "Cristal",
    "cushion": "Granate",
}


def opts(ids, labels=None):
    return [(i, (labels or LBL)[i]) for i in ids]


def _humanoid():
    c = "cuerpo"
    return [
        F("height", "Altura", c, 0.8, 1.25, 0.01, 1.0),
        F("build", "Complexión (delgado - grueso)", c, 0.7, 1.45, 0.01, 1.0),
        F("muscle", "Musculatura", c, 0.0, 1.0, 0.01, 0.2),
        F("belly", "Barriga", c, 0.0, 1.0, 0.01, 0.0),
        F("shoulders", "Anchura de hombros", c, 0.75, 1.4, 0.01, 1.0),
        F("torso_len", "Largo del torso", c, 0.75, 1.35, 0.01, 1.0),
        F("legs", "Largo de piernas", c, 0.7, 1.4, 0.01, 1.0),
        F("arm_len", "Largo de brazos", c, 0.75, 1.35, 0.01, 1.0),
        F("hand", "Tamaño de manos", c, 0.7, 1.6, 0.01, 1.0),
        F("foot", "Tamaño de pies", c, 0.7, 1.6, 0.01, 1.0),
        E("skin", "Piel", c, opts(FAMILIES["skin"]), "skin_1"),
        F("head", "Tamaño de cabeza", "cabeza", 0.8, 1.4, 0.01, 1.0),
        F("neck", "Cuello", "cabeza", 0.0, 1.0, 0.01, 0.25),
        E("hair_style", "Peinado", "cabeza", [("short", "Corto"), ("long", "Largo"), ("bald", "Calvo"),
                                              ("tuft", "Mechón")], "short"),
        E("hair", "Color de pelo", "cabeza", opts(FAMILIES["hair"]), "hair_brown"),
        B("beard", "Barba", "cabeza", False),
        E("shirt", "Camisa", "ropa", opts(FAMILIES["cloth"]), "cloth_blue"),
        E("pants", "Pantalón", "ropa", opts(FAMILIES["pants"]), "pants_brown"),
        E("shoes", "Calzado", "ropa", opts(["leather", "pants_grey", "pants_blue"]), "leather"),
        E("hat", "Sombrero", "ropa", [("none", "Ninguno"), ("cap", "Gorra"), ("straw", "Paja"), ("hood", "Capucha")],
          "none"),
        E("hat_color", "Color del sombrero", "ropa", opts(FAMILIES["cloth"]), "cloth_ochre"),
        B("backpack", "Mochila", "accesorios", False),
    ]


def _quad(name):
    pig, dog, cat = name == "pig", name == "dog", name == "cat"
    fam = "pig" if pig else "fur"
    ear_opts = [("pointed", "Puntiagudas"), ("floppy", "Caídas"), ("small", "Pequeñas")]
    coat_default = {"pig": "pig_pink", "dog": "fur_brown", "cat": "fur_orange"}[name]
    ears_default = {"pig": "floppy", "dog": "floppy", "cat": "pointed"}[name]
    ear_col = [("coat", "Igual que el pelaje")] + opts(FAMILIES[fam])
    return [
        F("size", "Tamaño", "cuerpo", 0.7, 1.4, 0.01, 1.0),
        F("fat", "Gordura", "cuerpo", 0.7, 1.5, 0.01, 1.0),
        F("body_len", "Largo del cuerpo", "cuerpo", 0.75, 1.35, 0.01, 1.0),
        F("leg_len", "Largo de patas", "cuerpo", 0.6, 1.5, 0.01, 1.0),
        E("coat", "Pelaje" if not pig else "Piel", "color", opts(FAMILIES[fam]), coat_default),
        F("head", "Tamaño de cabeza", "cabeza", 0.8, 1.3, 0.01, 1.0),
        F("snout_len", "Largo del hocico", "cabeza", 0.5, 1.8, 0.01, 1.0),
        F("ear_size", "Tamaño de orejas", "cabeza", 0.5, 1.6, 0.01, 1.0),
        E("ears", "Tipo de orejas", "cabeza", ear_opts, ears_default),
        E("ear_color", "Color de orejas", "color", ear_col, "fur_black" if dog else "coat"),
        F("tail_len", "Largo de cola", "cola", 0.3, 2.0, 0.01, 1.0),
    ]


def _tree():
    return [
        F("height", "Altura", "tronco", 0.6, 1.6, 0.01, 1.0),
        F("trunk_width", "Grosor del tronco", "tronco", 0.6, 1.8, 0.01, 1.0),
        F("lean", "Inclinación", "tronco", -1.0, 1.0, 0.01, 0.0),
        E("trunk", "Corteza", "tronco", opts(["bark", "wood"]), "bark"),
        F("canopy", "Tamaño de la copa", "copa", 0.6, 1.6, 0.01, 1.0),
        E("canopy_shape", "Forma de la copa", "copa", [("round", "Redonda"), ("oval", "Ovalada"), ("wide", "Ancha"),
                                                         ("cone", "Cónica")], "round"),
        I("blobs", "Volúmenes de la copa", "copa", 3, 5, 4),
        E("leaves", "Hoja principal", "copa", opts(FAMILIES["leaf"]), "leaf_green"),
        E("leaves2", "Hoja secundaria", "copa", opts(FAMILIES["leaf"]), "leaf_dark"),
        F("wind", "Viento", "animación", 0.0, 2.0, 0.01, 1.0),
    ]


ITEM_KINDS = [("sword", "Espada"), ("axe", "Hacha"), ("potion", "Poción"), ("chest", "Cofre"), ("coin", "Moneda"),
              ("shield", "Escudo"), ("bow", "Arco")]


def _item():
    return [
        E("kind", "Objeto", "forma", ITEM_KINDS, "sword"),
        F("size", "Tamaño", "forma", 0.7, 1.4, 0.01, 1.0),
        F("length", "Largo", "forma", 0.7, 1.4, 0.01, 1.0),
        F("width", "Ancho", "forma", 0.7, 1.4, 0.01, 1.0),
        I("style", "Estilo", "forma", 0, 2, 0),
        E("metal", "Metal", "material", opts(FAMILIES["metal"]), "metal"),
        E("trim", "Remates", "material", opts(["gold", "bronze", "metal", "iron"]), "gold"),
        E("wood", "Madera", "material", opts(["wood", "wood_light", "bark"]), "wood"),
        E("accent", "Color de acento", "material", opts(FAMILIES["cloth"]), "cloth_red"),
    ]


def _chair():
    return [
        E("wood", "Madera", "material", opts(["wood", "wood_light", "bark"]), "wood"),
        E("cushion", "Cojín", "material", opts(FAMILIES["cloth"] + ["cushion"]), "cushion"),
        F("width", "Ancho", "forma", 0.7, 1.4, 0.01, 1.0),
        F("back", "Alto del respaldo", "forma", 0.6, 1.6, 0.01, 1.0),
    ]


_BUILDERS = {"humanoid": _humanoid, "pig": lambda: _quad("pig"), "dog": lambda: _quad("dog"),
             "cat": lambda: _quad("cat"), "tree": _tree, "item": _item, "chair": _chair}


def names():
    return sorted(_BUILDERS)


def schema(name):
    if name not in _BUILDERS:
        raise KeyError(f"arquetipo desconocido: {name}")
    return _BUILDERS[name]()


def schema_json(name):
    """JSON canónico (UTF-8, sangría 1, claves en orden de declaración) del esquema de un arquetipo."""
    return json.dumps(schema(name), ensure_ascii=False, indent=1)


def defaults(name):
    return {s["id"]: s["default"] for s in schema(name)}


def normalize(name, params):
    """Valores completos y acotados: faltantes = defecto; números fuera de rango = clamp; enum no válido = defecto;
    claves que no están en el esquema se ignoran."""
    given = params or {}
    out = {}
    for s in schema(name):
        v = given.get(s["id"], s["default"])
        t = s["type"]
        if t == "float":
            v = float(v) if isinstance(v, (int, float)) and not isinstance(v, bool) else float(s["default"])
            v = min(max(v, float(s["min"])), float(s["max"]))
        elif t == "int":
            v = float(v) if isinstance(v, (int, float)) and not isinstance(v, bool) else float(s["default"])
            v = int(min(max(round(v), s["min"]), s["max"]))
        elif t == "bool":
            v = bool(v)
        else:
            if v not in [o["id"] for o in s["options"]]:
                v = s["default"]
        out[s["id"]] = v
    return out
