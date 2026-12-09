# © 2026 Byleem Codex.
class_name ChunkBuilder
extends RefCounted
## Convierte los datos de un chunk en listas de vertices por (bioma, rol): suelo plano arriba, caras de acantilado.
## Coordenadas locales al chunk (0..16): no dependen del origen del mundo.

const WATER_Y := -0.2
const ROLES := ["floor", "floor_alt", "path", "water"]
const SHADE := [0.74, 0.66, 0.84, 0.58]   # +x, -x, +z, -z

static func _tile_corners(data: Dictionary, idx: int) -> Array:
	if data["wt"][idx] == 1:
		return [WATER_Y, WATER_Y, WATER_Y, WATER_Y]
	return WorldGen.corners(data["lv"][idx], data["rp"][idx])

static func _surf(surfs: Dictionary, bi: int, role: String) -> Dictionary:
	var key := "%d|%s" % [bi, role]
	if not surfs.has(key):
		surfs[key] = {"bi": bi, "role": role, "v": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray()}
	return surfs[key]

static func _quad(s: Dictionary, p: Array, uv: Array, col: Color) -> void:
	# p, uv: 4 puntos en orden a,b,c,d; dos triangulos (a,b,c) (b,d,c)
	for k in [0, 1, 2, 1, 3, 2]:
		s["v"].append(p[k])
		s["uv"].append(uv[k])
		s["c"].append(col)

static func build(data: Dictionary) -> Array:
	var surfs := {}
	var W := WorldGen.W
	var PAD := WorldGen.PAD
	var CS := WorldGen.CS
	for j in CS:
		for i in CS:
			var idx := (i + PAD) + (j + PAD) * W
			var bi: int = data["bio"][i + j * CS]
			var kind: int = data["kind"][i + j * CS]
			var c := _tile_corners(data, idx)
			var shade := 0.93 if data["rp"][idx] != WorldGen.NONE_RAMP else 1.0
			var top := _surf(surfs, bi, ROLES[kind])
			_quad(top, [Vector3(i, c[0], j), Vector3(i + 1, c[1], j), Vector3(i, c[2], j + 1), Vector3(i + 1, c[3], j + 1)],
				[Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)], Color(shade, shade, shade))
			# caras: [vecino idx, esquinas propias (a,b), esquinas vecinas (a,b), puntos]
			var sides := [
				[idx + 1, 1, 3, 0, 2, 0],      # +x
				[idx - 1, 0, 2, 1, 3, 1],      # -x
				[idx + W, 2, 3, 0, 1, 2],      # +z
				[idx - W, 0, 1, 2, 3, 3],      # -z
			]
			var cliff := _surf(surfs, bi, "cliff")
			for sd in sides:
				var nc := _tile_corners(data, sd[0])
				var a0: float = c[sd[1]]
				var a1: float = c[sd[2]]
				var b0: float = minf(a0, nc[sd[3]])
				var b1: float = minf(a1, nc[sd[4]])
				if a0 - b0 < 0.001 and a1 - b1 < 0.001:
					continue
				var p0: Vector3
				var p1: Vector3
				var q0: Vector3
				var q1: Vector3
				match sd[5]:
					0:   # +x: de z=j a z=j+1
						p0 = Vector3(i + 1, a0, j); p1 = Vector3(i + 1, a1, j + 1)
						q0 = Vector3(i + 1, b0, j); q1 = Vector3(i + 1, b1, j + 1)
					1:   # -x
						p0 = Vector3(i, a0, j); p1 = Vector3(i, a1, j + 1)
						q0 = Vector3(i, b0, j); q1 = Vector3(i, b1, j + 1)
					2:   # +z: de x=i a x=i+1
						p0 = Vector3(i, a0, j + 1); p1 = Vector3(i + 1, a1, j + 1)
						q0 = Vector3(i, b0, j + 1); q1 = Vector3(i + 1, b1, j + 1)
					_:   # -z
						p0 = Vector3(i, a0, j); p1 = Vector3(i + 1, a1, j)
						q0 = Vector3(i, b0, j); q1 = Vector3(i + 1, b1, j)
				var sh: float = SHADE[sd[5]]
				_quad(cliff, [p0, p1, q0, q1],
					[Vector2(0, -p0.y), Vector2(1, -p1.y), Vector2(0, -q0.y), Vector2(1, -q1.y)], Color(sh, sh, sh))
	return surfs.values()
