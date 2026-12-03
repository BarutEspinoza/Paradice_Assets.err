#!/usr/bin/env python3
"""Exploración rápida: python3 explore.py '[["nombre","receta",{params}],...]' [size] -> /tmp/claude-0/ex.png"""
import sys, json, subprocess, os, shutil
CAT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
X = '/tmp/claude-0/exp_cat'
if os.path.exists(X): shutil.rmtree(X)
os.makedirs(X + '/tile_entries/xx')
for d in ('tiles', 'biomes'): shutil.copytree(CAT + '/' + d, X + '/' + d)
L = [{"id": "x_" + n, "label_es": n, "recipe": r, "tags": ["x"], "params": p} for n, r, p in json.loads(sys.argv[1])]
json.dump(L, open(X + '/tile_entries/xx/a.json', 'w'))
size = sys.argv[2] if len(sys.argv) > 2 else '16'
r = subprocess.run(['/tmp/claude-0/pm-frozen/pixmotor-cli', 'tiles', 'entries', 'sheet', 'xx', '--size', size, '--scale', '4', '--cols', '6', '--catalog', X, '--out', '/tmp/claude-0/ex.png'], capture_output=True, text=True)
print(r.stdout[-200:], r.stderr[-500:])
