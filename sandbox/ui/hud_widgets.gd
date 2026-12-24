# © 2026 Byleem Codex.
class_name UIPips
extends Range
## Fila de diez corazones o muslos (cada uno vale 10; medio corazón desde 1).

var full_tex := "corazon"
var half_tex := "corazon_medio"
var empty_tex := "corazon_vacio"
var pip := Vector2(27, 24)

func _init() -> void:
	max_value = 100
	step = 0.0
	value = 100
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	value_changed.connect(func(_v): queue_redraw())

func _draw() -> void:
	for i in 10:
		var v := value - i * 10.0
		var r := Rect2(Vector2(i * 28, 0), pip)
		var name := full_tex if v >= 7.5 else (half_tex if v > 0.0 and half_tex != "" else (full_tex if v > 2.5 else empty_tex))
		draw_texture_rect(UIKit.art(name), r, false)
