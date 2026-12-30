# Contrato de la etapa 1
© 2026 Byleem Codex.

Lo que un carril puede dar por hecho del otro. El paso 3 lo amplía (reloj, luz, enemigos, guardado versión 4).

## Combate (hecho)
- Números: `sandbox/data/combate.json`. Daño de cada arma: `economia.json > herramientas > dano`.
- Reglas puras: `Combat` (`scripts/combat.gd`). Red y autoridad: `World.combat` (`scripts/combat_net.gd`).
- **Daño final** = arma × (1 − escudo) × (1 − armadura), nunca menos de 1.
- **Para herir a un jugador** (enemigos): en el servidor, `world.combat.hit_player(peer, daño_base, desde)`. Devuelve la vida que quita (0 si está rodando). No llamar a `take_damage` para golpes.
- **Para recibir golpes** (enemigos): nodo bajo `World`, grupo `CombatNet.TARGETS`, con `combat_pos()`, `combat_radius()` y `take_hit(daño, atacante, desde)`. Solo en el servidor.
- **Flecha:** señal `world.combat.arrow_fired(desde, hasta)` en todos los equipos (para dibujarla).
- El servidor decide daño, escudo, armadura, desgaste, flechas y ventana de rodar. El cliente solo dice qué hace.
- **Límite conocido:** la vida la sigue guardando cada cliente (como antes). Un cliente modificado podría ignorar el daño. Se cierra en la etapa 10 (red segura).

## Valores que el plan no fijaba (supuesto)
| Qué | Valor |
|---|---|
| El golpe fuerte multiplica el daño | ×1,5 |
| Arco del golpe / del bloqueo, a cada lado | 60° / 90° |
| Alcance: mano, hacha y pico, garrote, espada, lanza | 1,3 · 1,4 · 1,5 · 1,6 · 2 m |
| Reparto de la armadura: cabeza, cuerpo, piernas | 25 · 50 · 25 % |
| Durabilidad de escudos y armadura | `combate.json` |
| Bloquear por la espalda | no sirve |
