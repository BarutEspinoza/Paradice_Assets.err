# Para revisar con el propietario
© 2026 Byleem Codex. Dudas de gusto que no detienen el trabajo. Todo se puede cambiar después.

## Etapa 1 (dada por buena; hay notas pendientes del propietario)
- Paleta B: valor elegido para «sombras levantadas».
- Noche sin luz: los enemigos casi no se ven (sí sus avisos). ¿Más claridad?
- Lobo de frente y de espaldas: silueta muy estrecha; al morir a veces queda panza arriba.
- Sonidos: nadie los ha escuchado.
- Equilibrio de la primera noche: sin ajustar jugando.

## Etapa 2
- Tormenta de noche muy oscura; ventisca y niebla muy densas.
- Árboles de invierno nevados, no pelados (para no cambiar el diseño). ¿Pelados?
- Bordes cuadrados en hielo roto y en la nieve de tejados.
- Oso: vida 130 y daño 22 (el plan no daba números); en alerta sigue a cuatro patas.
- Invernadero, brasero y pozo tienen dibujos sencillos hechos en código.
- Peces por estación: no hay pesca todavía. ¿En qué etapa entra la pesca?

## Etapa 3
- Zorro: dibujo nuevo, sin aprobar (`docs/diseno/fauna/zorro.gif`).
- Variantes elegidas: vaca holstein, buey pardo, yegua baya, conejo marrón, gallina colorada, pato macho.
- Caballo dormido parece caído de lado; «enfermo» se parece a «comer» en los animales chicos.
- Sacrificio de animales: añadido porque la economía pone el corral como fuente de piel y carne. ¿Se queda?
- Un animal de edificio sin forraje puede morir (ECONOMIA.md decía lo contrario).
- Vivero en 1 casilla con la máquina al lado; el plan pedía 6×6.

## Etapa 4 (diseño del mundo, `docs/diseno/MUNDO_V3.md`)
1. Paredes de cueva dibujadas bajas con techo negro, o altas que se vuelven transparentes.
2. Excavar túneles en las paredes (el plan solo decía que el suelo no se atraviesa).
3. Mundo nuevo siempre de 250 km: desaparecen «pequeño» y «medio» del menú (se apoya en D19).
4. Mar interior con isla central y los 8 reinos alrededor.
5. Primavera permanente en la franja central.
6. No dejar construir en los claros reservados para pueblos.
7. Sal, ámbar, mármol y añil para los cuatro reinos sin recurso.
8. Al Corazón nunca se baja por una sima natural.
- Sin aire te desmayas y despiertas junto al bote o en la orilla, sin perder nada (D12 sin decidir).
- El caballo se doma con lazo; no se hicieron las «3 manzanas».
- Toda pesca da «pescado»; la especie se anota pero no hay pantalla que la muestre.
- Bajo tierra y en el fondo se ve un halo de 3 m alrededor de cada jugador; solo salen limos.

## Etapa 5
- Precios, sueldos y ritmos sin equilibrar jugando.
- Los vecinos se quedan parados en horas de trabajo; no hay niños, ancianos ni animación de dormir, sentarse o charlar.
- Sin encargos de escolta ni rescate, ni ferias o caravanas en la gaceta.

## Etapa 6
- Frecuencia y tamaño de los asaltos sin equilibrar jugando (primero el día 8, luego cada 5 a 8).
- Sonidos y música de asalto sin escuchar. Una alarma por bandidos sueltos también pone música de asalto.
- Desmontar a mano una pieza dañada suena a rotura.
- Ballesta (según D1) y ariete: no están.
- El vigía solo avisa despierto: para la noche hay que ponerle turno de noche y nada lo recuerda.

## Etapa 7
- Tres grupos, alianzas y guerra abierta entre ellos: se puso así según el plan; el número es tuyo.
- Al principio solo se sube la amistad regalando (se comercia por encima de 40).
- Los campamentos se colocan alrededor del punto de inicio del mundo, no de tu hogar.
- En la prueba, el campamento de los Grises quedó tapado por el bosque.
- Sonidos, temas y dibujos de facción sin aprobar.

## Etapa 8
- Gas solo en pantanos: en la semilla de prueba, a unos 53 km. ¿Se añade otra fuente (comprarlo, fabricarlo)?
- Controles del globo: adelante/atrás cambian de altura, saltar suelta lastre, U abre quemador y carga; viaje en Y.
- Aspecto de globos, dirigibles y piratas sin aprobar; sonidos sin escuchar.
- «Reinos» con varios dirigibles: se usaron los tres grupos de la etapa 7.
- La opción «mostrar coordenadas» (D25) no existe.

## Etapa 9
- Aspecto de los seis jefes; pantano y mar son originales sin aprobar (capturas no incluidas en el repositorio).
- Distancia a las guaridas: 66–253 km en mundos nuevos (¿acercarlas o dar pistas?), ~150 m en mundos antiguos.
- Cantidades del Gran Faro, qué material representa a cada reino y qué cuenta como «apoyo de otros».
- Trofeos: solo iconos de logro. Sonidos sin escuchar.

## Etapa 10
- Un personaje retocado puede entrar a una partida con objetos que no ganó: su inventario viaja en el equipo del invitado. Cerrarlo impide que el personaje viaje entre mundos. Decide el propietario.
- Los nombres son la identidad (sin contraseña); el código de invitación no es una contraseña.
- Internet por código: falta probar UPnP con un router real y jugar con latencia real. Un servidor intermediario cuesta dinero.
- La caída, el frío y el hambre del invitado los calcula su equipo.
- Quedan teclas fijas (Esc, P, Start, B, H, F1–F12) y el texto grande no llega a algunos elementos dibujados a mano.
- El tutorial da por hecho «dormir» de día con solo usar la cama; el progreso es por equipo, no por personaje.
- Quedan 8 árboles y el farol con 1 vista (darles 4 costaría ~150 MB de memoria).
- Nadie ha escuchado el tema del menú.
- Memoria y fotogramas en un equipo real sin medir (ver `RENDIMIENTO.md`).

## Boceto de luz y efectos
- Hierba instanciada, sombras de sol proyectadas, brillo de fuegos, rayos y color, sobre el pixel art. No está en el juego: espera aprobación.
- Rayos y sombras se ven aunque llueva; al integrarlo deben depender del clima, la hora y la capa.
- Rendimiento sin medir en un equipo con tarjeta gráfica.
- (2027-01-02) Los efectos ya están en el juego. Falta medir fotogramas con tarjeta gráfica; coste de CPU medido: hierba 4 ms como máximo, sombras 7 ms como máximo.
- Fallo visual anterior a los efectos: franjas verdes verticales en algunos desniveles y rampas.
