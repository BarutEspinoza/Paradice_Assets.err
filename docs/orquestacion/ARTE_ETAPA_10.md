# Etapa 10, carril 10-E: arte y audio
© 2026 Byleem Codex.

## Inventario frente al plan
| Pide el plan | Había | Hecho ahora |
|---|---|---|
| Personajes | Jugador y vecinos, animales, enemigos y jefes ya en 8 direcciones y aprobados o pendientes de tu gusto | No se redibuja nada |
| Vistas a 45° | 12 árboles y el saco guardaban 4 filas y el juego las elegía cada 90°; 10 árboles y el farol, 1 | El juego usa la tabla `view_map` del pack (cada 45°); las 2 palmeras pasan a 4 filas |
| Tema principal | El menú no tenía música | `musica_menu` (78 s, en bucle) |
| Mezcla | Sin medir en conjunto | Medidos los 831 archivos; limitador en la salida |

Las filas nuevas salen del mismo motor y las que ya existían son idénticas píxel a píxel.

## Mezcla (volumen = ventana de 0,4 s más fuerte ya con la ganancia del juego)
| Clase | Archivos | Mínimo | Mediana | Máximo | Pico mayor |
|---|---|---|---|---|---|
| Música | 42 | -35,4 dB | -31,0 | -27,2 | -16,6 dB |
| Efectos | 747 | -46,8 dB | -31,5 | -13,1 | -3,8 dB |
| Ambientes y bucles | 42 | -45,1 dB | -37,5 | -27,2 | -14,3 dB |

Ningún archivo recorta. No se cambió ningún nivel ni sonido anterior: lo más fuerte (explosión, rayo, golpes) y lo
más suave (pasos, cocina, cestas) es a propósito. Se comprueba con `sandbox/tests/test_audio_final.gd`
(`-- --tabla` imprime cada medida). Nadie ha escuchado todavía el tema del menú.

## Peso
Repositorio: unos 1,2 MB más (música 0,9 MB, palmeras 0,3 MB). Memoria de vídeo: unos 37 MB más por las palmeras.

## Sin hacer
- 8 árboles siguen con 1 vista (pino, roble viejo, arce, baobab, sauce, cedro y pino nevados, abeto nevado, árbol de
  selva) y el farol: son casi redondos. Darles 4 filas costaría unos 150 MB de memoria; decide tras medir rendimiento.
- Los árboles de 4 filas repiten a 180° las cuatro primeras. Las 8 reales costarían varios cientos de MB.
- Dirigibles y piratas del cielo: una vista de lado que se voltea. Redibujarlos en 8 espera a que apruebes su aspecto.
- Portada, icono y capturas: van con la página de la tienda (10-F).
