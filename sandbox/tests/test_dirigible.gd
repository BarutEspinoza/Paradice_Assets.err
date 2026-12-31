# © 2026 Byleem Codex.
# Dirigibles y rivales en el aire (etapa 8, carriles 8-B y 8-E): tripulación y gas, rumbo, gas de pantano, bodega,
# anclar y bajar, mástil, tormenta, piratas, flotas, asalto, viaje acelerado en el aire real y guardado.
#   godot --headless --path . -s tests/test_dirigible.gd
extends SceneTree

const PORT := 17881
var fails := 0
var srv: Node
var cli: Node
var w: World
var cw: World
var sp: Player
var cp: Player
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

## Cuántos hay en total: mochilas, bodegas y suelo.
func total(item: String) -> int:
	var n := 0
	for id in w.inv:
		n += count(id, item)
	for c in w.air.list.values():
		for sl in c["cargo"]:
			if sl != null and sl["id"] == item:
				n += int(sl["n"])
	for d in w.drops.values():
		if d["item"] == item:
			n += int(d["n"])
	return n

func hold(id: int, item: String) -> void:
	w.inv[id] = {}
	Inv.norm(w.inv[id])
	if item != "":
		w.inv[id]["s"][0] = {"id": item, "n": 1}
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
	for x in [w, cw]:
		x.sky.forced_season = 2
		x.sky.forced_state = "despejado"
		x.sky.forced_wind = Vector2(1, 0)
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
	World.new_gen = 3
	_run()

func find_clear(from: Vector2) -> Vector2:
	for r in range(0, 600, 7):
		for i in 24:
			var at := from + Vector2.from_angle(TAU * i / 24.0) * r
			var ok := true
			for off in [Vector2.ZERO, Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
				ok = ok and Boats.walkable(w, at + off) and absf(w.wg.ground_h(at.x + off.x, at.y + off.y) - w.wg.ground_h(at.x, at.y)) < 0.5
			if ok:
				return at
	return Vector2.INF

## Orilla de una charca de pantano: tierra firme con su agua a mano. Los pantanos quedan lejos: primero la región.
func find_swamp() -> Vector2:
	for r in range(500, 62000, 500):
		for i in 180:
			var far := Vector2.from_angle(TAU * i / 180.0) * r
			if w.wg.region_at(int(far.x), int(far.y)) != WorldGen.R_SWAMP:
				continue
			for dz in range(-300, 300, 3):
				for dx in range(-300, 300, 3):
					var q := far + Vector2(dx, dz)
					if w.wg.sample2(floori(q.x), floori(q.y)).y != WorldGen.W_POND:
						continue
					for k in 64:
						var at := q + Vector2.from_angle(TAU * k / 16.0) * (1.0 + k / 16)
						if Boats.walkable(w, at) and Dirigible.swamp_near(w, at):
							return at
	return Vector2.INF

func put(c: Dictionary, pos: Vector2, h: float, goal: int, fuel: float) -> void:
	c.merge({"pos": pos, "h": h, "alt": Globo.level_of(h), "goal": goal, "fuel": fuel, "tela": 100.0, "moored": false,
		"anchored": false, "marcha": false, "vel": Vector2.ZERO, "vh": 0.0, "at": w.game_time,
		"n": floori(w.game_time / float(Aire.data["paso_s"]))}, true)
	w.air.share()

func crew(n: int, at: Vector2, extra: Dictionary = {}) -> Array:
	var res: Array = []
	for i in n:
		var f := {"nombre": "Gente%d" % i, "oficio": "vecino", "rasgos": []}
		f.merge(extra)
		res.append(w.npcs.crear(f, at + Vector2(i % 4 - 1.5, 2.0 + i / 4)))
	return res

func _run() -> void:
	await setup_game("Dirigible")
	var air := w.air
	var land := find_clear(Vector2(14, 14))
	check(land != Vector2.INF, "hay un claro")
	cp.teleport(land.x, land.y)
	sp.teleport(land.x, land.y)
	await wait_secs(0.8)

	print("-- recetas y datos")
	for item in ["barril_vacio", "gas_pantano", "helice", "ancla", "dirigible_pequeno", "dirigible_mediano", "dirigible_grande"]:
		check(Economy.exists(item), "existe: %s" % Economy.name_of(item))
	for kind in Aire.data["dirigibles"]:
		check(Aire.data["dirigibles"][kind]["tipos"].keys() == Dirigible.TYPES, "%s: cuatro repartos" % kind)
	var big := Dirigible.cfg("dirigible_grande", "asalto")
	check(["tripulacion", "tropa", "cofres", "ms"].map(func(k): return int(big[k])) == [6, 20, 2, 16], "el asalto grande es el de la tabla del plan")

	print("-- montar y subir")
	hold(cid, "dirigible_grande")
	await wait_secs(0.3)
	cp.facing = 0.0
	check(cw.explore_use(cp, "dirigible_grande"), "F con el dirigible en la mano")
	check(await wait_until(func(): return air.list.size() == 1 and cw.air.list.size() == 1, 3.0) and total("dirigible_grande") == 0, "se monta y deja la mochila")
	var bid: int = air.crafts()[0]
	var c: Dictionary = air.craft(bid)
	check(c["tipo"] == "carguero" and c["cargo"].size() == 12 * Slots.BOX_SIZE, "nace de carguero, con 12 cofres")
	cp.teleport(c["pos"].x + 1.5, c["pos"].y)
	sp.teleport(c["pos"].x - 1.5, c["pos"].y)
	await wait_secs(0.8)
	cw.explore_use(cp, "")
	w.explore_use(sp, "")
	check(await wait_until(func(): return air.craft(bid)["aboard"].size() == 2 and cp.ride.get("type", "") == "air" and sp.ride.get("type", "") == "air", 3.0), "suben los dos")
	var p0: Vector2 = c["pos"]

	print("-- sin tripulación o sin gas no avanza")
	air.frozen = true
	put(c, p0, 2.0, 2, 200.0)
	cw.air.ask("srv_steer", [0, true])
	await wait_until(func(): return c["marcha"], 3.0)
	air.advance(bid, 20.0)
	check(c["marcha"] and c["pos"] == p0 and c["h"] >= 1.9, "con gas y sin tripulación flota, pero no avanza")
	var hands := crew(4, p0)
	put(c, p0, 0.0, 0, 200.0)
	cw.air.ask("srv_people", [bid, "npc", true])
	check(await wait_until(func(): return int(cw.air.craft(bid)["npc_n"]) == 4, 3.0) and c["npc"].size() == 4 and w.npcs.list.values().filter(func(n): return n.display_name.begins_with("Gente")).is_empty(), "embarcan 4 tripulantes y dejan el suelo")
	check(cw.air.craft(bid)["npc"].is_empty(), "al cliente no le llegan las fichas")
	put(c, p0, 2.0, 2, 0.0)
	c["marcha"] = true
	air.advance(bid, 4.0)
	check(c["pos"] == p0 and c["h"] < 2.0 and c["h"] > 1.5, "con tripulación y sin gas no avanza y baja despacio")
	put(c, p0, 2.0, 2, 200.0)
	c["marcha"] = true
	air.advance(bid, 4.0)
	check(Vector2(c["pos"]).distance_to(p0) > 30.0 and c["fuel"] < 200.0, "con las dos cosas avanza y gasta gas (%.1f)" % c["fuel"])

	print("-- se gobierna")
	for turn in [[4, Vector2(0, 1)], [6, Vector2(-1, 0)], [0, Vector2(0, -1)]]:
		put(c, p0, 2.0, 2, 200.0)
		c["marcha"] = true
		c["rumbo"] = posmod(turn[0] - 1, 8)
		cw.air.ask("srv_steer", [1, false])
		await wait_until(func(): return c["rumbo"] == turn[0], 3.0)
		air.advance(bid, 3.0)
		var move: Vector2 = Vector2(c["pos"]) - p0
		check(move.normalized().dot(turn[1]) > 0.8, "rumbo %d: va hacia %s (%s)" % [turn[0], turn[1], move])
	check(await wait_until(func(): return Vector2(cp.px, cp.pz).distance_to(c["pos"]) < 1.5 and Vector2(sp.px, sp.pz).distance_to(c["pos"]) < 1.5, 3.0), "los dos pasajeros van con él")
	put(c, p0, 2.0, 2, 200.0)
	c["marcha"] = true
	var snap: Dictionary = c.duplicate(true)
	w.sky.forced_state = "tormenta"
	air.advance(bid, 120.0)
	var once: Array = [c["pos"], c["h"], c["fuel"], c["tela"]]
	check(c["tela"] < 100.0, "la tormenta y el rayo rompen la tela (%d %%)" % c["tela"])
	air.list[bid] = snap.duplicate(true)
	for i in 1200:
		air.advance(bid, 0.1)
	c = air.craft(bid)
	check(once == [c["pos"], c["h"], c["fuel"], c["tela"]], "advance() de golpe o a trozos da lo mismo")
	w.sky.forced_state = "despejado"

	print("-- anclar, carga y cuerda")
	put(c, p0, 3.0, 0, 200.0)
	air.advance(bid, 12.0)
	check(c["anchored"] and is_equal_approx(c["h"], 1.0) and air.moored(bid), "sin mástil se queda anclado en el aire")
	var held: Vector2 = c["pos"]
	air.advance(bid, 60.0)
	check(c["pos"] == held and c["fuel"] > 190.0, "anclado no se mueve ni gasta")
	hold(cid, "")
	w.give(cid, "tronco", 40, true)
	await wait_secs(0.3)
	for i in w.inv[cid]["s"].size():
		if w.inv[cid]["s"][i] != null and w.inv[cid]["s"][i]["id"] == "tronco":
			cw.air.ask("srv_cargo", [bid, true, i])
	check(await wait_until(func(): return count(cid, "tronco") == 0, 3.0) and total("tronco") == 40, "carga en la bodega")
	await wait_secs(0.4)
	cw.explore_use(cp, "")
	check(await wait_until(func(): return cp.ride.is_empty() and air.craft_of(cid) == -1, 3.0), "F: baja por la cuerda")
	await wait_secs(0.5)
	check(Boats.walkable(w, Vector2(cp.px, cp.pz)) and cp.hp > 0.0 and total("tronco") == 40, "en tierra, entero y con la carga intacta")
	cw.air.ask("srv_board", [bid])
	check(await wait_until(func(): return air.craft_of(cid) == bid, 3.0), "y vuelve a subir por ella")
	cw.air.ask("srv_refit", [bid, "explorador"])
	check(await wait_until(func(): return msgs.has("Primero baja a la gente."), 3.0) and c["tipo"] == "carguero", "con 4 tripulantes no pasa a explorador (lleva 3)")
	cw.air.ask("srv_pickup", [bid])
	await wait_secs(0.4)
	check(air.list.size() == 1 and total("tronco") == 40, "ocupado no se desmonta")

	print("-- mástil")
	var post := find_clear(Vector2(c["pos"]) + Vector2(30, 0))
	var t := Vector2i(floori(post.x), floori(post.y))
	w._d(w.chunk_of(t), true)["bld"][t] = {"type": "mastil_amarre", "level": 1, "owner": 0, "owner_name": "", "stock": 0.0, "items": {}, "buf": {}}
	w.buildings_changed.emit()
	put(c, Vector2(t) + Vector2(5.5, 0.5), 1.0, 0, 100.0)
	air.advance(bid, 20.0)
	check(c["moored"] and c["h"] == 0.0 and Vector2(c["pos"]).distance_to(Vector2(t) + Vector2(0.5, 0.5) + Mastil.DOCK) < 0.1, "amarra en el mástil")

	print("-- gas de pantano")
	var bog := find_swamp()
	check(bog != Vector2.INF, "hay un pantano")
	air.leave(cid, true)
	await wait_secs(0.3)
	hold(cid, "barril_vacio")
	cp.teleport(bog.x, bog.y)
	await wait_secs(0.8)
	check(cw.explore_use(cp, "barril_vacio"), "F con el barril vacío en el pantano")
	check(await wait_until(func(): return count(cid, "gas_pantano") == 1 and count(cid, "barril_vacio") == 0, 3.0), "llena un barril de gas")
	cp.teleport(Vector2(c["pos"]).x + 1.5, Vector2(c["pos"]).y)
	await wait_secs(0.8)
	c["fuel"] = 0.0
	cw.air.ask("srv_fuel", [bid])
	check(await wait_until(func(): return count(cid, "barril_vacio") == 1, 3.0) and is_equal_approx(c["fuel"], 20.0) and count(cid, "gas_pantano") == 0, "lo carga y recupera el barril")

	print("-- viaje acelerado en el aire real")
	c["fuel"] = 450.0
	cw.air.ask("srv_board", [bid])
	await wait_until(func(): return air.craft_of(cid) == bid, 3.0)
	air.frozen = false
	var start := find_clear(Vector2(14, 14))
	put(c, start, 1.0, 1, 450.0)
	c["marcha"] = true
	c["rumbo"] = 2
	await wait_secs(0.3)
	cw.voyage.ask("srv_propose", [2, "2h"])
	check(await wait_until(func(): return w.voyage.state.get("phase", "") == "voto", 3.0), "con dos jugadores, primero se vota")
	var t0 := w.game_time
	await wait_secs(1.0)
	check(not w.voyage.active() and w.game_time - t0 < 2.0, "sin el acuerdo del otro no se acelera")
	var before: Dictionary = c.duplicate(true)
	var time0 := w.game_time
	w.voyage.ask("srv_vote", [true])
	check(await wait_until(func(): return w.voyage.state.is_empty() and w.game_time - time0 > 60.0, 20.0), "acepta, viaja y termina")
	var span := float(c["at"]) - float(before["at"])
	var after: Array = [c["pos"], c["fuel"], c["h"], c["tela"]]
	check(span >= 119.0 and span < 126.0 and absf(float(c["at"]) - w.game_time) < 0.6, "el aire avanza lo que avanza el reloj, sin contar doble (%.1f s)" % span)
	# lo mismo, esperando: paso normal del mundo
	var end := float(c["at"])
	air.list[bid] = before.duplicate(true)
	w.game_time = float(before["at"])
	while w.game_time < end - 0.001:
		w.sim_step(minf(0.25, end - w.game_time))
	c = air.craft(bid)
	check(Vector2(c["pos"]).distance_to(after[0]) < 2.0 and absf(float(c["fuel"]) - float(after[1])) < 0.3 and is_equal_approx(c["h"], after[2]),
		"misma posición y gas que esperarlo (%.1f m, %.2f gas)" % [Vector2(c["pos"]).distance_to(after[0]), absf(float(c["fuel"]) - float(after[1]))])
	check(Vector2(before["pos"]).distance_to(after[0]) > 500.0, "y ha recorrido camino (%.0f m)" % Vector2(before["pos"]).distance_to(after[0]))

	print("-- piratas y flotas")
	air.frozen = true
	w.difficulty = "normal"
	var odds: float = Aire.data["piratas"]["p"]
	Aire.data["piratas"]["p"] = 1.0
	put(c, start, 1.0, 1, 450.0)
	w.voyage.state = {"phase": "viaje", "kind": "aire", "vid": bid, "by": cid, "left": 500.0, "aboard": []}
	var steps := int(float(Aire.data["piratas"]["cada_s"]) / 0.25)
	c["n"] = (floori(w.game_time / 0.25) / steps + 1) * steps
	c["at"] = int(c["n"]) * 0.25
	air.advance(bid, 20.0)
	check(c.has("pir") and w.voyage.state.is_empty(), "aparecen piratas y el viaje se detiene")
	check(c["tela"] < 100.0 and total("tronco") == 40, "rasgan la tela, la carga no se toca (%d %%)" % c["tela"])
	Aire.data["piratas"]["p"] = odds
	w.difficulty = "tranquila"
	air.advance(bid, 1.0)
	check(not c.has("pir"), "en Tranquila no hay piratas")
	var here: Vector2 = w.factions.groups.values()[0]["pos"] if not w.factions.groups.is_empty() else start
	var fleet := Flotas.flights(w, here, 1000.0)
	check(fleet.any(func(f): return f["faction"] != ""), "las facciones tienen dirigibles en el cielo (%d naves)" % fleet.size())
	var village := w.villages.nearest(start, 5000.0)
	check(not village.is_empty() and Flotas.flights(w, village["pos"], 1000.0).any(func(f): return f["kind"].begins_with("globo")), "y las ciudades, globos")
	await wait_secs(1.5)
	check(str(Flotas.flights(cw, here, 1000.0)) == str(fleet), "el cliente ve las mismas")

	print("-- asalto y expedición")
	w.difficulty = "normal"
	put(c, start, 0.0, 0, 450.0)
	air.frozen = false
	cp.teleport(start.x + 1.5, start.y)
	cw.air.ask("srv_people", [bid, "npc", false])
	check(await wait_until(func(): return c["npc"].is_empty(), 3.0) and w.npcs.list.values().filter(func(n): return n.display_name.begins_with("Gente")).size() == 4, "baja la tripulación, sin duplicarse")
	cw.air.ask("srv_refit", [bid, "asalto"])
	check(await wait_until(func(): return c["tipo"] == "asalto", 3.0) and c["cargo"].size() == 2 * Slots.BOX_SIZE and total("tronco") == 40, "pasa a asalto y la carga cabe en 2 cofres")
	cw.air.ask("srv_people", [bid, "npc", true])
	await wait_until(func(): return c["npc"].size() == 4, 3.0)
	for n in crew(3, start + Vector2(0, 3), {"milicia": true, "entrenado": 0.0}):
		n.ficha["nombre"] = "Soldado"
	var soldiers := w.militia.count()
	cw.air.ask("srv_people", [bid, "troop", true])
	check(await wait_until(func(): return c["troop"].size() == 3, 3.0) and w.militia.count() == soldiers, "embarcan 3 soldados y siguen contando una vez")
	var targets := w.militia.expedition.targets(c["pos"])
	check(not targets.is_empty(), "hay destinos a tiro")
	cw.air.ask("srv_raid", [bid, targets[0]["id"]])
	check(await wait_until(func(): return not w.militia.expedition.state.is_empty(), 3.0) and c["troop"].is_empty() and c["busy"] and w.militia.count() == soldiers, "sale la expedición desde el dirigible")
	w.militia.expedition.retreat()
	w.militia.expedition.step(float(w.militia.expedition.state["t"]) + 0.1)
	check(w.militia.expedition.state.is_empty() and c["troop"].size() == 3 and not c["busy"] and w.militia.count() == soldiers, "vuelve a bordo, sin duplicar a nadie")

	print("-- guardado")
	put(c, start, 0.0, 0, 77.0)
	var keep: Array = [c["pos"], c["kind"], c["tipo"], c["fuel"], c["npc"].size(), c["troop"].size()]
	var data := w.save_dict()
	check(data["air"]["list"][bid]["npc"].size() == 4 and SaveStore.save("DirigibleCopia", data), "se guarda dentro de `air`")
	cli._stop_net()
	srv._stop_net()
	srv._clear_players()
	await wait_secs(0.3)
	srv.start_solo(2024, 62500.0, "Anfitrion", Color.RED, "DirigibleCopia")
	w = srv.world
	await wait_secs(0.8)
	c = w.air.craft(bid)
	check([c.get("pos"), c.get("kind"), c.get("tipo"), c.get("fuel"), c.get("npc", []).size(), c.get("troop", []).size()] == keep, "el dirigible vuelve con su gente y su gas")
	check(total("tronco") == 40, "la carga, una sola vez (%d)" % total("tronco"))
	check(w.npcs.list.values().all(func(n): return not n.display_name.begins_with("Gente") and n.display_name != "Soldado"), "quien va a bordo no está además en el suelo")
	print("-- mando")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_UP
	check(InputMap.event_is_action(pad, "mejorar"), "cruceta arriba abre los mandos del dirigible")
	sp = srv.local_player
	sp.teleport(start.x + 1.5, start.y)
	await wait_secs(0.8)
	check(w.explore_cargo(sp) and w.boats.panel_open() and buttons(w.boats.panel).has("Marcar rumbo y acelerar"), "con su botón de marcar rumbo")
	finish()

func buttons(n: Node) -> Array:
	var res: Array = []
	if n is Button and not n.is_queued_for_deletion():
		res.append(n.text)
	for ch in n.get_children():
		res.append_array(buttons(ch))
	return res
