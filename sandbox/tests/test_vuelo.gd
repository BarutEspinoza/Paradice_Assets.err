# © 2026 Byleem Codex.
# Vuelo (etapa 8, carriles 8-A y 8-D): globos, viento por altura, carbón, mástil, tormenta, carga, advance() y guardado.
#   godot --headless --path . -s tests/test_vuelo.gd
extends SceneTree

const PORT := 17880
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

## Cuántos hay en total: mochilas y bodegas.
func total(item: String) -> int:
	var n := 0
	for id in w.inv:
		n += count(id, item)
	for c in w.air.list.values():
		for sl in c["cargo"]:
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

func _initialize() -> void:
	World.new_gen = 2
	_run()

## Claro amplio (tierra llana y sin estorbos) para posar el globo.
func find_clear(from: Vector2) -> Vector2:
	for r in range(0, 400, 7):
		for i in 24:
			var at := from + Vector2.from_angle(TAU * i / 24.0) * r
			var ok := true
			for off in [Vector2.ZERO, Vector2(2.5, 0), Vector2(-2.5, 0), Vector2(0, 2.5), Vector2(0, -2.5)]:
				ok = ok and Boats.walkable(w, at + off) and absf(w.wg.ground_h(at.x + off.x, at.y + off.y) - w.wg.ground_h(at.x, at.y)) < 0.5
			if ok:
				return at
	return Vector2.INF

## Deja la nave en ese estado, con su reloj en la hora actual.
func put(c: Dictionary, pos: Vector2, h: float, goal: int, fuel: float) -> void:
	c["pos"] = pos
	c["h"] = h
	c["alt"] = Globo.level_of(h)
	c["goal"] = goal
	c["fuel"] = fuel
	c["tela"] = 100.0
	c["moored"] = false
	c["vel"] = Vector2.ZERO
	c["vh"] = 0.0
	c["at"] = w.game_time
	c["n"] = floori(w.game_time / float(Aire.data["paso_s"]))
	w.air.share()

func _run() -> void:
	await setup_game("Vuelo")
	for x in [w, cw]:
		x.sky.forced_wind = Vector2(1, 0)
	var air := w.air
	var land := find_clear(Vector2(12, 12))
	check(land != Vector2.INF, "hay un claro")
	cp.teleport(land.x, land.y)
	sp.teleport(land.x, land.y)
	await wait_secs(0.8)

	print("-- recetas")
	for item in ["tela_encerada", "cesta", "quemador", "globo_pequeno", "globo_mediano", "globo_grande", "mastil_amarre"]:
		check(Economy.recipes.has(item) and Economy.exists(item), "receta: %s" % Economy.name_of(item))

	print("-- montar")
	hold(cid, "globo_mediano")
	await wait_secs(0.3)
	cp.facing = 0.0
	check(cw.explore_use(cp, "globo_mediano"), "F con el globo en la mano")
	check(await wait_until(func(): return air.list.size() == 1 and cw.air.list.size() == 1, 3.0) and total("globo_mediano") == 0, "se monta y deja la mochila")
	var bid: int = air.crafts()[0]
	var c: Dictionary = air.craft(bid)
	for key in ["id", "kind", "pos", "alt", "vel", "fuel", "cargo", "aboard"]:
		check(c.has(key), "craft() tiene %s" % key)
	check(c["cargo"].size() == Slots.BOX_SIZE, "el mediano lleva un cofre")
	var sizes := {}
	for k in ["globo_pequeno", "globo_grande"]:
		var tmp := air.spawn(k, land + Vector2(20, 0))
		sizes[k] = [air.craft(tmp)["cargo"].size(), int(Aire.data["globos"][k]["personas"])]
		air.list.erase(tmp)
	air.share()
	check(sizes["globo_pequeno"] == [4, 1] and sizes["globo_grande"] == [3 * Slots.BOX_SIZE, 4], "pequeño: 4 huecos, 1 persona; grande: 3 cofres, 4 personas")

	print("-- subir a bordo")
	cp.teleport(c["pos"].x + 1.5, c["pos"].y)
	sp.teleport(c["pos"].x - 1.5, c["pos"].y)
	await wait_secs(0.8)
	cw.explore_use(cp, "")
	w.explore_use(sp, "")
	check(await wait_until(func(): return air.craft(bid)["aboard"].size() == 2 and cp.ride.get("type", "") == "air" and sp.ride.get("type", "") == "air", 3.0), "suben los dos")
	check(air.craft_of(cid) == bid and air.craft_of(sid) == bid and air.craft_of(999) == -1, "craft_of()")
	cw.air.ask("srv_goal", [2])
	await wait_secs(0.5)
	check(air.craft(bid)["goal"] == 0, "sin carbón no sube")

	print("-- carbón y carga")
	hold(cid, "")
	hold(sid, "")
	w.give(cid, "carbon", 30, true)
	w.give(cid, "tronco", 40, true)
	await wait_secs(0.3)
	cw.air.ask("srv_fuel", [bid])
	check(await wait_until(func(): return count(cid, "carbon") == 20, 3.0) and is_equal_approx(air.craft(bid)["fuel"], 10.0), "echa carbón al quemador")
	cw.air.ask("srv_fuel", [bid])
	await wait_secs(0.3)
	for i in w.inv[cid]["s"].size():
		if w.inv[cid]["s"][i] != null and w.inv[cid]["s"][i]["id"] == "tronco":
			cw.air.ask("srv_cargo", [bid, true, i])
	check(await wait_until(func(): return count(cid, "tronco") == 0, 3.0) and total("tronco") == 40, "carga en la bodega")
	cw.air.ask("srv_cargo", [bid, false, 0])
	w.air.ask("srv_cargo", [bid, false, 0])
	await wait_secs(0.5)
	check(total("tronco") == 40 and count(cid, "tronco") + count(sid, "tronco") == 40, "los dos sacan a la vez: sin duplicados (%d)" % total("tronco"))
	for who in [[cid, cw], [sid, w]]:
		for i in w.inv[who[0]]["s"].size():
			if w.inv[who[0]]["s"][i] != null and w.inv[who[0]]["s"][i]["id"] == "tronco":
				who[1].air.ask("srv_cargo", [bid, true, i])
	await wait_secs(0.5)
	cw.air.ask("srv_pickup", [bid])
	await wait_secs(0.3)
	check(air.list.size() == 1 and total("tronco") == 40, "con gente a bordo no se desmonta")

	print("-- viento por altura")
	var p0: Vector2 = air.craft(bid)["pos"]
	var dirs: Array = []
	for level in [1, 2, 3]:
		dirs.append(air.wind(p0, level, w.game_time))
	check(absf(dirs[0].angle_to(dirs[1])) > 1.0 and absf(dirs[0].angle_to(dirs[2])) > 1.0 and absf(dirs[1].angle_to(dirs[2])) > 1.0, "cada altura sopla a un lado: %s" % str(dirs))
	check(dirs[1] == air.wind(p0, 2, w.game_time) and cw.air.wind(p0, 2, w.game_time) == dirs[1], "determinista y el cliente lo calcula igual")
	air.frozen = true
	for level in [1, 2, 3]:
		put(c, p0, float(level), level, 40.0)
		air.advance(bid, 1.0)
		var moved: Vector2 = c["pos"] - p0
		var want: Vector2 = air.wind(p0, level, w.game_time) * 1.0
		check(moved.distance_to(want) < 0.1 and c["alt"] == level, "altura %d: se mueve con su viento (%s, viento %s)" % [level, moved, want])
	check(await wait_until(func(): return cw.air.craft(bid)["pos"].distance_to(c["pos"]) < 0.5 and Vector2(cp.px, cp.pz).distance_to(c["pos"]) < 1.0 and Vector2(sp.px, sp.pz).distance_to(c["pos"]) < 1.0, 3.0), "el cliente y los dos pasajeros van con el globo")
	check(cp.py > w.wg.ground_h(cp.px, cp.pz) + 12.0, "y van arriba (%.1f m)" % (cp.py - w.wg.ground_h(cp.px, cp.pz)))
	check(cw.air.view.high and not cw.air.view.streaming(), "el cliente ve la vista aérea y no carga chunks")
	check(not srv.world.enemies._players().has(sp), "arriba los enemigos no te alcanzan")

	print("-- subir gasta carbón, lastre")
	put(c, p0, 0.05, 1, 10.0)
	air.advance(bid, 4.0)
	var used := 10.0 - float(c["fuel"])
	check(c["h"] >= 0.99 and used > 1.0 and used < 2.0, "subir un nivel gasta carbón (%.2f)" % used)
	cw.air.ask("srv_ballast")
	await wait_secs(0.3)
	check(c["alt"] == 2 and c["lastre"] == 2 and c["goal"] == 2, "soltar lastre sube de golpe")

	print("-- advance() igual que paso a paso")
	put(c, p0, 1.0, 3, 12.0)
	w.sky.forced_state = "tormenta"
	var snap: Dictionary = c.duplicate(true)
	air.advance(bid, 120.0)
	var once: Array = [c["pos"], c["h"], c["fuel"], c["tela"], c["n"]]
	air.list[bid] = snap.duplicate(true)
	for i in 1200:
		air.advance(bid, 0.1)
	c = air.craft(bid)
	check(once == [c["pos"], c["h"], c["fuel"], c["tela"], c["n"]], "mismo resultado: %s" % str(once))
	check(c["tela"] < 100.0, "la tormenta daña la tela (%d %%)" % c["tela"])
	w.sky.forced_state = "despejado"

	print("-- sin carbón")
	put(c, p0, 3.0, 3, 0.0)
	var hp := [sp.hp, cp.hp]
	var h0 := 3.0
	var smooth := true
	for i in 160:
		air.advance(bid, 0.25)
		smooth = smooth and h0 - float(c["h"]) <= 0.05 and float(c["h"]) <= h0
		h0 = c["h"]
	check(smooth, "desciende poco a poco, sin desplomarse")
	for i in 40:
		if c["h"] > 0.0:
			air.advance(bid, 10.0)
	check(c["h"] == 0.0 and Boats.walkable(w, c["pos"]), "acaba posado en un claro (%s)" % str(c["pos"]))
	check(total("tronco") == 40, "con toda la carga")
	await wait_secs(0.5)
	check(sp.hp >= hp[0] - 0.01 and cp.hp >= hp[1] - 0.01, "nadie se hace daño")

	print("-- mástil")
	var post := find_clear(c["pos"] + Vector2(30, 0))
	var t := Vector2i(floori(post.x), floori(post.y))
	put(c, Vector2(t) + Vector2(3.5, 0.5), 1.0, 0, 10.0)
	w.give(sid, "mastil_amarre", 1, true)
	sp.teleport(post.x + 1.5, post.y)
	air.leave(sid, true)
	await wait_secs(0.5)
	sp.teleport(t.x + 0.5, t.y - 1.5)
	await wait_secs(0.3)
	w.ask("srv_place", ["mastil_amarre", t.x, t.y])
	await wait_secs(0.3)
	check(w.get_bld(t).get("type", "") == "mastil_amarre", "se coloca el mástil: %s" % str(msgs.slice(-2)))
	put(c, Vector2(t) + Vector2(5.5, 0.5), 1.0, 0, 10.0)
	air.advance(bid, 12.0)
	check(air.moored(bid) and c["pos"].distance_to(Vector2(t.x + 0.5, t.y + 0.5) + Mastil.DOCK) < 0.1 and c["tela"] == 100.0, "se amarra sin daño")
	w.sky.forced_state = "tormenta"
	air.advance(bid, 120.0)
	check(c["tela"] == 100.0, "amarrado aguanta la tormenta")
	w.sky.forced_state = "despejado"

	print("-- aterrizar sin mástil es arriesgado")
	var hurt := 0
	var landed := 0
	var far := find_clear(Vector2(-60, 40))
	for i in 24:
		put(c, far, 0.3, 0, 10.0)
		c["at"] = w.game_time + i * 7.0
		c["n"] = floori(float(c["at"]) / 0.25)
		air.advance(bid, 8.0)
		landed += 1 if c["h"] == 0.0 else 0
		hurt += 1 if c["tela"] < 100.0 else 0
	check(landed == 24 and hurt > 1 and hurt < 16, "a veces se rasga la tela (%d de %d)" % [hurt, landed])

	print("-- remendar y bajar")
	put(c, far, 0.0, 0, 5.0)
	c["tela"] = 50.0
	w.give(cid, "tela_encerada", 1, true)
	cw.air.ask("srv_repair", [bid])
	check(await wait_until(func(): return is_equal_approx(c["tela"], 90.0), 3.0) and count(cid, "tela_encerada") == 0, "la tela encerada remienda")
	await wait_secs(0.5)
	cw.explore_use(cp, "")
	check(await wait_until(func(): return cp.ride.is_empty() and air.craft_of(cid) == -1, 3.0), "F para bajar")
	await wait_secs(0.6)
	check(Boats.walkable(w, Vector2(cp.px, cp.pz)) and Vector2(cp.px, cp.pz).distance_to(c["pos"]) < 6.0 and cw.air.view.streaming() and not cw.air.view.high, "en tierra, junto al globo y con la vista normal")

	print("-- guardado")
	air.frozen = false
	put(c, far, 0.0, 0, 5.0)
	cp.teleport(far.x + 1.5, far.y)
	await wait_secs(0.8)
	cw.air.ask("srv_board", [bid])
	await wait_until(func(): return air.craft_of(cid) == bid, 3.0)
	var keep: Array = [c["pos"], c["kind"], c["tela"]]
	var data := w.save_dict()
	check(data.has("air") and data["air"]["list"][bid]["aboard"].is_empty(), "la clave air se guarda")
	check(SaveStore.save("VueloCopia", data), "se guarda")
	var old := data.duplicate(true)
	old.erase("air")
	check(SaveStore.save("VueloViejo", old), "partida sin air")
	cli._stop_net()
	srv._stop_net()
	srv._clear_players()
	await wait_secs(0.3)
	srv.start_solo(2024, 62500.0, "Anfitrion", Color.RED, "VueloCopia")
	w = srv.world
	await wait_secs(0.5)
	c = w.air.craft(bid)
	check(w.air.list.size() == 1 and [c.get("pos"), c.get("kind"), c.get("tela")] == keep and total("tronco") == 40 and c["aboard"].is_empty(), "el globo vuelve con su carga, una sola vez")
	check(c["crew"] == ["Cliente"], "recuerda quién iba a bordo")
	srv._stop_net()
	srv._clear_players()
	await wait_secs(0.3)
	srv.start_solo(2024, 62500.0, "Anfitrion", Color.RED, "VueloViejo")
	w = srv.world
	await wait_secs(0.5)
	check(w.air.list.is_empty() and srv.playing, "una partida sin air carga bien")
	finish()
