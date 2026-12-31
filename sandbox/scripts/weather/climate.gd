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

# ------------------------------------------------------------------ hemisferios (MUNDO_V3.md §3; solo gen >= 3)
## Plano de ese punto (0 superficie). En v1/v2 no hay más que la superficie.
func plane(x: float, z: float) -> int:
	var wg := world.wg
	return 0 if wg == null or wg.gen < 3 else wg.plane_of(x, z)

## A cielo abierto: fuera de aquí no hay clima, sucesos, rayos, lluvia ni partículas.
func outdoors(x: float, z: float) -> bool:
	return plane(x, z) == 0

## Bajo tierra (planos 1-4) e interiores (8) no hay estación; el fondo del mar (5-7) sigue la de su costa.
func has_season(x: float, z: float) -> bool:
	return not Weather.data["hemisferios"]["planos_fijos"].has(str(plane(x, z)))

## Latitud de la superficie que hay sobre ese punto: negativa = norte, positiva = sur, 0 en v1/v2.
func latitude_at(x: float, z: float) -> float:
	var wg := world.wg
	if wg == null or wg.gen < 3:
		return 0.0
	return wg.latitude(wg.to_plane(x, z, 0)[1])

func _central(x: float, z: float) -> bool:
	var wg := world.wg
	return wg != null and wg.gen >= 3 and absf(latitude_at(x, z)) < float(Weather.data["hemisferios"]["central_m"])

## Estación en ese punto: norte = calendario, sur = +2, franja central y bajo tierra = primavera.
func season_at(x: float, z: float) -> int:
	if forced_season >= 0:
		return forced_season
	if world.wg == null or world.wg.gen < 3:
		return season()
	if not has_season(x, z) or _central(x, z):
		return 0
	return (season() + 2) % 4 if latitude_at(x, z) > 0.0 else season()

## Sucesos de hoy en ese punto.
func events_at(x: float, z: float) -> Array:
	if world.wg == null or world.wg.gen < 3:
		return events()
	if not outdoors(x, z):
		return []
	if forced_events != null:
		return forced_events
	if _central(x, z) or season_at(x, z) != 1:
		return []
	# el verano del sur cae dos estaciones más tarde en el calendario
	var day := world.clock.day() + (2 * season_days if latitude_at(x, z) > 0.0 else 0)
	return Weather.events_for(world.seed_value, day, season_days)

## Cuánto pesa la estación local frente a la primavera central (0..1, entre los 20 y los 25 km).
func _season_weight(x: float, z: float) -> float:
	if world.wg == null or world.wg.gen < 3 or forced_season >= 0:
		return 1.0
	var h: Dictionary = Weather.data["hemisferios"]
	return clampf(inverse_lerp(float(h["central_m"]), float(h["mezcla_m"]), absf(latitude_at(x, z))), 0.0, 1.0)

## Estación del calendario común (la del norte). Para lo que depende del sitio: season_at.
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
	if plane(x, z) in [5, 6, 7]:
		return "costa"
	if wg.gen >= 2:
		return Weather.zone_of(wg.region_at(floori(x), floori(z)))
	match String(wg.biome_ids[wg.biome_index(floori(x), floori(z))]):
		"nieve":
			return "fria"
		"playa":
			return "costa"
	return "templada"

func state(x: float, z: float) -> String:
	if not outdoors(x, z):
		return "despejado"
	if forced_state != "":
		return forced_state
	var res := Weather.state_for(world.seed_value, Weather.block_at(world.game_time - world.clock.zero),
		Weather.cell_of(x, z), zone(x, z), season_at(x, z))
	# en sequía no llueve: las nubes pasan de largo (supuesto)
	return "nublado" if res in ["lluvia", "tormenta"] and drought(x, z) else res

## Sucesos de hoy según el calendario común. Para lo que depende del sitio: events_at.
func events() -> Array:
	if forced_events != null:
		return forced_events
	if season() != 1:
		return []
	return Weather.events_for(world.seed_value, world.clock.day(), season_days)

func drought(x: float, z: float) -> bool:
	return "sequia" in events_at(x, z)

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
	var x := t.x + 0.5
	var z := t.y + 0.5
	var res := float(Weather.data[type][Weather.season_name(season_at(x, z))])
	if drought(x, z) and not watered(t):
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
	var now := events_at(world.focus_x, world.focus_z)
	for id in EVENT_TEXT:
		if (id in now) != (id in _told):
			world.message.emit(EVENT_TEXT[id][0 if id in now else 1])
	_told = now.duplicate()

func wind(x: float, z: float) -> int:
	if not outdoors(x, z):
		return 0
	return Weather.wind_for(world.seed_value, Weather.block_at(world.game_time - world.clock.zero), Weather.cell_of(x, z))

## Temperatura al aire libre en ese punto, sin abrigo, fuego ni techo.
func temperature(x: float, z: float) -> float:
	var p := plane(x, z)
	var fixed: Dictionary = Weather.data["hemisferios"]["planos_fijos"]
	if fixed.has(str(p)):
		return float(fixed[str(p)])
	var zn := zone(x, z)
	var s := season_at(x, z)
	var k := _season_weight(x, z)
	if p != 0:      # fondo del mar: la de la costa, sin cielo (ni hora, ni tiempo, ni viento)
		var row: Array = Weather.data["temperatura"][zn]
		return lerpf(float(row[0]), float(row[s]), k)
	var st := state(x, z)
	var night := Clock.is_night(world.hora)
	var w := wind(x, z)
	var res := Weather.temperature(zn, s, st, night, w)
	if "ola_calor" in events_at(x, z):
		res += float(Weather.data["sucesos"]["ola_calor"]["grados"])
	if k < 1.0:      # franja central: primavera sin heladas, fundida con la estación local
		res = lerpf(maxf(0.0, Weather.temperature(zn, 0, st, night, w)), res, k)
	return res

## Cuánto ven (y ve cualquiera) y cuánto oyen con el tiempo que hace en ese punto.
func sight_mult(x: float, z: float) -> float:
	return float(Weather.data["vista"].get(state(x, z), 1.0))

func hearing_mult(x: float, z: float) -> float:
	return float(Weather.data["oido"].get(state(x, z), 1.0))
