# © 2026 Byleem Codex.
extends Node
## Rumbo fijo y tiempo acelerado (world.voyage; world.travel() ya es el traslado). Manda el anfitrión. Acelerar es simular lo mismo en menos rato:
## se repite world.sim_step en trozos cortos, se mueve el barco como lo haría su timonel y a cada equipo se le
## manda el tiempo de más para su hambre y su frío. Solo arranca si aceptan todos los conectados (D23).
## El aire (world.air) va dentro de world.sim_step y se pone al día con game_time: no se le adelanta aparte.
## Solo el doble de las pruebas, que avanza en su _process, recibe aquí el tiempo de más.
## Números en data/viaje.json. Sin class_name: se usa con preload.

const Ventana := preload("res://scripts/travel/panel.gd")
const NET_S := 0.1
const NAMES := ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]      # norte = -z, como el minimapa

static var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/viaje.json"))

var world: World
var air_double: Node = null      # pruebas: ocupa el sitio de world.air
var state: Dictionary = {}       # {} o {phase: "voto"|"viaje", by, kind, vid, dir, span, left, yes, need, aboard}
var travelled := 0.0             # s de simulación viajados; de aquí salen los sucesos (D22)
var _next := -1.0
var _last_soft := -INF
var _count := 0
var _extra := 0.0                # tiempo de más aún sin mandar
var _net_t := 0.0
var _storm := false
var _head_wind := false
var panel: CanvasLayer

static func heading(i: int) -> Vector2:
	return Vector2.UP.rotated(posmod(i, 8) * PI / 4.0)

func _ready() -> void:
	panel = Ventana.new()
	panel.travel = self
	add_child(panel)

func air() -> Node:
	if air_double != null:
		return air_double
	var a: Variant = world.get("air")
	return a if a is Node else null

func active() -> bool:
	return state.get("phase", "") == "viaje"

## ¿Lleva el viaje ese barco? Mientras tanto no manda el timonel.
func sails(bid: int) -> bool:
	return active() and state["kind"] == "barco" and state["vid"] == bid

func panel_open() -> bool:
	return panel != null and panel.modal()

## [tipo, id] del vehículo en el que va ese jugador, o [] si va a pie.
func vehicle_of(peer: int) -> Array:
	var bid := world.boats.boat_of(peer)
	if bid != 0:
		return ["barco", bid]
	var a := air()
	if a != null and int(a.craft_of(peer)) != -1:
		return ["aire", int(a.craft_of(peer))]
	return []

func clear() -> void:
	state = {}
	travelled = 0.0
	_next = -1.0
	_last_soft = -INF
	_count = 0
	_extra = 0.0
	if panel != null:
		panel.close()

func save_data() -> Dictionary:
	return {"travelled": travelled, "next": _next, "last": _last_soft, "n": _count}

## Un viaje en marcha no se guarda: al cargar, el reloj va normal y hay que volver a acordarlo.
func load_state(d: Dictionary) -> void:
	clear()
	travelled = float(d.get("travelled", 0.0))
	_next = float(d.get("next", -1.0))
	_last_soft = float(d.get("last", -INF))
	_count = int(d.get("n", 0))

# ------------------------------------------------------------------ peticiones
func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func _peers(without: int = 0) -> Array:
	var res: Array = []
	for p in Boats.players_of(world):
		if p.peer_id != without and not p.is_queued_for_deletion():
			res.append(p.peer_id)
	return res

@rpc("any_peer", "call_remote", "reliable")
func srv_propose(dir: int, span: String) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server() or not cfg["tramos"].has(span):
		return
	var id := world._sender()
	var v := vehicle_of(id)
	if not state.is_empty():
		_msg(id, "Ya hay un viaje en marcha o a la espera.")
		return
	if v.is_empty():
		_msg(id, "Hay que ir a bordo para marcar el rumbo.")
		return
	var why := _blocked(v[0], v[1])
	if why != "":
		_msg(id, why)
		return
	state = {"phase": "voto", "by": id, "name": world.names.get(id, "?"), "kind": v[0], "vid": v[1],
		"dir": posmod(dir, 8), "span": span, "left": 0.0, "yes": [id], "need": _peers(), "aboard": []}
	_check_votes()

@rpc("any_peer", "call_remote", "reliable")
func srv_vote(yes: bool) -> void:
	if not world.guard.admit(false):
		return
	if not multiplayer.is_server() or state.get("phase", "") != "voto":
		return
	var id := world._sender()
	if not id in state["need"]:
		return
	if not yes:
		stop("%s prefiere no acelerar." % world.names.get(id, "?"))
		return
	if not id in state["yes"]:
		state["yes"].append(id)
	_check_votes()

## Cualquiera puede parar.
@rpc("any_peer", "call_remote", "reliable")
func srv_stop() -> void:
	if not world.guard.admit(false):
		return
	if multiplayer.is_server() and not state.is_empty():
		stop("%s ha parado el viaje." % world.names.get(world._sender(), "?"))

func _check_votes() -> void:
	if state["need"].all(func(i): return i in state["yes"]):
		_start()
	else:
		_publish()

func _start() -> void:
	var why := _blocked(state["kind"], state["vid"])
	if why != "":
		stop(why)
		return
	var span: String = state["span"]
	var hours := float(cfg["tramos"][span])
	if span == "amanecer":
		hours = fposmod(Clock.DAWN - world.clock.hour(), 24.0)
		if hours < 0.05:
			hours = 24.0
	state["phase"] = "viaje"
	state["left"] = hours * Clock.DAY_S / 24.0
	state["aboard"] = _aboard()
	var at := _pos()
	_storm = false
	_head_wind = _against(at)
	if _next < 0.0:
		_next = travelled + _interval()
	if state["kind"] == "barco":
		world.boats.boats[state["vid"]]["anchored"] = false
		world.boats.share()
	elif _ship(state["vid"]):      # el dirigible pone rumbo y sus hélices en marcha
		var d: Dictionary = air().craft(state["vid"])
		d["rumbo"] = state["dir"]
		d["marcha"] = true
		air().share()
	_extra = 0.0
	_publish()

## Por qué no se puede acelerar ahora ("" = se puede).
func _blocked(kind: String, vid: int) -> String:
	var at := Vector2.ZERO
	if kind == "barco":
		if not world.boats.boats.has(vid):
			return "Ya no hay barco."
		var b: Dictionary = world.boats.boats[vid]
		at = Vector2(b["x"], b["z"])
		if not world.wg.liquid(at.x, at.y):
			return "El barco está atrapado en el hielo."
	else:
		var a := air()
		if a == null:
			return "No hay nave."
		var c: Dictionary = a.craft(vid)
		if c.is_empty() or a.moored(vid) or int(c.get("alt", 0)) <= 0:
			return "Primero hay que despegar y soltar amarras."
		if _ship(vid) and int(c["npc_n"]) == 0:
			return "Sin tripulación no avanza."
		if _ship(vid) and int(c["goal"]) <= 0:
			return "Primero hay que despegar y soltar amarras."
		if float(c.get("fuel", 0.0)) <= float(cfg["combustible_aviso"]):
			return "Queda muy poco combustible."
		at = c["pos"]
	if world.sky.state(at.x, at.y) == "tormenta":
		return "En plena tormenta no se acelera: hay que maniobrar."
	return _danger(at)

func _ship(vid: int) -> bool:
	var a := air()
	return a != null and Dirigible.is_kind(a.craft(vid).get("kind", ""))

func _danger(at: Vector2) -> String:
	if world.raids.phase != "":
		return "¡Están asaltando tu casa!"
	var r := float(cfg["peligro_m"])
	if world.enemies.near(at, r) or Boats.players_of(world).any(func(p): return world.enemies.near(Vector2(p.px, p.pz), r)):
		return "Hay enemigos cerca."
	return ""

# ------------------------------------------------------------------ parar
## Detiene el reloj acelerado (o la votación). También lo usan otros sucesos: piratas, avistamientos.
func interrupt(why: String) -> void:
	if multiplayer.is_server() and not state.is_empty():
		stop(why)

func stop(why: String) -> void:
	var was := state
	_flush()
	state = {}
	if was.get("phase", "") == "viaje" and was["kind"] == "barco" and world.boats.boats.has(was["vid"]):
		var b: Dictionary = world.boats.boats[was["vid"]]
		for id in b["riders"]:
			world.boats._synced.erase(id)
			world._to(id, "cl_travel", [b["x"], b["z"]])
	_publish()
	for id in _peers():
		_msg(id, why)

func join(peer: int) -> void:
	if not state.is_empty():
		stop("Ha entrado alguien: hay que volver a acordar el viaje.")

func leave(peer: int) -> void:
	if state.is_empty():
		return
	state["need"] = _peers(peer)
	state["yes"].erase(peer)
	if state["need"].is_empty() or peer == state["by"] and not active() or active() and peer in state["aboard"]:
		stop("Alguien se ha ido: viaje detenido.")
	elif not active():
		_check_votes()

# ------------------------------------------------------------------ simulación (servidor)
## Sustituye al paso normal del mundo: sin viaje es un paso de `delta`.
func run(delta: float) -> void:
	if not active():
		world.sim_step(delta)
		return
	var total := minf(delta * float(cfg["factor"]), float(state["left"]))
	var base := delta                  # la parte que habría pasado igualmente
	while total > 0.0001 and active():
		var s := minf(total, float(cfg["paso_s"]))
		total -= s
		var real := minf(base, s)
		base -= real
		var arrived := not _move(s)
		var a := air()
		if a != null and a == air_double and s > real:
			for cid in a.crafts():
				a.advance(cid, s - real)
		world.sim_step(s)
		if not active():              # un paso del mundo puede haberlo cortado
			return
		state["left"] -= s
		travelled += s
		_extra += s - real
		var why := "Tierra a la vista: habéis llegado." if arrived else _watch()
		if why != "":
			stop(why)
	if not active():
		return
	if state["left"] <= 0.001:
		stop("Fin del tramo.")
		return
	_net_t += delta
	if _net_t >= NET_S:
		_net_t = 0.0
		_flush()

## Mueve el barco `s` segundos con su rumbo. false = hay tierra (o hielo) delante.
func _move(s: float) -> bool:
	if state["kind"] != "barco" or not world.boats.boats.has(state["vid"]):
		return true
	var b: Dictionary = world.boats.boats[state["vid"]]
	var dir := heading(state["dir"])
	var at := Vector2(b["x"], b["z"])
	var left := world.boats.speed_of(b["k"], at, dir) * s
	b["yaw"] = atan2(dir.x, dir.y)
	while left > 0.0:
		var q := at + dir * minf(left, 0.5)
		if world.wg.outside(q.x, q.y) or not world.wg.liquid(q.x, q.y):
			break
		at = q
		left -= 0.5
	b["x"] = at.x
	b["z"] = at.y
	return left <= 0.0

func _pos() -> Vector2:
	if state["kind"] == "barco":
		var b: Dictionary = world.boats.boats.get(state["vid"], {})
		return Vector2(b.get("x", 0.0), b.get("z", 0.0))
	return air().craft(state["vid"]).get("pos", Vector2.ZERO)

func _aboard() -> Array:
	var res: Array = []
	for id in _peers():
		if vehicle_of(id) == [state["kind"], state["vid"]]:
			res.append(id)
	return res

## ¿Sopla el viento en contra? Solo importa a las velas y a lo que vuela.
func _against(at: Vector2) -> bool:
	var w := Vector2.ZERO
	if state["kind"] == "barco":
		if not Boats.cfg(world.boats.boats[state["vid"]]["k"]).get("vela", false):
			return false
		w = world.sky.wind_dir(at.x, at.y)
	else:
		var c: Dictionary = air().craft(state["vid"])
		w = air().wind(at, int(c["alt"]), world.game_time)
	return w != Vector2.ZERO and w.normalized().dot(heading(state["dir"])) < float(cfg["viento_contra"])

func _interval() -> float:
	_count += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.seed_value, "viaje", _count])
	return rng.randf_range(float(cfg["suceso_min_h"]), float(cfg["suceso_max_h"])) * Clock.DAY_S / 24.0

## Lo que detiene el reloj (D22). Los avisos leves nunca van a menos de `suceso_min_h` uno de otro.
func _watch() -> String:
	if _aboard() != state["aboard"]:
		return "Alguien ha dejado el timón o la borda."
	var at := _pos()
	var why := _danger(at)
	if why != "":
		return why
	if world.sky.state(at.x, at.y) == "tormenta":
		return "¡Tormenta! Hay que maniobrar."
	if state["kind"] == "aire":
		var c: Dictionary = air().craft(state["vid"])
		if c.is_empty() or air().moored(state["vid"]) or int(c.get("alt", 0)) <= 0:
			return "La nave está en tierra: habéis llegado."
		if float(c.get("fuel", 0.0)) <= float(cfg["combustible_aviso"]):
			return "El combustible está casi agotado."
	var soft := travelled - _last_soft >= float(cfg["suceso_min_h"]) * Clock.DAY_S / 24.0
	var head := _against(at)
	var turned := head and not _head_wind
	_head_wind = head
	if soft and turned:
		_last_soft = travelled
		return "Ha cambiado el viento: ahora sopla en contra."
	if soft and travelled >= _next:
		_last_soft = travelled
		_next = travelled + _interval()
		var list: Array = cfg["sucesos"]
		return list[_count % list.size()]
	return ""

# ------------------------------------------------------------------ red y cada equipo
func _msg(id: int, t: String) -> void:
	world._to(id, "cl_msg", [t])

func _publish() -> void:
	cl_state(state.duplicate(true))
	if world._has_remote():
		cl_state.rpc(state)

## Manda el tiempo acumulado, la hora y dónde va el barco.
func _flush() -> void:
	if not active():
		return
	var boat: Array = []
	if state["kind"] == "barco" and world.boats.boats.has(state["vid"]):
		var b: Dictionary = world.boats.boats[state["vid"]]
		boat = [state["vid"], b["x"], b["z"], b["yaw"]]
	cl_step(_extra, world.game_time, state["left"], boat)
	if world._has_remote():
		cl_step.rpc(_extra, world.game_time, state["left"], boat)
	_extra = 0.0

@rpc("authority", "call_remote", "reliable")
func cl_state(s: Dictionary) -> void:
	if not multiplayer.is_server():
		state = s.duplicate(true)
	if panel != null:
		panel.refresh()

@rpc("authority", "call_remote", "reliable")
func cl_step(extra: float, t: float, left: float, boat: Array) -> void:
	if not multiplayer.is_server():
		world.game_time = t
		if not state.is_empty():
			state["left"] = left
		if not boat.is_empty():
			world.boats.cl_pos([boat])
	var p := Boats.player_of(world, multiplayer.get_unique_id())
	while extra > 0.0001 and p != null and p.hp > 0.0:
		var s := minf(extra, float(cfg["paso_s"]))
		p.tick_food(s)
		world.temp.tick(s)
		extra -= s
