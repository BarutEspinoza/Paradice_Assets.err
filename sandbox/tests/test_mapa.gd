# © 2026 Byleem Codex.
# Brújula y mapa: celdas de 250 m, solo lo descubierto, capas, marcas, guardado por jugador, gen 2 y 3,
# teclado, mando y anfitrión con un cliente.
#   godot --headless --path . -s tests/test_mapa.gd
extends SceneTree

const PORT := 17811

var fails := 0

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func _initialize() -> void:
	World.new_gen = 2
	_run()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func wait_until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func make_main(nm: String) -> Node:
	var m: Node = load("res://main.tscn").instantiate()
	m.name = nm
	m.show_menu = false
	m.render_enabled = false
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + nm))
	root.add_child(m)
	return m

func send(ev: InputEvent) -> void:
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await frames(2)

func key(code: int) -> void:
	for on in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = on
		await send(ev)

func pad(b: int, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = b
	ev.pressed = down
	await send(ev)

func tap(b: int) -> void:
	await pad(b, true)
	await pad(b, false)

func units() -> void:
	print("celdas y guardado")
	var e := Mapa.empty()
	var c := Vector3i(0, -3, 70)
	check(not Mapa.is_known(e, c), "al empezar no hay nada descubierto")
	Mapa.discover(e, c)
	check(Mapa.is_known(e, c) and not Mapa.is_known(e, c + Vector3i(0, 1, 0)), "solo la celda descubierta")
	check(not Mapa.is_known(e, Vector3i(1, -3, 70)), "cada capa lleva su mapa")
	for z in 64:
		for x in 64:
			Mapa.discover(e, Vector3i(0, x, z))
	check(e["blk"][Vector3i(0, 0, 0)].is_empty() and Mapa.is_known(e, Vector3i(0, 5, 5)), "un bloque entero no guarda bytes")
	# peor caso: el tope de bloques a medias y de marcas
	var big := Mapa.empty()
	for i in 3000:
		Mapa.discover(big, Vector3i(i % 9, (i / 9) * 64, 0))
	for i in 200:
		Mapa.add_mark(big, 0, i, i, 1)
	var bytes := var_to_bytes(big).size()
	check(big["blk"].size() == Mapa.MAX_BLOCKS and big["marks"].size() == Mapa.MAX_MARKS and bytes < 1000000, "peor caso %d bytes (< 1 MB)" % bytes)
	# todo el disco de la v3 en superficie
	var full := Mapa.empty()
	var half := PackedByteArray()
	half.resize(Mapa.BYTES)
	for z in range(-16, 16):
		for x in range(-16, 16):
			full["blk"][Vector3i(0, x, z)] = half
	bytes = var_to_bytes(full).size()
	check(bytes < 1000000, "toda la superficie de la v3 sin bloques enteros: %d bytes" % bytes)
	check(not Mapa.add_mark(e, 0, NAN, 0.0, 0) and not Mapa.add_mark(e, 9, 0.0, 0.0, 0) and not Mapa.add_mark(e, 0, 0.0, 0.0, 7), "las marcas raras se rechazan")
	Mapa.add_mark(e, 0, 100.0, 100.0, 2)
	Mapa.del_mark(e, 1, 100.0, 100.0)
	check(e["marks"].size() == 1, "quitar en otra capa no borra")
	Mapa.del_mark(e, 0, 100.0, 100.0)
	check(e["marks"].is_empty(), "quitar la marca")

func solo() -> void:
	print("partida de uno (gen 2)")
	var m := make_main("Solo")
	await frames(1)
	m.start_solo(4321, 62500.0, "Ana", Color.RED)
	for id in m.world.bosses.list():       # sin marcas automáticas de guaridas: aquí se cuentan las del jugador
		m.world.bosses.state_of(id)["defeated"] = true
	var w: World = m.world
	var p: Player = m.local_player
	var mapa: Mapa = w.mapa
	var here := Mapa.cell_of(w.wg, p.px, p.pz)
	check(await wait_until(func(): return Mapa.is_known(mapa.mine(), here), 3.0), "se descubre donde estás")
	check(not Mapa.is_known(mapa.mine(), here + Vector3i(0, 8, 0)), "lo lejano sigue oculto")
	p.teleport(2100.5, 0.5)
	var far := Mapa.cell_of(w.wg, 2100.5, 0.5)
	check(await wait_until(func(): return Mapa.is_known(mapa.mine(), far), 3.0), "al viajar se descubre el destino")
	var map: UIMapa = m.hud.mapa
	await key(KEY_M)
	check(map.visible and not p.input_enabled, "M abre el mapa y detiene al personaje")
	await frames(20)
	check(not map._blocks.is_empty(), "pinta los bloques descubiertos")
	var cell := Vector2(far.y, far.z)
	var block := Vector3i(0, far.y >> 6, far.z >> 6)
	var img: Image = map._blocks[block]["img"]
	check(img.get_pixel(far.y & 63, far.z & 63).a > 0.9 and img.get_pixel((far.y + 20) & 63, (far.z + 20) & 63).a < 0.1, "pintado solo lo descubierto")
	map.toggle_mark(map.to_screen(cell + Vector2(0.5, 0.5)))
	check(mapa.mine()["marks"].size() == 1, "clic pone una marca")
	map.toggle_mark(map.to_screen(cell + Vector2(0.5, 0.5)))
	check(mapa.mine()["marks"].is_empty(), "otro clic la quita")
	await key(KEY_T)
	await key(KEY_F)
	check(mapa.mine()["marks"].size() == 1 and mapa.mine()["marks"][0]["t"] == 1, "T cambia el tipo y F marca el centro")
	await key(KEY_ESCAPE)
	check(not map.visible and p.input_enabled and not m.hud.pause_box.visible, "Esc cierra sin abrir la pausa")

	# mando: View corto = inventario; mantenido = mapa
	await tap(JOY_BUTTON_BACK)
	await frames(3)
	check(m.ui.any_open() and not map.visible, "View corto abre el inventario")
	await tap(JOY_BUTTON_BACK)
	await pad(JOY_BUTTON_BACK, true)
	check(await wait_until(func(): return map.visible, 3.0), "View mantenido abre el mapa")
	await pad(JOY_BUTTON_BACK, false)
	check(map.visible and not m.ui.any_open(), "al soltar sigue abierto y sin inventario")
	var z0 := map.zoom
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	check(map.zoom == z0 - 1, "LB aleja")
	var n: int = mapa.mine()["marks"].size()
	await tap(JOY_BUTTON_A)
	check(mapa.mine()["marks"].size() != n, "A marca o desmarca en la cruz")
	await tap(JOY_BUTTON_B)
	check(not map.visible and p.input_enabled, "B cierra")

	# construyendo, M no abre el mapa
	m.build.set_active(true)
	await key(KEY_M)
	check(not map.visible, "en modo construcción M cambia de material")
	m.build.set_active(false)

	# F3: las coordenadas solo con las ayudas de prueba
	await frames(2)
	check(not m.hud.dbg_lbl.visible, "sin F3 no hay coordenadas")
	m.ui.toggle_debug()
	await frames(2)
	check(m.hud.dbg_lbl.visible and m.hud.dbg_lbl.text.begins_with("X "), "con F3 sí")
	m.ui.close_all()

	# guardar y volver a cargar
	if mapa.mine()["marks"].is_empty():
		mapa.mark(0, 5.0, 5.0, 3)
	var data: Dictionary = bytes_to_var(var_to_bytes(w.save_dict()))
	check(data["maps"].has("Ana") and not data["maps"]["Ana"]["marks"].is_empty(), "se guarda por jugador")
	mapa.load_state(data)
	check(Mapa.is_known(mapa.entry("Ana"), far) and Mapa.is_known(mapa.entry("Ana"), here), "se recupera lo descubierto")
	mapa.load_state({})
	check(mapa.entry("Ana")["blk"].is_empty(), "un mundo sin mapas empieza vacío")
	mapa.load_state(data)
	w.host_name = "Ana"
	w.names[1] = "Bea"
	mapa.join(1)
	check(Mapa.is_known(mapa.entry("Bea"), far), "el anfitrión conserva el mapa si cambia de nombre")
	w.names[1] = "Ana"

	print("capas (gen 3)")
	w.start(777, 250000.0, {}, w.game_time, {}, 3)
	mapa.load_state({})
	var wg: WorldGen = w.wg
	p.teleport(0.5, 0.5)
	var ground := Mapa.cell_of(wg, p.px, p.pz)
	check(await wait_until(func(): return Mapa.is_known(mapa.mine(), ground), 3.0) and ground.x == 0, "gen 3: superficie")
	var under := wg.to_plane(1500.5, 900.5, 2)
	var uc := Mapa.cell_of(wg, under[0], under[1])
	check(uc == Vector3i(2, 6, 3), "la celda bajo tierra usa coordenadas de superficie (%s)" % str(uc))
	p.teleport(under[0], under[1])
	check(await wait_until(func(): return Mapa.is_known(mapa.mine(), uc), 3.0), "se descubre en la capa 2")
	check(not Mapa.is_known(mapa.mine(), Vector3i(0, uc.y, uc.z)) and not Mapa.is_known(mapa.mine(), uc + Vector3i(0, 1, 0)), "sin destapar la superficie ni las vecinas")
	map.open()
	await frames(20)
	check(map.layer == 2 and map.layers() == [0, 2], "el mapa abre en la capa que pisas")
	var color := UIMapa.cell_color(wg, 2, uc.y, uc.z)
	check(color != UIMapa.cell_color(wg, 0, uc.y, uc.z), "cada capa tiene sus colores")
	await key(KEY_PAGEUP)
	check(map.layer == 0, "RePág cambia de capa")
	map.close()
	var mini: UIMinimap = m.hud.minimap
	var rock := Vector2i.ZERO
	for i in 4000:
		var t := Vector2i(floori(under[0]) + i % 61 - 30, floori(under[1]) + i / 61 - 30)
		if wg.is_rock(t.x, t.y):
			rock = t
			break
	check(rock != Vector2i.ZERO and mini._color(wg, rock.x, rock.y).is_equal_approx(WorldGen3.MAP_ROCK), "minimapa: la roca se ve como roca")
	m.back_to_menu()
	await frames(2)
	m.queue_free()
	await frames(2)

func multi() -> void:
	print("anfitrión y cliente")
	var srv := make_main("Srv")
	await frames(1)
	check(srv.host_game(PORT, 99, 62500.0, "Host", Color.RED) == OK, "anfitrión en el puerto %d" % PORT)
	for id in srv.world.bosses.list():
		srv.world.bosses.state_of(id)["defeated"] = true
	# lo que el mundo ya guardaba del invitado
	var saved := Mapa.empty()
	Mapa.discover(saved, Vector3i(0, 40, 40))
	srv.world.mapa.maps["Luis"] = saved
	var cli := make_main("Cli")
	await frames(1)
	cli.join_game("127.0.0.1", PORT, "Luis", Color.BLUE)
	check(await wait_until(func(): return cli.local_player != null and Mapa.is_known(cli.world.mapa.mine(), Vector3i(0, 40, 40)), 10.0), "el cliente recibe su mapa guardado")
	var here := Mapa.cell_of(cli.world.wg, cli.local_player.px, cli.local_player.pz)
	check(await wait_until(func(): return Mapa.is_known(cli.world.mapa.mine(), here) and Mapa.is_known(srv.world.mapa.entry("Luis"), here), 5.0), "descubren los dos la misma celda")
	cli.world.mapa.mark(0, 321.0, 654.0, 2)
	check(await wait_until(func(): return srv.world.mapa.entry("Luis")["marks"].size() == 1, 5.0), "la marca llega al anfitrión")
	check(srv.world.mapa.entry("Host")["marks"].is_empty(), "cada jugador tiene sus marcas")
	cli.world.mapa.unmark(0, 321.0, 654.0)
	check(await wait_until(func(): return srv.world.mapa.entry("Luis")["marks"].is_empty(), 5.0), "y se quita también allí")
	check(srv.world.save_dict()["maps"].keys().size() == 2, "se guardan los dos")
	cli.back_to_menu()
	srv.back_to_menu()

func _run() -> void:
	units()
	await solo()
	await multi()
	print("FALLOS: %d" % fails)
	quit(1 if fails > 0 else 0)
