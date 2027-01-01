# © 2026 Byleem Codex.
# Controles reasignables y accesibilidad (etapa 10, carril 10-C).
#   godot --headless --path . -s tests/test_controles.gd
extends SceneTree

var fails := 0
var m: Node

class Blanco extends Node:
	var pos := Vector2.ZERO
	func combat_pos() -> Vector2: return pos
	func combat_radius() -> float: return 0.3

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

func key(code: int, only_down: Variant = null) -> void:
	for on in ([true, false] if only_down == null else [only_down]):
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

func _initialize() -> void:
	World.new_gen = 2
	Settings.path = "user://test_controles_%d.cfg" % OS.get_process_id()
	_run()

func _run() -> void:
	m = load("res://main.tscn").instantiate()
	m.show_menu = false
	m.render_enabled = false
	root.add_child(m)
	await process_frame
	m.start_solo(1234, 62500.0, "Controles", Color.RED)
	await frames(5)
	var p: Player = m.local_player
	var hud: HUD = m.hud
	for i in 10:
		await physics_frame

	print("reasignar teclado")
	check(InputHints.tag("Clic / F", "X") == "[Clic / F]", "de serie el aviso dice F")
	var sm := SettingsMenu.new()
	hud.add_child(sm)
	sm.tab = 2
	sm.open(m, "", func(): pass)
	await frames(3)
	var cs: ControlsScreen = sm.controls
	check(cs.buttons.size() == Bindings.LIST.size() * 2, "hay casilla de teclado y de mando por acción")
	cs.listen("accion", "teclado")
	await key(KEY_O)
	check(cs.waiting.is_empty() and Bindings.codes("accion", "teclado") == [KEY_O], "la tecla pulsada queda asignada")
	check(cs.buttons["accion:teclado"].text == "O", "la casilla la muestra")
	await key(KEY_F, true)
	var old_on := Input.is_action_pressed("accion")
	await key(KEY_F, false)
	await key(KEY_O, true)
	check(not old_on and Input.is_action_pressed("accion"), "cambia de verdad: O usa y F ya no")
	await key(KEY_O, false)
	check(InputHints.tag("Clic / F", "X") == "[Clic / O]" and InputHints.tag("F", "X") == "[O]", "los avisos muestran la tecla nueva")

	print("conflictos")
	cs.listen("comer", "teclado")
	await key(KEY_O)
	check(Bindings.codes("comer", "teclado") == [KEY_G] and Bindings.codes("accion", "teclado") == [KEY_O], "una tecla ocupada no se pisa sin preguntar")
	check(sm.get_children().any(func(c): return c.has_meta("close")), "se pregunta si intercambiar")
	sm.dismiss_confirm()
	await frames(2)
	check(Bindings.codes("comer", "teclado") == [KEY_G], "al decir que no, nada cambia")
	cs.listen("comer", "teclado")
	await key(KEY_O)
	for b in sm.find_children("*", "Button", true, false):
		if b.text == "Sí" and not b.is_queued_for_deletion():
			b.pressed.emit()
	await frames(2)
	check(Bindings.codes("comer", "teclado") == [KEY_O] and Bindings.codes("accion", "teclado") == [KEY_G], "al decir que sí, se intercambian")
	cs.listen("comer", "teclado")
	await key(KEY_B)
	check(Bindings.codes("comer", "teclado") == [KEY_O] and "reservado" in cs.status.text, "una tecla fija se rechaza y se dice por qué")
	cs.listen("comer", "teclado")
	await key(KEY_ESCAPE)
	check(cs.waiting.is_empty() and Bindings.codes("comer", "teclado") == [KEY_O], "Esc cancela la espera")
	check(not hud.pause_box.visible, "la pulsación capturada no llega al juego")

	print("reasignar mando")
	InputHints.gamepad = true
	cs.listen("saltar", "mando")
	await pad(JOY_BUTTON_PADDLE1)
	check(Bindings.codes("saltar", "mando") == [JOY_BUTTON_PADDLE1], "el botón pulsado queda asignado")
	var y0 := p.py
	var top := y0
	sm.visible = false
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_PADDLE1
	ev.pressed = true
	await send(ev)
	for i in 12:
		await physics_frame
		top = maxf(top, p.py)
	ev = ev.duplicate()
	ev.pressed = false
	await send(ev)
	sm.visible = true
	check(top > y0 + 0.3, "el botón nuevo hace saltar (%.2f m)" % (top - y0))
	check(InputHints.tag("Espacio", "A") != "[A]", "el aviso del mando cambia")
	check(InputHints.tag("Esc", "B") == "[B]", "cerrar sigue en B")
	cs.listen("inventario", "mando")
	var trig := InputEventJoypadMotion.new()
	trig.axis = JOY_AXIS_TRIGGER_RIGHT
	trig.axis_value = 1.0
	await send(trig)
	check(Bindings.codes("inventario", "mando") == [JOY_BUTTON_BACK] and "gatillo" in cs.status.text, "un panel no se puede poner en un gatillo")
	trig = trig.duplicate()
	trig.axis_value = 0.0
	await send(trig)

	print("guardado y restaurar")
	Settings.data = Settings.DEFAULTS.duplicate(true)
	Bindings.apply()
	check(Bindings.codes("comer", "teclado") == [KEY_G], "sin ajustes, los de serie")
	Settings.load_file()
	Bindings.apply()
	check(Bindings.codes("comer", "teclado") == [KEY_O] and Bindings.codes("saltar", "mando") == [JOY_BUTTON_PADDLE1], "se guardan y se vuelven a cargar")
	sm._reset()
	await frames(2)
	check(Bindings.codes("comer", "teclado") == [KEY_G] and Bindings.codes("accion", "teclado") == [KEY_F]
		and Bindings.codes("saltar", "mando") == [JOY_BUTTON_A] and InputHints.tag("F", "X") == "[X]", "restablecer devuelve los de serie")
	check(Bindings.codes("mov_adelante", "teclado") == [KEY_W, KEY_UP], "vuelven también las teclas alternativas")
	Settings.load_file()
	check(Settings.data["controles"]["teclado"].is_empty(), "lo restablecido queda guardado")

	print("texto grande y contraste")
	sm.tab = 3
	sm._build()
	var base: int = hud.msg_lbl.get_theme_font_size("font_size")
	sm.set_access("texto", 150)
	check(hud.msg_lbl.get_theme_font_size("font_size") > base and UIKit.theme().default_font_size == 24, "el texto crece")
	sm.set_access("contraste", true)
	check(UIKit.box("p_oscuro", 2, 12) is StyleBoxFlat and UIKit.box("p_oscuro", 2, 12).bg_color == Color.BLACK, "marcos lisos de alto contraste")
	var l := UIKit.label(hud, "x", 0, 0, 14, UIKit.MUTED)
	check(l.get_theme_color("font_color") == Color.BLACK, "texto apagado pasa a negro")
	l.queue_free()
	Settings.data = Settings.DEFAULTS.duplicate(true)
	Settings.load_file()
	check(Settings.data["accesibilidad"]["texto"] == 150 and Settings.data["accesibilidad"]["contraste"], "las opciones se guardan")

	print("rayos sin destellos")
	var fire: Fuego = m.world.fire
	for off in [false, true]:
		Settings.data["accesibilidad"]["sin_destellos"] = off
		fire._draw_bolt(Vector2(p.px, p.pz))
		check((fire._flash.color.a == 0.0) == off, "fogonazo del rayo %s" % ("apagado" if off else "encendido"))
	var parts: Node = load("res://scripts/weather/particulas.gd").new()      # sin pantalla el juego no las crea
	parts.world = m.world
	m.world.add_child(parts)
	parts.lightning()
	parts._update_flash({"state": "despejado"}, 0.01)
	check(parts._flash.color.a == 0.0, "tampoco destella el cielo")
	Settings.data["accesibilidad"]["sin_destellos"] = false
	parts.lightning()
	parts._update_flash({"state": "despejado"}, 0.01)
	check(parts._flash.color.a > 0.0, "y sin la opción sí destella")
	parts.queue_free()

	print("subtítulos")
	var son: Node = root.get_node("Sonido")
	hud.subtitles.lines.clear()
	son.play("campana_alarma")
	check(hud.subtitles.lines.is_empty(), "apagados no salen")
	sm.set_access("subtitulos", true)
	son.play("campana_alarma")
	son.play("ui_click")
	check(hud.subtitles.lines.size() == 1 and hud.subtitles.lines[0][0] == "Campana de alarma", "salen solo los importantes")
	son.hay_oyente = true
	son.oyente = Vector2(p.px, p.pz)
	son.cam_yaw = 0.0
	son.play("lobo_aviso", son.oyente + Vector2(-10, 0))
	check(hud.subtitles.lines.back()[0].begins_with("← "), "indican de qué lado")

	print("ayuda de apuntado")
	var t := Blanco.new()
	m.world.add_child(t)
	t.add_to_group(CombatNet.TARGETS)
	t.pos = Vector2(p.px, p.pz) + Vector2(sin(0.6), cos(0.6)) * 1.2
	p.facing = 0.0
	p._aim_assist()
	check(p.facing == 0.0, "apagada no corrige")
	sm.set_access("ayuda_apuntado", true)
	p._aim_assist()
	check(absf(p.facing - 0.6) < 0.01, "encendida mira al enemigo (%.2f)" % p.facing)
	p.facing = PI
	p._aim_assist()
	check(p.facing == PI, "no se da la vuelta hacia lo que está detrás")
	t.queue_free()

	print("avisos fuera del centro")
	sm.queue_free()
	await frames(3)
	m.ui.close_all()
	hud.push_message("Aviso de prueba con un texto bastante largo para comprobar su sitio")
	hud.info_lbl.text = "[F] Recoger\n[U] desmontar"
	root.size = Vector2i(1280, 720)
	hud.apply_scale()
	await frames(3)
	var mid := Rect2(hud.size * 0.3, hud.size * 0.4)
	check(not mid.intersects(Rect2(hud.msg_lbl.position, hud.msg_lbl.get_minimum_size())), "mensajes fuera del centro")
	check(not mid.intersects(Rect2(hud.subtitles.position, hud.subtitles.size)), "subtítulos fuera del centro")
	check(hud.info_lbl.position.y > hud.size.y * 0.7, "aviso de cercanía abajo")

	DirAccess.remove_absolute(Settings.path)
	Settings.data = Settings.DEFAULTS.duplicate(true)
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	m.queue_free()
	await frames(3)
	quit(fails)
