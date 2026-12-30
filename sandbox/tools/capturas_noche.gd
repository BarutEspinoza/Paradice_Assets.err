# © 2026 Byleem Codex.
# Capturas de la luz según la hora (mismo sitio: día, atardecer, noche sin luz, noche con luces, amanecer):
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s tools/capturas_noche.gd -- --salida=/ruta/
extends "res://tools/capturas_construir.gd"

func _run() -> void:
	var dir := "user://noche/"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			dir = a.trim_prefix("--salida=")
	DirAccess.make_dir_recursive_absolute(dir)
	out = dir
	root.size = Vector2i(1280, 720)
	SaveStore.root = "user://capturas_noche_%d" % Time.get_ticks_usec()
	m = load("res://main.tscn").instantiate()
	m.show_menu = false
	root.add_child(m)
	await process_frame
	m.start_solo(2024, 62500.0, "Byleem", Color(0.95, 0.35, 0.35))
	w = m.world
	p = m.local_player
	var t0 := Time.get_ticks_msec()
	while w.chunks.size() < 40 and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	for i in 90:
		await process_frame
	m.hud.help_lbl.visible = false
	InputHints.gamepad = false
	o = Vector2i(-7, 4)
	stock()
	clear_area(o + Vector2i(7, 3), 11)
	await go(3.0, 8.0, PI)
	floor_and_walls("madera", 5, 4, 1, 2, [])
	floor_and_walls_second("madera")
	put("puerta", 2, 0, 3)
	gable("madera", 5)
	for x in range(-2, 7):
		put("cerca", x, 0, 8)
	m.zoom = 2
	await go(7.5, 6.0, 0.0)
	await at_hour(12.0, "1_dia")
	await at_hour(18.5, "2_atardecer_1830")
	await at_hour(19.25, "3_atardecer_1915")
	await at_hour(23.0, "4_noche_sin_luz")
	place("antorcha", Vector2i(o.x + 4, o.y + 5))
	place("fogata", Vector2i(o.x + 11, o.y + 6))
	await go(7.5, 6.0, 0.0)
	await at_hour(23.0, "5_noche_antorcha_fogata")
	await at_hour(6.25, "6_amanecer")
	place("farol", Vector2i(o.x + 8, o.y + 2))
	await at_hour(23.0, "7_noche_con_farol")
	m.zoom = 1
	await at_hour(23.0, "8_noche_alejado")
	m.zoom = 2
	m.rotate_camera(1)
	await create_timer(0.6).timeout
	await at_hour(23.0, "9_noche_girada_45")
	quit()

## Se escribe como lo hace el servidor (sin gastar inventario ni mirar el alcance), despejando la casilla.
func place(type: String, t: Vector2i) -> void:
	clear_area(t, 1)
	var bl := {"type": type, "level": 1, "owner": 1, "owner_name": "Byleem", "stock": 0.0, "items": {}, "buf": {}}
	w._d(w.chunk_of(t), true)["bld"][t] = bl
	w._bc("cl_bld", [t.x, t.y, bl])

func at_hour(h: float, name: String) -> void:
	w.game_time = w.clock.zero + fposmod(h - Clock.START_H, 24.0) * Clock.DAY_S / 24.0
	quiet()
	for i in 20:
		await process_frame
	await shot(name)
