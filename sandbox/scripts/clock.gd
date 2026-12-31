# © 2026 Byleem Codex.
class_name Clock
extends Node
## Reloj del mundo (hijo de World). Un día = 24 min reales: 1 s real = 1 min de juego. Luz de 06:00 a 20:00.
## La hora sale de world.game_time, que lleva el servidor; los clientes lo avanzan solos y se corrigen.

const DAY_S := 1440.0        # segundos reales de un día de juego
const START_H := 8.0         # hora a la que empieza un mundo
const DAWN := 6.0
const DUSK := 18.0
const NIGHT := 20.0
const SYNC_S := 5.0

var world: World
var zero := 0.0              # game_time que corresponde a la hora de inicio del día 1
var _acc := 0.0

static func hour_at(t: float) -> float:
	return fposmod(START_H + t * 24.0 / DAY_S, 24.0)

## Día 1, 2, 3...: cambia a las 06:00, así la noche entera pertenece al día en que empezó.
static func day_at(t: float) -> int:
	return floori((START_H - DAWN + t * 24.0 / DAY_S) / 24.0) + 1

static func is_night(h: float) -> bool:
	return h < DAWN or h >= NIGHT

static func is_dusk(h: float) -> bool:
	return h >= DUSK and h < NIGHT

func hour() -> float:
	return hour_at(world.game_time - zero)

func day() -> int:
	return maxi(day_at(world.game_time - zero), 1)

func _process(delta: float) -> void:
	if world == null or not world.started:
		return
	if not multiplayer.is_server():
		world.game_time += delta
		return
	_acc += delta
	if _acc >= SYNC_S and world._has_remote():
		_acc = 0.0
		cl_time.rpc(world.game_time, zero, world.sky.season_days)

## Manda la hora a quien acaba de entrar.
func send(peer: int) -> void:
	if peer != multiplayer.get_unique_id():
		cl_time.rpc_id(peer, world.game_time, zero, world.sky.season_days)

@rpc("authority", "call_remote", "reliable")
func cl_time(t: float, z: float, days: int) -> void:
	world.game_time = t
	zero = z
	world.sky.season_days = days      # de él salen la estación, el hielo y los sucesos
