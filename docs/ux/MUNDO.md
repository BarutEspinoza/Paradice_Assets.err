# Cómo está construido el mundo

Imágenes: `png/mapa_mundo_v2.png` (mundo entero y recortes) y `png/mapa_zona.png` (512 × 512 m).
(`png/mapa_mundo.png` es el mundo de la versión 1.) Se regeneran con:

```
godot --headless --path sandbox --import
godot --headless --path sandbox -s tools/mapa_mundo.gd -- semilla=2024 radio=62500 zx=0 zz=0
```

- **Semilla.** El mundo es determinista: semilla + coordenadas dan siempre lo mismo. No se guarda el terreno, solo los cambios.
- **Versión del generador.** Cada partida guarda `gen`. Las guardadas sin ese campo usan la versión 1 (mismo terreno que antes,
  comprobado con una huella en `tests/test_mundo.gd`); los mundos nuevos usan la 2. No cambiar el código de la v1.
- **Radio y chunks.** Disco de 62,5 km de radio; chunks de 16 × 16 casillas de 1 m generados en hilos.

## Versión 2

- **Regiones de varios km:** pradera, bosque, nieve/taiga, sabana, desierto, pantano, playa, montaña y mar. Se eligen con
  ruidos de continentalidad, temperatura, humedad y cordilleras (longitudes de 12 a 22 km). Las fronteras de clima se
  mezclan en bandas de unos 50 a 200 m. El pack solo trae tres estilos de suelo (bosque, nieve, playa): las demás regiones
  los reutilizan y se distinguen por su vegetación y rocas.
- **Agua:** mar abierto (orilla, media y honda, que se oscurece), ríos de unos 1-2 km de separación, lagos y charcas de
  pantano. El nivel 0 es siempre agua. En la nieve el agua es líquida (se nada).
- **Inicio:** pradera templada; a menos de 150 m hay bosque, una laguna y un pedregal con alguna veta.
- **Alturas:** la tierra sube como mucho un nivel por casilla. Las excepciones son los acantilados de montaña (muros de hasta
  3 niveles), cortados por corredores cada 32 m, de modo que siempre hay un paso a menos de 40 m.
- **Borde:** como en la v1, desde 57,5 km, paredón de 5 m o más y repisas cada vez más altas.

## Recursos (v2)

- Árboles y rocas según la región; vetas agrupadas (un mineral por veta) casi solo en montaña. Oro y cuarzo, raros.
- **No reaparecen** árboles, rocas grandes ni vetas. **Sí** arbustos (2 min), ramas secas (3 min) y piedras sueltas (5 min),
  nunca dentro o junto a construcciones o jugadores. La regla de reaparición vale también para las partidas v1.
- Suelo para la futura pala (`data["soil"]`): grava en lechos de río, arcilla en orillas y lagos, arena en playas y desiertos.

## Visibilidad

Los props que quedan delante del jugador se ven al 35 % (menos si se apilan varios, `scripts/occlusion.gd`).

## Ideas a decidir

- Arte propio de suelo para pradera, sabana, desierto y pantano.
- Elegir el tamaño al crear el mundo (boceto `png/03_mundos.png`): `radius` ya es un parámetro.
- Con solo 1,8 % de playa, las costas anchas son escasas; se puede ensanchar `BEACH_W` en partidas nuevas solo con otra versión.
