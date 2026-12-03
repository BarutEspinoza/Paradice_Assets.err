import json, os
ROOT = '/home/user/paradice_assets.err/catalog'
RECIPES = {}   # path relativo -> lista
ENTRIES = {}   # path relativo -> lista
IDS = set()
DROPPED = set()
from drop import DROP

def ramp_param(options, default, pid='ramp', label='Material'):
    return {"id": pid, "label_es": label, "type": "enum", "options_ramps": options, "default": default, "group": "aspecto"}
def int_param(pid, label, lo, hi, default):
    return {"id": pid, "label_es": label, "type": "int", "min": lo, "max": hi, "default": default}
def float_param(pid, label, lo, hi, default, step=0.01):
    return {"id": pid, "label_es": label, "type": "float", "min": lo, "max": hi, "default": default, "step": step}
def enum_param(pid, label, opts, default, group="forma"):
    return {"id": pid, "label_es": label, "type": "enum", "options": [{"id": a, "label_es": b} for a, b in opts], "default": default, "group": group}

def recipe(path, rid, label, tags, gen, wall=None, params=None, extends=None, weather=None, **extra):
    r = {"id": rid, "label_es": label}
    if extends: r["extends"] = extends
    r["tags"] = tags
    if params: r["params"] = params
    if gen: r["gen"] = gen
    if wall is not None: r["wall"] = wall
    if weather is not None: r["weather"] = weather
    r.update(extra)
    RECIPES.setdefault(path, []).append(r)

def entry(path, eid, label, rec, tags, params=None, variation=None, gen=None, wall=None, height=None, feature=None, seed=None):
    assert eid not in IDS, eid
    if eid in DROP:
        DROPPED.add(eid); return
    IDS.add(eid)
    e = {"id": eid, "label_es": label, "recipe": rec, "tags": tags}
    if feature: e["feature"] = feature
    if height: e["height"] = height
    if params: e["params"] = params
    if variation: e["variation"] = variation
    if gen: e["gen"] = gen
    if wall: e["wall"] = wall
    if seed is not None: e["seed"] = seed
    ENTRIES.setdefault(path, []).append(e)

def flush(clean):
    import shutil
    for d in clean:
        p = os.path.join(ROOT, d)
        if os.path.isdir(p): shutil.rmtree(p)
    for kind, store in (('tiles', RECIPES), ('tile_entries', ENTRIES)):
        for path, lst in store.items():
            full = os.path.join(ROOT, kind, path + '.json')
            os.makedirs(os.path.dirname(full), exist_ok=True)
            with open(full, 'w', encoding='utf-8') as f:
                f.write('[\n' + ',\n'.join(' ' + json.dumps(x, ensure_ascii=False, separators=(',', ':')) for x in lst) + '\n]\n')
