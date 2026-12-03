import re, subprocess, sys, glob
srcs = ['trees_r.py','plants_r.py','plants2_r.py','mush_crops_r.py','desert_rocks_r.py']
for it in range(6):
    subprocess.run(['python3','run.py','trees_r,trees_e,plants_r,plants2_r,plants_e,mush_crops_r,desert_rocks_r,t_test'],capture_output=True)
    out = subprocess.run(['./val.sh','400'],capture_output=True,text=True).stdout
    ids = set(re.findall(r'\(receta ([\w.]+) por defecto\)\: la silueta toca', out))
    # entry warnings -> recipe via tst_ names
    for m in re.findall(r'\(tst_([\w]+), por defecto', out):
        ids.add(m.replace('_','.',1))
    if not ids: print('clean'); break
    print(it, sorted(ids))
    for f in srcs:
        s = open(f).read(); o = s
        for rid in ids:
            i = s.find('"%s"'%rid)
            if i<0: continue
            # find 'fit=' after i within this recipe (before next 'recipe(' )
            j = s.find('\nrecipe(', i+1); j = len(s) if j<0 else j
            seg = s[i:j]
            m = re.search(r'fit=([0-9.]+)', seg)
            if m:
                new = round(float(m.group(1))*1.25,2)
                seg = seg[:m.start()]+'fit=%s'%new+seg[m.end():]
                s = s[:i]+seg+s[j:]
        if s!=o: open(f,'w').write(s)
