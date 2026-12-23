# Enemigos de Paradice: cuatro direcciones para elegir

Bocetos de concepto, no sprites finales. Todo está a escala real (24 px/m, `--scale real --res 48 --style pixel`), con la persona de 1,75 m y la vaca como referencia sobre una rejilla de 1 m. Cada hoja muestra reposo y ataque en frente, 3/4 y lado. No hay animaciones completas todavía (son poses fijas).

Imágenes en `png/`: `resumen_1920x1080.png` y `direccion_a.png` a `direccion_d.png`. Se regeneran con `python3 docs/diseno/enemigos/gen_enemigos.py --cli <ruta a pixmotor-cli>` (no modifica el motor).

Los valores (aparición, botín, dificultad 1-5) son propuestas para ajustar jugando. La noche y los eventos de mundo aún no existen en el juego.

## Reglas comunes (para mantenerlo acogedor)

- Pasivo: nunca ataca primero. Neutral: avisa (postura y sonido) y ataca si te acercas o le pegas. Agresivo: persigue en un radio corto y abandona si huyes.
- Nada aparece dentro de la base iluminada ni junto a la cama; antorchas y vallas espantan.
- Al caer no se pierde el mundo: se reaparece en la cama y la mochila queda en el sitio, recuperable.
- Opción "modo tranquilo": solo pasivos y neutrales.

## A. Natural / realista

![A](png/direccion_a.png)

**Tono:** naturaleza creíble. El peligro tiene sentido y se aprende observando.

| Enemigo | Conducta | Aparición (bioma, momento, evento) | Botín | Nivel |
|---|---|---|---|---|
| Lobo | Agresivo en manada de 2-4; huye del fuego | Bosque y nieve, noche; inviernos duros | piel, carne_cruda, colmillo (nuevo) | 2 |
| Jabalí | Neutral; embiste en línea recta | Bosque, día; atraído por huertos | carne_cruda, piel | 2 |
| Oso pardo | Territorial; se pone de pie antes de atacar | Bosque profundo, cuevas; despierta en primavera | piel gruesa, carne_cruda, grasa (nuevo) | 4 |
| Víbora | Pasiva; muerde si la pisas | Bosque y playa, día, junto a piedras | veneno (nuevo), piel | 1 |
| Avispones | Neutrales; defienden el nido | Árboles del bosque, verano; al talar el árbol | cera, miel, panal | 2 |
| Bandido | Agresivo; roba y escapa | Caminos y aldea, noche; evento "caravana asaltada" | monedas (nuevo), cuerda, lo robado | 3 |

**Encaje acogedor:** muy bueno. Protege el corral, poca violencia fantástica, botín que ya usa la economía. Riesgo: cazar animales "realistas" puede sentirse duro, y hay poca sorpresa a largo plazo. El bandido es el único humano y conviene que huya al ser derrotado.

## B. Folclore / fantasía suave

![B](png/direccion_b.png)

**Tono:** cuento rural. Criaturas simpáticas, ligadas al bioma, que reaccionan a cómo tratas el mundo.

| Enemigo | Conducta | Aparición | Botín | Nivel |
|---|---|---|---|---|
| Limo de bosque | Pasivo/neutral, salta | Bosque, tras la lluvia | gelatina (nuevo), semilla | 1 |
| Limo de nieve | Neutral; ralentiza por frío | Nieve, día y noche | gelatina helada (nuevo) | 1 |
| Limo de playa | Pasivo; pegajoso | Playa, marea baja | gelatina, sal | 1 |
| Hongo andante | Neutral; nube de esporas | Cuevas y bosque húmedo, noche | setas (nuevo), compost | 2 |
| Fuego fatuo | Esquivo; desorienta, no hace daño directo | Pantano y bosque, noche, niebla | luz fatua (nuevo, para farol) | 2 |
| Gólem de piedra | Duerme como roca; neutral | Canteras y montaña, al picar su roca | piedra, mineral, cuarzo | 4 |
| Espíritu del bosque | Protector; aparece si talas sin replantar | Bosque viejo, evento de tala | savia/resina, semillas raras; se calma al replantar | 5 |

**Encaje acogedor:** el mejor de los cuatro. Se puede resolver sin matar (ofrendas, replantar), los limos enseñan a combatir sin asustar y el espíritu refuerza la regla "los árboles grandes no reaparecen". Riesgo: aleja un poco el tono rústico realista y los limos son un recurso muy visto.

## C. Oscuro / nocturno

![C](png/direccion_c.png)

**Tono:** la noche es peligrosa; la luz y los muros importan.

| Enemigo | Conducta | Aparición | Botín | Nivel |
|---|---|---|---|---|
| Esqueleto | Agresivo, lento | Cuevas y ruinas, noche | hueso (nuevo), hierro oxidado | 2 |
| Ghoul | Agresivo y rápido; teme la luz | Aldea abandonada y cementerios, noche cerrada | tela vieja, hueso | 3 |
| Araña gigante | Emboscada desde el techo o telas | Cuevas, bosque denso de noche | seda (nuevo, cuerda y tela), veneno | 3 |
| Murciélagos | Molestan en bandada | Cuevas; salen al atardecer | guano (compost), ala | 1 |
| Armadura maldita | Guardián quieto hasta que entras | Ruinas y mazmorras | lingote_hierro, pieza de armadura rara | 4 |

**Encaje acogedor:** el más tenso. Da un motivo fuerte para antorchas, paredes y armas, pero puede romper la calma y exige noche, iluminación y combate bien resueltos. Si se elige, limitarlo a cuevas y ruinas voluntarias.

## D. Fauna mutada / corrupción

![D](png/direccion_d.png)

**Tono:** una plaga violeta avanza por el mapa y el jugador la contiene y limpia.

| Enemigo | Conducta | Aparición | Botín | Nivel |
|---|---|---|---|---|
| Lobo corrupto | Agresivo en manada | Zonas corruptas, noche | piel, cristal corrupto (nuevo) | 3 |
| Jabalí espino | Embiste y daña al golpearlo de cerca | Borde de la corrupción | espina (flechas), carne no comestible | 3 |
| Escarabajo de cristal | Neutral, blindado | Cuevas tocadas por la plaga | cuarzo, caparazón (nuevo) | 2 |
| Masa de plaga | Lenta; contamina el suelo a su paso | Alrededor del árbol corrupto | cristal, compost tras purificar | 3 |
| Árbol corrupto | Fijo; genera la mancha y ataca cerca | Evento de mundo; uno por región | núcleo (nuevo), semilla sana al purificar | 5 |

**Encaje acogedor:** bueno si el objetivo es restaurar (purificar devuelve suelo y árboles) y la expansión es lenta, solo avanza jugando y nunca destruye construcciones. Da la meta a largo plazo más clara, pero es la que más sistemas nuevos pide (propagación, purificación, variantes de terreno).

## Comparación y recomendación

| | A | B | C | D |
|---|---|---|---|---|
| Calma del juego | Alta | Muy alta | Baja | Media |
| Coste de implementación | Bajo | Medio | Medio-alto | Alto |
| Meta a largo plazo | Poca | Media | Media | Fuerte |
| Aprovecha la economía actual | Mucho | Bastante | Medio | Medio |

**Recomendación:** empezar con **B como identidad, apoyada en lo básico de A** (lobo, jabalí, avispones): es acogedor, da un enemigo por bioma y los limos son el primer combate más barato. Guardar **D como evento de temporada o acto dos**, y usar **C solo en cuevas y ruinas** (murciélagos, araña, esqueleto) cuando exista la noche.

Si se prefiere un juego sin fantasía, elegir A sola; si se quiere una historia con objetivo final, D.

## Límites de estos bocetos

- Avispones, víbora y murciélagos están ampliados para que se lean; a escala estricta medirían 1-3 px.
- Los humanoides salen del arquetipo `persona` con piezas añadidas; habrá que afinar siluetas (sobre todo esqueleto, ghoul y bandido) en la dirección elegida.
- El halo del fuego fatuo se añade en la composición, no lo genera el motor.
