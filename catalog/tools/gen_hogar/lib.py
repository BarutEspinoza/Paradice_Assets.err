import json, os, shutil
ROOT = '/home/user/paradice_assets.err/catalog'
RECIPES = {}
ENTRIES = {}
def _w(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f: json.dump(obj, f, ensure_ascii=False, indent=1)
def reset(areas):
    for a in areas:
        for k in ('recipes', 'entries'):
            p = f'{ROOT}/{k}/{a}'
            if os.path.isdir(p): shutil.rmtree(p)
def add_recipe(r, cat, fname=None):
    r['category'] = cat
    RECIPES.setdefault(cat, {}).setdefault(fname or r['id'].split('.')[-1], []).append(r)
def add_entries(cat, fname, lst):
    for e in lst: e['_cat'] = cat
    ENTRIES.setdefault(cat, {}).setdefault(fname, []).extend(lst)
def flush():
    for cat, d in RECIPES.items():
        for n, rs in d.items(): _w(f'{ROOT}/recipes/{cat}/{n}.json', rs if len(rs) > 1 else rs[0])
    for cat, d in ENTRIES.items():
        for n, es in d.items():
            for e in es: e.pop('_cat', None)
            _w(f'{ROOT}/entries/{cat}/{n}.json', es)
def F(id, label, default, mn, mx, group='forma', step=0.01):
    return dict(id=id, label_es=label, type='float', min=mn, max=mx, step=step, default=default, group=group)
def I(id, label, default, mn, mx, group='forma'):
    return dict(id=id, label_es=label, type='int', min=mn, max=mx, step=1, default=default, group=group)
def B(id, label, default, group='forma'):
    return dict(id=id, label_es=label, type='bool', default=default, group=group)
def E(id, label, opts, default, group='forma'):
    if isinstance(opts, str):
        return dict(id=id, label_es=label, type='enum', options_family=opts, default=default, group=group)
    return dict(id=id, label_es=label, type='enum', options=[dict(id=a, label_es=b) for a, b in opts], default=default, group=group)
def WOOD(default='wood', id='wood'):
    return E(id, 'Madera', [('wood', 'Madera oscura'), ('wood_light', 'Madera clara'), ('bark', 'Corteza')], default, 'material')
def METAL(default='iron', id='metal'):
    return E(id, 'Metal', [('iron', 'Hierro'), ('bronze', 'Bronce'), ('gold', 'Oro'), ('metal', 'Acero')], default, 'material')
def CLOTH(default='cloth_red', id='cloth', label='Tela'):
    return E(id, label, 'cloth', default, 'material')
def _p(id, shape, bone, mat, **k):
    d = dict(id=id, bone=bone, shape=shape, material=mat); d.update(k)
    if 'repeat' in d and '{' not in id: d['id'] = id + '_{' + d.get('as', 'i') + '}'
    return d
def box(id, pos, size, m, bone='root', **k): return _p(id, 'box', bone, m, pos=pos, size=size, **k)
def ell(id, pos, size, m, bone='root', **k): return _p(id, 'ellipsoid', bone, m, pos=pos, size=size, **k)
def cyl(id, a, b, r, m, bone='root', **k): return _p(id, 'cylinder', bone, m, **{'from': a, 'to': b}, radius=r, **k)
def fru(id, a, b, r, r2, m, bone='root', **k): return _p(id, 'frustum', bone, m, **{'from': a, 'to': b}, radius=r, radius2=r2, **k)
def cone(id, a, b, r, m, bone='root', **k): return _p(id, 'cone', bone, m, **{'from': a, 'to': b}, radius=r, **k)
def cap(id, a, b, r, m, bone='root', **k): return _p(id, 'capsule', bone, m, **{'from': a, 'to': b}, radius=r, **k)
def R(ramp): return {'ramp': ramp}
FLAME = {'flame': {"ramp": ["#c0402a", "#e8802e", "#f6b43c", "#ffe27a"], "keep": True, "outline": "#7a2a1a"},
         'flame_core': {"ramp": ["#f6b43c", "#ffe27a", "#fff2b8", "#fffbe0"], "keep": True, "outline": False}}
C = {
 'brick': ["#5a2a24", "#84402f", "#a95a3e", "#c97a55"],
 'straw': ["#8a6a2a", "#b48e3c", "#d4b05a", "#ecd387"],
 'porcelain': ["#9aa4b4", "#c4ccd8", "#e2e8ee", "#f6f8fb"],
 'marble': ["#8a8f9c", "#b4b9c4", "#d4d8e0", "#eef0f4"],
 'copper': ["#6a3220", "#9a4e2e", "#c8743c", "#e8a05a"],
 'rust': ["#4a2a1e", "#6e3a26", "#8e4c2c", "#b06a3a"],
 'clay': ["#6a3c2a", "#8e5438", "#b0704a", "#cf9068"],
 'terracotta': ["#7a3a24", "#a85434", "#cc7448", "#e6966a"],
 'canvas': ["#8e7e5e", "#b2a27c", "#d2c49c", "#ece2bf"],
 'rope': ["#5e4a2a", "#826a3c", "#a48a52", "#c8b078"],
 'wicker': ["#6e4a22", "#946632", "#b88646", "#d8a862"],
 'rubber': ["#16181c", "#24272e", "#363a44", "#4c515e"],
 'paint_red': ["#6a1a1a", "#982424", "#c43434", "#e25a4a"],
 'paint_blue': ["#1c2a5a", "#2c428a", "#4262b4", "#6a8ad8"],
 'paint_yellow': ["#8a6a12", "#b8921c", "#e0b82c", "#f6dc5a"],
 'paint_green': ["#1c4a2a", "#2c6a3c", "#40904e", "#62b86c"],
 'paint_white': ["#aab0b8", "#cdd2d8", "#e6eaee", "#fafbfc"],
 'paint_black': ["#0e1014", "#1a1d24", "#2a2e38", "#3e4452"],
 'paint_orange': ["#8a3a10", "#b85a1a", "#e07a28", "#f6a050"],
 'bottle': ["#1e3a26", "#2c5a38", "#3e8450", "#62ae74"],
 'sand': ["#a88e5c", "#c8ae7a", "#e0c898", "#f2e2b8"],
 'dirt_rich': ["#2e2018", "#44301f", "#5e432a", "#7a5838"],
 'slate': ["#2c323c", "#424a58", "#5c6676", "#7a8698"],
 'paper': ["#b8a47c", "#d8c89c", "#eee0b8", "#fbf4d8"],
 'steel_blue': ["#3a4452", "#56637a", "#7a8ca8", "#a4b6d0"],
 'velvet_red': ["#4a0c18", "#721626", "#9a2438", "#c04458"],
 'water': ["#1e4a7a", "#2e6aa4", "#4a8ec8", "#7ab6e0"],
 'ember': ["#5a1a10", "#8a2c14", "#c4481c", "#f0782c"],
 'ash': ["#2a2826", "#3e3b38", "#5a5650", "#7a756c"],
 'glass_blue': ["#5a86a8", "#86b0cc", "#b4d4e6", "#e0f0f8"],
}
def M(**k):
    out = {}
    for n, v in k.items():
        if isinstance(v, str): out[n] = R(C[v][:] if v in C else v)
        else: out[n] = v
    return out
def anim(name, animator, frames=None, fps=None, **params):
    a = dict(name=name, animator=animator)
    if params: a['params'] = params
    if frames: a['frames'] = frames
    if fps: a['fps'] = fps
    return a
def recipe(id, label, params, bones, parts, materials, anims=None, vars=None, tags=(), **extra):
    r = dict(id=id, label_es=label, tags=list(tags), params=params)
    if vars: r['vars'] = vars
    r['bones'] = bones; r['parts'] = parts; r['materials'] = materials
    r['animations'] = anims if anims is not None else [anim('idle', 'static')]
    r.update(extra); return r
def entry(id, rec, label, params=None, var=None, tags=()):
    return dict(id=id, recipe=rec, label_es=label, tags=list(tags), params=params or {}, variation=var or {})
