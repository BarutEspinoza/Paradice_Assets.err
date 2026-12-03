import json, os
CAT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
def mk(prefix):
    def e(id, label, recipe, tags, p=None, var=None, **kw):
        d = {"id": prefix + id, "label_es": label, "recipe": recipe, "tags": tags}
        if p: d["params"] = p
        if var: d["variation"] = var
        d.update(kw)
        return d
    return e
def pair(prefix, id, label, a, b, style, tags, **kw):
    d = {"id": prefix + id, "label_es": label, "pair": [a, b], "style": style, "tags": tags}
    d.update(kw)
    return d
def write(cat, name, entries):
    p = os.path.join(CAT, 'tile_entries', cat, name)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, 'w') as f:
        f.write('[\n' + ',\n'.join(' ' + json.dumps(x, ensure_ascii=False, separators=(',', ':')) for x in entries) + '\n]\n')
