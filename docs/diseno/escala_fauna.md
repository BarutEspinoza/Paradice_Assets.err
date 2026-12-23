# Escala real de la fauna

Medidas en metros. Mundo: **24 px por metro** (lienzo de personaje de 48 px; 1,75 m = 42 px). Datos para el generador: `escala_fauna.json` (misma forma que `catalog/escala_real.json` → `entries`).

`h` = alto del lomo o la cruz (sin astas, orejas ni cuello levantado); `l` = largo del cuerpo sin cola. Son valores típicos de adultos, redondeados a partir de referencias zoológicas y ganaderas generales; las fuentes varían según raza y región, así que el `range` es un margen de diseño, no una medida científica.

## Reglas de representación

1. **Sprite de mundo**: desde unos 6 px reales. Escala real, sin comprimir (a diferencia de los árboles).
2. **Mini sprite**: animales pequeños con los que se interactúa; se amplían a 4-9 px para que se lean.
3. **Partícula/ambiente**: insectos, 1-4 px, sin colisión; el jugador los recoge con la red o el desplantador y pasan a ser el objeto `insecto`.
4. **Solo inventario**: invisibles en el mundo.

## Relaciones que deben verse (contra el jugador de 42 px)

| Elemento | Alto px | Largo px | Comparación |
|---|---|---|---|
| Vaca | 35 (cabeza ~40) | 58 | Lomo a la altura del pecho; más larga que 1,3 jugadores |
| Buey | 38 (cabeza ~44) | 65 | Casi tapa al jugador |
| Caballo | 38 (cabeza ~50) | 58 | Cabeza por encima del jugador |
| Cerdo / oveja / cabra | 17-20 | 26-36 | Entre rodilla y cadera |
| Gallina | 10 | 10 | Por debajo de la rodilla |
| Piedra suelta (0,3 m) | - | 7 | Mucho menor que una gallina |
| Roca normal (1,0-1,5 m) | - | 24-36 | Claramente menor que la vaca (58) |
| Peñasco (2,5 m, raro) | - | 60 | Solo este iguala a la vaca |

Los sprites de la vaca y el buey necesitan un lienzo de al menos 72×56 px (no caben en 48).

## Jugador (referencia)

| id | Nombre | Alto (m) | Largo (m) | px reales (alto×largo) | px en pantalla | Tipo | Comportamiento y uso |
|---|---|---|---|---|---|---|---|
| player | Persona adulta | 1,75 | 0,5 | 42×12 | 42×12 | sprite de mundo | Referencia: 42 px de alto dentro del lienzo de 48 px |

## Ganado

| id | Nombre | Alto (m) | Largo (m) | px reales (alto×largo) | px en pantalla | Tipo | Comportamiento y uso |
|---|---|---|---|---|---|---|---|
| cow | Vaca | 1,45 | 2,4 | 35×58 | 35×58 | sprite de mundo | Leche, carne, piel; mueve el malacate |
| ox | Buey | 1,6 | 2,7 | 38×65 | 38×65 | sprite de mundo | Malacate de aserradero y mina; el animal más grande de granja |
| horse | Caballo | 1,6 | 2,4 | 38×58 | 38×58 | sprite de mundo | Montura y carga (futuro). h a la cruz; con cabeza ~2,1 m |
| pig | Cerdo | 0,85 | 1,5 | 20×36 | 20×36 | sprite de mundo | Carne; escarba y encuentra trufas |
| sheep | Oveja | 0,75 | 1,2 | 18×29 | 18×29 | sprite de mundo | Lana (tijeras) |
| goat | Cabra | 0,7 | 1,1 | 17×26 | 17×26 | sprite de mundo | Leche; trepa terrazas |
| chicken | Gallina | 0,4 | 0,4 | 10×10 | 10×10 | sprite de mundo | Huevos y plumas; come insectos |
| duck | Pato | 0,35 | 0,55 | 8×13 | 8×13 | sprite de mundo | Huevos y plumas; nada |

## Salvajes

| id | Nombre | Alto (m) | Largo (m) | px reales (alto×largo) | px en pantalla | Tipo | Comportamiento y uso |
|---|---|---|---|---|---|---|---|
| deer | Ciervo | 1,15 | 1,9 | 28×46 | 28×46 | sprite de mundo | Carne, piel. h a la cruz; astas hasta ~2,1 m |
| boar | Jabalí | 0,8 | 1,4 | 19×34 | 19×34 | sprite de mundo | Carne, piel; embiste |
| wolf | Lobo | 0,75 | 1,3 | 18×31 | 18×31 | sprite de mundo | Peligro nocturno; l sin cola |
| fox | Zorro | 0,4 | 0,7 | 10×17 | 10×17 | sprite de mundo | Roba gallinas; l sin cola |
| bear | Oso pardo | 1,2 | 2,1 | 29×50 | 29×50 | sprite de mundo | Peligro grande; de pie ~2,4 m (animación aparte, 58 px) |
| rabbit | Conejo | 0,22 | 0,4 | 5×10 | 8×11 | sprite de mundo | Carne y piel pequeñas; trampas |
| squirrel | Ardilla | 0,18 | 0,22 | 4×5 | 8×9 | mini sprite (ampliado) | Sube a los árboles; suelta semillas |

## Aves

| id | Nombre | Alto (m) | Largo (m) | px reales (alto×largo) | px en pantalla | Tipo | Comportamiento y uso |
|---|---|---|---|---|---|---|---|
| bird_small | Pájaro pequeño (gorrión, petirrojo) | 0,12 | 0,15 | 3×4 | 5×6 | mini sprite (ampliado) | Ambiente; huye; deja plumas |
| bird_medium | Ave mediana (paloma, cuervo) | 0,25 | 0,4 | 6×10 | 7×10 | sprite de mundo | Come semillas plantadas; plumas |
| bird_large | Ave grande (garza, águila) | 0,8 | 0,8 | 19×19 | 19×19 | sprite de mundo | Ambiente; envergadura 1,8-2,2 m en vuelo (43-53 px) |

## Agua y reptiles

| id | Nombre | Alto (m) | Largo (m) | px reales (alto×largo) | px en pantalla | Tipo | Comportamiento y uso |
|---|---|---|---|---|---|---|---|
| fish_small | Pez pequeño | 0,04 | 0,12 | 0,96×3 | 2×5 | mini sprite (ampliado) | Sombra bajo el agua; pesca |
| fish_medium | Pez mediano (trucha, carpa) | 0,12 | 0,45 | 3×11 | 3×11 | sprite de mundo | Sombra bajo el agua; pesca |
| fish_large | Pez grande (lucio, salmón) | 0,22 | 1,0 | 5×24 | 5×24 | sprite de mundo | Pesca rara |
| frog | Rana | 0,06 | 0,09 | 1×2 | 4×5 | mini sprite (ampliado) | Orillas; salta al acercarse; capturable |
| snake | Serpiente | 0,05 | 1,0 | 1×24 | 3×24 | sprite de mundo | Se arrastra; puede morder |

## Fauna menuda

| id | Nombre | Alto (m) | Largo (m) | px reales (alto×largo) | px en pantalla | Tipo | Comportamiento y uso |
|---|---|---|---|---|---|---|---|
| bee | Abeja | 0,006 | 0,014 | 0,14×0,34 | 2×2 | partícula/ambiente | Partícula alrededor de flores y colmenar; miel |
| butterfly | Mariposa | 0,04 | 0,07 | 0,96×2 | 3×4 | partícula/ambiente | Partícula con aleteo; red para insectos |
| beetle | Escarabajo | 0,012 | 0,025 | 0,29×0,60 | 2×3 | partícula/ambiente | Punto en musgo y troncos; desplantador |
| ant | Hormiga | 0,002 | 0,006 | 0,05×0,14 | 1×1 | partícula/ambiente | Solo en fila (rastro de 1 px); no se recoge de una en una |
| worm | Lombriz | 0,006 | 0,1 | 0,14×2 | 1×4 | mini sprite (ampliado) | Aparece al cavar tierra; cebo y compost |
| snail | Caracol | 0,035 | 0,06 | 0,84×1 | 3×4 | mini sprite (ampliado) | En musgo y tras la lluvia; comida |
| spider | Araña | 0,008 | 0,025 | 0,19×0,60 | 2×2 | partícula/ambiente | Punto en telarañas y piedras; seda (futuro) |
| microfauna | Ácaros, colémbolos, larvas minúsculas | 0,0005 | 0,001 | 0,01×0,02 | no se dibuja | solo inventario | No se ven: solo aportan calidad al compost y al objeto de inventario 'insecto' |
