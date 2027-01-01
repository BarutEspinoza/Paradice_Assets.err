# © 2026 Byleem Codex.
extends Node
## Lo que cae, vuela y empaña en pantalla (lo crea estilo.gd; solo con pantalla). Coste fijo y acotado: cada clase es
## un MultiMesh con un máximo de piezas que mueve el sombreador (la CPU solo cambia parámetros), y un único velo.
## Capas: velo (-4), oscuridad de la noche (-3, light.gd), partículas (-2), rótulos (0) e interfaz (1) sin teñir.

## clase -> [máximo, forma]
const KINDS := {"rain": [700, 0], "splash": [140, 1], "flakes": [900, 2], "leaves": [60, 3], "petals": [55, 2], "motes": [26, 2]}

const PART := """
shader_type canvas_item;
render_mode unshaded;

uniform vec2 area;
uniform vec2 drift;        // corrimiento acumulado de la cámara (px)
uniform vec2 vel;
uniform vec2 size;
uniform float sway = 0.0;
uniform int shape = 0;
uniform vec4 color_a : source_color;
uniform vec4 color_b : source_color;
uniform float light = 1.0;
uniform float t = 0.0;
varying flat float kind;
varying flat float fade;
varying vec2 local;

float h(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float h1 = h(id + 1.0);
	float h2 = h(id + 301.0);
	float h3 = h(id + 911.0);
	kind = h(id + 57.0);
	local = VERTEX * 2.0;
	fade = 1.0;
	vec2 box = area + vec2(80.0);
	vec2 s = size * (0.7 + 0.6 * h3);
	vec2 v = vec2(VERTEX);
	vec2 p;
	if (shape == 1) {          // salpicaduras: aparecen en el suelo, crecen y se van
		float cycle = t * 2.4 + h3;
		float life = fract(cycle);
		p = mod(vec2(h(h1 + floor(cycle)), h(h2 + floor(cycle))) * box - drift, box) - vec2(40.0);
		s = size * (0.3 + life);
		fade = 1.0 - life;
		v *= s;
	} else {
		p = vec2(h1, h2) * box + vel * t * (0.75 + 0.5 * h3) - drift;
		p.x += sin(t * (1.3 + h2) + h1 * 6.28) * sway;
		p = mod(p, box) - vec2(40.0);
		if (shape == 0) {      // gota: alargada en la dirección de caída
			vec2 d = normalize(vel);
			v = vec2(-d.y, d.x) * VERTEX.x * size.x + d * VERTEX.y * s.y;
		} else if (shape == 3) {   // hoja que gira
			float a = t * (1.0 + 2.0 * h2) + h1 * 6.28;
			v *= vec2(s.x * (0.35 + 0.65 * abs(cos(a))), s.y);
			v = vec2(v.x * cos(a * 0.4) - v.y * sin(a * 0.4), v.x * sin(a * 0.4) + v.y * cos(a * 0.4));
		} else {
			v *= s;
		}
	}
	VERTEX = p + v;
}

void fragment() {
	vec4 c = kind < 0.5 ? color_a : color_b;
	if (shape == 1) {
		float r = length(local);
		if (r > 1.0 || r < 0.6) {
			discard;
		}
	} else if (shape == 3) {
		if (abs(local.x) + abs(local.y) > 1.25) {
			discard;
		}
		c = kind < 0.33 ? color_a : (kind < 0.66 ? color_b : vec4(0.60, 0.32, 0.12, color_a.a));
		if (abs(local.x) < 0.18) {
			c.rgb *= 0.7;
		}
	}
	COLOR = vec4(c.rgb * light, c.a * fade);
}
"""

const VEIL := """
shader_type canvas_item;
render_mode unshaded;

uniform vec4 color : source_color;
uniform float far = 0.0;
uniform vec2 center;
uniform float radius = 600.0;    // px de vista despejada
uniform float clouds = 0.0;
uniform float squash = 0.7;
uniform vec2 drift;
uniform float t = 0.0;
uniform sampler2D grain : filter_linear, repeat_enable;
varying vec2 at;

void vertex() {
	at = VERTEX;
}
// ruido suave leído de una textura de azar de 64×64 (más barato que calcularlo en cada píxel)
float noise(vec2 p) {
	return textureLod(grain, p / 64.0, 0.0).r;
}

void fragment() {
	// a saltos de 3 px: pega con el pixel art
	vec2 q = floor(at / 3.0) * 3.0;
	vec2 w = q + drift;
	float n = noise(w / 190.0 + vec2(t * 0.11, t * 0.03)) * 0.65 + noise(w / 70.0 - vec2(t * 0.17, 0.0)) * 0.35;
	vec2 d = q - center;
	d.y /= squash;
	float out_of = smoothstep(0.55, 1.35, length(d) / radius + (n - 0.5) * 0.55);
	float a = mix(color.a, far, out_of);
	vec3 rgb = color.rgb;
	if (clouds > 0.0) {      // sombras de nubes que cruzan el suelo
		float s = smoothstep(0.44, 0.62, noise(w / 330.0 + vec2(t * 0.09, t * 0.02)) * 0.75 + n * 0.25);
		rgb = mix(rgb, vec3(0.05, 0.07, 0.17), s * clouds * 1.6);
		a = a + s * clouds * (1.0 - a);
	}
	COLOR = vec4(rgb, a);
}
"""

var world: World

var _emit: Dictionary = {}     # clase -> MultiMeshInstance2D
var _veil: ColorRect
var _flash: ColorRect
var _layers: Array = []
var _drift := Vector2.ZERO
var _last := Vector2(INF, INF)
var _t := 0.0
var _bolt := 0.0
var _next_bolt := 5.0
var _fire: Object

func _layer(n: int) -> CanvasLayer:
	var l := CanvasLayer.new()
	l.layer = n
	add_child(l)
	_layers.append(l)
	return l

static func _rect(parent: Node) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.visible = false
	parent.add_child(r)
	return r

func _ready() -> void:
	var sh := Shader.new()
	sh.code = VEIL
	_veil = _rect(_layer(-4))
	_veil.material = ShaderMaterial.new()
	_veil.material.shader = sh
	_veil.material.set_shader_parameter("grain", _grain())
	var ps := Shader.new()
	ps.code = PART
	var parts := _layer(-2)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	for k in KINDS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.mesh = quad
		mm.instance_count = KINDS[k][0]
		for i in mm.instance_count:
			mm.set_instance_transform_2d(i, Transform2D.IDENTITY)
		var mi := MultiMeshInstance2D.new()
		mi.multimesh = mm
		mi.material = ShaderMaterial.new()
		mi.material.shader = ps
		mi.material.set_shader_parameter("shape", KINDS[k][1])
		mi.visible = false
		parts.add_child(mi)
		# las piezas las coloca el sombreador: sin esto el motor las descartaría por fuera de pantalla
		RenderingServer.canvas_item_set_custom_rect(mi.get_canvas_item(), true, Rect2(-4096, -4096, 8192, 8192))
		_emit[k] = mi
	_flash = _rect(_layer(0))
	_flash.color = Color(0.86, 0.90, 1.0, 0.0)

static func _grain() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var img := Image.create_empty(64, 64, false, Image.FORMAT_L8)
	for y in 64:
		for x in 64:
			var v := rng.randf()
			img.set_pixel(x, y, Color(v, v, v))
	return ImageTexture.create_from_image(img)

func hide_all() -> void:
	for l in _layers:
		l.visible = false
	_last = Vector2(INF, INF)

## Destello de un rayo (el servidor lo decide; aquí solo se ve).
func lightning(_pos: Vector2 = Vector2.ZERO) -> void:
	_bolt = 0.45

func _feed(k: String, amount: float, params: Dictionary) -> void:
	var mi: MultiMeshInstance2D = _emit[k]
	var n := int(KINDS[k][0] * clampf(amount, 0.0, 1.0))
	mi.visible = n > 0
	if n == 0:
		return
	mi.multimesh.visible_instance_count = n
	for p in params:
		mi.material.set_shader_parameter(p, params[p])

func update(v: Dictionary, delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		hide_all()
		return
	for l in _layers:
		l.visible = true
	_t += delta
	var view := get_viewport().get_visible_rect().size
	var ppm := view.y / cam.size
	# la cámara avanza: lo que flota se queda en su sitio del mundo
	var here := Vector2(world.focus_x, world.focus_z)
	if _last.x != INF and here.distance_to(_last) < 8.0:
		var d := here - _last
		var right := cam.global_transform.basis.x
		var down := Vector2(right.x, right.z).orthogonal() * -1.0
		_drift += Vector2(d.dot(Vector2(right.x, right.z)), d.dot(down) * cam.global_transform.basis.z.y) * ppm
		_drift = Vector2(fposmod(_drift.x, 65536.0), fposmod(_drift.y, 65536.0))
	_last = here
	var sky: Color = world.lights.sky_color(world.hora)
	var light := clampf(sky.get_luminance() * 1.1, 0.5, 1.0)
	var me := Vector3(world.focus_x - world.origin_x, world.wg.ground_h(world.focus_x, world.focus_z) + 0.8, world.focus_z - world.origin_z)
	var indoors := 0.3 if world.building._roofed(Vector2i(floori(world.focus_x), floori(world.focus_z)), me.y - 0.8) else 1.0
	var s := ppm / 48.0      # el tamaño acompaña al zoom
	s = clampf(s, 0.75, 1.5)
	var w: float = v["wind"]
	var common := {"area": view, "drift": _drift, "t": fposmod(_t, 3600.0), "light": light}
	var rain: float = v["rain"] * indoors
	_feed("rain", rain, common.merged({"vel": Vector2(-120.0 - 420.0 * w, 900.0 + 300.0 * w), "size": Vector2(2.0, 24.0) * s,
		"color_a": Color(0.74, 0.84, 1.0, 0.62), "color_b": Color(0.62, 0.74, 0.98, 0.42)}))
	_feed("splash", rain, common.merged({"size": Vector2(13.0, 7.0) * s,
		"color_a": Color(0.82, 0.90, 1.0, 0.7), "color_b": Color(0.82, 0.90, 1.0, 0.5)}))
	var blow: float = smoothstep(0.6, 1.0, w) if v["flakes"] > 0.7 else 0.0
	# en la ventisca la nieve vuela hacia donde sopla el viento de verdad (así se sabe contra qué se anda)
	var rt := Vector2(cam.global_transform.basis.x.x, cam.global_transform.basis.x.z)
	var wd: Vector2 = v["wind_dir"]
	var gust := Vector2(wd.dot(rt), wd.dot(rt.orthogonal() * -1.0) * cam.global_transform.basis.z.y) * 650.0 * blow
	_feed("flakes", v["flakes"] * indoors, common.merged({"vel": Vector2(-30.0 * (1.0 - blow), 75.0 + 60.0 * blow) + gust,
		"size": Vector2(4.0 + 6.0 * blow, 4.0) * s, "sway": 18.0 * (1.0 - blow) + 4.0,
		"color_a": Color(1, 1, 1, 0.95), "color_b": Color(0.86, 0.92, 1.0, 0.75)}))
	_feed("leaves", v["leaves"] * indoors * (0.55 + 0.45 * w), common.merged({"vel": Vector2(-35.0 - 160.0 * w, 55.0 + 30.0 * w),
		"size": Vector2(12.0, 9.0) * s, "sway": 30.0,
		"color_a": Color(0.92, 0.46, 0.10, 0.96), "color_b": Color(0.80, 0.22, 0.10, 0.96)}))
	_feed("petals", v["petals"] * indoors, common.merged({"vel": Vector2(-30.0 - 60.0 * w, 32.0), "size": Vector2(6.0, 5.0) * s,
		"sway": 26.0, "color_a": Color(1.0, 0.72, 0.85, 0.95), "color_b": Color(1.0, 0.96, 0.96, 0.95)}))
	_feed("motes", v["motes"] * indoors * (1.0 if light > 0.8 else 0.0), common.merged({"vel": Vector2(9.0, -12.0), "size": Vector2(3.0, 3.0) * s,
		"sway": 20.0, "color_a": Color(1.0, 0.92, 0.45, 0.8), "color_b": Color(1.0, 0.98, 0.72, 0.6)}))
	_update_veil(v, cam, view, ppm, me, clampf(sky.get_luminance() * 1.2, 0.4, 1.0))
	_update_flash(v, delta)

## `day` (0..1): de noche el velo general se aligera para no apagarlo todo (la niebla sigue cerrando lo lejano).
func _update_veil(v: Dictionary, cam: Camera3D, view: Vector2, ppm: float, me: Vector3, day: float) -> void:
	var col: Color = v["veil"]
	col.a *= day * day
	_veil.visible = col.a > 0.005 or v["veil_far"] > 0.005 or v["clouds"] > 0.005
	if not _veil.visible:
		return
	_veil.size = view
	var m: ShaderMaterial = _veil.material
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("far", v["veil_far"] * (day if v["state"] == "tormenta" else 1.0))
	m.set_shader_parameter("center", cam.unproject_position(me))
	m.set_shader_parameter("radius", v["sight"] * ppm)
	m.set_shader_parameter("clouds", v["clouds"] * day)
	m.set_shader_parameter("squash", clampf(cam.global_transform.basis.z.y, 0.2, 1.0))
	m.set_shader_parameter("drift", _drift)
	m.set_shader_parameter("t", fposmod(_t, 3600.0))

func _update_flash(v: Dictionary, delta: float) -> void:
	var fire: Variant = world.get("fire")
	if fire != null and fire != _fire and fire.has_signal("lightning"):
		_fire = fire
		fire.connect("lightning", lightning)
	if _fire == null and v["state"] == "tormenta":      # sin rayos de verdad todavía: relámpagos lejanos
		_next_bolt -= delta
		if _next_bolt <= 0.0:
			_next_bolt = randf_range(7.0, 18.0)
			lightning()
	_bolt = maxf(_bolt - delta, 0.0)
	_flash.visible = _bolt > 0.0
	if _flash.visible:
		_flash.size = get_viewport().get_visible_rect().size
		_flash.color.a = Settings.flash_alpha(0.45 * (_bolt / 0.45) * (1.0 if _bolt > 0.32 or _bolt < 0.24 else 0.2))
