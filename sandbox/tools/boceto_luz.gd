# © 2026 Byleem Codex.
extends SceneTree
## BOCETO, no forma parte del juego: captura la misma escena antes y después de añadir hierba instanciada,
## sombras de sol, brillo en las luces, rayos y gradación de color. Mantiene el pixel art.
## Uso (con pantalla o xvfb): [ANAMORFICO=1] SALIDA=<carpeta> godot --path . --resolution 1280x720 -s tools/boceto_luz.gd

const SUN := Vector2(0.85, 0.35)     # hacia dónde caen las sombras en el suelo (x, z)

var m: Node
var out := ""

func _initialize() -> void:
	_run.call_deferred()

func wait(n: int) -> void:
	for i in n:
		await process_frame

func grab() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

## Adelanta el reloj del mundo hasta la hora pedida.
func set_hour(h: float) -> void:
	for i in 2000:
		if absf(m.world.hora - h) < 0.15:
			return
		m.world.clock.zero -= 5.0

func _run() -> void:
	out = OS.get_environment("SALIDA")
	m = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	m.show_menu = false
	root.add_child(m)
	await wait(5)
	m.start_solo(1, 300.0, "Ana", Color.RED, "Boceto")
	await wait(90)
	var p = m.local_player
	var here := Vector2i(floori(p.px), floori(p.pz))
	for d in [["fogata", Vector2i(2, 1)], ["antorcha", Vector2i(-4, -1)], ["antorcha", Vector2i(5, -3)]]:
		for off in [Vector2i.ZERO, Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, -1), Vector2i(0, -2)]:
			var t: Vector2i = here + d[1] + off
			if m.world.can_place(d[0], t) == "":
				m.world.give(1, d[0], 1, true)
				m.world.srv_place(d[0], t.x, t.y)
				break
	await wait(60)

	for shot in [["tarde", 17.6], ["noche", 21.0]]:
		set_hour(shot[1])
		await wait(40)
		var before := await grab()
		var extra := add_effects(shot[0] == "noche")
		await wait(40)
		var after := await grab()
		before.save_png(out.path_join(shot[0] + "_antes.png"))
		after.save_png(out.path_join(shot[0] + "_despues.png"))
		for n in extra:
			n.queue_free()
		await wait(3)
	quit()

func add_effects(night: bool) -> Array:
	var made: Array = []
	made.append(grass())
	made.append_array(shadows(0.2 if night else 0.45, 0.6 if night else 1.0))
	made.append(post(night))
	return made

# ------------------------------------------------------------------ hierba instanciada
func tuft_texture() -> ImageTexture:
	var img := Image.create_empty(32, 12, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for v in 2:                      # 0 = mata, 1 = mata con flor
		for blade in 7:
			var x := 3 + blade + rng.randi_range(0, 3)
			var h := rng.randi_range(4, 9)
			var lean := rng.randi_range(-2, 2)
			for i in h:
				var c := Color(0.16, 0.36, 0.14).lerp(Color(0.55, 0.78, 0.28), float(i) / h)
				img.set_pixel(clampi(v * 16 + x + roundi(lean * float(i) / h), v * 16, v * 16 + 15), 11 - i, c)
		if v == 1:
			for q in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				img.set_pixel(24 + q.x, 3 + q.y, Color(1, 0.86, 0.35) if q == Vector2i.ZERO else Color(0.96, 0.94, 0.9))
	return ImageTexture.create_from_image(img)

func grass() -> Node3D:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_nearest;
varying float kind;
void vertex() {
	kind = INSTANCE_CUSTOM.x;
	float sway = sin(TIME * 1.6 + MODEL_MATRIX[3].x + INSTANCE_CUSTOM.y * 6.28) * 0.05 * (1.0 - UV.y);
	vec3 base = (MODEL_MATRIX * INSTANCE_CUSTOM.zzzz).xyz * 0.0;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.x += sway + base.x;
}
void fragment() {
	vec4 c = texture(tex, vec2((UV.x + kind) * 0.5, UV.y));
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tex", tuft_texture())
	var quad := QuadMesh.new()
	quad.size = Vector2(0.62, 0.46)
	quad.center_offset = Vector3(0, 0.23, 0)
	quad.material = mat
	var spots: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var p = m.local_player
	var wg = m.world.wg
	var noise := FastNoiseLite.new()
	noise.frequency = 0.14
	for i in 9000:
		var x: float = p.px + rng.randf_range(-22.0, 22.0)
		var z: float = p.pz + rng.randf_range(-18.0, 18.0)
		if noise.get_noise_2d(x, z) < 0.08 or wg.tile_is_water(x, z):
			continue
		spots.append(Vector3(x, wg.ground_h(x, z), z))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
		mm.set_instance_custom_data(i, Color(1.0 if rng.randf() < 0.08 else 0.0, rng.randf(), 0.0, 0.0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	m.add_child(node)
	print("hierba: %d matas en una sola llamada de dibujo" % spots.size())
	return node

# ------------------------------------------------------------------ sombras del sol
## El sol no puede iluminar sprites planos: se proyecta en el suelo la silueta de cada uno.
func shadows(strength: float, length: float) -> Array:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D tex : filter_nearest;
uniform float strength;
void fragment() {
	ALBEDO = vec3(0.03, 0.03, 0.12);
	ALPHA = step(0.5, texture(tex, UV).a) * strength;
}
"""
	var made: Array = []
	var cam: Camera3D = m.cam
	var right := cam.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var dir := Vector3(SUN.x, 0, SUN.y).normalized()
	for s: Sprite3D in root.find_children("*", "Sprite3D", true, false):
		if s.texture == null or not s.is_visible_in_tree() or s.is_in_group("sobre_la_noche") or s.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
			continue
		var tex_size := s.texture.get_size()
		var region := Rect2(Vector2.ZERO, tex_size)
		if s.region_enabled:
			region = s.region_rect
		var fs := region.size / Vector2(s.hframes, s.vframes)
		var at := region.position + fs * Vector2(s.frame_coords)
		var w := fs.x * s.pixel_size
		var h := (s.offset.y + fs.y / 2.0) * s.pixel_size
		if h < 0.3 or h > 14.0:
			continue
		# el pie es el del actor (el sprite se adelanta hacia la cámara); se levanta hacia ella para cubrir la hierba
		var foot: Vector3 = (s.get_parent() as Node3D).global_position
		var base := foot + Vector3(0, 0.04, 0) + cam.global_basis.z * 0.45 + right * (s.offset.x * s.pixel_size)
		var far := dir * h * length
		var v := PackedVector3Array([base - right * w / 2.0 + far, base + right * w / 2.0 + far, base + right * w / 2.0, base - right * w / 2.0])
		var u0 := at / tex_size
		var u1 := (at + Vector2(fs.x, fs.y / 2.0 + s.offset.y)) / tex_size
		var uv := PackedVector2Array([u0, Vector2(u1.x, u0.y), u1, Vector2(u0.x, u1.y)])
		if s.flip_h:
			uv = PackedVector2Array([uv[1], uv[0], uv[3], uv[2]])
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("tex", s.texture)
		mat.set_shader_parameter("strength", strength)
		mesh.surface_set_material(0, mat)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		m.add_child(node)
		made.append(node)
	print("sombras: %d" % made.size())
	return made

# ------------------------------------------------------------------ brillo, rayos y color
func post(night: bool) -> CanvasLayer:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform vec4 fires[8];          // x, y (uv), radio (en altos de pantalla), fuerza
uniform int count;
uniform float rays;
uniform float bloom;
uniform float ana;               // 1 = destellos horizontales de lente anamórfica
uniform vec3 shadow_tint;
uniform vec3 light_tint;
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
			float warm = smoothstep(0.05, 0.3, s.r - s.g);   // solo brilla lo cálido: las hojas no
			glow += max(s - vec3(0.5), vec3(0.0)) * warm * 0.35;
		}
	}
	c += glow * bloom;
	for (int i = 0; i < count; i++) {
		vec2 d = (SCREEN_UV - fires[i].xy) * vec2(aspect, 1.0);
		float k = length(d) / fires[i].z;
		c += vec3(1.0, 0.55, 0.18) * (exp(-k * k * 5.0) * 0.55 + exp(-k * k * 40.0) * 0.45) * fires[i].w;
	}
	if (ana > 0.0) {
		for (int i = 0; i < count; i++) {
			vec2 d = (SCREEN_UV - fires[i].xy) * vec2(aspect, 1.0);
			float len = fires[i].z * 2.4;
			float core_line = exp(-pow(d.y / 0.0035, 2.0)) * exp(-abs(d.x) / (len * 0.75));
			float soft_line = exp(-pow(d.y / 0.018, 2.0)) * exp(-abs(d.x) / (len * 0.5));
			vec3 tint = mix(vec3(1.0, 0.62, 0.3), vec3(0.3, 0.55, 1.0), smoothstep(0.03, 0.3, abs(d.x)));
			c += tint * (core_line * 0.85 + soft_line * 0.3) * fires[i].w * ana;
		}
	}
	float band = SCREEN_UV.x * aspect - SCREEN_UV.y * 0.75;
	float beam = smoothstep(0.45, 0.95, smooth_n(band * 7.0 + TIME * 0.05) * 0.6 + smooth_n(band * 17.0 - TIME * 0.08) * 0.4);
	c += vec3(1.0, 0.82, 0.48) * beam * rays * (1.0 - smoothstep(0.1, 1.05, SCREEN_UV.y));
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c *= mix(shadow_tint, light_tint, smoothstep(0.1, 0.75, lum));
	c = mix(vec3(lum), c, 1.08);
	c = (c - 0.5) * 1.06 + 0.5;
	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - dot(v, v) * 0.55;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var size := root.get_visible_rect().size
	var fires: Array = []
	var cam: Camera3D = m.cam
	for entry in m.world.all_buildings():
		var type: String = entry[1]["type"]
		if type not in ["fogata", "antorcha"] or fires.size() >= 8:
			continue
		var t: Vector2i = entry[0]
		var at := Vector3(t.x + 0.5, m.world.wg.ground_h(t.x + 0.5, t.y + 0.5) + (0.4 if type == "fogata" else 1.1), t.y + 0.5)
		var uv := cam.unproject_position(at) / size
		fires.append(Vector4(uv.x, uv.y, 0.17 if type == "fogata" else 0.11, 0.6 if night else 0.28))
	var count := fires.size()
	while fires.size() < 8:
		fires.append(Vector4.ZERO)
	mat.set_shader_parameter("fires", fires)
	mat.set_shader_parameter("count", count)
	mat.set_shader_parameter("ana", 1.0 if OS.get_environment("ANAMORFICO") == "1" else 0.0)
	mat.set_shader_parameter("rays", 0.04 if night else 0.2)
	mat.set_shader_parameter("bloom", 0.5 if night else 0.3)
	mat.set_shader_parameter("shadow_tint", Vector3(0.9, 0.94, 1.18) if night else Vector3(0.93, 0.92, 1.1))
	mat.set_shader_parameter("light_tint", Vector3(1.12, 1.0, 0.86) if night else Vector3(1.1, 1.01, 0.88))
	var rect := ColorRect.new()
	rect.material = mat
	rect.size = size
	var layer := CanvasLayer.new()
	layer.layer = -1               # sobre el mundo y las partículas, bajo la interfaz
	layer.add_child(rect)
	m.add_child(layer)
	return layer
