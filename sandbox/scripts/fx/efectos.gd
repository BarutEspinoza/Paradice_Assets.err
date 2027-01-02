# © 2026 Byleem Codex.
extends Node3D
## Efectos de imagen sobre el pixel art (solo se ven; no cambian reglas, red ni guardado): hierba instanciada,
## sombras del sol, halo de las luces, rayos y gradación de color. Se apagan en Ajustes > Vídeo.
## El sol no puede iluminar sprites planos: cada sombra es la silueta del sprite tumbada sobre el suelo.

const LIFT := 0.45             # hacia la cámara: tapa la hierba sin moverse en pantalla (cámara ortográfica)
const CELL := 8                # la hierba va por celdas de 8 x 8 m, cada una con su propia malla
const BUDGET_USEC := 3000      # lo máximo que se gasta por fotograma en hacer hierba
const SLICES := 4              # las sombras quietas se revisan una de cada 4 veces
const MAX_RADIUS := 34.0
const WEATHER_SUN := {"despejado": 1.0, "nublado": 0.35, "lluvia": 0.2, "tormenta": 0.12, "niebla": 0.15, "nieve": 0.25, "ventisca": 0.1}
const WEATHER_RAYS := {"despejado": 1.0, "nublado": 0.3}
const SEASON_GRASS := [Color(1, 1, 1), Color(1.08, 1.02, 0.86), Color(1.35, 0.92, 0.55), Color(0.86, 0.9, 0.82)]

var main: Node
var active := false
var sun := 0.0                 # 0..1: fuerza del sol ahora mismo
var rays := 0.0
var sun_dir := Vector3(1, 0, 0.35)

var _grass: Node3D             # contiene una MultiMeshInstance3D por celda
var _cells: Dictionary = {}    # Vector2i -> {node, spots, dirty}
var _queue: Array = []         # celdas por rehacer, las cercanas primero
var _work: Dictionary = {}     # celda a medias: {key, i, spots, data}
var _tiles: Dictionary = {}    # Vector2i -> [spots, data]: la hierba de cada casilla (no cambia)
var _terrain: Dictionary = {}  # Vector2i -> bool: ¿ese terreno lleva hierba?
var _wg: WorldGen
var _grass_mat: ShaderMaterial
var _quad: QuadMesh
var _moving: Dictionary = {}   # actores cuya sombra se está moviendo
var _turn := 0
var _actors: Dictionary = {}   # SpriteActor -> Sprite3D (su sombra) o null
var _layer: CanvasLayer
var _rect: ColorRect
var _post: ShaderMaterial

func setup(p_main: Node) -> void:
	main = p_main
	_build_grass()
	_build_post()
	get_tree().node_added.connect(_on_node)
	main.world.buildings_changed.connect(func():
		for c in _cells.values():
			c["dirty"] = true)
	visible = false

func _on_node(n: Node) -> void:
	if n is SpriteActor and main.is_ancestor_of(n):
		_actors[n] = null

## Dónde hay matas (sin pantalla el motor no guarda las posiciones de las mallas).
func grass_spots() -> PackedVector3Array:
	var res := PackedVector3Array()
	for c in _cells.values():
		res.append_array(c["spots"])
	return res

func grass_count() -> int:
	return grass_spots().size()

## Celdas de hierba que faltan por hacer.
func grass_pending() -> int:
	return _queue.size() + int(not _work.is_empty())

func shadow_count() -> int:
	var n := 0
	for s in _actors.values():
		if s != null and s.visible:
			n += 1
	return n

func _process(delta: float) -> void:
	var p: Variant = main.local_player if is_instance_valid(main.local_player) else null
	active = p != null and main.playing and main.world.started and Settings.data["video"]["efectos"]
	visible = active
	_layer.visible = active
	if not active:
		return
	var at := Vector2(p.px, p.pz)
	var w: World = main.world
	var outdoors: bool = w.sky.plane(at.x, at.y) == 0
	var weather: String = w.sky.state(at.x, at.y)
	var season: int = w.sky.season_at(at.x, at.y)
	var h: float = w.hora
	var day := smoothstep(5.5, 7.0, h) * (1.0 - smoothstep(18.3, 19.8, h)) if outdoors else 0.0
	var t := clampf((h - 6.0) / 13.0, 0.0, 1.0) * 2.0 - 1.0       # -1 amanecer, 1 atardecer
	sun_dir = Vector3(t if absf(t) > 0.25 else (0.25 if t >= 0.0 else -0.25), 0, 0.35)
	sun = day * float(WEATHER_SUN.get(weather, 0.2))
	var low := smoothstep(0.35, 0.9, absf(t))                     # sol bajo
	rays = day * float(WEATHER_RAYS.get(weather, 0.0)) * (0.06 + 0.15 * low)
	var radius := _radius()
	_update_grass(at, radius, outdoors, season)
	_update_shadows(at, radius, lerpf(0.45, 1.15, absf(t)))
	_update_post(at, h, season, outdoors)

## Radio en metros de suelo que cubre la cámara.
func _radius() -> float:
	var cam: Camera3D = main.cam
	var view := get_viewport().get_visible_rect().size
	var tall := cam.size
	var wide := tall * view.x / maxf(view.y, 1.0)
	var deep := tall / maxf(sin(deg_to_rad(PackDB.get_instance().pitch_deg)), 0.3)
	return minf(Vector2(wide, deep).length() / 2.0 + 3.0, MAX_RADIUS)

# ------------------------------------------------------------------ hierba instanciada
func _tuft_texture() -> ImageTexture:
	var img := Image.create_empty(32, 12, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for v in 2:                      # 0 = mata, 1 = mata con flor
		for blade in 7:
			var x := 3 + blade + rng.randi_range(0, 3)
			var tall := rng.randi_range(4, 9)
			var lean := rng.randi_range(-2, 2)
			for i in tall:
				var c := Color(0.18, 0.42, 0.15).lerp(Color(0.68, 0.88, 0.34), float(i) / tall)
				img.set_pixel(clampi(v * 16 + x + roundi(lean * float(i) / tall), v * 16, v * 16 + 15), 11 - i, c)
		if v == 1:
			for q in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				img.set_pixel(24 + q.x, 3 + q.y, Color(1, 0.86, 0.35) if q == Vector2i.ZERO else Color(0.96, 0.94, 0.9))
	return ImageTexture.create_from_image(img)

func _build_grass() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_nearest;
uniform vec3 season_tint = vec3(1.0);
uniform float flowers = 1.0;
varying float kind;
void vertex() {
	kind = INSTANCE_CUSTOM.x * flowers;
	float sway = sin(TIME * 1.6 + MODEL_MATRIX[3].x + INSTANCE_CUSTOM.y * 6.28) * 0.05 * (1.0 - UV.y);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.x += sway;
}
void fragment() {
	vec4 c = texture(tex, vec2((UV.x + kind) * 0.5, UV.y));
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb * season_tint;
}
"""
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = sh
	_grass_mat.set_shader_parameter("tex", _tuft_texture())
	_quad = QuadMesh.new()
	_quad.size = Vector2(0.62, 0.46)
	_quad.center_offset = Vector3(0, 0.23, 0)
	_quad.material = _grass_mat
	_grass = Node3D.new()
	add_child(_grass)

func _grassy(t: Vector2i) -> bool:
	if _terrain.has(t):
		return _terrain[t]
	var wg: WorldGen = main.world.wg
	var ok := false
	if wg.gen >= 2:
		var s := wg.sample2(t.x, t.y)
		if s.y == WorldGen.W_NONE and not s.w in [WorldGen.R_SEA, WorldGen.R_BEACH, WorldGen.R_DESERT, WorldGen.R_DRY, 9] and s.w <= 10 \
				and wg.biome_ids[wg.art_of(s)] == "bosque":
			var kind := wg._kind2(t.x, t.y, s, WorldGen.S_EARTH)
			ok = kind == WorldGen.K_FLOOR or kind == WorldGen.K_ALT
	else:
		ok = wg.biome_ids[wg.biome_index(t.x, t.y)] == "bosque" and wg.surface_kind(t.x, t.y, false) == WorldGen.K_FLOOR \
			and not wg.tile_is_water(t.x + 0.5, t.y + 0.5)
	_terrain[t] = ok
	return ok

## Sin hierba bajo edificios, bloques, cavados ni sitios reservados.
func _free_tile(t: Vector2i) -> bool:
	var w: World = main.world
	if not w.get_bld(t).is_empty() or w.building.column_used(t) or not w.building.site_at(t).is_empty():
		return false
	var d: Dictionary = w.diffs.get(w.chunk_of(t), {})
	return not d.get("dig", {}).has(t)

func _update_grass(at: Vector2, radius: float, outdoors: bool, season: int) -> void:
	_grass.visible = outdoors
	_grass_mat.set_shader_parameter("season_tint", Vector3(SEASON_GRASS[season].r, SEASON_GRASS[season].g, SEASON_GRASS[season].b))
	_grass_mat.set_shader_parameter("flowers", 1.0 if season == 0 else 0.0)
	if main.world.wg != _wg:
		_wg = main.world.wg
		_tiles.clear()
		_terrain.clear()
		_work.clear()
		for c in _cells.values():
			c["node"].queue_free()
		_cells.clear()
	if not outdoors:
		return
	if _tiles.size() > 30000:
		_tiles.clear()
	var lo := Vector2i(floori((at.x - radius) / CELL), floori((at.y - radius) / CELL))
	var hi := Vector2i(floori((at.x + radius) / CELL), floori((at.y + radius) / CELL))
	for key in _cells.keys():
		if key.x < lo.x - 1 or key.y < lo.y - 1 or key.x > hi.x + 1 or key.y > hi.y + 1:
			_cells[key]["node"].queue_free()
			_cells.erase(key)
	_queue.clear()
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, z)
			if (not _cells.has(key) or _cells[key]["dirty"]) and _work.get("key") != key:
				_queue.append(key)
	var here := at / CELL - Vector2(0.5, 0.5)
	_queue.sort_custom(func(a, b): return here.distance_squared_to(a) < here.distance_squared_to(b))
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < BUDGET_USEC:
		if _work.is_empty():
			if _queue.is_empty():
				return
			var key: Vector2i = _queue.pop_front()
			_work = {"key": key, "i": 0, "spots": PackedVector3Array(), "data": PackedColorArray()}
		_step_cell()

## Una casilla más de la celda a medias; al terminar, la dibuja.
func _step_cell() -> void:
	var key: Vector2i = _work["key"]
	var i: int = _work["i"]
	var t := Vector2i(key.x * CELL + i % CELL, key.y * CELL + i / CELL)
	if _free_tile(t):
		var tile := _tile(t)
		_work["spots"].append_array(tile[0])
		_work["data"].append_array(tile[1])
	_work["i"] = i + 1
	if i + 1 < CELL * CELL:
		return
	if not _cells.has(key):
		var node := MultiMeshInstance3D.new()
		_grass.add_child(node)
		_cells[key] = {"node": node, "spots": PackedVector3Array(), "dirty": false}
	var spots: PackedVector3Array = _work["spots"]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad
	mm.instance_count = spots.size()
	for n in spots.size():
		mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, spots[n]))
		mm.set_instance_custom_data(n, _work["data"][n])
	_cells[key]["node"].multimesh = mm
	_cells[key]["spots"] = spots
	_cells[key]["dirty"] = false
	_work = {}

## Las matas de una casilla: manchas tupidas y peladas, siempre en el mismo sitio.
func _tile(t: Vector2i) -> Array:
	if _tiles.has(t):
		return _tiles[t]
	var spots := PackedVector3Array()
	var data := PackedColorArray()
	var h := hash(t)
	var patch := 25 + posmod(hash(Vector2i(t.x >> 2, t.y >> 2)), 100)
	if posmod(h, 100) < patch and _grassy(t):
		var wg: WorldGen = main.world.wg
		for i in 2 + posmod(h >> 8, 3):
			var k := hash(Vector3i(t.x, t.y, i))
			var px := t.x + posmod(k, 97) / 97.0
			var pz := t.y + posmod(k >> 10, 89) / 89.0
			var flower := 1.0 if posmod(k >> 20, 100) < 8 else 0.0
			spots.append(Vector3(px, wg.ground_h(px, pz), pz))
			data.append(Color(flower, posmod(k >> 5, 101) / 101.0, 0.0, 0.0))
	_tiles[t] = [spots, data]
	return _tiles[t]

# ------------------------------------------------------------------ sombras del sol
func _update_shadows(at: Vector2, radius: float, length: float) -> void:
	var dir := sun_dir.normalized()
	var right := Vector3(-dir.z, 0, dir.x)
	var cam: Camera3D = main.cam
	if right.dot(cam.global_basis.x) < 0.0:
		right = -right
	var basis := Basis(right, dir * length, Vector3.UP)
	var lift := cam.global_basis.z * LIFT + Vector3(0, 0.04, 0)
	var color := Color(0.03, 0.03, 0.12, 0.45 * sun)
	var far := (radius + 6.0) * (radius + 6.0)
	_turn = (_turn + 1) % SLICES
	var keys := _actors.keys()
	var turn: Array = keys.slice(_turn * keys.size() / SLICES, (_turn + 1) * keys.size() / SLICES)
	turn.append_array(_moving.keys())
	for a in turn:
		if not is_instance_valid(a):
			_moving.erase(a)
			if not _actors.has(a):
				continue
			if _actors[a] != null:
				_actors[a].queue_free()
			_actors.erase(a)
			continue
		var shadow: Sprite3D = _actors[a]
		var spr: Sprite3D = a.spr
		var show: bool = sun > 0.03 and spr != null and spr.texture != null and a.is_inside_tree() and spr.is_visible_in_tree() \
			and (a.under == null or not a.under.visible) \
			and Vector2(a.global_position.x - at.x, a.global_position.z - at.y).length_squared() < far
		if not show:
			if shadow != null:
				shadow.visible = false
			continue
		if shadow == null:
			shadow = Sprite3D.new()
			shadow.shaded = false
			shadow.double_sided = true
			shadow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			shadow.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			shadow.render_priority = -1
			add_child(shadow)
			_actors[a] = shadow
		shadow.visible = true
		if shadow.texture != spr.texture:
			shadow.texture = spr.texture
		shadow.region_enabled = spr.region_enabled
		shadow.region_rect = spr.region_rect
		shadow.hframes = spr.hframes
		shadow.vframes = spr.vframes
		shadow.frame = spr.frame
		shadow.centered = spr.centered
		shadow.offset = spr.offset
		shadow.flip_h = spr.flip_h
		shadow.pixel_size = spr.pixel_size
		shadow.modulate = Color(color.r, color.g, color.b, color.a * spr.modulate.a)
		var place := Transform3D(basis.scaled_local(a.global_basis.get_scale()), a.global_position + lift)
		# lo que se mueve (o cambia de fotograma) pasa a revisarse siempre
		if a.global_position != shadow.get_meta("at", a.global_position) or spr.region_rect != shadow.get_meta("frame", spr.region_rect):
			_moving[a] = 30
		elif _moving.has(a):
			_moving[a] -= 1
			if _moving[a] <= 0:
				_moving.erase(a)
		shadow.set_meta("at", a.global_position)
		shadow.set_meta("frame", spr.region_rect)
		shadow.global_transform = place

# ------------------------------------------------------------------ halo, rayos y color
func _build_post() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform vec4 fires[8];          // x, y (uv), radio (en altos de pantalla), fuerza
uniform int count = 0;
uniform float rays = 0.0;
uniform float bloom = 0.3;
uniform float ana = 0.0;        // 1 = destellos horizontales de lente anamórfica
uniform vec3 shadow_tint = vec3(1.0);
uniform vec3 light_tint = vec3(1.0);
uniform float vignette = 0.45;
uniform float aspect = 1.7778;

float n(float x) {
	return fract(sin(floor(x) * 91.7) * 4375.5);
}
float smooth_n(float x) {
	return mix(n(x), n(x + 1.0), smoothstep(0.0, 1.0, fract(x)));
}
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	vec3 glow = vec3(0.0);
	for (int l = 2; l <= 5; l++) {
		vec2 px = SCREEN_PIXEL_SIZE * pow(2.0, float(l));
		for (int i = 0; i < 4; i++) {
			vec2 o = vec2(i < 2 ? -0.5 : 0.5, i % 2 == 0 ? -0.5 : 0.5) * px;
			vec3 s = textureLod(screen, SCREEN_UV + o, float(l)).rgb;
			glow += max(s - vec3(0.5), vec3(0.0)) * smoothstep(0.05, 0.3, s.r - s.g) * 0.35;  // solo lo cálido
		}
	}
	c += glow * bloom;
	for (int i = 0; i < count; i++) {
		vec2 d = (SCREEN_UV - fires[i].xy) * vec2(aspect, 1.0);
		float k = length(d) / fires[i].z;
		c += vec3(1.0, 0.55, 0.18) * (exp(-k * k * 5.0) * 0.55 + exp(-k * k * 40.0) * 0.45) * fires[i].w;
		if (ana > 0.0) {
			float len = fires[i].z * 2.4;
			float line = exp(-pow(d.y / 0.0035, 2.0)) * exp(-abs(d.x) / (len * 0.75));
			float soft = exp(-pow(d.y / 0.018, 2.0)) * exp(-abs(d.x) / (len * 0.5));
			vec3 tint = mix(vec3(1.0, 0.62, 0.3), vec3(0.3, 0.55, 1.0), smoothstep(0.03, 0.3, abs(d.x)));
			c += tint * (line * 0.85 + soft * 0.3) * fires[i].w * ana;
		}
	}
	float band = SCREEN_UV.x * aspect - SCREEN_UV.y * 0.75;
	float beam = smoothstep(0.45, 0.95, smooth_n(band * 7.0 + TIME * 0.05) * 0.6 + smooth_n(band * 17.0 - TIME * 0.08) * 0.4);
	c += vec3(1.0, 0.82, 0.48) * beam * rays * (1.0 - smoothstep(0.1, 1.05, SCREEN_UV.y));
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c *= mix(shadow_tint, light_tint, smoothstep(0.1, 0.75, lum));
	c = mix(vec3(lum), c, 1.06);
	c = (c - 0.5) * 1.04 + 0.5;
	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - dot(v, v) * vignette;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
"""
	_post = ShaderMaterial.new()
	_post.shader = sh
	_rect = ColorRect.new()
	_rect.material = _post
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer = CanvasLayer.new()
	_layer.layer = -1              # sobre el mundo, la noche y las partículas; bajo rótulos e interfaz
	_layer.visible = false
	_layer.add_child(_rect)
	add_child(_layer)

func _update_post(at: Vector2, h: float, season: int, outdoors: bool) -> void:
	var view := get_viewport().get_visible_rect().size
	_rect.size = view
	var w: World = main.world
	var amb: Color = w.lights.ambient_at(at.x, at.y, h)
	var dark := clampf(1.0 - amb.get_luminance(), 0.0, 1.0)
	var cam: Camera3D = main.cam
	var fires: Array = []
	for s in w.lights.sources_near(at, _radius()):
		var x: float = s[0]
		var z: float = s[1]
		var uv := cam.unproject_position(Vector3(x, w.wg.ground_h(x, z) + s[3], z)) / view
		var radio := clampf(float(s[2]) * 0.45 / cam.size, 0.05, 0.25)
		fires.append(Vector4(uv.x, uv.y, radio, lerpf(0.15, 0.62, dark)))
		if fires.size() == 8:
			break
	var count := fires.size()
	while fires.size() < 8:
		fires.append(Vector4.ZERO)
	# sombras frías y luces cálidas; más de noche, y un punto distinto según la estación
	var cool := Vector3(0.95, 0.95, 1.08).lerp(Vector3(0.9, 0.94, 1.18), dark)
	var warm := Vector3(1.06, 1.0, 0.92).lerp(Vector3(1.12, 1.0, 0.86), dark)
	if outdoors and season == 2:
		warm *= Vector3(1.04, 1.0, 0.94)
	elif outdoors and season == 3:
		warm *= Vector3(0.95, 0.99, 1.06)
	var clear := Settings.acc("contraste")       # con alto contraste no se apagan esquinas ni se añaden rayos
	_post.set_shader_parameter("aspect", view.x / maxf(view.y, 1.0))
	_post.set_shader_parameter("fires", fires)
	_post.set_shader_parameter("count", count)
	_post.set_shader_parameter("rays", 0.0 if clear else rays)
	_post.set_shader_parameter("bloom", lerpf(0.28, 0.5, dark))
	_post.set_shader_parameter("ana", 1.0 if Settings.data["video"]["destello"] == "anamorfico" else 0.0)
	_post.set_shader_parameter("shadow_tint", Vector3.ONE if clear else cool)
	_post.set_shader_parameter("light_tint", Vector3.ONE if clear else warm)
	_post.set_shader_parameter("vignette", 0.0 if clear else 0.45)
