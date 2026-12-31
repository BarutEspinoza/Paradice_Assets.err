# © 2026 Byleem Codex.
# Sonido: ids, buses, polifonía, superficie de los pasos, ambiente por bioma, ganchos y partida sin errores.
#   godot --headless --path . -s tests/test_audio.gd
extends SceneTree

var fails := 0

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func wait(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	await process_frame
	var s: Node = root.get_node("Sonido")
	var S: Script = s.get_script()
	var k: Dictionary = S.get_script_constant_map()
	check(s.mudo, "sin cabeza queda silenciado")
	for b in ["Master", "Musica", "Efectos", "Ambiente"]:
		check(AudioServer.get_bus_index(b) >= 0, "existe el bus " + b)
	check(ResourceLoader.exists("res://default_bus_layout.tres"), "hay default_bus_layout.tres")
	# todo id referenciado existe y carga, con todas sus variantes
	var ids: Array = k["EFECTOS"].keys() + k["BUCLES"].keys() + k["MUSICA"].keys() + k["AMBIENTES"] + k["EDIFICIO_BUCLE"].values()
	ids.append_array(k["MENSAJES"].map(func(m): return m[1]))
	var re := RegEx.create_from_string("(?:play\\(|return |_capa\\()\"((?:paso|ui|ambiente|musica|nado|construir|puerta|herido|golpe)_[a-z_]+)\"")
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			for m in re.search_all(FileAccess.get_file_as_string("res://scripts/" + f)):
				ids.append(m.get_string(1))
	var faltan: Array = []
	for id in ids:
		if not s.existe(id):
			faltan.append(id)
			continue
		for i in s._meta[id].size():
			if s.stream(id, i) == null:
				faltan.append(id + " #%d" % i)
	check(faltan.is_empty(), "todos los sonidos referenciados existen (%d) %s" % [ids.size(), faltan])
	# polifonía y alcance
	s.hay_oyente = true
	s.oyente = Vector2.ZERO
	for i in 12:
		s.play("paso_hierba", Vector2(1, 0))
	check(s.activas("paso_hierba") == int(k["EFECTOS"]["paso_hierba"][1]), "polifonía de los pasos: %d" % s.activas("paso_hierba"))
	for id in k["EFECTOS"]:
		for i in 6:
			s.play(id)
	var dentro := true
	for id in k["EFECTOS"]:
		dentro = dentro and s.activas(id) <= int(k["EFECTOS"][id][1])
	check(dentro and s._voces.size() == int(k["VOCES"]), "ningún sonido pasa su límite ni crece la reserva de voces")
	check(s.play("paso_hierba", Vector2(500, 0)) == -1, "fuera de alcance no suena")
	s.callar()
	# superficies y ambiente (funciones puras)
	for c in [["nieve", WorldGen.S_EARTH, 0, false, "paso_nieve"], ["playa", WorldGen.S_SAND, 0, false, "paso_arena"],
			["bosque", WorldGen.S_GRAVEL, 0, false, "paso_piedra"], ["bosque", WorldGen.S_EARTH, WorldGen.K_PATH, false, "paso_tierra"],
			["bosque", WorldGen.S_EARTH, WorldGen.K_PATH, true, "paso_piedra"], ["bosque", WorldGen.S_EARTH, 0, false, "paso_hierba"]]:
		check(S.superficie_de(c[0], c[1], c[2], c[3]) == c[4], "superficie %s/%d/%d -> %s" % [c[0], c[1], c[2], c[4]])
	for c in [[WorldGen.R_MEADOW, false, "ambiente_bosque_dia"], [WorldGen.R_FOREST, true, "ambiente_noche"],
			[WorldGen.R_BEACH, false, "ambiente_playa_olas"], [WorldGen.R_SEA, false, "ambiente_playa_olas"],
			[WorldGen.R_SNOW, false, "ambiente_viento_nieve"], [WorldGen.R_MOUNTAIN, true, "ambiente_viento_nieve"]]:
		check(S.ambiente_para(c[0], c[1]) == c[2], "ambiente de la región %d -> %s" % [c[0], c[2]])
	for m in [["Te faltan: 2 piedra", "ui_error"], ["Se ha roto: hacha.", "herramienta_rompe"], ["Hogar construido: aquí reaparecerás.", "hogar_construido"],
			["Has fabricado: Tabla", "fabricar_listo"], ["Horno mejorado al nivel 2", "nivel_mejora"]]:
		s.historial.clear()
		s.mensaje(m[0])
		check(s.historial == ([m[1]] as Array[String]), "mensaje -> " + m[1])
		s.callar()
	# partida de verdad
	s.mudo = false       # el controlador de audio de prueba recorre también la reproducción
	var main: Node = load("res://main.tscn").instantiate()
	main.show_menu = false
	main.render_enabled = false
	root.add_child(main)
	await process_frame
	main.start_solo(1234, 62500.0, "Oido", Color.RED)
	var w: World = main.world
	var t0 := Time.get_ticks_msec()
	while (w.chunks.size() < 9 or main.local_player == null) and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	var p: Player = main.local_player
	await wait(40)
	check(s.hay_oyente and s.ambiente_actual() != "", "ambiente en marcha: " + s.ambiente_actual())
	# pasos al ritmo de la animación
	s.historial.clear()
	p.injected_dir = Vector2(1, 0)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		await process_frame
	p.injected_dir = Vector2.ZERO
	var pasos: int = s.historial.filter(func(i): return i.begins_with("paso_")).size()
	check(pasos >= 3 and pasos <= 12, "pasos al andar 2 s: %d" % pasos)
	p.injected["rodar"] = true
	await wait(20)
	p.injected.clear()
	check("voltereta" in s.historial, "voltereta")
	# bloque de tablas bajo los pies y orilla
	var t := Vector2i(floori(p.px), floori(p.pz))
	var bk := Vector3i(t.x, Building.FLOOR_H, t.y)
	s.historial.clear()
	w.cl_blk(bk, {"p": "suelo", "m": "madera", "r": 0})
	check("construir_colocar" in s.historial, "colocar bloque suena")
	check(s.superficie(w, t.x + 0.5, t.y + 0.5, w.building.base_y(t)) == "paso_madera", "pisar tablas")
	w.cl_blk(bk, {"p": "suelo", "m": "piedra", "r": 0})
	check(s.superficie(w, t.x + 0.5, t.y + 0.5, w.building.base_y(t)) == "paso_piedra", "pisar losas")
	w.cl_blk(bk, {})
	check("construir_quitar" in s.historial, "quitar bloque suena")
	var agua := Vector2(INF, INF)
	for r in range(5, 300):
		for a in 90:
			var q := Vector2.from_angle(TAU * a / 90.0) * r
			if agua.x == INF and w.wg.tile_is_water(q.x, q.y):
				agua = q
	check(agua.x != INF, "hay agua cerca del inicio")
	if agua.x != INF:
		check(s.superficie(w, agua.x, agua.y, 0.0) == "paso_agua_vadeo", "vadear")
		check(s.agua_cerca(w.wg, agua.x, agua.y)[0] != "", "ambiente de agua junto a la orilla")
	# puerta, bucle de estación, daño y música
	s.historial.clear()
	var door := Vector3i(t.x + 3, 0, t.y)
	w.cl_blk(door, {"p": "puerta", "m": "madera", "r": 0})
	w.cl_blk(door, {"p": "puerta", "m": "madera", "r": 0, "o": true})
	check("puerta_abrir" in s.historial, "puerta")
	w.cl_blk(door, {})
	w._d(w.chunk_of(t), true)["bld"][t + Vector2i(2, 2)] = {"type": "horno", "level": 1, "owner": 1, "stock": 0.0}
	await wait(60)
	s._t_entorno = 0.0
	await wait(3)
	check(s._bucles.has("horno_loop"), "bucle del horno cerca")
	s.historial.clear()
	p.take_damage(12.0)
	await wait(5)
	check("herido_fuerte" in s.historial, "daño")
	s.noche_forzada = true
	s._musica_espera = 0.0
	await wait(10)
	check(s.musica_id == "musica_noche", "de noche suena la pieza de noche: " + s.musica_id)
	s.noche_forzada = false
	main.back_to_menu()
	await wait(60)
	check(s._bucles.is_empty(), "al salir al menú se apagan los bucles")
	s.callar()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	main.queue_free()
	await wait(3)
	quit(fails)
