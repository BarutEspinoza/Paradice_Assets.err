# © 2026 Byleem Codex.
class_name VistaAerea
extends Node
## La vista desde la altura (world.air.view, solo del jugador local). Al subir, la cámara deja de dibujar el mundo
## detallado (capa 1) y dibuja en la capa 19 un terreno barato: losas de 64 m pintadas con far_sample() en un hilo,
## sombra y globos, y nubes que se mueven con el viento de cada altura. Al bajar se deshace todo.

const LAYER := 1 << 18          # la 20 es la de los rótulos sobre la noche (light.gd)
const TILE := 64
const STEP := 2                  # metros entre muestras
const KEEP_S := 30.0             # en tierra, las losas se sueltan pasado este rato
## Color por región visto desde arriba, parecido al suelo de cerca (no el del mapa de pergamino).
const PALETTE := [Color("5c8a30"), Color("3f7030"), Color("d4e2ea"), Color("b89448"), Color("dcc47e"),
	Color("55663f"), Color("e6d494"), Color("8a8072"), Color("1f5590"), Color("5a4a46"), Color("47684a")]

static var _ground_shader: Shader
const SHADER := """
shader_type spatial;
render_mode unshaded;
global uniform float estilo_nieve;
uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float tierra = step(c.b, c.g);      // el agua (azulada) no se nieva
	float luz = dot(c, vec3(0.3, 0.55, 0.15));
	ALBEDO = mix(c, vec3(0.72, 0.78, 0.9) * (0.8 + luz), estilo_nieve * tierra * 0.85);
}
"""

var world: World
var high := false                # se está dibujando la vista aérea
var tiles: Dictionary = {}       # Vector2i -> MeshInstance3D
var build_us := 0                # coste de la última losa (hilo), para medir
var built := 0
var update_us := 0               # coste en el hilo principal del último cuadro
var _h := 0.0                    # altura suavizada de la cámara
var _mask := 0
var _cam: Camera3D
var _idle := 0.0
var _task := -1
var _job: Dictionary = {}
var _wg: WorldGen
var _wg_of: WorldGen
var _root: Node3D
var _crafts: Dictionary = {}     # id -> [sprite, sombra]
var _clouds: Array = []          # [nodo, altura, posición en el mundo]
var _cloud_tex: Texture2D
var _shadow_tex: Texture2D
var _vane: Veleta

func clear() -> void:
	_finish_job()
	_job = {}
	for k in tiles:
		tiles[k].queue_free()
	tiles.clear()
	for id in _crafts:
		for n in _crafts[id]:
			n.queue_free()
	_crafts.clear()
	for c in _clouds:
		c[0].queue_free()
	_clouds.clear()
	_show(false)
	_h = 0.0
	_wg = null

func _exit_tree() -> void:
	_finish_job()

func _finish_job() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

## ¿Hace falta cargar los chunks detallados? Arriba no; al venir a tierra, sí.
func streaming() -> bool:
	if not high:
		return true
	var c := _mine()
	return c.is_empty() or int(c["goal"]) == 0 or float(c["h"]) < 1.2

func _mine() -> Dictionary:
	return world.air.craft(world.air.craft_of(world.local_id))

## Lo llama Main después de colocar la cámara.
func update(main: Node, delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var cam: Camera3D = main.cam
	var c := _mine()
	var target := 0.0 if c.is_empty() else float(world.air.shown(c)[1])
	_h = move_toward(_h, target, delta * 1.5) if absf(_h - target) < 1.0 else target
	var v: Dictionary = Aire.data["vista"]
	var at := Vector2(main.local_player.dx, main.local_player.dz)
	# para volver abajo tiene que estar ya el suelo de verdad
	var up := _h > float(v["desde"]) or (high and not c.is_empty() and not world.area_ready(at.x, at.y))
	_cam = cam
	if up != high:
		_show(up)
	_update_vane(main)
	if not c.is_empty() and main.render_enabled:
		var heights: Array = v["alto_m"]
		var i := clampi(floori(_h), 0, 2)
		var meters := lerpf(float(heights[i]), float(heights[i + 1]), _h - i)
		if not high:      # de cerca solo se aleja lo que cubren los chunks cargados
			meters = float(heights[0]) * (1.0 + _h * 1.2)
		var base: float = main.get_viewport().get_visible_rect().size.y / (main.pack.px_per_m * main.zoom)
		cam.size = base * meters / float(heights[0])
		if high:
			var pitch := deg_to_rad(main.pack.pitch_deg)
			var off: Vector3 = Vector3(sin(main.cam_yaw) * cos(pitch), sin(pitch), cos(main.cam_yaw) * cos(pitch)) * float(main.DIST)
			var focus := Vector3(at.x - world.origin_x, _lift(_h) * 0.6, at.y - world.origin_z)
			cam.look_at_from_position(focus + off, focus, Vector3.UP)
	if high:
		_idle = 0.0
		_stream(at, cam)
		_update_crafts(cam)
		_update_clouds(at, delta)
	elif not tiles.is_empty():
		_idle += delta
		if _idle > KEEP_S:
			clear()
	update_us = Time.get_ticks_usec() - t0

## Cambia lo que dibuja la cámara: solo la capa aérea, o lo de siempre.
func _show(up: bool) -> void:
	if up == high:
		return
	high = up
	if _cam == null:
		return
	if high:
		_mask = _cam.cull_mask
		_cam.cull_mask = LAYER
	else:
		_cam.cull_mask = _mask
		for k in _crafts:
			for n in _crafts[k]:
				n.visible = false

static func _lift(h: float) -> float:
	return 2.0 + h * 6.0

# ------------------------------------------------------------------ terreno
func _stream(at: Vector2, cam: Camera3D) -> void:
	var size := cam.get_viewport().get_visible_rect().size
	var pitch := sin(deg_to_rad(world.pack.pitch_deg))
	var reach := Vector2(cam.size * size.x / maxf(size.y, 1.0), cam.size / pitch).length() * 0.5 + TILE * 0.75
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_finish_job()
		_place(_job)
	var center := Vector2i(floori(at.x / TILE), floori(at.y / TILE))
	var r := ceili(reach / TILE)
	var best := Vector2i.ZERO
	var bd := INF
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := center + Vector2i(dx, dz)
			var d := (Vector2(k) * TILE + Vector2(TILE, TILE) * 0.5).distance_to(at)
			if d <= reach and d < bd and not tiles.has(k):
				bd = d
				best = k
	if _task < 0 and bd < INF:
		if _wg_of != world.wg or _wg == null:
			_wg_of = world.wg
			_wg = world.wg.for_thread()
		_job = {"k": best}
		_task = WorkerThreadPool.add_task(_paint.bind(_job, _wg))
	for k in tiles.keys():
		var mid: Vector2 = Vector2(k) * TILE + Vector2(TILE, TILE) * 0.5
		if mid.distance_to(at) > reach + TILE * 1.5:
			tiles[k].queue_free()
			tiles.erase(k)
		else:
			tiles[k].position = Vector3(mid.x - world.origin_x, 0.0, mid.y - world.origin_z)

## En un hilo: color por región y agua, sombreado por el desnivel y manchas de árboles.
func _paint(job: Dictionary, wg: WorldGen) -> void:
	var t0 := Time.get_ticks_usec()
	var k: Vector2i = job["k"]
	var n := TILE / STEP
	var lv := PackedInt32Array()
	var samples: Array = []
	lv.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			var s := wg.far_sample(k.x * TILE + (i - 1) * STEP, k.y * TILE + (j - 1) * STEP)
			samples.append(s)
			lv[i + j * (n + 1)] = s.x
	var img := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGB8)
	for j in n:
		for i in n:
			var s: Vector4i = samples[i + 1 + (j + 1) * (n + 1)]
			var col: Color
			var land := false
			if s.x >= 1000:
				col = Color("8c8478")
			elif s.y == WorldGen.W_SEA:
				col = Color("5aa8cc") if s.z <= 1 else (Color("346fa8") if s.z == 2 else Color("1f5082"))
			elif s.y != WorldGen.W_NONE:
				col = Color("3a86c4")
			else:
				land = true
				col = PALETTE[clampi(s.w, 0, PALETTE.size() - 1)]
				# los mismos claros de tierra y caminos que se ven al pisar el suelo
				var kind := wg.surface_kind(k.x * TILE + i * STEP, k.y * TILE + j * STEP, false)
				if kind == WorldGen.K_PATH:
					col = col.lerp(Color("8a6a42"), 0.75)
				elif kind == WorldGen.K_ALT:
					col = col.lerp(Color("76603a") if s.w in [WorldGen.R_MEADOW, WorldGen.R_FOREST] else col.darkened(0.3), 0.6)
				var rise := clampi(s.x - lv[i + j * (n + 1)], -3, 3)
				col = col.lightened(0.09 * rise) if rise > 0 else col.darkened(-0.1 * rise)
				col = col.lightened(clampf((s.x - 1) * 0.012, 0.0, 0.2))
			for b in STEP:
				for a in STEP:
					var x := i * STEP + a
					var y := j * STEP + b
					var c := col
					var h := wg.hsh(k.x * TILE + x, k.y * TILE + y, 71)
					c = c.darkened(float(h % 5) * 0.012)
					img.set_pixel(x, y, c)
			# copas: un árbol de 2x2 con su sombra, más densos en el bosque
			if land:
				var h := wg.hsh(k.x * TILE + i * STEP, k.y * TILE + j * STEP, 72)
				var woods := {WorldGen.R_FOREST: 45, WorldGen.R_SWAMP: 18, WorldGen.R_MEADOW: 9, WorldGen.R_SNOW: 8, 10: 40}
				if h % 100 < int(woods.get(s.w, 0)):
					var leaf := col.darkened(0.38)
					img.fill_rect(Rect2i(i * STEP, j * STEP, 2, 2), leaf)
					img.set_pixel(i * STEP, j * STEP, leaf.lightened(0.22))
	job["img"] = img
	job["us"] = Time.get_ticks_usec() - t0

func _place(job: Dictionary) -> void:
	if not job.has("img"):
		return
	var k: Vector2i = job["k"]
	var img: Image = job["img"]
	build_us = int(job["us"])
	built += 1
	# lo construido se ve desde arriba
	for cz in range(floori(float(k.y * TILE) / World.CS), floori(float((k.y + 1) * TILE - 1) / World.CS) + 1):
		for cx in range(floori(float(k.x * TILE) / World.CS), floori(float((k.x + 1) * TILE - 1) / World.CS) + 1):
			var d: Dictionary = world.diffs.get(Vector2i(cx, cz), {})
			for t in d.get("bld", {}):
				var q: Vector2i = t - k * TILE
				if q.x >= 0 and q.y >= 0 and q.x < TILE and q.y < TILE:
					var mast: bool = d["bld"][t]["type"] == Mastil.TYPE
					img.fill_rect(Rect2i(q - Vector2i.ONE, Vector2i(3, 3)) if mast else Rect2i(q, Vector2i(2, 2)), Color("e8402c") if mast else Color("7a4a26"))
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(TILE, TILE)
	# la nieve sale del mismo parámetro global que el suelo de cerca (estilo.gd): cambia sin repintar
	if _ground_shader == null:
		_ground_shader = Shader.new()
		_ground_shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _ground_shader
	mat.set_shader_parameter("tex", ImageTexture.create_from_image(img))
	q.material = mat
	m.mesh = q
	m.layers = LAYER
	var mid := Vector2(k) * TILE + Vector2(TILE, TILE) * 0.5
	m.position = Vector3(mid.x - world.origin_x, 0.0, mid.y - world.origin_z)
	_scene().add_child(m)
	tiles[k] = m

func _scene() -> Node3D:
	if _root == null:
		_root = Node3D.new()
		_root.name = "Aerial"
		world.add_child(_root)
	return _root

# ------------------------------------------------------------------ globos, sombras y nubes
static func _blob(w: int, h: int, color: Color, puffs: Array) -> Texture2D:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			for p in puffs:
				if Vector2((x + 0.5 - p[0] * w) / (p[2] * w), (y + 0.5 - p[1] * h) / (p[3] * h)).length() <= 1.0:
					img.set_pixel(x, y, color)
					break
	return ImageTexture.create_from_image(img)

func _sprite(tex: Texture2D, flat: bool) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.layers = LAYER
	s.shaded = false
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if flat:
		s.axis = Vector3.AXIS_Y
	else:
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_scene().add_child(s)
	return s

func _update_crafts(cam: Camera3D) -> void:
	if _shadow_tex == null:
		_shadow_tex = _blob(24, 16, Color(0, 0, 0.05, 0.45), [[0.5, 0.5, 0.5, 0.5]])
	for id in _crafts.keys():
		if not world.air.list.has(id):
			for n in _crafts[id]:
				n.queue_free()
			_crafts.erase(id)
	for id in world.air.list:
		var c: Dictionary = world.air.list[id]
		if not _crafts.has(id):
			var made := _sprite(Aire.art(c), false)
			made.render_priority = 2
			made.no_depth_test = true
			_crafts[id] = [made, _sprite(_shadow_tex, true)]
		var s: Array = world.air.shown(c)
		var at: Vector2 = s[0]
		var spr: Sprite3D = _crafts[id][0]
		var shadow: Sprite3D = _crafts[id][1]
		spr.visible = true
		shadow.visible = true
		# en pantalla el globo ocupa siempre lo mismo, sea cual sea la altura
		var tall := cam.size * float(Aire.cfg_of(c)["alto_m"]) / 30.0
		spr.texture = Aire.art(c)      # cambia con el reparto, las hélices y el quemador
		spr.flip_h = Dirigible.is_ship(c) and Aire.flipped(Dirigible.heading(c["rumbo"]), world.cam_yaw)
		spr.pixel_size = tall / spr.texture.get_height()
		spr.position = Vector3(at.x - world.origin_x, _lift(float(s[1])), at.y - world.origin_z)
		shadow.pixel_size = tall * 0.7 / 24.0
		shadow.position = Vector3(at.x - world.origin_x + 1.5 * float(s[1]), 0.3, at.y - world.origin_z + 1.0 * float(s[1]))

## Tres capas de nubes, una por altura, que corren con su viento: se ve hacia dónde lleva cada una.
func _update_clouds(at: Vector2, delta: float) -> void:
	var n := int(Aire.data["vista"]["nubes"])
	const AREA := 260.0
	if _cloud_tex == null:
		_cloud_tex = _blob(40, 24, Color(1, 1, 1, 0.9), [[0.3, 0.62, 0.28, 0.34], [0.55, 0.45, 0.26, 0.44], [0.76, 0.66, 0.22, 0.3]])
	if _clouds.is_empty():
		for level in range(1, 4):
			for i in n:
				var s := _sprite(_cloud_tex, true)
				s.pixel_size = 0.35 + 0.08 * (world.wg.hsh(level, i, 73) % 4)
				var pos := at + Vector2(world.wg.hsh(level, i, 74) % 1000, world.wg.hsh(level, i, 75) % 1000) / 1000.0 * AREA - Vector2(AREA, AREA) * 0.5
				_clouds.append([s, level, pos])
	var here := Globo.level_of(_h)
	var winds: Array = []
	for level in range(1, 4):
		winds.append(world.air.wind(at, level, world.game_time))
	var storm := Viento.state(world, at, world.game_time) == "tormenta"
	for c in _clouds:
		var level: int = c[1]
		var p: Vector2 = c[2] + winds[level - 1] * delta
		p.x = at.x + fposmod(p.x - at.x + AREA * 0.5, AREA) - AREA * 0.5
		p.y = at.y + fposmod(p.y - at.y + AREA * 0.5, AREA) - AREA * 0.5
		c[2] = p
		var s: Sprite3D = c[0]
		var tone := 0.45 if storm else 1.0
		s.modulate = Color(tone, tone, tone * 1.05, 0.6 if level == here else 0.22)
		s.position = Vector3(p.x - world.origin_x, _lift(level) - 1.0, p.y - world.origin_z)

# ------------------------------------------------------------------ veleta
func _update_vane(main: Node) -> void:
	if not main.render_enabled:
		return
	if _vane == null:
		_vane = Veleta.new()
		_vane.world = world
		main.hud.game.add_child(_vane)
	_vane.refresh(main.local_player, main.cam_yaw)
