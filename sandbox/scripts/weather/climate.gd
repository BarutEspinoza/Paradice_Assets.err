# © 2026 Byleem Codex.
class_name Climate
extends Node
## El tiempo que hace ahora (hijo de World). No manda nada por red: sale de semilla, hora y lugar.

var world: World
var season_days := 7              # 5, 7 o 10; se guarda con el mundo
var forced_state := ""            # pruebas y capturas
var forced_season := -1

func season() -> int:
	if forced_season >= 0:
		return forced_season
	return Weather.season_of(world.clock.day(), season_days)

func season_name() -> String:
	return Weather.season_name(season())

func zone(x: float, z: float) -> String:
	var wg := world.wg
	if wg == null:
		return "templada"
	if wg.gen >= 2:
		return Weather.zone_of(wg.region_at(floori(x), floori(z)))
	match String(wg.biome_ids[wg.biome_index(floori(x), floori(z))]):
		"nieve":
			return "fria"
		"playa":
			return "costa"
	return "templada"

func state(x: float, z: float) -> String:
	if forced_state != "":
		return forced_state
	return Weather.state_for(world.seed_value, Weather.block_at(world.game_time - world.clock.zero),
		Weather.cell_of(x, z), zone(x, z), season())

func wind(x: float, z: float) -> int:
	return Weather.wind_for(world.seed_value, Weather.block_at(world.game_time - world.clock.zero), Weather.cell_of(x, z))

## Temperatura al aire libre en ese punto, sin abrigo, fuego ni techo.
func temperature(x: float, z: float) -> float:
	return Weather.temperature(zone(x, z), season(), state(x, z), Clock.is_night(world.hora), wind(x, z))

## Cuánto ven (y ve cualquiera) y cuánto oyen con el tiempo que hace en ese punto.
func sight_mult(x: float, z: float) -> float:
	return float(Weather.data["vista"].get(state(x, z), 1.0))

func hearing_mult(x: float, z: float) -> float:
	return float(Weather.data["oido"].get(state(x, z), 1.0))
