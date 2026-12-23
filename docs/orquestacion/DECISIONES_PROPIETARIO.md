# Decisiones del propietario (pedidas directamente en el chat del generador)

© 2026 Byleem Codex. Fechas en hora del chat.

| Fecha | Decisión | Estado en el código |
|---|---|---|
| 2026-11 | Motor del generador en C++ portable (Web, APK, exe, Mac); la interfaz cambia por plataforma. | Hecho: `engine/` (pixmotor). |
| 2026-11 | Personajes en 8 direcciones; toda animación en cualquier dirección. | Hecho. |
| 2026-11 | Modos de dibujo A (2D + esqueleto) y B (siluetas a volumen), y opción C (creador con barras). | C hecho; A y B pendientes. |
| 2026-11 | Generar en 16, 32 y 64 px sprites y tiles. | Hecho. |
| 2026-12 | No compilar en GitHub sin su consentimiento; CI solo manual; entregar .zip para probar en Windows. | Workflows en `workflow_dispatch`. |
| 2026-12-09 | Escala real: fijar la unidad de un píxel y sacar las proporciones de medidas reales (un camión no cabe en 32×32). | Hecho: modo `--scale real`, `catalog/escala_real.json`, auditoría 0 fuera de rango. |
| 2026-12-09 | Árboles más chicos que la realidad para que todo salga en pantalla («jugar con las escalas»). | Hecho: escala de juego para naturaleza alta (árboles 3,5–6 m, máx. 9 m). |
| 2026-12-09 | **Base del juego en 64 px** (personaje de 64 px ≈ 1,75 m → 32 px por metro, casilla 32 px = 1 m). Se le recomendó no subir a 96 px. | Hecho en el sandbox. |
| 2026-12-09 | Personajes generativos con morfología humana (hombros, cintura, cabeza), ropa por semilla, conservar el estilo de los ojos. | Hecho: arquetipo `persona`. |
| 2026-12-09 | Sandbox incremental en Godot con cámara giratoria tipo Don't Starve Together, multijugador, mundo generativo con límite (~1 000 000 px de radio), alturas, daño por caída y borde montañoso. | Boceto hecho en `sandbox/` (Godot 4.6). |
| 2026-12-09 | Orquestar con el modelo más barato posible; no orquestar con Opus. | Choca con OBJETIVO.md («Opus orquesta»): pendiente de aclarar. |
| 2026-12-22 | Auditoría E0 con ambas escalas (64 y 32 px). | Hecha: docs/orquestacion/e0/. |
| 2026-12-22 | **Probar primero la base de 32 px**; si las entidades no se distinguen bien (los assets no son a mano), pasar a 64 px. | E1: prueba de legibilidad a 32 px en curso. |
| 2026-12-22 | **Base 32 px elegida** (le gustan ambas, prefiere 32). Pide más realismo: hoy se ve «de plástico», quiere detalle de pixel art hecho a mano (árboles con muchísimo más detalle). | Prueba de estilo «pixel art» en curso. |
| 2026-12-22 | Le gusta el estilo pixel en árboles; quiere el mismo trabajo de textura en **todo el entorno** (paredes, pisos, todo). Personajes a 32 px: se ven peor, muy delgados, no se percibe el personaje. | Encargado: estilo en tiles + personajes legibles a 32 px. |
| 2026-12-22 | Le gusta el estilo. Las uniones entre texturas se ven bruscas («chafitas»): pide muchísimos conectores, que las texturas se solapen, y detalles sueltos (ramitas, hojitas, curiosidades) para que todo se vea conectado. Base aún sin cerrar (32/48/64). | Encargado: transiciones orgánicas + capa de detalles. |
| 2026-12-23 | **Base 48 px elegida** (24 px por metro, casilla 24 px = 1 m). Personajes con mucha más definición aprovechando el espacio: «esas semillas deben quedar bien». | Encargado: tiles de 24 px + personajes a 48 px. |
| 2026-12-23 | Tras jugar el sandbox: colisiones reales en todo lo colocado y en árboles/rocas/arbustos; nada debe generarse encima de construcciones; arreglar subir colinas; objetos caen al suelo y se recogen solos cerca del jugador. Animaciones: nadar, atacar caminando/corriendo, comer, herido (y atacar herido). Pantalla de inicio estilo Terraria (personajes y mundos, creador de personaje con ropa y nombre, ajustes de pantalla), Esc funcional. UX/UI completa: primero bocetos. Inventario 12 casillas + armadura + 3 de barra rápida; cofre con interfaz; fabricar solo junto a la mesa; barra de comida. Aserradero = vivero 6×6 arcaico (con vaca); cantera = mina con vagones y montones; interfaz propia con «lleno» y mejora. Pala para modificar terreno (tierra, arena, vidrio). Herramientas de madera/piedra/metal con distinto rendimiento; armadura de metal; ≥50 recetas. Mapa de fragmentación del mundo y sus niveles. | Etapas: J1 (física, recogida, animaciones), J2 (UX/UI, inicio, inventario, cofres, fabricación, comida), J3 (vivero, mina, pala, herramientas, recetas). En curso: J1 + bocetos de J2 + mapa. |
| 2026-12-23 | Perdió 20 min por no haber autoguardado: guardado automático, por mundo, exportable. Entregas como .zip de actualización para superponer. Inventario: 9 casillas base + mochila (básica +3, intermedia +6, viajero +9) + 3 de barra rápida = 21 máx. Estamina. Audio: imprescindible; generador propio de sonidos si no hay banco gratuito; autoriza hasta 10 subagentes. | Guardado y estamina → agente J1; inventario → bocetos J2; motor de audio procedural iniciado. |
