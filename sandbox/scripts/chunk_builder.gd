# © 2026 Byleem Codex.
class_name ChunkBuilder
extends RefCounted
## Convierte los datos de un chunk en listas de vertices por (bioma, rol): suelo plano arriba, caras de acantilado.
## Coordenadas locales al chunk (0..16): no dependen del origen del mundo.

const WATER_Y := -0.2          # solo suelo por casillas (pack sin transiciones orgánicas)
const WATER_TOP := -0.01       # con suelo orgánico la tierra solapa el agua: casi al mismo nivel
const ROLES := ["floor", "floor_alt", "path", "water"]
const SHADE := [0.74, 0.66, 0.84, 0.58]   # +x, -x, +z, -z

static func _tile_corners(data: Dictionary, idx: int, wy: float) -> Array:
	if data["wt"][idx] == 1:
		return [wy, wy, wy, wy]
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

## ground: resultado de Ground.compose (o vacio: suelo por casillas). phase: fase del superbloque de agua.
static func build(data: Dictionary, ground: Dictionary = {}, gr: Ground = null, phase: Vector2i = Vector2i.ZERO) -> Array:
	var surfs := {}
	var W := WorldGen.W
	var PAD := WorldGen.PAD
	var CS := WorldGen.CS
	var organic := not ground.is_empty()
	var period := gr.period if organic else 8
	var wy := WATER_TOP if organic else WATER_Y
	for j in CS:
		for i in CS:
			var idx := (i + PAD) + (j + PAD) * W
			var bi: int = data["bio"][idx]
			var kind: int = data["kind"][idx]
			var c := _tile_corners(data, idx, wy)
			var shade := 0.93 if data["rp"][idx] != WorldGen.NONE_RAMP else 1.0
			var pts := [Vector3(i, c[0], j), Vector3(i + 1, c[1], j), Vector3(i, c[2], j + 1), Vector3(i + 1, c[3], j + 1)]
			var unit := [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]
			if organic:
				var wet: bool = ground["wet"][i + j * CS] == 1
				if wet:
					var under: Array = []
					var wuv: Array = []
					var cell := Vector2(posmod(data["cx"] * CS + i + phase.x, period), posmod(data["cz"] * CS + j + phase.y, period))
					for n in 4:
						under.append(Vector3(pts[n].x, pts[n].y - 0.02, pts[n].z))
						wuv.append((cell + unit[n]) / float(period))
					_quad(_surf(surfs, bi, "water"), under, wuv, Color.WHITE)
				var uv: Array = []
				for n in 4:
					uv.append((Vector2(i, j) + unit[n]) / float(CS))
				_quad(_surf(surfs, 0, "ground_alpha" if wet else "ground"), pts, uv, Color(shade, shade, shade))
			else:
				_quad(_surf(surfs, bi, ROLES[kind]), pts, unit, Color(shade, shade, shade))
			# caras: [vecino idx, esquinas propias (a,b), esquinas vecinas (a,b), puntos]
			var sides := [
				[idx + 1, 1, 3, 0, 2, 0],      # +x
				[idx - 1, 0, 2, 1, 3, 1],      # -x
				[idx + W, 2, 3, 0, 1, 2],      # +z
				[idx - W, 0, 1, 2, 3, 3],      # -z
			]
			var cliff := _surf(surfs, bi, "cliff")
			for sd in sides:
				var nc := _tile_corners(data, sd[0], wy)
				var a0: float = c[sd[1]]
				var a1: float = c[sd[2]]
				var b0: float = minf(a0, nc[sd[3]])
				var b1: float = minf(a1, nc[sd[4]])
				if a0 - b0 < 0.05 and a1 - b1 < 0.05:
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
				if not organic:
					_quad(cliff, [p0, p1, q0, q1],
						[Vector2(0, -p0.y), Vector2(1, -p1.y), Vector2(0, -q0.y), Vector2(1, -q1.y)], Color(sh, sh, sh))
					continue
				# cara de tierra (textura del suelo alterno, oscurecida) y, encima, el borde orgánico del terreno de arriba
				var along_x: bool = sd[5] >= 2
				var wpos: int = (data["cx"] * CS + i) if along_x else (data["cz"] * CS + j)
				var cross: int = (data["cz"] * CS + j + (1 if sd[5] == 2 else 0)) if along_x else (data["cx"] * CS + i + (1 if sd[5] == 0 else 0))
				var u0 := float(posmod(wpos + phase.x, period)) / period
				var u1 := u0 + 1.0 / period
				var dk := sh * 0.72
				_quad(cliff, [p0, p1, q0, q1], [Vector2(u0, -p0.y / period), Vector2(u1, -p1.y / period),
					Vector2(u0, -q0.y / period), Vector2(u1, -q1.y / period)], Color(dk, dk, dk * 1.04))
				var rank: int = gr.rank_of[bi][kind]
				if rank == Ground.WATER_RANK or gr.layers[rank]["atlas"] == null:
					continue
				var out: Vector3 = [Vector3(0.004, 0, 0), Vector3(-0.004, 0, 0), Vector3(0, 0, 0.004), Vector3(0, 0, -0.004)][sd[5]]
				var row := posmod(cross + phase.y, period) * period
				var fr := _surf(surfs, rank, "fringe")
				for half in 2:   # mitad derecha de la pieza del vértice inicial y mitad izquierda del siguiente
					var vr := row + posmod(wpos + half + phase.x, period)
					var fu0 := (3.0 + (0.5 if half == 0 else 0.0)) / 16.0
					var fu1 := fu0 + 0.5 / 16.0
					var fv0 := (vr + 0.5) / float(period * period)
					var fv1 := (vr + 1.0) / float(period * period)
					var t0 := half * 0.5
					var h0 := p0.lerp(p1, t0) + out
					var h1 := p0.lerp(p1, t0 + 0.5) + out
					var drop := Vector3(0, -0.5, 0)
					_quad(fr, [h0, h1, h0 + drop, h1 + drop], [Vector2(fu0, fv0), Vector2(fu1, fv0), Vector2(fu0, fv1), Vector2(fu1, fv1)], Color(sh * 1.1, sh * 1.1, sh * 1.1))
	return surfs.values()
