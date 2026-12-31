# © 2026 Byleem Codex.
# Granja viva: vivero y mina solo con animal y forraje (8 por minuto, 20 de forraje por hora real), pantalla del
# edificio con ratón y mando, lo que se ve, desplantador, mochilas, sacrificio y guardado. Anfitrión + cliente.
#   godot --headless --path . -s tests/test_granja.gd
extends SceneTree

const PORT := 17806
var fails := 0
var srv: Node
var cli: Node
var w: World
var d: AnimalDirector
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

func _initialize() -> void:
	World.new_gen = 2
	_run()

func flat(t: Vector2i, n: int) -> bool:
	var lv := w.wg.level(t.x, t.y)
	for x in n:
		for z in n:
			var q := t + Vector2i(x, z)
			if w.wg.level(q.x, q.y) != lv or w.wg.is_water_tile(q.x, q.y, lv) or w.wg.ramp_at(q.x, q.y, lv) != WorldGen.NONE_RAMP:
				return false
	return lv < 1000

func find_flat(n: int) -> Vector2i:
	for r in range(8, 400, 3):
		for a in 24:
			var at := Vector2.from_angle(TAU * a / 24.0) * r
			var t := Vector2i(floori(at.x), floori(at.y))
			if flat(t, n):
				return t
	return Vector2i(8, 8)

func clear_zone(o: Vector2i, n: int) -> void:
	for x in range(-3, n + 3):
		for z in range(-3, n + 3):
			var t := o + Vector2i(x, z)
			w._d(w.chunk_of(t), true)["rm"][t] = w.game_time + 1.0e9

## Edificio puesto como lo dejaban las versiones anteriores: sin forraje ni motivo.
func put(type: String, t: Vector2i) -> Dictionary:
	var b := {"type": type, "level": 1, "owner": 1, "owner_name": "Anfitrion", "stock": 0.0, "items": {}, "buf": {}}
	w._d(w.chunk_of(t), true)["bld"][t] = b
	w._bc("cl_bld", [t.x, t.y, b])
	return b

func give(item: String, n: int = 1) -> void:
	w.give(cid, item, n, true)

func count(item: String) -> int:
	return Inv.count(w.inv[cid], item)

func empty_inv() -> void:
	w.inv[cid] = {}
	Inv.norm(w.inv[cid])
	w.send_inv(cid)

func hold(item: String) -> void:
	empty_inv()
	if item != "":
		w.inv[cid]["s"][0] = {"id": item, "n": 1}
		if Economy.max_dur(item) > 0:
			w.inv[cid]["s"][0]["d"] = Economy.max_dur(item)
		w.send_inv(cid)

func ev_key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e

func ev_pad(b: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = true
	return e

func labels(n: Node) -> String:
	var res := ""
	for l in n.find_children("*", "Label", true, false):
		if not l.is_queued_for_deletion():
			res += l.text + "\n"
	return res

func _run() -> void:
	SaveStore.root = "user://pruebas_granja_%d" % Time.get_ticks_usec()
	seed(7)
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	srv.new_difficulty = "tranquila"
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "Vivero")
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	w = srv.world
	d = w.animals
	d.auto_spawn = false
	w.enemies.auto_spawn = false
	w.sky.forced_season = 2
	w.sky.forced_state = "despejado"
	w.hit_cooldown = 0.0
	cid = cli.local_player.peer_id
	cli.world.message.connect(func(t): msgs.append(t))
	var o := find_flat(14)
	clear_zone(o, 14)
	await building_tests(o)
	await trowel_tests(o)
	await bag_tests(o)
	await slaughter_tests(o)
	await save_tests(o)
	print("fallos: ", fails)
	srv._stop_net()
	quit(1 if fails > 0 else 0)

func building_tests(o: Vector2i) -> void:
	print("-- vivero y mina")
	var at := o + Vector2i(3, 3)
	var mat := o + Vector2i(9, 3)
	var cp: Player = cli.local_player
	var cw: World = cli.world
	var mill := put("aserradero", at)
	var mine := put("mina", mat)
	mill["owner"] = cid
	mill["buf"] = {"tronco": 5}
	w.eco.produce(60.0)
	check(int(mill["buf"]["tronco"]) == 5 and Eco.total(mine["buf"]) == 0, "sin animal no producen y no se pierde lo almacenado")
	check(mill["why"] == "sin_animal" and mine["why"] == "sin_animal", "y anotan que falta el animal")
	check(await wait_until(func(): return cw.get_bld(at).get("why", "") == "sin_animal", 3.0), "el cliente lo sabe")

	cp.teleport(at.x + 0.5, at.y - 1.2)
	await wait_secs(0.6)
	cli.ui.open_building(at)
	var panel: BuildingScreen = cli.ui.bld_panel
	await wait_secs(0.3)
	check(labels(panel).contains("PARADO") and labels(panel).contains("Desde esta versión"), "la pantalla dice que está parado y por qué")
	check(panel.marks["animal"].disabled, "sin animal cerca no se puede asignar")

	var ox := d.spawn("buey", Vector2(o.x + 1.5, o.y + 1.5), false, true)
	d.spawn("caballo", Vector2(o.x + 2.5, o.y + 1.5), false, true)
	d.spawn("vaca", Vector2(o.x + 3.5, o.y + 1.5), true, true)
	d.spawn("vaca", Vector2(o.x + 1.5, o.y + 40.5), false, true)
	d.dirty = true
	check(await wait_until(func(): return cw.animals.candidates(at, cid).size() == 1, 3.0), "solo vale un buey o vaca adulto, propio y cercano")
	await wait_secs(0.5)
	panel.marks["animal"].pressed.emit()          # ratón
	check(await wait_until(func(): return ox.work == at, 3.0), "el cliente asigna el buey con el ratón")
	check(await wait_until(func(): return mill.get("why", "x") == "", 2.0), "un buey recién capturado, aún saciado, ya trabaja")
	check(await wait_until(func(): return cw.animals.assigned(at) != null, 2.0), "el cliente sabe quién trabaja")
	panel.handle(ev_key(KEY_T))
	check(await wait_until(func(): return ox.work == null, 3.0), "y lo quita con la tecla T")
	check(await wait_until(func(): return cw.animals.assigned(at) == null, 2.0), "el cliente sabe que ya no hay nadie")
	await wait_secs(0.5)
	panel.handle(ev_pad(JOY_BUTTON_LEFT_SHOULDER))
	check(await wait_until(func(): return ox.work == at, 3.0), "y lo vuelve a poner con LB del mando")

	ox.reserve = 0.0
	w.eco.produce(60.0)
	check(int(mill["buf"]["tronco"]) == 5 and mill["why"] == "sin_forraje", "sin forraje se para (%s)" % mill["why"])
	check(await wait_until(func(): return msgs.has("Aserradero parado: el animal no tiene forraje."), 2.0), "avisa al dueño")
	await wait_secs(0.5)
	check(labels(panel).contains("Parado: el animal no tiene forraje."), "la pantalla lo explica")
	empty_inv()
	give("forraje", 30)
	await wait_secs(0.5)
	panel.handle(ev_pad(JOY_BUTTON_RIGHT_SHOULDER))
	check(await wait_until(func(): return count("forraje") == 0, 3.0), "mete el forraje con RB")
	check(await wait_until(func(): return ox.reserve > 0.0 and mill.get("why", "x") == "", 4.0), "el buey come y el vivero arranca")
	give("forraje", 5)
	await wait_secs(0.5)
	panel.marks["feed"].pressed.emit()
	check(await wait_until(func(): return count("forraje") == 0, 3.0), "también con el botón")
	panel.handle(ev_key(KEY_G))
	await wait_secs(0.3)
	mill["buf"] = {}
	mill["t"] = 0.0
	w.eco.produce(60.0)
	check(int(mill["buf"].get("tronco", 0)) == 8, "con animal y forraje: 8 troncos por minuto (%s)" % str(mill["buf"]))

	var before := Eco.total(mill["feed"])
	ox.reserve = 0.5
	d.live(3600.0 / Clock.DAY_S)
	var eaten := before - Eco.total(mill["feed"])
	check(eaten >= 19 and eaten <= 21, "una hora real de trabajo gasta 20 de forraje (%d)" % eaten)

	print("-- lo que se ve")
	cp.teleport(at.x + 0.5, at.y - 1.2)
	var c := Vector2(at.x + 0.5, at.y + 0.5 + AnimalDirector.cfg("vivero_dz"))
	var r := AnimalDirector.cfg("vivero_radio")
	var angles := {}
	var frames := {}
	var on_ring := true
	var t0 := Time.get_ticks_msec()
	await wait_secs(0.4)
	while Time.get_ticks_msec() - t0 < 9000:
		var rel := ox.combat_pos() - c
		on_ring = on_ring and absf(rel.length() - r) < 0.05 and ox.moving
		angles[posmod(roundi(atan2(rel.x, rel.y) / (PI / 4.0)), 8)] = true
		var shown: Dictionary = cw.animals.farm.shown.get(at, {})
		if not shown.is_empty():
			var m: SpriteActor = shown["actors"]["vivero"]
			if m.anim == "girar":
				frames[m.fixed_frame] = true
		await process_frame
	check(on_ring and angles.size() >= 4, "el buey da vueltas alrededor de la máquina (%d octavos)" % angles.size())
	check(frames.size() >= 4, "en el cliente el brazo del vivero gira con él (%d posiciones)" % frames.size())
	check(cw.animals.list[ox.id].combat_pos().distance_to(ox.combat_pos()) < 0.8, "el cliente ve al buey donde está")

	mill["buf"] = {"tronco": Eco.capacity_of(mill)}
	w._bc("cl_bld", [at.x, at.y, mill])
	await wait_secs(0.4)
	var still := ox.combat_pos()
	await wait_secs(0.6)
	check(ox.combat_pos().distance_to(still) < 0.05 and cw.animals.farm.shown[at]["actors"]["vivero"].anim == "quieto", "lleno: el buey y la máquina se paran")
	mill["buf"] = {}

	var cow := d.spawn("vaca", Vector2(mat.x + 0.5, mat.y + 3.5), false, true)
	cp.teleport(mat.x + 0.5, mat.y - 1.2)
	d.dirty = true
	await wait_secs(0.6)
	cw.eco.ask("srv_assign", [mat.x, mat.y, cow.id])
	check(await wait_until(func(): return cow.work == mat and mine.get("why", "x") == "", 3.0), "una vaca en la mina")
	mine["buf"] = {}
	mine["t"] = 0.0
	w.eco.produce(60.0)
	check(int(mine["buf"].get("piedra", 0)) == 8, "la mina: 8 de piedra por minuto (%s)" % str(mine["buf"]))
	w._bc("cl_bld", [mat.x, mat.y, mine])
	await wait_secs(0.8)
	var cart: SpriteActor = cw.animals.farm.shown[mat]["actors"]["vagon"]
	var pile: SpriteActor = cw.animals.farm.shown[mat]["actors"]["monton"]
	var seen := {}
	var far := 0.0
	var x0 := cart.position.x
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6500:
		seen[cart.anim] = true
		far = maxf(far, absf(cart.position.x - x0))
		await process_frame
	check(seen.has("lleno") and seen.has("vacio") and far > 1.5, "el vagón sale lleno y vuelve vacío")
	var small := pile.fixed_frame
	mine["buf"] = {"piedra": Eco.capacity_of(mine) - 1}
	w._bc("cl_bld", [mat.x, mat.y, mine])
	await wait_secs(0.4)
	check(pile.visible and small == 0 and pile.fixed_frame == 2, "el montón crece con el almacén")

	cow.sick = true
	cow.care = -1.0
	d._health(cow)
	d.dirty = true
	mine["buf"] = {}
	w.eco.produce(60.0)
	check(Eco.total(mine["buf"]) == 0 and mine["why"] == "enfermo", "enferma no trabaja")
	check(await wait_until(func(): return cw.animals.list[cow.id].badge.visible and msgs.any(func(t): return t.contains("ha enfermado")), 3.0), "el cliente ve el icono y el aviso")
	cli.world.focus_x += 100.0
	await wait_secs(0.2)
	cow.sick = false
	d._health(cow)
	d.dirty = true
	cp.teleport(at.x + 0.5, at.y - 1.2)
	cli.ui.close_all()

func trowel_tests(o: Vector2i) -> void:
	print("-- desplantador")
	var cp: Player = cli.local_player
	var tile := o + Vector2i(3, 9)
	cp.teleport(tile.x + 0.5, tile.y - 1.2)
	await wait_secs(0.6)
	hold("")
	cli.world.eco.ask("srv_trowel", [tile.x, tile.y])
	await wait_secs(0.3)
	check(count("lombriz") == 0, "sin desplantador no hay nada")
	hold("pala_jardinero")
	var tries := 0
	while count("lombriz") == 0 and tries < 30:
		w._d(w.chunk_of(tile), true).erase("scrape")
		w.eco._dig_t.clear()
		cli.world.eco.ask("srv_trowel", [tile.x, tile.y])
		await wait_secs(0.12)
		tries += 1
	check(count("lombriz") > 0, "del suelo salen lombrices (%d intentos)" % tries)
	var got := {}
	for kind in ["rock", "tree", "twig"]:
		var pr := {}
		for r in range(4, 120):
			for i in range(-r, r + 1):
				for t in [Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)]:
					if pr.is_empty() and w.prop_present(t).get("kind", "") == kind:
						pr = w.prop_present(t)
			if not pr.is_empty():
				break
		if pr.is_empty():
			continue
		var t: Vector2i = pr["t"]
		cp.teleport(t.x + 0.5, t.y - 1.0)
		await wait_secs(0.6)
		for i in 6:
			w._d(w.chunk_of(t), true).erase("scrape")
			cli.world.eco.ask("srv_trowel", [t.x, t.y])
			await wait_secs(0.12)
		for k in ["musgo", "insecto", "caracol", "lombriz"]:
			if count(k) > 0:
				got[k] = true
		check(not w.is_removed(t), "%s: se rasca sin romperlo" % kind)
		var n := count("musgo") + count("insecto") + count("caracol") + count("lombriz")
		cli.world.eco.ask("srv_trowel", [t.x, t.y])
		await wait_secs(0.3)
		check(count("musgo") + count("insecto") + count("caracol") + count("lombriz") == n, "%s: hay que esperar para volver a rascar" % kind)
	check(got.has("musgo") and got.has("insecto") and got.has("caracol"), "musgo, insectos y caracoles %s" % str(got.keys()))

	var flower := {}
	for r in range(3, 150):
		for i in range(-r, r + 1):
			for t in [Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)]:
				if flower.is_empty() and w.prop_present(t).get("kind", "") == "flower":
					flower = w.prop_present(t)
		if not flower.is_empty():
			break
	var ft: Vector2i = flower["t"]
	cp.teleport(ft.x + 0.5, ft.y - 1.0)
	await wait_secs(0.6)
	hold("pala_jardinero")
	cli.world.eco.ask("srv_trowel", [ft.x, ft.y])
	check(await wait_until(func(): return w.is_removed(ft) and count("flor") == 1, 3.0), "una flor se arranca entera")
	var spot := o + Vector2i(6, 9)
	cp.teleport(spot.x + 0.5, spot.y - 1.6)
	await wait_secs(0.6)
	cli.world.ask("srv_place", ["flor", spot.x, spot.y])
	check(await wait_until(func(): return w.get_bld(spot).get("type", "") == "flor" and count("flor") == 0, 3.0), "y se planta en otro sitio")
	cli.world.eco.ask("srv_trowel", [spot.x, spot.y])
	check(await wait_until(func(): return w.get_bld(spot).is_empty() and count("flor") == 1, 3.0), "y se puede volver a mover")

func craft(rid: String) -> bool:
	var r: Dictionary = Economy.recipes[rid]
	var before := count(r["resultado"])
	cli.world.eco.ask("srv_craft", [rid, 1])
	if not await wait_until(func(): return w.eco.jobs.has(cid), 1.5):
		print("    no fabrica ", rid, ": ", w.eco.why_not(cid, rid))
		return false
	w.eco.tick(float(r["tiempo_s"]) + 0.1)
	return count(r["resultado"]) > before

func bag_tests(o: Vector2i) -> void:
	print("-- curtido y mochilas")
	var base := o + Vector2i(9, 9)
	put("curtidor", base)
	put("telar", base + Vector2i(1, 0))
	cli.local_player.teleport(base.x + 0.5, base.y - 1.2)
	await wait_secs(0.6)
	empty_inv()
	for k in ["curtidor", "telar", "yunque", "mesa_trabajo"]:
		w.inv[cid]["known"][k] = true
	give("mochila_basica")
	for e in [["piel", 12], ["sal", 12], ["resina", 12], ["fibra", 60], ["lana", 15], ["cuerda", 6], ["lingote_hierro", 4]]:
		give(e[0], e[1])
	var ok := true
	for i in 4:
		ok = await craft("cuero") and ok
	for i in 3:
		ok = await craft("tela") and ok
	for i in 3:
		ok = await craft("tela_lana") and ok
	check(ok and count("cuero") == 4 and count("tela") == 6, "piel, sal y resina dan cuero; fibra o lana dan tela")
	check(await craft("mochila_intermedia"), "mochila intermedia")
	cli.world.eco.ask("srv_slot", ["bag", 0])
	check(await wait_until(func(): return w.inv[cid]["bag"] == "mochila_intermedia" and Inv.capacity(w.inv[cid]) == 18, 3.0), "puesta: 18 huecos")
	for i in 8:
		ok = await craft("cuero") and ok
	for i in 8:
		ok = await craft("tela") and ok
	check(ok and await craft("mochila_viajero"), "mochila de viajero")
	cli.world.eco.ask("srv_slot", ["bag", 0])
	check(await wait_until(func(): return w.inv[cid]["bag"] == "mochila_viajero" and Inv.capacity(w.inv[cid]) == 21, 3.0), "puesta: 21 huecos")

func slaughter_tests(o: Vector2i) -> void:
	print("-- sacrificio")
	var sheep := d.spawn("oveja", Vector2(o.x + 6.5, o.y + 12.5), false, true)
	var cp: Player = cli.local_player
	cp.teleport(o.x + 6.5, o.y + 11.2)
	await wait_secs(0.6)
	hold("lanza_piedra")
	var id := sheep.id
	cli.world.eco.ask("srv_animal", [id])
	await wait_secs(0.2)
	cli.world.eco.ask("srv_animal", [id])
	await wait_secs(0.3)
	cli.world.eco.ask("srv_animal", [id])
	await wait_secs(0.3)
	check(d.list.has(id), "con la tecla mantenida no se sacrifica")
	await wait_secs(1.0)
	# la oveja pasea mientras tanto: hay que volver a su lado
	cp.teleport(sheep.combat_pos().x, sheep.combat_pos().y - 1.0)
	await wait_secs(0.4)
	cli.world.eco.ask("srv_animal", [id])
	check(await wait_until(func(): return not d.list.has(id) and count("piel") == 2 and count("carne_cruda") == 2, 3.0), "a la segunda pulsación: piel y carne")

func save_tests(o: Vector2i) -> void:
	print("-- guardado")
	var at := o + Vector2i(3, 3)
	var mat := o + Vector2i(9, 3)
	var feed: int = Eco.total(w.get_bld(at)["feed"])
	var worker := d.assigned(at).id
	var old := o + Vector2i(12, 12)
	var b := put("mina", old)
	b["buf"] = {"piedra": 33}
	check(SaveStore.save("ViveroCopia", w.save_dict()), "se guarda")
	cli._stop_net()
	srv._stop_net()
	await wait_secs(0.3)
	cli.queue_free()
	srv.start_solo(2024, 62500.0, "Anfitrion", Color.RED, "ViveroCopia")
	w = srv.world
	d = w.animals
	d.auto_spawn = false
	check(await wait_until(func(): return d.assigned(at) != null and d.assigned(at).id == worker and d.assigned(mat) != null, 5.0), "al cargar siguen asignados")
	check(Eco.total(w.get_bld(at).get("feed", {})) <= feed and Eco.total(w.get_bld(at).get("feed", {})) >= feed - 2, "con su forraje (%d)" % feed)
	check(await wait_until(func(): return w.get_bld(old).get("why", "") == "sin_animal", 3.0) and int(w.get_bld(old)["buf"]["piedra"]) == 33, "un edificio de antes queda parado sin perder nada")
