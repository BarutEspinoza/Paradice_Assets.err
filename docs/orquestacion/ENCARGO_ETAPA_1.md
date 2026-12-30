# Encargo · Etapa 1, «Sobrevivir la primera noche»
© 2026 Byleem Codex. 2026-12-30. Rama `o32/etapa1`, desde `d0f77b68`.

El qué está en `docs/PLAN_JUEGO.md`, secciones «Cómo repartir el trabajo entre equipos» y «Etapa 1». Este documento fija el orden, las paradas y cómo se comprueba. Las decisiones D1 a D26 ya están tomadas; donde el plan diga «propuesta», vale la opción recomendada.

## Orden
| Paso | Qué | Carril | Para y pregunta |
|---|---|---|---|
| 0 | Base: Godot 4.6 en tu contenedor y las 12 pruebas de `sandbox/tests` en verde. Capturas «antes» de paisaje, pueblo de bloques, personaje y animales | — | Solo si la base no pasa |
| 1 | **Paleta vívida B** en `engine/src/palette.cpp` y pack regenerado. Capturas «después» en los mismos lugares | 1-A | **Sí:** enseña antes y después. Mientras responde, sigue con el paso 2 |
| 2 | **Combate:** rodar evita daño, escudo y armadura reducen, bloquear gasta aguante, guardia rota, daño por arma, arco | 1-B, y 1-I para conectarlo | No |
| 3 | Contrato de la etapa: identificadores, señales, datos y campos del guardado versión 4 | Datos | No |
| 4 | Reloj, noche y luces; enemigos con arte provisional; sonidos | 1-C, 1-D, 1-E | No |
| 5 | Animaciones de limo, jabalí y lobo | 1-A | **Sí:** aprobar antes de integrarlas |
| 6 | Cama, muerte con saco, dificultad, interfaz | 1-F, 1-I | No |
| 7 | Integración, equilibrio y entrega | 1-I | **Sí:** entrega final |

El contrato mínimo del combate se escribe antes del paso 2 y se amplía en el 3.

## Reglas propias
- La paleta cambia el color, nunca el diseño. Los animales y los enemigos ya gustaron: compáralos lado a lado y, si alguno pierde su aspecto, protégelo y dilo.
- El servidor decide el daño; un cliente no puede declararse invulnerable ni elegir cuánto hiere. Comprueba con 2 jugadores.
- Las partidas guardadas en versión 3 abren sin perder nada: respaldo antes de migrar y prueba con una partida real de esa versión.
- Los números viven en `sandbox/data`, no dentro del código.
- Lo marcado «(supuesto)» se prueba y se ajusta; anota el valor final y por qué.
- Las 12 pruebas de hoy siguen pasando. No se quita ni se debilita ninguna para que algo pase.
- Un paso, uno o varios commits, y rama subida al cerrarlo.

## Hecho
Lo que dice «Hecho cuando» en la etapa 1 del plan, comprobado, más:
- Zip de actualización y zip completo del proyecto de Godot (no es un ejecutable), con instrucciones cortas para probar en Windows.
- Capturas de día, atardecer, noche con y sin luz, y combate.
- Resumen de 10 líneas: qué cambió, qué probar primero y qué quedó dudoso. Lo que nadie jugó en Windows se dice.
