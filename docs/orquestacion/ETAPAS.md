# Etapas · Generador de assets pixel art de Paradice (v1, 2026-12-22)

Una etapa a la vez. Cada una se cierra con su «hecho», capturas como evidencia y una línea en `BITACORA.md`.

| Etapa | Qué | Hecho cuando | Necesita del propietario |
|---|---|---|---|
| **E0 Auditoría de lo actual** | Revisar los ~1.000 elementos contra la escala real: cuáles sirven, cuáles están mal escalados y cuáles se rescatan. Hoja de contacto con el personaje de 32 px al lado de cada elemento. | Lista de «se queda / se regenera / se rescata la idea», con capturas. | Ver la hoja y confirmar. |
| **E1 Reglas del mundo** | Una sola escala: el personaje mide 32 px ≈ 1,75 m, así que ≈ 18 px por metro (se propone y se aprueba). Retícula de casillas, perspectiva, paleta, contorno y luz. **Catálogo de 5.000+ elementos como datos** (JSON), por categorías (cocina, muebles, construcción, vehículos, herramientas, electrónicos, comida, ropa, naturaleza…), cada uno con sus **medidas reales en metros**. | El propietario aprueba la escala, la perspectiva y la lista de categorías. | Aprobar escala, perspectiva y categorías. |
| **E2 Semillas 2.0** | Generador reproducible: semilla + parámetros (material, color, desgaste, estilo, variante y tamaño dentro del rango real). La escala sale siempre de las medidas del catálogo, nunca a ojo. | Misma semilla = mismo elemento, y cada parámetro cambia lo que dice. | Probar el editor de semillas. |
| **E3 Dos vistas** | **Item** (icono de inventario, p. ej. 32×32, legible aunque el objeto sea pequeño) y **objeto** (en el mundo, a escala real, con 4 orientaciones y sus estados). | 100 elementos de prueba con las dos vistas, todas las orientaciones y estados. | Opinar. |
| **E4 Construcción modular** | Paredes (recta, esquina, T, cruz, con puerta, con ventana) en cada orientación, pisos, puertas, ventanas y techos que encajan en la retícula. | Se arma una casa pequeña completa sin huecos ni piezas desalineadas. | Revisar la casa. |
| **E5 Producción en lote** | Generar los 5.000+ con comprobación automática: tamaño en px contra medidas reales, legibilidad del item, orientaciones completas. | 5.000+ elementos pasan la comprobación, con informe. | — |
| **E6 Simulador y entrega** | Simulador: colocar, girar e interactuar con objetos, pasar de item a objeto y armar una casa. Exportación (hojas de sprites + JSON) y zip para Windows. | El propietario lo prueba en Windows. | Probarlo; decir el motor de destino (Godot, Unreal u otro). |

**Preguntas abiertas:** perspectiva (vista superior, 3/4 o isométrica), tamaño de la casilla, motor de destino y formato de exportación.
