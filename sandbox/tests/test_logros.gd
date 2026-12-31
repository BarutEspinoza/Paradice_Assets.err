# © 2026 Byleem Codex.
# El Gran Faro (etapa 9-B) y los logros (9-C), con anfitrión y cliente.
#   godot --headless --path . -s tests/test_logros.gd
extends SceneTree

const PORT := 17901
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

var pname := "Cliente"
var unlocks: Dictionary = {}      # id -> veces que el cliente lo ha oído
var parties := 0
var wname := "Faro"

class Jefes:                      # doble de world.bosses (carril 9-A)
	var dead: Array = []
	func list() -> Array:
		return ["bosque", "montana", "cuevas", "nieve", "pantano", "mar"]
	func defeated(id: String) -> bool:
		return id in dead

func setup_game() -> void:
	SaveStore.root = "user://pruebas_logros_%d" % Time.get_ticks_usec()
	seed(7)
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	srv.new_difficulty = "tranquila"
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, wname)
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", PORT, pname, Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 15.0), "anfitrión y cliente dentro")
	w = srv.world
	cw = cli.world
	w.animals.auto_spawn = false
	w.enemies.auto_spawn = false
	w.npcs.frozen = true
	w.raids.frozen = true
	w.project.frozen = true
	w.achievements.frozen = true
	cid = cli.local_player.peer_id
	sp = srv.local_player
	cp = cli.local_player
	cw.achievements.unlocked.connect(func(id): unlocks[id] = int(unlocks.get(id, 0)) + 1)
	cw.project.party.connect(func(): parties += 1)

func finish() -> void:
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	cli._stop_net()
	srv._stop_net()
	quit(1 if fails > 0 else 0)

func _initialize() -> void:
	World.new_gen = 3
	_run()

func find_clear(from: Vector2) -> Vector2:
	for r in range(6, 600, 3):
		for i in 24:
			var at := (from + Vector2.from_angle(TAU * i / 24.0) * r).floor() + Vector2(0.5, 0.5)
			var h := w.wg.ground_h(at.x, at.y)
			var ok := true
			for dx in range(-3, 4):
				for dz in range(-3, 4):
					var q := at + Vector2(dx, dz)
					var t := Vector2i(floori(q.x), floori(q.y))
					ok = ok and Boats.walkable(w, q) and absf(w.wg.ground_h(q.x, q.y) - h) < 0.1 and w.building.site_at(t).is_empty() \
						and (w.prop_present(t).is_empty() or absi(dx) > 1 or absi(dz) > 1) and w.building.get_block(Vector3i(t.x, 0, t.y)).is_empty()
			if ok:
				return at
	return Vector2.INF

func server_client() -> Player:
	return srv.players.get_node(str(cid))

func move_client(at: Vector2) -> bool:
	cp.teleport(at.x, at.y)
	return await wait_until(func(): return Vector2(server_client().px, server_client().pz).distance_to(at) < 2.0, 8.0)

## Cuánto hay de algo entre el inventario del cliente y lo entregado al faro.
func total(item: String) -> int:
	return Inv.count(w.inv[cid], item) + w.project.given(item)

func fill_inv(items: Dictionary) -> void:
	w.inv[cid] = {}
	Inv.norm(w.inv[cid])
	w.inv[cid]["bag"] = "mochila_viajero"
	Inv.norm(w.inv[cid])
	for k in items:
		var left := Inv.add(w.inv[cid], k, items[k])
		if left > 0:
			w.inv[cid]["res"][k] = left
	w.send_inv(cid)

func _run() -> void:
	await setup_game()
	await _proyecto()
	await _logros()
	_guardado()
	finish()

func _proyecto() -> void:
	print("-- el Gran Faro")
	var reinos: Dictionary = Proyecto.data["reinos"]
	var all_mats := {}
	for f in Proyecto.phases():
		for k in f["materiales"]:
			all_mats[k] = true
			check(Economy.exists(k), "existe el material %s" % k)
	for k in w.wg.macro.kingdoms:
		check(reinos.has(k["resource"]) and all_mats.has(reinos.get(k["resource"], "")), "pide algo del reino de %s" % k["resource"])
	for p in ["bosque", "montana", "cuevas", "nieve", "pantano", "mar"]:
		check(all_mats.has("pieza_" + p) and Economy.stack_of("pieza_" + p) == 1, "pide la pieza_%s" % p)
	var at := find_clear(Vector2(sp.px, sp.pz))
	check(at != Vector2.INF, "sitio despejado para la torre")
	sp.teleport(at.x, at.y + 2.0)
	check(await move_client(at + Vector2(0, 3)), "el cliente está junto al sitio")
	cw.project.ask("srv_found")
	await wait_secs(0.3)
	check(not w.project.founded(), "sin torre de piedra no se empieza")
	var t := Vector2i(floori(at.x), floori(at.y))
	var key := Vector3i(t.x, 0, t.y)
	w.inv[1] = {}
	Inv.norm(w.inv[1])
	Inv.add(w.inv[1], "campanario", 1)
	Inv.add(w.inv[1], "torre_piedra", 1)
	w.building.srv_place("campanario", "madera", key, 0)
	check(w.building.get_block(key).get("d", "") == "campanario", "campanario puesto")
	w.building.srv_place("torre_piedra", "piedra", key, 0)
	check(w.building.get_block(key).get("d", "") == "torre_piedra", "torre de piedra sobre el campanario")
	check(await wait_until(func(): return cw.building.get_block(key).get("d", "") == "torre_piedra", 5.0), "el cliente ve la torre")
	check(cli.ui.open_project() and cli.ui.project_panel.visible, "el cliente abre el panel del faro")
	cw.project.ask("srv_found")
	check(await wait_until(func(): return cw.project.founded(), 5.0), "el cliente funda el faro y ambos lo ven")
	cli.ui.close_all()
	check(not w.defense.watchtowers().filter(func(p): return p["piece"] == "torre_piedra").is_empty(), "la torre conserva la campana")
	w.building.srv_remove(key)
	check(w.building.get_block(key).get("d", "") == "torre_piedra" and not w.defense.breakable(t), "la torre no se desmonta ni se rompe")

	# entrega parcial: ni se pierde ni se duplica
	fill_inv({"piedra_cortada": 50, "argamasa": 90})
	cw.project.ask("srv_give")
	await wait_secs(0.3)
	check(w.project.given("piedra_cortada") == 50 and total("piedra_cortada") == 50, "entrega parcial anotada")
	check(w.project.given("argamasa") == 40 and total("argamasa") == 90, "lo que sobra se queda en la mochila")
	cw.project.ask("srv_give")
	await wait_secs(0.2)
	check(total("argamasa") == 90 and total("piedra_cortada") == 50, "repetir no cobra de más")
	check(await wait_until(func(): return cw.project.given("piedra_cortada") == 50, 3.0), "el cliente ve lo entregado")
	check(await move_client(at + Vector2(30, 0)), "el cliente se aleja")
	fill_inv({"tronco": 80})
	cw.project.ask("srv_give")
	await wait_secs(0.3)
	check(w.project.given("tronco") == 0 and Inv.count(w.inv[cid], "tronco") == 80, "de lejos no se entrega")
	await move_client(at + Vector2(0, 3))

	# trabajo de tu gente
	w.project.step(100.0)
	check(float(w.project.state["work"]) == 0.0, "sin gente no avanza el trabajo")
	var gente: Array = []
	for i in 4:
		var n: NPC = w.npcs.crear({"oficio": "constructor"}, at + Vector2(3 + i, 3))
		n.actividad = "trabajar"
		n.state = "trabajar"
		gente.append(n)

	# cada fase
	for f in Proyecto.phases().size():
		var data: Dictionary = Proyecto.phases()[f]
		var items := {}
		for k in data["materiales"]:
			items[k] = w.project.need(k) - w.project.given(k)
		items.merge({"carbon": 7}, true)
		fill_inv(items)
		var before := {}
		for k in data["materiales"]:
			before[k] = total(k)
		if f == Proyecto.phases().size() - 1:
			var sin := items.duplicate()
			sin.erase("pieza_mar")
			fill_inv(sin)
			cw.project.ask("srv_give")
			await wait_secs(0.3)
			w.project.step(10000.0)
			check(not w.project.lit() and "pieza_mar" in w.project.missing(), "sin una pieza de jefe no se enciende")
			fill_inv({"pieza_mar": 1, "carbon": 7})
		cw.project.ask("srv_give")
		await wait_secs(0.3)
		if int(data["apoyos"]) > 0:
			w.project.step(10000.0)
			check(w.project.phase() == f and w.project.missing() == ["apoyo"], "fase %d: falta apoyo" % (f + 1))
			for fac in ["rastrojeros", "rio"].slice(0, int(data["apoyos"])):
				w.factions.memory.add(fac, pname, 60)
		w.project.step(10000.0)
		check(w.project.phase() == f + 1, "fase %d terminada (%s)" % [f + 1, w.project.missing()])
		check(Inv.count(w.inv[cid], "carbon") == 7, "fase %d: no se lleva nada que no pida" % (f + 1))
		if f == 0:
			var saved: Dictionary = w.project.save_data()
			check(SaveStore.save("tmp faro", w.save_dict()), "guardar a media obra")
			w.project.load_state(SaveStore.load_world("tmp faro").get("project", {}))
			check(w.project.phase() == 1 and w.project.state["donors"] == saved["donors"], "el avance se recupera")
			fill_inv({"ladrillo": 10})
			cw.project.ask("srv_give")
			await wait_secs(0.3)
			check(w.project.given("ladrillo") == 10, "y la obra sigue")

	check(w.project.lit(), "el faro se enciende")
	check(await wait_until(func(): return cw.project.lit() and parties == 1, 5.0), "el cliente celebra la fiesta una vez")
	check(cli.ui.credits_panel.visible and srv.ui.credits_panel.visible, "créditos en los dos equipos")
	cli.ui.credits_panel.close_panel()
	check(not cli.ui.any_open(), "los créditos se cierran")
	w.project.step(10000.0)
	w.project.ask("srv_give")
	await wait_secs(0.3)
	check(parties == 1, "no se enciende dos veces")
	var t0 := w.game_time
	await wait_secs(0.5)
	check(w.game_time > t0 and cli.playing, "el mundo sigue")
	check(w.air.mast_near(w.project.center(), 3.0) != null and cw.air.mast_near(cw.project.center(), 3.0) != null, "arriba hay mástil de amarre")
	for n in gente:
		w.npcs.dismiss(n.npc_id)

## Comprueba que `id` aún no estaba, prepara el mundo y que sale.
func get_it(ids: Array, arrange: Callable, undo: Callable = Callable()) -> void:
	arrange.call()
	w.achievements.check()
	if undo.is_valid():      # los dobles se quitan antes de que otro sistema los lea
		undo.call()
	await wait_until(func(): return ids.all(func(i): return cw.achievements.mine.has(i)), 3.0)
	for i in ids:
		check(cw.achievements.mine.has(i), "logro %s" % i)

func know(k: String) -> void:
	w.inv[cid]["known"][k] = true

func _logros() -> void:
	print("-- logros")
	var a := w.achievements
	var total_defs := Logros.data.size()
	check(total_defs >= 40, "unos 40 logros (%d)" % total_defs)
	var ids := {}
	for d in Logros.data:
		ids[d["id"]] = true
		if String(d["stat"]).begins_with("sabe:"):
			for k in String(d["stat"]).substr(5).split("|"):
				check(k == "_hogar" or Economy.exists(k), "%s: existe %s" % [d["id"], k])
	check(ids.size() == total_defs, "ids sin repetir")
	w.clock.zero = w.game_time
	a.check()
	await wait_secs(0.3)
	check(cw.achievements.mine.has("faro_piedra") and cw.achievements.mine.has("faro_mano") and cw.achievements.mine.has("faro_luz"), "los del faro")
	check(not a.players["Anfitrion"]["got"].has("faro_mano"), "cada jugador los suyos")
	await get_it(["primera_noche"], func(): w.clock.zero -= Clock.DAY_S)
	await get_it(["semana"], func(): w.clock.zero -= Clock.DAY_S * 6)
	await get_it(["primer_ano"], func(): w.clock.zero -= Clock.DAY_S * 4 * w.sky.season_days)
	for e in [["herramientas", "hacha_madera"], ["mesa", "mesa_trabajo"], ["hogar", "_hogar"], ["horno", "horno"], ["bronce", "lingote_bronce"],
			["hierro", "lingote_hierro"], ["acero", "lingote_acero"], ["tope", "lingote_oricalco"], ["mochila", "mochila_viajero"],
			["panadero", "pan"], ["apicultor", "miel"], ["campanario", "campanario"], ["dirigible", "dirigible_mediano"]]:
		if not cw.achievements.mine.has(e[0]):
			await get_it([e[0]], know.bind(e[1]))
		else:
			check(true, "logro %s (ya por lo entregado)" % e[0])
	await get_it(["pescador"], func(): w.inv[cid]["peces"] = {"trucha": 1})
	await get_it(["todos_peces"], func():
		for f in Fishing.data["especies"]:
			w.inv[cid]["peces"][f] = 1)
	await get_it(["granjero"], func():
		for i in 5:
			w.animals.spawn("vaca", Vector2(sp.px + i, sp.pz + 8), false, true))
	await get_it(["primer_vecino"], func(): w.npcs.crear({"oficio": "lenador"}, Vector2(sp.px + 2, sp.pz)))
	await get_it(["pueblo_12"], func():
		for i in 10:
			w.npcs.crear({"oficio": "lenador"}, Vector2(sp.px + 2, sp.pz + i)))
	await get_it(["milicia"], func():
		for n in w.npcs.list.values().slice(0, 5):
			n.ficha["milicia"] = true)
	w.raids.phase = "asalto"
	a.check()
	w.npcs.list.values()[0].state = "caido"
	a.check()
	w.raids.phase = ""
	a.check()
	await wait_secs(0.2)
	check(not cw.achievements.mine.has("asalto_limpio"), "con bajas no cuenta")
	w.npcs.list.values()[0].state = "ocio"
	w.raids.phase = "asalto"
	a.check()
	await get_it(["asalto_limpio"], func(): w.raids.phase = "")
	var v := w.villages.nearest(Vector2(sp.px, sp.pz), 60000.0)
	await get_it(["aliado"], func():
		w.villages.state_of(v["id"])
		w.villages.add_reputation(pname, v["id"], 100))
	await get_it(["encargo"], func(): w.villages.facts.append({"id": 999, "day": 1, "issue": 0, "village": v["id"], "kind": "encargo", "text": pname + " trajo 3 de sal."}))
	await get_it(["rico"], func(): Inv.add(w.inv[cid], Trade.COIN, 500))
	await get_it(["paz"], func():
		for f in Factions.data["facciones"]:
			w.factions.memory.add(f, pname, 100))
	await get_it(["ciudad"], func():
		var home := Vector3i(floori(sp.px) + 20, 0, floori(sp.pz) + 20)
		w.building.homes[pname] = home
		for i in 9:
			var bt := Vector2i(home.x + i, home.z + 3)
			w._d(w.chunk_of(bt), true)["bld"][bt] = {"type": "cama", "level": 1, "owner": cid, "owner_name": pname, "stock": 0.0, "items": {}, "buf": {}})
	await get_it(["cartografo"], func():
		var m: Dictionary = w.mapa.entry(pname)
		for i in 1000:
			Mapa.discover(m, Vector3i(0, i % 60, i / 60)))
	await get_it(["ruina"], func(): w.ruins.states[Vector3i(9, 9, 9)] = {"looted": true, "step": 0, "solved": true, "guard_dead": true, "order": "", "tpl": ""}, func(): w.ruins.states.erase(Vector3i(9, 9, 9)))
	await get_it(["jinete"], func(): w.mounts.riders[cid] = 9999, func(): w.mounts.riders.erase(cid))
	await get_it(["marinero"], func(): w.boats.boats[9999] = {"riders": [cid]}, func(): w.boats.boats.erase(9999))
	await get_it(["vuelo"], func(): w.air.list[9999] = {"aboard": [cid], "h": 2.0}, func(): w.air.list.erase(9999))
	await get_it(["buzo"], func(): w.diving.depths[cid] = 3, func(): w.diving.depths.erase(cid))
	var home_at := Vector2(server_client().px, server_client().pz)
	await move_client(Vector2(6000.5, 0.5))
	await get_it(["lejos"], func(): pass)
	for e in [["subsuelo", 1], ["corazon", 4]]:
		var o: Vector2i = Capas.offset(e[1])
		check(await move_client(home_at + Vector2(o)), "cliente en el plano %d" % e[1])
		await get_it([e[0]], func(): pass)
	await move_client(home_at)
	var j := Jefes.new()
	a.bosses_double = j
	await get_it(["jefe"], func(): j.dead = ["bosque"])
	check(not cw.achievements.mine.has("todos_jefes"), "con uno no son los seis")
	await get_it(["todos_jefes"], func(): j.dead = j.list())

	check(cw.achievements.mine.size() == total_defs, "todos conseguidos (%d de %d)" % [cw.achievements.mine.size(), total_defs])
	a.check()
	a.check()
	await wait_secs(0.3)
	check(unlocks.size() == total_defs and unlocks.values().all(func(n): return n == 1), "ninguno se repite (%d avisos)" % unlocks.size())
	cli.hud.pause_box.open()
	cli.hud.pause_box.open_achievements()
	check(cli.hud.pause_box.find_child("corazon", true, false) != null and cli.hud.pause_box.find_child("corazon", true, false).get_meta("done"), "la pantalla de logros los enseña")
	check(cli.hud.pause_box.back() and cli.hud.pause_box.sub == "", "y se vuelve a la pausa")
	cli.hud.pause_box.visible = false

func _guardado() -> void:
	print("-- guardado")
	var got: Dictionary = w.achievements.players[pname]["got"].duplicate()
	check(SaveStore.save("tmp logros", w.save_dict()), "guardar")
	var d := SaveStore.load_world("tmp logros")
	check(d["version"] == SaveStore.VERSION and d["project"]["lit"] and d["achievements"][pname]["got"] == got, "guarda faro y logros")
	w.load_state(d)
	check(w.project.lit() and w.achievements.players[pname]["got"] == got, "se cargan")
	w.achievements.join(cid)
	d.erase("project")
	d.erase("achievements")
	w.load_state(d)
	check(not w.project.founded() and w.achievements.players.is_empty(), "una partida sin esas claves carga vacía")
