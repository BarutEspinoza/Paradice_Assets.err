# Mar abierto y buceo (propuesta v1, para decidir)

Maquetas 1920x1080 en `png/` (se regeneran con `gen_mockups.py`). Las cifras son puntos de partida para ajustar jugando. La fauna ya existe en el motor: arquetipo `fish`, 20 especies (ver `catalog/out_demo/animales/peces/`).

## 1. Cómo representar la profundidad

| | A. Capas (cambio de escena en el mismo sitio) | B. Gradiente continuo | C. Submapa por punto |
|---|---|---|---|
| Maqueta | `png/opcion_a_capas.png` | `png/opcion_b_gradiente.png` | `png/opcion_c_submapa.png` |
| Idea | Superficie y fondos comparten coordenadas; zambullirse cambia la capa visible, con tinte y cáusticas | Cuanto más lejos de la costa, más hondo: oscurece, niebla, rayos y fondo visible | Desde el bote entras en un nivel pequeño (pecio, cueva) |
| El jugador elige la profundidad | Sí (subir y bajar) | No, la fija el lugar | Solo al entrar |
| Sensación de mar abierto | Alta | Alta | Baja (parece un menú) |
| Contenido y coste | Medio: un mapa por capa, generado por semilla | Bajo: un mapa y sombreado | Bajo por punto, pero cada uno se diseña aparte |
| Riesgo | Desorientación al cambiar de capa | No hay «abajo»; algas y peces tapan al jugador | Cargas y repetición |

**Recomendación: A, usando el sombreado de B dentro de cada capa.** En vista 3/4 la altura en pantalla ya significa «norte», así que un eje vertical real no se lee. Las capas lo resuelven sin cambiar la cámara:

- Capa 0, superficie: nado, bote y sombras de peces (versión `look=sombra`, semitransparente).
- Capas 1 a 3: solo existen donde el fondo es suficientemente hondo; la orilla usa el degradado de B sin cambio de capa.
- Para orientarse: la sombra del bote se ve desde abajo, el minimapa marca su posición y las columnas de burbujas señalan dónde bajar.
- Transición de 0,4 s: ondas, fundido a azul y sonido de chapoteo.
- C queda reservada para interiores (cuevas y bodega de pecios), que son pocos y hechos a mano.

## 2. Equipo (progresión)

El aguante del juego (100) sigue gobernando el nado rápido; el **oxígeno** es una barra aparte que solo aparece bajo el agua.

| Nivel | Equipo | Permite | Oxígeno | Receta orientativa |
|---|---|---|---|---|
| 0 | Sin equipo | Nadar; chapuzón en capa 1 | 15 s | - |
| 1 | Snorkel | Ver el fondo desde la superficie; capa 1 | 30 s (recarga doble) | 2 resina, 4 fibra (caña hueca) |
| 2 | Máscara y aletas | Capa 1 cómoda, borde de capa 2; nado +35 % | 60 s | 3 vidrio, 4 cuero, 2 resina |
| 3 | Escafandra de bronce y manguera al bote, o campana | Capa 2 y pecios; la manguera limita a 12 casillas del bote | Ilimitado con bote y fuelle; 40 s si se corta | 10 lingote_bronce, 4 vidrio, 6 cuerda, 4 cuero |
| 4 | Farol estanco | Capa 3 y cuevas | Consume aceite: 5 min | 6 lingote_bronce, 3 vidrio, 2 aceite de pescado |

Mochila: bajo el agua la carga llena reduce el nado un 20 %; una red de recolección (6 cuerda) añade 6 huecos solo para botín marino.

## 3. Oxígeno

- Gasta 1 unidad por segundo; el nado rápido gasta el doble. En capa 2 gasta x1,25 y en capa 3 x1,5.
- A 25 % suena un aviso y la barra cambia a rojo. A 0 pierde 5 de salud por segundo.
- Se recupera en superficie (3 s), en bolsas de aire de cuevas, en la campana y junto a algas burbuja (arrecife y algas).
- Desmayo sin castigo duro: despiertas en el bote o en la playa y el botín queda en un saco en el fondo (coherente con el tono tranquilo del juego).

## 4. Capas, biomas y fauna

| Capa | Bioma | Profundidad | Fauna | Recursos | Peligro |
|---|---|---|---|---|---|
| 0 | Superficie | 0 m | sombras, medusas, tortuga, tiburón lejano | madera a la deriva, botellas con mapa | tormentas |
| 1 | Arrecife somero | 2-6 m | pez payaso, pez globo, raya, pulpo, cangrejo, langosta | arena, conchas, coral, ostras | medusas, pez globo, raya enterrada |
| 2 | Bosque de algas | 8-15 m | sardinas, caballa, calamar, tortuga | algas (cuerda, comida, abono), perlas | enredos (gasta aguante), corriente |
| 2 | Azul abierto | 10-25 m | atún, tiburón, bancos grandes | pesca grande | tiburón, sin dónde esconderse |
| 2-3 | Pecios | 12-30 m | pulpo, morena (futura) | cofres, hierro, monedas, planos | derrumbe, oxígeno |
| 3 | Cuevas | 15-30 m | langosta, medusa | cuarzo, cristal, bolsas de aire | oscuridad, perderse |
| 3 | Abismo | 30 m o más | criaturas luminosas (futuras) | perla negra, reliquias | frío; requiere nivel 4 |

Pesca: la caña atrapa las especies de la capa que hay debajo (la sombra indica tamaño). Agua dulce: trucha, carpa, perca, bagre, salmón, lucio y pez dorado.

## 5. Recursos y para qué sirven

| Recurso | Uso | ¿Reaparece? |
|---|---|---|
| concha | cal, botones, decoración | Sí, 10 min |
| coral | tinte, decoración; recogerlo de más empobrece el arrecife | Muy lento (1 día de juego) |
| arena | vidrio (ya en la economía) | No (excavada) |
| perla (ostra, 1 de 10) | comercio, mejora de farol | La ostra, 1 día; perla negra no |
| algas | cuerda, sopa, compost | Sí, 5 min |
| tesoro hundido | monedas, lingotes, planos únicos | No; una botella con mapa revela otro pecio |
| pescado, marisco | comida; aceite para el farol | Sí |

## 6. Barcos y balsas

Las recetas ya existen en el catálogo (`vehicle.raft`, `vehicle.boat`, `vehicle.canoe`, `vehicle.sailboat`, `vehicle.ship`).

| Embarcación | Velocidad | Carga | Uso | Coste orientativo |
|---|---|---|---|---|
| Balsa | baja | 6 | orillas y arrecife | 20 tronco, 8 cuerda |
| Canoa | media | 4 | ríos y costa | 24 tablones, 2 resina |
| Bote de remos | media | 12 | ancla y manguera de la escafandra | 40 tablones, 12 clavos, 6 resina |
| Velero | alta, según viento | 30 | islas lejanas y mar abierto | 120 tablones, 20 tela, 20 cuerda, 30 clavos |

Sin ancla el bote deriva con la corriente. Una tormenta vuelca la balsa (no el velero).

## 7. Peligros

Medusa (daño leve y frena), raya (picadura si la pisas), pez globo (no comerlo sin cocinar en cocina mejorada), tiburón pequeño (ronda, embiste si hay pescado crudo encima; un golpe de arpón lo ahuyenta), corrientes, algas, frío del abismo, tormentas. En modo tranquilo los depredadores solo ahuyentan.

## 8. Cambios al generador de mundo (solo texto)

- **Máscara oceánica** con ruido de baja frecuencia: entre el 25 y el 35 % de un mundo nuevo es mar, en masas continuas de al menos 120x120 casillas (hoy 1 casilla = 1 m, por confirmar).
- **Nivel de fondo** por casilla (0 a 3) = distancia a la costa suavizada más ruido: 0-4 casillas, vadeable; 5-20, arrecife o arenal; 21-50, algas o azul; más de 50, azul profundo con fosas.
- **Costas** variadas: playas anchas en bahías, acantilados en cabos, desembocaduras de ríos (agua salobre con carpa y salmón).
- **Islas**: 1 por cada 150x150 casillas de mar; islotes (8-15), islas con palmeras y arena (25-60) y una o dos grandes con recursos propios, separadas al menos 40 casillas para que el bote tenga sentido.
- **Puntos de interés** por semilla: pecios (1 por cada 200x200, lejos de la costa), cuevas en acantilados sumergidos, bancos de ostras en arrecifes.
- El inicio queda en tierra, con costa a 1-2 minutos a pie.
- Mundos ya creados: no se regeneran las casillas exploradas; el océano aparece solo en terreno nuevo, para no destruir lo construido.

## 9. Orden sugerido

1. Capa 0 y 1, snorkel, balsa y pesca.
2. Máscara y aletas, perlas y coral, bote.
3. Capa 2, pecios, escafandra.
4. Cuevas, abismo, farol, velero e islas lejanas.

## Decisiones que faltan

1. ¿Opción A (recomendada), B o C?
2. ¿Ahogarse castiga (pierde botín) o solo devuelve a la superficie?
3. ¿Los depredadores hacen daño o solo estorban?
