# © 2026 Byleem Codex.
extends Node
## Cómo se ven la estación y el tiempo (hijo de World). Solo dibujo: el diseño de los sprites no cambia, solo el color
## y la capa de nieve, con sombreadores sobre el mismo pack. `values` son los parámetros de dibujo de ahora (también
## sin pantalla, para las pruebas); con pantalla se llevan a los sombreadores y a las partículas (particulas.gd).

const Particulas := preload("res://scripts/weather/particulas.gd")

## Nieve en el suelo en invierno, por zona.
const SNOW := {"templada": 0.9, "fria": 1.0, "montana": 1.0, "pantano": 0.6, "costa": 0.25, "seca": 0.0}
const FADE := 0.8             # parte del cambio que se hace por segundo
## Velo del cielo por estado: color, opacidad general, opacidad lejos del jugador, vista (m) y sombras de nube.
const VEIL := {
	"despejado": [Color(0.5, 0.55, 0.65), 0.0, 0.0, 30.0, 0.0],
	"nublado": [Color(0.40, 0.45, 0.55), 0.18, 0.18, 30.0, 0.34],
	"lluvia": [Color(0.24, 0.32, 0.48), 0.24, 0.30, 16.0, 0.20],
	"tormenta": [Color(0.09, 0.11, 0.22), 0.40, 0.50, 14.0, 0.28],
	"niebla": [Color(0.74, 0.78, 0.82), 0.16, 0.93, 8.0, 0.0],
	"nieve": [Color(0.70, 0.76, 0.86), 0.10, 0.28, 16.0, 0.06],
	"ventisca": [Color(0.82, 0.87, 0.95), 0.22, 0.95, 6.0, 0.0],
}

const HEAD := """
global uniform vec4 estilo_estacion;    // pesos: primavera, verano, otoño, invierno
global uniform float estilo_nieve;
global uniform vec2 estilo_origen;

float azar(vec2 p) {
	p = mod(p, 1024.0);
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1, 0)), f.x), mix(azar(i + vec2(0, 1)), azar(i + vec2(1, 1)), f.x), f.y);
}
vec3 a_hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}
vec3 a_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
float luz(vec3 c) {
	return dot(c, vec3(0.3, 0.55, 0.15));
}
float es_verde(vec3 h) {
	return step(0.16, h.x) * step(h.x, 0.47) * step(0.16, h.y);
}
"""

## Árboles, matas, hierbas, rocas y cultivos. `clase`: ver _kind_of().
const PROP := """
shader_type spatial;
render_mode unshaded, cull_disabled;
%s
uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform int clase = 0;
uniform float hundido = 0.0;    // cuánto adelanta SpriteActor el dibujo hacia la cámara
varying flat float variante;

void vertex() {
	// el pie del prop (sin el adelanto), para que su color no cambie al girar la cámara
	vec3 pie = MODEL_MATRIX[3].xyz - INV_VIEW_MATRIX[2].xyz * hundido;
	variante = azar(floor((pie.xz + estilo_origen) * 4.0 + 0.5));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a * COLOR.a < %s) {
		discard;
	}
	vec3 c = t.rgb;
	vec3 h = a_hsv(c);
	float verde = es_verde(h);
	vec2 tam = vec2(textureSize(tex, 0));
	vec2 px = floor(UV * tam);
	if (clase != 6) {
		// primavera: hojas tiernas y flores en una parte de los árboles y matas
		float p = estilo_estacion.x;
		if (p > 0.0 && verde > 0.5) {
			vec3 n = a_rgb(vec3(h.x - 0.035, h.y * 1.02, min(1.0, h.z * 1.16)));
			if ((clase == 0 || clase == 2) && variante < 0.6) {
				vec2 q = floor(px / 3.0);
				if (azar(q + variante * 97.0) > 0.80 && h.z > 0.3) {
					n = variante < 0.3 ? vec3(1.0, 0.68, 0.82) : vec3(1.0, 0.96, 0.90);
					n *= azar(px) > 0.5 ? 1.0 : 0.86;
				}
			}
			c = mix(c, n, p);
		}
		// otoño: ocres, naranjas y rojos; las coníferas solo se apagan un poco
		float o = estilo_estacion.z;
		if (o > 0.0 && verde > 0.5) {
			vec3 n;
			if (clase == 1) {
				n = a_rgb(vec3(h.x - 0.07, h.y * 0.85, h.z * 0.95));
			} else if (clase == 3 || clase == 5) {
				n = a_rgb(vec3(0.12 + (h.x - 0.3) * 0.2, h.y * 0.85, min(1.0, h.z * 1.05)));
			} else {
				float tono = variante < 0.3 ? 0.012 : (variante < 0.6 ? 0.070 : (variante < 0.85 ? 0.125 : 0.042));
				n = a_rgb(vec3(tono + (h.x - 0.3) * 0.22, min(1.0, h.y * 1.18), min(1.0, h.z * 1.22)));
			}
			c = mix(c, n, o);
		}
		// invierno: todo apagado y frío
		float w = estilo_estacion.w;
		if (w > 0.0) {
			float g = luz(c);
			float quita = clase == 4 ? 0.3 : (verde > 0.5 ? 0.72 : 0.45);
			vec3 n = mix(c, vec3(g), quita) * (verde > 0.5 ? vec3(0.80, 0.84, 0.92) : vec3(0.90, 0.93, 1.02));
			c = mix(c, n, w);
		}
		// capa de nieve: en el filo de arriba y sobre las partes iluminadas de cada mata de hojas
		if (estilo_nieve > 0.0) {
			vec2 d = 1.0 / tam;
			float arriba = texture(tex, UV - vec2(0.0, d.y * 3.0)).a;
			float encima = luz(texture(tex, UV - vec2(0.0, d.y * 4.0)).rgb);
			float mata = ruido(px / 5.0 + variante * 31.0);
			float copo = 0.0;
			if (arriba < 0.5) {
				copo = 1.0;
			} else if (clase != 3 && luz(t.rgb) > encima + 0.035 && mata > 0.30) {
				copo = 1.0;
			} else if (clase != 4 && verde > 0.5 && mata > 0.66) {
				copo = 0.9;
			} else if (clase == 4 && texture(tex, UV - vec2(0.0, d.y * 7.0)).a < 0.5 && mata > 0.35) {
				copo = 0.9;
			}
			vec3 blanco = mix(vec3(0.72, 0.80, 0.93), vec3(0.96, 0.98, 1.0), clamp(luz(t.rgb) * 1.9 + (arriba < 0.5 ? 0.4 : 0.0), 0.0, 1.0));
			c = mix(c, blanco, copo * estilo_nieve);
		}
	}
	ALBEDO = c * COLOR.rgb;
	%s
}
"""

## Suelo y acantilados.
const LAND := """
shader_type spatial;
render_mode unshaded, cull_disabled;
%s
uniform sampler2D tex : source_color, filter_nearest, %s;
uniform float capa = 1.0;    // cuánta nieve se le queda
varying vec3 sitio;

void vertex() {
	sitio = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(tex, UV) * COLOR;
	%s
	vec3 c = t.rgb;
	vec3 h = a_hsv(c);
	float verde = es_verde(h);
	// píxel de arte en coordenadas del mundo (24 por metro)
	vec2 px = floor((sitio.xz + estilo_origen) * 24.0 + vec2(0.0, -floor(sitio.y * 24.0)));
	float mancha = ruido(px / 70.0);

	float p = estilo_estacion.x;
	if (p > 0.0 && verde > 0.5) {
		vec3 n = a_rgb(vec3(h.x - 0.012, h.y * 1.06, min(1.0, h.z * 1.12)));
		vec2 q = floor(px / 5.0);
		float r = azar(q);
		vec2 en = mod(px, 5.0) - 2.0;
		if (r > 0.94 - 0.06 * step(0.55, mancha) && abs(en.x) + abs(en.y) <= 1.0) {
			n = fract(r * 37.0) < 0.4 ? vec3(1.0, 0.66, 0.80) : (fract(r * 37.0) < 0.75 ? vec3(0.98, 0.98, 0.94) : vec3(1.0, 0.86, 0.30));
			if (en == vec2(0.0)) {
				n = vec3(0.98, 0.76, 0.20);
			}
		}
		c = mix(c, n, p);
	}
	float v = estilo_estacion.y;
	if (v > 0.0) {
		vec3 n = verde > 0.5 ? a_rgb(vec3(h.x - 0.022 * step(0.5, mancha) - 0.012, h.y, min(1.0, h.z * 1.05))) : c;
		c = mix(c, n * vec3(1.04, 1.0, 0.94), v);
	}
	float o = estilo_estacion.z;
	if (o > 0.0) {
		vec3 n = c * vec3(1.05, 0.97, 0.90);
		if (verde > 0.5) {
			n = a_rgb(vec3(mix(0.085, 0.14, mancha) + (h.x - 0.3) * 0.2, h.y * 0.92, min(1.0, h.z * 1.10)));
		}
		// hojas caídas, en montones
		vec2 q = floor((px + vec2(mod(floor(px.y / 2.0), 3.0), 0.0)) / vec2(3.0, 2.0));
		float r = azar(q + 11.0);
		if (r > 0.985 - 0.17 * smoothstep(0.42, 0.75, ruido(px / 34.0 + 7.0)) && capa > 0.5) {
			float s = fract(r * 71.0);
			n = s < 0.33 ? vec3(0.80, 0.27, 0.10) : (s < 0.66 ? vec3(0.93, 0.55, 0.12) : vec3(0.55, 0.30, 0.13));
		}
		c = mix(c, n, o);
	}
	float w = estilo_estacion.w;
	if (w > 0.0) {
		c = mix(c, mix(c, vec3(luz(c)), 0.5) * vec3(0.92, 0.95, 1.04), w);
	}
	if (estilo_nieve > 0.0 && capa > 0.0) {
		float g = luz(t.rgb);
		float borde = ruido(px / 9.0) * 0.55 + ruido(px / 41.0) * 0.45;
		// quedan calvas pequeñas de hierba; en la tierra de los caminos la nieve cuaja menos
		float tierra = step(h.x, 0.13) * step(0.28, h.y);
		float cubre = smoothstep(0.16, 0.24, borde) * (1.0 - 0.55 * tierra) * capa * estilo_nieve;
		vec3 blanco = mix(vec3(0.76, 0.83, 0.94), vec3(0.93, 0.96, 1.0), smoothstep(0.35, 0.62, ruido(px / 26.0 + 3.0)));
		blanco *= 0.94 + 0.16 * clamp(g - 0.3, -0.3, 0.4);
		if (azar(px) > 0.996) {
			blanco = vec3(1.0);
		}
		c = mix(c, blanco, cubre * 0.94);
	}
	ALBEDO = c;
}
"""

## Nieve sobre los tejados: segunda pasada encima del mismo dibujo.
const ROOF := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
%s
uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
varying vec3 sitio;

void vertex() {
	sitio = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a < 0.5 || estilo_nieve <= 0.0) {
		discard;
	}
	float g = luz(t.rgb);
	vec2 px = floor(vec2(sitio.x + estilo_origen.x, sitio.z + estilo_origen.y - sitio.y) * 24.0);
	// manto casi continuo: debajo se adivinan las hileras y asoma alguna calva
	float manto = ruido(px / 16.0) * 0.6 + ruido(px / 5.0) * 0.4;
	ALBEDO = mix(vec3(0.76, 0.83, 0.95), vec3(0.96, 0.98, 1.0), clamp(g * 0.9 + manto * 0.7 - 0.15, 0.0, 1.0));
	ALPHA = estilo_nieve * COLOR.a * (manto < 0.26 ? 0.5 : (g < 0.2 ? 0.7 : 0.95));
}
"""

static var _globals := false
static var _shaders: Dictionary = {}

var world: World
var values := {"season": Vector4(0, 1, 0, 0), "snow": 0.0, "veil": Color(0, 0, 0, 0), "veil_far": 0.0,
	"sight": 30.0, "clouds": 0.0, "rain": 0.0, "flakes": 0.0, "wind": 0.0, "leaves": 0.0, "petals": 0.0, "motes": 0.0,
	"state": "despejado", "wind_dir": Vector2.RIGHT}

var _prop_mats: Dictionary = {}    # sprite -> [opaco, translúcido]
var _land_mats: Dictionary = {}    # material del mundo -> con estación
var _roof_mat: Dictionary = {}     # textura -> pasada de nieve
var _roof_on := false
var _roof_t := 0.0
var _fx: Node
var _first := true
var _open := true              # si la última vez se miraba a cielo abierto

func _init() -> void:
	_add_globals()

static func _add_globals() -> void:
	if _globals:
		return
	_globals = true
	RenderingServer.global_shader_parameter_add("estilo_estacion", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 1, 0, 0))
	RenderingServer.global_shader_parameter_add("estilo_nieve", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	RenderingServer.global_shader_parameter_add("estilo_origen", RenderingServer.GLOBAL_VAR_TYPE_VEC2, Vector2.ZERO)

static func _shader(key: String, code: Callable) -> Shader:
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = code.call()
		_shaders[key] = s
	return _shaders[key]

# ------------------------------------------------------------------ parámetros de dibujo
## Lo que toca dibujar con esa estación, estado, zona y viento. Función pura.
static func target(season: int, state: String, zone: String, wind: int) -> Dictionary:
	var w := Vector4.ZERO
	w[season] = 1.0
	var snow: float = float(SNOW.get(zone, 0.9)) if season == 3 else 0.0
	if season != 3 and zone == "fria" and state in ["nieve", "ventisca"]:
		snow = 0.5
	var v: Array = VEIL.get(state, VEIL["despejado"])
	var col: Color = v[0]
	var fair := state in ["despejado", "nublado"]
	return {"season": w, "snow": snow, "veil": Color(col.r, col.g, col.b, v[1]), "veil_far": float(v[2]),
		"sight": float(v[3]), "clouds": float(v[4]),
		"rain": {"lluvia": 0.55, "tormenta": 1.0}.get(state, 0.0),
		"flakes": {"nieve": 0.65, "ventisca": 1.0}.get(state, 0.0),
		"wind": maxf(wind / 3.0, {"tormenta": 0.7, "ventisca": 1.0}.get(state, 0.0)),
		"leaves": 1.0 if season == 2 and state != "ventisca" else 0.0,
		"petals": 1.0 if season == 0 and fair else 0.0,
		"motes": 1.0 if season == 1 and state == "despejado" else 0.0,
		"state": state}

## Acerca los valores a lo que toca ahora (k = 1: de golpe) y los lleva a los sombreadores.
func refresh(k: float = 1.0) -> void:
	var x := world.focus_x
	var z := world.focus_z
	var to := target(world.sky.season_at(x, z), world.sky.state(x, z), world.sky.zone(x, z), world.sky.wind(x, z))
	var open := world.sky.outdoors(x, z)
	if not open:      # sin cielo: ni color de estación, ni nieve, ni nada que caiga o flote
		to.merge({"season": Vector4.ZERO, "snow": 0.0, "leaves": 0.0, "petals": 0.0, "motes": 0.0}, true)
	if open != _open:      # al cambiar de plano no se arrastra lo de antes
		_open = open
		k = 1.0
	for key in to:
		var a: Variant = values[key]
		var b: Variant = to[key]
		if k >= 1.0 or key == "state":
			values[key] = b
		elif a is float:
			values[key] = move_toward(a, b, k * (maxf(absf(b - a), 1.0) if key == "sight" else 1.0))
		else:
			values[key] = a.lerp(b, k)
	values["wind_dir"] = world.sky.wind_dir(x, z)
	RenderingServer.global_shader_parameter_set("estilo_estacion", values["season"])
	RenderingServer.global_shader_parameter_set("estilo_nieve", values["snow"])
	RenderingServer.global_shader_parameter_set("estilo_origen",
		Vector2(fposmod(world.origin_x, 1024.0), fposmod(world.origin_z, 1024.0)))

func _process(delta: float) -> void:
	if world == null or not world.started:
		_first = true
		if _fx != null:
			_fx.hide_all()
		return
	refresh(1.0 if _first else delta * FADE)
	_first = false
	_roof_t -= delta
	if _roof_t <= 0.0:
		_roof_t = 0.25
		_update_roofs()
	var main := world.get_parent()
	if main == null or main.get("render_enabled") != true:
		return
	if _fx == null:
		_fx = Particulas.new()
		_fx.world = world
		add_child(_fx)
	_fx.update(values, delta)

# ------------------------------------------------------------------ props
static func _kind_of(info: Dictionary) -> int:
	var cat := String(info.get("category", ""))
	var id := String(info["id"])
	if id.contains("snowy"):
		return 6      # ya viene nevado en el pack
	match cat:
		"naturaleza/arboles":
			for tag in ["conífera", "palmera", "ciprés", "olivo", "selva"]:
				if info.get("tags", []).has(tag):
					return 1
			return 0
		"naturaleza/arbustos":
			return 2
		"naturaleza/flores", "naturaleza/hierbas":
			return 4 if id == "nat_pebbles" else 3
		"naturaleza/rocas", "naturaleza/minerales":
			return 4
		"naturaleza/cultivos":
			return 5
	return -1

## Da a un actor de la naturaleza su material con estación (los demás no se tocan).
func dress(a: SpriteActor) -> void:
	var kind := _kind_of(a.info)
	if kind < 0 or a.layered:
		return
	if not _prop_mats.has(a.sprite_id):
		var pair: Array = []
		for blend in [false, true]:
			var sh := _shader("prop%s" % blend, func(): return PROP % [HEAD, "0.004" if blend else "0.5",
				"ALPHA = t.a * COLOR.a;" if blend else ""])
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("tex", a.info["tex"])
			m.set_shader_parameter("clase", kind)
			m.set_shader_parameter("hundido", minf(a._sink * 1.25 + 0.05, 0.8))
			pair.append(m)
		_prop_mats[a.sprite_id] = pair
	a.spr.material_override = _prop_mats[a.sprite_id][0]
	a.set_meta("estilo", _prop_mats[a.sprite_id])

## El prop que tapa al jugador (o se desvanece) usa el material translúcido.
static func sync(a: SpriteActor) -> void:
	var clear := a.spr.modulate.a < 0.999
	if clear != a.spr.has_meta("claro") and a.has_meta("estilo"):
		a.spr.material_override = a.get_meta("estilo")[1 if clear else 0]
		if clear:
			a.spr.set_meta("claro", true)
		else:
			a.spr.remove_meta("claro")

# ------------------------------------------------------------------ suelo y acantilados
## Al arrancar un mundo los materiales del anterior ya no valen: sin soltarlos se acumulaban en cada entrada.
func forget_land() -> void:
	_land_mats.clear()

## Material de una superficie de terreno ("ground", "ground_alpha" o "cl:parte") con estación y nieve.
func land(m: StandardMaterial3D, role: String) -> Material:
	var ground := role.begins_with("ground")
	if not ground and _land_mats.has(m):
		return _land_mats[m]
	var mode := 0
	if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
		mode = 2
	elif m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		mode = 1
	var repeat := m.texture_repeat
	var alpha: String = ["", "if (t.a < 0.45) { discard; }", "ALPHA = t.a;"][mode]
	var res := ShaderMaterial.new()
	res.shader = _shader("land%d%s" % [mode, repeat], func(): return LAND % [HEAD,
		"repeat_enable" if repeat else "repeat_disable", alpha])
	res.set_shader_parameter("tex", m.albedo_texture)
	res.set_shader_parameter("capa", {"cl:body": 0.15, "cl:foot": 0.5, "cl:lip": 0.75}.get(role, 1.0))
	res.render_priority = m.render_priority
	if not ground:      # los del suelo son uno por chunk: se van con él
		_land_mats[m] = res
	return res

# ------------------------------------------------------------------ tejados
func _update_roofs() -> void:
	var on: bool = values["snow"] > 0.01
	if not on and not _roof_on:
		return
	_roof_on = on
	var sheets: Dictionary = world.building.sheets()
	var list: Array = []      # [material del tejado, textura]
	for id in sheets:
		if String(id).begins_with("bloque_tejado"):
			for tr in [false, true]:
				list.append([BuildingMesh._art_material(sheets[id]["tex"], tr, true), sheets[id]["tex"]])
	for m in Building.MATERIALS:      # prismas (vista girada o sin arte)
		for tr in [false, true]:
			var mat := BuildingMesh.material("tejado_" + m, tr)
			list.append([mat, mat.albedo_texture])
	for e in list:
		if not _roof_mat.has(e[1]):
			var sm := ShaderMaterial.new()
			sm.shader = _shader("roof", func(): return ROOF % HEAD)
			sm.set_shader_parameter("tex", e[1])
			sm.render_priority = 1
			_roof_mat[e[1]] = sm
		e[0].next_pass = _roof_mat[e[1]] if on else null
