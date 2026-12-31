# © 2026 Byleem Codex.
class_name Veleta
extends Control
## Veleta: hacia dónde sopla cada altura (según se mira la pantalla) y cómo va el globo.

const W := 196.0
const ROW := 34.0

var world: World
var rows: Array = []        # [altura, dirección en pantalla, m/s]
var current := 0
var goal := 0
var info := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_LEFT)
	position = Vector2(12, -80)
	size = Vector2(W, ROW * 4 + 24)
	visible = false

## Se ve a bordo o junto a un globo.
func refresh(p: Player, yaw: float) -> void:
	var air := world.air
	var id := air.craft_of(p.peer_id)
	if id == -1:
		id = air.nearest(Vector2(p.px, p.pz), 8.0)
	visible = id != -1
	if not visible:
		return
	var c: Dictionary = air.craft(id)
	current = c["alt"]
	goal = c["goal"]
	info = "Carbón %d · Tela %d %% · Lastre %d" % [floori(c["fuel"]), roundi(c["tela"]), c["lastre"]]
	rows.clear()
	var right := Vector2(cos(yaw), -sin(yaw))
	var down := Vector2(sin(yaw), cos(yaw))
	for level in [3, 2, 1]:
		var w := air.wind(c["pos"], level, world.game_time)
		rows.append([level, Vector2(w.dot(right), w.dot(down)).normalized(), w.length()])
	queue_redraw()

func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.07, 0.05, 0.78))
	draw_string(font, Vector2(8, 18), "Veleta", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("e8b84a"))
	for i in rows.size():
		var level: int = rows[i][0]
		var y := 24.0 + i * ROW
		var col := Color("ffffff") if level == current else Color(0.66, 0.66, 0.62)
		if level == current:
			draw_rect(Rect2(3, y + 1, W - 6, ROW - 3), Color(1, 1, 1, 0.12))
		var mark := " ◂" if level == goal and goal != current else ""
		draw_string(font, Vector2(8, y + 22), "Altura %d%s" % [level, mark], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
		var mid := Vector2(118, y + ROW / 2)
		var d: Vector2 = rows[i][1]
		var tip := mid + d * 13.0
		draw_line(mid - d * 13.0, tip, col, 3.0)
		draw_colored_polygon(PackedVector2Array([tip + d * 3.0, tip - d * 6.0 + d.orthogonal() * 6.0, tip - d * 6.0 - d.orthogonal() * 6.0]), col)
		draw_string(font, Vector2(140, y + 22), "%.0f m/s" % rows[i][2], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
	draw_string(font, Vector2(8, size.y - 8), info, HORIZONTAL_ALIGNMENT_LEFT, W - 12, 11, Color("e0d8c0"))
