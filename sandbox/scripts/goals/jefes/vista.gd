# © 2026 Byleem Codex.
extends CanvasLayer
## Barra del jefe arriba de la pantalla (nombre, vida, marcas de las 3 fases y aviso del ataque). Bajo tierra,
## además, repinta al jefe sobre la oscuridad para que se le vea (ojos y silueta) sin encender la cueva.

var bosses: Node
var _box: Control

func _ready() -> void:
	layer = 0      # sobre la oscuridad (-3), bajo la interfaz (1)
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_box.draw.connect(_draw_bar)
	add_child(_box)

func _process(_d: float) -> void:
	_box.queue_redraw()

## El jefe del que se enseña la barra al jugador de este equipo, o null.
func shown() -> Node3D:
	var w: World = bosses.world
	if w == null or not w.started or w.players_root == null:
		return null
	var p := w.players_root.get_node_or_null(str(multiplayer.get_unique_id())) as Player
	if p == null:
		return null
	for id in bosses.live:
		var b = bosses.live[id]
		if b.state in b.FIGHTING and Vector2(p.px, p.pz).distance_to(b.pos) <= bosses.cfg("arena_m") + 4.0:
			return b
	return null

func _draw_in_dark() -> void:
	var w: World = bosses.world
	var cam := get_viewport().get_camera_3d()
	if w == null or not w.started or cam == null:
		return
	var ppm := get_viewport().get_visible_rect().size.y / cam.size
	for id in bosses.live:
		var b = bosses.live[id]
		var plane := w.wg.plane_of(b.pos.x, b.pos.y)
		if plane < 1 or plane > 4 or w.wg.plane_of(w.focus_x, w.focus_z) != plane:
			continue
		var spr: Sprite3D = b.actor.spr
		var k := spr.pixel_size * ppm
		var region := spr.region_rect
		var at := cam.unproject_position(b.actor.global_position) + Vector2(spr.offset.x - region.size.x / 2.0, -spr.offset.y - region.size.y / 2.0) * k
		var tint := spr.modulate * Color(0.62, 0.6, 0.75, 0.85)
		_box.draw_texture_rect_region(spr.texture, Rect2(at, region.size * k), region, tint)

func _draw_bar() -> void:
	_draw_in_dark()
	var b := shown()
	if b == null:
		return
	var font := UIKit.font()
	var width := minf(460.0, _box.size.x - 40.0)
	var at := Vector2((_box.size.x - width) / 2.0, 62.0)
	var title: String = "%s · fase %d de 3" % [bosses.info(b.id)["nombre"], b.phase]
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var top := Vector2((_box.size.x - tw) / 2.0, at.y - 8.0)
	_box.draw_string_outline(font, top, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color.BLACK)
	_box.draw_string(font, top, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	_box.draw_rect(Rect2(at - Vector2(3, 3), Vector2(width + 6, 20)), Color("3a2416"))
	_box.draw_rect(Rect2(at, Vector2(width, 14)), Color(0.08, 0.06, 0.06))
	_box.draw_rect(Rect2(at, Vector2(width * clampf(b.hp / b.max_hp, 0.0, 1.0), 14)), Color(0.86, 0.2, 0.16))
	for k in [1.0, 2.0]:
		_box.draw_rect(Rect2(at + Vector2(width * k / 3.0 - 1.5, -3), Vector2(3, 20)), Color("f4d98a"))
	var warn := ""
	if b.state == "aviso":
		warn = "¡%s!" % bosses.info(b.id)["ataques"][b.attack]["texto"]
	elif b.state == "cambio":
		warn = "¡Cambia de fase!"
	if warn != "":
		var ww := font.get_string_size(warn, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var low := Vector2((_box.size.x - ww) / 2.0, at.y + 40.0)
		_box.draw_string_outline(font, low, warn, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color.BLACK)
		_box.draw_string(font, low, warn, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffb03a"))
