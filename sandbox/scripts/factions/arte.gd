# © 2026 Byleem Codex.
class_name FactionArt
extends RefCounted
## Dibujos en código de la etapa 7: estandarte, tienda, figuras, cacharros, carreta y puesto de fiesta. Cada uno
## es un modelo de cajas y caras que se proyecta a 8 vistas (con la inclinación de la cámara del pack) y sale como
## ficha de SpriteActor. Se hace una vez y se guarda.

const PPM := 24.0
const COLORES := {   # id -> [ropa, claro, piel de la lona]
	"rastrojeros": [Color("b5522a"), Color("e0a13c"), Color("8c6a45")],
	"rio": [Color("2a7fae"), Color("9fe0d6"), Color("5d8f92")],
	"grises": [Color("6d7486"), Color("d9dde6"), Color("55565f")],
}
const MADERA := Color("8a5a30")
const CLARA := Color("c08f55")
const HIERRO := Color("4a4d55")
const PIEL := Color("d9a47a")

static var _cache: Dictionary = {}

static func color(faction: String) -> Color:
	return COLORES.get(faction, COLORES["rastrojeros"])[0]

static func ready(what: String, faction: String = "") -> bool:
	return _cache.has(what + "|" + faction)

## Ficha de "estandarte", "tienda", "figura_<0..3>", "enseres", "banderin" (con facción), "carreta" o "puesto".
static func info(what: String, faction: String = "") -> Dictionary:
	var key := what + "|" + faction
	if _cache.has(key):
		return _cache[key]
	var anims: Dictionary = {}       # nombre -> [fotograma = lista de caras]
	var c: Array = COLORES.get(faction, COLORES["rastrojeros"])
	if what == "carreta":
		anims = {"lleno": [_carreta(true, 0), _carreta(true, 1)], "vacio": [_carreta(false, 0)]}
	elif what == "puesto":
		anims = {"idle": [_puesto()]}
	elif what == "estandarte":
		anims = {"idle": [_estandarte(faction, c, 0), _estandarte(faction, c, 1)]}
	elif what == "tienda":
		anims = {"idle": [_tienda(faction, c)]}
	elif what == "enseres":
		anims = {"idle": [_enseres(faction, c)]}
	elif what == "banderin":
		anims = {"idle": [_banderin(c)]}
	elif what.begins_with("figura_"):
		var n := int(what.get_slice("_", 1))
		anims = {"idle": [_figura(faction, c, n, 0), _figura(faction, c, n, 1)]}
		for faces in anims["idle"]:      # a la talla de los demás personajes
			for q in faces:
				for i in q[0].size():
					q[0][i] *= 0.8
	_cache[key] = _sheet(what + "_" + faction, anims, 2.0 if what != "carreta" else 4.0)
	return _cache[key]

# ------------------------------------------------------------------ piezas
static func _quad(f: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	f.append([[a, b, c, d], col])

static func _box(f: Array, at: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	var p: Array = []
	for i in 8:
		p.append(at + Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for q in [[2, 3, 7, 6], [0, 1, 5, 4], [4, 5, 7, 6], [0, 1, 3, 2], [0, 4, 6, 2], [1, 5, 7, 3]]:
		_quad(f, p[q[0]], p[q[1]], p[q[2]], p[q[3]], col)

## Rueda: disco en el plano YZ, con llanta, radios y cubo.
static func _rueda(f: Array, x: float, z: float, r: float, turn: float) -> void:
	var rim: Array = []
	var inner: Array = []
	for i in 10:
		var a := TAU * i / 10.0
		rim.append(Vector3(x, r + sin(a) * r, z + cos(a) * r))
		inner.append(Vector3(x, r + sin(a) * r * 0.72, z + cos(a) * r * 0.72))
	for i in 10:
		var j := (i + 1) % 10
		_quad(f, rim[i], rim[j], inner[j], inner[i], MADERA.darkened(0.45))
	for i in 4:
		var a := turn + PI * i / 4.0
		var u := Vector3(0, sin(a), cos(a)) * r * 0.8
		var w := Vector3(0, cos(a), -sin(a)) * 0.035
		var o := Vector3(x, r, z)
		_quad(f, o - u - w, o + u - w, o + u + w, o - u + w, CLARA)
	_box(f, Vector3(x, r, z), Vector3(0.14, 0.14, 0.14), HIERRO)

static func _carreta(full: bool, step: int) -> Array:
	var f: Array = []
	for x in [-0.66, 0.66]:
		_rueda(f, x, -0.35, 0.42, step * PI / 8.0)
	_box(f, Vector3(0, 0.5, 0), Vector3(1.1, 0.12, 1.9), MADERA)
	for x in [-0.55, 0.55]:
		_box(f, Vector3(x, 0.72, 0), Vector3(0.09, 0.3, 1.9), CLARA)
		_box(f, Vector3(x * 0.6, 0.48, 1.3), Vector3(0.08, 0.08, 0.9), MADERA)     # varas
	_box(f, Vector3(0, 0.72, -0.93), Vector3(1.1, 0.3, 0.08), CLARA)
	_box(f, Vector3(0, 0.72, 0.93), Vector3(1.1, 0.3, 0.08), CLARA)
	if full:
		_box(f, Vector3(-0.22, 0.82, 0.55), Vector3(0.5, 0.5, 0.45), Color("a9773f"))
		_box(f, Vector3(0.26, 0.76, 0.58), Vector3(0.36, 0.36, 0.36), Color("d8c58a"))
		# toldo de lona sobre la mitad de atrás
		var arc: Array = []
		for i in 6:
			var a := PI * i / 5.0
			arc.append(Vector2(-cos(a) * 0.56, 0.86 + sin(a) * 0.62))
		for i in 5:
			var a: Vector2 = arc[i]
			var b: Vector2 = arc[i + 1]
			_quad(f, Vector3(a.x, a.y, -0.88), Vector3(b.x, b.y, -0.88), Vector3(b.x, b.y, 0.22), Vector3(a.x, a.y, 0.22),
				Color("e6dcc0") if i % 2 == 0 else Color("d5c9a6"))
	else:
		_box(f, Vector3(0.2, 0.62, -0.2), Vector3(0.5, 0.08, 0.3), Color("6b4522"))   # una caja rota
	return f

static func _puesto() -> Array:
	var f: Array = []
	for x in [-1.0, 1.0]:
		for z in [-0.45, 0.45]:
			_box(f, Vector3(x, 0.95, z), Vector3(0.1, 1.9, 0.1), MADERA)
	_box(f, Vector3(0, 0.75, 0.45), Vector3(2.1, 0.14, 0.4), CLARA)
	_box(f, Vector3(0, 0.36, 0.55), Vector3(2.0, 0.66, 0.08), MADERA)
	for i in 8:       # toldo a rayas, caído hacia delante
		var x0 := -1.2 + i * 0.3
		var col := Color("c8362f") if i % 2 == 0 else Color("f4ead2")
		_quad(f, Vector3(x0, 2.15, -0.55), Vector3(x0 + 0.3, 2.15, -0.55), Vector3(x0 + 0.3, 1.72, 0.75), Vector3(x0, 1.72, 0.75), col)
		_quad(f, Vector3(x0, 1.72, 0.75), Vector3(x0 + 0.3, 1.72, 0.75), Vector3(x0 + 0.15, 1.5, 0.76), Vector3(x0 + 0.15, 1.5, 0.76), col)
	var cosas := [Color("d99b45"), Color("b5522a"), Color("e8d36a"), Color("7fa348")]
	for i in 4:
		_box(f, Vector3(-0.7 + i * 0.46, 0.91, 0.46), Vector3(0.24, 0.18, 0.22), cosas[i])
	_box(f, Vector3(-0.7, 0.3, -0.25), Vector3(0.4, 0.6, 0.4), Color("7a4c28"))
	for i in 7:       # banderitas
		var x := -0.9 + i * 0.3
		_quad(f, Vector3(x - 0.09, 1.66, 0.78), Vector3(x + 0.09, 1.66, 0.78), Vector3(x, 1.42, 0.78), Vector3(x, 1.42, 0.78), cosas[i % 4])
	return f

static func _estandarte(faction: String, c: Array, step: int) -> Array:
	var f: Array = []
	_box(f, Vector3(0, 1.45, 0), Vector3(0.09, 2.9, 0.09), MADERA)
	_box(f, Vector3(0, 2.8, 0), Vector3(1.0, 0.08, 0.08), MADERA)
	var sway := 0.05 if step == 1 else 0.0
	_quad(f, Vector3(-0.45, 2.76, 0.07), Vector3(0.45, 2.76, 0.07), Vector3(0.45 + sway, 1.6, 0.07), Vector3(-0.45 + sway, 1.6, 0.07), c[0])
	for x in [-0.45, 0.01]:        # dos puntas
		_quad(f, Vector3(x + sway, 1.6, 0.07), Vector3(x + 0.44 + sway, 1.6, 0.07), Vector3(x + 0.22 + sway, 1.28, 0.07),
			Vector3(x + 0.22 + sway, 1.28, 0.07), c[0])
	var z := 0.1
	var claro: Color = c[1]
	match faction:
		"rio":           # dos olas
			for y in [2.35, 2.0]:
				for i in 4:
					var x := -0.32 + i * 0.16
					var a: float = y + (0.1 if i % 2 == 0 else -0.04)
					var b: float = y + (-0.04 if i % 2 == 0 else 0.1)
					_quad(f, Vector3(x, a, z), Vector3(x + 0.16, b, z), Vector3(x + 0.16, b - 0.11, z), Vector3(x, a - 0.11, z), claro)
		"grises":        # la montaña
			_quad(f, Vector3(-0.34, 1.9, z), Vector3(0.0, 2.55, z), Vector3(0.34, 1.9, z), Vector3(0.34, 1.9, z), claro)
			_quad(f, Vector3(-0.09, 2.38, z + 0.01), Vector3(0.0, 2.55, z + 0.01), Vector3(0.09, 2.38, z + 0.01), Vector3(0.0, 2.3, z + 0.01), c[0].darkened(0.35))
		_:               # tres cuchilladas
			for i in 3:
				var x := -0.3 + i * 0.22
				_quad(f, Vector3(x + 0.14, 2.55, z), Vector3(x + 0.26, 2.55, z), Vector3(x + 0.08, 1.85, z), Vector3(x - 0.02, 1.85, z), claro)
	_box(f, Vector3(0, 2.95, 0), Vector3(0.16, 0.16, 0.16), claro)
	return f

static func _tienda(faction: String, c: Array) -> Array:
	var f: Array = []
	var lona: Color = c[2]
	var w := 0.95
	var h := 1.35 if faction != "grises" else 1.15
	var d := 0.9
	var top_a := Vector3(0, h, -d)
	var top_b := Vector3(0, h, d)
	for side in [-1.0, 1.0]:
		var low_a := Vector3(side * w, 0, -d)
		var low_b := Vector3(side * w, 0, d)
		_quad(f, top_a, top_b, low_b, low_a, lona)
		# franja del color de la facción
		var t0 := 0.45
		var t1 := 0.7
		var o := Vector3(side * 0.02, 0.02, 0)
		_quad(f, top_a.lerp(low_a, t0) + o, top_b.lerp(low_b, t0) + o, top_b.lerp(low_b, t1) + o, top_a.lerp(low_a, t1) + o, c[0])
	_quad(f, Vector3(-w, 0, -d), Vector3(w, 0, -d), top_a, top_a, lona.darkened(0.2))
	_quad(f, Vector3(-w, 0, d), Vector3(w, 0, d), top_b, top_b, lona.darkened(0.1))
	_quad(f, Vector3(-0.36, 0, d + 0.02), Vector3(0.36, 0, d + 0.02), Vector3(0, h * 0.7, d + 0.02), Vector3(0, h * 0.7, d + 0.02), Color("221a16"))
	_box(f, Vector3(0, h + 0.1, d), Vector3(0.07, 0.3, 0.07), MADERA)
	_box(f, Vector3(0, h + 0.1, -d), Vector3(0.07, 0.3, 0.07), MADERA)
	return f

## Persona de cajas con la ropa de su facción. n elige el útil; step la respiración y el gesto.
static func _figura(faction: String, c: Array, n: int, step: int) -> Array:
	var f: Array = []
	var ropa: Color = c[0]
	var bob := 0.04 if step == 1 else 0.0
	for x in [-0.13, 0.13]:
		_box(f, Vector3(x, 0.3, 0), Vector3(0.17, 0.6, 0.2), Color("4a3728"))
		_box(f, Vector3(x, 0.05, 0.05), Vector3(0.19, 0.1, 0.3), Color("2c2018"))
	_box(f, Vector3(0, 0.9 + bob, 0), Vector3(0.52, 0.62, 0.3), ropa)
	_box(f, Vector3(0, 0.66 + bob, 0), Vector3(0.55, 0.1, 0.33), c[1])          # faja
	var lift := 0.22 if step == 1 and n % 2 == 0 else 0.0
	for x in [-0.35, 0.35]:
		var up: float = lift if x > 0.0 else 0.0
		_box(f, Vector3(x, 0.96 + bob + up, up), Vector3(0.15, 0.46, 0.17), ropa.darkened(0.12))
		_box(f, Vector3(x, 0.68 + bob + up * 1.6, up * 1.6), Vector3(0.13, 0.13, 0.15), PIEL)
	var hy := 1.4 + bob
	_box(f, Vector3(0, hy, 0), Vector3(0.34, 0.36, 0.32), PIEL)
	for x in [-0.08, 0.08]:
		_box(f, Vector3(x, hy + 0.01, 0.165), Vector3(0.055, 0.055, 0.02), Color("1c1412"))
	match faction:
		"rio":        # sombrero de paja ancho con cinta
			_box(f, Vector3(0, hy + 0.2, 0), Vector3(0.68, 0.07, 0.62), Color("e0c06a"))
			_box(f, Vector3(0, hy + 0.29, 0), Vector3(0.34, 0.14, 0.32), Color("d3ad55"))
			_box(f, Vector3(0, hy + 0.25, 0), Vector3(0.36, 0.06, 0.34), ropa)
		"grises":     # yelmo de hierro y barba
			_box(f, Vector3(0, hy + 0.19, 0), Vector3(0.4, 0.18, 0.38), Color("9aa0ad"))
			_box(f, Vector3(0, hy + 0.31, 0), Vector3(0.2, 0.1, 0.2), Color("b9bfca"))
			_box(f, Vector3(0, hy - 0.16, 0.14), Vector3(0.3, 0.2, 0.1), Color("c9c6be"))
		_:            # capucha del color de la cuadrilla y pañuelo
			_box(f, Vector3(0, hy + 0.17, -0.02), Vector3(0.42, 0.14, 0.4), ropa.darkened(0.25))
			_box(f, Vector3(0, hy - 0.04, -0.17), Vector3(0.42, 0.42, 0.1), ropa.darkened(0.25))
			_box(f, Vector3(0, hy - 0.13, 0.17), Vector3(0.36, 0.1, 0.03), c[1])
	var hx := 0.42
	var ty := 0.68 + bob + lift * 1.6
	var tz := lift * 1.6 + 0.06
	match n % 4:
		0:            # hacha o pico
			_box(f, Vector3(hx, ty + 0.12, tz), Vector3(0.06, 0.62, 0.06), MADERA)
			_box(f, Vector3(hx, ty + 0.42, tz + 0.09), Vector3(0.08, 0.14, 0.24), HIERRO.lightened(0.3))
		1:            # lanza, caña o pértiga
			_box(f, Vector3(hx, 1.0, 0.08), Vector3(0.055, 2.0, 0.055), CLARA)
			_box(f, Vector3(hx, 2.04, 0.08), Vector3(0.1, 0.2, 0.06), HIERRO.lightened(0.3))
		2:            # fardo a la espalda
			_box(f, Vector3(0, 0.98 + bob, -0.3), Vector3(0.44, 0.46, 0.3), Color("b59a68"))
		3:            # escudo
			_box(f, Vector3(-0.45, 0.85 + bob, 0.1), Vector3(0.1, 0.58, 0.46), c[1])
			_box(f, Vector3(-0.51, 0.85 + bob, 0.1), Vector3(0.05, 0.2, 0.18), ropa)
	return f

static func _enseres(faction: String, c: Array) -> Array:
	var f: Array = []
	match faction:
		"rio":        # secadero de pescado
			for x in [-0.75, 0.75]:
				_box(f, Vector3(x, 0.65, 0), Vector3(0.09, 1.3, 0.09), MADERA)
			_box(f, Vector3(0, 1.28, 0), Vector3(1.6, 0.07, 0.07), MADERA)
			for i in 4:
				var x := -0.54 + i * 0.36
				_box(f, Vector3(x, 1.02, 0), Vector3(0.14, 0.36, 0.06), Color("b9cbd2"))
				_box(f, Vector3(x, 0.8, 0), Vector3(0.2, 0.1, 0.05), c[0])
		"grises":     # montón de mineral y yunque
			for p in [Vector3(-0.5, 0.18, 0), Vector3(-0.15, 0.14, 0.2), Vector3(-0.3, 0.42, 0.05)]:
				_box(f, p, Vector3(0.42, 0.34, 0.4), Color("8a8d94"))
			_box(f, Vector3(-0.24, 0.62, 0.05), Vector3(0.14, 0.12, 0.14), Color("c9743c"))
			_box(f, Vector3(0.45, 0.2, 0), Vector3(0.24, 0.4, 0.24), MADERA)
			_box(f, Vector3(0.45, 0.5, 0), Vector3(0.55, 0.18, 0.24), HIERRO)
		_:            # pila de leña y chatarra
			for row in 3:
				for i in 3 - row:
					var at := Vector3(-0.34 + i * 0.34 + row * 0.17, 0.15 + row * 0.27, 0)
					_box(f, at, Vector3(0.29, 0.27, 1.0), MADERA)
					_box(f, at + Vector3(0, 0, 0.51), Vector3(0.22, 0.2, 0.03), CLARA)
			_box(f, Vector3(0.75, 0.2, 0.2), Vector3(0.3, 0.4, 0.3), HIERRO)
			_box(f, Vector3(0.75, 0.46, 0.2), Vector3(0.36, 0.08, 0.36), c[0])
	return f

## Banderín que llevan a la espalda sus atacantes.
static func _banderin(c: Array) -> Array:
	var f: Array = []
	_box(f, Vector3(0, 0.45, 0), Vector3(0.06, 0.9, 0.06), MADERA)
	_quad(f, Vector3(0.03, 0.9, 0), Vector3(0.55, 0.76, 0), Vector3(0.55, 0.7, 0), Vector3(0.03, 0.48, 0), c[0])
	_quad(f, Vector3(0.03, 0.74, 0.01), Vector3(0.3, 0.71, 0.01), Vector3(0.3, 0.65, 0.01), Vector3(0.03, 0.64, 0.01), c[1])
	return f

# ------------------------------------------------------------------ proyección
## Pantalla (x derecha, y abajo, en px) y cercanía de un punto visto desde la vista `view`.
static func _project(p: Vector3, view: int, cp: float, sp: float) -> Vector3:
	var a := view * TAU / 8.0
	var x := p.x * cos(a) + p.z * sin(a)
	var z := -p.x * sin(a) + p.z * cos(a)
	return Vector3(x * PPM, (-p.y * cp + z * sp) * PPM, z * cp + p.y * sp)

static func _sheet(id: String, anims: Dictionary, fps: float) -> Dictionary:
	var pack := PackDB.get_instance()
	var cp := cos(deg_to_rad(pack.pitch_deg))
	var sp := sin(deg_to_rad(pack.pitch_deg))
	var lo := Vector2.ZERO
	var hi := Vector2.ZERO
	var top := 0.0
	var cols := 1
	for n in anims:
		cols = maxi(cols, anims[n].size())
		for faces in anims[n]:
			for q in faces:
				for p: Vector3 in q[0]:
					top = maxf(top, p.y)
					for view in 8:
						var s := _project(p, view, cp, sp)
						lo = lo.min(Vector2(s.x, s.y))
						hi = hi.max(Vector2(s.x, s.y))
	var anchor := Vector2i(ceili(maxf(-lo.x, hi.x)) + 2, ceili(-lo.y) + 2)
	var cell := Vector2i(anchor.x * 2, anchor.y + ceili(hi.y) + 2)
	var atlas := Image.create_empty(cell.x * cols, cell.y * 8 * anims.size(), false, Image.FORMAT_RGBA8)
	var rows := {}
	var row := 0
	for n in anims:
		for view in 8:
			for k in anims[n].size():
				var img := _render(anims[n][k], view, cell, anchor, cp, sp)
				atlas.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i(k * cell.x, (row + view) * cell.y))
		rows[n] = {"row": row, "frames": anims[n].size(), "fps": fps}
		row += 8
	return {"id": "faccion_" + id, "tex": ImageTexture.create_from_image(atlas), "views": 8, "frame_w": cell.x,
		"frame_h": cell.y, "scale": pack.px_per_m / PPM, "anchor_px": [anchor.x, anchor.y], "anims": rows, "top_m": top}

## Caras planas con búfer de profundidad, sombreado por orientación y contorno oscuro de un píxel.
static func _render(faces: Array, view: int, cell: Vector2i, anchor: Vector2i, cp: float, sp: float) -> Image:
	var img := Image.create_empty(cell.x, cell.y, false, Image.FORMAT_RGBA8)
	var depth := PackedFloat32Array()
	depth.resize(cell.x * cell.y)
	depth.fill(-INF)
	var light := Vector3(-0.35, 0.8, 0.5).normalized()
	for q in faces:
		var w: Array = q[0]
		var s: Array[Vector3] = []
		for p: Vector3 in w:
			var v := _project(p, view, cp, sp)
			s.append(Vector3(v.x + anchor.x, v.y + anchor.y, v.z))
		var normal: Vector3 = (w[1] - w[0]).cross(w[2] - w[0]).normalized()
		normal = normal.rotated(Vector3.UP, view * TAU / 8.0)
		if normal.dot(Vector3(0, sp, cp)) < 0.0:
			normal = -normal
		var lit := clampf(0.62 + 0.5 * normal.dot(light), 0.5, 1.12)
		var col: Color = q[1]
		col = Color(col.r * lit, col.g * lit, col.b * lit)
		for tri in [[0, 1, 2], [0, 2, 3]]:
			var a: Vector3 = s[tri[0]]
			var b: Vector3 = s[tri[1]]
			var c: Vector3 = s[tri[2]]
			var area := (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
			if absf(area) < 0.01:
				continue
			for y in range(maxi(floori(minf(a.y, minf(b.y, c.y))), 0), mini(ceili(maxf(a.y, maxf(b.y, c.y))), cell.y)):
				for x in range(maxi(floori(minf(a.x, minf(b.x, c.x))), 0), mini(ceili(maxf(a.x, maxf(b.x, c.x))), cell.x)):
					var px := x + 0.5
					var py := y + 0.5
					var u := ((b.x - px) * (c.y - py) - (c.x - px) * (b.y - py)) / area
					var v := ((c.x - px) * (a.y - py) - (a.x - px) * (c.y - py)) / area
					var t := 1.0 - u - v
					if u < -0.001 or v < -0.001 or t < -0.001:
						continue
					var z := u * a.z + v * b.z + t * c.z
					if z > depth[y * cell.x + x]:
						depth[y * cell.x + x] = z
						img.set_pixel(x, y, col)
	var res := img.duplicate() as Image
	for y in cell.y:
		for x in cell.x:
			if img.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n := Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < cell.x and n.y < cell.y and img.get_pixelv(n).a > 0.0:
					res.set_pixel(x, y, Color(0.12, 0.09, 0.08, 0.9))
					break
	return res
