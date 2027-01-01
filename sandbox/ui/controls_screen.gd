# © 2026 Byleem Codex.
class_name ControlsScreen
extends Control
## Pestaña «Controles»: se pulsa una casilla y luego la tecla o el botón nuevo. Va dentro del panel de Ajustes.

const WAIT_S := 10.0

signal changed

var menu: SettingsMenu
var waiting: Array = []          # [acción, "teclado"/"mando"] mientras se espera la pulsación
var buttons: Dictionary = {}     # "acción:dispositivo" -> Button
var status: Label
var _scroll: ScrollContainer
var _left := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func open(p_menu: SettingsMenu) -> void:
	menu = p_menu
	size = Vector2(800, 470)
	for d in [["Acción", 30], ["Teclado", 340], ["Mando", 550]]:
		UIKit.label(self, d[0], d[1], 70, 13, UIKit.MUTED)
	_scroll = ScrollContainer.new()
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	UIKit.at(_scroll, 22, 94, 756, 320)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	_scroll.add_child(list)
	var h := maxf(34.0, UIKit.ts(16) + 16.0)
	for r in Bindings.LIST:
		var row := Control.new()
		row.custom_minimum_size = Vector2(730, h)
		list.add_child(row)
		UIKit.label(row, r[1], 8, (h - UIKit.ts(16)) / 2.0 - 3.0, 16)
		for d in [["teclado", 314], ["mando", 524]]:
			var b := UIKit.button(row, Bindings.cell(r[0], d[0]), d[1], 0, 200, h, listen.bind(r[0], d[0]), "", 14)
			buttons["%s:%s" % [r[0], d[0]]] = b
	status = UIKit.label(self, "Fijas: Esc y Start (pausa), B (construir), H (silbar), ratón y sticks.", 22, 424, 13, UIKit.MUTED, 756, HORIZONTAL_ALIGNMENT_CENTER)

func listen(a: String, dev: String) -> void:
	waiting = [a, dev]
	_left = WAIT_S
	var b: Button = buttons["%s:%s" % [a, dev]]
	b.text = "Pulsa…"
	status.text = "%s: pulsa la tecla nueva (Esc cancela)." % Bindings.info(a)[1] if dev == "teclado" \
		else "%s: pulsa el botón o gatillo nuevo (Start cancela)." % Bindings.info(a)[1]

func _stop(msg: String) -> void:
	if waiting.is_empty():
		return
	var key := "%s:%s" % [waiting[0], waiting[1]]
	buttons[key].text = Bindings.cell(waiting[0], waiting[1])
	waiting = []
	status.text = msg

func _process(delta: float) -> void:
	if not waiting.is_empty():
		_left -= delta
		if _left <= 0.0:
			_stop("Sin cambios: no se pulsó nada.")

## Mientras espera, la pulsación no llega ni a la interfaz ni al juego.
func _input(ev: InputEvent) -> void:
	if waiting.is_empty():
		return
	if ev is InputEventMouseMotion:
		return
	InputHints.observe(ev)
	get_viewport().set_input_as_handled()
	if not ev.is_pressed() or ev.is_echo():
		return
	var dev: String = waiting[1]
	if (ev is InputEventKey and ev.physical_keycode == KEY_ESCAPE) or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_START) \
			or (ev is InputEventMouseButton and dev == "teclado"):
		_stop("Sin cambios.")
		return
	var code := -1
	if dev == "teclado" and ev is InputEventKey:
		code = ev.physical_keycode
	elif dev == "mando" and ev is InputEventJoypadButton:
		code = ev.button_index
	elif dev == "mando" and ev is InputEventJoypadMotion and ev.axis >= JOY_AXIS_TRIGGER_LEFT and ev.axis_value > 0.6:
		code = Bindings.TRIGGER + ev.axis
	if code > 0 or (code == 0 and dev == "mando"):
		pick(code)

## La pulsación elegida: se asigna, o se avisa y se pregunta si ya la usa otra acción.
func pick(code: int) -> void:
	var a: String = waiting[0]
	var dev: String = waiting[1]
	var c := Bindings.check(a, dev, code)
	var name := Bindings.key_name(code) if dev == "teclado" else Bindings.pad_name(code)
	if c["error"] != "":
		_stop(c["error"])
		return
	if code in Bindings.codes(a, dev) and Bindings.codes(a, dev).size() == 1:
		_stop("Sin cambios.")
		return
	_stop("")
	if c["choca"] == "":
		_apply(a, dev, code, "%s: ahora %s." % [Bindings.info(a)[1], name])
		return
	var other: String = Bindings.info(c["choca"])[1]
	var old := Bindings.codes(a, dev)
	var new_other := "sin asignar" if old.is_empty() else (Bindings.key_name(old[0]) if dev == "teclado" else Bindings.pad_name(old[0]))
	menu.confirm("%s ya se usa en «%s». ¿Intercambiar? «%s» quedará en %s." % [name, other, other, new_other],
		func(): _apply(a, dev, code, "%s: ahora %s. %s: %s." % [Bindings.info(a)[1], name, other, new_other]))

func _apply(a: String, dev: String, code: int, msg: String) -> void:
	if not Bindings.assign(a, dev, code):
		return
	Settings.save_file()
	for k in buttons:
		var p: PackedStringArray = k.split(":")
		buttons[k].text = Bindings.cell(p[0], p[1])
	status.text = msg
	buttons["%s:%s" % [a, dev]].grab_focus.call_deferred()
	changed.emit()
