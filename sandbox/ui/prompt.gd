# © 2026 Byleem Codex.
class_name UIPrompt
extends Control
## Aviso de cercanía en caja oscura: convierte «[F] recoger» en la tecla o el botón dibujado.

var text := "":
	set(v):
		if v != text:
			text = v
			queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _parts(line: String) -> Array:
	var res: Array = []
	var rest := line
	while rest != "":
		var a := rest.find("[")
		var b := rest.find("]", a + 1)
		if a < 0 or b < 0:
			res.append(["t", rest.strip_edges()])
			break
		if a > 0 and rest.left(a).strip_edges() != "":
			res.append(["t", rest.left(a).strip_edges()])
		var tag := rest.substr(a + 1, b - a - 1)
		res.append(["gp" if InputHints.gamepad and (tag in UIKit.PAD_NAMES or tag == "L3" or tag.begins_with("D-pad") or tag.begins_with("Cruceta")) else "k", tag])
		rest = rest.substr(b + 1)
	return res

func _draw() -> void:
	if text == "":
		return
	var lines := text.split("\n")
	var widths: Array = []
	var wmax := 0.0
	for i in lines.size():
		var w := UIKit.draw_parts(self, _parts(lines[i]), 0, 0, 18 if i == 0 else 14, UIKit.LIGHT, false)
		widths.append(w)
		wmax = maxf(wmax, w)
	var box := Rect2(roundf((size.x - wmax) / 2.0) - 22, 0, wmax + 44, 30 + lines.size() * 26)
	# con texto grande crece hacia arriba: el borde de abajo no se mueve
	var f := minf(Settings.text_scale(), size.x / box.size.x)
	draw_set_transform(Vector2(size.x / 2.0 * (1.0 - f), box.size.y * (1.0 - f)), 0.0, Vector2(f, f))
	draw_style_box(UIKit.box("p_oscuro", 2, 12), box)
	for i in lines.size():
		UIKit.draw_parts(self, _parts(lines[i]), roundf((size.x - widths[i]) / 2.0), 17 + i * 26, 18 if i == 0 else 14, UIKit.LIGHT)
