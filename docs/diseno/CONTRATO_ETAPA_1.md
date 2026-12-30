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

## Reloj, luz y enemigos
- **Reloj** (hecho, `scripts/clock.gd`): `world.hora` (0–24), `world.clock.day()`, `Clock.is_night(h)`, `Clock.is_dusk(h)`. Empieza a las 08:00; 1 s real = 1 min de juego.
- **Luz** (`scripts/light.gd`, `world.lights`): `is_lit(pos: Vector2) -> bool`. Luces colocables: `antorcha` 5 m, `fogata` 7 m, `farol` 8 m (ya en `World.BUILD`; números en `data/luz.json`).
- **Hogar:** dentro = `world.building.room_at(casilla)` no vacío.
- **Enemigos** (`scripts/enemies/`, `world.enemies`, `data/enemigos.json`): `tick(dt)` en el servidor. Cada enemigo es un nodo bajo `World` en los grupos `enemy` y, en el servidor, `combat_target`, con:
  - `kind`: `"limo"`, `"jabali"`, `"lobo"`.
  - `state`: `"idle"`, `"patrol"`, `"alert"`, `"chase"`, `"search"`, `"return"`, `"windup"` (aviso, ≥ 0,45 s), `"attack"`, `"hurt"`, `"dead"`, `"flee"`. Igual en anfitrión y cliente.
  - `combat_pos()`.
- **Sonidos:** `audio.gd` deduce de `kind`/`state` y de las señales `world.combat.fx(kind, pos)` y `arrow_fired`. Los enemigos no llaman al audio.
- **Dificultad:** `world.difficulty` = `"tranquila"` (ningún enemigo agresivo), `"normal"`, `"dura"`.
- **Botín:** `gelatina`, `semilla_arbol`, `carne_cruda`, `piel`.

## Guardado
Ya se guardan `clock0` y `difficulty`; una partida sin reloj abre a las 08:00. La versión 4 (con camas y sacos, y respaldo antes de migrar) se cierra en el paso 6.

## Cama y muerte (hecho, `scripts/rest.gd`, `world.rest`) · valores (supuesto)
- Dormir no exige hogar; fijar la reaparición sí. Dormir se interrumpe al recibir daño o alejarse 2 m.
- El saco solo lo recoge su dueño, al pasar a 1,2 m.
- El guardado es versión 4: `clock0`, `difficulty`, `beds`, `sacks`. Antes de migrar se deja `mundo.v3.bak`.
