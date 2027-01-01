# © 2026 Byleem Codex.
# Tutorial de la primera noche (etapa 10, carril 10-B): se juega entero con teclas y botones de verdad.
#   godot --headless --path . -s tests/test_tutorial.gd
extends SceneTree

const PORT := 18120
var fails := 0
var m: Node
var p: Player
var w: World
var tut: Node

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func wait_until(cond: Callable, secs: float = 8.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < secs * 1000.0:
		await process_frame
	return cond.call()

func send(ev: InputEvent) -> void:
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await frames(2)

func key(code: int, on: Variant = null) -> void:
	for d in ([true, false] if on == null else [on]):
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = d
		await send(ev)

func pad(b: int) -> void:
	for on in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = on
		await send(ev)

func button(root_node: Node, text: String) -> Button:
	for b in root_node.find_children("*", "Button", true, false):
		if b.text == text and not b.is_queued_for_deletion():
			return b
	return null

func idle() -> void:
	await wait_until(func(): return p.action == "" and p.st.grounded, 5.0)

func at(id: String) -> bool:
	return tut.step_id() == id and tut.running()

func reached(id: String, secs: float = 8.0) -> bool:
	return await wait_until(func(): return at(id), secs)

## El recurso sin recoger más cercano al inicio.
func find_prop(kinds: Array, used: Array) -> Dictionary:
	for r in range(3, 160):
		for k in 360:
			var a := k * PI / 180.0
			var t := Vector2i(floori(r * cos(a)), floori(r * sin(a)))
			if t in used or w.is_removed(t):
				continue
			var pr := w.prop_present(t)
			if not pr.is_empty() and pr["kind"] in kinds:
				return pr
	return {}

## Recoge con la tecla de usar mantenida y pasa por encima de lo que cae.
func gather(kinds: Array, enough: Callable, used: Array) -> void:
	for n in 40:
		if enough.call():
			return
		var pr := find_prop(kinds, used)
		if pr.is_empty():
			return
		var t: Vector2i = pr["t"]
		used.append(t)
		var pos := w.prop_pos(pr)
		p.teleport(pos.x, pos.y + 0.9)
		await frames(4)
		await idle()
		await key(KEY_F, true)
		await wait_until(func(): return w.is_removed(t), 10.0)
		await key(KEY_F, false)
		await idle()
		var t0 := Time.get_ticks_msec()
		while not w.drops.is_empty() and Time.get_ticks_msec() - t0 < 4000:
			var d: Dictionary = w.drops.values()[0]
			p.teleport(d["x"], d["z"])
			await frames(12)

## Fabrica desde el panel de fabricación (se abre con su tecla).
func make(recipe: String, times: int, result: int) -> bool:
	await key(KEY_C)
	if not m.ui.craft.visible:
		return false
	m.ui.craft.recipe = recipe
	m.ui.craft.craft(times)
	var ok := await wait_until(func(): return Inv.count(w.my_inv, recipe) >= result, 30.0)
	await key(KEY_ESCAPE)
	return ok

func clear_tile(type: String, near: Vector2i) -> Vector2i:
	for r in range(0, 40):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := near + Vector2i(dx, dz)
				if w.can_place(type, t) == "" and w.can_place(type, t + Vector2i(0, -1)) == "":
					return t
	return near

## Colocar: inventario (I), «Colocar» (U) y el botón X del mando en la casilla de delante.
func place(type: String, near: Vector2i) -> Vector2i:
	var t := clear_tile(type, near)
	p.teleport(t.x + 0.5, t.y - 0.5)
	await frames(6)
	await idle()
	await key(KEY_I)
	var slot := -1
	var s: Array = w.my_inv["s"]
	for i in s.size():
		if s[i] != null and s[i]["id"] == type:
			slot = i
	if slot < 0 or not m.ui.inv_panel.visible:
		return t
	m.ui.inv_panel.held = ["inv", slot]
	await key(KEY_U)
	p.facing = 0.0
	InputHints.gamepad = true
	await frames(4)
	await pad(JOY_BUTTON_X)
	await wait_until(func(): return not w.get_bld(m.ghost_tile).is_empty(), 3.0)
	var placed: Vector2i = m.ghost_tile
	await pad(JOY_BUTTON_B)
	await key(KEY_SHIFT)      # vuelta al teclado
	return placed

func never_center(msg: String) -> void:
	var r: Rect2 = tut.box.get_rect()
	var c: Vector2 = tut.size / 2.0
	var middle := Rect2(c - tut.size / 6.0, tut.size / 3.0)
	check(tut.box.visible and not r.intersects(middle), "%s: el aviso no tapa el centro %s" % [msg, r])
	check(r.size.y < 260.0 and r.end.y < tut.size.y - 110.0, "%s: cabe en la columna izquierda" % msg)

func _initialize() -> void:
	World.new_gen = 2
	Settings.path = "user://test_tutorial_%d.cfg" % OS.get_process_id()
	_run()

func start() -> void:
	m.start_solo(1234, 62500.0, "Novata", Color.RED)
	await frames(5)
	p = m.local_player
	w = m.world
	tut = m.tutorial
	await wait_until(func(): return w.chunks.size() >= 20, 20.0)
	for i in 10:
		await physics_frame

func _run() -> void:
	m = load("res://main.tscn").instantiate()
	m.show_menu = false
	m.render_enabled = false
	root.add_child(m)
	await process_frame
	Settings.data = Settings.DEFAULTS.duplicate(true)
	m.hud.visible = true      # sin pantalla va oculto y los contenedores no se miden
	m.hud.get_parent().visible = true
	root.size = Vector2i(1280, 720)      # la ventana sin pantalla mide 64 px

	print("sin activarlo, las pruebas y herramientas no lo ven")
	await start()
	await frames(5)
	check(not tut.running() and not tut.box.visible, "entrar sin menú no muestra el tutorial")
	m.back_to_menu()
	await frames(3)
	tut.here = true
	await start()

	print("recorrido completo")
	check(at("mover") and tut.box.visible, "empieza en «moverse»")
	check("[W] [A] [S] [D]" in tut.body_lbl.text, "dice las teclas: %s" % tut.body_lbl.text)
	never_center("teclado")
	InputHints.gamepad = true
	await frames(3)
	check("stick izquierdo" in tut.body_lbl.text and "[LB]" in tut.body_lbl.text, "con mando dice los botones")
	InputHints.gamepad = false
	Settings.data["controles"]["teclado"]["mov_adelante"] = KEY_O
	Bindings.apply()
	await frames(3)
	check("[O] [A]" in tut.body_lbl.text, "usa la tecla reasignada")
	Bindings.reset()
	await frames(20)
	check(at("mover"), "no avanza sin moverse")
	await key(KEY_D, true)
	check(await reached("madera"), "moverse con la tecla lo completa")
	await key(KEY_D, false)

	var used: Array = []
	await gather(["tree"], func(): return Inv.count(w.my_inv, "tronco") >= 4, used)
	check(await reached("tablones"), "talar y recoger 4 troncos (hay %d)" % Inv.count(w.my_inv, "tronco"))
	await key(KEY_C)
	check(tut.box.visible and m.ui.craft.visible and tut.box.get_rect().position.y > tut.size.y * 0.8, "con un panel abierto va en la franja de abajo")
	await key(KEY_ESCAPE)
	check(await make("tablones", 4, 16), "fabricar tablones")
	check(await reached("mesa"), "fabricar lo completa")
	check(await make("mesa_trabajo", 1, 1), "fabricar la mesa")
	await frames(5)
	check(at("mesa"), "fabricarla no basta: hay que colocarla")
	var table := await place("mesa_trabajo", Vector2i(floori(p.px), floori(p.pz)))
	check(await reached("arbustos"), "colocar la mesa lo completa")
	var ready := func(): return Inv.count(w.my_inv, "fibra") >= 15 and Inv.count(w.my_inv, "bayas") >= 1
	await gather(["bush"], ready, used)
	await gather(["flower", "bush"], func(): return Inv.count(w.my_inv, "fibra") >= 15, used)
	check(await reached("comer"), "recoger fibra (hay %d)" % Inv.count(w.my_inv, "fibra"))
	check(Inv.count(w.my_inv, "bayas") >= 1, "los arbustos dan bayas")
	await idle()
	await key(KEY_G)
	check(await reached("defensa"), "comer lo completa")
	await idle()
	await key(KEY_J)
	await frames(30)
	check(at("defensa"), "atacar solo no basta")
	await idle()
	await key(KEY_K, true)
	check(await reached("cama"), "atacar y bloquear lo completa")
	await key(KEY_K, false)

	p.teleport(table.x + 0.5, table.y - 1.0)
	await frames(6)
	if Inv.count(w.my_inv, "tablones") < 8:
		await make("tablones", 2, 8)
		p.teleport(table.x + 0.5, table.y - 1.0)
		await frames(4)
	check(await make("cama", 1, 1), "fabricar la cama junto a la mesa")
	var bed := await place("cama", table + Vector2i(4, 0))
	check(await reached("dormir"), "colocar la cama lo completa")

	w.game_time += fposmod(21.0 - w.hora, 24.0) * Clock.DAY_S / 24.0
	p.teleport(bed.x + 0.5, bed.y - 0.6)
	await frames(6)
	await idle()
	await key(KEY_F)
	var slept := await reached("ayuda", 5.0)
	check(slept and w.hora >= 6.0 and w.hora < 7.0, "de noche, usar la cama duerme hasta las 06:00 (%.1f)" % w.hora)
	await key(KEY_F1)
	check(await wait_until(func(): return tut.state()["terminado"]), "abrir la ayuda termina el tutorial")
	await key(KEY_F1)
	await frames(3)
	check(tut.box.visible and tut.title_lbl.text.begins_with("¡Ya sabes"), "se despide")
	check(not tut.running(), "y ya no está en marcha")
	Settings.data = Settings.DEFAULTS.duplicate(true)
	Settings.load_file()
	check(Settings.data["tutorial"]["terminado"], "el progreso queda en los ajustes")
	check(not w.save_dict().has("tutorial"), "nada en el guardado del mundo")

	print("repetir desde los ajustes")
	await key(KEY_P)
	check(m.hud.pause_box.visible and button(m.hud.pause_box, "Saltar tutorial") == null, "terminado, la pausa no ofrece saltarlo")
	m.hud.pause_box.open_settings()
	var sm: SettingsMenu = m.hud.pause_box._settings
	sm._set_tab(3)
	await frames(3)
	button(sm, "Repetir").pressed.emit()
	check(tut.running() and at("mover"), "«Repetir» vuelve al primer paso")
	m.hud.pause_box.back()
	await key(KEY_P)
	await frames(5)
	check(not m.hud.pause_box.visible and at("mover"), "empieza por moverse")
	await key(KEY_A, true)
	check(await reached("madera"), "moverse otra vez")
	await key(KEY_A, false)

	print("saltar")
	await key(KEY_P)
	await frames(3)
	var skip := button(m.hud.pause_box, "Saltar este paso")
	check(skip != null and skip.focus_mode == Control.FOCUS_ALL, "en la pausa se puede saltar el paso, también con mando")
	skip.pressed.emit()
	await frames(3)
	check(tut.step_id() != "madera", "salta el paso")
	# la mesa y la cama de antes no cuentan al repetir
	check(tut._base.get("mesa_trabajo", 0) == 1, "al repetir, lo ya construido no cuenta")
	button(m.hud.pause_box, "Saltar tutorial").pressed.emit()
	await frames(3)
	check(not tut.running() and tut.state()["terminado"], "saltar el tutorial")
	await key(KEY_P)
	await frames(3)
	check(not tut.box.visible, "no queda aviso")

	print("desactivar")
	await key(KEY_P)
	m.hud.pause_box.open_settings()
	sm = m.hud.pause_box._settings
	sm._set_tab(3)
	button(sm, "Repetir").pressed.emit()
	await frames(2)
	sm._marks["tutorial1"].pressed.emit()
	check(not tut.running(), "«No» lo apaga")
	Settings.data = Settings.DEFAULTS.duplicate(true)
	Settings.load_file()
	check(not Settings.data["tutorial"]["activo"], "y queda guardado")
	sm._marks["tutorial0"].pressed.emit()
	check(tut.running(), "«Sí» lo vuelve a mostrar")
	m.hud.pause_box.back()
	await key(KEY_P)

	print("en red: cada jugador el suyo")
	m.back_to_menu()
	await frames(3)
	tut.here = false
	SaveStore.root = "user://pruebas_tutorial_%d" % Time.get_ticks_usec()
	var nodes: Array = []
	for nm in ["Srv", "Cli"]:
		var n: Node = load("res://main.tscn").instantiate()
		n.name = nm
		n.show_menu = false
		n.render_enabled = false
		set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + nm))
		root.add_child(n)
		nodes.append(n)
	var srv: Node = nodes[0]
	var cli: Node = nodes[1]
	await process_frame
	srv.host_game(PORT, 99, 62500.0, "Anfitriona", Color.RED, "Tutorial LAN")
	await frames(20)
	cli.join_game("127.0.0.1", PORT, "Invitada", Color.BLUE)
	check(await wait_until(func(): return cli.playing and cli.local_player != null and cli.world.my_inv.has("s"), 15.0), "el cliente entra")
	Settings.data = Settings.DEFAULTS.duplicate(true)
	cli.tutorial.here = true
	await frames(10)
	check(cli.tutorial.running() and cli.tutorial.box.visible and not srv.tutorial.box.visible, "el aviso es solo del cliente")
	cli.local_player.injected_dir = Vector2(1, 0)
	check(await wait_until(func(): return cli.tutorial.step_id() == "madera", 10.0), "el cliente avanza al moverse")
	cli.local_player.injected_dir = Vector2.ZERO
	var cid: int = cli.local_player.peer_id
	srv.world.give(cid, "mesa_trabajo", 1)
	check(await wait_until(func(): return cli.tutorial.step_id() == "mesa"), "lo que le llega del anfitrión cuenta")
	var q: Player = cli.local_player
	var tile := Vector2i.ZERO
	for r in range(2, 10):
		var c := Vector2i(floori(q.px) + r, floori(q.pz))
		if srv.world.can_place("mesa_trabajo", c) == "":
			tile = c
			break
	await frames(20)
	cli.world.ask("srv_place", ["mesa_trabajo", tile.x, tile.y])
	check(await wait_until(func(): return cli.tutorial.step_id() == "arbustos"), "el cliente ve su mesa colocada")
	check(srv.tutorial._mine("mesa_trabajo") == 0, "y no cuenta para el anfitrión")

	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)
