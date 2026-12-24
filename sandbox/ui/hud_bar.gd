# © 2026 Byleem Codex.
class_name UIBar
extends Range
## Barra de aguante con rayo.

func _init() -> void:
	max_value = 100
	step = 0.0
	value = 100
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	value_changed.connect(func(_v): queue_redraw())

func _draw() -> void:
	draw_texture_rect(UIKit.art("rayo"), Rect2(0, 0, 27, 27), false)
	draw_rect(Rect2(32, 5, 240, 17), Color("241409"))
	draw_rect(Rect2(35, 8, 234, 11), Color("3a2416"))
	var w := 234.0 * value / max_value
	draw_rect(Rect2(35, 8, w, 11), Color("e6b92c"))
	draw_rect(Rect2(35, 8, w, 3), Color("ffe070"))
