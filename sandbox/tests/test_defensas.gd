# © 2026 Byleem Codex.
# Defensas (etapa 6): colocar, aguante y daño, reparar, tranca, trampas, torres, guardar y red.
#   godot --headless --path . -s tests/test_defensas.gd
# Con capturas (necesita pantalla): godot --path . -s tests/test_defensas.gd -- capturas=/ruta
extends "res://tests/test_construccion.gd"

const DPORT := 17819

func put_d(piece: String, x: int, z: int) -> bool:
	w.building_ask("srv_place", [piece, "madera", key(x, 0, z), 0])
	return w.building.get_block(key(x, 0, z)).get("d", "") == piece

func mats(world: World, id: int) -> void:
	for k in ["yunque", "fundicion"]:
		Inv.norm(world.inv.get_or_add(id, {}))["known"][k] = true
	stock(world, id, {"tronco": 99, "cuerda": 50, "piedra_cortada": 99, "tablones": 198, "lingote_hierro": 20, "clavos": 99,
		"lingote_bronce": 10, "argamasa": 40, "palos": 99})

func hold(world: World, id: int, item: String) -> void:
	var inv := Inv.norm(world.inv[id])
	if Inv.count(inv, item) == 0:
		world.give(id, item, 1, true)
	for i in inv["s"].size():
		if inv["s"][i] != null and inv["s"][i]["id"] == item:
			var tmp: Variant = inv["s"][0]
			inv["s"][0] = inv["s"][i]
			inv["s"][i] = tmp
	inv["sel"] = 0
	world.send_inv(id)

func enemy_at(x: float, z: float) -> Enemy:
	var e: Enemy = w.enemies.spawn("limo", Vector2(o.x + x, o.y + z))
	e.max_hp = 500.0
	e.hp = 500.0
	return e

func move(e: Enemy, x: float, z: float) -> void:
	e.st.x = o.x + x
	e.st.z = o.y + z

func _run() -> void:
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("capturas="):
			shots = a.trim_prefix("capturas=")
	SaveStore.root = "user://pruebas_defensas_%d" % Time.get_ticks_usec()
	if shots != "":
		await capture(shots)
		quit(0)
		return
	var m := make_main("Solo")
	await process_frame
	m.start_solo(1234, 62500.0, "Ana", Color.RED, "Fuerte")
	await phys(5)
	w = m.world
	p = m.local_player
	w.enemies.auto_spawn = false
	w.enemies.frozen = true
	o = find_plot(w)
	check(o.x != 9999, "hay un terreno llano (%s)" % o)
	await at(4.5, 7.5)
	await wait_until(func(): return w.chunks.size() >= 20, 20.0)
	var b: Building = w.building
	var d: Estructuras = w.defense

	# colocar
	check(not put_d("empalizada", 0, 0), "sin materiales no se construye")
	mats(w, 1)
	var n := count("tronco")
	check(put_d("empalizada", 0, 0) and b.get_block(key(0, 1, 0)).get("top", 0) == 1, "empalizada de dos niveles")
	check(count("tronco") == n - 3, "cuesta 3 troncos")
	check(put_d("empalizada", 1, 0) and b.mask_of(key(0, 0, 0), b.get_block(key(0, 0, 0))) == 3, "los tramos se unen")
	check(put_d("muro_adarve", 2, 0), "muro con adarve")
	check(put_d("porton", 3, 0) and b.get_block(key(3, 2, 0)).get("d", "") == "porton", "portón de tres niveles")
	check(put_d("porton_reforzado", 4, 0), "portón reforzado")
	check(not put_d("torre_piedra", 6, 0), "la torre necesita un campanario debajo")
	check(put_d("campanario", 6, 0), "campanario")
	check(d.watchtowers().size() == 1 and d.watchtowers()[0]["vista_m"] == 30.0, "el vigía del campanario ve 30 m")
	check(put_d("foso", 0, 3) and put_d("estacas", 1, 3) and put_d("trampa_lazo", 2, 3) and put_d("cepo", 3, 3), "foso, estacas, lazo y cepo")
	check(b.solids(o.x + 0.5, o.y + 3.5).all(func(s): return absf(s[1] - (o.y + 3.5)) > 0.5), "las trampas no chocan")
	check(NpcPath.coste(w, o + Vector2i(0, 0)) == 0.0 and NpcPath.coste(w, o + Vector2i(3, 0)) == 2.0, "tu gente rodea la empalizada y abre el portón")

	# aguante
	check(d.breakable(o) and d.hp_left(o) == 200.0, "empalizada: 200")
	check(d.hp_left(o + Vector2i(3, 0)) == 300.0 and d.hp_left(o + Vector2i(4, 0)) == 600.0, "portones: 300 y 600")
	check(d.hp_left(o + Vector2i(6, 0)) == 250.0, "campanario: 250")
	check(not d.breakable(o + Vector2i(2, 0)) and not d.damage(o + Vector2i(2, 0), 9999.0), "la piedra no se rompe")
	check(not b.get_block(key(2, 0, 0)).has("dmg"), "ni recibe daño")
	stock(w, 1, {"ladrillo": 20})
	put("muro", 8, 0, 0, "ladrillo")
	check(not d.breakable(o + Vector2i(8, 0)), "el ladrillo tampoco")
	check(put("muro", 8, 0, 2) and put("muro", 8, 1, 2), "muro de madera de dos alturas")
	check(not d.damage(key(8, 1, 2), 100.0) and b.get_block(key(8, 0, 2)).get("dmg", 0.0) == 100.0, "los golpes van al pie del muro")
	check(d.damage(key(8, 0, 2), 100.0) and not b.column_used(o + Vector2i(8, 2)), "y al romperse cae la columna")

	# daño y reparación
	var broke: Array = []
	d.broken.connect(func(k, piece, who): broke.append(piece))
	check(not d.damage(o, 120.0, "bandido") and d.hp_left(o) == 80.0, "daño parcial (quedan %d)" % d.hp_left(o))
	check(d.crack_level(key(0, 0, 0), b.get_block(key(0, 0, 0))) == 2 and b.get_block(key(0, 1, 0)).has("dmg"), "se ve agrietada")
	b.srv_remove(key(0, 0, 0))
	check(not b.get_block(key(0, 0, 0)).is_empty(), "dañada no se desmonta (sería reparar gratis)")
	await at(0.5, 1.8)
	d.srv_repair(key(0, 0, 0))
	check(d.hp_left(o) == 80.0, "sin martillo no se repara")
	hold(w, 1, "martillo")
	var t0 := count("tronco")
	var c0 := count("cuerda")
	check(m._act_nearest(), "F con el martillo repara")
	check(d.hp_left(o) == 200.0 and count("tronco") == t0 - 1 and count("cuerda") == c0 - 1, "por el 30 %% (1 tronco, 1 cuerda)")
	check(Estructuras.repair_cost(Building.block_data("torre_piedra", "piedra", 0)) == {"piedra_cortada": 9, "argamasa": 3, "tablones": 3}, "torre: 30 % redondeado arriba")
	check(d.damage(o, 200.0) and b.get_block(key(0, 0, 0)).is_empty() and b.get_block(key(0, 1, 0)).is_empty(), "rota: desaparece entera")
	check(broke == ["empalizada"], "avisa de lo roto (%s)" % [broke])

	# tranca
	await at(3.5, 1.6)
	p.facing = PI
	check(d.barred(o + Vector2i(3, 0)), "portón cerrado = con tranca")
	await walk(Vector2(0, -1), 40)
	check(p.pz > o.y + 0.55, "no se pasa (z=%.2f)" % (p.pz - o.y))
	check(m.try_door() and b.get_block(key(3, 2, 0)).get("o", false) and not d.barred(o + Vector2i(3, 0)), "F quita la tranca y abre")
	m.try_door()

	# torre: segundo paso
	n = count("piedra_cortada")
	check(put_d("torre_piedra", 6, 0) and b.get_block(key(6, 3, 0)).get("d", "") == "torre_piedra", "torre sobre el campanario")
	check(count("piedra_cortada") == n - 30 and not d.breakable(o + Vector2i(6, 0)), "de piedra: no se rompe")
	check(d.watchtowers()[0]["vista_m"] == 50.0 and d.perches().size() == 2, "ve 50 m; dos sitios para arqueros")
	var tl := count("tablones")
	b.srv_remove(key(6, 2, 0))
	check(not b.column_used(o + Vector2i(6, 0)) and count("tablones") == tl + 30, "desmontarla devuelve torre y campanario")

	# subir al adarve con dos tramos de escalera
	stock(w, 1, {"piedra_cortada": 20, "palos": 20})
	await at(4.5, 7.5)
	check(put_d("muro_adarve", 6, 5), "adarve para subir")
	check(put("escalera", 4, 0, 5, "piedra", 1) and put("muro", 5, 0, 5, "piedra") and put("escalera", 5, 1, 5, "piedra", 1), "dos tramos de escalera")
	await at(3.3, 5.5)
	var y0 := p.py
	await walk(Vector2(1, 0), 60)
	check(p.py > y0 + 1.8, "se sube al adarve (%.2f m, x=%.2f)" % [p.py - y0, p.px - o.x])

	# por dónde entrar
	for x in range(0, 5):
		for z in range(0, 5):
			if (x in [0, 4] or z in [0, 4]) and not (x == 2 and z == 4):
				b.srv_remove(key(10 + x, 0, z))
				w._bc_blk(key(10 + x, 0, z), Building.block_data("muro_adarve", "piedra", 0))
	w._bc_blk(key(12, 0, 4), Building.block_data("porton", "madera", 0))
	var from := Vector2(o.x + 12.5, o.y - 3.5)
	var to := Vector2(o.x + 12.5, o.y + 2.5)
	check(d.weakest_toward(from, to) == o + Vector2i(12, 4), "solo puede entrar por el portón (%s)" % [d.weakest_toward(from, to)])
	w._bc_blk(key(12, 0, 0), Building.block_data("empalizada", "madera", 0))
	check(d.weakest_toward(from, to) == o + Vector2i(12, 0), "prefiere lo más débil y cercano")
	w._bc_blk(key(12, 0, 0), {})
	check(d.weakest_toward(from, to) == null, "con un hueco no rompe nada")

	# trampas
	await at(8.5, 8.5)
	var ally_hp := p.hp
	var e := enemy_at(0.5, 2.5)
	await phys(3)
	move(e, 0.5, 3.1)
	await phys(1)
	check(e.hp == 485.0, "el foso daña 15 (%d)" % e.hp)
	check(e.st.z - o.y < 3.0, "y frena (z=%.2f)" % (e.st.z - o.y))
	await phys(5)
	check(e.hp == 485.0, "una vez por entrada")
	move(e, 1.5, 3.5)
	await phys(2)
	check(e.hp == 470.0, "las estacas dañan 15")
	move(e, 2.5, 3.5)
	await phys(2)
	check(d.traps.held(e) and b.get_block(key(2, 0, 3)).is_empty(), "el lazo atrapa y se gasta")
	var at_trap := Vector2(e.st.x, e.st.z)
	move(e, 8.5, 3.5)
	await phys(2)
	check(Vector2(e.st.x, e.st.z).distance_to(at_trap) < 0.01, "no se mueve")
	await phys(int(4.2 * Engine.physics_ticks_per_second))
	await wait_until(func(): return not d.traps.held(e), 3.0)
	check(not d.traps.held(e), "se suelta a los 4 s")
	var hp := e.hp
	move(e, 3.5, 3.5)
	await phys(2)
	check(e.hp == hp - 20.0 and b.get_block(key(3, 0, 3)).is_empty(), "el cepo daña 20 y se gasta")
	p.teleport(o.x + 0.5, o.y + 3.5)
	await phys(8)
	check(p.hp == ally_hp and not b.get_block(key(0, 0, 3)).is_empty(), "a los tuyos no les hace nada")
	w.enemies.remove(e.id)

	# modo construcción: página de defensas
	m.build.set_active(true)
	m.build.piece = 1
	var k := InputEventKey.new()
	k.physical_keycode = KEY_G
	k.pressed = true
	m.build.handle(k)
	check(m.build.piece_id() == "muro_adarve" and m.build.mat_id() == "piedra", "G pasa a las defensas (%s)" % m.build.piece_id())
	m.build.set_active(false)

	# guardar y cargar
	d.damage(o + Vector2i(1, 0), 50.0)
	var total := b.block_count()
	m.save_game()
	m.queue_free()
	await phys(3)
	var m2 := make_main("Carga")
	await process_frame
	m2.start_solo(0, 62500.0, "Ana", Color.RED, "Fuerte")
	await phys(5)
	check(m2.world.building.block_count() == total and m2.world.defense.hp_left(o + Vector2i(1, 0)) == 150.0, "guarda piezas y daños")
	m2.queue_free()
	await phys(3)

	# red: anfitrión y cliente
	var srv := make_main("Srv")
	var cli := make_main("Cli")
	await process_frame
	srv.host_game(DPORT, 1234, 62500.0, "Anfitrion", Color.RED, "Red")
	await phys(5)
	srv.world.enemies.auto_spawn = false
	mats(srv.world, 1)
	srv.local_player.teleport(o.x + 2.5, o.y + 4.5)
	srv.world.building_ask("srv_place", ["empalizada", "madera", key(0, 0, 0), 0])
	srv.world.defense.damage(o, 60.0)
	cli.join_game("127.0.0.1", DPORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing, 10.0), "el cliente entra")
	var cw: World = cli.world
	check(await wait_until(func(): return cw.defense.hp_left(o) == 140.0, 5.0), "ve la empalizada dañada")
	check(not cw.defense.damage(o, 500.0) and cw.building.block_count() == 2, "el cliente no puede dañar")
	var cid: int = cli.local_player.peer_id
	mats(srv.world, cid)
	cli.local_player.teleport(o.x + 1.5, o.y + 2.0)
	var sp: Player = srv.players.get_node(str(cid))
	await wait_until(func(): return absf(sp.px - (o.x + 1.5)) < 0.5, 5.0)
	cw.building_ask("srv_place", ["porton", "madera", key(1, 0, 0), 0])
	check(await wait_until(func(): return cw.building.get_block(key(1, 2, 0)).get("d", "") == "porton", 5.0), "el cliente coloca un portón")
	hold(srv.world, cid, "martillo")
	check(await wait_until(func(): return Inv.selected(cw.my_inv) == "martillo", 5.0), "con el martillo en la mano")
	cw.defense.repair_near(cli.local_player)
	check(await wait_until(func(): return cw.defense.hp_left(o) == 200.0 and srv.world.defense.hp_left(o) == 200.0, 5.0), "y repara")
	srv.world.defense.damage(o, 999.0)
	check(await wait_until(func(): return cw.building.get_block(key(0, 0, 0)).is_empty(), 5.0), "la rotura se sincroniza")

	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	for x in [cli, srv]:
		x._stop_net()
		x.queue_free()
	await phys(3)
	quit(fails)

## Finca fortificada de ejemplo, con daños, para mirar el dibujo.
func capture(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var m: Node = load("res://main.tscn").instantiate()
	m.name = "Fotos"
	m.show_menu = false
	root.add_child(m)
	await process_frame
	m.start_solo(1234, 62500.0, "Ana", Color.RED, "Fotos")
	await phys(5)
	w = m.world
	p = m.local_player
	w.enemies.auto_spawn = false
	o = find_plot(w)
	await at(4.5, 4.5)
	await wait_until(func(): return w.chunks.size() >= 20, 30.0)
	var put_raw := func(piece: String, x: int, z: int) -> void:
		var data := Building.block_data(piece, Building.mat_of(piece, "madera"), 0)
		for i in Building.height_of(data):
			var c := data.duplicate()
			if i > 0:
				c["top"] = i
			w._bc_blk(key(x, i, z), c)
	for x in range(0, 9):
		put_raw.call("muro_adarve" if x < 3 else "empalizada", x, 0)
		if x != 4:
			put_raw.call("empalizada" if x < 7 else "muro_adarve", x, 8)
	for z in range(1, 8):
		put_raw.call("empalizada", 0, z)
		put_raw.call("empalizada", 8, z)
	put_raw.call("porton_reforzado", 4, 8)
	put_raw.call("porton", 8, 4)
	put_raw.call("torre_piedra", 1, 1)
	put_raw.call("campanario", 7, 1)
	for x in range(1, 8):
		if x != 4:
			put_raw.call("foso" if x < 4 else "estacas", x, 10)
	put_raw.call("trampa_lazo", 3, 9)
	put_raw.call("cepo", 5, 9)
	w.defense.damage(o + Vector2i(3, 8), 120.0)
	w.defense.damage(o + Vector2i(5, 8), 60.0)
	w.defense.damage(o + Vector2i(4, 8), 400.0)
	var views := [["frente", 0.0, 4.5, 6.5, 2], ["iso", PI / 4.0, 4.5, 5.5, 2], ["cerca_porton", 0.0, 6.3, 11.6, 4]]
	for v in views:
		m.cam_target = v[1]
		m.cam_yaw = v[1]
		m.zoom = v[4]
		p.teleport(o.x + v[2], o.y + v[3])
		await phys(30)
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir.path_join("%s.png" % v[0]))
		print("captura ", v[0])
