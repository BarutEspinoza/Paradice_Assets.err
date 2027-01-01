# Rendimiento y resistencia (etapa 10, carril 10-D)
© 2026 Byleem Codex.

## Cómo se mide
- Larga: `godot --headless --path . -s tools/soak.gd -- --minutos=120 --puerto=18210 --salida=soak.csv`
- Corta, con umbrales (unos 2 min): `godot --headless --path . -s tests/test_resistencia.gd`
- Anfitrión y 3 invitados por ENet en localhost, **los cuatro en un solo proceso**, con la revisión antitrampas
  encendida. Cada minuto se para a los jugadores 2,5 s y se compara cada invitado con el anfitrión.
- Sin GPU: **el coste de dibujo no está medido**. Máquina de 4 núcleos compartida con otras pruebas.

## Corrida larga: 120,1 minutos reales, 121 muestras
Hecho: 1823 talas, 1246 estaciones y 3865 bloques colocados (casi todos desmontados), 6018 golpes a 1581 enemigos,
436 comidas, 16 noches saltadas, 124 traslados, 12 reentradas de invitados y 3 viajes acelerados en barco.

| Medida | Resultado | Presupuesto |
|---|---|---|
| Diferencias anfitrión/invitado (terreno, suelo, inventario, posición, vida, reloj, enemigos, animales, NPC, sacos) | 0 en las 121 muestras | 0 |
| Correcciones antitrampas a jugadores limpios | 0 | 0 |
| Memoria del motor, los 4 juntos | 1,30 a 1,54 GB; estable desde el minuto 30, sin subir con las horas | menos de 1 GB por equipo |
| RSS del proceso, los 4 juntos | 1,47 GB al empezar, 2,1 GB al minuto 55, 2,14 GB al minuto 120 (meseta) | igual |
| Nodos huérfanos / recursos | 0 / 169-170 | sin fugas |
| Nodos (mediana, minutos 2-15 y 106-120) | 20 724 y 19 723 | sin fugas |
| Paso de física p99 | 1,9 a 8,0 ms | 16,6 ms |
| `_process` de los 4 juntos, mediana de p50 / p99 | 40-45 / 70-76 ms (peor fotograma 303 ms, al cargar) | 16,6 ms por equipo |
| `World._process` del anfitrión, p50 / p99 | unos 9 / 15 ms (p99 peor: 57 ms) | ver límites |
| Red enviada por el anfitrión a cada invitado | 13 a 26 kB/s | menos de 50 kB/s |

La subida de RSS de la primera hora es compatible con cachés con tope que se van llenando (recursos vistos, celdas
de generación, zonas de hielo) y con el mundo que se va modificando; después queda plana.

## Fallos encontrados y arreglados
| Fallo | Antes | Después |
|---|---|---|
| Quien se acostaba a más de 2 m de la cama (se usa desde 3,5 m) salía de ella al instante y la noche no pasaba (`rest.gd`) | 3 camas puestas, 0 acostados | acostado desde 3 m sigue en la cama |
| La réplica de animales superaba el paquete de red (`animals/director.gd`, y mismo formato en enemigos): trozos que, si se pierde uno, se pierde la foto entera | avisos de ENet de 1450-1491 bytes | tandas de 8; 0 avisos en 2 h |
| Materiales de acantilado del mundo anterior retenidos en cada reentrada (`estilo.gd`, visto en el código, no medido) | se acumulaban | se sueltan al arrancar el mundo |

## Lo que no queda demostrado
- Los 4 jugadores son guiones: 0 muertes en toda la corrida, así que morir y recoger el saco no se ejercitó.
- No se ejercitaron jefes, asaltos, globos ni dirigibles, monturas, buceo, minería, ruinas, comercio ni incendios
  provocados. No hubo ningún NPC en las 121 muestras ni ningún saco: el «0 diferencias» de esas dos filas no
  demuestra nada.
- Solo 3 viajes acelerados en la larga (el juego los niega con enemigos cerca). La herramienta ya los aleja; una
  corrida aparte de 6 min con el barco cada 55 s hizo al menos 5, sin diferencias.
- Enemigos y animales se comparan por identidad, no por posición; posiciones de jugadores con 1,5 m de margen.
- Memoria y fotograma de **un** equipo real (Windows, con GPU) sin medir: aquí van 4 en un proceso y sin dibujar.
  La media de `_process` repartida entre 4 ronda 11 ms, pero no sustituye esa medida.
- El coste de la IA por separado no sale de esta prueba (`World._process` incluye también dibujo de sprites).
- Red real (latencia, pérdida, internet) no simulada: todo es localhost.
