# © 2026 Byleem Codex.
class_name EnemyArt
extends RefCounted
## Arte PROVISIONAL dibujado en código: cada bicho son unos elipsoides proyectados en las 8 direcciones, con la
## misma inclinación de cámara que el pack. Devuelve una ficha que entiende SpriteActor. El definitivo lo aprueba
## el propietario.

const FW := 56
const FH := 48
const AX := 28
const AY := 34
const ANIMS := [["idle", 2, 2.0], ["walk", 4, 8.0], ["windup", 2, 8.0], ["attack", 2, 8.0], ["hurt", 1, 1.0], ["dead", 1, 1.0]]

static var _cache: Dictionary = {}
static var _shadow_tex: ImageTexture

static func info(kind: String, ppm: float, pitch_deg: float) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var img := Image.create_empty(FW * 4, FH * 8 * ANIMS.size(), false, Image.FORMAT_RGBA8)
	var white := Image.create_empty(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)   # destello
	var anims := {}
	for a in ANIMS.size():
		var name: String = ANIMS[a][0]
		var frames: int = ANIMS[a][1]
		anims[name] = {"row": a * 8, "frames": frames, "fps": ANIMS[a][2]}
		for view in 8:
			for f in frames:
				_draw(img, white, f * FW, (a * 8 + view) * FH, _shape(kind, name, f), view * PI / 4.0, deg_to_rad(pitch_deg), ppm)
	var res := {"id": "enemigo_" + kind, "tex": ImageTexture.create_from_image(img), "flash": ImageTexture.create_from_image(white),
		"views": 8, "frame_w": FW, "frame_h": FH, "scale": 1.0, "anchor_px": [AX, AY], "anims": anims,
		"top_m": {"limo": 0.65, "jabali": 0.95, "lobo": 1.05}.get(kind, 1.0)}
	_cache[kind] = res
	return res

## Elipsoide: [centro (lado, alto, frente), radios, color].
static func _e(x: float, y: float, z: float, rx: float, ry: float, rz: float, c: Color) -> Array:
	return [Vector3(x, y, z), Vector3(rx, ry, rz), c]

static func _shape(kind: String, anim: String, f: int) -> Array:
	var res: Array = []
	var black := Color(0.08, 0.06, 0.05)
	if kind == "limo":
		var green := Color(0.42, 0.82, 0.33)
		var h := 1.0
		var w := 1.0
		var lift := 0.0
		var fw := 0.0
		match anim:
			"idle":
				h = 1.0 - 0.08 * f
				w = 1.0 + 0.05 * f
			"walk":
				lift = [0.0, 0.14, 0.22, 0.08][f]
				h = [0.75, 1.1, 1.1, 0.85][f]
				w = [1.2, 0.95, 0.95, 1.1][f]
			"windup":
				h = 0.55 - 0.05 * f
				w = 1.35
			"attack":
				h = 1.3
				w = 0.85
				lift = 0.2 + 0.05 * f
				fw = 0.15
			"hurt":
				h = 0.8
				w = 1.15
			"dead":
				h = 0.2
				w = 1.5
		res.append(_e(0, lift + 0.24 * h, fw, 0.36 * w, 0.27 * h, 0.36 * w, green))
		if anim != "dead":
			res.append(_e(-0.1, lift + 0.4 * h, fw + 0.02, 0.09, 0.06, 0.09, Color(0.75, 0.95, 0.65)))
			for sx in [-0.13, 0.13]:
				res.append(_e(sx, lift + 0.27 * h, fw + 0.33 * w, 0.05, 0.07, 0.05, black))
		return res

	var boar := kind == "jabali"
	var coat := Color(0.5, 0.31, 0.18) if boar else Color(0.56, 0.58, 0.62)
	var dark := coat.darkened(0.35)
	var light := Color(0.93, 0.89, 0.76) if boar else Color(0.82, 0.83, 0.86)
	var body_y := 0.45 if boar else 0.5
	var drop := 0.0          # cuánto baja la parte delantera
	var fz := 0.0            # avance del cuerpo
	var swing := 0.0
	var head_y := body_y + (0.05 if boar else 0.22)
	match anim:
		"idle":
			head_y -= 0.03 * f
		"walk":
			swing = [0.13, 0.0, -0.13, 0.0][f]
			body_y += [0.0, 0.03, 0.0, 0.03][f]
		"windup":      # se agacha, baja la cabeza y (el jabalí) escarba
			body_y -= 0.11
			head_y -= 0.3
			drop = 0.1
			fz = -0.1
			swing = 0.1 * f
		"attack":
			fz = 0.18 + 0.05 * f
			body_y += 0.06
			swing = 0.2 if f == 0 else -0.2
		"hurt":
			fz = -0.12
			head_y += 0.1
	if anim == "dead":       # tumbado de lado
		res.append(_e(0, 0.15, 0, 0.36, 0.15, 0.48, coat.darkened(0.15)))
		res.append(_e(0, 0.12, 0.55, 0.2, 0.12, 0.22, coat.darkened(0.15)))
		for z in [-0.25, 0.25]:
			res.append(_e(0.45, 0.06, z, 0.22, 0.05, 0.06, dark))
		return res
	# patas
	for leg in [[-1, 0.3, 1.0], [1, 0.3, -1.0], [-1, -0.32, -1.0], [1, -0.32, 1.0]]:
		var lz: float = leg[1] + swing * leg[2] + fz * 0.5
		var lh := (body_y - 0.1) / 2.0
		res.append(_e(0.15 * leg[0], lh, lz, 0.065, lh + 0.04, 0.07, dark))
	res.append(_e(0, body_y - drop * 0.3, fz, 0.27 if boar else 0.2, 0.28 if boar else 0.2, 0.5 if boar else 0.46, coat))
	res.append(_e(0, body_y + 0.04 - drop * 0.8, fz + 0.2, 0.25 if boar else 0.21, 0.29 if boar else 0.23, 0.25, coat))
	var hz := fz + 0.55
	if boar:
		res.append(_e(0, body_y + 0.26 - drop, fz + 0.05, 0.05, 0.08, 0.4, dark))       # crin
		res.append(_e(0, head_y, hz, 0.2, 0.21, 0.22, coat))
		res.append(_e(0, head_y - 0.05, hz + 0.23, 0.11, 0.1, 0.1, Color(0.72, 0.48, 0.4)))
		for sx in [-1, 1]:
			res.append(_e(0.13 * sx, head_y - 0.08, hz + 0.22, 0.03, 0.09, 0.04, light))    # colmillos
			res.append(_e(0.15 * sx, head_y + 0.2, hz - 0.08, 0.06, 0.09, 0.05, dark))
			res.append(_e(0.13 * sx, head_y + 0.05, hz + 0.16, 0.035, 0.04, 0.035, black))
		res.append(_e(0, body_y + 0.05, fz - 0.52, 0.03, 0.1, 0.04, dark))
	else:
		res.append(_e(0, (head_y + body_y) / 2.0 + 0.05, fz + 0.4, 0.12, 0.15, 0.15, coat))    # cuello
		res.append(_e(0, head_y, hz, 0.16, 0.15, 0.17, coat))
		res.append(_e(0, head_y - 0.05, hz + 0.2, 0.08, 0.07, 0.14, light))
		res.append(_e(0, head_y - 0.03, hz + 0.33, 0.04, 0.035, 0.035, black))
		for sx in [-1, 1]:
			res.append(_e(0.1 * sx, head_y + 0.18, hz - 0.04, 0.045, 0.12, 0.04, dark))      # orejas
			res.append(_e(0.09 * sx, head_y + 0.04, hz + 0.13, 0.035, 0.035, 0.035, Color(1.0, 0.82, 0.15)))
		res.append(_e(0, body_y + 0.06, fz - 0.56, 0.07, 0.07, 0.22, coat.darkened(0.12)))   # cola
		res.append(_e(0, body_y + 0.06, fz - 0.76, 0.05, 0.05, 0.08, light))
	return res

static func _draw(img: Image, white: Image, ox: int, oy: int, parts: Array, rel: float, pitch: float, ppm: float) -> void:
	var side := Vector3(cos(rel), 0, -sin(rel))     # en espacio de cámara: x = derecha, z = hacia la cámara
	var front := Vector3(sin(rel), 0, cos(rel))
	var right := Vector3.RIGHT
	var up := Vector3(0, cos(pitch), -sin(pitch))
	var to_cam := Vector3(0, sin(pitch), cos(pitch))
	var proj: Array = []
	for p in parts:
		var c: Vector3 = side * p[0].x + Vector3.UP * p[0].y + front * p[0].z
		var sxx := 0.0
		var syy := 0.0
		var sxy := 0.0
		for axis in [[side, p[1].x], [Vector3.UP, p[1].y], [front, p[1].z]]:
			var u: float = right.dot(axis[0]) * axis[1]
			var v: float = up.dot(axis[0]) * axis[1]
			sxx += u * u
			syy += v * v
			sxy += u * v
		proj.append([c.dot(to_cam), c.dot(right), c.dot(up), sxx, syy, sxy, p[2]])
	proj.sort_custom(func(a, b): return a[0] < b[0])
	var cell := Image.create_empty(FW, FH, false, Image.FORMAT_RGBA8)
	var lo := Vector2i(FW, FH)        # recuadro pintado, para no recorrer el fotograma entero
	var hi := Vector2i.ZERO
	for q in proj:
		var cx: float = AX + q[1] * ppm
		var cy: float = AY - q[2] * ppm
		var a: float = q[3] * ppm * ppm
		var b: float = q[4] * ppm * ppm
		var k: float = -q[5] * ppm * ppm          # la y de la imagen va hacia abajo
		var det := maxf(a * b - k * k, 0.0001)
		var ex := sqrt(a)
		var ey := sqrt(b)
		for y in range(maxi(int(cy - ey), 0), mini(int(cy + ey) + 2, FH)):
			for x in range(maxi(int(cx - ex), 0), mini(int(cx + ex) + 2, FW)):
				var px := x + 0.5 - cx
				var py := y + 0.5 - cy
				if (b * px * px - 2.0 * k * px * py + a * py * py) / det > 1.0:
					continue
				var col: Color = q[6]
				if py < -ey * 0.45:
					col = col.lightened(0.14)
				elif py > ey * 0.45:
					col = col.darkened(0.18)
				cell.set_pixel(x, y, col)
				lo = lo.min(Vector2i(x, y))
				hi = hi.max(Vector2i(x, y))
	# contorno oscuro de 1 px
	var out := Color(0.09, 0.07, 0.08)
	for y in range(maxi(lo.y - 1, 0), mini(hi.y + 2, FH)):
		for x in range(maxi(lo.x - 1, 0), mini(hi.x + 2, FW)):
			var c := cell.get_pixel(x, y)
			if c.a > 0.0:
				img.set_pixel(ox + x, oy + y, c)
				white.set_pixel(ox + x, oy + y, Color.WHITE)
				continue
			for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var i: int = x + n.x
				var j: int = y + n.y
				if i >= 0 and j >= 0 and i < FW and j < FH and cell.get_pixel(i, j).a > 0.0:
					img.set_pixel(ox + x, oy + y, out)
					white.set_pixel(ox + x, oy + y, Color.WHITE)
					break

## Sombra blanda apoyada en el suelo.
static func shadow(radius: float) -> MeshInstance3D:
	if _shadow_tex == null:
		var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				var d := Vector2(x - 7.5, y - 7.5).length() / 8.0
				img.set_pixel(x, y, Color(0, 0, 0, 0.4 * clampf((1.0 - d) * 3.0, 0.0, 1.0)))
		_shadow_tex = ImageTexture.create_from_image(img)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * radius * 2.6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _shadow_tex
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0.04, 0)
	return mi
