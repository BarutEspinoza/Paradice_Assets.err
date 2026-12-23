# Auditoría de animaciones (base 48 px) y correcciones

Revisado fotograma a fotograma con las semillas 8 (guardia) y 9 (aventurero), vistas frente, 3/4, lado y espalda.

| # | Defecto visto | Estado |
|---|---------------|--------|
| 1 | Caminar/correr: rodillas apenas se separan, sin rebote claro, torso rígido | Corregido: más elevación de rodilla, rebote de 1 px, giro de hombros y cabeza estabilizada |
| 2 | Arma ligera casi horizontal al andar (de frente parecía un palo atravesado) | Corregido: se lleva apuntando abajo y adelante, con balanceo suave |
| 3 | Reposo sin vida (4 fotogramas casi iguales) | Corregido: 8 fotogramas con respiración, cambio de peso y arrastre de capa |
| 4 | Capa como una tabla rígida, sobre todo al rodar | Corregido: dos tramos que se curvan; al rodar envuelve el cuerpo |
| 5 | Voltereta: ovillo poco legible | Corregido: rodillas al pecho, anticipación y aplastado al salir |
| 6 | Salto y aterrizaje con poco peso | Corregido: agache y aplastado más marcados, rodillas recogidas en lo alto |
| 7 | Combo y golpe pesado: anticipación débil, impacto sin pausa | Corregido: recogida, carga mantenida, tajo en un fotograma, impacto sostenido y recuperación |
| 8 | Estela gris en bloques que tapaba al personaje | Corregido: media luna fina (blanca a azulada) solo en la zona de la punta |
| 9 | Pico y hacha: cabezas de 1 px, golpe poco claro | Corregido: cabezas y mangos más gruesos, arco por encima de la cabeza y pausa en el impacto |
| 10 | Armas pequeñas ilegibles de frente | Corregido: hoja de 3 px con nervio claro, guarda y pomo dorados |
| 11 | Escudos toscos, confundidos con la armadura | Corregido: cara pintada, borde fino, emblema dorado y remaches |
| 12 | Pelo voluminoso asomando sobre cascos y capuchas | Corregido: con casco o capucha no se dibuja el pelo de arriba |
| 13 | Orden de capas fijo por animación y vista (mal en tajos que cruzan el cuerpo) | Corregido: orden por fotograma (manifiesto y sandbox) |

## Pendiente
- Con el personaje de lado, el hacha cargada queda casi vertical delante del torso y se lee poco.
- En la voltereta vista de frente la capa sigue viéndose como un bloque en dos fotogramas.
- Los brazos son cortos: en la vista lateral el escudo sube a la altura del pecho al balancear.
- Nadar y arco no se hicieron.

## Comparativas
Los GIF `*_antes_despues.gif` muestran arriba la versión anterior y abajo la nueva, en frente, 3/4, lado y espalda.
