# © 2026 Byleem Codex.
class_name Climate
extends Node
## El tiempo que hace ahora (hijo de World). No manda nada por red: sale de semilla, hora y lugar.

var world: World
var season_days := 7              # 5, 7 o 10; se guarda con el mundo
var forced_state := ""            # pruebas y capturas
var forced_season := -1
var forced_events: Variant = null      # Array en pruebas y capturas
var forced_wind := Vector2.ZERO
var _told: Array = []
var _told_t := 0.0

const EVENT_TEXT := {
	"ola_calor": ["Empieza una ola de calor: bebe y busca sombra.", "Ha pasado la ola de calor."],
	"sequia": ["Empieza una sequía: los huertos lejos de un pozo rinden la mitad y el fuego corre más.", "Ha terminado la sequía."],
}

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
	var res := Weather.state_for(world.seed_value, Weather.block_at(world.game_time - world.clock.zero),
		Weather.cell_of(x, z), zone(x, z), season())
	# en sequía no llueve: las nubes pasan de largo (supuesto)
	return "nublado" if res in ["lluvia", "tormenta"] and drought() else res

## Sucesos de hoy.
func events() -> Array:
	if forced_events != null:
		return forced_events
	if season() != 1:
		return []
	return Weather.events_for(world.seed_value, world.clock.day(), season_days)

func drought() -> bool:
	return "sequia" in events()

func wind_dir(x: float, z: float) -> Vector2:
	if forced_wind != Vector2.ZERO:
		return forced_wind
	return Weather.wind_dir_for(world.seed_value, Weather.block_at(world.game_time - world.clock.zero), Weather.cell_of(x, z))

## Cuánto se anda hacia `dir` en ese punto: en la ventisca, contra el viento frena.
func move_mult(x: float, z: float, dir: Vector2) -> float:
	if dir == Vector2.ZERO or state(x, z) != "ventisca":
		return 1.0
	return 1.0 - float(Weather.data["ventisca_freno"]) * maxf(0.0, -dir.normalized().dot(wind_dir(x, z)))

## Lo que crece un huerto o invernadero en esa casilla (1 = normal). El pozo cubierto cercano lo libra de la sequía.
func crop_mult(type: String, t: Vector2i) -> float:
	var res := float(Weather.data[type][season_name()])
	if drought() and not watered(t):
		res *= float(Weather.data["sucesos"]["sequia"]["huerto"])
	return res

func watered(t: Vector2i) -> bool:
	var r := float(Weather.data["pozo_m"])
	for dz in range(-ceili(r), ceili(r) + 1):
		for dx in range(-ceili(r), ceili(r) + 1):
			if Vector2(dx, dz).length() <= r and world.get_bld(t + Vector2i(dx, dz)).get("type", "") == "pozo_cubierto":
				return true
	return false

## Avisa al empezar y terminar un suceso (cada equipo lo calcula; no se manda nada).
func _process(delta: float) -> void:
	if world == null or not world.started or world.sky != self:
		return
	_told_t -= delta
	if _told_t > 0.0:
		return
	_told_t = 1.0
	var now := events()
	for id in EVENT_TEXT:
		if (id in now) != (id in _told):
			world.message.emit(EVENT_TEXT[id][0 if id in now else 1])
	_told = now.duplicate()

func wind(x: float, z: float) -> int:
	return Weather.wind_for(world.seed_value, Weather.block_at(world.game_time - world.clock.zero), Weather.cell_of(x, z))

## Temperatura al aire libre en ese punto, sin abrigo, fuego ni techo.
func temperature(x: float, z: float) -> float:
	var res := Weather.temperature(zone(x, z), season(), state(x, z), Clock.is_night(world.hora), wind(x, z))
	if "ola_calor" in events():
		res += float(Weather.data["sucesos"]["ola_calor"]["grados"])
	return res

## Cuánto ven (y ve cualquiera) y cuánto oyen con el tiempo que hace en ese punto.
func sight_mult(x: float, z: float) -> float:
	return float(Weather.data["vista"].get(state(x, z), 1.0))

func hearing_mult(x: float, z: float) -> float:
	return float(Weather.data["oido"].get(state(x, z), 1.0))
