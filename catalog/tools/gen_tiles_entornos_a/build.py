import sys, importlib, os
sys.path.insert(0, os.path.dirname(__file__))
import recipes
from common import write
recipes.write()
mods = sys.argv[1:] or ["ent_caminos","ent_urbano","ent_rieles","ent_interiores","ent_rocas"]
for m in mods:
    if not os.path.exists(os.path.join(os.path.dirname(__file__), m + ".py")): continue
    for k, v in importlib.import_module(m).build().items():
        cat, name = k.split('/', 1); write(cat, name, v)
