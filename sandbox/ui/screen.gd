# © 2026 Byleem Codex.
class_name UIScreen
extends Control
## Pantalla de lienzo 1280×720 centrada en la ventana, con fondo, atenuado y foco por defecto.

var first: Control                 # recibe el foco al abrirse
var canvas: Control

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIKit.theme()

## `bg` = nombre de imagen de ui/art ("" = se ve la partida); `dim` = opacidad del atenuado.
func backdrop(bg: String, dim: float) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if bg != "":
		var t := UIKit.picture(self, UIKit.art(bg), 0, 0, 0, 0)
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if dim > 0.0:
		UIKit.full(self, Color(0.055, 0.04, 0.03, dim)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.size = UIKit.BASE
	_center()
	if not resized.is_connected(_center):
		resized.connect(_center)

func _center() -> void:
	if canvas != null:
		# con escalas grandes los paneles se encogen lo justo para caber
		var k := minf(1.0, minf(size.x / UIKit.BASE.x, size.y / UIKit.BASE.y))
		canvas.scale = Vector2(k, k)
		canvas.position = ((size - UIKit.BASE * k) / 2.0).round()

func focus_first() -> void:
	if first != null and is_instance_valid(first) and first.is_visible_in_tree():
		first.grab_focus()

## Vuelve a construirse conservando el elemento enfocado.
func clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	first = null

## Pregunta de sí o no por encima de la pantalla.
func confirm(text: String, yes: Callable, seconds: float = 0.0, no: Callable = Callable()) -> Control:
	var veil := UIKit.full(self, Color(0, 0, 0, 0.55))
	var p := UIKit.panel(veil, 0, 0, 460, 180)
	p.position = ((size - p.size) / 2.0).round()
	UIKit.label(p, text, 30, 34, 18, UIKit.INK, 400, HORIZONTAL_ALIGNMENT_CENTER)
	var close := func(ok: bool):
		if not is_instance_valid(veil) or veil.is_queued_for_deletion():
			return
		remove_child(veil)
		veil.queue_free()
		if ok:
			yes.call()
		elif no.is_valid():
			no.call()
		focus_first.call_deferred()
	var b_no := UIKit.button(p, "No", 60, 116, 150, 40, func(): close.call(false))
	UIKit.button(p, "Sí", 250, 116, 150, 40, func(): close.call(true), "verde")
	veil.set_meta("close", close)
	b_no.grab_focus.call_deferred()
	if seconds > 0.0:
		get_tree().create_timer(seconds).timeout.connect(func(): close.call(false))
	return veil

## Cierra la pregunta abierta, si la hay.
func dismiss_confirm() -> bool:
	for c in get_children():
		if c.has_meta("close") and not c.is_queued_for_deletion():
			c.get_meta("close").call(false)
			return true
	return false
