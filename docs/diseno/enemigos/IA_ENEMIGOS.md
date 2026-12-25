# IA de enemigos: que jueguen casi como una persona

Boceto de diseño. No hay nada integrado en el juego. Los enemigos y sus dibujos siguen como están en `ENEMIGOS.md`; aquí solo se describe cómo piensan. Se puede ver en acción en `simulador_ia.html` (capturas en `png/ia_*.png`). Todos los números son propuestas para ajustar jugando.

La idea central: un enemigo listo no es el que pega más ni el que lo sabe todo, sino el que **solo sabe lo que ha percibido** y decide bien con eso.

## 0. Lo que el juego tiene hoy y lo que falta

| Dato del sandbox | Hoy |
|---|---|
| Andar / correr / nadar | 4,2 / 6,8 / 1,6 m/s; con vida < 30 cojea a 1,2 |
| Vida, aguante | 100 / 100; recupera 22/s tras 1 s |
| Rodar | 2,75 m en unos 0,67 s, cuesta 20 |
| Golpe normal / fuerte | impacta a los 0,22 s / 0,4 s; el fuerte cuesta 25 |
| Nadando | no se puede atacar |

Antes de que la IA tenga sentido hacen falta tres cambios en el combate:

1. **Rodar no protege todavía**: el daño se resta igual. Propuesta: invulnerable los primeros 0,35 s.
2. **El escudo no reduce daño en el código** (`ECONOMIA.md` propone 50 % madera, 75 % hierro).
3. **Bloquear no gasta aguante.** Propuesta: 18 por golpe parado; sin aguante, guardia rota. Sin esto no existe "esperar a que gaste aguante".

## 1. Arquitectura

Cuatro capas, todas en el anfitrión, en GDScript y sin librerías:

| Capa | Qué hace | Frecuencia |
|---|---|---|
| Percepción | vista, oído, olfato; escribe en la pizarra | 10 Hz |
| Pizarra de grupo | lo que la manada cree sobre cada jugador | por evento |
| Utilidad | puntúa jugadores (presa) | 5 Hz |
| Táctica | árbol de prioridades; cada hoja es una receta corta de pasos (tipo HTN) | 5 Hz, escalonado |
| Acción | moverse, atacar, avisos de ataque | cada fotograma de física |

Árbol de prioridades (gana la primera rama que se cumple):

1. Vida < 40 % y queda comida: **retirarse a comer**.
2. Líder en apuros y sin haberlo hecho: **pedir refuerzos**.
3. Sin presa: patrullar. Presa no vista hace poco: **buscar** o **seguir el rastro**.
4. Presa refugiada: **acechar la puerta** (lobos) o **forzar la puerta** (bandidos).
5. Presa distraída y lejos: **emboscada** tras un árbol.
6. Con ficha de ataque: **castigar la esquiva**, **esperar que gaste aguante**, **acosar al herido** o atacar.
7. Sin ficha: **acorralar contra el agua**, **flanquear** o guardar distancia.

### 1.1 Percepción

- **Vista:** cono (lobo 120°, bandido 110°) de 9 a 11 m, más 2 m alrededor. Árboles, muros y puertas cerradas tapan (rayo contra la rejilla). De noche, alcance a la mitad salvo que la presa lleve antorcha.
- **Oído:** reutiliza los eventos de `audio.gd`, que ya tienen alcance en metros: `paso_*`, `golpe_madera`, `golpe_piedra`, `mineral_golpe`, `puerta_abrir`, `construir_colocar`, `espada_impacto`, `escudo_bloqueo`. El enemigo recibe una posición **con error** (crece con la distancia) y tras un muro oye al 60 %. Alcance de oído propuesto aparte del volumen: pasos 4 m, agacharse 1,5 m, talar 11 m, combate 8 m.
- **Olfato y huellas** (lobos): cada jugador deja un punto cada 0,5 s que dura 8 s. **El agua borra el rastro.**
- **Última posición conocida:** la certeza cae con el tiempo; a los 10 s se olvida. Van allí, miran alrededor y vuelven a patrullar. No hay omnisciencia.
- **Vida y aguante no se leen de las variables.** La vida se aprecia a ojo y en tramos (cojera, quejido). El aguante se **estima** contando lo que se vio hacer: rodar, parar golpes, atacar. Se puede engañar.

### 1.2 Pizarra

Una ficha por jugador: `pos, vel, visto_en, fuente (vista/oído/rastro), vida_aparente, aguante_supuesto, escudo, botín, curó_en, daño_hecho`. Un enemigo avisa a los demás solo si están al alcance de su voz (aullido 40 m, silbido 25 m) y tras su tiempo de reacción. Matar al vigía antes de que avise sirve de algo.

### 1.3 Elegir presa

```
puntos(jugador) = confianza × ( 1,4·poca_vida        (×1,35 si < 45 %)
                              + 0,5·poco_aguante
                              + 0,8·aislado          (compañero más cercano: 2 m → 0, 8 m → 1)
                              + 0,4·lleva_botín
                              + 0,6·rol              (se le vio curar 1; construye 0,6)
                              + 0,9·cercanía         (1 − distancia / 16 m)
                              + 0,5·daño_que_ha_hecho
                              + 0,6·me_ha_herido     (en los últimos 6 s)
                              + 0,3·ya_lo_atacan )
                + 0,18 si ya era mi presa            (evita cambiar a cada instante)

confianza = 1 si se vio hace < 1 s; baja hasta 0,1 a los 10 s
excluidos: caídos, recién reaparecidos y no percibidos
```

Cada especie cambia los pesos: lobo sube `aislado` y `poca_vida`; bandido sube `botín`; avispones usan casi solo `me_ha_herido` y `cercanía`.

### 1.4 Habilidades de jugador, por niveles

| Nivel | Habilidad | Regla | Contra |
|---|---|---|---|
| 1 Básico | Atacar y alejarse | tras golpear, retrocede 0,6 s | perseguir y golpear en la recuperación |
| 1 | Retirarse a comer o curarse y volver | vida < 40 %, máximo 2 veces | rematar o quitarle la comida |
| 1 | Huir o avisar a la manada | último superviviente huye a la guarida | interceptarlo |
| 1 | Usar el terreno | altura, pasos estrechos, orilla | elegir dónde pelear |
| 2 Grupo | Flanquear y pinza | huecos alrededor, por la espalda | espalda con espalda, muro |
| 2 | Fuego concentrado | peso `ya_lo_atacan` | cubrir al marcado |
| 2 | Pedir refuerzos | 1,6 s de aviso, interrumpible | golpear al que aúlla |
| 2 | Acorralar contra el agua | se ponen del lado de tierra | romper el cerco antes de mojarse |
| 2 | Emboscada | se esconde y sale a 3 m | escuchar, ir en grupo, antorcha |
| 3 Duelo | Provocar el bloqueo | amaga y espera a que baje el aguante | no malgastar escudo |
| 3 | Castigar la esquiva | entra en la recuperación del rodar | rodar tarde, no rodar por reflejo |
| 3 | Fintas y golpes retrasados | carga interrumpida o +0,22 s | esperar al impacto |
| 3 | Romper guardia | contra escudo: aviso doble, no bloqueable | rodar |
| 3 | Leer costumbres | con ≥ 4 esquivas vistas, apunta al lado habitual | variar el lado |
| 4 Astucia | Forzar puertas y romper bloques débiles | paja y madera sí; piedra y ladrillo no | construir mejor, defender la puerta |
| 4 | Evitar trampas | si vio a un aliado caer en ella, la rodea | trampas ocultas, cebo |
| 4 | Robar del cofre | coge y huye con lo robado encima | perseguirlo: lo suelta al caer |
| 4 | Adaptarse al equipo | arco: zigzag y cobertura; armadura de hierro: empujar y rodear | cambiar de equipo |

Cada especie tiene solo algunas. Un limo no finta; un bandido sí.

### 1.5 Juego limpio

- **Aviso antes de todo golpe:** postura y sonido, mínimo 0,45 s. Imbloqueable = color y sonido distintos.
- **Reacción humana:** 200 a 300 ms (ajustable hasta 600) para ver, oír y responder.
- **Fichas:** solo N atacan a la vez (2 por defecto, máximo 2 sobre la misma persona). El resto se coloca y amenaza.
- **Sin encadenar:** 0,8 s de respiro tras cada golpe recibido; la guardia rota dura 0,6 s.
- **Honor:** a un jugador caído no se le toca y la manada se aparta. Al reaparecer, 6 s en que se le ignora. Nada acampa la cama.
- **Abandono:** si la persecución pasa de 25 m de su territorio o 12 s sin contacto, lo dejan.
- **La casa iluminada sigue siendo segura** (regla de `ENEMIGOS.md`). Forzar puertas solo en **asaltos**: un evento anunciado, desactivable, fuera del modo tranquilo. Nunca con los jugadores desconectados.
- **Modo tranquilo:** solo pasivos y neutrales.

| Dificultad | Reacción | Fichas | Niveles de habilidad | Aprende |
|---|---|---|---|---|
| Tranquila | 450 ms | 1 | 1 | no |
| Normal | 300 ms | 2 | 1 a 3 | sí, despacio |
| Dura | 220 ms | 3 | 1 a 4 | sí |

La dificultad nunca sube vida o daño a escondidas.

### 1.6 Aprender entre encuentros

Se guarda con el mundo, unos pocos bytes por jugador:

```json
{"ia_memoria":{"Ana":{"esquiva":{"izq":6,"der":2},"tactica":{"castigar la esquiva":[3,5]}}}}
```

- Cada táctica: `[aciertos, intentos]`; se prefiere con `(aciertos+1)/(intentos+2)`, así ninguna llega a 0 % ni a 100 %.
- **Olvido:** al empezar cada sesión (y cada día de juego) todo se multiplica por 0,7.
- El jugador puede notarlo y engañarlos: rodar a la izquierda un rato y cambiar.

**Rivales con nombre** (opcional). Si un bandido o un alfa sobrevive a un combate en el que derribó a alguien, gana un apodo, una marca visible (parche, cicatriz, capa) y **un** recuerdo concreto: "me quemaste", "me ganaste con lanza". La próxima vez lo dice con un gesto y trae una respuesta (mantas húmedas, escudo). Vuelve como mucho una vez cada varios días, no sube sin límite, y puede acabar en tregua si se le perdona: de rival a comerciante.

## 2. Tres diseños con los enemigos ya aprobados

### 2.1 Manada de lobos (dirección A)

| | Lobo | Alfa |
|---|---|---|
| Vida / daño | 45 / 11 | 75 / 15 |
| Velocidad (jugador corriendo: 6,8) | 5,3 | 5,0 |
| Aviso / recuperación | 0,5 s / 0,6 s | 0,6 s / 0,6 s |

- **Habilidades:** flanquear, acosar al herido, rastrear, amagar, acorralar en la orilla, aullar (solo el alfa, una o dos veces).
- **Decisiones:** presa aislada o herida; no entran al agua; no abren puertas; con fuego a menos de 3 m no atacan; si cae el alfa, el resto huye.
- **Contra:** ir juntos, antorcha, cruzar agua para perder el rastro, golpear al alfa mientras aúlla.
- **Avisos:** agacharse y gruñido antes de morder; hocico arriba y anillos al aullar; aullido lejano de respuesta cuando vienen refuerzos.

### 2.2 Cuadrilla de bandidos (dirección A)

| | Bandido | Jefa (variante con capa) |
|---|---|---|
| Vida / daño | 60 / 13 | 85 / 16 |
| Velocidad | 4,7 | 4,8 |
| Aviso / recuperación | 0,45 s / 0,55 s | 0,5 s / 0,55 s |

- **Habilidades:** romper guardia, fintas, emboscada, comer y volver, forzar puertas en asaltos, robar del cofre y escapar.
- **Decisiones:** presa con botín y sin escudo; contra escudo, rodear o romper guardia; con la mochila llena se van; si quedan menos de la mitad, huyen.
- **Contra:** puerta de piedra, cofre lejos de la entrada, perseguir al cargado.
- **Avisos:** silbido al coordinarse; "!" y voz antes de golpear; "!!" ámbar y pisotón si no se puede bloquear; golpes sordos en la puerta.

### 2.3 Enjambre de avispones (dirección A)

- Vida 30 (todo el enjambre), 3 de daño por picadura cada 0,8 s, 4,5 m/s.
- **Habilidades:** defender el nido, **dividirse en dos** para pinzar, marcar con feromona al que golpeó el nido (10 s), esperar fuera de la casa un rato.
- **Decisiones:** neutrales hasta talar o tocar el nido; presa = quien lo hizo; a más de 15 m del nido vuelven.
- **Contra:** agua (se quedan encima poco tiempo y se van), humo de fogata, alejarse.
- **Avisos:** zumbido que sube de tono antes de picar; la nube se compacta y enrojece.

## 3. Enemigo insignia: los Rastrojeros

Una cuadrilla de 3 recolectores rivales que juega **casi como vosotros**: tala, mina, monta un campamento, come, comercia o pelea. Usan el arquetipo `persona` ya existente, con ropa propia y un estandarte.

**Miembros** (vida 90, aguante 100, mismas velocidades, mismas reglas de rodar y bloquear que un jugador):

| Nombre | Equipo | Papel en combate |
|---|---|---|
| La Capataz | escudo y espada de bronce, daño 18 | decide, aguanta, rompe guardias |
| El Arquero | arco, daño 12, 8 flechas | distancia, cubre la retirada |
| La Zurcidora | cuchillo, vendas, daño 8 | cura, levanta caídos, carga el botín |

**Metas propias** (utilidad, una cada 30 s): reunir material, mejorar el campamento, comer y dormir, vender sobrantes, explorar una veta, defender lo suyo, recuperar lo perdido.

**Actitud hacia vosotros** (-100 a 100, empieza en 0):

| Actitud | Conducta | Sube o baja |
|---|---|---|
| > 40 | comercian, avisan de peligros, ayudan contra lobos | comerciar, curarles, devolver lo perdido |
| -20 a 40 | recelan; piden distancia | tiempo sin roces |
| -60 a -20 | disputan vetas y árboles, roban lo suelto | quitarles recursos |
| < -60 | emboscadas y asaltos anunciados | atacarles, saquear su campamento |

**Reglas de decisión en combate:** pelean solo si se ven con ventaja (suma de vida × número × equipo); si no, negocian o se retiran. El arquero dispara y la capataz cierra. Se cubren mientras uno come. Si cae uno, los otros intentan levantarlo (se puede aprovechar, o respetar y ganar actitud). Se rinden con vida < 20 %: perdonar sube actitud.

**No hacen trampas:** recogen del mismo mundo, con los mismos tiempos; no rompen construcciones de piedra; no vacían un cofre entero (máximo 20 %) y lo robado queda en su campamento, recuperable.

**Contra:** dejar sin flechas al arquero, separar a la curandera, quemar o desmontar el campamento, o simplemente hacerse amigos.

**Avisos:** humo del campamento visible a lo lejos; sus golpes de hacha se oyen como los vuestros; silbido de tres notas al entrar en combate; la cuerda del arco cruje 0,6 s antes de disparar; estandarte en alto antes de un asalto y mensaje en pantalla.

## 4. Rendimiento en el anfitrión

| Nivel de detalle | Condición | Percepción / decisión | Movimiento |
|---|---|---|---|
| Completo | a menos de 30 m de un jugador | 10 Hz / 5 Hz | 30 a 60 Hz |
| Reducido | 30 a 60 m | 2 Hz / 1 Hz, sin rayos | 10 Hz, línea recta |
| Dormido | más de 60 m | ninguna; el grupo es un punto con vida y meta | cada 2 s |

- Límite propuesto: **16 en detalle completo** (12 en teléfono), 40 en reducido, sin límite práctico dormidos.
- Objetivo: menos de 2 ms por fotograma en el anfitrión. Repartir decisiones entre fotogramas (cada enemigo con su desfase), comprobar distancia y cono antes de lanzar un rayo, rutas A* en rejilla de 0,5 m solo si no hay línea libre y como mucho cada 0,45 s.
- El simulador, en JavaScript y con 12 agentes, va fluido; eso **no** mide Godot. Hay que perfilar allí con `Time.get_ticks_usec()`.

## 5. Plan de implementación en el sandbox

| Paso | Archivos | Hecho cuando |
|---|---|---|
| 0 | `player.gd`: invulnerabilidad al rodar, escudo, gasto al bloquear | pruebas de combate en verde |
| 1 | `data/enemigos.json`, `scripts/enemies/enemy_db.gd`, `enemy.gd` | un lobo patrulla, avisa y muerde |
| 2 | `perception.gd`, `blackboard.gd`, `noise_bus.gd` | pierde de vista tras un muro y busca |
| 3 | `utility.gd`, `tactics.gd`, `tokens.gd` | cambia al herido; nunca más de N atacando |
| 4 | `pack.gd`, `spawner.gd` | manada, refuerzos, LOD |
| 5 | `memory.gd` + `save_store.gd` | la memoria sobrevive y decae |
| 6 | `rivals.gd` | Rastrojeros |

```json
{"ajustes":{"reaccion_s":0.3,"fichas":2,"aprende":true},
 "especies":{"lobo":{"vida":45,"dano":11,"vel":5.3,"aviso_s":0.5,"recupera_s":0.6,
   "vista_m":9,"cono_grados":120,"olfato":true,"abre_puertas":false,"nada":false,
   "pesos":{"poca_vida":1.6,"aislado":1.1,"cercania":0.9},
   "habilidades":["flanquear","rastrear","amagar","acorralar"],"botin":["piel","carne_cruda"]}}}
```

**Autoridad en multijugador**

- El anfitrión simula enemigos, pizarra, fichas y memoria. Los clientes reciben posición, orientación, animación y número de secuencia (como ya hace `player.gd`) y solo dibujan y suenan.
- Hoy la vida la lleva el cliente propietario: el anfitrión llama `net_damage` y es el cliente quien resuelve rodar y escudo. Hay que añadir una respuesta `resultado_golpe` (acierto, bloqueado, esquivado) para que la IA aprenda.
- El golpe del jugador lo pide el cliente y lo valida el anfitrión (alcance, ángulo, cadencia, pared en medio).
- Los ruidos se derivan en el anfitrión del estado replicado, no de mensajes del cliente.

**Pruebas** (`tests/test_ia.gd`, sin cabeza y con semilla fija): no ve a través de muros; pierde y busca; cambia al herido cuando lo percibe; nunca supera las fichas; no toca caídos; respeta la reacción mínima; la memoria decae; 16 enemigos bajo el presupuesto de tiempo; dos pares ven lo mismo.

## 6. Sobre el simulador

Es un boceto de comportamiento. Simplifica: sin alturas, sin noche, sin arco ni avispones ni Rastrojeros; los jugadores son bots sencillos; los bandidos solo fuerzan la puerta (no roban del cofre); la memoria se guarda en el navegador. "Herir al jugador 2" le deja en 25 % y le hace quejarse: solo cambian de presa los que lo perciban.
