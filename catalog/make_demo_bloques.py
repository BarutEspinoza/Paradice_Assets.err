# © 2026 Byleem Codex.
# Evidencia de los bloques de construcción (hojas y escenas). Requiere Pillow.
# python3 catalog/make_demo_bloques.py <dir de `catalog blocks --out`> <persona_idle.png a res 48> <salida>
import sys, json
from PIL import Image, ImageDraw
BLK, PERSON, OUT = sys.argv[1:4]
META = {m['id']: m for m in json.load(open(BLK+'/blocks.json'))}
CACHE = {}
def img(i):
    if i not in CACHE: CACHE[i] = Image.open(f'{BLK}/{i}.png').convert('RGBA')
    return CACHE[i]
def fr(i, name):
    m = META[i]; k = m['frames'].index(name); w, h = m['frame_w'], m['frame_h']
    x, y = k % m['cols'], k // m['cols']
    return img(i).crop((x*w, y*h, (x+1)*w, (y+1)*h))
def x4(im, k=4): return im.resize((im.width*k, im.height*k), Image.NEAREST)
BG = (74, 110, 72, 255)
def sheet(mat, ids):
    rows = []
    for i in ids:
        m = META[i]; rows.append((i, img(i)))
    W = max(META[r[0]]['cols']*25 for r in rows)
    H = sum(r[1].height + 14 for r in rows)
    out = Image.new('RGBA', (max(W, 160)+8, H+4), BG)
    d = ImageDraw.Draw(out); y = 2
    for i, im in rows:
        m = META[i]
        d.text((4, y), i[7:], fill=(255,255,255,255)); y += 11
        for k in range(m['cols']*m['rows']):
            cx, cy = k % m['cols'], k // m['cols']
            out.alpha_composite(im.crop((cx*24, cy*m['frame_h'], cx*24+24, (cy+1)*m['frame_h'])), (4+cx*25, y+cy*m['frame_h']))
        y += im.height + 3
    return out
def sheets():
    for mat in ['madera','troncos','piedra','ladrillo','adobe']:
        ids = [f'bloque_{p}_{mat}' for p in ['muro','murete','cerca','poste','puerta','ventana','escalera','hastial']]
        if f'bloque_suelo_{mat}' in META: ids.append(f'bloque_suelo_{mat}')
        x4(sheet(mat, ids), 4).save(f'{OUT}/hoja_{mat}_x4.png')
    x4(sheet('tejados', [f'bloque_tejado_{m}' for m in ['paja','teja','tablilla','pizarra']]+['bloque_suelo_alfombra'])).save(f'{OUT}/hoja_tejados_x4.png')

# ---------------- escena: rejilla (cx, cz), nivel en px; se pinta de norte a sur y de abajo arriba
class Scene:
    def __init__(s, w, h, ox, oy):
        s.im = Image.new('RGBA', (w, h), BG); s.ox, s.oy = ox, oy; s.items = []
    def put(s, cx, cz, lvl, sprite, layer=0, dx=0, dz=0):
        x = s.ox + cx*24 + dx; south = int(s.oy + (cz+1)*16 + dz)
        s.items.append((layer, cz + dz/16, lvl, len(s.items), sprite, (x, south - lvl - sprite.height)))
    def render(s):
        for it in sorted(s.items, key=lambda t: t[:4]): s.im.alpha_composite(it[4], it[5])
        return s.im
def person():
    m = json.load(open(PERSON.replace('_idle.png', '.json')))
    w, h = m['frame']['width'], m['frame']['height']
    ax, ay = int(m['anchor']['x']), m['anchor']['y']
    return Image.open(PERSON).convert('RGBA').crop((0, 0, w, h)), ax, ay
def put_person(s, cx, cz):
    p, ax, ay = person()
    x = s.ox + int(cx*24); foot = s.oy + int(cz*16)
    s.items.append((1, cz - 0.5, 0, len(s.items), p, (x-ax, foot-ay)))

def house(wall, roof, floor, W, D_, door_x, windows, open_door=False, ridge_ns=False, levels=3):
    """casa de W x D celdas; D impar -> cumbrera e-o; ridge_ns: hastial de frente"""
    top = levels*18
    s = Scene((W+4)*24, D_*16 + top + 100, 48, top + 52)
    fl = Image.new('RGBA', (W*24, D_*16), (0,0,0,0))
    for cz in range(D_):
        for cx in range(W):
            fl.paste(fr(f'bloque_suelo_{floor}', f'plano_{(cx*3+cz)%4}').crop((0, 8, 24, 24)), (cx*24, cz*16))
    fl = fl.crop((12, 8, W*24-12, D_*16-8))
    s.items.append((0, 0, 0, 0, fl, (s.ox+12, s.oy+8)))
    return s
def walls(s, wall, W, D_, door_x, windows, levels=3, open_door=False):
    cells = {(x, z) for x in range(W) for z in range(D_) if x in (0, W-1) or z in (0, D_-1)}
    for (x, z) in cells:
        mask = (1 if (x, z-1) in cells else 0) | (2 if (x+1, z) in cells else 0) | (4 if (x, z+1) in cells else 0) | (8 if (x-1, z) in cells else 0)
        if (x, z) == (door_x, D_-1):
            s.put(x, z, 0, fr(f'bloque_puerta_{wall}', 'abierta_s' if open_door else 'cerrada_s'), layer=1); continue
        for lv in range(levels):
            st = 'apilado' if lv < levels-1 else 'normal'
            if z == D_-1 and x in windows and lv == 1:
                s.put(x, z, lv*18, fr(f'bloque_ventana_{wall}', st+'_s'), layer=1); continue
            s.put(x, z, lv*18, fr(f'bloque_muro_{wall}', f'{st}_{mask}'), layer=1)

def roof_eo(s, roof, wall, W, D_, base):
    def nm(x, n): return n+('_o' if x == 0 else '_e' if x == W-1 else '')
    """cumbrera este-oeste: agua sur de frente"""
    half = D_//2
    for x in range(W):
        s.put(x, D_-1, base-5, fr(f'bloque_tejado_{roof}', 'sombra_alero'), layer=1, dz=0.02)
        for k in range(half):
            s.put(x, D_-1-k, base+12*k, fr(f'bloque_tejado_{roof}', nm(x,'sur')), layer=1)
            s.put(x, k, base+12*k, fr(f'bloque_tejado_{roof}', nm(x,'norte')), layer=1)
        if D_ % 2: s.put(x, half, base+12*half, fr(f'bloque_tejado_{roof}', nm(x,'cumbrera_eo')), layer=1)
        else: s.put(x, D_-half, base+12*(half-1), fr(f'bloque_tejado_{roof}', 'caballete_eo'), layer=1, dz=0.01)
def roof_ns(s, roof, wall, W, D_, base):
    """cumbrera norte-sur: hastial de frente"""
    half = W//2
    front = D_-1
    for x in range(W):
        k = min(x, W-1-x)
        kind = 'centro' if (W % 2 and x == half) else ('oeste' if x < half else 'este')
        for j in range(k):
            s.put(x, front, base+12*j, fr(f'bloque_hastial_{wall}', 'lleno'), layer=1)
        s.put(x, front, base+12*k, fr(f'bloque_hastial_{wall}', kind), layer=1)
    for z in range(D_):
        for x in range(W):
            k = min(x, W-1-x)
            kind = 'cumbrera_ns' if (W % 2 and x == half) else ('oeste' if x < half else 'este')
            s.put(x, z, base+12*k, fr(f'bloque_tejado_{roof}', kind), layer=2)
        if W % 2 == 0: s.put(half, z, base+12*(half-1), fr(f'bloque_tejado_{roof}', 'caballete_ns'), layer=2, dx=-1, dz=0.01)

def demo(name, wall, roof, floor, W, D_, door, windows, kind):
    out = []
    for panel in ('cerrada', 'abierta', 'corte'):
        cut = panel == 'corte'
        s = house(wall, roof, floor, W, D_, door, windows)
        if not cut:
            walls(s, wall, W, D_, door, windows, open_door=panel == 'abierta')
            (roof_eo if kind == 'eo' else roof_ns)(s, roof, wall, W, D_, 54)
        else:
            cells = {(x, z) for x in range(W) for z in range(D_) if x in (0, W-1) or z in (0, D_-1)} - {(door, D_-1)}
            for (x, z) in cells:
                mask = sum(b for b, d in ((1,(0,-1)),(2,(1,0)),(4,(0,1)),(8,(-1,0))) if (x+d[0], z+d[1]) in cells)
                s.put(x, z, 0, fr(f'bloque_muro_{wall}', f'normal_{mask}'), layer=1)
        put_person(s, W+0.8, D_)
        put_person(s, door+(0.5 if cut else 1.75), D_+(0.45 if not cut else 0.1))
        out.append(s.render())
    c = Image.new('RGBA', (out[0].width*3+16, out[0].height), (30,30,36,255))
    for i, o in enumerate(out): c.paste(o, (i*(o.width+8), 0))
    x4(c, 3).save(f'{OUT}/demo_{name}_x3.png')
def mask_test():
    W, Hh = 5*24*4+80, 0
    blocks = []
    for piece, wall, lv in [('muro','piedra',1), ('muro','madera',3), ('murete','ladrillo',1), ('cerca','madera',1), ('muro','troncos',2), ('muro','adobe',2)]:
        layout = ["#####..#...#",
                  "#.#.#.###..#",
                  "#####..#...#",
                  "#.#.#......#",
                  "#####.#.###.",]
        s = Scene(14*24, 5*16 + 80, 24, 66)
        cells = {(x, z) for z, row in enumerate(layout) for x, ch in enumerate(row) if ch == '#'}
        for (x, z) in cells:
            mask = sum(b for b, d in ((1,(0,-1)),(2,(1,0)),(4,(0,1)),(8,(-1,0))) if (x+d[0], z+d[1]) in cells)
            for l in range(lv):
                st = 'apilado' if l < lv-1 else 'normal'
                s.put(x, z, l*18, fr(f'bloque_{piece}_{wall}', f'{st}_{mask}'), layer=1)
        blocks.append((f'{piece}_{wall} x{lv}', s.render()))
    c = Image.new('RGBA', (blocks[0][1].width*2+12, sum(b[1].height for b in blocks[::2])+40), (30,30,36,255))
    d = ImageDraw.Draw(c)
    for i, (n, im) in enumerate(blocks):
        x, y = (i % 2)*(im.width+12), (i//2)*(im.height+12)
        c.paste(im, (x, y)); d.text((x+2, y+2), n, fill=(255,255,255,255))
    x4(c, 3).save(f'{OUT}/prueba_mascaras_muro_x3.png')

def floors_stairs():
    s = Scene(20*24, 200, 12, 60)
    for i, m in enumerate(['madera','piedra','ladrillo','adobe','alfombra']):
        for cx in range(3):
            for cz in range(3):
                s.put(i*4+cx, cz, 0, fr(f'bloque_suelo_{m}', f'plano_{(cx*7+cz*3+cx*cz)%4}').crop((0,8,24,24)))
    for i, m in enumerate(['madera','piedra','adobe']):
        for k, o in enumerate(['n','e','s','o']):
            s.put(i*5+k, 5, 0, fr(f'bloque_escalera_{m}', 'sube_'+o), layer=1)
        for k, o in enumerate(['abierta_s','abierta_e','cerrada_e','abierta_o']):
            s.put(i*5+k, 9, 0, fr(f'bloque_puerta_{m}', o), layer=1)
    x4(s.render(), 3).save(f'{OUT}/prueba_suelos_escaleras_puertas_x3.png')

sheets(); mask_test(); floors_stairs()
demo('casa_madera', 'madera', 'tablilla', 'madera', 5, 4, 2, {1, 3}, 'ns')
demo('cabana_piedra', 'piedra', 'pizarra', 'piedra', 5, 3, 1, {3}, 'eo')
demo('choza_adobe', 'adobe', 'paja', 'adobe', 4, 3, 1, {2}, 'eo')
demo('casa_ladrillo', 'ladrillo', 'teja', 'ladrillo', 6, 5, 2, {1, 4}, 'eo')
