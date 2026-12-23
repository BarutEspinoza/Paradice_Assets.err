# © 2026 Byleem Codex.
# Capturas de la construcción por bloques (capturas/40_construir_*.png) y medida de FPS:
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s tools/capturas_construir.gd
extends SceneTree

var out := "res://capturas/40_construir_"

var m: Node
var w: World
var p: Player
var o: Vector2i

func shot(name: String) -> void:
	m.hud._msgs.clear()
	for i in 12:
		await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out + name + ".png"))
	print("captura ", name)

func _initialize() -> void:
	_run()

## Materiales de sobra (en la reserva del inventario, para no llenar huecos) y estaciones conocidas.
func stock() -> void:
	var inv := Inv.norm(w.inv.get_or_add(1, {}))
	for k in ["mesa_trabajo", "mesa_cantero", "horno", "adobe"]:
		inv["known"][k] = true
	for k in ["tablones", "tablillas", "palos", "piedra_cortada", "pizarra", "vidrio", "ladrillo", "argamasa", "teja", "adobe", "fibra"]:
		inv["res"][k] = 900
	w.send_inv(1)

func put(piece: String, x: int, h: int, z: int, mat: String = "madera", rot: int = 0) -> void:
	var k := Vector3i(o.x + x, h, o.y + z)
	w.building_ask("srv_place", [piece, mat, k, rot])
	if w.building.get_block(k).is_empty():
		var why := w.building.can_place(piece, k, rot)
		push_error("no colocado %s %s: %s" % [piece, Vector3i(x, h, z), why if why != "" else Building.shortfall(w.inv[1], piece, mat)])

## Quita árboles, rocas y matas alrededor de la parcela para que la casa se vea entera.
func clear_area(c: Vector2i, r: int) -> void:
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var t := c + Vector2i(dx, dz)
			if not w.prop_info(t).is_empty():
				w._d(w.chunk_of(t), true)["rm"][t] = 0.0
				w._visual_hit(t, 9, true)

func quiet() -> void:
	m.hud._msgs.clear()
	m.hud.msg_lbl.text = ""

func go(x: float, z: float, face: float = 0.0) -> void:
	p.teleport(o.x + x, o.y + z)
	p.facing = face
	for i in 30:
		await process_frame

func floor_and_walls(mat: String, wd: int, dp: int, heights: int, door_x: int, windows: Array) -> void:
	for x in wd:
		for z in dp:
			put("suelo", x, -1, z, mat if mat != "ladrillo" else "madera")
	for h in heights:
		for x in wd:
			for z in dp:
				if (x == 0 or z == 0 or x == wd - 1 or z == dp - 1) and not (x == door_x and z == dp - 1):
					put("ventana" if h == 1 and Vector2i(x, z) in windows else "muro", x, h, z, mat)

func gable(mat: String, wd: int) -> void:
	for x in wd:
		put("tejado_inclinado", x, 3, 0, mat, 0)
		put("tejado_inclinado", x, 3, 3, mat, 2)
	for x in wd:
		put("tejado_inclinado", x, 4, 1, mat, 0)
		put("tejado_inclinado", x, 4, 2, mat, 2)
	for x in [0, wd - 1]:
		put("muro", x, 3, 1, mat)
		put("muro", x, 3, 2, mat)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	SaveStore.root = "user://capturas_bloques_%d" % Time.get_ticks_usec()
	m = load("res://main.tscn").instantiate()
	m.show_menu = false
	root.add_child(m)
	await process_frame
	m.start_solo(2024, 62500.0, "Byleem", Color(0.95, 0.35, 0.35))
	w = m.world
	p = m.local_player
	for i in 120:
		await process_frame
	o = Vector2i(-7, 4)
	m.zoom = 3
	await go(2.5, 5.3, PI)
	var t0 := Time.get_ticks_msec()
	while w.chunks.size() < 40 and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	# sin materiales: el aviso dice qué falta y cuánto
	clear_area(o + Vector2i(3, 3), 9)
	m.hud.help_lbl.visible = false
	Inv.norm(w.inv.get_or_add(1, {}))["known"]["mesa_trabajo"] = true
	w.send_inv(1)
	m.build.set_active(true)
	m.build.piece = 1
	InputHints.gamepad = false
	Input.warp_mouse(m.cam.unproject_position(Vector3(o.x + 2.5, w.building.base_y(o), o.y + 3.5) - Vector3(w.origin_x, 0, w.origin_z)))
	for i in 20:
		await process_frame
	m.build.place()
	for i in 12:
		await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out + "0_faltan_materiales.png"))
	print("captura 0_faltan_materiales")
	m.build.set_active(false)
	stock()
	m.hud.help_lbl.visible = false
	# opcional: probar el arte de bloques de otro paquete (-- --arte=/ruta/del/pack)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arte="):
			var dir := a.trim_prefix("--arte=")
			var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("manifest.json")))
			w.building.load_sheets(man["blocks"], dir)
			out = "res://capturas/41_construir_arte_"
	clear_area(o + Vector2i(3, 3), 9)
	# casa de madera, paso a paso, con el modo construcción activo
	m.build.set_active(true)
	m.build.piece = 0
	for x in 5:
		for z in 4:
			put("suelo", x, -1, z)
	InputHints.gamepad = false
	var target := Vector3(o.x + 0.5, w.building.base_y(o) + 0.0, o.y + 0.5) - Vector3(w.origin_x, 0, w.origin_z)
	m.build.piece = 1
	Input.warp_mouse(m.cam.unproject_position(target))
	await shot("1_suelo")
	floor_and_walls("madera", 5, 4, 1, 2, [])
	await go(2.5, 5.3, PI)
	Input.warp_mouse(m.cam.unproject_position(target + Vector3(0, 1.0, 0)))
	await shot("2_muros")
	floor_and_walls_second("madera")
	put("puerta", 2, 0, 3)
	m.build.piece = 6
	Input.warp_mouse(m.cam.unproject_position(target + Vector3(0, 2.0, 0)))
	await go(2.5, 5.3, PI)
	await shot("3_puerta_ventanas")
	gable("madera", 5)
	m.build.set_active(false)
	m.zoom = 2          # la casa entera, con el tejado, cabe en pantalla
	await go(2.5, 5.3, PI)
	for i in 40:
		await process_frame
	await shot("4_casa_madera")
	m.rotate_camera(1)
	await create_timer(0.6).timeout
	await shot("5_girada_45")
	m.rotate_camera(-1)
	await create_timer(0.6).timeout
	m.zoom = 3
	# interior: el tejado y los muros de delante se transparentan
	w.building_ask("srv_toggle", [Vector3i(o.x + 2, 0, o.y + 3)])
	await go(1.5, 1.5, 0.3)
	for i in 30:
		await process_frame
	await shot("6_interior")
	# casa de piedra al lado, con escalera, cerca y pilares
	var a := o
	o = Vector2i(3, 2)
	clear_area(o + Vector2i(4, 4), 9)
	await go(3.5, 8.5, PI)
	t0 = Time.get_ticks_msec()
	while w.chunks.size() < 40 and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	floor_and_walls("piedra", 6, 5, 3, 2, [Vector2i(1, 4), Vector2i(4, 4), Vector2i(0, 2), Vector2i(5, 2)])
	put("puerta", 2, 0, 4, "madera")
	for x in 6:
		for z in 5:
			put("tejado", x, 3, z, "ladrillo")
	for x in 6:
		put("murete", x, 4, 0, "piedra")
	put("escalera", 7, 0, 3, "piedra", 2)
	put("tejado", 7, 1, 2, "madera")
	put("muro", 7, 0, 1, "adobe")
	put("poste", 0, 0, 6, "ladrillo")
	put("poste", 0, 1, 6, "ladrillo")
	for x in range(3, 8):
		put("cerca", x, 0, 7)
	put("cerca", 7, 0, 6)
	put("murete", 7, 0, 5, "adobe")
	m.zoom = 2
	await go(2.5, 8.5, PI)
	for i in 40:
		await process_frame
	await shot("7_casa_piedra")
	m.rotate_camera(1)
	await create_timer(0.6).timeout
	await shot("8_piedra_45")
	m.rotate_camera(-1)
	await create_timer(0.6).timeout
	# FPS con ~500 bloques (sin vsync)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var before := await measure()
	var base_o := o
	o = Vector2i(-6, -16)
	clear_area(o + Vector2i(6, 6), 10)
	await go(6.0, 13.0, PI)
	for i in 40:
		await process_frame
	var empty := await measure()
	# se escriben directamente (colocarlos uno a uno exigiría pasear al jugador por el recinto)
	for x in 12:
		for z in 12:
			direct("suelo", x, -1, z, "madera")
			direct("tejado", x, 3, z, "ladrillo")
			if x % 11 == 0 or z % 11 == 0 or x == 5:
				for h in 3:
					direct("muro", x, h, z, Building.MATERIALS[(x + z) % 4])
	for i in 60:
		await process_frame
	var full := await measure()
	await shot("9_500_bloques")
	var t1 := Time.get_ticks_usec()
	var cc := w.chunk_of(o)
	for k in 10:
		w.building._rebuild(cc)
	print("bloques totales ", w.building.block_count(), " · reconstruir un chunk %.1f ms (%d bloques)" % [
		(Time.get_ticks_usec() - t1) / 10000.0, w.diffs[cc].get("blk", {}).size()])
	print("FPS casas %.0f · claro sin bloques %.0f · con ~500 más %.0f" % [before, empty, full])
	quit()

func direct(piece: String, x: int, h: int, z: int, mat: String) -> void:
	w._bc_blk(Vector3i(o.x + x, h, o.y + z), {"p": piece, "m": mat, "r": 0})

func floor_and_walls_second(mat: String) -> void:
	for x in 5:
		for z in 4:
			if x == 0 or z == 0 or x == 4 or (z == 3 and x != 2):
				put("ventana" if Vector2i(x, z) in [Vector2i(1, 3), Vector2i(3, 3), Vector2i(0, 1), Vector2i(4, 1)] else "muro", x, 1, z, mat)
				put("muro", x, 2, z, mat)

func measure() -> float:
	var t0 := Time.get_ticks_usec()
	for i in 40:
		await process_frame
	return 40.0 / ((Time.get_ticks_usec() - t0) / 1000000.0)
