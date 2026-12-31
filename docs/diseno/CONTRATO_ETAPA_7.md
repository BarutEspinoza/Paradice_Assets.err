# Contrato de la etapa 7
© 2026 Byleem Codex.

Alcance: `PLAN_JUEGO.md`, «Etapa 7». D26 está decidida: tu asentamiento puede llegar a reino.

## Reglas para los dos carriles
- Autoridad del anfitrión; el cliente recibe solo lo que dibuja o enseña.
- Lejos de los jugadores todo se calcula resumido (sin nodos). Nada de objetos creados de la nada: lo que una
  facción tiene sale de lo que recoge, produce o comercia.
- Límites: no tocan piedra, no vacían cofres (máximo 20 %), no actúan contra jugadores desconectados. En Tranquila
  nadie asalta.
- Números en `data/facciones.json`. Azar con semilla del mundo y el día, para que las pruebas se repitan.
- Partidas anteriores cargan; guardado versión 10 (lo cierra integración).

## Carril 7-A/B · Facciones (`scripts/factions/`: faccion, metas, rivales, memoria, politica)
`world.factions`:
- `list() -> Array` de ids (`rastrojeros`, `rio`, `grises`).
- `attitude(id, player) -> int` (-100 a 100); `change(id, player, delta, why)`.
- `relation(a, b) -> String`: `alianza` | `paz` | `guerra`; también con pueblos.
- `camps() -> Array` de `{faction, pos, stock, people}`.
- `tick_day(day)`, `save_data()`, `load_state(d)`, `clear()`.
Encima de 40 comercian y ayudan; por debajo de -60 emboscan. Rivales con nombre, apodo, marca y respuesta a tu
táctica; la memoria decae. Sus asaltos a ti usan `world.raids` (atacantes de la facción); entre ellos se resuelven
resumidos y salen en la gaceta.
Tu asentamiento: aldea, pueblo, ciudad y reino según gente, casas y alianzas (`rank()`), con vasallos y tributo.

## Carril 7-C · Mundo vivo (`scripts/factions/caravanas.gd`, `scripts/village/`)
`world.caravans`: caravanas entre pueblos que se pueden escoltar (encargo), fiestas de estación, escasez tras
sequías, migraciones de animales y peces, humo de campamentos a lo lejos, encargos de escolta y rescate.
Lee de `world.factions` solo `relation` y `camps` (con `get` defensivo: puede no estar todavía).

## Guardado
`factions`, `caravans`.
