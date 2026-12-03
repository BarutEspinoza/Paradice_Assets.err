import sys, subprocess, os, shutil
from PIL import Image
# strip.py size anim entry... -> /tmp/claude-0/fmr/strip.png : rows=entries, cols=8 dirs (frame 0 and frame 2 of anim)
size=int(sys.argv[1]); anim=sys.argv[2]; ents=sys.argv[3:]
rows=[]
for e in ents:
    d=f'/tmp/claude-0/fmr/{e}'; shutil.rmtree(d, ignore_errors=True); os.makedirs(d)
    subprocess.run(['/tmp/claude-0/pm-frozen/pixmotor-cli','catalog','render',e,'--catalog','/tmp/claude-0/fmcat','--dirs','8','--size',str(size),'--anim',anim,'--out',d],capture_output=True)
    im=Image.open(f'{d}/{e}_{anim}.png').convert('RGBA')
    n=im.width//size; 
    strip=Image.new('RGBA',(size*8,size))
    for r in range(8): strip.paste(im.crop((0,r*size,size,(r+1)*size)),(r*size,0))
    rows.append(strip)
out=Image.new('RGBA',(size*8,size*len(rows)),(94,128,84,255))
for i,s in enumerate(rows): out.alpha_composite(s,(0,i*size))
k=max(1,min(4,1600//out.width))
out.resize((out.width*k,out.height*k),Image.NEAREST).save('/tmp/claude-0/fmr/strip.png')
print(out.size,k)
