# © 2026 Byleem Codex.
class_name UIHints
extends Control
## Fila de ayudas al pie: [[tecla, botón, texto], ...]. Cambia sola entre teclado y mando.

var items: Array = []
var _pad := false

static func make(parent: Node, list: Array, y: float = 690.0, width: float = 1280.0) -> UIHints:
	var h := UIHints.new()
	h.items = list
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	UIKit.at(h, 0, y, width, 26)
	return h

func _process(_d: float) -> void:
	if _pad != InputHints.gamepad:
		_pad = InputHints.gamepad
		queue_redraw()

func _groups() -> Array:
	var res: Array = []
	for it in items:
		var parts: Array = []
		for k in String(it[1] if InputHints.gamepad else it[0]).split(" ", false):
			parts.append(["gp" if InputHints.gamepad else "k", k.replace("_", " ")])
		if parts.is_empty():
			continue
		parts.append(["t", it[2]])
		res.append(parts)
	return res

func _draw() -> void:
	var groups := _groups()
	var total := -22.0
	for g in groups:
		total += UIKit.draw_parts(self, g, 0, 0, 14, Color.WHITE, false) + 22.0
	var f := minf(Settings.text_scale(), size.x / maxf(total, 1.0))
	draw_set_transform(Vector2(size.x / 2.0 * (1.0 - f), 26.0 * (1.0 - f) / 2.0), 0.0, Vector2(f, f))
	var x := roundf((size.x - total) / 2.0)
	for g in groups:
		x += UIKit.draw_parts(self, g, x, 0) + 22.0
