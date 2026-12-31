# © 2026 Byleem Codex.
# Viaje con rumbo: acelerar 2 horas = esperarlas, acuerdo de todos (D23), interrupciones, brújula sin coordenadas, guardado.
#   godot --headless --path . -s tests/test_viaje.gd      (espera 2 horas de juego de verdad: unos 3 minutos)
extends SceneTree

const PORT := 17890
# tolerancias de «acelerar = esperar»
const TOL_POS := 0.03     # fracción de la distancia recorrida (más 3 m)
const TOL_FOOD := 0.3     # puntos de hambre
const TOL_TIME := 0.5     # s de simulación (= minutos de juego)
const TOL_FUEL := 0.3     # unidades del doble
var fails := 0
var srv: Node
var cli: Node
var w: World
var cw: World
var sp: Player       # jugador del anfitrión
var cp: Player       # jugador del cliente
var sid := 1
var cid := 0
var msgs: Array = []

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func make_main(nm: String) -> Node:
	var m: Node = load("res://main.tscn").instantiate()
	m.name = nm
	m.show_menu = false
	m.render_enabled = false
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + nm))
	root.add_child(m)
	return m

func wait_until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func wait_secs(s: float) -> void:
	await wait_until(func(): return false, s)

func setup_game(world_name: String) -> void:
	SaveStore.root = "user://pruebas_%s_%d" % [world_name, Time.get_ticks_usec()]
	seed(7)
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	srv.new_difficulty = "tranquila"
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, world_name)
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	w = srv.world
	cw = cli.world
	w.animals.auto_spawn = false
	w.enemies.auto_spawn = false
	w.sky.forced_season = 2
	cw.sky.forced_season = 2
	for x in [w, cw]:
		x.sky.forced_state = "despejado"
	cid = cli.local_player.peer_id
	sp = srv.local_player
	cp = cli.local_player
	cw.message.connect(func(t): msgs.append(t))

func finish() -> void:
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	cli._stop_net()
	srv._stop_net()
	quit(1 if fails > 0 else 0)

## Primera casilla de mar de esa profundidad (rodeada de agua), buscando en anillos.
func find_sea(depth: int) -> Vector2:
	var wg := w.wg
	for r in range(600, 40000, 40):
		for a in 72:
			var at := Vector2.from_angle(TAU * a / 72.0) * r
			var t := Vector2i(floori(at.x), floori(at.y))
			var s := wg.sample2(t.x, t.y)
			if s.y == WorldGen.W_SEA and s.z == depth and wg.deep_water(t.x + 0.5, t.y + 0.5):
				return Vector2(t.x + 0.5, t.y + 0.5)
	return Vector2.INF

## Doble de world.air según el contrato de la etapa 8.
class AirDouble extends Node:
	var c := {"id": 7, "kind": "globo", "pos": Vector2.ZERO, "alt": 2, "vel": Vector2(3, 0), "fuel": 100.0, "cargo": [], "aboard": []}
	var running := false
	var held := false
	func crafts() -> Array: return [7]
	func craft(_id: int) -> Dictionary: return c
	func craft_of(peer: int) -> int: return 7 if peer in c["aboard"] else -1
	func wind(_p: Vector2, _alt: int, _t: float) -> Vector2: return Vector2(3, 0)
	func moored(_id: int) -> bool: return held
	func advance(_id: int, s: float) -> void:
		if running:
			c["pos"] += c["vel"] * s
			c["fuel"] = maxf(0.0, c["fuel"] - 0.1 * s)
	func _process(delta: float) -> void: advance(7, delta)

var air: AirDouble
var bid := 0

func _initialize() -> void:
	World.new_gen = 2
	_run()

func boat() -> Dictionary:
	return w.boats.boats[bid]

## Mar hondo con `len` metros de agua por delante en alguno de los 8 rumbos: [punto, rumbo].
func find_run(length: float) -> Array:
	var wg := w.wg
	for r in range(600, 40000, 100):
		for a in 36:
			var at := Vector2.from_angle(TAU * a / 36.0) * r
			if not wg.deep_water(at.x, at.y):
				continue
			for d in 8:
				var dir: Vector2 = w.voyage.heading(d)
				var clear := true
				var x := -40.0
				while x <= length and clear:
					var q: Vector2 = at + dir * x
					clear = not wg.outside(q.x, q.y) and wg.liquid(q.x, q.y)
					x += 2.0
				if clear:
					return [at, d]
	return []

## Barco en su sitio, el cliente al timón y el anfitrión de pasajero, a la hora t0.
func place(at: Vector2, t0: float) -> void:
	w.voyage.interrupt("recolocar")
	w.boats.leave(cid)
	w.boats.leave(sid)
	await wait_secs(0.4)
	boat()["x"] = at.x
	boat()["z"] = at.y
	boat()["anchored"] = true
	w.game_time = t0
	cw.game_time = t0
	w.boats.share()
	cp.teleport(at.x, at.y)
	sp.teleport(at.x, at.y)
	await wait_secs(0.8)
	cw.boats.ask("srv_board", [bid])
	await wait_until(func(): return cp.ride.get("type", "") == "boat", 3.0)
	await wait_secs(0.5)
	w.boats.ask("srv_board", [bid])
	await wait_until(func(): return boat()["riders"].size() == 2 and sp.ride.get("type", "") == "boat", 3.0)
	await wait_secs(0.8)

func food(v: float) -> void:
	sp.food = v
	cp.food = v

func snap() -> Dictionary:
	var at := Vector2(boat()["x"], boat()["z"])
	var forced := w.sky.forced_state
	w.sky.forced_state = ""
	var sky := [w.sky.state(at.x, at.y), w.sky.wind(at.x, at.y), w.sky.wind_dir(at.x, at.y), w.sky.season_at(at.x, at.y), w.clock.day()]
	w.sky.forced_state = forced
	return {"pos": at, "time": w.game_time, "sf": sp.food, "cf": cp.food, "sky": sky, "fuel": air.c["fuel"], "air": air.c["pos"]}

## Acuerdo de los dos y viaje en marcha.
func start_travel(dir: int, span: String) -> bool:
	cw.voyage.ask("srv_propose", [dir, span])
	await wait_until(func(): return w.voyage.state.get("phase", "") == "voto", 3.0)
	w.voyage.ask("srv_vote", [true])
	return await wait_until(func(): return w.voyage.active() and cw.voyage.active(), 3.0)

func stopped() -> bool:
	return await wait_until(func(): return w.voyage.state.is_empty() and cw.voyage.state.is_empty(), 4.0)

## El reloj ha vuelto a ir normal.
func normal_clock() -> bool:
	var t0 := w.game_time
	await wait_secs(1.0)
	return w.game_time - t0 < 2.0

func texts(n: Node) -> String:
	var t := ""
	if n is Label or n is Button:
		t += n.text + " | "
	for c in n.get_children():
		if not c.is_queued_for_deletion():
			t += texts(c)
	return t

func _run() -> void:
	await setup_game("Viaje")
	w.sky.forced_state = "despejado"
	var run := find_run(1100.0)
	check(run.size() == 2, "hay mar abierto")
	var at: Vector2 = run[0]
	var dir: int = run[1]
	var h: Vector2 = w.voyage.heading(dir)
	air = AirDouble.new()
	w.add_child(air)
	w.voyage.air_double = air
	bid = 1
	var cargo: Array = []
	cargo.resize(30)
	cargo[0] = {"id": "tronco", "n": 9}
	w.boats.boats[bid] = {"k": "velero", "x": at.x, "z": at.y, "yaw": 0.0, "cargo": cargo, "anchored": true, "riders": []}
	w.boats._next = 2
	w.boats.share()
	const T0 := 100.0
	await place(at, T0)

	print("-- acuerdo (D23)")
	cw.voyage.ask("srv_propose", [dir, "2h"])
	await wait_secs(1.0)
	check(w.voyage.state.get("phase", "") == "voto" and not w.voyage.active(), "con un solo sí no arranca")
	var t := w.game_time
	var x := Vector2(boat()["x"], boat()["z"])
	await wait_secs(1.5)
	check(w.game_time - t < 2.5 and Vector2(boat()["x"], boat()["z"]).distance_to(x) < 0.5, "sin acuerdo ni corre el reloj ni se mueve")
	check(texts(w.voyage.panel).contains("propone acelerar"), "el anfitrión ve la propuesta")
	w.voyage.ask("srv_vote", [false])
	check(await stopped() and await normal_clock(), "un no la anula")
	w.voyage.ask("srv_propose", [dir, "2h"])
	await wait_secs(0.5)
	check(w.voyage.state.get("phase", "") == "voto" and not w.voyage.active(), "proponga quien proponga, hacen falta los dos")
	cw.voyage.ask("srv_stop")
	check(await stopped(), "cancelar")
	w.boats.leave(cid)
	await wait_secs(0.4)
	cw.voyage.ask("srv_propose", [dir, "2h"])
	await wait_secs(0.5)
	check(w.voyage.state.is_empty(), "desde tierra o agua no se propone")

	print("-- esperar 2 horas (timonel a mano)")
	await place(at, T0)
	air.c["aboard"] = []
	air.c["pos"] = Vector2.ZERO
	air.c["fuel"] = 100.0
	food(80.0)
	air.running = true
	var t_start := w.game_time
	cp.injected_dir = h
	await wait_until(func(): return w.game_time >= t_start + 120.0, 150.0)
	cp.injected_dir = Vector2.ZERO
	air.running = false
	var waited := snap()
	waited["time"] -= t_start
	var sky_w: Array = waited["sky"]
	var d_w: float = waited["pos"].distance_to(at)

	print("-- acelerar 2 horas")
	await place(at, T0)
	air.c["pos"] = Vector2.ZERO
	air.c["fuel"] = 100.0
	food(80.0)
	air.running = true
	t_start = w.game_time
	var real0 := Time.get_ticks_msec()
	check(await start_travel(dir, "2h"), "con los dos de acuerdo arranca")
	check(await wait_until(func(): return not w.voyage.active(), 20.0), "termina solo")
	air.running = false
	var fast := snap()
	fast["time"] -= t_start
	var secs := (Time.get_ticks_msec() - real0) / 1000.0
	check(secs < 15.0, "en %.1f s reales" % secs)
	await wait_secs(0.5)
	check(d_w > 300.0 and fast["pos"].distance_to(waited["pos"]) <= d_w * TOL_POS + 3.0,
		"posición: %.1f m esperando, %.1f acelerando, separación %.1f" % [d_w, fast["pos"].distance_to(at), fast["pos"].distance_to(waited["pos"])])
	check(absf(fast["time"] - waited["time"]) <= TOL_TIME, "reloj: %.2f / %.2f" % [waited["time"], fast["time"]])
	check(absf(fast["sf"] - waited["sf"]) <= TOL_FOOD and waited["sf"] < 76.0, "hambre del anfitrión: %.2f / %.2f" % [waited["sf"], fast["sf"]])
	check(absf(fast["cf"] - waited["cf"]) <= TOL_FOOD and waited["cf"] < 76.0, "hambre del cliente: %.2f / %.2f" % [waited["cf"], fast["cf"]])
	check(fast["sky"] == sky_w, "clima y estación: %s / %s" % [str(sky_w), str(fast["sky"])])
	check(absf(fast["fuel"] - waited["fuel"]) <= TOL_FUEL and fast["air"].distance_to(waited["air"]) <= 6.0,
		"nave del aire (doble): combustible %.2f / %.2f, posición %.1f / %.1f" % [waited["fuel"], fast["fuel"], waited["air"].x, fast["air"].x])
	check(Vector2(cp.px, cp.pz).distance_to(Vector2(boat()["x"], boat()["z"])) < 1.0 and absf(cw.game_time - w.game_time) < 1.0, "el cliente acaba en el barco y con la misma hora")
	check(boat()["cargo"][0]["n"] == 9, "la carga intacta")
	var x1 := Vector2(boat()["x"], boat()["z"])
	cp.injected_dir = -h
	await wait_secs(1.5)
	cp.injected_dir = Vector2.ZERO
	check(Vector2(boat()["x"], boat()["z"]).distance_to(x1) > 2.0, "después el timonel vuelve a mandar")

	print("-- interrupciones")
	await place(at, T0)
	await start_travel(dir, "1d")
	await wait_secs(0.5)
	w.voyage.interrupt("¡Piratas!")
	check(await stopped() and await normal_clock(), "un aviso externo detiene el reloj")
	await place(at, T0)
	await start_travel(dir, "1d")
	await wait_secs(0.5)
	w.sky.forced_state = "tormenta"
	check(await stopped() and await normal_clock(), "la tormenta detiene el reloj")
	cw.voyage.ask("srv_propose", [dir, "2h"])
	await wait_secs(0.5)
	check(w.voyage.state.is_empty(), "en plena tormenta no se arranca")
	w.sky.forced_state = "despejado"
	await place(at, T0)
	w.voyage._next = w.voyage.travelled + 30.0
	w.voyage._last_soft = -INF
	var t2 := w.game_time
	await start_travel(dir, "1d")
	check(await stopped() and w.game_time - t2 < 60.0 and msgs.any(func(m): return m in w.voyage.cfg["sucesos"]), "un avistamiento detiene el reloj")
	check(w.voyage._next - w.voyage.travelled >= 6 * 60.0 - 1.0, "el siguiente, a 6 horas o más")
	await place(at, T0)
	await start_travel(dir, "1d")
	cw.voyage.ask("srv_stop")
	check(await stopped() and await normal_clock(), "cualquiera puede pararlo")
	await place(at, T0)
	await start_travel(dir, "1d")
	cw.boats.ask("srv_leave")
	check(await stopped(), "si alguien baja, se detiene")
	await place(at, T0)
	var shore := at
	for i in 4000:
		if not w.wg.liquid(shore.x, shore.y):
			break
		shore += h
	if not w.wg.liquid(shore.x, shore.y):
		boat()["x"] = shore.x - h.x * 40.0
		boat()["z"] = shore.y - h.y * 40.0
		await wait_secs(1.0)
		await start_travel(dir, "1d")
		check(await stopped() and w.wg.liquid(boat()["x"], boat()["z"]) and msgs.any(func(m): return m.contains("Tierra")), "con tierra delante para sin encallar")

	print("-- aire (doble)")
	await place(at, T0)
	w.boats.leave(cid)
	w.boats.leave(sid)
	await wait_secs(0.4)
	air.c["aboard"] = [cid]
	air.c["pos"] = Vector2(cp.px, cp.pz)
	air.c["vel"] = Vector2.ZERO
	air.c["fuel"] = 12.0
	air.running = true
	t2 = w.game_time
	await start_travel(2, "1d")
	check(await stopped() and air.c["fuel"] <= 5.0 and air.c["fuel"] > 0.0 and w.game_time - t2 < 120.0, "combustible casi agotado (%.1f)" % air.c["fuel"])
	air.c["fuel"] = 100.0
	await start_travel(2, "1d")
	await wait_secs(0.4)
	air.c["alt"] = 0
	check(await stopped() and await normal_clock(), "al tomar tierra, llegada")
	air.held = true
	cw.voyage.ask("srv_propose", [2, "2h"])
	await wait_secs(0.5)
	check(w.voyage.state.is_empty(), "amarrada no viaja")

	print("-- brújula sin coordenadas")
	air.held = false
	air.c["alt"] = 2
	cw.voyage.air_double = air
	cw.voyage.panel.open()
	var ui := texts(cw.voyage.panel)
	check(ui.contains("NE") and ui.contains("Acelerar: 2 horas") and RegEx.create_from_string("[XZ] -?\\d").search(ui) == null, "rumbo por brújula")
	check(not cli.hud.dbg_lbl.visible, "el HUD no enseña coordenadas")
	cw.voyage.panel.close()

	print("-- guardado")
	var data := w.save_dict()
	check(data.has("travel") and data["travel"]["travelled"] > 0.0, "la partida guarda `travel`")
	data.erase("travel")
	check(SaveStore.save("ViajeCopia", data), "se guarda sin ella")
	cli._stop_net()
	srv._stop_net()
	srv._clear_players()
	await wait_secs(0.3)
	srv.start_solo(2024, 62500.0, "Anfitrion", Color.RED, "ViajeCopia")
	w = srv.world
	await wait_secs(0.5)
	sp = srv.local_player
	check(w.voyage.travelled == 0.0 and w.voyage.state.is_empty() and w.boats.boats.has(bid), "carga sin `travel`")
	w.enemies.auto_spawn = false
	w.sky.forced_state = "despejado"
	sp.teleport(at.x, at.y)
	boat()["x"] = at.x
	boat()["z"] = at.y
	await wait_secs(0.8)
	w.boats.ask("srv_board", [bid])
	await wait_secs(0.8)
	var t3 := w.game_time
	w.voyage.ask("srv_propose", [dir, "2h"])
	await wait_secs(1.0)
	check(w.voyage.active() and w.game_time - t3 > 10.0, "en solitario arranca sin preguntar")
	w.voyage.ask("srv_stop")
	finish()
