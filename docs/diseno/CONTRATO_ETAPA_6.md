# Contrato de la etapa 6
© 2026 Byleem Codex.

## Táctica de grupo (`scripts/ai/`, `world.squads`, carril 6-B)
- La misma para aliados y enemigos. `squads.form(members, side) -> id`, `squads.order(id, orden, punto)`
  (`reunir`, `mantener`, `replegar`, `atacar`), `squads.disband(id)`. Miembros: nodos `npc` o `enemy` con `combat_pos()`;
  su equipo se da como rol: `escudero`, `arquero`, `lancero`, `sanador`, `vigia`, `apoyo`.
- Sin leer vida ni aguante reales; percepción como la de la etapa 1; fichas de ataque; sin fuego amigo ni atravesar muros.

## Defensas (`scripts/defense/estructuras.gd`, `trampas.gd`, `world.defense`, carril 6-C)
- Aguante por pieza en `data/asaltos.json`; piedra y ladrillo no se rompen. Daño solo en el anfitrión:
  `defense.damage(tile_key, amount, attacker) -> bool` (true si se rompió); `defense.breakable(tile) -> bool`;
  `defense.weakest_toward(from, to) -> tile o null` (por dónde entrar). Reparar con martillo (30 %).
- Portones con tranca; campanario y torre (altura para arqueros y vista del vigía).

## Asalto, campana y milicia (carriles 6-D y 6-G, segunda tanda)
`world.raids`, `world.alarm` (`ring(pos)`, `active()`), `world.militia`.

## Guardado
`raids`, `defense`, `militia` (versión 9; la cierra integración).
