# Contrato de la etapa 2
© 2026 Byleem Codex.

- **Calendario y clima** (hecho): `Weather` (`scripts/weather/estado.gd`, puro) y `world.sky` (`scripts/weather/climate.gd`):
  `season()` 0–3, `season_name()`, `zone(x,z)`, `state(x,z)`, `wind(x,z)` 0–3, `temperature(x,z)` al aire libre,
  `sight_mult(x,z)`, `hearing_mult(x,z)`. `forced_state` y `forced_season` para pruebas y capturas. Sin red: todos calculan igual.
- Estados: `despejado`, `nublado`, `lluvia`, `tormenta`, `niebla`, `nieve`, `ventisca`. Números en `data/clima.json`.
- **Aguante:** el frío y el calor solo tocan `player.weather_regen_mult`.
- **Rayos, fuego y sucesos:** los decide el servidor. Señales que expone quien los haga, en `world.fire`:
  `lightning(pos: Vector2)`, `fire_changed()`; `burning(tile: Vector2i) -> bool`. El audio y la imagen las escuchan.
- **Partículas y tinte de estación:** solo dibujo; nunca cambian la partida.
- Guardado: `season_days` ya se guarda. La versión 5 se cierra al integrar.
