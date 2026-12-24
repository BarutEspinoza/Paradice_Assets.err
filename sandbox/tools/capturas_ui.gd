# © 2026 Byleem Codex.
# Capturas de cada pantalla de la interfaz (una por boceto) en capturas/70_ui_XX_<nombre>.png.
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s tools/capturas_ui.gd
# Opciones tras "--": --tam=1920x1080 --escala=100 --sufijo=_1080 --cuales=01,09 --dir=user://x
extends SceneTree

var m: Node
var w: World
var p: Player
var out := "res://capturas"
var suffix := ""
var only: Array = []

func frames(n: int) -> void:
	for i in n:
		await process_frame

func shot(name: String) -> void:
	if not only.is_empty() and not name.left(2) in only:
		return
	await frames(12)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/70_ui_%s%s.png" % [out, name, suffix])
	print("captura ", name)

func place_near(type: String, offs: Array) -> Vector2i:
	w.give(1, type, 1, true)
	for off in offs:
		var t: Vector2i = Vector2i(floori(p.px), floori(p.pz)) + off
		if w.can_place(type, t) == "":
			w.ask("srv_place", [type, t.x, t.y])
			if not w.get_bld(t).is_empty():
				return t
	print("sin sitio para ", type)
	return Vector2i(9999, 9999)

func clear_msgs() -> void:
	m.hud._msgs.clear()

func _initialize() -> void:
	_run()

func _run() -> void:
	var opts := {}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	suffix = opts.get("sufijo", "")
	out = opts.get("dir", out)
	if opts.has("cuales"):
		only = Array(String(opts["cuales"]).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	var tam: PackedStringArray = String(opts.get("tam", "1280x720")).split("x")
	var base := "user://capturas_ui_%d" % Time.get_ticks_usec()
	SaveStore.root = base + "/mundos"
	SaveStore.legacy_path = base + "/nada.dat"
	Profiles.root = base + "/personajes"
	Settings.path = base + "/ajustes.cfg"
	Settings.data = Settings.DEFAULTS.duplicate(true)
	Settings.data["video"]["resolucion"] = "%sx%s" % [tam[0], tam[1]]
	Settings.data["video"]["escala"] = int(opts.get("escala", "100"))
	Settings.data["video"]["vsync"] = false
	DirAccess.make_dir_recursive_absolute(base)
	Settings.save_file()
	root.size = Vector2i(int(tam[0]), int(tam[1]))
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await frames(20)
	m.hud.apply_scale()
	var menu: FrontEnd = m.hud.menu

	for d in [["Byleem", 0, "ffffff", 45000.0], ["Nara", 2, "f25959", 7600.0], ["Tomás", 4, "66a0ff", 900.0]]:
		var pr := Profiles.blank()
		pr["name"] = d[0]
		pr["role"] = Profiles.roles()[d[1]]
		pr["color"] = d[2]
		pr["playtime"] = d[3]
		pr["last"] = int(Time.get_unix_time_from_system() - d[3])
		Profiles.save(pr)
	menu.show_title()
	await shot("01_titulo")
	menu.char_name = "Byleem"
	menu.mode = "solo"
	menu.show_chars()
	await shot("02_personajes")
	for d in [["Valle del roble", 1234, 62500.0], ["Isla nevada", 77, 4000.0], ["Pruebas", 5, 16000.0]]:
		m.play(Profiles.load_profile("Byleem"), d[0], d[1], d[2])
		await frames(8)
		m.back_to_menu()
		await frames(4)
	menu.char_name = "Byleem"
	menu.world_sel = "Valle del roble"
	menu.show_worlds()
	await shot("03_mundos")
	menu.show_creator("")
	menu.draft["name"] = "Nara"
	await shot("04_creador")
	menu.show_settings()
	var sm: SettingsMenu = menu.screen
	await shot("05_ajustes_video")
	sm.tab = 2
	sm._build()
	await shot("06_ajustes_controles")
	sm.tab = 1
	sm._build()
	await shot("07_ajustes_audio")

	var pr := Profiles.load_profile("Byleem")
	pr["inv"] = null
	m.play(pr, "Valle del roble", 1234, 62500.0)
	await frames(30)
	w = m.world
	p = m.local_player
	p.teleport(8.5, 8.5)
	await frames(30)
	for k in w.my_inv["s"].size():
		w.my_inv["s"][k] = null
	for d in [["hacha_piedra", 1], ["pico_piedra", 1], ["bayas", 6], ["tronco", 24], ["piedra", 18], ["tablones", 12], ["carbon", 7], ["cuerda", 3]]:
		w.give(1, d[0], d[1], true)
	p.hp = 75
	p.food = 62
	p.stamina = 70
	clear_msgs()
	m.hud.push_message("Recogido: tronco ×3")
	m.hud.push_message("Has fabricado cuerda")
	await frames(40)
	await shot("08_hud")
	clear_msgs()
	m.ui.toggle_inventory()
	await shot("09_inventario")
	m.ui.close_all()
	w.give(1, "mochila_intermedia", 1, true)
	w.give(1, "casco_hierro", 1, true)
	w.give(1, "peto_cuero", 1, true)
	for k in w.my_inv["s"].size():
		var sl: Variant = w.my_inv["s"][k]
		if sl != null and Slots.arm_slot_of(sl["id"]) >= 0:
			m.world.eco.ask("srv_box", [0, 0, "inv", k, "arm", Slots.arm_slot_of(sl["id"]), false])
	for d in [["lingote_hierro", 5], ["pan", 4]]:
		if Economy.data.get("objetos", {}).has(d[0]) or true:
			w.give(1, d[0], d[1], true)
	clear_msgs()
	m.ui.toggle_inventory()
	await shot("10_mochilas")
	m.ui.close_all()

	var tc := place_near("cofre", [Vector2i(0, 2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(2, 2)])
	var b: Dictionary = w.get_bld(tc)
	Slots.box(b)
	var i := 0
	for d in [["tronco", 40], ["tablones", 36], ["piedra", 25], ["carbon", 14], ["cuerda", 8], ["bayas", 12], ["hacha_piedra", 1], ["tronco", 11]]:
		b["s"][i] = {"id": d[0], "n": d[1]}
		i += 1
	Slots.sync(b)
	p.teleport(tc.x + 0.5, tc.y + 1.6)
	await frames(10)
	clear_msgs()
	m.ui.open_chest(tc)
	await shot("11_cofre")
	m.ui.close_all()

	p.teleport(2.5, 14.5)
	await frames(30)
	var tm := place_near("mesa_trabajo", [Vector2i(0, -2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(2, -2)])
	p.teleport(tm.x + 0.5, tm.y + 1.6)
	await frames(10)
	w.give(1, "tablones", 20, true)
	w.give(1, "piedra", 12, true)
	clear_msgs()
	m.ui.open_craft("mesa_trabajo")
	await shot("12_mesa_trabajo")
	m.ui.close_all()

	for d in [["13_aserradero", "aserradero", Vector2(24.5, 18.5)], ["14_mina", "mina", Vector2(-20.5, 20.5)]]:
		p.teleport(d[2].x, d[2].y)
		await frames(30)
		var t := place_near(d[1], [Vector2i(0, -3), Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(3, -3), Vector2i(-3, -3), Vector2i(0, -4), Vector2i(4, 4)])
		if t.x == 9999:
			continue
		var bb: Dictionary = w.get_bld(t)
		var main_id: String = Economy.data["edificios"][d[1]]["principal"]
		bb["buf"] = {main_id: Eco.capacity_of(bb) if d[1] == "aserradero" else int(Eco.capacity_of(bb) * 0.6)}
		var cost := w.upgrade_cost(bb)
		for k in cost:
			w.give(1, k, int(cost[k]) if d[1] == "aserradero" else int(cost[k]) / 2, true)
		p.teleport(t.x + 0.5, t.y + 1.7)
		await frames(10)
		clear_msgs()
		m.ui.open_building(t)
		await shot(d[0])
		m.ui.close_all()

	clear_msgs()
	m._set_pause(true)
	await shot("15_pausa")
	m._set_pause(false)

	var spot := Vector2(8.5, 8.5)
	var best := 999
	for k in 400:
		var c := Vector2(8.5 + (k % 20 - 10) * 3, 8.5 + (k / 20 - 10) * 3)
		p.teleport(c.x, c.y)
		var n := w.props_near(c.x, c.y, 5.0).size()
		if n < best and w.can_place("horno", Vector2i(floori(c.x), floori(c.y) + 2)) == "":
			best = n
			spot = c
	p.teleport(spot.x, spot.y)
	p.facing = 0.0
	await frames(40)
	w.give(1, "horno", 1, true)
	clear_msgs()
	InputHints.gamepad = true
	m._begin_place("horno")
	await shot("16_colocacion_mundo")
	InputHints.gamepad = false
	print("LISTO")
	quit()
