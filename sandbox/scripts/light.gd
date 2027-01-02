# © 2026 Byleem Codex.
class_name Lights
extends Node
## Luz y oscuridad (hijo de World). Contrato: is_lit(pos) = ¿hay una luz colocada que alcance esa posición (x, z)?
## La consulta sale de los diffs (no de los chunks dibujados) y funciona sin pantalla. Con pantalla, además
## oscurece el mundo según la hora (capa bajo la interfaz) y pone el reloj junto al minimapa. Ajustes: data/luz.json.

const CONFIG := "res://data/luz.json"
const CELL := 8.0              # lado de cada celda del índice, en metros
const MAX_ON_SCREEN := 64      # halos dibujados a la vez (los más cercanos al centro)
const ClockWidget := preload("res://ui/clock_widget.gd")
## Rótulos y barras que la oscuridad no debe apagar: la cámara no los pinta y se dibujan aquí, en 2D.
const OVERLAY := "sobre_la_noche"
const OVERLAY_LAYER := 1 << 19
const SHADER := """
shader_type canvas_item;
render_mode blend_mul, unshaded;

uniform vec3 ambient;
uniform vec3 core_color;
uniform vec3 edge_color;
uniform float core = 0.35;
uniform float squash = 0.7;
uniform int count = 0;
uniform vec4 lights[64];       // x, y, radio (píxeles)

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float dark = 1.0;
	for (int i = 0; i < count; i++) {
		vec2 d = at - lights[i].xy;
		d.y /= squash;
		dark *= smoothstep(core, 1.0, length(d) / lights[i].z);
	}
	float l = 1.0 - dark;
	vec3 warm = max(ambient, mix(edge_color, core_color, l));
	COLOR = vec4(mix(ambient, warm, l), 1.0);
}
"""

var world: World
var cfg: Dictionary = {}

var _cells: Dictionary = {}    # Vector2i -> PackedVector3Array (x, z, radio²)
var _list: Array = []          # [x, z, tipo, altura del suelo o NAN]
var _src: Dictionary = {}      # los diffs con los que se hizo el índice
var _gen := -1
var _dirty := true
var _t := 0.0
var _layer: CanvasLayer
var _rect: ColorRect
var _mat: ShaderMaterial
var _clock_ui: Control
var _tags: Control

func _init() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	if data is Dictionary:
		cfg = data
	else:
		push_error("No se pudo leer " + CONFIG)

func _ready() -> void:
	if world != null:
		world.buildings_changed.connect(func(): _dirty = true)

# ------------------------------------------------------------------ consulta (servidor y clientes)
func radius_of(type: String) -> float:
	return float(cfg.get("luces", {}).get(type, {}).get("radio", 0.0))

func is_lit(pos: Vector2) -> bool:
	if world == null or not world.started:
		return false
	_sync()
	var bucket: Variant = _cells.get(Vector2i(floori(pos.x / CELL), floori(pos.y / CELL)))
	if bucket == null:
		return false
	for l in bucket:
		var dx: float = pos.x - l.x
		var dz: float = pos.y - l.y
		if dx * dx + dz * dz <= l.z:
			return true
	return false

## Rehace el índice solo si cambió algún edificio o se cargó otro mundo.
func _sync() -> void:
	if not _dirty and _gen == world._gen_id and is_same(_src, world.diffs):
		return
	_dirty = false
	_gen = world._gen_id
	_src = world.diffs
	_cells.clear()
	_list.clear()
	for cc in _src:
		var bld: Dictionary = _src[cc].get("bld", {})
		for t in bld:
			var type: String = bld[t]["type"]
			var r := radius_of(type)
			if r <= 0.0:
				continue
			var x: float = t.x + 0.5
			var z: float = t.y + 0.5
			_list.append([x, z, type, NAN])
			for cz in range(floori((z - r) / CELL), floori((z + r) / CELL) + 1):
				for cx in range(floori((x - r) / CELL), floori((x + r) / CELL) + 1):
					var key := Vector2i(cx, cz)
					var bucket: PackedVector3Array = _cells.get(key, PackedVector3Array())
					bucket.append(Vector3(x, z, r * r))
					_cells[key] = bucket

## Luces colocadas a menos de `r` metros, las más cercanas primero: [x, z, radio, altura] (para el halo).
func sources_near(pos: Vector2, r: float) -> Array:
	if world == null or not world.started:
		return []
	_sync()
	var res: Array = []
	for l in _list:
		if Vector2(l[0], l[1]).distance_squared_to(pos) <= r * r:
			var spec: Dictionary = cfg["luces"][l[2]]
			res.append([l[0], l[1], float(spec["radio"]), float(spec.get("altura", 0.8))])
	res.sort_custom(func(a, b): return Vector2(a[0], a[1]).distance_squared_to(pos) < Vector2(b[0], b[1]).distance_squared_to(pos))
	return res

# ------------------------------------------------------------------ cielo
static func _col(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]))

## Color que multiplica la pantalla a la hora h (0..24), interpolado entre las marcas de "cielo".
func sky_color(h: float) -> Color:
	var keys: Array = cfg.get("cielo", [])
	if keys.is_empty():
		return Color.WHITE
	var prev: Array = keys[-1]
	var from := float(prev[0]) - 24.0
	for k in keys:
		var to := float(k[0])
		if h < to:
			return _col(prev[1]).lerp(_col(k[1]), clampf((h - from) / maxf(to - from, 0.001), 0.0, 1.0))
		prev = k
		from = to
	var first: Array = keys[0]
	return _col(prev[1]).lerp(_col(first[1]), clampf((h - from) / maxf(float(first[0]) + 24.0 - from, 0.001), 0.0, 1.0))

## Luz de ambiente en un punto: el cielo en la superficie, fija bajo tierra y atenuada en el fondo del mar.
func ambient_at(x: float, z: float, h: float) -> Color:
	var plane := 0 if world.wg == null else world.wg.plane_of(x, z)
	if plane == 0:
		return sky_color(h)
	var tint := _col(cfg.get("capas", {}).get(str(plane), [0.1, 0.1, 0.12]))
	return sky_color(h) * tint if plane >= 5 and plane <= 7 else tint

# ------------------------------------------------------------------ rótulos sobre la noche
## Marca un Label3D o un Sprite3D para dibujarlo por encima de la oscuridad (y por debajo de los menús).
static func above_night(node: VisualInstance3D) -> void:
	node.add_to_group(OVERLAY)
	node.layers = OVERLAY_LAYER

func _draw_tags() -> void:
	var cam := get_viewport().get_camera_3d()
	if world == null or not world.started or cam == null:
		return
	var ppm := get_viewport().get_visible_rect().size.y / cam.size
	var font := ThemeDB.fallback_font
	for n in get_tree().get_nodes_in_group(OVERLAY):
		if not n.is_visible_in_tree() or not world.is_ancestor_of(n) and not world.players_root.is_ancestor_of(n):
			continue
		var at := cam.unproject_position(n.global_position)
		if n is Label3D:
			var k: float = n.pixel_size * ppm
			var px := maxi(1, roundi(n.font_size * k))
			var width := font.get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var pos := (at + Vector2(-width / 2.0, (font.get_ascent(px) - font.get_descent(px)) / 2.0)).round()
			_tags.draw_string_outline(font, pos, n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(n.outline_size * k), n.outline_modulate)
			_tags.draw_string(font, pos, n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, n.modulate)
		elif n is Sprite3D and n.texture != null:
			var size: Vector2 = n.texture.get_size() * n.pixel_size * ppm
			_tags.draw_texture_rect(n.texture, Rect2((at - size / 2.0).round(), size.round()), false, n.modulate)

# ------------------------------------------------------------------ pantalla
func _has_screen() -> bool:
	var main := world.get_parent() if world != null else null
	return main != null and main.get("render_enabled") == true

func _build_screen() -> void:
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	var halo: Dictionary = cfg.get("halo", {})
	_mat.set_shader_parameter("core", float(halo.get("nucleo", 0.35)))
	var core_c := _col(halo.get("color_centro", [1, 1, 1]))
	var edge_c := _col(halo.get("color_borde", [1, 1, 1]))
	_mat.set_shader_parameter("core_color", Vector3(core_c.r, core_c.g, core_c.b))
	_mat.set_shader_parameter("edge_color", Vector3(edge_c.r, edge_c.g, edge_c.b))
	_layer = CanvasLayer.new()
	_layer.layer = -3            # sobre el mundo 3D y el velo del tiempo, bajo partículas (-2), rótulos (0) e interfaz (1)
	add_child(_layer)
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	_layer.add_child(_rect)
	var top := CanvasLayer.new()
	top.layer = 0
	add_child(top)
	_tags = Control.new()
	_tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tags.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tags.draw.connect(_draw_tags)
	top.add_child(_tags)

## El reloj cuelga de los widgets del HUD: así se escala y se oculta con ellos.
func _build_clock() -> void:
	var hud: Variant = world.get_parent().get("hud")
	if hud == null or hud.widgets == null or hud.minimap == null:
		return
	_clock_ui = ClockWidget.new()
	_clock_ui.world = world
	_clock_ui.minimap = hud.minimap
	hud.widgets.add_child(_clock_ui)

func _process(delta: float) -> void:
	if not _has_screen():
		return
	if _rect == null:
		_build_screen()
	if _clock_ui == null:
		_build_clock()
	var cam := get_viewport().get_camera_3d()
	_tags.queue_redraw()
	if cam != null:
		cam.cull_mask &= ~OVERLAY_LAYER
	if not world.started or cam == null:
		_rect.visible = false
		return
	_t += delta
	var sky := ambient_at(world.focus_x, world.focus_z, world.hora)
	_rect.visible = not sky.is_equal_approx(Color.WHITE)
	if not _rect.visible:
		return
	var view := get_viewport().get_visible_rect().size
	_rect.size = view
	_mat.set_shader_parameter("ambient", Vector3(sky.r, sky.g, sky.b))
	_mat.set_shader_parameter("squash", clampf(cam.global_transform.basis.z.y, 0.2, 1.0))
	var found := _screen_lights(cam, view)
	_mat.set_shader_parameter("count", found.size())
	if not found.is_empty():
		var packed := PackedVector4Array(found)
		packed.resize(MAX_ON_SCREEN)
		_mat.set_shader_parameter("lights", packed)

## Halos que tocan la pantalla: centro y radio en píxeles.
func _screen_lights(cam: Camera3D, view: Vector2) -> Array:
	_sync()
	var res: Array = []
	var ppm := view.y / cam.size          # píxeles por metro (cámara ortográfica)
	var scale := float(cfg.get("halo", {}).get("escala", 1.0))
	var reach := view.length() / ppm * 1.5 + 12.0
	for l in _list:
		if absf(l[0] - world.focus_x) > reach or absf(l[1] - world.focus_z) > reach:
			continue
		var def: Dictionary = cfg["luces"][l[2]]
		if is_nan(l[3]):
			l[3] = world.wg.ground_h(l[0], l[1])
		var at := cam.unproject_position(Vector3(l[0] - world.origin_x, l[3] + float(def.get("altura", 0.5)), l[1] - world.origin_z))
		var phase: float = l[0] * 1.7 + l[1] * 2.3
		var flick := 1.0 + float(def.get("parpadeo", 0.0)) * (sin(_t * 9.0 + phase) * 0.6 + sin(_t * 23.0 + phase * 2.0) * 0.4)
		var r := float(def["radio"]) * scale * ppm * flick
		if at.x < -r or at.y < -r or at.x > view.x + r or at.y > view.y + r:
			continue
		res.append(Vector4(at.x, at.y, r, 0.0))
	# en las capas y en el fondo, algo se ve alrededor de cada jugador (solo a la vista: is_lit no cambia)
	var own := float(cfg.get("halo_jugador", 0.0)) * ppm
	if own > 0.0 and world.players_root != null and world.wg.plane_of(world.focus_x, world.focus_z) != 0:
		for p in world.players_root.get_children():
			if absf(p.px - world.focus_x) <= reach and absf(p.pz - world.focus_z) <= reach:
				var at := cam.unproject_position(Vector3(p.px - world.origin_x, p.py + 0.8, p.pz - world.origin_z))
				res.append(Vector4(at.x, at.y, own, 0.0))
	if res.size() > MAX_ON_SCREEN:
		var mid := view / 2.0
		res.sort_custom(func(a, b): return mid.distance_squared_to(Vector2(a.x, a.y)) < mid.distance_squared_to(Vector2(b.x, b.y)))
		res.resize(MAX_ON_SCREEN)
	return res
