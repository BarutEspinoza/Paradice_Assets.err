# © 2026 Byleem Codex.
extends Control
## Termómetro bajo el reloj: temperatura sentida y, si se lleva, la ropa de abrigo (clic para quitársela).

const SIZE := Vector2(124, 40)
const COLORS := {"helado": Color("8fd8ff"), "frio": Color("b8d8f0"), "normal": Color("9ad06a"), "calor": Color("ff8a3a")}
const WORDS := {"helado": "Helado", "frio": "Frío", "normal": "Bien", "calor": "Calor"}

const ClockWidget := preload("res://ui/clock_widget.gd")

var temp: Temperatura
var _shown := ""

func _init() -> void:
	name = "TempWidget"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP

func _process(_d: float) -> void:
	var world: World = temp.world if temp != null else null
	var main: Node = world.get_parent() if world != null else null
	var hud: Variant = main.get("hud") if main != null else null
	visible = world != null and world.started and hud != null and hud.visible and hud.minimap.visible
	if not visible:
		return
	# a la izquierda del minimapa, debajo del reloj
	position = hud.minimap.position + Vector2(-SIZE.x - 15.0, -7.0 + ClockWidget.SIZE.y + 4.0)
	var t := "%d|%s|%s" % [roundi(temp.felt), temp.band, temp.coat()]
	if t != _shown:
		_shown = t
		tooltip_text = "Clic: quitarse la ropa de abrigo" if temp.coat() != "" else "Temperatura que sientes"
		queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if temp.coat() != "":
			temp.world.eco.ask("srv_wear", [-1])

func _draw() -> void:
	if temp == null or temp.world == null:
		return
	var col: Color = COLORS[temp.band]
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("8b5830"))
	draw_rect(Rect2(Vector2(3, 3), SIZE - Vector2(6, 6)), Color("3a2416"))
	# termómetro: el mercurio sube de -15 a 40 grados
	draw_rect(Rect2(12, 7, 8, 22), UIKit.CREAM)
	draw_circle(Vector2(16, 30), 6.0, col)
	var fill := clampf((temp.felt + 15.0) / 55.0, 0.0, 1.0) * 20.0
	draw_rect(Rect2(14, 28.0 - fill, 4, fill), col)
	var f := UIKit.font()
	draw_string(f, Vector2(28, 26), "%d°" % roundi(temp.felt), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
	draw_string(f, Vector2(66, 25), WORDS[temp.band], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIKit.LIGHT)
	if temp.coat() != "":
		draw_texture_rect(ItemIcons.icon(temp.coat()), Rect2(SIZE.x - 22, 2, 18, 18), false)
