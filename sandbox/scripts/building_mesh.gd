# © 2026 Byleem Codex.
class_name BuildingMesh
extends RefCounted
## Arte provisional de los bloques: prismas en 3D (cara superior clara, costados en sombra) con texturas
## pixel-art generadas en código a 24 px/m y filtro «nearest». Acumula geometría y la entrega en dos mallas
## (opaca y translúcida). Se sustituye pieza a pieza por los sprites «bloque_<pieza>_<material>» del pack.

const PX := 24
const SHADE := {"+y": 1.0, "+z": 0.8, "+x": 0.68, "-x": 0.62, "-z": 0.56}
const BASE := {"madera": Color8(176, 122, 72), "piedra": Color8(150, 150, 146), "ladrillo": Color8(184, 92, 66),
	"adobe": Color8(204, 164, 112), "tejado_madera": Color8(132, 82, 52), "tejado_piedra": Color8(96, 108, 126),
	"tejado_ladrillo": Color8(174, 70, 52), "tejado_adobe": Color8(196, 160, 78), "puerta": Color8(124, 76, 42),
	"vidrio": Color8(160, 214, 232)}

static var _tex: Dictionary = {}
static var _mats: Dictionary = {}

var _surf: Dictionary = {}       # [textura, translúcida] -> {v, uv, c}
var _tint := Color.WHITE
var _alpha := 1.0
var _turn := false               # textura girada 90° en las caras superiores
var _o := Vector3.ZERO           # centro de la base del bloque

# ------------------------------------------------------------------ texturas
static func _hash(x: int, y: int, s: int) -> float:
	var v := (x * 374761393 + y * 668265263 + s * 2246822519) & 0x7fffffff
	v = ((v ^ (v >> 13)) * 1274126177) & 0x7fffffff
	return float(v % 1000) / 1000.0

static func texture(name: String) -> ImageTexture:
	if _tex.has(name):
		return _tex[name]
	var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	var base: Color = BASE[name]
	for y in PX:
		for x in PX:
			var k := 0.0      # < 0 oscurece, > 0 aclara
			var n := _hash(x, y, name.hash() & 0xff)
			match name:
				"madera":      # tablones horizontales de 6 px con juntas alternas
					var row := y / 6
					k = (_hash(0, row, 3) - 0.5) * 0.18
					if y % 6 == 5 or x == (row * 11 + 5) % PX:
						k = -0.38
					elif y % 6 == 0:
						k += 0.12
					elif n > 0.88:
						k -= 0.14
				"piedra":      # sillares irregulares
					var row := y / 8
					var sx := (x + row * 5) % 12
					k = (_hash((x + row * 5) / 12 % 2, row, 7) - 0.5) * 0.24
					if y % 8 == 7 or sx == 11:
						k = -0.34
					elif y % 8 == 0 or sx == 0:
						k += 0.14
					elif n > 0.85:
						k -= 0.1
				"ladrillo":
					var row := y / 4
					var bx := (x + row % 2 * 4) % 8
					k = (_hash((x + row % 2 * 4) / 8 % 3, row, 9) - 0.5) * 0.24
					if y % 4 == 3 or bx == 7:
						k = 0.34
					elif y % 4 == 0:
						k += 0.08
				"adobe":
					k = (_hash(x / 3, y / 3, 5) - 0.5) * 0.12
					if n > 0.93:
						k = -0.22
					elif n < 0.05:
						k = 0.2
					if y % 12 == 11:
						k -= 0.16
				"puerta":      # tablas verticales
					k = (_hash(x / 6, 0, 2) - 0.5) * 0.18
					if x % 6 == 5:
						k = -0.36
					elif n > 0.9:
						k -= 0.12
				"vidrio":
					if (x + y) % PX in [8, 9, 12]:
						k = 0.55
				_:             # tejados: hileras de tejas
					var row := y / 6
					var sx := (x + row % 2 * 4) % 8
					k = (_hash((x + row % 2 * 4) / 8 % 3, row, 4) - 0.5) * 0.2
					if y % 6 == 5:
						k = -0.4
					elif y % 6 == 0:
						k += 0.18
					elif sx == 0:
						k -= 0.22
					if name == "tejado_adobe":     # paja
						k = (_hash(x, y / 6, 6) - 0.5) * 0.4 - (0.3 if y % 6 == 5 else 0.0)
			var c := base.lightened(k) if k > 0.0 else base.darkened(-k)
			img.set_pixel(x, y, c)
	_tex[name] = ImageTexture.create_from_image(img)
	return _tex[name]

static func _art_material(tex: Texture2D, translucent: bool, sprite: bool) -> StandardMaterial3D:
	var key := "%d|%s" % [tex.get_instance_id(), translucent]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = tex
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if translucent:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		elif sprite:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
		_mats[key] = m
	return _mats[key]

static func material(name: String, translucent: bool) -> StandardMaterial3D:
	var key := "%s|%s" % [name, translucent]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = texture(name)
		if translucent:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		else:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]

# ------------------------------------------------------------------ geometría
## Cara (cuadrilátero a-b-c-d en orden) con normal exterior n. UV en metros: la textura casa entre bloques.
func _face(tex: String, pts: Array, n: Vector3, shade: float) -> void:
	var glass := tex == "vidrio"
	var key := [tex, _alpha < 0.99 or glass]
	if not _surf.has(key):
		_surf[key] = {"v": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray()}
	var s: Dictionary = _surf[key]
	var col := Color(shade * _tint.r, shade * _tint.g, shade * _tint.b, _alpha * (0.6 if glass else 1.0) * _tint.a)
	var order := [0, 1, 2, 0, 2, 3]
	if (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(n) > 0.0:    # Godot: cara frontal en sentido horario
		order = [0, 2, 1, 0, 3, 2]
	for i in order:
		var p: Vector3 = pts[i]
		s["v"].append(_o + p)
		var w := _o + p
		var uv := Vector2(w.z, w.x) if _turn else Vector2(w.x, w.z)
		if absf(n.y) < 0.5:
			uv = Vector2(w.z if absf(n.x) > 0.5 else w.x, -p.y)
		s["uv"].append(uv)
		s["c"].append(col)

## Prisma entre a y b (relativos al centro de la base). La cara inferior no se ve nunca.
func box(tex: String, a: Vector3, b: Vector3, k: float = 1.0) -> void:
	_face(tex, [Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)], Vector3.UP, SHADE["+y"] * k)
	_face(tex, [Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)], Vector3(0, 0, 1), SHADE["+z"] * k)
	_face(tex, [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z)], Vector3(0, 0, -1), SHADE["-z"] * k)
	_face(tex, [Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z)], Vector3(1, 0, 0), SHADE["+x"] * k)
	_face(tex, [Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z)], Vector3(-1, 0, 0), SHADE["-x"] * k)

## Post central más brazos hacia los vecinos (máscara +x=1, -x=2, +z=4, -z=8), entre alturas y0 e y1.
func _arms(tex: String, mask: int, half: float, y0: float, y1: float, k: float = 1.0) -> void:
	var x0 := -0.5 if mask & 2 else -half
	var x1 := 0.5 if mask & 1 else half
	var z0 := -0.5 if mask & 8 else -half
	var z1 := 0.5 if mask & 4 else half
	if mask & 3:
		box(tex, Vector3(x0, y0, -half), Vector3(x1, y1, half), k)
	if mask & 4:
		box(tex, Vector3(-half, y0, half if mask & 3 else -half), Vector3(half, y1, z1), k)
	if mask & 8:
		box(tex, Vector3(-half, y0, z0), Vector3(half, y1, -half if mask & 7 else half), k)
	if mask == 0:
		box(tex, Vector3(-half, y0, -half), Vector3(half, y1, half), k)

## Cuña que sube 1 m hacia `u` (tejado inclinado): maciza, para cerrar los hastiales.
func _wedge(tex: String, u: Vector2i) -> void:
	var f := Vector3(u.x, 0, u.y)
	var r := Vector3(-u.y, 0, u.x)
	var low_a := -f * 0.5 - r * 0.5
	var low_b := -f * 0.5 + r * 0.5
	var hi_a := f * 0.5 - r * 0.5
	var hi_b := f * 0.5 + r * 0.5
	var up := Vector3.UP
	var lip := up * 0.08
	_face(tex, [low_a + lip, low_b + lip, hi_b + up, hi_a + up], (Vector3.UP - f).normalized(), 0.96 if u.y <= 0 else 0.84)
	for side in [[low_a, hi_a, -r], [low_b, hi_b, r]]:
		var n: Vector3 = side[2]
		var shade: float = SHADE["+z"] if n.z > 0.5 else (SHADE["+x"] if n.x > 0.5 else 0.6)
		_face(tex, [side[0], side[1], side[1] + up, side[0] + lip], n, shade * 0.9)
	_face(tex, [hi_a, hi_b, hi_b + up, hi_a + up], f, 0.55)
	_face(tex, [low_a, low_b, low_b + lip, low_a + lip], -f, 0.6)

## Añade un bloque. `o` es el centro de su base; alpha < 1 lo dibuja translúcido.
func add(b: Dictionary, mask: int, o: Vector3, alpha: float = 1.0, tint: Color = Color.WHITE, cap: bool = false, floor_tex: Texture2D = null) -> void:
	_o = o
	_alpha = alpha
	_tint = tint
	var m: String = b["m"]
	var piece: String = b["p"]
	var h := Building.THICK
	if b.has("d"):
		_defense(b, mask)
		return
	match piece:
		"suelo":
			_turn = true      # el suelo se distingue de los muros: tablas atravesadas y más oscuras
			box(m, Vector3(-0.5, -0.3, -0.5), Vector3(0.5, 0.0, 0.5), 0.6)
			if floor_tex != null:
				_top_quad(floor_tex, 0.004)
			_turn = false
		"muro":
			_arms(m, mask, h, -0.28, 1.0)
		"murete":
			_arms(m, mask, h, -0.28, 0.45)
			_arms(m, mask, h + 0.04, 0.45, 0.55, 1.1)
		"ventana":
			_arms(m, mask, h, -0.28, 0.25)
			_arms(m, mask, h, 0.82, 1.0)
			var alongx := (mask & 3) != 0
			var e := Vector3(1, 0, 0) if alongx else Vector3(0, 0, 1)
			var th := Vector3(0, 0, h) if alongx else Vector3(h, 0, 0)
			for side in [-0.5, 0.32]:        # jambas
				box(m, e * side - th + Vector3(0, 0.25, 0), e * (side + 0.18) + th + Vector3(0, 0.82, 0))
			box("vidrio", e * -0.32 - th * 0.2 + Vector3(0, 0.25, 0), e * 0.32 + th * 0.2 + Vector3(0, 0.82, 0))
			box("puerta", e * -0.03 - th * 0.4 + Vector3(0, 0.25, 0), e * 0.03 + th * 0.4 + Vector3(0, 0.82, 0))
		"puerta":
			var ax := mask == 3
			var e2 := Vector3(1, 0, 0) if ax else Vector3(0, 0, 1)
			var th2 := Vector3(0, 0, h) if ax else Vector3(h, 0, 0)
			var idx := int(b.get("top", 0))
			var top := idx == Building.DOOR_H - 1
			var y0 := 0.0 if idx > 0 else -0.28
			for side in [-0.5, 0.4]:
				box(m, e2 * side - th2 + Vector3(0, y0, 0), e2 * (side + 0.1) + th2 + Vector3(0, 1.0, 0), 0.9)
			if top:      # dintel: hueco de unos 2,1 m
				box(m, e2 * -0.4 - th2 + Vector3(0, 0.12, 0), e2 * 0.4 + th2 + Vector3(0, 1.0, 0))
			var ph := 0.12 if top else 1.0
			if b.get("o", false):       # abierta: girada 90° sobre la bisagra
				var f := th2.normalized()
				box("puerta", e2 * -0.4, e2 * -0.3 + f * 0.8 + Vector3(0, ph, 0))
			else:
				box("puerta", e2 * -0.4 - th2 * 0.35, e2 * 0.4 + th2 * 0.35 + Vector3(0, ph, 0))
				if idx == 0:      # pomo
					box("tejado_adobe", e2 * 0.2 - th2 * 0.6 + Vector3(0, 0.85, 0), e2 * 0.3 + th2 * 0.6 + Vector3(0, 0.95, 0), 1.15)
		"tejado":
			box("tejado_" + m, Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.18, 0.5))
		"tejado_inclinado":
			_wedge("tejado_" + m, Building.ROT_DIR[int(b.get("r", 0)) % 4])
		"escalera":
			var u: Vector2i = Building.ROT_DIR[int(b.get("r", 0)) % 4]
			var fw := Vector3(u.x, 0, u.y)
			var rt := Vector3(-u.y, 0, u.x) * 0.5
			for i in 4:
				var p0 := fw * (-0.5 + i * 0.25)
				var p1 := fw * (-0.25 + i * 0.25)
				var a := p0 - rt
				var c := p1 + rt
				box(m, Vector3(minf(a.x, c.x), 0.0, minf(a.z, c.z)), Vector3(maxf(a.x, c.x), 0.25 * (i + 1), maxf(a.z, c.z)),
					1.05 if i % 2 == 0 else 0.74)
		"poste":
			box(m, Vector3(-h, -0.28, -h), Vector3(h, 1.0, h))
			box(m, Vector3(-h - 0.05, 0.9, -h - 0.05), Vector3(h + 0.05, 1.0, h + 0.05), 1.1)
		"cerca":
			box(m, Vector3(-0.09, -0.28, -0.09), Vector3(0.09, 0.95, 0.09))
			for y in [0.3, 0.66]:
				_arms(m, mask, 0.04, y, y + 0.13, 0.92)
	if cap and piece in ["muro", "ventana", "puerta"]:      # remate claro en la coronación
		_arms(m, mask, h + 0.04, 0.94, 1.02, 1.25)

## Defensas provisionales: un nivel de la pieza (b["top"] dice cuál).
func _defense(b: Dictionary, mask: int) -> void:
	var idx := int(b.get("top", 0))
	var top := idx == Building.height_of(b) - 1
	var y0 := 0.0 if idx > 0 else -0.28
	var ax := Vector3(1, 0, 0) if mask & 3 else Vector3(0, 0, 1)
	var th := Vector3(ax.z, 0, ax.x)
	match String(b["d"]):
		"empalizada":
			var y1 := 0.72 if top else 1.0
			for u in _line(mask):
				var c := Vector3(u.x, 0, u.y)
				box("madera", c + Vector3(-0.11, y0, -0.11), c + Vector3(0.11, y1, 0.11), 1.0 if int(u.x * 8 + u.y * 8) % 2 == 0 else 0.82)
				if top:      # punta afilada
					box("madera", c + Vector3(-0.07, y1, -0.07), c + Vector3(0.07, 0.87, 0.07), 1.15)
					box("madera", c + Vector3(-0.03, 0.87, -0.03), c + Vector3(0.03, 1.0, 0.03), 1.25)
			if not top:
				_arms("puerta", mask, 0.14, 0.55, 0.67)
		"muro_adarve":
			_arms("piedra", mask, 0.36, y0, 0.9 if top else 1.0)
			if top:      # suelo del adarve y almenas a los dos lados
				box("piedra", Vector3(-0.5, 0.88, -0.5), Vector3(0.5, 1.0, 0.5), 0.9)
				for side in [-0.42, 0.42]:
					for along in [-0.3, 0.2]:
						var p0: Vector3 = ax * along + th * side
						box("piedra", p0 - th * 0.08 + Vector3(0, 1.0, 0), p0 + ax * 0.22 + th * 0.08 + Vector3(0, 1.35, 0), 1.1)
		"porton", "porton_reforzado":
			var iron: bool = b["d"] == "porton_reforzado"
			for side in [-0.5, 0.36]:
				box("madera", ax * side - th * 0.3 + Vector3(0, y0, 0), ax * (side + 0.14) + th * 0.3 + Vector3(0, 1.0, 0), 0.85)
			if top:
				box("madera", ax * -0.36 - th * 0.3 + Vector3(0, 0.4, 0), ax * 0.36 + th * 0.3 + Vector3(0, 0.8, 0), 0.9)
			var ph := 0.4 if top else 1.0
			if b.get("o", false):
				box("puerta", ax * -0.36, ax * -0.24 + th * 0.75 + Vector3(0, ph, 0))
				return
			box("puerta", ax * -0.36 - th * 0.12 + Vector3(0, y0, 0), ax * 0.36 + th * 0.12 + Vector3(0, ph, 0))
			if iron:      # flejes de hierro
				for y in ([0.15] if top else [0.2, 0.75]):
					box("piedra", ax * -0.37 - th * 0.15 + Vector3(0, y, 0), ax * 0.37 + th * 0.15 + Vector3(0, y + 0.1, 0), 0.55)
			if idx == 0:      # la tranca
				box("madera", ax * -0.46 - th * 0.34 + Vector3(0, 0.82, 0), ax * 0.46 + th * 0.34 + Vector3(0, 1.0, 0), 1.3)
		"campanario":
			for x in [-0.42, 0.28]:
				for z in [-0.42, 0.28]:
					box("madera", Vector3(x, y0, z), Vector3(x + 0.14, 1.0, z + 0.14), 0.95)
			if not top:
				box("madera", Vector3(-0.42, 0.82, -0.42), Vector3(0.42, 0.9, -0.34), 0.8)
				box("madera", Vector3(-0.42, 0.82, 0.34), Vector3(0.42, 0.9, 0.42), 0.8)
			else:      # plataforma, campana y tejadillo
				box("madera", Vector3(-0.5, 0.9, -0.5), Vector3(0.5, 1.0, 0.5), 1.05)
				for x in [-0.45, 0.37]:
					box("madera", Vector3(x, 1.0, -0.06), Vector3(x + 0.08, 1.9, 0.06))
				box("tejado_adobe", Vector3(-0.2, 1.3, -0.2), Vector3(0.2, 1.55, 0.2), 1.25)
				box("tejado_adobe", Vector3(-0.12, 1.55, -0.12), Vector3(0.12, 1.72, 0.12), 1.4)
				box("tejado_madera", Vector3(-0.55, 1.9, -0.55), Vector3(0.55, 2.02, 0.55))
				box("tejado_madera", Vector3(-0.3, 2.02, -0.3), Vector3(0.3, 2.18, 0.3), 1.1)
		"torre_piedra":
			box("piedra", Vector3(-0.46, y0, -0.46), Vector3(0.46, 1.0, 0.46))
			if idx == 2:      # saeteras
				box("puerta", Vector3(-0.05, 0.3, 0.46), Vector3(0.05, 0.8, 0.47), 0.3)
				box("puerta", Vector3(0.46, 0.3, -0.05), Vector3(0.47, 0.8, 0.05), 0.3)
			if top:
				box("piedra", Vector3(-0.62, 0.82, -0.62), Vector3(0.62, 1.0, 0.62), 1.05)
				for x in [-0.62, -0.12, 0.38]:
					for z in [-0.62, -0.12, 0.38]:
						if x != -0.12 or z != -0.12:
							box("piedra", Vector3(x, 1.0, z), Vector3(x + 0.24, 1.35, z + 0.24), 1.15)
		"foso":
			box("tejado_madera", Vector3(-0.5, -0.2, -0.5), Vector3(0.5, 0.03, 0.5), 0.3)
			for z in [-0.5, 0.4]:
				box("adobe", Vector3(-0.5, 0.0, z), Vector3(0.5, 0.07, z + 0.1), 0.75)
		"estacas":
			for x in [-0.34, 0.0, 0.34]:
				for z in [-0.28, 0.2]:
					var c := Vector3(x + (0.1 if z > 0.0 else -0.05), 0.0, z)
					box("madera", c + Vector3(-0.06, -0.2, -0.06), c + Vector3(0.06, 0.3, 0.06))
					box("madera", c + Vector3(-0.025, 0.3, -0.025), c + Vector3(0.025, 0.55, 0.025), 1.3)
		"trampa_lazo":
			for e in [[-0.3, -0.3, 0.3, -0.24], [-0.3, 0.24, 0.3, 0.3], [-0.3, -0.24, -0.24, 0.24], [0.24, -0.24, 0.3, 0.24]]:
				box("adobe", Vector3(e[0], 0.0, e[1]), Vector3(e[2], 0.06, e[3]), 1.2)
			box("adobe", Vector3(0.28, 0.0, -0.03), Vector3(0.48, 0.05, 0.03))
			box("madera", Vector3(0.42, -0.1, -0.05), Vector3(0.5, 0.25, 0.05))
		"cepo":
			box("piedra", Vector3(-0.3, 0.0, -0.04), Vector3(0.3, 0.05, 0.04), 0.5)
			for z in [-0.28, 0.2]:
				box("piedra", Vector3(-0.3, 0.0, z), Vector3(0.3, 0.07, z + 0.08), 0.6)
				for i in 5:
					box("piedra", Vector3(-0.28 + i * 0.13, 0.07, z + 0.02), Vector3(-0.23 + i * 0.13, 0.17, z + 0.06), 1.1)

## Puntos (x, z) de los troncos de un tramo según sus vecinos.
static func _line(mask: int) -> Array:
	var res: Array = [Vector2.ZERO]
	for i in 4:
		if mask & (1 << i):
			var u := Vector2(Building.DIR4[i])
			res.append(u * 0.22)
			res.append(u * 0.42)
	return res

## Grietas de una pieza dañada (nivel 1 o 2) sobre las cuatro caras.
func cracks(b: Dictionary, mask: int, level: int) -> void:
	var half := 0.13 if Building.id_of(b) in ["empalizada", "cerca", "puerta", "porton", "porton_reforzado"] else 0.27
	if Building.id_of(b) == "campanario":
		half = 0.44
	var zig := [[-0.04, 0.82], [0.05, 0.68], [-0.02, 0.54], [0.07, 0.42], [0.0, 0.28]]
	for f in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var r := Vector3(f.z, 0, -f.x)
		for start in ([0.0] if level < 2 else [-0.28, 0.24]):
			for z in zig:
				var c: Vector3 = f * (half + 0.02) + r * (z[0] + start) + Vector3(0, z[1], 0)
				box("puerta", c - r.abs() * 0.025 - f.abs() * 0.012, c + r.abs() * 0.025 + f.abs() * 0.012 + Vector3(0, 0.15, 0), 0.35)

static var _cracks: Dictionary = {}

static func crack_texture(level: int) -> ImageTexture:
	if not _cracks.has(level):
		var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
		for start in ([11] if level < 2 else [5, 16]):
			var x: int = start
			for y in range(3, 22):
				x = clampi(x + [-1, 0, 1, 1, -1, 0][(y * 7 + start) % 6], 0, PX - 2)
				for dx in level:
					img.set_pixel(x + dx, y, Color(0.1, 0.06, 0.04, 1.0))
		_cracks[level] = ImageTexture.create_from_image(img)
	return _cracks[level]

## Cara superior de la casilla con una textura cenital propia (suelo del pack).
func _top_quad(tex: Texture2D, y: float) -> void:
	var key := [tex, _alpha < 0.99]
	if not _surf.has(key):
		_surf[key] = {"v": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray()}
	var pts := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		_surf[key]["v"].append(_o + Vector3(pts[i].x - 0.5, y, pts[i].y - 0.5))
		_surf[key]["uv"].append(pts[i])
		_surf[key]["c"].append(Color(0.85 * _tint.r, 0.85 * _tint.g, 0.85 * _tint.b, _alpha))

## Fotograma de una hoja del pack, ya proyectado: plano de cara a la cámara apoyado en `anchor` (centro del
## borde de delante de la casilla), subido `lift` píxeles en pantalla y adelantado `bias` m para el orden.
func billboard(tex: Texture2D, region: Rect2, anchor: Vector3, lift: float, yaw: float, pitch: float, alpha: float, bias: float) -> void:
	var key := [tex, alpha < 0.99]
	if not _surf.has(key):
		_surf[key] = {"v": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray(), "art": true}
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var up := Vector3(-sin(yaw) * sin(pitch), cos(pitch), -cos(yaw) * sin(pitch))
	var toward := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var base := anchor + up * (lift / float(PX)) + toward * bias
	var hw := region.size.x / 2.0 / PX
	var h := region.size.y / PX
	var size := tex.get_size()
	var u0 := region.position / size
	var u1 := region.end / size
	var pts := [base - right * hw + up * h, base + right * hw + up * h, base + right * hw, base - right * hw]
	var uvs := [u0, Vector2(u1.x, u0.y), u1, Vector2(u0.x, u1.y)]
	for i in [0, 1, 2, 0, 2, 3]:
		_surf[key]["v"].append(pts[i])
		_surf[key]["uv"].append(uvs[i])
		_surf[key]["c"].append(Color(1, 1, 1, alpha))

## Crea las mallas acumuladas como hijas de `parent`.
func commit(parent: Node3D) -> void:
	for translucent in [false, true]:
		var mesh := ArrayMesh.new()
		for key in _surf:
			if key[1] != translucent:
				continue
			var s: Dictionary = _surf[key]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = s["v"]
			arr[Mesh.ARRAY_TEX_UV] = s["uv"]
			arr[Mesh.ARRAY_COLOR] = s["c"]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mat: StandardMaterial3D = material(key[0], translucent) if key[0] is String else _art_material(key[0], translucent, s.has("art"))
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		if mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
