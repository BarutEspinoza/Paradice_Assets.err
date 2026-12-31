# © 2026 Byleem Codex.
# Barcos: botar, subir, navegar solo por agua, pasajero, carga sin duplicados, bajar sin meterse en paredes, deriva, tormenta, guardado y pesca.
#   godot --headless --path . -s tests/test_barcos.gd
extends SceneTree

const PORT := 17814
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

func count(id: int, item: String) -> int:
	return Inv.count(w.inv[id], item)

## Cuántos hay en total: mochilas, carga y alforjas.
func total(item: String) -> int:
	var n := 0
	for id in w.inv:
		n += count(id, item)
	for b in w.boats.boats.values():
		for sl in b["cargo"]:
			if sl != null and sl["id"] == item:
				n += int(sl["n"])
	for t in w.mounts.tacks.values():
		for sl in (t["bags"] if t["bags"] != null else []):
			if sl != null and sl["id"] == item:
				n += int(sl["n"])
	return n

func hold(id: int, item: String) -> void:
	w.inv[id] = {}
	Inv.norm(w.inv[id])
	if item != "":
		w.inv[id]["s"][0] = {"id": item, "n": 1}
		if Economy.max_dur(item) > 0:
			w.inv[id]["s"][0]["d"] = Economy.max_dur(item)
	w.send_inv(id)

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

## Orilla: [punto de tierra, punto de agua a unos metros, dirección de la tierra al mar].
func find_shore() -> Array:
	var sea := find_sea(1)
	var back := -sea.normalized()
	for side in [back, back.rotated(PI / 2), back.rotated(-PI / 2), -back]:
		for i in 600:
			var q: Vector2 = sea + side * (i * 0.5)
			if Boats.walkable(w, q):
				var land: Vector2 = q + side * 0.8
				var water: Vector2 = q - side * 3.0
				if Boats.walkable(w, land) and w.wg.liquid(water.x, water.y):
					return [land, water, -side]
				break
	return []

func _initialize() -> void:
	World.new_gen = 2
	_run()

func boat() -> Dictionary:
	return w.boats.boats.values()[0] if not w.boats.boats.is_empty() else {}

func _run() -> void:
	await setup_game("Barcos")
	for x in [w, cw]:
		x.sky.forced_wind = Vector2(1, 0)
	var shore := find_shore()
	check(shore.size() == 3, "hay orilla de mar")
	var land: Vector2 = shore[0]
	var sea: Vector2 = shore[2]
	cp.teleport(land.x, land.y)
	sp.teleport(land.x, land.y)
	await wait_secs(0.8)
	cp.facing = atan2(sea.x, sea.y)
	hold(cid, "bote")
	await wait_secs(0.3)
	check(cw.explore_use(cp, "bote"), "F con el bote en la mano")
	check(await wait_until(func(): return w.boats.boats.size() == 1 and cw.boats.boats.size() == 1, 3.0) and total("bote") == 0, "se bota y deja de estar en la mochila")
	var bid: int = w.boats.boats.keys()[0]
	check(w.wg.liquid(boat()["x"], boat()["z"]), "queda en el agua")
	cw.boats.ask("srv_board", [bid])
	check(await wait_until(func(): return cp.ride.get("type", "") == "boat", 3.0), "el cliente sube")
	await wait_secs(0.6)
	w.boats.ask("srv_board", [bid])
	check(await wait_until(func(): return boat()["riders"].size() == 2 and sp.ride.get("type", "") == "boat", 3.0), "y el anfitrión de pasajero")
	await wait_secs(0.6)
	var p0 := Vector2(cp.px, cp.pz)
	cp.injected_dir = Vector2(sea.x, sea.y)
	await wait_secs(2.0)
	cp.injected_dir = Vector2.ZERO
	var run := Vector2(cp.px, cp.pz).distance_to(p0)
	check(run > 4.0 and w.wg.liquid(cp.px, cp.pz), "navega (%.1f m en 2 s)" % run)
	await wait_secs(0.6)
	check(Vector2(boat()["x"], boat()["z"]).distance_to(Vector2(cp.px, cp.pz)) < 0.5, "el barco va con el timonel")
	check(Vector2(sp.px, sp.pz).distance_to(Vector2(cp.px, cp.pz)) < 1.5, "y el pasajero con él (%.1f)" % Vector2(sp.px, sp.pz).distance_to(Vector2(cp.px, cp.pz)))
	cp.injected_dir = Vector2(-sea.x, -sea.y)
	await wait_secs(5.0)
	cp.injected_dir = Vector2.ZERO
	check(w.wg.liquid(cp.px, cp.pz), "no sube a tierra")

	print("-- viento")
	var here := Vector2(cp.px, cp.pz)
	var tail := cw.boats.speed_of("velero", here, Vector2(1, 0))
	var head := cw.boats.speed_of("velero", here, Vector2(-1, 0))
	check(tail > head + 1.0, "el velero corre más con viento de popa (%.1f / %.1f)" % [tail, head])
	check(cw.boats.speed_of("bote", here, Vector2(1, 0)) == cw.boats.speed_of("bote", here, Vector2(-1, 0)), "el bote no depende del viento")

	print("-- carga")
	hold(cid, "")
	hold(sid, "")
	w.give(cid, "tronco", 40, true)
	await wait_secs(0.3)
	for i in w.inv[cid]["s"].size():
		if w.inv[cid]["s"][i] != null:
			cw.boats.ask("srv_cargo", [bid, true, i])
	check(await wait_until(func(): return count(cid, "tronco") == 0, 3.0) and total("tronco") == 40 and boat()["cargo"].size() == 12, "12 huecos de carga")
	cw.boats.ask("srv_cargo", [bid, false, 0])
	w.boats.ask("srv_cargo", [bid, false, 0])
	await wait_secs(0.5)
	check(total("tronco") == 40 and count(cid, "tronco") + count(sid, "tronco") == 40, "los dos sacan a la vez: sin duplicados (%d)" % total("tronco"))
	for i in w.inv[cid]["s"].size():
		if w.inv[cid]["s"][i] != null:
			cw.boats.ask("srv_cargo", [bid, true, i])
	for i in w.inv[sid]["s"].size():
		if w.inv[sid]["s"][i] != null:
			w.boats.ask("srv_cargo", [bid, true, i])
	await wait_secs(0.5)
	cw.boats.ask("srv_pickup", [bid])
	await wait_secs(0.3)
	check(w.boats.boats.size() == 1, "con gente a bordo no se recoge")

	print("-- bajar")
	w.boats.ask("srv_leave")
	check(await wait_until(func(): return sp.ride.is_empty(), 3.0), "el pasajero baja en mar abierto")
	await wait_secs(0.4)
	check(w.wg.liquid(sp.px, sp.pz) or Boats.walkable(w, Vector2(sp.px, sp.pz)), "queda nadando o en tierra, no en una pared")
	w.boats.leave(cid)
	await wait_secs(0.3)
	var b := boat()
	b["x"] = shore[1].x
	b["z"] = shore[1].y
	b["anchored"] = true
	w.boats.share()
	cp.teleport(shore[1].x, shore[1].y)
	await wait_secs(0.8)
	cw.boats.ask("srv_board", [bid])
	await wait_until(func(): return cp.ride.get("type", "") == "boat", 3.0)
	await wait_secs(0.5)
	cp.injected_dir = Vector2(-sea.x, -sea.y)
	await wait_secs(3.0)
	cp.injected_dir = Vector2.ZERO
	await wait_secs(0.4)
	cw.explore_use(cp, "")
	check(await wait_until(func(): return cp.ride.is_empty(), 3.0), "F para bajar")
	await wait_secs(0.5)
	check(Boats.walkable(w, Vector2(cp.px, cp.pz)) and boat()["anchored"], "junto a la orilla baja a tierra y queda amarrado")

	print("-- deriva y tormenta")
	var deep := find_sea(3)
	b = boat()
	b["x"] = deep.x
	b["z"] = deep.y
	b["anchored"] = false
	await wait_secs(2.0)
	check(b["x"] > deep.x + 0.3, "sin ancla deriva con el viento (%.2f m)" % (b["x"] - deep.x))
	b["anchored"] = true
	var x1: float = b["x"]
	await wait_secs(1.0)
	check(is_equal_approx(b["x"], x1), "con ancla no")
	b["k"] = "balsa"
	b["cargo"] = b["cargo"].slice(0, 12)
	w.boats.share()
	cp.teleport(b["x"], b["z"])
	await wait_secs(0.8)
	cw.boats.ask("srv_board", [bid])
	await wait_until(func(): return cp.ride.get("type", "") == "boat", 3.0)
	Economy.data["barcos_ajustes"]["vuelco_s"] = 1.0
	w.sky.forced_state = "tormenta"
	check(await wait_until(func(): return cp.ride.is_empty() and msgs.any(func(t): return t.contains("volcado")), 5.0) and total("tronco") == 40, "la tormenta vuelca la balsa sin perder carga")
	w.sky.forced_state = "despejado"

	print("-- pesca")
	cp.teleport(land.x, land.y)
	await wait_secs(0.8)
	var spot := land
	for i in 40:
		spot = land + sea * (i * 0.25)
		if w.wg.tile_is_water(spot.x + sea.x * 1.5, spot.y + sea.y * 1.5):
			break
	cp.teleport(spot.x, spot.y)
	await wait_secs(0.6)
	cp.facing = atan2(sea.x, sea.y)
	hold(cid, "cana_pescar")
	Fishing.data["espera_s"] = [0.3, 0.4]
	await wait_secs(0.3)
	check(cw.explore_use(cp, "cana_pescar"), "F con la caña lanza")
	cli._act_nearest(true)
	await wait_secs(0.1)
	check(w.fishing.lines.has(cid), "mantener la tecla no recoge la caña")
	check(await wait_until(func(): return cw.fishing.biting, 4.0), "al rato pican")
	cw.explore_use(cp, "cana_pescar")
	check(await wait_until(func(): return count(cid, "pescado") > 0, 3.0), "tirando a tiempo sale pescado")
	var log: Dictionary = w.inv[cid].get("peces", {})
	check(log.size() == 1 and log.keys()[0] in Fishing.table(2, true, false), "pez de mar de otoño: %s" % str(log.keys()))
	var had := count(cid, "pescado")
	await wait_secs(0.3)
	cw.fishing.ask("srv_cast")
	await wait_secs(0.15)
	cw.fishing.ask("srv_pull")
	await wait_secs(0.5)
	check(count(cid, "pescado") == had, "tirar antes de tiempo no da nada")
	check("atun" in Fishing.table(1, true, false) and not "atun" in Fishing.table(3, true, false), "el atún solo en verano")
	check(Fishing.table(3, false, true) == ["lucio"], "en el hielo, lucio")
	for s in 4:
		check(not Fishing.table(s, false, false).is_empty() and not Fishing.table(s, true, false).is_empty(), "estación %d: hay peces dulces y de mar" % s)

	print("-- guardado")
	b = boat()
	check(SaveStore.save("BarcosCopia", w.save_dict()), "se guarda")
	cli._stop_net()
	srv._stop_net()
	srv._clear_players()
	await wait_secs(0.3)
	srv.start_solo(2024, 62500.0, "Anfitrion", Color.RED, "BarcosCopia")
	w = srv.world
	await wait_secs(0.5)
	check(w.boats.boats.size() == 1 and total("tronco") == 40 and boat()["riders"].is_empty(), "el barco vuelve con su carga, una sola vez")
	var mine := boat()
	for i in mine["cargo"].size():
		mine["cargo"][i] = null
	srv.local_player.teleport(mine["x"], mine["z"])
	await wait_secs(0.6)
	w.boats.ask("srv_pickup", [w.boats.boats.keys()[0]])
	await wait_secs(0.3)
	check(w.boats.boats.is_empty() and count(1, "balsa") == 1, "vacío se recoge como objeto")
	finish()
