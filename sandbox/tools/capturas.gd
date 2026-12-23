# © 2026 Byleem Codex.
# Genera las capturas de sandbox/capturas/ (necesita pantalla, p. ej. xvfb):
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s tools/capturas.gd
extends SceneTree

const OUT := "res://capturas/"

func make_main(nm: String, render: bool, with_menu: bool = false) -> Node:
	var m: Node = load("res://main.tscn").instantiate()
	m.name = nm
	m.show_menu = with_menu
	m.render_enabled = render
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + nm))
	root.add_child(m)
	return m

func shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("captura ", name, " ", img.get_size())

func shot_zoom(m: Node, name: String, factor: float) -> void:
	var cam: Camera3D = root.get_camera_3d()
	var old := cam.size
	m.set_process(false)
	cam.size = old * factor
	await shot(name)
	cam.size = old
	m.set_process(true)

## Sitio del bioma pedido con varios niveles cerca y pocos árboles.
func find_terrace(wg: WorldGen, bname: String) -> Vector2:
	var want: int = wg.biome_ids.find(bname)
	var best := Vector2(0.5, 0.5)
	var best_score := -1000
	for k in 900:
		var tx := int(cos(k * 0.71) * (40.0 + k * 0.9))
		var tz := int(sin(k * 0.71) * (40.0 + k * 0.9))
		if wg.biome_index(tx, tz) != want or wg.is_water_tile(tx, tz, wg.level(tx, tz)):
			continue
		var lv := {}
		var trees := 0
		for dx in range(-7, 8):
			for dz in range(-6, 7):
				lv[wg.level(tx + dx, tz + dz)] = true
				var pr: Dictionary = wg.prop_at(tx + dx, tz + dz)
				if not pr.is_empty() and pr["kind"] == "tree":
					trees += 1
		var sc: int = mini(lv.size(), 4) * 8 - trees
		if sc > best_score:
			best_score = sc
			best = Vector2(tx + 0.5, tz + 0.5)
	return best

func wait_chunks(m: Node, n: int) -> void:
	var t0 := Time.get_ticks_msec()
	while m.world.chunks.size() < n and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	for i in 20:
		await process_frame

func _initialize() -> void:
	_run()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var menu := make_main("Menu", true, true)
	await process_frame
	await shot("00_menu")
	menu.queue_free()
	await process_frame
	var m := make_main("Srv", true)
	await process_frame
	m.start_solo(2024, 62500.0, "Byleem", Color(0.95, 0.35, 0.35))
	await wait_chunks(m, 40)
	var p: Player = m.local_player
	# elegir un sitio con relieve (varios niveles cerca) y arboles
	var best := Vector2(0, 0)
	var best_score := -1
	for k in 400:
		var tx: int = int(40 * cos(k * 0.7) * (1 + k / 80.0))
		var tz: int = int(40 * sin(k * 0.7) * (1 + k / 80.0))
		var lv := {}
		var trees := 0
		for dx in range(-8, 9, 2):
			for dz in range(-8, 9, 2):
				lv[m.world.wg.level(tx + dx, tz + dz)] = true
				var pr: Dictionary = m.world.wg.prop_at(tx + dx, tz + dz)
				if not pr.is_empty() and pr["kind"] == "tree":
					trees += 1
		# claro alrededor del jugador (que se vea el personaje) y con algo de agua o relieve
		var clear := true
		for dx in range(-3, 4):
			for dz in range(-2, 7):
				var pr2: Dictionary = m.world.wg.prop_at(tx + dx, tz + dz)
				if not pr2.is_empty() and pr2["kind"] == "tree":
					clear = false
		if not clear:
			continue
		var sc: int = mini(lv.size(), 4) * 10 + mini(trees, 8)
		if lv.size() >= 3 and sc > best_score and not m.world.wg.is_water_tile(tx, tz, m.world.wg.level(tx, tz)):
			best_score = sc
			best = Vector2(tx + 0.5, tz + 0.5)
	p.teleport(best.x, best.y)
	await wait_chunks(m, 40)
	for i in 60:
		await process_frame
	m.hud.craft_panel.visible = false
	await shot("01_vista_normal")
	m.rotate_camera(1)
	await create_timer(0.6).timeout
	await shot("02_giro_45")
	m.rotate_camera(1)
	await create_timer(0.6).timeout
	await shot("03_giro_90")
	# recoger y construir para el HUD
	m.world.hit_cooldown = 0.0
	m.world.give(1, "tronco", 60, true)
	m.world.give(1, "piedra", 30, true)
	m.world.give(1, "mesa_trabajo", 1, true)
	m.hud.craft_panel.visible = true
	m._begin_place("mesa_trabajo")
	Input.warp_mouse(Vector2(700, 380))
	await create_timer(0.3).timeout
	await shot("04_construir_fantasma")
	m.cancel_place()
	# dos jugadores: un cliente (sin render) se une
	m.host_game(17788, 2024, 62500.0, "Byleem", Color(0.95, 0.35, 0.35))
	await create_timer(0.3).timeout
	var c := make_main("Cli", false)
	await process_frame
	c.world.visible = false
	c.players.visible = false
	c.join_game("127.0.0.1", 17788, "Amiga", Color(0.4, 0.6, 1.0))
	var t0 := Time.get_ticks_msec()
	while (c.local_player == null or m.players.get_child_count() < 2) and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
	var p1: Player = m.local_player
	p1.teleport(best.x, best.y)
	await wait_chunks(m, 40)
	await create_timer(0.5).timeout
	if c.local_player != null:
		c.local_player.teleport(best.x - 2.0, best.y + 0.3)
	await create_timer(0.8).timeout
	m.hud.craft_panel.visible = false
	m.rotate_camera(-2)
	await create_timer(0.6).timeout
	await shot("05_dos_jugadores")
	c._stop_net()
	c.queue_free()
	# borde del mundo con radio de prueba de 300 m
	m.world.apply_radius(300.0)
	m._stop_net()
	m.start_solo(2024, 300.0, "Byleem", Color(0.95, 0.35, 0.35))
	await process_frame
	m.world.apply_radius(300.0)
	m.cam_target = 0.0
	m.cam_yaw = 0.0
	# junto al borde, donde ningún árbol tape al personaje
	var wg: WorldGen = m.world.wg
	var ex := int(wg.d0 - 6.0)
	var ez := 0
	for k in 60:
		var z: int = (k + 1) / 2 * (1 if k % 2 == 1 else -1)
		var libre := not wg.is_water_tile(ex, z, wg.level(ex, z))
		for dx in range(-3, 4):
			for dz in range(-1, 8):
				var pr3: Dictionary = wg.prop_at(ex + dx, z + dz)
				if not pr3.is_empty() and pr3["kind"] == "tree":
					libre = false
		if libre:
			ez = z
			break
	m.local_player.teleport(ex + 0.5, ez + 0.5)
	await wait_chunks(m, 30)
	for i in 30:
		await process_frame
	await shot("06_borde_del_mundo")
	# borde a lo lejos (zoom abierto) y girado 45°
	m.local_player.teleport(ex - 10.0, ez + 0.5)
	await wait_chunks(m, 30)
	await shot_zoom(m, "07_borde_lejos", 2.0)
	m.rotate_camera(1)
	await create_timer(0.6).timeout
	await shot_zoom(m, "08_borde_45", 1.6)
	m.rotate_camera(-1)
	await create_timer(0.6).timeout
	# terrazas en bosque y en nieve (mundo grande)
	m.world.apply_radius(62500.0)
	m._stop_net()
	m.start_solo(2024, 62500.0, "Byleem", Color(0.95, 0.35, 0.35))
	await process_frame
	wg = m.world.wg
	for bname in ["bosque", "nieve"]:
		var spot := find_terrace(wg, bname)
		m.local_player.teleport(spot.x, spot.y)
		await wait_chunks(m, 45)
		for i in 30:
			await process_frame
		await shot("09_terrazas_" + bname)
		await shot_zoom(m, "10_detalle_" + bname, 0.55)
		m.rotate_camera(1)
		await create_timer(0.6).timeout
		await shot_zoom(m, "11_acantilado_45_" + bname, 0.7)
		m.rotate_camera(-1)
		await create_timer(0.6).timeout
	var beach := find_terrace(wg, "playa")
	m.local_player.teleport(beach.x, beach.y)
	await wait_chunks(m, 45)
	for i in 30:
		await process_frame
	await shot_zoom(m, "12_playa", 0.8)
	m.queue_free()
	await process_frame
	quit(0)
