# © 2026 Byleem Codex.
# Construcción por bloques: colocar, quitar, apilar, colisiones, puerta, hogar, guardar/cargar y red.
#   godot --headless --path . -s tests/test_construccion.gd
extends SceneTree

const PORT := 17790
var fails := 0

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

func phys(n: int) -> void:
	for i in n:
		await physics_frame

## Primera zona llana, seca y sin obstáculos de 9x9 casillas; devuelve su esquina.
func find_plot(w: World) -> Vector2i:
	for r in range(4, 120):
		for z in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(z)) != r:
					continue
				var o := Vector2i(x, z)
				if _flat(w, o):
					return o
	return Vector2i(9999, 9999)

func _flat(w: World, o: Vector2i) -> bool:
	var lv := w.wg.level(o.x, o.y)
	for dz in range(-1, 9):
		for dx in range(-1, 9):
			var t := o + Vector2i(dx, dz)
			if w.wg.level(t.x, t.y) != lv or w.wg.is_water_tile(t.x, t.y, lv) or w.wg.dist0(t.x, t.y) < 3.0 \
					or w.wg.ramp_at(t.x, t.y, lv) != WorldGen.NONE_RAMP:
				return false
			var p := w.prop_present(t)
			if not p.is_empty() and w._prop_class(p) != "":
				return false
	return true

var w: World
var p: Player
var o: Vector2i

## Materiales de construcción en la mano y estaciones ya conocidas.
func stock(world: World, id: int, items: Dictionary) -> void:
	for k in ["mesa_trabajo", "mesa_cantero", "horno", "adobe"]:
		Inv.norm(world.inv.get_or_add(id, {}))["known"][k] = true
	for k in items:
		world.give(id, k, items[k], true)

func count(item: String) -> int:
	return Inv.count(w.inv[1], item)

func key(x: int, h: int, z: int) -> Vector3i:
	return Vector3i(o.x + x, h, o.y + z)

func put(piece: String, x: int, h: int, z: int, mat: String = "madera", rot: int = 0) -> bool:
	w.building_ask("srv_place", [piece, mat, key(x, h, z), rot])
	return not w.building.get_block(key(x, h, z)).is_empty()

## Camina hacia `dir` durante n fotogramas de física.
func walk(dir: Vector2, n: int) -> void:
	p.injected_dir = dir
	await phys(n)
	p.injected_dir = Vector2.ZERO
	await phys(3)

func at(x: float, z: float) -> void:
	p.teleport(o.x + x, o.y + z)
	await phys(12)

## Casa de 5x5 (interior 3x3): suelo, muros de 2 de alto, puerta al sur y tejado plano.
func build_house() -> int:
	var fails_put := 0
	for x in range(0, 5):
		for z in range(0, 5):
			if not put("suelo", x, -1, z):
				fails_put += 1
	for h in 3:
		for x in range(0, 5):
			for z in range(0, 5):
				if not (x in [0, 4] or z in [0, 4]):
					continue
				if x == 2 and z == 4:
					continue
				var piece := "ventana" if h == 1 and x == 0 and z == 2 else "muro"
				if not put(piece, x, h, z):
					fails_put += 1
	if not put("puerta", 2, 0, 4):
		fails_put += 1
	return fails_put

func event(ev: InputEvent) -> void:
	Input.parse_input_event(ev)
	await process_frame
	await process_frame

func button(b: int, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = b
	ev.pressed = down
	await event(ev)

func tap(b: int) -> void:
	await button(b, true)
	await button(b, false)

func trigger(axis: int, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = v
	await event(ev)

## Mando y teclado: entrar y salir del modo, elegir pieza, colocar y quitar.
func controls(m: Node) -> void:
	var b: Building = m.world.building
	var pl: Player = m.local_player
	stock(m.world, 1, {"tablones": 10})
	pl.teleport(o.x + 3.5, o.y + 3.5)
	pl.facing = 0.0
	await phys(10)
	var shown: bool = m.hud.craft_panel.visible
	await tap(JOY_BUTTON_Y)
	check(m.hud.craft_panel.visible != shown and not m.build.active, "Y corto sigue abriendo y cerrando fabricar")
	await tap(JOY_BUTTON_Y)
	await button(JOY_BUTTON_Y, true)
	await wait_until(func(): return m.build.active, 2.0)
	await button(JOY_BUTTON_Y, false)
	check(m.build.active and pl.build_mode, "Y mantenido entra en construcción")
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check(m.build.piece_id() == "murete", "D-pad cambia de pieza (%s)" % m.build.piece_id())
	await tap(JOY_BUTTON_DPAD_LEFT)
	pl.facing = 0.0
	var n := b.block_count()
	await trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await phys(5)
	await trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	check(b.block_count() == n + 1, "RT coloca delante del jugador")
	check(not pl.anim.begins_with("attack"), "sin atacar")
	await trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await wait_until(func(): return b.block_count() == n, 3.0)
	await trigger(JOY_AXIS_TRIGGER_LEFT, 0.0)
	check(b.block_count() == n and pl.anim != "block", "LT mantenido quita")
	await tap(JOY_BUTTON_B)
	check(not m.build.active and not pl.build_mode, "B sale")
	for down in [true, false]:
		var k := InputEventKey.new()
		k.physical_keycode = KEY_B
		k.pressed = down
		await event(k)
	check(m.build.active, "la tecla B entra")
	m.build.set_active(false)

## Coloca con el mando como lo haría el jugador: se pone delante de la casilla, elige la pieza y aprieta RT.
func player_place(m: Node, piece: String, c: Vector2i) -> void:
	var out := Vector2(-1, 0) if c.x == 0 else Vector2(1, 0) if c.x == 3 else Vector2(0, -1) if c.y == 0 else Vector2(0, 1)
	m.local_player.teleport(o.x + 2 + c.x + 0.5 + out.x * 1.1, o.y + 2 + c.y + 0.5 + out.y * 1.1)
	m.local_player.facing = atan2(-out.x, -out.y)
	m.build.piece = Building.PIECES.find(piece)
	await phys(3)
	await wait_until(func(): return m.build._place_t <= 0.0 and m.build.has_target, 2.0)
	await trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await phys(2)
	await trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await phys(2)

## De punta a punta: kit de prueba (F3) -> casa de 4x4 -> hogar -> guardar y cargar.
func kit_house() -> void:
	var m := make_main("Kit")
	await process_frame
	m.start_solo(1234, 62500.0, "Ana", Color.RED, "KitCasa")
	await phys(5)
	var world: World = m.world
	var b: Building = world.building
	var msgs: Array = []
	world.message.connect(func(t): msgs.append(String(t)))
	await wait_until(func(): return world.chunks.size() >= 20, 20.0)
	m.build.set_active(true)
	InputHints.gamepad = true
	await player_place(m, "muro", Vector2i(0, 0))
	check(b.block_count() == 0 and msgs.any(func(t): return "1 mesa de trabajo" in t), "sin mesa de trabajo dice que la fabriques (%s)" % [msgs])
	Inv.norm(world.inv.get_or_add(1, {}))["known"]["mesa_trabajo"] = true
	world.send_inv(1)
	msgs.clear()
	await player_place(m, "muro", Vector2i(0, 0))
	check(b.block_count() == 0 and msgs.any(func(t): return "2 tablones" in t), "sin materiales avisa qué falta y cuánto (%s)" % [msgs])
	world.eco.ask("srv_debug", ["kit"])
	check(world.drops.is_empty(), "el kit cabe entero en el inventario")
	var wood := Inv.count(world.my_inv, "tablones")
	for z in 4:
		for x in 4:
			await player_place(m, "suelo", Vector2i(x, z))
	await player_place(m, "puerta", Vector2i(1, 3))
	for h in 3:
		for z in 4:
			for x in 4:
				if (x in [0, 3] or z in [0, 3]) and Vector2i(x, z) != Vector2i(1, 3):
					await player_place(m, "ventana" if h == 1 and Vector2i(x, z) in [Vector2i(2, 3), Vector2i(0, 1)] else "muro", Vector2i(x, z))
	# primero las hileras apoyadas en los muros y luego el centro
	for z in 4:
		for x in 4:
			if x in [0, 3] or z in [0, 3]:
				await player_place(m, "tejado", Vector2i(x, z))
	for c in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]:
		await player_place(m, "tejado", c)
	check(b.block_count() == 16 + 3 + 33 + 16, "casa de 4x4 puesta desde el kit (%d bloques)" % b.block_count())
	check(wood - Inv.count(world.my_inv, "tablones") == 16 + 6 + 31 * 2 + 2 * 4, "cuesta 92 tablones")
	check(Inv.count(world.my_inv, "tablillas") == 99 - 16 * 4, "y 64 tablillas")
	check(msgs.any(func(t): return t.begins_with("Hogar construido")), "«Hogar construido»")
	var n := b.block_count()
	m.save_game()
	m.queue_free()
	await phys(3)
	var m2 := make_main("KitCarga")
	await process_frame
	m2.start_solo(0, 62500.0, "Ana", Color.RED, "KitCasa")
	await phys(5)
	check(m2.world.building.block_count() == n and m2.world.building.home_point() != null, "al cargar la casa y el hogar siguen")
	m2.queue_free()
	InputHints.gamepad = false
	await phys(3)

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	SaveStore.root = "user://pruebas_bloques_%d" % Time.get_ticks_usec()
	var m := make_main("Solo")
	await process_frame
	m.start_solo(1234, 62500.0, "Ana", Color.RED, "Casa")
	await phys(5)
	w = m.world
	p = m.local_player
	o = find_plot(w)
	check(o.x != 9999, "hay un terreno llano (%s)" % o)
	await at(2.5, 5.5)
	await wait_until(func(): return w.chunks.size() >= 20, 20.0)
	var b: Building = w.building
	check(not put("muro", 0, 0, 0), "sin materiales no se construye")
	stock(w, 1, {"tablones": 396, "piedra_cortada": 198, "ladrillo": 50, "argamasa": 20, "tablillas": 198, "pizarra": 30, "palos": 50})
	check(not put("muro", 1, 2, 1), "un bloque en el aire sin apoyo se rechaza")

	# colocar, apilar y quitar
	check(put("muro", 1, 0, 1, "piedra"), "coloca un muro")
	check(put("muro", 1, 1, 1, "piedra") and put("muro", 1, 2, 1, "piedra"), "apila muros")
	check(put("muro", 1, 3, 1, "piedra") and put("muro", 1, 4, 1, "piedra") and put("muro", 1, 5, 1, "piedra"), "hasta la capa 6")
	check(count("piedra_cortada") == 186, "cada muro de piedra cuesta 2 piedra cortada (quedan %d)" % count("piedra_cortada"))
	check(not put("muro", 1, 6, 1), "no se apila más alto")
	for h in 6:
		b.srv_remove(key(1, h, 1))
	check(not b.column_used(o + Vector2i(1, 1)) and count("piedra_cortada") == 198, "quitar devuelve el 100 %")
	check(put("muro", 1, 0, 1, "ladrillo"), "ladrillo")
	check(count("ladrillo") == 47 and count("argamasa") == 19, "el muro de ladrillo cuesta 3 ladrillos y 1 argamasa")
	check(w.can_place("cofre", o + Vector2i(1, 1)) != "", "no se pone un edificio encima de un bloque")
	b.srv_remove(key(1, 0, 1))

	# casa
	check(build_house() == 0, "levanta una casa (%d bloques)" % b.block_count())
	check(b.mask_of(key(0, 0, 0), b.get_block(key(0, 0, 0))) == (1 | 4), "la esquina conecta +x y +z")
	check(b.mask_of(key(1, 0, 0), b.get_block(key(1, 0, 0))) == 3, "el muro recto conecta a los lados")
	check(b.mask_of(key(2, 0, 4), b.get_block(key(2, 0, 4))) == 3, "la puerta se alinea con el muro")
	check(b.room_at(o + Vector2i(2, 2)).is_empty(), "sin tejado no es un hogar")
	check(b.homes.is_empty(), "aún no hay hogar")

	# puerta cerrada frena; abierta deja pasar
	await at(2.5, 5.6)
	await walk(Vector2(0, -1), 45)
	check(p.pz > o.y + 4.55, "la puerta cerrada frena (z=%.2f)" % (p.pz - o.y))
	p.facing = PI
	check(m.try_door() and b.get_block(key(2, 0, 4)).get("o", false) and b.get_block(key(2, 2, 4)).get("o", false), "F abre la puerta")
	await walk(Vector2(0, -1), 45)
	check(p.pz < o.y + 3.6, "con la puerta abierta se entra (z=%.2f)" % (p.pz - o.y))
	check(absf(p.py - b.base_y(o + Vector2i(2, 2))) < 0.02, "pisa el suelo de tablas (y=%.2f)" % p.py)
	await walk(Vector2(-1, 0), 60)
	check(p.px > o.x + 0.9, "el muro frena desde dentro (x=%.2f)" % (p.px - o.x))
	await walk(Vector2(0, 1), 1)
	await at(2.5, 3.0)
	check(m.try_door() == true, "la puerta al alcance se cierra")
	check(not b.get_block(key(2, 0, 4)).get("o", false), "puerta cerrada")

	# tejado -> hogar
	var msgs: Array = []
	w.message.connect(func(t): msgs.append(t))
	for z in range(0, 5):
		for x in range(0, 5):
			put("tejado", x, 3, z, "madera")
	check(b.room_at(o + Vector2i(2, 2)).size() == 9, "habitación cerrada de 9 casillas (%d)" % b.room_at(o + Vector2i(2, 2)).size())
	check(msgs.any(func(t): return String(t).begins_with("Hogar construido")), "mensaje «Hogar construido»")
	check(msgs.filter(func(t): return String(t).begins_with("Hogar construido")).size() == 1, "solo una vez")
	var rp := w.respawn_point(1, "Ana")
	check(rp.x > o.x + 1 and rp.x < o.x + 4 and rp.y > o.y + 1 and rp.y < o.y + 4, "reaparece dentro del hogar (%s)" % (rp - Vector2(o)))
	var f := b.compute_faded(o.x + 2.5, o.y + 2.5, b.base_y(o), 0.0)
	check(f.has(key(2, 3, 2)) and f.has(key(2, 1, 4)) and not f.has(key(2, 1, 0)), "dentro se transparentan tejado y muro de delante")
	check(b.compute_faded(o.x + 2.5, o.y + 7.5, b.base_y(o), 0.0).is_empty(), "lejos y delante no se transparenta nada")

	# colocar encima de un jugador
	await at(2.5, 2.5)
	check(not put("muro", 2, 0, 2), "no se coloca un bloque sobre el jugador")

	# cerca y murete frenan
	for x in range(0, 3):
		put("cerca", x, 0, 6)
	await at(1.5, 7.3)
	p.injected["saltar"] = true
	await walk(Vector2(0, -1), 40)
	p.injected.erase("saltar")
	check(p.pz > o.y + 6.5, "la cerca frena incluso saltando (z=%.2f)" % (p.pz - o.y))

	# escalera: sube un bloque y deja sobre una plataforma a 1 m
	check(put("escalera", 6, 0, 3, "piedra", 2), "escalera hacia -z")
	check(put("muro", 6, 0, 1, "piedra") and put("tejado", 6, 1, 2, "piedra"), "plataforma a 1 m")
	await at(6.5, 4.6)
	var y0 := p.py
	await walk(Vector2(0, -1), 28)
	check(p.py > y0 + 0.85, "la escalera sube un bloque (%.2f m, z=%.2f)" % [p.py - y0, p.pz - o.y])

	# guardar y cargar
	await at(2.5, 2.5)
	var n := b.block_count()
	var before := var_to_str(w.save_dict()["diffs"])
	m.save_game()
	var m2 := make_main("Carga")
	await process_frame
	m2.start_solo(0, 62500.0, "Ana", Color.RED, "Casa")
	await phys(5)
	var b2: Building = m2.world.building
	check(b2.block_count() == n and var_to_str(m2.world.diffs) == before, "guarda y carga los %d bloques" % n)
	check(b2.homes.has("Ana") and b2.my_home != null and b2.home_point() != null, "conserva el hogar")
	check(b2.get_block(key(2, 0, 4)).get("p", "") == "puerta", "la puerta sigue en su sitio")

	# partida anterior (diffs sin «blk» ni «homes»)
	var t := o + Vector2i(1, 1)
	var cc := Vector2i(floori(t.x / 16.0), floori(t.y / 16.0))
	SaveStore.save("Vieja", {"seed": 1234, "radius": 62500.0, "time": 1.0, "diffs": {cc: {"rm": {}, "hits": {}, "bld": {}}},
		"players": {"Ana": {"inv": {"madera": 5}}}, "host": "Ana", "drops": {}})
	var m3 := make_main("Vieja")
	await process_frame
	m3.start_solo(0, 62500.0, "Ana", Color.RED, "Vieja")
	await phys(5)
	await wait_until(func(): return m3.world.chunks.size() >= 9, 20.0)
	check(m3.playing and m3.world.building.block_count() == 0 and m3.world.building.homes.is_empty(), "carga una partida antigua")
	check(m3.world.building.solids(t.x, t.y).is_empty() and not m3.world.building.column_used(t), "sin bloques no hay colisiones")
	m3.local_player.teleport(t.x + 0.5, t.y + 2.5)
	stock(m3.world, 1, {"tablones": 2})
	m3.world.building_ask("srv_place", ["muro", "madera", Vector3i(t.x, 0, t.y), 0])
	check(m3.world.building.block_count() == 1, "y se puede construir en ella")
	m.queue_free()
	m2.queue_free()
	await phys(3)
	await controls(m3)
	m3.queue_free()
	await phys(3)
	await kit_house()

	# red: servidor + 2 clientes
	var srv := make_main("Srv")
	var c1 := make_main("Cli1")
	var c2 := make_main("Cli2")
	await process_frame
	srv.host_game(PORT, 1234, 62500.0, "Anfitrion", Color.RED, "LAN")
	await phys(5)
	stock(srv.world, 1, {"tablones": 10})
	srv.local_player.teleport(o.x + 2.5, o.y + 5.5)
	srv.world.building_ask("srv_place", ["muro", "madera", key(0, 0, 0), 0])
	c1.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return c1.playing, 10.0), "el cliente entra")
	check(await wait_until(func(): return c1.world.building.block_count() == 1, 5.0), "recibe los bloques ya puestos")
	var cid: int = c1.local_player.peer_id
	c1.local_player.teleport(o.x + 2.5, o.y + 3.5)
	var sp: Player = srv.players.get_node(str(cid))
	await wait_until(func(): return absf(sp.px - (o.x + 2.5)) < 0.5, 5.0)
	c2.join_game("127.0.0.1", PORT, "Otra", Color.GREEN)
	check(await wait_until(func(): return c2.playing, 10.0), "entra el segundo cliente")
	stock(srv.world, cid, {"tablones": 20})
	c1.world.building_ask("srv_place", ["puerta", "madera", key(1, 0, 0), 0])
	check(await wait_until(func(): return c2.world.building.block_count() == 4 and c1.world.building.block_count() == 4, 5.0), "colocar se sincroniza")
	check(await wait_until(func(): return Inv.count(c1.world.my_inv, "tablones") == 14, 5.0), "el servidor cobra al cliente")
	c1.world.building_ask("srv_toggle", [key(1, 0, 0)])
	check(await wait_until(func(): return c2.world.building.get_block(key(1, 0, 0)).get("o", false), 5.0), "abrir la puerta se sincroniza")
	c1.world.building_ask("srv_remove", [key(1, 1, 0)])
	check(await wait_until(func(): return c2.world.building.block_count() == 1 and srv.world.building.block_count() == 1, 5.0), "quitar se sincroniza")
	check(await wait_until(func(): return Inv.count(c1.world.my_inv, "tablones") == 20, 5.0), "y devuelve los materiales")
	c1.world.building_ask("srv_place", ["muro", "madera", key(60, 0, 60), 0])
	await phys(20)
	check(srv.world.building.block_count() == 1, "el servidor rechaza colocar lejos")

	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	for x in [c1, c2, srv]:
		x._stop_net()
		x.queue_free()
	await phys(3)
	quit(fails)
