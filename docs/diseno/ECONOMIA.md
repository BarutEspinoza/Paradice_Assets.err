# Economía de Paradice (propuesta de equilibrio v1)

Valores de partida para ajustar jugando. Datos: `recetas.json` (168 recetas), `sim_economia.py` (simulación y tablas de edificios), `mapa_fabricacion.png` (árbol visual), `escala_fauna.md`.
Parte de lo que ya existe en `sandbox/scripts` (rama wip-fisica: golpes por nivel, reaparición, edificios automáticos) y de los bocetos UX aprobados (mochilas, pico de piedra, aserradero 120→240 y mina 240→480).

## 1. Recursos

| Recurso (id) | De dónde sale | Por acción | ¿Reaparece? | Pila |
|---|---|---|---|---|
| tronco | Árboles (hacha o mano) | 4-6 | **No** (replantar) | 99 |
| resina | Árboles (30 %), sangrado del árbol, aserradero | 1 | El árbol no; el aserradero sí | 99 |
| semilla_arbol (bellota, piña, sámara) | Árboles (1 de media), aserradero | 0-2 | Con el árbol replantado | 99 |
| palos | De tablones; ramas sueltas del suelo (sugerido) | 1-2 | Sí, 3 min | 99 |
| fibra | Hierbas y arbustos | 3 | Sí, 2 min | 99 |
| bayas | Arbustos, huerto | 2-4 | Sí, 2 min | 20 |
| piedra | Piedras sueltas (1) y rocas grandes (2-4) | 1-4 | Sueltas sí (5 min); **rocas grandes no** | 99 |
| mineral_hierro / cobre / estaño | Vetas (pico de piedra o mejor), mina | 2-4 | **No** | 99 |
| mineral_oro / cuarzo | Vetas raras (montaña), mina N3-N5 | 1-2 | **No** | 99 |
| carbon | Horno (2 troncos → 2), mina | 2 | Producible | 99 |
| tierra / arena / grava / arcilla | Pala (tabla 1.1) | 2 | No (el terreno queda excavado) | 99 |
| sal | Salinas de playa (pala) o hervir agua de mar | 1-2 | Salina no; agua de mar sí | 99 |
| musgo, insecto, caracol | Desplantador sobre piedras y troncos | 1-2 | Musgo 10 min; fauna 5 min | 99 |
| lombriz | Desplantador, o 15 % al cavar tierra | 1 | 5 min | 99 |
| flor | Desplantador (se trasplanta) | 1 | Sí, 10 min | 20 |
| semilla_cultivo | Hierbas silvestres, huerto | 1 | Sí | 99 |
| trigo, verdura | Silvestres (poco), huerto | 1-3 | Sí en huerto | 50 |
| piel, carne_cruda | Caza (ciervo, jabalí, conejo), corral | 1-4 | Los animales reaparecen (10 min) | 20 |
| pluma | Aves, gallinas, nidos | 1-2 | Sí | 99 |
| pescado | Caña | 1 | Sí | 20 |
| leche, huevo, lana | Corral | 1-2 | Producible | 20 |
| miel, cera | Colmenar | 1 | Producible | 20 |
| cubo_agua / cubo_agua_mar | Cubo en agua dulce o mar | 1 | Sí | 1 |

Procesados (tablones, cuerda, lingotes, vidrio, ladrillo, teja, tela, cuero...): pila 99. Comida cocinada 20. Flechas 99. Herramientas, armas, armaduras y mochilas: 1. Piezas de construcción y muebles: 50.

**Reaparición.** Árboles, rocas grandes y vetas no vuelven (hoy el código los hace crecer a los 240-420 s: hay que quitarlo para esos). El suministro a largo plazo sale del vivero, la mina y la replantación (árbol adulto en 20 min; con compost 12 min). La densidad actual (4,5 % de casillas con árbol) deja unos 1 400 árboles a 100 m del inicio, así que no se agota pronto.

### 1.1 Pala de excavar y desplantador

Pala: cambia niveles de terreno. Golpes por casilla y nivel: madera 4, piedra 3, hierro 2; con la mano no se puede. Límite: 3 niveles bajo el original, nunca bajo el nivel del agua (se inunda). La tierra extraída se puede volver a colocar para subir terreno.

| Bioma / profundidad | Nivel 1 | Nivel 2 | Nivel 3 |
|---|---|---|---|
| Bosque | tierra (lombriz 15 %) | tierra 50 %, arcilla 30 %, grava 20 % | grava 40 %, piedra 50 %, veta 10 % |
| Playa / orillas | arena (sal 5 %) | arena 60 %, arcilla 40 % | grava, piedra |
| Nieve | tierra helada (pala de piedra+) | grava | piedra, cuarzo 3 % |

Desplantador (pala de jardinero): raspa musgo, recoge insectos, caracoles y lombrices, trasplanta flores y plantones sin romperlos. El de hierro da +1 musgo y 2x insectos.

| Material | Usos |
|---|---|
| Musgo | Compost, vendaje, tónico curativo, tinte verde; decoración y aislante de techos (idea futura) |
| Insectos | Pienso de gallinas, tinte rojo, tónico de aguante, cebo (idea) |
| Lombrices | Cebo de pesca, compost |
| Caracoles | Comida (con sal) |
| Flores y plantones | Macetas, colmenar (+25 % con flores cerca), replantar |

### 1.2 Cadenas de transformación

- tronco → tablones → palos, muebles; tronco → carbón (horno)
- arena → vidrio (horno) → ventana, farol, frascos de tónico
- arcilla → ladrillo, teja, vasija (horno)
- piedra → cal (horno) → argamasa con arena y grava → paredes, suelos, bebedero
- grava → camino, argamasa
- mineral → lingote (fundición); 3 cobre + 1 estaño → 4 bronce; hierro → clavos (yunque)
- fibra → cuerda, tela (telar), forraje; piel + sal + resina → cuero (curtidor)

## 2. Herramientas, armas y armadura

### 2.1 Golpes para romper (igual que `tool_tiers.gd`, más la pala)

| Recurso | Mano | Madera | Piedra | Hierro ("metal") |
|---|---|---|---|---|
| Árbol | 14 | 11 | 8 | 4 |
| Roca | 14 | 11 | 8 | 4 |
| Veta de mineral | no | no | 10 | 5 |
| Arbusto / hierba | 1 | 1 | 1 | 1 |
| Casilla de terreno (pala) | no | 4 | 3 | 2 |

Velocidad de golpe 0,6 s. Árbol: mano 8,4 s, hierro 2,4 s.

| Nivel | Durabilidad (golpes) | Daño en combate (hacha / pico) |
|---|---|---|
| Mano | - | 5 |
| Madera | 40 | 8 / 7 |
| Piedra | 90 | 12 / 10 |
| Hierro | 300 | 18 / 15 |

El boceto aprobado muestra durabilidad 60 para el pico de piedra; la simulación rompía demasiados picos contra mineral y se sube a 90 (decisión pendiente). Reparar en mesa o yunque: 30 % del coste (idea).

| Arma | Daño | Durabilidad | Nota |
|---|---|---|---|
| Garrote | 9 | 40 | Inicio |
| Lanza de piedra | 16 | 60 | Alcance 2 m; necesaria para cazar |
| Arco (flechas) | 14 | 80 | A distancia |
| Espada de bronce | 22 | 200 | |
| Espada de hierro | 30 | 350 | |

### 2.2 Armadura (reducción de daño; el conjunto suma)

| Pieza | Cuero | Bronce | Hierro |
|---|---|---|---|
| Cabeza | 5 % | 9 % | 13 % |
| Torso | 10 % | 17 % | 24 % |
| Piernas | 7 % | 12 % | 16 % |
| **Conjunto** | **22 %** | **38 %** | **53 %** |
| Durabilidad (golpes recibidos) | 80 | 180 | 300 |

Escudo de madera: bloquea 50 % del golpe; reforzado de hierro: 75 %. El hierro pesa: -5 % de velocidad con el conjunto completo (idea).

### 2.3 Mochilas

9 huecos base + 3 de barra rápida = 12. Básica +3 (15), intermedia +6 (18), viajero +9 (21). Cada una se fabrica a partir de la anterior.

## 3. Edificios de producción (niveles 1-5)

El nivel 1 se construye con su receta; los siguientes se pagan sobre el mismo edificio. Con el almacén lleno se detiene (aviso "¡LLENO!"). Aserradero y mina necesitan un buey o vaca (se capturan con lazo, unos 6 min) y 20 forrajes por hora cada uno; sin forraje se paran, el animal no muere. El forraje enriquecido dura el doble (la simulación no lo usa).

El "tiro" de la mina es el ciclo: N1 = 1 piedra cada 20 s y 5 % de mineral de hierro por ciclo (0,5 cada 10 ciclos, como en el ejemplo pedido). Subir de nivel mejora velocidad, almacén y probabilidad rara. El aserradero es un vivero de 6 × 6 m (ocupa 36 casillas); los demás, 2 × 2 a 4 × 4.

### Aserradero (principal: tronco; insumo: forraje 20/h (1 buey o vaca))

| Nivel | Coste de la mejora | Ciclo (s) | Sale | Principal/h | Secundarios (prob. por ciclo) | Almacén |
|---|---|---|---|---|---|---|
| 1 | receta `aserradero`: 30 tablones, 20 piedra, 6 cuerda, 12 semilla_arbol | 15 | 1 | 240 | resina 5 %, semilla_arbol 8 % | 120 |
| 2 | 30 tablones, 8 lingote_hierro, 4 cuerda | 10 | 1 | 360 | resina 7 %, semilla_arbol 10 % | 240 |
| 3 | 60 tablones, 40 piedra, 14 lingote_hierro, 16 clavos | 8 | 1 | 450 | resina 10 %, semilla_arbol 12 % | 360 |
| 4 | 100 tablones, 40 ladrillo, 20 lingote_hierro, 32 clavos | 6 | 1 | 600 | resina 13 %, semilla_arbol 14 % | 480 |
| 5 | 160 tablones, 80 ladrillo, 30 lingote_hierro, 12 lingote_bronce, 2 lingote_oro | 5 | 1 | 720 | resina 16 %, semilla_arbol 16 % | 600 |

### Mina (principal: piedra; insumo: forraje 20/h; carbón opcional (funde solo: 2 mineral + 2 carbón = 1 lingote))

| Nivel | Coste de la mejora | Ciclo (s) | Sale | Principal/h | Secundarios (prob. por ciclo) | Almacén |
|---|---|---|---|---|---|---|
| 1 | receta `mina`: 40 tablones, 30 piedra, 6 cuerda | 20 | 1 | 180 | carbon 10 %, mineral_hierro 5 % | 240 |
| 2 | 20 tablones, 60 piedra, 6 lingote_hierro | 15 | 1 | 240 | carbon 12 %, mineral_hierro 7 %, mineral_cobre 6 %, mineral_estano 3 % | 480 |
| 3 | 50 tablones, 120 piedra, 14 lingote_hierro, 8 cuerda | 12 | 1 | 300 | carbon 14 %, mineral_hierro 9 %, mineral_cobre 7 %, mineral_estano 4 %, cuarzo 2 % | 720 |
| 4 | 80 tablones, 60 ladrillo, 24 lingote_hierro, 8 lingote_bronce | 10 | 1 | 360 | carbon 16 %, mineral_hierro 11 %, mineral_cobre 8 %, mineral_estano 5 %, cuarzo 3 %, mineral_oro 1 % | 960 |
| 5 | 120 tablones, 100 ladrillo, 32 lingote_hierro, 2 lingote_oro | 8 | 1 | 450 | carbon 18 %, mineral_hierro 14 %, mineral_cobre 10 %, mineral_estano 6 %, cuarzo 4 %, mineral_oro 2 % | 1200 |

### Huerto (principal: trigo; insumo: riego (cubo o pozo); compost opcional +50 % velocidad. Se elige cultivo: trigo, verdura o bayas)

| Nivel | Coste de la mejora | Ciclo (s) | Sale | Principal/h | Secundarios (prob. por ciclo) | Almacén |
|---|---|---|---|---|---|---|
| 1 | receta `huerto`: 12 tablones, 10 tierra, 4 semilla_cultivo | 60 | 1 | 60 | semilla_cultivo 15 %, fibra 50 % | 30 |
| 2 | 20 tablones, 10 piedra, 6 compost | 45 | 1 | 80 | semilla_cultivo 18 %, fibra 60 % | 60 |
| 3 | 40 tablones, 30 piedra, 12 compost, 2 vasija | 40 | 2 | 180 | semilla_cultivo 20 %, fibra 80 % | 90 |
| 4 | 60 tablones, 20 ladrillo, 20 compost, 16 clavos | 35 | 2 | 206 | semilla_cultivo 22 %, fibra 100 % | 140 |
| 5 | 80 tablones, 40 ladrillo, 30 compost, 8 lingote_bronce | 30 | 3 | 360 | semilla_cultivo 25 %, fibra 120 % | 200 |

### Corral (principal: huevo; insumo: forraje o pienso 10/h por animal. Con vaca/cabra da leche; con oveja, lana)

| Nivel | Coste de la mejora | Ciclo (s) | Sale | Principal/h | Secundarios (prob. por ciclo) | Almacén |
|---|---|---|---|---|---|---|
| 1 | receta `corral`: 24 tablones, 4 cuerda, 6 forraje | 120 | 1 | 30 | pluma 30 % | 12 |
| 2 | 30 tablones, 6 cuerda, 10 forraje | 100 | 1 | 36 | pluma 40 % | 24 |
| 3 | 50 tablones, 30 piedra, 16 clavos | 90 | 2 | 80 | pluma 50 %, piel 3 % | 36 |
| 4 | 70 tablones, 30 ladrillo, 24 clavos | 75 | 2 | 96 | pluma 60 %, piel 5 % | 60 |
| 5 | 100 tablones, 60 ladrillo, 10 lingote_hierro | 60 | 3 | 180 | pluma 70 %, piel 8 % | 90 |

### Colmenar (principal: miel; insumo: ninguno (flores cerca: +25 %))

| Nivel | Coste de la mejora | Ciclo (s) | Sale | Principal/h | Secundarios (prob. por ciclo) | Almacén |
|---|---|---|---|---|---|---|
| 1 | receta `colmenar`: 14 tablones, 2 resina, 6 fibra | 180 | 1 | 20 | cera 30 % | 6 |
| 2 | 16 tablones, 3 resina | 150 | 1 | 24 | cera 35 % | 12 |
| 3 | 30 tablones, 6 resina, 2 tela | 120 | 1 | 30 | cera 40 % | 18 |
| 4 | 45 tablones, 10 resina, 16 clavos | 100 | 1 | 36 | cera 45 % | 24 |
| 5 | 60 tablones, 14 resina, 4 lingote_bronce | 90 | 2 | 80 | cera 50 % | 36 |

## 4. Supervivencia y comida

- **Hambre** 0-100: baja 2,5 por minuto (vacía en 40 min). Con menos de 25, el aguante se recupera a la mitad (`stamina_regen_mult` ya existe). En 0: -1 de salud cada 5 s, sin bajar de 10 (juego tranquilo).
- **Aguante** 100: como en el código (esprint 10/s, regenera 22/s).
- **Salud** 100: se regenera 1 cada 3 s si el hambre es mayor de 60.

| Comida | Hambre | Extra |
|---|---|---|
| Bayas | 5 | |
| Carne cruda / pescado crudo | 8 | 25 % de perder 10 de salud |
| Huevo crudo | 6 | |
| Carne asada | 25 | |
| Pescado asado | 20 | |
| Pan | 22 | |
| Tortilla | 28 | |
| Carne curada | 30 | no caduca (si se añade caducidad) |
| Queso | 30 | |
| Caracoles guisados | 25 | |
| Mermelada | 20 | aguante +25 % durante 5 min |
| Guiso de verduras | 50 | salud +15 |
| Pastel de miel | 40 | aguante +50 % durante 5 min |
| Vendaje de musgo | 0 | salud +20 |
| Tónico curativo | 0 | salud +50 |
| Tónico de aguante | 0 | aguante gratis durante 2 min |

## 5. Camino de progreso

**Primeros 10 minutos.** Talar a mano, tablones, herramientas de madera (1 min), mesa y fogata (2 min), hacha y pico de piedra (5 min), cofre, lanza, pala y mochila básica (8 min).

**Primera hora.** Cabaña de madera (20 min), horno y antorchas (23), huerto, cocina y pan (34), fundición y primer lingote (41), yunque (46), herramientas de hierro (58).

**Primeras 5 horas.** Casa de piedra (1 h 30), mochila intermedia (1 h 50), buey y vivero (2 h 5), mina (2 h 10), armas de hierro (2 h 30), armadura de hierro (3 h 5), mochila de viajero (3 h 20), casa de ladrillo (4 h), vivero y mina N3 (4 h 25). N5 y lámparas de cuarzo: unas 7 h 10.

## 5.1 Construcción por bloques

Piezas: suelo, muro, murete, poste, puerta, ventana, tejado (paja, tejas de barro, tablillas, pizarra), escalera y cerca. Materiales: tablones, troncos, piedra cortada (mesa de cantero), ladrillo (horno), adobe (arcilla + fibra + agua, sin estación) y vidrio (horno, ventanas y ventanal). En `recetas.json` llevan los campos `pieza` y `material`. Se conservan los ids anteriores (`pared_madera` = muro de tablas, `pared_piedra`, `pared_ladrillo`, `valla` = cerca de madera).

- Casa de referencia: planta 4×4, 16 suelos, 36 bloques de muro (la puerta ocupa 2), 20 de tejado.
- Cabaña de madera: en torno al minuto 20 desde el inicio (con cama); unos 11 min de trabajo.
- Piedra: media partida. La mesa de cantero pide 2 lingotes de hierro, a propósito.
- Ladrillo: tarde (horno, argamasa, tejas y vidrio).
- La pizarra se corta de piedra normal en la mesa de cantero (no hay materia prima nueva).
- Cambian frente a v1: muro de tablas 2 tablones (antes 4), muro de piedra sin argamasa, muro de ladrillo 3 ladrillos (antes 6), suelo de tablas 1 tablón, tejado de paja 4 fibra + 1 tablón, tejado de teja 2 tejas + 1 tablón.

`economia_revision.html` (generada con `python3 gen_revision.py`) es la página para revisar todo esto.

## 6. Resultado de la simulación

`python3 sim_economia.py` (jugador medio, valores esperados sin azar; los tiempos incluyen un 35 % extra por explorar y ordenar, y 3 s por cada pieza colocada):

```
Recetas: 168; fallos de integridad: 0

Hito                                                              min  tramo   objetivo  estado
Hacha y pico de madera                                            0.6    0.6      0.5-3  ok
Mesa de trabajo y fogata                                          1.7    1.2      1.5-6  ok
Hacha y pico de piedra                                            4.9    3.2       3-10  ok
Cofre y lanza                                                     5.8    0.9       5-15  ok
Pala, desplantador y mochila básica                               8.3    2.5       8-20  ok
Primera casa de madera 4x4 y cama                                19.6   11.3      15-20  ok
Horno y antorchas                                                22.7    3.0      15-35  ok
Huerto, cocina y primer pan                                      33.6   11.0      25-50  ok
Fundición y primer lingote de hierro                             41.4    7.8      30-65  ok
Yunque                                                           46.0    4.6      35-75  ok
Hacha, pico y pala de hierro                                     58.1   12.0     45-100  ok
Casa de piedra 4x4                                               91.0   33.0     55-110  ok
Telar, curtidor y mochila intermedia                            107.4   16.4     60-130  ok
Buey y aserradero-vivero N1                                     123.5   16.1     75-150  ok
Mina N1 y corral                                                130.8    7.3     85-170  ok
Espada y escudo de hierro, armadura de cuero                    148.9   18.1     95-190  ok
Aserradero N2 y mina N2                                         159.2   10.4    110-220  ok
Armadura de hierro completa                                     184.8   25.6    130-250  ok
Mochila de viajero                                              201.0   16.2    150-270  ok
Casa de ladrillo 4x4                                            241.1   40.1    170-290  ok
Aserradero N3 y mina N3                                         267.0   26.0    200-330  ok
Largo plazo: aserradero y mina N5                               431.9  164.9    330-900  ok

Herramientas rotas y rehechas: {'pico_madera': 3, 'pico_piedra': 9, 'hacha_piedra': 1, 'hacha_madera': 1, 'pico_hierro': 2, 'pala_hierro': 1}
Dónde se va el tiempo (min): fabricar 158, mineral_hierro 73, arcilla 36, piedra 35, recoger producción 30, mineral_oro 24, fibra 20, piel 19

Casas 4x4 (min)          recolectar  fabricar  colocar  total
  madera                        4.0       3.1      3.5   10.6
  troncos                       1.9       3.5      3.5    9.0
  adobe                        12.2       5.4      3.5   21.1
  piedra                       18.9      10.5      3.5   33.0
  ladrillo                     15.5      18.0      3.5   37.0

Sensibilidad (min)       experto x0.75   medio x1   tranquilo x1.6
  Hacha y pico de piedra                      4          5            7
  Fundición y primer lingote de hierro       34         41           57
  Buey y aserradero-vivero N1               104        123          169
  Armadura de hierro completa               157        185          250
  Aserradero N3 y mina N3                   230        267          356
  Largo plazo: aserradero y mina N5         375        432          569
```

**Límites del modelo.** No simula hambre, combate, muerte, noche, ni distancias reales entre biomas; el jugador sigue la lista de hitos sin desviarse, así que una partida real será bastante más larga (la columna "tranquilo" es una referencia). "fabricar" incluye esperar la mitad del tiempo de horno, fundición, cocina y curtidor. Hay que validarlo jugando.

## 7. Cambios respecto al código actual

- `madera` → `tronco`; `metal` → `lingote_hierro` (o `mineral_hierro` al picar): convertir los inventarios guardados.
- `hacha` y `pico` actuales → `hacha_piedra` y `pico_piedra`.
- Producción actual por segundo (aserradero 0,25; cantera 0,18; huerto 0,12, multiplicada por nivel; aserradero = 15/min) → tablas de la sección 3 (bastante más lenta: el jugador activo sigue siendo la fuente principal al principio).
- `upgrade_cost()` (fórmula 0,8 × 1,7^nivel) → costes por nivel de la sección 3.
- `regrow` de árbol, roca y veta → sin reaparición; añadir piedras y ramas sueltas que sí reaparecen.
