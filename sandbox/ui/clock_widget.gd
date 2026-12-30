# © 2026 Byleem Codex.
extends Control
## Reloj junto al minimapa: sol o luna, hora y día. Lo crea Lights (scripts/light.gd); se coloca solo a la izquierda del mapa.

const SIZE := Vector2(124, 52)
const SUN := [
	"....o....",
	".o..o..o.",
	"..o...o..",
	"...ooo...",
	"oo.ooo.oo",
	"...ooo...",
	"..o...o..",
	".o..o..o.",
	"....o....",
]
const MOON := [
	"...ooo...",
	".ooo.....",
	".oo......",
	"ooo......",
	"ooo......",
	"oooo.....",
	".oooo..o.",
	".ooooooo.",
	"...oooo..",
]

var world: World
var minimap: Control
var _shown := ""

func _init() -> void:
	name = "ClockWidget"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE

static func time_text(h: float) -> String:
	var mins := int(h * 60.0) % 1440
	return "%02d:%02d" % [mins / 60, mins % 60]

func _process(_d: float) -> void:
	if world == null or minimap == null:
		return
	visible = world.started and minimap.visible
	# el marco del mapa sobresale 7 px
	position = minimap.position + Vector2(-SIZE.x - 15.0, -7.0)
	var t := "%s|%d|%s" % [time_text(world.hora), world.clock.day(), Clock.is_dusk(world.hora)]
	if t != _shown:
		_shown = t
		queue_redraw()

func _draw() -> void:
	if world == null:
		return
	var h := world.hora
	var night := Clock.is_night(h)
	var dusk := Clock.is_dusk(h)
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("8b5830"))
	draw_rect(Rect2(Vector2(3, 3), SIZE - Vector2(6, 6)), Color("3a2416"))
	draw_rect(Rect2(8, 9, 34, 34), Color("1c2546") if night else (Color("8a3f24") if dusk else Color("3c7cc4")))
	var icon: Array = MOON if night else SUN
	var col := Color("dfe8ff") if night else (Color("ffac4a") if dusk else UIKit.GOLD)
	for y in icon.size():
		for x in icon[y].length():
			if icon[y][x] == "o":
				draw_rect(Rect2(11.5 + x * 3, 12.5 + y * 3, 3, 3), col)
	var f := UIKit.font()
	draw_string(f, Vector2(50, 26), time_text(h), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UIKit.CREAM)
	draw_string(f, Vector2(50, 43), "Día %d" % world.clock.day(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("ffac4a") if dusk else UIKit.LIGHT)
