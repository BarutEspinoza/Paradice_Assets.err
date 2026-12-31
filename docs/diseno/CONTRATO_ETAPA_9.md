# Contrato de la etapa 9
© 2026 Byleem Codex.

Alcance: `PLAN_JUEGO.md`, «Etapa 9».

## Reglas
- Autoridad del anfitrión; morir no reinicia nada; nada se pierde ni se duplica.
- Números en `data/jefes.json`, `data/proyecto.json`, `data/logros.json`.
- Los jefes se buscan, no persiguen; 3 fases con avisos claros; vida según jugadores. En Tranquila se pueden vencer igual.
- Guardado versión 12 (lo cierra integración): claves `bosses`, `project`, `achievements`.

## Jefes (`scripts/goals/jefes/`, `world.bosses`, carril 9-A)
- `list() -> Array` de ids: `bosque`, `montana`, `cuevas`, `nieve`, `pantano`, `mar`.
- `defeated(id) -> bool`; `where(id) -> Vector2`; señal `defeated_boss(id, players)`.
- Cada jefe suelta su pieza del faro: objetos `pieza_bosque`, `pieza_montana`, `pieza_cuevas`, `pieza_nieve`,
  `pieza_pantano`, `pieza_mar` (definidos en `data/economia.json`), una sola vez por mundo.

## Proyecto y logros (`scripts/goals/proyecto.gd`, `logros.gd`, `world.project`, `world.achievements`, carriles 9-B y 9-C)
El Gran Faro por fases tras campanario y torre de piedra: pide las 6 piezas, materiales del tope tecnológico, de
todos los reinos, trabajo de tu gente y apoyo de otros. Arriba, mástil de amarre (`scripts/air/mastil.gd`).
Al encenderlo, fiesta y créditos; el mundo sigue. Unos 40 logros por jugador, leídos de los sistemas existentes.
El proyecto lee `world.get("bosses")` solo de forma defensiva; las piezas se comprueban por objeto.
