<!-- © 2026 Byleem Codex. -->
# Formatos de datos (JSON) y algoritmos deterministas

Esta implementación en Python es la **referencia y oráculo de pruebas** para el port a C++.
Todos los formatos son JSON plano (sin pickles, sin código en los assets). Unidades: "unidad" arbitraria
(~1 = altura de un humanoide). Ejes del objeto: **+x = su izquierda, +y arriba, +z = hacia donde mira**.

## 1. Asset (`assets/*.json`)

```
{
  "name": str,
  "fit": float,                 // extensión (unidades) que ocupa fill*size píxeles: ppu = size*fill/fit
  "bones": { nombre: {"parent": nombre|null, "pos":[x,y,z], "rot":[rx,ry,rz] grados (opcional),
                      "sway": {"amp": grados, "lag": ciclos} (opcional, animador "sway")} },   // padres antes que hijos
  "parts": [ { "name", "bone", "material": id, "shape": ..., ... } ],
  "materials": { id: "rampa" | ["#hex",...] | {"ramp": ..., "keep": bool, "outline": "auto"|"#hex"|false} },
  "shadow": {"rx": float, "rz": float, "off": [px,py] (opcional)},
  "animator": { "type": "biped"|"quadruped"|"sway"|"static", ... }
}
```
Cadena de transformaciones: `p_mundo = Mbone · (T(pos_parte) · R_parte) · p_local`, con
`Mbone = Mpadre · T(pos+offset_pose) · R_reposo · R_pose`. Rotaciones euler en grados, `R = Rz · Ry · Rx`.

### Formas (`shape`), espacio local de la parte
| shape | campos | geometría |
|---|---|---|
| `ellipsoid` | `size:[rx,ry,rz]`, `pos`, `rot` | elipsoide centrado |
| `box` | `size:[hx,hy,hz]` (semi-ejes), `round` (radio, opc.) | caja; con `round>0` caja redondeada (SDF, 28 pasos) |
| `capsule` | `from`,`to`,`radius` (o `pos`,`rot`,`half`,`radius`) | cilindro eje Y + 2 semiesferas |
| `cylinder`/`cone`/`frustum` | `from`,`to`,`radius`,`radius2` (frustum), `scale:[sx,sz]` | tronco con eje Y; r0 en `from`, r1 en `to`; cone => r1=0 |

`from`/`to` fijan el eje local Y (rotación mínima +Y -> to-from, ver `mathutil.align_y`), centro = punto medio, `half = |to-from|/2`.

### Rampas
Lista de 1-4 colores sombra -> luz. Familias y nombres en `palette.py` (`RAMPS`, `FAMILIES`).
Contorno selectivo automático: `0.45*ramp[0] + 0.55*(30,18,24)` (truncado a entero).

### Animator
- `biped`: `pelvis`, `chest`, `head`, `legs:[{upper,lower,foot,side,bend?}]`, `arms:[{upper,lower,side}]`, `build`.
- `quadruped`: `body`, `head`, `neck`, `tail`, `legs:[{name: lf|rf|lh|rh, upper, lower, foot, front}]`, `build`.
- `sway`: usa los `sway` de los huesos; `fps`. `static`: 1 frame.
Las curvas (Gait, IK de 2 huesos, mezcla de poses, transiciones) están en `anim/` y se documentan en el README;
el C++ debe replicar las fórmulas de `anim/common.py`, `biped.py`, `quadruped.py`, `tree.py`, `machine.py`.

## 2. Arquetipo
`{"archetype": "humanoid|pig|dog|cat|tree|item|chair", "params": {...}}` es un asset válido (se expande con
`archetypes.build`). Los parámetros por defecto y sus rangos estadísticos están en `archetypes.py`
(`defaults`, `sample`). **Orden de muestreo** = orden de evaluación de `sample()` en el código fuente
(humanoid: hat, height, head, build, legs, skin, hair, hair_style, shirt, pants, shoes, hat_color, backpack, beard).

### Esquema de parámetros (`schema.py`)
Lista JSON por arquetipo (`python -m generator schema <arq>` / `pm_archetype_schema`), indentada con 1 espacio,
`ensure_ascii=false`, salida idéntica en Python y C++:
`{"id","label_es","type":"float|int|bool|enum","min","max","step","default","options":[{"id","label_es"}],"group"}`
(`min/max/step` = null en bool/enum; `options` = [] salvo enum). Normalización (`normalize`): se conservan solo
claves del esquema, floats/ints recortados a [min,max] (int redondeado), bool por veracidad, enum inválido -> default;
los parámetros ausentes toman el default. Los sliders continuos están normalizados alrededor de 1.0 (o de 0..1 para
`muscle`, `belly`, `lean`, `wind`). Los muestreadores (`sample`) usan el mismo orden PRNG que `archetypes.py`.
Efecto en animación: la gordura/`build`/`belly` acortan la zancada y aumentan el rebote; `legs`/`leg_len` alargan la
zancada; `foot` alarga talón/punta (ángulos de pivote 10/18 grados máx.).

### Objetos (`item`) y modo icono
`item` acepta `kind` (`sword axe potion chest coin shield bow`), `size length width style metal trim wood accent`.
El asset guarda `icon_roll` (grados; giro de cámara en su eje de visión) que `Camera(roll=...)` aplica a `right/up`.

### PRNG determinista (semillas)
PCG32 XSH-RR hecho a mano (`archetypes.PCG32`), nunca `random`/numpy:
```
init(seed:u64, stream:u64): state=0; inc=(stream<<1)|1; step(); state+=seed; step()
step(): old=state; state=old*6364136223846793005+inc (mod 2^64)
        xs=(((old>>18)^old)>>27) as u32; rot=old>>59; out=rotr32(xs,rot)
random() = out / 2^32 (double);  uniform(a,b)=a+(b-a)*random();  choice(L)=L[floor(random()*len(L))]
tras init se **descartan 8 salidas**; stream = FNV-1a 64 del nombre del arquetipo (offset 0xCBF29CE484222325, primo 0x100000001B3)
```
Los valores continuos se redondean a 3 decimales con `round` (mitad a par de Python/IEEE; en C++ usar
`nearbyint(x*1000)/1000`). `variants --seed S` usa la semilla `S*1000+i` para la variante i.

## 3. Cámara / vista / preset
- Vistas: `side`=0°, `rpg34`=40°, `iso`=35.264°, `top`=90°, o un número (grados de elevación).
- Cámara ortográfica: `c = (cos e·sin a, sin e, cos e·cos a)` (hacia la cámara), `up = (-sin e·sin a, cos e, -sin e·cos a)`,
  `right = up × c`, rayos con dirección `-c`. Pixel nativo: `px = ax + (p·right)·ppu`, `py = ay - (p·up)·ppu`.
- Luz fija respecto a la cámara: `(-0.5, 0.7, 0.55)` en (right, up, c), normalizada.
- Direcciones (azimut `a` en grados): 8 = down 0, down_right -45, right -90, up_right -135, up 180, up_left 135, left 90,
  down_left 45 (en ese orden de filas); 4 (legado) = down, up, left, right; 1 = down; N = `dir{i}`, `a=-360·i/N`.
- Anclaje: `(size/2, round(size·0.84))`; si pitch >= 75°, `(size/2, size/2)`.
- Ajuste `fit`: `"frame"` (por defecto: `ppu = size·0.78 / fit`) o `"bounds"` (icono): `ppu = size·fill / max(w,h)` con
  `w,h` de la caja proyectada analítica del reposo; `ppu` y ancla se redondean a 5 decimales; `fill` 0.85.
- Preset `icon`: size 32, rpg34, 1 dirección, sin sombra, `fit: bounds`, `fill` 0.85, `roll` desde `icon_roll`.
  `roll` también se acepta como opción (`--roll`, clave JSON `roll`).
- Preset `paradice`: size 32, rpg34, 8 dirs, frames idle 4 / walk 6 / run 6, fps 4/8/12, orden de filas del sheet
  combinado walk, idle, run, transiciones; sombra RGBA (60,56,66,90) núcleo y (60,56,66,48) borde.
- Render: supersampling 4x, ray casting analítico (`primitives.py`), bandas toon por `n·L`
  (umbrales 4 colores: 0.12/0.5/0.82; 3: 0.18/0.62; 2: 0.4), reducción por voto mayoritario de material
  (cobertura >= 50%, materiales `keep` pesan x2), limpieza y contorno en `pixelart.py`.

## 4. Metadatos de exportación (`<nombre>.json`)
```
{ "generator","version","name","seed","preset",
  "view": {"name","pitch_deg","yaw_offset_deg","pixels_per_unit","mirrored_dirs"},
  "frame": {"width","height"}, "anchor": {"x","y"},
  "directions": [{"name","azimuth","row"}],
  "animations": { anim: {"frames","fps","loop","kind":"idle|gait|static|transition","events":[{"frame","name":"footstep","foot"}],
                         "sheet","combined_row_start","rows":{dir:fila},"speed_px_per_s","stride_px",
                         "from","to","from_frame","to_frame" (solo transiciones)} },
  "transitions": [{"name","from","to","from_frame","to_frame","frames","note"}],
  "combined_sheet", "palette": ["#rrggbb"], "outline": {...}, "shadow": {...} }
```
Sheet por animación: filas = direcciones, columnas = frames. Sheet combinado: filas = (animación en `order`, dirección),
columnas = máx. de frames; frames sobrantes transparentes. `.tres`: SpriteFrames (Godot 4, formato 3), animaciones `<anim>_<dir>`.

## 5. Golden de referencia
`tests/golden/` contiene PNG + JSON generados por esta implementación (`python -m generator.tests.make_golden`).
El port C++ debe reproducirlos (`test_golden.py` los compara byte a byte en Python).
