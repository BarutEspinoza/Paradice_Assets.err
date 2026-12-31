# Contrato de la etapa 8
© 2026 Byleem Codex.

Alcance: `PLAN_JUEGO.md`, «Etapa 8» y «Viajar». D21, D22 y D23 están decididas (opción recomendada del plan).

## Reglas para todos los carriles
- Autoridad del anfitrión; el cliente recibe solo lo que dibuja o enseña.
- La carga nunca se pierde ni se duplica; sin combustible o gas se baja sin estrellarse de golpe.
- Números en `data/aeronaves.json`. Sin armas de fuego ni motores. Azar con semilla.
- Guardado versión 11 (lo cierra integración): claves `air` y `travel`.

## Aire (`scripts/air/`, `world.air`, carriles 8-A, 8-D y después 8-B)
- `crafts() -> Array` de ids; `craft(id) -> Dictionary` `{id, kind, pos: Vector2, alt: 0..3 (0 = suelo), vel: Vector2,
  fuel, cargo, aboard: [peer/npc]}`; `craft_of(peer) -> int` (-1 si ninguno).
- `wind(pos: Vector2, alt: int, game_time) -> Vector2` en m/s, determinista.
- `advance(id, seconds)`: mueve la nave como si pasaran esos segundos (mismo resultado que paso a paso).
- `moored(id) -> bool`, `save_data()`, `load_state(d)`, `clear()`.
- El dirigible (8-B) es otra `kind` en el mismo sistema, gobernable.

## Viaje (`scripts/travel/`, `world.travel`, carril 8-C)
Rumbo fijo y «acelerar 2 horas»: avanza reloj, clima, hambre, consumo y posición igual que esperando, y se detiene
ante una interrupción (tormenta, combustible, llegada, rival). Con varios jugadores, todos los de a bordo y los
conectados deben aceptar (D23). Sirve para barco (`explore/barco.gd`) y para `world.air` (leído con
`world.get("air")`, puede no estar). Brújula y mapa sin coordenadas.
