# © 2026 Byleem Codex.
class_name ChunkBuilder
extends RefCounted
## Convierte los datos de un chunk en listas de vértices por (estilo, rol): suelo, acantilados y montaña.
## Las terrazas se dibujan en subceldas de 1/S m que siguen el mismo contorno orgánico que el movimiento.
## Coordenadas locales al chunk (0..16): no dependen del origen del mundo.

const WATER_Y := -0.2          # solo suelo por casillas (pack sin transiciones orgánicas)
const WATER_TOP := -0.01       # con suelo orgánico la tierra solapa el agua: casi al mismo nivel
const ROLES := ["floor", "floor_alt", "path", "water"]
const SHADE := [0.8, 0.7, 1.0, 0.64]     # +x, -x, +z, -z
const S := 4                   # subceldas por metro (6 px)
const LIP := 14.0 / 24.0       # alturas de las franjas, en metros
const FOOT := 0.5
const RIM := 7.0 / 24.0
const AO := 0.45
const SKIP := 1 << 20

static func _surf(surfs: Dictionary, bi: int, role: String) -> Dictionary:
	var key := "%d|%s" % [bi, role]
	if not surfs.has(key):
		surfs[key] = {"bi": bi, "role": role, "v": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray()}
	return surfs[key]

static func _quad(s: Dictionary, p: Array, uv: Array, col: Color, col2: Variant = null) -> void:
	# p, uv: 4 puntos en orden a,b,c,d; dos triangulos (a,b,c) (b,d,c). col2: color de c y d
	var low: Color = col if col2 == null else col2
	for k in [0, 1, 2, 1, 3, 2]:
		s["v"].append(p[k])
		s["uv"].append(uv[k])
		s["c"].append(col if k < 2 else low)

## Recolorea los 6 vértices del último quad de suelo.
static func _tint_flat(s: Dictionary, tint: float) -> void:
	var c: PackedColorArray = s["c"]
	for k in 6:
		c[c.size() - 6 + k] = Color(tint, tint, tint)
	s["c"] = c

## Mar y lagos (v2): el agua se oscurece con la profundidad, suavizada entre las casillas de cada esquina.
static func _tint_depth(s: Dictionary, data: Dictionary, pts: Array) -> void:
	var dp: PackedByteArray = data["dp"]
	var c: PackedColorArray = s["c"]
	var order := [0, 1, 2, 1, 3, 2]
	for k in 6:
		var p: Vector3 = pts[order[k]]
		var cell := int(p.x) + WorldGen.PAD - 1 + (int(p.z) + WorldGen.PAD - 1) * WorldGen.W
		var sum: int = dp[cell] + dp[cell + 1] + dp[cell + WorldGen.W] + dp[cell + WorldGen.W + 1]
		var t := clampf((sum / 4.0 - 1.0) / 2.0, 0.0, 1.0)
		c[c.size() - 6 + k] = Color.WHITE.lerp(Color(0.5, 0.62, 0.82), t)
	s["c"] = c

## Nieve: niveles bajos en penumbra azul y altos blancos. Se interpola por vértice para que el cambio de bioma no marque casillas.
static func _tint_ground(s: Dictionary, wg: WorldGen, data: Dictionary, pts: Array, sl: int, tint: float) -> void:
	var nb := wg.biome_ids.find("nieve")
	var hi := clampf(sl / 6.0, 0.0, 1.0)
	var cold := Color(0.74 + 0.26 * hi, 0.80 + 0.20 * hi, 0.92 + 0.08 * hi)
	var c: PackedColorArray = s["c"]
	var order := [0, 1, 2, 1, 3, 2]
	for k in 6:
		var p: Vector3 = pts[order[k]]
		var gx := p.x + WorldGen.PAD - 0.5
		var gz := p.z + WorldGen.PAD - 0.5
		var ix := floori(gx)
		var iz := floori(gz)
		var fx := gx - ix
		var fz := gz - iz
		var w := 0.0
		for q in 4:
			var cell := ix + (q & 1) + (iz + (q >> 1)) * WorldGen.W
			if data["bio"][cell] == nb:
				w += (fx if q & 1 else 1.0 - fx) * (fz if q >> 1 else 1.0 - fz)
		c[c.size() - 6 + k] = Color(tint, tint, tint).lerp(cold, w)
	s["c"] = c

## ground: resultado de Ground.compose (o vacio: suelo por casillas). phase: fase del superbloque de agua.
static func build(wg: WorldGen, data: Dictionary, ground: Dictionary = {}, gr: Ground = null, phase: Vector2i = Vector2i.ZERO) -> Array:
	var surfs := {}
	var W := WorldGen.W
	var PAD := WorldGen.PAD
	var CS := WorldGen.CS
	if wg.gen >= 3 and wg.plane_of(data["cx"] * CS, data["cz"] * CS) != 0:
		return _build_plane(wg, data, ground, gr, phase)
	var organic := not ground.is_empty()
	var period := gr.period if organic else 8
	var wy := WATER_TOP if organic else WATER_Y
	var lv: PackedInt32Array = data["lv"]
	var rp: PackedByteArray = data["rp"]
	var wt: PackedByteArray = data["wt"]
	var mt: PackedByteArray = data["mt"]
	var ox: int = data["cx"] * CS
	var oz: int = data["cz"] * CS
	var wox := ox - PAD
	var woz := oz - PAD

	# rejilla de niveles por subcelda, con una casilla de margen
	var N := (CS + 2) * S
	var grid := PackedInt32Array()
	grid.resize(N * N)
	var split := PackedByteArray()
	split.resize((CS + 2) * (CS + 2))
	for tj in range(-1, CS + 1):
		for ti in range(-1, CS + 1):
			var k := (ti + PAD) + (tj + PAD) * W
			var own := lv[k]
			var flat := true
			if rp[k] != WorldGen.NONE_RAMP or mt[k] > 0:
				flat = false
			else:
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						var n := k + dx + dz * W
						if lv[n] != own or rp[n] != WorldGen.NONE_RAMP:
							flat = false
			split[(ti + 1) + (tj + 1) * (CS + 2)] = 0 if flat else 1
			for b in S:
				for a in S:
					var v := own
					if own >= 1000:
						v = SKIP
					elif not flat and rp[k] == WorldGen.NONE_RAMP and wt[k] == 0:
						v = wg.sample_lv(ox + ti + (a + 0.5) / S, oz + tj + (b + 0.5) / S, lv, rp, wt, wox, woz, W)
						if v >= 1000:
							v = SKIP
					grid[(ti + 1) * S + a + ((tj + 1) * S + b) * N] = v

	for j in CS:
		for i in CS:
			var idx := (i + PAD) + (j + PAD) * W
			if lv[idx] >= 1000:
				continue
			var bi: int = data["bio"][idx]
			var kind: int = data["kind"][idx]
			var ramp: int = rp[idx]
			var shade := 0.95 if ramp != WorldGen.NONE_RAMP else 1.0
			var wet: bool = organic and ground["wet"][i + j * CS] == 1
			if wet:
				var cell := Vector2(posmod(ox + i + phase.x, period), posmod(oz + j + phase.y, period))
				var under := [Vector3(i, wy - 0.02, j), Vector3(i + 1, wy - 0.02, j), Vector3(i, wy - 0.02, j + 1), Vector3(i + 1, wy - 0.02, j + 1)]
				var wbi: int = ground["liq_bi"] if ground["liq"][i + j * CS] == 1 else bi
				var water_surf := _surf(surfs, wbi, "water")
				_quad(water_surf, under, [cell / period, (cell + Vector2(1, 0)) / period,
					(cell + Vector2(0, 1)) / period, (cell + Vector2(1, 1)) / period], Color.WHITE)
				if data.has("dp"):
					_tint_depth(water_surf, data, under)
			var n_sub := S if split[(i + 1) + (j + 1) * (CS + 2)] == 1 else 1
			var step := 1.0 / n_sub
			var same := true    # toda la casilla al mismo nivel: un solo quad de suelo
			for b in n_sub:
				for a in n_sub:
					if grid[(i + 1) * S + a + ((j + 1) * S + b) * N] != grid[(i + 1) * S + (j + 1) * S * N]:
						same = false
			var water := wt[idx] == 1
			var mountain := mt[idx] > 0 and ramp == WorldGen.NONE_RAMP
			for b in n_sub:
				var a := 0
				while a < n_sub:
					var sl := grid[(i + 1) * S + a + ((j + 1) * S + b) * N]
					var run := 1
					while a + run < n_sub and grid[(i + 1) * S + a + run + ((j + 1) * S + b) * N] == sl:
						run += 1
					var x0 := i + a * step
					var z0 := j + b * step
					a += run
					if sl == SKIP or (same and b > 0):
						continue
					var w := run * step
					var d := 1.0 if same else step
					var pl := [Vector2(x0, z0), Vector2(x0 + w, z0), Vector2(x0, z0 + d), Vector2(x0 + w, z0 + d)]
					var pts: Array = []
					for n in 4:
						pts.append(Vector3(pl[n].x, _h(wg, sl, ramp, water, wy, ox + i, oz + j, ox + pl[n].x, oz + pl[n].y), pl[n].y))
					# cuanto más alto, más luz: ayuda a leer las terrazas
					var tint := 1.0 if water else shade * (0.87 + 0.022 * mini(sl, 6))
					if mountain:
						var snowy := _snowy(wg, data, idx, bi, sl, ox + x0, oz + z0)
						var uvm: Array = []
						for n in 4:
							uvm.append(Vector2(posmod(ox, 4) + pl[n].x, posmod(oz, 4) + pl[n].y) / 4.0)
						var lit := clampf(0.86 + (sl - (lv[idx] - mt[idx])) * 0.006, 0.86, 1.05)
						_quad(_surf(surfs, -2 if snowy else -1, "cl:top"), pts, uvm, Color(lit, lit, lit))
					elif organic:
						var uv: Array = []
						for n in 4:
							uv.append(pl[n] / float(CS))
						_quad(_surf(surfs, 0, "ground_alpha" if wet else "ground"), pts, uv, Color.WHITE)
						if not water and ramp == WorldGen.NONE_RAMP:
							_tint_ground(surfs[("0|ground_alpha" if wet else "0|ground")], wg, data, pts, sl, tint)
						else:
							_tint_flat(surfs[("0|ground_alpha" if wet else "0|ground")], tint)
					else:
						var uvl: Array = []
						for n in 4:
							uvl.append(pl[n] - Vector2(i, j))
						_quad(_surf(surfs, bi, "water" if water else ROLES[kind]), pts, uvl, Color(tint, tint, tint))
			if n_sub == 1:
				continue    # casilla llana: las vecinas están a la misma altura
			# caras: tramos de subceldas seguidas del mismo nivel a lo largo de cada lado
			for side in 4:     # +x, -x, +z, -z
				var dv: Vector2i = WorldGen.DIRS[side]
				for line in S:     # línea de subceldas paralela al lado
					var t := 0
					while t < S:
						var g := _cell(i, j, side, line, t, N)
						var sl2 := grid[g]
						var nl := grid[g + dv.x + dv.y * N]
						var run2 := 1
						while t + run2 < S:
							var g2 := _cell(i, j, side, line, t + run2, N)
							if grid[g2] != sl2 or grid[g2 + dv.x + dv.y * N] != nl:
								break
							run2 += 1
						if sl2 != SKIP and nl != SKIP and (sl2 > nl or ramp != WorldGen.NONE_RAMP or _ramp_side(data, i, j, side, line)):
							_side(surfs, wg, data, i, j, side, line, t, run2, sl2, nl, water)
						t += run2
	if wg.gen >= 3:
		_holes(surfs, wg, data)
	return surfs.values()

# ---------------------------------------------------------------- planos 1 a 8 (solo v3)

const ROCK_DRAW := 1.25        # la roca choca 3 m pero se pinta recortada a 1,25 m, con el techo negro
## por plano: [suelo, pared] como tinte del arte prestado
const PLANE_TINT := [[], [Color(0.66, 0.50, 0.38), Color(0.78, 0.58, 0.42)], [Color(0.50, 0.57, 0.70), Color(0.60, 0.70, 0.92)],
	[Color(0.40, 0.36, 0.52), Color(0.58, 0.46, 0.76)], [Color(0.50, 0.30, 0.27), Color(0.80, 0.40, 0.32)],
	[Color(0.60, 0.90, 0.84), Color(1.00, 0.56, 0.60)], [Color(0.38, 0.66, 0.52), Color(0.36, 0.66, 0.46)],
	[Color(0.20, 0.27, 0.46), Color(0.30, 0.38, 0.66)], [Color(0.66, 0.46, 0.30), Color(0.82, 0.58, 0.36)]]
const ROOF := Color(0.045, 0.035, 0.06)

## Altura a la que se dibuja la roca de una casilla: recortada sobre el suelo más alto que la toca.
static func _rock_top(lv: PackedInt32Array, k: int) -> float:
	var W := WorldGen.W
	for o in [-W - 1, -W, -W + 1, -1, 1, W - 1, W, W + 1]:
		if lv[k + o] == 2:
			return 2.0 + ROCK_DRAW
	return 1.0 + ROCK_DRAW

static func _build_plane(wg: WorldGen, data: Dictionary, ground: Dictionary, gr: Ground, phase: Vector2i) -> Array:
	var surfs := {}
	var W := WorldGen.W
	var PAD := WorldGen.PAD
	var CS := WorldGen.CS
	var organic := not ground.is_empty()
	var period := gr.period if organic else 8
	var lv: PackedInt32Array = data["lv"]
	var rp: PackedByteArray = data["rp"]
	var wt: PackedByteArray = data["wt"]
	var dp: PackedByteArray = data["dp"]
	var ox: int = data["cx"] * CS
	var oz: int = data["cz"] * CS
	var plane := wg.plane_of(ox, oz)
	var floor_tint: Color = PLANE_TINT[plane][0]
	var wall: Color = PLANE_TINT[plane][1]
	var sand := maxi(wg.biome_ids.find("playa"), 0)

	# altura dibujada por subcelda (con una casilla de margen): el mismo contorno que usa el movimiento
	var N := (CS + 2) * S
	var h := PackedFloat32Array()
	h.resize(N * N)
	var kind := PackedByteArray()      # 0 suelo, 1 roca, 2 lava, 3 agua, 4 rampa
	kind.resize(N * N)
	for tj in range(-1, CS + 1):
		for ti in range(-1, CS + 1):
			var k := (ti + PAD) + (tj + PAD) * W
			var flat := true
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					flat = flat and lv[k + dx + dz * W] == lv[k]
			var top := _rock_top(lv, k)
			for b in S:
				for a in S:
					var g := (ti + 1) * S + a + ((tj + 1) * S + b) * N
					var sl := lv[k]
					if not flat and wt[k] == 0:
						sl = wg.sample_lv(ox + ti + (a + 0.5) / S, oz + tj + (b + 0.5) / S, lv, rp, wt, ox - PAD, oz - PAD, W)
					if wt[k] == 1:
						kind[g] = 3
						h[g] = WATER_TOP
					elif sl >= WorldGen3.ROCK_LV and dp[k] == WorldGen3.W_LAVA:
						kind[g] = 2
						h[g] = 0.72
					elif sl >= WorldGen3.ROCK_LV:
						kind[g] = 1
						h[g] = top
					elif rp[k] != WorldGen.NONE_RAMP:
						kind[g] = 4
						var px := ox + ti + (a + 0.5) / S
						var pz := oz + tj + (b + 0.5) / S
						h[g] = wg.ramp_h(sl, rp[k], ox + ti, oz + tj, px, pz)
					else:
						h[g] = sl + wg.lift(sl, ox + ti + (a + 0.5) / S, oz + tj + (b + 0.5) / S)

	var wg3 := wg as WorldGen3
	for j in CS:
		for i in CS:
			var idx := (i + PAD) + (j + PAD) * W
			if lv[idx] >= 1000:
				continue
			var wet: bool = organic and ground["wet"][i + j * CS] == 1
			if wet:
				var cell := Vector2(posmod(ox + i + phase.x, period), posmod(oz + j + phase.y, period))
				var under := [Vector3(i, WATER_TOP - 0.02, j), Vector3(i + 1, WATER_TOP - 0.02, j),
					Vector3(i, WATER_TOP - 0.02, j + 1), Vector3(i + 1, WATER_TOP - 0.02, j + 1)]
				var wbi: int = ground["liq_bi"] if ground["liq"][i + j * CS] == 1 else data["bio"][idx]
				_quad(_surf(surfs, wbi, "water"), under, [cell / period, (cell + Vector2(1, 0)) / period,
					(cell + Vector2(0, 1)) / period, (cell + Vector2(1, 1)) / period], Color(0.6, 0.75, 0.9))
			# superficie: tramos seguidos iguales dentro de cada fila de subceldas
			for b in S:
				var a := 0
				while a < S:
					var g := (i + 1) * S + a + ((j + 1) * S + b) * N
					var run := 1
					while a + run < S and kind[g + run] == kind[g] and absf(h[g + run] - h[g]) < 0.001:
						run += 1
					var x0 := i + a / float(S)
					var z0 := j + b / float(S)
					var x1 := i + (a + run) / float(S)
					var z1 := z0 + 1.0 / S
					a += run
					var pl := [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]
					var y := h[g]
					var pts := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x0, y, z1), Vector3(x1, y, z1)]
					if kind[g] == 4:      # rampa: el suelo va inclinado
						for n in 4:
							pts[n].y = wg.ramp_h(lv[idx], rp[idx], ox + i, oz + j, ox + pl[n].x, oz + pl[n].y)
					var uv: Array = []
					match kind[g]:
						1:
							for n in 4:
								uv.append(Vector2(posmod(ox, 4) + pl[n].x, posmod(oz, 4) + pl[n].y) / 4.0)
							_quad(_surf(surfs, -1, "cl:top"), pts, uv, ROOF)
						2:
							for n in 4:
								uv.append(pl[n] - Vector2(i, j))
							var glow := 0.75 + float(wg.hsh(ox + i, oz + j, 91) % 100) / 400.0
							_quad(_surf(surfs, sand, "floor"), pts, uv, Color(1.0, 0.42 * glow, 0.08))
						_:
							if organic:
								for n in 4:
									uv.append(pl[n] / float(CS))
								_quad(_surf(surfs, 0, "ground_alpha" if wet else "ground"), pts, uv,
									Color.WHITE if kind[g] == 3 else floor_tint * (1.0 if y < 1.5 else 1.14))
							else:
								for n in 4:
									uv.append(pl[n] - Vector2(i, j))
								_quad(_surf(surfs, data["bio"][idx], "water" if kind[g] == 3 else "floor"), pts, uv, floor_tint)
			# paredes: donde la subcelda vecina queda más baja
			for b in S:
				for a in S:
					var g := (i + 1) * S + a + ((j + 1) * S + b) * N
					for side in 4:
						var dv: Vector2i = WorldGen.DIRS[side]
						var o := g + dv.x + dv.y * N
						if h[g] - h[o] < (0.3 if kind[g] == 4 or kind[o] == 4 else 0.05):
							continue
						_plane_side(surfs, Vector2(i + a / float(S), j + b / float(S)), side, h[g], h[o], kind[g] == 1, kind[o], wall, ox, oz)
			if wg3 != null and lv[idx] == WorldGen3.ROCK_LV and dp[idx] != WorldGen3.W_LAVA:
				_ore(surfs, wg3, data, i, j, _rock_top(lv, idx))
	_holes(surfs, wg, data)
	return surfs.values()

## Cara de una pared (o ribera) de una subcelda de 1/S m, con filo claro arriba y sombra al pie.
static func _plane_side(surfs: Dictionary, at: Vector2, side: int, top: float, low: float, rock: bool, low_kind: int,
		wall: Color, ox: int, oz: int) -> void:
	var step := 1.0 / S
	var p0: Vector3
	var p1: Vector3
	if side < 2:
		var x := at.x + (step if side == 0 else 0.0)
		p0 = Vector3(x, top, at.y)
		p1 = Vector3(x, top, at.y + step)
	else:
		var z := at.y + (step if side == 2 else 0.0)
		p0 = Vector3(at.x, top, z)
		p1 = Vector3(at.x + step, top, z)
	var u0 := (posmod(ox, 8) + p0.x) / 8.0 if side >= 2 else (posmod(oz, 8) + p0.z) / 8.0
	var u1 := u0 + step / 8.0
	var d: Vector2i = WorldGen.DIRS[side]
	var out := Vector3(d.x, 0, d.y)
	var drop := Vector3(0, top - low, 0)
	var sh: float = SHADE[side]
	var tone := Color(wall.r * sh, wall.g * sh, wall.b * sh)
	_quad(_surf(surfs, -1, "cl:body"), [p0, p1, p0 - drop, p1 - drop], [Vector2(u0, -top / 2.0), Vector2(u1, -top / 2.0),
		Vector2(u0, -low / 2.0), Vector2(u1, -low / 2.0)], tone, Color(tone.r * 0.6, tone.g * 0.6, tone.b * 0.66))
	if not rock:
		return
	# filo de la cima: dibuja el contorno de la galería también donde la cara no da a la cámara
	var up := Vector3(0, 0.006, 0)
	var inw := -out * 0.11
	var z2 := [Vector2(u0, 0.1), Vector2(u1, 0.1), Vector2(u0, 0.3), Vector2(u1, 0.3)]
	_quad(_surf(surfs, -1, "cl:top"), [p0 + up, p1 + up, p0 + inw + up, p1 + inw + up], z2, Color(wall.r * 0.8, wall.g * 0.8, wall.b * 0.8))
	if low_kind == 0:
		var q0 := p0 - drop + up
		var q1 := p1 - drop + up
		var none := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
		_quad(_surf(surfs, 0, "ao"), [q0, q1, q0 + out * AO, q1 + out * AO], none, Color(0.03, 0.02, 0.06, 0.5),
			Color(0.03, 0.02, 0.06, 0.0))

## Veta a la vista: motas del color del mineral en la roca que da a suelo abierto (techo y cara de enfrente).
static func _ore(surfs: Dictionary, wg: WorldGen3, data: Dictionary, i: int, j: int, top: float) -> void:
	var W := WorldGen.W
	var lv: PackedInt32Array = data["lv"]
	var k := (i + WorldGen.PAD) + (j + WorldGen.PAD) * W
	var open := false
	for o in [-W - 1, -W, -W + 1, -1, 1, W - 1, W, W + 1]:
		open = open or lv[k + o] < WorldGen3.ROCK_LV
	if not open:
		return
	var tx: int = data["cx"] * WorldGen.CS + i
	var tz: int = data["cz"] * WorldGen.CS + j
	var m := wg.ore_at(tx, tz)
	if m == "":
		return
	var col := Color(String(wg.planos.data["color"].get(m, "ffffff")))
	var sand := maxi(wg.biome_ids.find("playa"), 0)
	var uv := [Vector2(0.4, 0.4), Vector2(0.6, 0.4), Vector2(0.4, 0.6), Vector2(0.6, 0.6)]
	var face := lv[k + W] < WorldGen3.ROCK_LV      # la cara +z es la que ve la cámara
	for n in 9 if face else 5:
		var hh := wg.hsh(tx * 16 + n, tz, 92)
		var sz := 0.10 + float(hh % 7) * 0.014
		var x := i + 0.08 + float((hh >> 4) % 100) / 100.0 * 0.72
		var t := float((hh >> 12) % 100) / 100.0
		var pts: Array
		if face and n >= 5:
			var y := top - 0.2 - t * 0.75
			var z := j + 1.02
			pts = [Vector3(x, y, z), Vector3(x + sz, y, z), Vector3(x, y - sz, z), Vector3(x + sz, y - sz, z)]
		else:
			var z := j + 0.1 + t * 0.66
			var y := top + 0.02
			pts = [Vector3(x, y, z), Vector3(x + sz, y, z), Vector3(x, y, z + sz), Vector3(x + sz, y, z + sz)]
		_quad(_surf(surfs, sand, "floor"), pts, uv, col)

## Agujeros del trozo: la salida (hacia abajo) es un pozo negro con brocal; la llegada, un claro de luz.
static func _holes(surfs: Dictionary, wg: WorldGen, data: Dictionary) -> void:
	var CS := WorldGen.CS
	var ox: int = data["cx"] * CS
	var oz: int = data["cz"] * CS
	var plane := wg.plane_of(ox, oz)
	var none := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for hole in wg.holes_near(ox + CS * 0.5, oz + CS * 0.5, CS):
		var t: Vector2i = hole["t"]
		var down: bool = hole["from"] == plane
		if not down:
			var q := wg.to_plane(t.x, t.y, plane)
			t = Vector2i(int(q[0]), int(q[1]))
		var sz: int = hole["size"]
		if floori(float(t.x) / CS) != data["cx"] or floori(float(t.y) / CS) != data["cz"]:
			continue       # lo dibuja el trozo de la casilla noroeste
		var x0 := float(t.x - ox)
		var z0 := float(t.y - oz)
		var k := (t.x - ox + WorldGen.PAD) + (t.y - oz + WorldGen.PAD) * WorldGen.W
		var y: float = data["lv"][k] + 0.02 + WorldGen.LIFT
		var rect := func(grow: float, up: float) -> Array:
			return [Vector3(x0 - grow, y + up, z0 - grow), Vector3(x0 + sz + grow, y + up, z0 - grow),
				Vector3(x0 - grow, y + up, z0 + sz + grow), Vector3(x0 + sz + grow, y + up, z0 + sz + grow)]
		var uv := [Vector2(0.1, 0.1), Vector2(0.9, 0.1), Vector2(0.1, 0.9), Vector2(0.9, 0.9)]
		if down:
			var rim := Color(0.62, 0.56, 0.5) if hole["kind"] == "boca" else Color(0.66, 0.5, 0.34)
			_quad(_surf(surfs, -1, "cl:top"), rect.call(0.22, 0.0), uv, rim)
			_quad(_surf(surfs, -1, "cl:top"), rect.call(-0.06, 0.008), uv, Color(0.14, 0.1, 0.08))
			_quad(_surf(surfs, -1, "cl:top"), rect.call(-0.26, 0.016), uv, Color.BLACK)
		else:
			_quad(_surf(surfs, 0, "ao"), rect.call(0.5, 0.0), none, Color(1.0, 0.95, 0.7, 0.16))
			_quad(_surf(surfs, 0, "ao"), rect.call(0.0, 0.008), none, Color(1.0, 0.95, 0.7, 0.3))

## Índice en la rejilla de la subcelda t de la línea 'line' (paralela al lado side) de la casilla (i, j).
static func _cell(i: int, j: int, side: int, line: int, t: int, N: int) -> int:
	if side < 2:
		return (i + 1) * S + line + ((j + 1) * S + t) * N
	return (i + 1) * S + t + ((j + 1) * S + line) * N

## ¿La línea toca el borde de la casilla y al otro lado hay una rampa?
static func _ramp_side(data: Dictionary, i: int, j: int, side: int, line: int) -> bool:
	if line != (S - 1 if side % 2 == 0 else 0):
		return false
	var d: Vector2i = WorldGen.DIRS[side]
	return data["rp"][(i + d.x + WorldGen.PAD) + (j + d.y + WorldGen.PAD) * WorldGen.W] != WorldGen.NONE_RAMP

static func _h(wg: WorldGen, sl: int, ramp: int, water: bool, wy: float, tx: int, tz: int, x: float, z: float) -> float:
	if water:
		return wy
	if ramp != WorldGen.NONE_RAMP:
		return wg.ramp_h(sl, ramp, tx, tz, x, z)
	return sl + wg.lift(sl, x, z)

static func _snowy(wg: WorldGen, data: Dictionary, idx: int, bi: int, sl: int, x: float, z: float) -> bool:
	if wg.biome_ids[bi] == "nieve":
		return true
	var above: int = sl - (data["lv"][idx] - data["mt"][idx])
	return above + wg.n_mt.get_noise_2d(x * 1.5, z * 1.5 + 77.0) * 9.0 >= 14.0

## Cara, borde de la cima y sombra de contacto de un tramo de 'run' subceldas que cae a otro más bajo.
static func _side(surfs: Dictionary, wg: WorldGen, data: Dictionary, i: int, j: int, side: int, line: int, t: int, run: int,
		sl: int, nl: int, water_here: bool) -> void:
	var W := WorldGen.W
	var PAD := WorldGen.PAD
	var ox: int = data["cx"] * WorldGen.CS
	var oz: int = data["cz"] * WorldGen.CS
	var idx := (i + PAD) + (j + PAD) * W
	var bi: int = data["bio"][idx]
	var d: Vector2i = WorldGen.DIRS[side]
	# extremos del tramo
	var step := 1.0 / S
	var edge := (line + (1 if side % 2 == 0 else 0)) * step
	var p0 := Vector3(i + edge, 0, j + t * step) if side < 2 else Vector3(i + t * step, 0, j + edge)
	var p1 := p0 + (Vector3(0, 0, run * step) if side < 2 else Vector3(run * step, 0, 0))
	# casilla del otro lado
	var ti := i
	var tj := j
	if line == (S - 1 if side % 2 == 0 else 0):
		ti += d.x
		tj += d.y
	var k := (ti + PAD) + (tj + PAD) * W
	var water: bool = data["wt"][k] == 1
	var ramp: int = data["rp"][k]
	var own: int = data["rp"][idx]
	p0.y = _h(wg, sl, own, water_here, WATER_TOP, ox + i, oz + j, ox + p0.x, oz + p0.z)
	p1.y = _h(wg, sl, own, water_here, WATER_TOP, ox + i, oz + j, ox + p1.x, oz + p1.z)
	var b0 := minf(p0.y, _h(wg, nl, ramp, water, WATER_TOP, ox + ti, oz + tj, ox + p0.x, oz + p0.z))
	var b1 := minf(p1.y, _h(wg, nl, ramp, water, WATER_TOP, ox + ti, oz + tj, ox + p1.x, oz + p1.z))
	var h0 := p0.y - b0
	var h1 := p1.y - b1
	if h0 < 0.05 and h1 < 0.05:
		return
	var along0: float
	var along1: float
	if side >= 2:
		along0 = posmod(ox, 8) + p0.x
		along1 = posmod(ox, 8) + p1.x
	else:
		along0 = posmod(oz, 8) + p0.z
		along1 = posmod(oz, 8) + p1.z
	var u0 := along0 / 8.0
	var u1 := along1 / 8.0
	var style := bi
	if data["mt"][idx] > 0:
		style = -2 if _snowy(wg, data, idx, bi, sl, ox + p0.x, oz + p0.z) else -1
	elif data.has("reg") and data["reg"][idx] == WorldGen.R_MOUNTAIN and maxf(h0, h1) > 1.5 and wg.biome_ids[bi] != "nieve":
		style = -1      # paredones interiores: roca, no la tierra de las terrazas
	var out := Vector3(d.x, 0, d.y)
	var down := Vector3(0, 1, 0)
	var sh: float = SHADE[side]
	var q0 := Vector3(p0.x, b0, p0.z)
	var q1 := Vector3(p1.x, b1, p1.z)
	var tone := Color(sh, sh, sh)
	var dark := Color(sh * 0.72, sh * 0.72, sh * 0.78)
	var snow_biome: bool = style >= 0 and wg.biome_ids[bi] == "nieve"
	# costado de rampa en la nieve: ladera nevada en sombra, no una pared triangular
	var sandy: bool = style >= 0 and wg.biome_ids[bi] == "playa"
	if (snow_biome or sandy) and (own != WorldGen.NONE_RAMP or ramp != WorldGen.NONE_RAMP) and absf(h0 - h1) > 0.12:
		var v0s := Vector2(u0, p0.y / 8.0)
		var v1s := Vector2(u1, p1.y / 8.0)
		var hi := Color(0.80, 0.86, 0.98) if side != 2 else Color(0.90, 0.94, 1.0)
		var lo := Color(0.56, 0.66, 0.88)
		if sandy:
			hi = Color(0.84, 0.76, 0.66) if side != 2 else Color(0.94, 0.86, 0.74)
			lo = Color(0.62, 0.50, 0.42)
		_quad(_surf(surfs, style, "cl:slope"), [p0, p1, q0, q1], [v0s, v1s, Vector2(u0, b0 / 8.0 + 0.1), Vector2(u1, b1 / 8.0 + 0.1)], hi, lo)
		var edge_o := out * 0.012
		var thick := Vector3(0, 0.07, 0)
		_quad(_surf(surfs, style, "cl:slope"), [p0 + edge_o, p1 + edge_o, p0 - thick + edge_o, p1 - thick + edge_o],
			[v0s, v1s, v0s, v1s], Color.WHITE)
		return
	# cuerpo de roca (estratos alineados con la altura del mundo)
	_quad(_surf(surfs, style, "cl:body"), [p0, p1, q0, q1], [Vector2(u0, -p0.y / 2.0), Vector2(u1, -p1.y / 2.0),
		Vector2(u0, -b0 / 2.0), Vector2(u1, -b1 / 2.0)], tone, dark if maxf(h0, h1) > 0.6 else tone)
	var big := maxf(h0, h1)
	# sombra y escombros del pie
	if big > 0.6:
		var f0 := minf(FOOT, h0)
		var f1 := minf(FOOT, h1)
		var o := out * 0.008
		_quad(_surf(surfs, style, "cl:foot"), [q0 + down * f0 + o, q1 + down * f1 + o, q0 + o, q1 + o],
			[Vector2(u0, 1.0 - f0 / FOOT + 0.01), Vector2(u1, 1.0 - f1 / FOOT + 0.01), Vector2(u0, 0.99), Vector2(u1, 0.99)], tone)
	# labio: pasto, raíces o nieve que cuelgan de arriba
	var l0 := minf(LIP, h0)
	var l1 := minf(LIP, h1)
	var o2 := out * 0.016
	var lit := Color(minf(1.0, sh * 1.12), minf(1.0, sh * 1.12), minf(1.0, sh * 1.12))
	_quad(_surf(surfs, style, "cl:lip"), [p0 + o2, p1 + o2, p0 - down * l0 + o2, p1 - down * l1 + o2],
		[Vector2(u0, 0.01), Vector2(u1, 0.01), Vector2(u0, l0 / LIP * 0.99), Vector2(u1, l1 / LIP * 0.99)], lit)
	# filo de la cima (dibuja el contorno también en los lados que no dan a la cámara)
	var inw := -out * RIM
	var up := Vector3(0, 0.006, 0)
	var v0 := 1.1 / 7.0 if side == 2 else 0.01    # de frente el labio ya marca el borde
	_quad(_surf(surfs, style, "cl:rim"), [p0 + up, p1 + up, p0 + inw + up, p1 + inw + up],
		[Vector2(u0, v0), Vector2(u1, v0), Vector2(u0, 0.99), Vector2(u1, 0.99)], Color.WHITE)
	# nieve: en los bordes que miran hacia otro lado no se ve la pared; un contorno azul y un filo blanco marcan el escalón
	if snow_biome and side != 2 and big > 0.3:
		var w1 := -out * 0.09
		var w2 := -out * 0.22
		var u2 := Vector3(0, 0.012, 0)
		var z2 := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
		_quad(_surf(surfs, 0, "ao"), [p0 + u2, p1 + u2, p0 + w1 + u2, p1 + w1 + u2], z2, Color(0.22, 0.34, 0.66, 0.85))
		_quad(_surf(surfs, 0, "ao"), [p0 + w1 + u2, p1 + w1 + u2, p0 + w2 + u2, p1 + w2 + u2], z2,
			Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.0))
	# sombra de contacto sobre el suelo de abajo
	if not water and big > 0.3:
		var a0 := q0 + up
		var a1 := q1 + up
		var far := out * (AO * 1.6 if snow_biome else AO)
		var near_col := Color(0.12, 0.22, 0.52, 0.45) if snow_biome else Color(0.06, 0.04, 0.12, 0.42)
		_quad(_surf(surfs, 0, "ao"), [a0, a1, a0 + far, a1 + far], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO],
			near_col, Color(near_col.r, near_col.g, near_col.b, 0.0))
