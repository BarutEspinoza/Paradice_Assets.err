# Objetivo · Generador de assets pixel art de Paradice (ORCHESTRATOR_24, propuesto)

- **Qué es:** el generador de elementos pixel art del juego Paradice, hecho por semillas. Chat «Generador de assets pixel art» (`session_01BtCFjWKWGdGcHkFVoy5m6Y`), repositorios `BarutEspinoza/paradice.err` y `BarutEspinoza/paradice_assets.err`.
- **Problema (propietario, 2026-12-22):** de los ~1.000 elementos actuales, muchos **no respetan la escala real del mundo**. Por ejemplo, un coche medía menos de 32 px cuando el personaje mide unos 32 px. Por eso no tienen la definición correcta para trabajar con ellos.
- **Objetivo:** reconstruir el generador para producir **5.000 elementos o más**, la mayor parte de los objetos de un mundo real, todos a la misma escala, con:
  - **dos vistas por elemento:** **item** (icono de inventario, legible aunque el objeto sea pequeño) y **objeto** (en el mundo, a escala real, con el que el personaje interactúa);
  - **orientaciones**, para que el jugador pueda girarlo y colocarlo, y **estados** (abierto o cerrado, encendido o apagado) donde aplique;
  - **construcción modular**: paredes en todas sus piezas y orientaciones, pisos, puertas, ventanas y techos, para armar casas pequeñas;
  - **semillas con más opciones**: la misma semilla siempre da el mismo elemento, y hay más parámetros para variar (material, color, desgaste, estilo, tamaño dentro de su rango real).
- **Hecho cuando:** hay 5.000+ elementos con sus dos vistas, todos pasan la comprobación automática de escala, se arma una casa con la construcción modular y el propietario lo prueba en el simulador en Windows.
- **Puede hacer solo:** programar, generar, auditar, subir ramas propias con `[skip ci]`.
- **Debe preguntar:** cambiar la escala o la perspectiva una vez aprobadas, borrar elementos que el propietario ya aprobó, usar CI o minutos de GitHub, publicar.
- **Interfaz:** si el simulador o el editor tienen ventana, va con pywebview + WebView2 (R21).
- **Modelos:** Opus orquesta; subagentes Sonnet (generar y programar) o Haiku (catálogos y resúmenes). Máximo 3 a la vez.
