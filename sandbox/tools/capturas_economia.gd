# © 2026 Byleem Codex.
# Capturas de la economía (capturas/60_eco_*.png):
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s tools/capturas_economia.gd
extends SceneTree

var m: Node
var w: World
var p: Player

func shot(name: String) -> void:
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://capturas/60_eco_" + name + ".png"))
	print("captura ", name)

func quiet() -> void:
	m.hud._msgs.clear()

func _initialize() -> void:
	_run()

func _run() -> void:
	SaveStore.root = "user://capturas_eco_%d" % Time.get_ticks_usec()
	seed(4)
	m = load("res://main.tscn").instantiate()
	m.show_menu = false
	root.add_child(m)
	await process_frame
	m.start_solo(1234, 62500.0, "Ana", Color.RED, "Capturas")
	w = m.world
	p = m.local_player
	for i in 200:
		await process_frame
	p.teleport(0.5, 3.5)
	# estaciones alrededor (sin recursos que las tapen)
	var spots := {"mesa_trabajo": Vector2i(-2, 2), "horno": Vector2i(2, 2), "fogata": Vector2i(-3, 5), "fundicion": Vector2i(3, 5),
		"cofre": Vector2i(0, 1), "yunque": Vector2i(-4, 3), "aserradero": Vector2i(5, 2), "mina": Vector2i(-5, 6)}
	for z in range(-3, 10):
		for x in range(-8, 9):
			var t := Vector2i(x, z)
			if not w.prop_info(t).is_empty():
				w._d(w.chunk_of(t), true)["rm"][t] = 0.0
				w._visual_hit(t, 9, true)
	for k in spots:
		w.give(1, k, 1, true)
		w.ask("srv_place", [k, spots[k].x, spots[k].y])
	for i in 60:
		await process_frame
	m.hud.help_lbl.visible = false
	for it in [["hacha_piedra", 1], ["pico_piedra", 1], ["bayas", 14], ["tronco", 37], ["tablones", 64], ["piedra", 23]]:
		w.give(1, it[0], it[1], true)
	w.inv[1]["s"][0]["d"] = 52
	p.food = 64.0
	p.stamina = 80.0
	w.send_inv(1)
	quiet()
	await shot("01_hud_comida")
	p.food = 0.0
	await shot("02_hud_hambre")
	p.food = 64.0
	for it in [["mochila_basica", 1], ["fibra", 31], ["palos", 18], ["cuerda", 6], ["pala_piedra", 1], ["arcilla", 9], ["carbon", 12],
			["mineral_hierro", 7], ["arena", 5], ["cofre", 1]]:
		w.give(1, it[0], it[1], true)
	quiet()
	m.ui.toggle_inventory()
	m.ui.picked = 2
	m.ui.refresh()
	await shot("03_inventario_mochila")
	m.ui.close_all()
	m.ui.open_craft("mesa_trabajo")
	quiet()
	await shot("04_mesa_trabajo")
	m.ui.open_craft("horno")
	w.eco.ask("srv_craft", ["ladrillo", 2])
	for i in 60:
		await process_frame
	quiet()
	await shot("05_horno")
	w.eco.ask("srv_cancel")
	m.ui.open_craft("mano")
	quiet()
	await shot("06_a_mano")
	m.ui.close_all()
	inv_time(437.0)
	m.ui.toggle_debug()
	quiet()
	await shot("07_ayudas_prueba")
	m.ui.close_all()
	m._set_pause(true)
	await shot("08_pausa")
	m._set_pause(false)
	quit()

func inv_time(t: float) -> void:
	w.inv[1]["t"] = t
	w.inv[1]["ms"] = {"herr_madera": 48.0, "mesa": 95.0, "herr_piedra": 252.0}
	w.send_inv(1)
