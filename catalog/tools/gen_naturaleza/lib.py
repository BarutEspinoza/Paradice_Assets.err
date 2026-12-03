import json, os, shutil
CAT = '/home/user/paradice_assets.err/catalog'
RECIPES = {}   # id -> (subdir, dict)
ENTRIES = {}   # id -> (subdir, dict)

def F(id, label, mn, mx, d, group, step=0.01):
    return {"id": id, "label_es": label, "type": "float", "min": mn, "max": mx, "step": step, "default": d, "group": group}
def I(id, label, mn, mx, d, group):
    return {"id": id, "label_es": label, "type": "int", "min": mn, "max": mx, "step": 1, "default": d, "group": group}
def B(id, label, d, group):
    return {"id": id, "label_es": label, "type": "bool", "default": d, "group": group}
def E(id, label, opts, d, group):
    return {"id": id, "label_es": label, "type": "enum", "options": [{"id": a, "label_es": b} for a, b in opts], "default": d, "group": group}
WIND = lambda d=0.6: F("wind", "Viento", 0, 1.5, d, "animación")

LEAFS = [("leaf_green","Verde"),("leaf_dark","Verde oscuro"),("leaf_autumn","Naranja otoño"),("cloth_ochre","Amarillo"),
         ("cloth_red","Rojo"),("pig_pink","Rosa"),("pig_pale","Rosa pálido"),("cloth_purple","Violeta"),("cloth_teal","Verde azulado"),("cloth_green","Verde claro"),("moss","Verde musgo")]
BARKS = [("bark","Corteza oscura"),("wood","Madera"),("wood_light","Madera clara"),("leather","Rojiza"),("pants_grey","Gris"),("fur_black","Negra"),("fur_brown","Pardo"),("fur_grey","Gris pardo")]
COLORS = [("cloth_red","Rojo"),("cloth_purple","Morado"),("cloth_blue","Azul"),("cloth_ochre","Amarillo"),("cloth_linen","Blanco"),("pig_pink","Rosa"),("fur_orange","Naranja"),("hair_red","Rojo cálido"),("cloth_teal","Turquesa")]

def recipe(id, sub, label, params, bones, parts, materials, anims, tags=(), vars=None, **extra):
    r = {"id": id, "label_es": label, "tags": list(tags)}
    r["params"] = params
    if vars: r["vars"] = vars
    r["bones"] = bones; r["parts"] = parts; r["materials"] = materials; r["animations"] = anims
    r.update(extra)
    assert id not in RECIPES, id
    RECIPES[id] = (sub, r)
    return r

def entry(id, rec, sub, label, params=None, var=None, tags=()):
    assert id not in ENTRIES, id
    e = {"id": id, "recipe": rec, "label_es": label, "tags": list(tags), "params": params or {}, "variation": var or {}}
    ENTRIES[id] = (sub, e)

def sway(name, preset, amp, bones=None, frames=8, fps=6, **kw):
    p = {"preset": preset, "amp": amp}
    if bones: p["bones"] = bones
    p.update(kw)
    return {"name": name, "animator": "sway", "params": p, "frames": frames, "fps": fps}
def shake(bones=None, amp=5, **kw):
    p = {"amp": amp, "cycles": 3, "decay": 3, "shift": 0.01}
    if bones: p["bones"] = bones
    p.update(kw)
    return {"name": "shake", "animator": "shake", "params": p, "frames": 8, "fps": 14}
def fall(angle=85, dx="0.45*h"):
    return {"name": "fall", "animator": "fall", "params": {"angle": angle, "bounce": 0.06, "dx": dx}, "frames": 10, "fps": 10}
def rockanims(chunks=8, debris=20, hit=2.5, dmg=0.35, pulse=None):
    a = [{"name": "idle", "animator": "static"},
         {"name": "hit", "animator": "shake", "params": {"amp": hit, "shift": 0.014, "cycles": 3, "decay": 4}, "frames": 6, "fps": 14},
         {"name": "cracking", "animator": "crack", "params": {"max": 1, "damage": dmg}, "frames": 4, "fps": 4},
         {"name": "break", "animator": "shatter", "params": {"chunks": chunks, "debris": debris, "speed": 0.9}, "frames": 10, "fps": 12}]
    if pulse: a.insert(1, pulse)
    return a

def write_all():
    for base, store in (("recipes", RECIPES), ("entries", ENTRIES)):
        root = os.path.join(CAT, base, "naturaleza")
        if os.path.isdir(root): shutil.rmtree(root)
        groups = {}
        for id, (sub, obj) in store.items():
            groups.setdefault(sub, []).append(obj)
        for sub, objs in groups.items():
            d = os.path.join(root, sub.split('/')[0]); os.makedirs(d, exist_ok=True)
            fn = sub.split('/')[1] if '/' in sub else sub
            with open(os.path.join(d, fn + ".json"), "w") as f:
                json.dump(objs if len(objs) > 1 or base == "entries" else objs[0], f, ensure_ascii=False, indent=1)
