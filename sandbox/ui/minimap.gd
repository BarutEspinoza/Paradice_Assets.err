# © 2026 Byleem Codex.
class_name UIMinimap
extends Control
## Minimapa 148×148 (norte arriba, 4 m por punto). Se calcula por filas para no dar tirones.

const N := 37
const M := 4.0

var main: Node
var _img := Image.create(N, N, false, Image.FORMAT_RGBA8)
var _tex: ImageTexture
var _row := 0
var _center := Vector2i.ZERO
var _shown := Vector2i.ZERO

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _color(wg: WorldGen, x: int, z: int) -> Color:
	if wg.tile_is_water(x + 0.5, z + 0.5):
		return Color("3c7cc4")
	var lv := wg.level(x, z)
	var shade := clampf(0.92 + 0.05 * (lv - 1), 0.8, 1.2)
	var art := ""
	if wg.gen >= 2:
		art = wg.biome_ids[wg.art_of(wg.sample2(x, z))]
	else:
		art = wg.biome_ids[wg.biome_index(x, z)]
	var c: Color = {"nieve": Color("dde8ee"), "playa": Color("c9ab72")}.get(art, Color("3f7a34"))
	var p := wg.prop_at(x, z) if wg.has_method("prop_at") else {}
	if not p.is_empty() and p.get("kind", "") == "tree":
		c = c.darkened(0.3)
	return Color(c.r * shade, c.g * shade, c.b * shade)

func _process(_d: float) -> void:
	if main == null or main.local_player == null or not main.world.started or not is_visible_in_tree():
		return
	var wg: WorldGen = main.world.wg
	var lp: Player = main.local_player
	if _row == 0:
		_center = Vector2i(floori(lp.px), floori(lp.pz))
	for k in 3:
		for i in N:
			_img.set_pixel(i, _row, _color(wg, _center.x + int((i - N / 2) * M), _center.y + int((_row - N / 2) * M)))
		_row += 1
		if _row >= N:
			_row = 0
			_shown = _center
			if _tex == null:
				_tex = ImageTexture.create_from_image(_img)
			else:
				_tex.update(_img)
			break
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-7, -7, 162, 162), Color("8b5830"))
	draw_rect(Rect2(-4, -4, 156, 156), Color("3a2416"))
	if _tex != null:
		draw_texture_rect(_tex, Rect2(0, 0, 148, 148), false)
	if main == null or main.local_player == null:
		return
	var lp: Player = main.local_player
	draw_rect(Rect2(68, 68, 12, 12), Color.BLACK)
	draw_rect(Rect2(70, 70, 8, 8), Color.WHITE)
	for p in main.players.get_children():
		if p != lp:
			var at := Vector2(74, 74) + Vector2(p.px - lp.px, p.pz - lp.pz) / M * 4.0
			if Rect2(4, 4, 140, 140).has_point(at):
				draw_rect(Rect2(at - Vector2(6, 6), Vector2(12, 12)), Color.BLACK)
				draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), Color("4ab0ff"))
	var dir: String = ["N", "NO", "O", "SO", "S", "SE", "E", "NE"][posmod(roundi(main.cam_yaw / (PI / 4.0)), 8)]
	var f := UIKit.font()
	var t := "X %d · Z %d · %s" % [roundi(lp.px), roundi(lp.pz), dir]
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string_outline(f, Vector2(74 - w / 2, 168), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
	draw_string(f, Vector2(74 - w / 2, 168), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
