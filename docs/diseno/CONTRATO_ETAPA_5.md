# Contrato de la etapa 5
© 2026 Byleem Codex.

## Pueblos (`scripts/village/`, `world.villages`, carril 5-C)
- Salen de los sitios del generador v3 (aldea, pueblo, ciudad); edificios por plantillas `data/pueblos/*.json` vía `SiteStamps`.
- En mundos v1/v2 no hay pueblos.
- Moneda: objeto `moneda`. Todo comercio lo decide el anfitrión; nunca monedas negativas ni duplicados.
- `villages.of(pos) -> {id, name, ...}`, `villages.reputation(player_name, village_id)`, `villages.facts` (lista de hechos ocurridos: la gaceta solo cuenta esos).
- Gente en busca de trabajo: `villages.candidates(village_id) -> Array` de fichas (formato del plan, sección «NPC»).

## Personas (`scripts/npc/`, `world.npcs`, carril 5-A/5-B)
- Cada persona: nodo bajo `World` en el grupo `npc`, con `npc_id`, `display_name`, `job`, `state`
  (`dormir`, `ir`, `comer`, `trabajar`, `ocio`, `refugiarse`, `pelear`, `herido`, `caido`) y `combat_pos()`.
- Autoridad del anfitrión; lejos se calculan resumidas.
- `npcs.hire(ficha, peer) -> ""` o motivo; `npcs.residents(village_id)` para poblar pueblos (5-C pide, 5-A crea).
- Números en `data/npc.json`.

## Guardado
Claves `villages` y `npcs` (versión 8; la cierra integración).
