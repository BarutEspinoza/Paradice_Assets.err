# © 2026 Byleem Codex.
# Prueba del mando (sin cabeza): inyecta eventos InputEventJoypadMotion / InputEventJoypadButton.
#   godot --headless --path . -s tests/test_mando.gd
extends SceneTree

var fails := 0

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func _initialize() -> void:
	World.new_gen = 2
	_run()

# los eventos inyectados se procesan en el siguiente fotograma: se espera tras cada uno
func axis(a: int, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = a
	ev.axis_value = v
	Input.parse_input_event(ev)
	await process_frame
	await process_frame

func button(b: int, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = b
	ev.pressed = down
	Input.parse_input_event(ev)
	await process_frame
	await process_frame

## pulsar y soltar un boton
func tap(b: int) -> void:
	await button(b, true)
	await button(b, false)

func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	main.show_menu = false
	main.render_enabled = false
	root.add_child(main)
	await process_frame
	main.start_solo(1234, 62500.0, "Mando", Color.RED)
	for i in 5:
		await process_frame
	var w: World = main.world
	var t0 := Time.get_ticks_msec()
	while w.chunks.size() < 20 and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(w.chunks.size() >= 20, "streaming de chunks (%d cargados)" % w.chunks.size())
	var p: Player = main.local_player
	check(p != null, "el jugador local existe")
	for i in 10:
		await physics_frame

	# 1. el stick izquierdo mueve al personaje en la direccion del stick (camara a 0: derecha = +x)
	var x0 := p.px
	var z0 := p.pz
	await axis(JOY_AXIS_LEFT_X, 1.0)
	check(Input.get_axis("mov_izq", "mov_der") > 0.9, "mov_der responde al stick izquierdo")
	for i in 30:
		await physics_frame
	await axis(JOY_AXIS_LEFT_X, 0.0)
	var d_full := Vector2(p.px - x0, p.pz - z0).length()
	check(d_full > 0.5 and p.px > x0, "el stick a tope mueve al jugador (%.2f m)" % d_full)

	# 2. zona muerta: una inclinacion pequeña no mueve
	for i in 5:
		await physics_frame
	x0 = p.px
	z0 = p.pz
	await axis(JOY_AXIS_LEFT_X, 0.1)
	for i in 20:
		await physics_frame
	await axis(JOY_AXIS_LEFT_X, 0.0)
	check(Vector2(p.px - x0, p.pz - z0).length() < 0.001, "la zona muerta (0.2) ignora la inclinacion pequeña")

	# 3. velocidad proporcional: media inclinacion anda mas despacio que la inclinacion a tope (que corre)
	for i in 5:
		await physics_frame
	p.teleport(p.px, p.pz)
	x0 = p.px
	z0 = p.pz
	await axis(JOY_AXIS_LEFT_X, 0.5)
	for i in 30:
		await physics_frame
	await axis(JOY_AXIS_LEFT_X, 0.0)
	var d_half := Vector2(p.px - x0, p.pz - z0).length()
	for i in 5:
		await physics_frame
	p.teleport(p.px, p.pz)
	x0 = p.px
	z0 = p.pz
	await axis(JOY_AXIS_LEFT_X, 1.0)
	for i in 30:
		await physics_frame
	await axis(JOY_AXIS_LEFT_X, 0.0)
	var d_run := Vector2(p.px - x0, p.pz - z0).length()
	check(d_half > 0.05 and d_run > d_half * 1.5, "velocidad segun inclinacion (media %.2f m, a tope %.2f m)" % [d_half, d_run])

	# 4. A salta
	for i in 10:
		await physics_frame
	var py0 := p.py
	var py_max := py0
	await button(JOY_BUTTON_A, true)
	for i in 12:
		await physics_frame
		py_max = maxf(py_max, p.py)
	await button(JOY_BUTTON_A, false)
	check(py_max > py0 + 0.3, "A hace saltar al personaje (subio %.2f m)" % (py_max - py0))
	for i in 60:
		await physics_frame

	# 5. el boton de correr (L3 alterna) activa el bloqueo de carrera
	await tap(JOY_BUTTON_LEFT_STICK)
	check(p.sprint_lock, "L3 activa correr")
	await tap(JOY_BUTTON_LEFT_STICK)
	check(not p.sprint_lock, "L3 vuelve a andar")

	# 6. LB/RB giran la camara 45 grados y el stick derecho la gira de forma continua
	for i in 30:
		await process_frame
	var y0: float = main.cam_target
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(absf(main.cam_target - (y0 + PI / 4.0)) < 0.001, "RB gira 45 grados")
	for i in 30:
		await process_frame
	var yaw0: float = main.cam_yaw
	await axis(JOY_AXIS_RIGHT_X, 1.0)
	for i in 15:
		await process_frame
	await axis(JOY_AXIS_RIGHT_X, 0.0)
	check(main.cam_yaw > yaw0 + 0.1, "el stick derecho gira la camara (%.2f rad)" % (main.cam_yaw - yaw0))

	# 7. Start abre el menu de pausa y bloquea el movimiento; B lo cierra
	for i in 30:
		await process_frame
	await tap(JOY_BUTTON_START)
	check(main.hud.pause_box.visible and not p.input_enabled, "Start abre la pausa y bloquea al jugador")
	await tap(JOY_BUTTON_B)
	check(not main.hud.pause_box.visible and p.input_enabled, "B cierra la pausa")

	# 8. los textos cambian segun el ultimo dispositivo
	check(InputHints.tag("Clic / F", "X") == "[X]", "con mando el texto muestra [X]")
	var kev := InputEventKey.new()
	kev.physical_keycode = KEY_F
	kev.pressed = true
	InputHints.observe(kev)
	check(InputHints.tag("Clic / F", "X") == "[Clic / F]", "con teclado vuelve a [Clic / F]")

	# 9. gatillos, B y View
	InputHints.gamepad = true
	p.teleport(0.5, 3.5)
	for i in 90:
		await physics_frame
	await axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	for i in 3:
		await physics_frame
	check(p.anim.begins_with("attack"), "RT ataca (%s)" % p.anim)
	await axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	for i in 90:
		await physics_frame
	await axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	for i in 4:
		await physics_frame
	check(p.anim == "block", "LT bloquea (%s)" % p.anim)
	await axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await button(JOY_BUTTON_B, true)
	for i in 4:
		await physics_frame
	check(p.anim == "crouch", "B se agacha (%s)" % p.anim)
	await button(JOY_BUTTON_B, false)
	await tap(JOY_BUTTON_BACK)
	check(main.ui.inv_panel.visible, "View abre el inventario")
	await tap(JOY_BUTTON_B)
	check(not main.ui.inv_panel.visible, "B lo cierra")
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	main.queue_free()
	for i in 3:
		await process_frame
	quit(fails)
