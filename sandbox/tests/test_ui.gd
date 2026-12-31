# © 2026 Byleem Codex.
# Interfaz: título → personaje → mundo → partida, paneles, Esc, casillas, cofre, mejora, ajustes y foco de mando.
#   godot --headless --path . -s tests/test_ui.gd
extends SceneTree

var fails := 0
var m: Node
var w: World
var p: Player

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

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

func pad(b: int) -> void:
	for on in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = on
		await send(ev)

func focus() -> Control:
	return root.gui_get_focus_owner()

func button_with(text: String) -> Button:
	for b in m.hud.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text == text:
			return b
	return null

func press(text: String) -> bool:
	var b := button_with(text)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await frames(2)
	return true

func count(id: String) -> int:
	return Inv.count(w.my_inv, id)

func slot_of(id: String) -> int:
	for i in w.my_inv["s"].size():
		if w.my_inv["s"][i] != null and w.my_inv["s"][i]["id"] == id:
			return i
	return -1

func place_near(type: String) -> Vector2i:
	w.give(1, type, 1, true)
	for off in [Vector2i(0, 2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(2, 2), Vector2i(-2, -2), Vector2i(3, 0), Vector2i(0, 3), Vector2i(3, 3)]:
		var t: Vector2i = Vector2i(floori(p.px), floori(p.pz)) + off
		if w.can_place(type, t) == "":
			w.ask("srv_place", [type, t.x, t.y])
			if not w.get_bld(t).is_empty():
				return t
	return Vector2i(9999, 9999)

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	var base := "user://pruebas_ui_%d" % Time.get_ticks_usec()
	SaveStore.root = base + "/mundos"
	SaveStore.legacy_path = base + "/nada.dat"
	SaveStore.export_override = base + "/exportados"
	Profiles.root = base + "/personajes"
	Settings.path = base + "/ajustes.cfg"
	Settings.data = Settings.DEFAULTS.duplicate(true)
	DirAccess.make_dir_recursive_absolute(base)
	m = load("res://main.tscn").instantiate()
	m.render_enabled = false
	root.add_child(m)
	await frames(5)
	m.hud.get_parent().visible = true      # sin dibujar el mundo, pero con la interfaz
	m.hud.visible = true
	m.hud.menu.show_title()
	await frames(2)
	var menu: FrontEnd = m.hud.menu

	print("título, personaje y mundo")
	check(menu.page == "titulo" and focus() is Button and focus().text == "Jugar", "el título enfoca «Jugar»")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(focus() is Button and focus().text == "Multijugador", "la cruceta baja el foco")
	await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_A)
	check(menu.page == "creador", "sin personajes, Jugar abre el creador")
	menu.draft["name"] = "Prueba"
	await press("Guardar personaje")
	check(menu.page == "personajes" and Profiles.exists("Prueba"), "el personaje se guarda")
	menu.show_creator("")
	menu.draft["name"] = "Otra"
	menu._set_role(Profiles.roles()[2])
	await press("Guardar personaje")
	check(Profiles.list().size() == 2, "se guardan varios personajes")
	await key(KEY_ESCAPE)
	check(menu.page == "titulo", "Esc vuelve al título")
	await press("Jugar")
	menu.char_name = "Prueba"
	menu.show_chars()
	await press("Elegir mundo  >")
	check(menu.page == "mundos", "pantalla de mundos")
	await press("Crear y entrar")
	await frames(10)
	check(m.playing and not menu.visible and m.my_name == "Prueba", "crear mundo entra en la partida")
	w = m.world
	p = m.local_player
	var wname: String = m.world_name
	check(SaveStore.exists(wname), "el mundo queda guardado")

	print("paneles y Esc")
	p.teleport(8.5, 8.5)
	await frames(10)
	await key(KEY_I)
	check(m.ui.inv_panel.visible, "I abre el inventario")
	await frames(3)
	check(not p.input_enabled, "con un panel el personaje no se mueve")
	await key(KEY_ESCAPE)
	check(not m.ui.any_open() and not m.hud.pause_box.visible, "Esc cierra el panel sin pausar")
	await key(KEY_C)
	check(m.hud.craft_panel.visible, "C abre fabricar a mano")
	await key(KEY_C)
	check(not m.ui.any_open(), "C lo cierra")
	await key(KEY_F1)
	check(m.hud.help_lbl.visible, "F1 ayuda")
	await key(KEY_ESCAPE)
	check(not m.hud.help_lbl.visible and not m.hud.pause_box.visible, "Esc cierra la ayuda")
	await key(KEY_ESCAPE)
	check(m.hud.pause_box.visible, "Esc sin paneles abre la pausa")
	m.hud.pause_box.open_settings()
	await frames(2)
	await key(KEY_ESCAPE)
	check(m.hud.pause_box.visible and m.hud.pause_box.sub == "", "Esc en ajustes vuelve a la pausa")
	await press("Modo prueba de economía: NO")
	check(m.ui.log_on and button_with("Modo prueba de economía: SÍ") != null, "modo prueba de economía")
	await press("Modo prueba de economía: SÍ")
	await key(KEY_ESCAPE)
	check(not m.hud.pause_box.visible, "Esc cierra la pausa")

	print("casillas")
	w.give(1, "tronco", 40, true)
	w.give(1, "hacha_piedra", 1, true)
	w.give(1, "casco_hierro", 1, true)
	await key(KEY_I)
	var inv_ui: InventoryScreen = m.ui.inv_panel
	var from := slot_of("tronco")
	inv_ui.drop(["inv", from], ["inv", 8])
	check(w.my_inv["s"][8] != null and w.my_inv["s"][8]["n"] == 40 and w.my_inv["s"][from] == null, "arrastrar mueve el montón")
	inv_ui.transfer(["inv", 8], ["inv", 9], true)
	check(w.my_inv["s"][8]["n"] == 20 and w.my_inv["s"][9]["n"] == 20, "separar la mitad")
	inv_ui.drop(["inv", 9], ["inv", 8])
	check(w.my_inv["s"][8]["n"] == 40 and w.my_inv["s"][9] == null, "soltar sobre el mismo objeto junta")
	inv_ui.quick_move(["inv", 8])
	check(w.my_inv["s"][8] == null and slot_of("tronco") < 3, "paso rápido a la barra")
	var h := slot_of("casco_hierro")
	inv_ui.drop(["inv", h], ["arm", 1])
	check(Slots.armor_of(w.my_inv)[1] == null, "el casco no entra en el torso")
	inv_ui.drop(["inv", h], ["arm", 0])
	check(Slots.armor_of(w.my_inv)[0] != null and Slots.armor_points(w.my_inv) == 3, "equipar casco")
	await frames(3)
	check(CharLayers.decode(p.loadout).get("head", "") == "helmet", "el casco se ve en el personaje")
	w.give(1, "mochila_basica", 1, true)
	check(w.my_inv["bag"] == "mochila_basica" and w.my_inv["s"].size() == 15, "la mochila se pone sola")
	inv_ui.drop(["bag", 0], ["inv", 10])
	check(w.my_inv["bag"] == "" and w.my_inv["s"].size() == 12 and w.my_inv["s"][10]["id"] == "mochila_basica", "quitar la mochila")
	inv_ui.drop(["inv", 10], ["bag", 0])
	check(w.my_inv["bag"] == "mochila_basica" and w.my_inv["s"].size() == 15, "volver a ponerla")

	print("mando en el inventario")
	m.ui.close_all()
	await pad(JOY_BUTTON_BACK)
	await frames(3)
	check(focus() is UISlot, "el foco del mando está en una casilla")
	var first: UISlot = focus()
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(focus() is UISlot and focus() != first, "la cruceta recorre las casillas")
	await pad(JOY_BUTTON_DPAD_LEFT)
	var a := slot_of("hacha_piedra")
	if a >= 0:
		(inv_ui.marks["inv%d" % a] as UISlot).grab_focus()
		await pad(JOY_BUTTON_A)
		(inv_ui.marks["inv11"] as UISlot).grab_focus()
		await pad(JOY_BUTTON_A)
		check(slot_of("hacha_piedra") == 11, "A coge y deja")
	await pad(JOY_BUTTON_B)
	check(not m.ui.any_open(), "B cierra")

	print("cofre")
	var tc := place_near("cofre")
	check(tc.x != 9999, "cofre colocado")
	p.teleport(tc.x + 0.5, tc.y + 1.6)
	await frames(5)
	w.give(1, "piedra", 30, true)
	m.ui.open_chest(tc)
	var chest: ChestScreen = m.ui.chest_panel
	var s := slot_of("piedra")
	var piedra: int = w.my_inv["s"][s]["n"]
	chest.drop(["inv", s], ["box", 4])
	var box: Dictionary = w.get_bld(tc)
	check(box["s"][4] != null and box["s"][4]["n"] == piedra and box["items"]["piedra"] == piedra and count("piedra") == 0, "arrastrar al cofre")
	chest.quick_move(["box", 4])
	check(count("piedra") == piedra and box["s"][4] == null, "paso rápido de vuelta")
	var hacha := slot_of("hacha_piedra")
	w.my_inv["s"][hacha]["d"] = 7
	chest.quick_move(["inv", hacha])
	chest.bulk("take_all")
	check(w.my_inv["s"][slot_of("hacha_piedra")]["d"] == 7, "una herramienta guardada conserva su desgaste")
	chest.bulk("store_all")
	check(count("piedra") == 0 and box["items"].get("piedra", 0) == piedra, "guardar todo (la barra rápida no entra)")
	chest.bulk("sort")
	chest.bulk("take_all")
	check(count("piedra") == piedra and box["items"].is_empty(), "tomar todo")
	await key(KEY_ESCAPE)
	check(not m.ui.any_open(), "Esc cierra el cofre")

	print("aserradero")
	p.teleport(14.5, 14.5)
	await frames(10)
	var ta := place_near("aserradero")
	check(ta.x != 9999, "aserradero colocado")
	# el mundo es aleatorio: se quitan las piedras y matas pegadas para que F llegue al edificio
	for dz in range(0, 4):
		for dx in range(-2, 3):
			var t: Vector2i = ta + Vector2i(dx, dz)
			if not w.prop_present(t).is_empty():
				w._d(w.chunk_of(t), true)["rm"][t] = w.game_time
				w._visual_hit(t, 9, true)
	await frames(30)
	p.teleport(ta.x + 0.5, ta.y + 1.6)
	await frames(5)
	await key(KEY_F)
	check(m.ui.bld_panel.visible, "F abre el aserradero")
	var b := w.get_bld(ta)
	b["buf"] = {"tronco": Eco.capacity_of(b)}
	m.ui.bld_panel.rebuild()
	var logs := count("tronco")
	await press("Recoger todo")
	check(count("tronco") > logs, "recoger desde la interfaz")
	for k in w.upgrade_cost(b):
		w.give(1, k, w.upgrade_cost(b)[k], true)
	m.ui.bld_panel.rebuild()
	await press("Mejorar")
	check(int(w.get_bld(ta)["level"]) == 2, "mejorar desde la interfaz")
	await key(KEY_ESCAPE)

	print("guardado con personaje")
	var piedras := count("piedra")
	m.back_to_menu()
	await frames(3)
	var prof := Profiles.load_profile("Prueba")
	check(Inv.count(prof["inv"], "piedra") == piedras and float(prof["playtime"]) > 0.0, "el inventario queda en el personaje")
	m.play(prof, "Segundo mundo", 7, 4000.0)
	await frames(10)
	check(count("piedra") == piedras and w.radius == 4000.0, "el personaje lleva su inventario a otro mundo")
	m.back_to_menu()
	await frames(3)
	m.play(Profiles.load_profile("Otra"), wname, 0, 62500.0)
	await frames(10)
	check(count("piedra") == 0 and m.local_player.char_id == Profiles.roles()[2], "otro personaje: su atuendo y sin lo ajeno")
	m.back_to_menu()
	await frames(3)

	print("ajustes")
	menu.show_settings()
	var sm: SettingsMenu = menu.screen
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(sm.tab == 1, "RB cambia de pestaña")
	sm.step_volume("musica", -20)
	sm.tab = 0
	Settings.data["video"]["escala"] = 150
	sm.apply()
	sm.back()
	Settings.data = Settings.DEFAULTS.duplicate(true)
	Settings.load_file()
	check(FileAccess.file_exists(Settings.path) and Settings.data["audio"]["musica"] == 40 and Settings.data["video"]["escala"] == 150, "se guardan en ajustes.cfg")
	for bus in ["Master", "Musica", "Efectos", "Ambiente"]:
		check(AudioServer.get_bus_index(bus) >= 0, "existe el bus " + bus)
	check(absf(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Musica"))) - 0.4) < 0.01, "el volumen llega al bus")
	check(menu.page == "titulo", "volver al título")

	print("mundos: exportar, importar y borrar")
	menu.char_name = "Prueba"
	menu.world_sel = "Segundo mundo"
	menu.show_worlds()
	await press("Exportar")
	var file := SaveStore.export_dir().path_join("Segundo mundo.paradice")
	check(FileAccess.file_exists(file), "exporta .paradice")
	await press("Borrar")
	await press("Sí")
	check(not SaveStore.exists("Segundo mundo"), "borrar mundo")
	menu.import_file(file)
	check(SaveStore.exists("Segundo mundo"), "importar mundo")

	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	m.queue_free()
	await frames(3)
	quit(fails)
