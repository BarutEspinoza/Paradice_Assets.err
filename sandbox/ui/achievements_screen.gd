# © 2026 Byleem Codex.
class_name AchievementsScreen
extends UIScreen
## Logros del jugador de este equipo (desde la pausa): conseguidos en color con su trofeo, los demás apagados.

func open(world: World, back: Callable) -> void:
	clear()
	backdrop("", 0.55)
	var got: Dictionary = world.achievements.mine
	var p := UIKit.panel(canvas, 190, 56, 900, 620, "Logros · %d de %d" % [got.size(), Logros.data.size()])
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	UIKit.at(scroll, 24, 42, 852, 512)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	for a in Logros.data:
		var on := got.has(a["id"])
		var row := Button.new()      # con foco: se recorre con el mando
		row.name = a["id"]
		row.custom_minimum_size = Vector2(412, 52)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.icon = trophy(on)
		row.text = "%s\n%s" % [a["nombre"], a["desc"]]
		row.add_theme_font_size_override("font_size", 13)
		row.modulate = Color.WHITE if on else Color(1, 1, 1, 0.55)
		row.set_meta("done", on)
		grid.add_child(row)
	first = UIKit.button(p, "Volver", 350, 566, 200, 38, back)
	focus_first.call_deferred()

static var _cups: Dictionary = {}

## Trofeo dibujado: dorado si está conseguido, gris si no.
static func trophy(on: bool) -> Texture2D:
	if not _cups.has(on):
		var c := Color("e6b92c") if on else Color("7a756c")
		var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
		for r in [[4, 1, 8, 6], [5, 7, 6, 2], [7, 9, 2, 3], [4, 12, 8, 3], [1, 2, 3, 1], [1, 3, 1, 3], [2, 5, 2, 1],
				[12, 2, 3, 1], [14, 3, 1, 3], [12, 5, 2, 1]]:
			img.fill_rect(Rect2i(r[0], r[1], r[2], r[3]), c)
		img.fill_rect(Rect2i(5, 2, 2, 4), c.lightened(0.4))
		img.resize(32, 32, Image.INTERPOLATE_NEAREST)
		_cups[on] = ImageTexture.create_from_image(img)
	return _cups[on]
