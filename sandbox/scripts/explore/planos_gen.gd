# © 2026 Byleem Codex.
class_name PlanosGen
extends RefCounted
## Terreno de los planos del mundo v3 (MUNDO_V3.md §2, §5 y §7), agujeros naturales y vetas. Lo engancha WorldGen3.
## Todo depende solo de la semilla y de las coordenadas de SUPERFICIE (sx, sz): un punto suelto y un trozo completo
## dan lo mismo. Las cachés son de cada instancia (una por hilo).
##
## Planos 1-4: red de galerías sobre una rejilla de nodos; cada nodo se une al menos a su vecino +x o +z (así todo
## queda conectado) y a veces a los dos. La red se deforma con ruido para que no parezca una rejilla.
## 1 túneles de 3-5 m · 2 salas de 20-60 m con lagos · 3 grietas en zigzag · 4 plataformas entre lava.
## 5-7 fondo del mar según la profundidad de la costa (arrecife 1-2, algas 3, abismo 4); lo demás es pared.
## 8 interiores: una sala por pecio y por guarida marina; lo demás es pared.

const ROCK := 0
const FLOOR := 1
const HIGH := 2      # suelo un nivel más alto
const WATER := 3
const LAVA := 4
const HOLE_CELL := [600, 1200, 2400]        # simas 0→1, 1→2, 2→3; 3→4 ninguna
const ROOM_R := 4.5                          # sala en ambos extremos de cada agujero
const WARP_M := 5.0
## por plano 1..4: celda de nodos, semiancho de galería (mín, máx), probabilidad del segundo enlace
const NET := [[], [44, 1.6, 2.5, 0.35], [72, 2.5, 3.2, 0.3], [52, 1.4, 2.1, 0.35], [56, 1.7, 2.3, 0.3]]
const LAVA_M := 9.0
const MINERALS_PATH := "res://data/minerales.json"

var seed_value := 1
var macro: WorldMacro
var data: Dictionary = {}
var holes: Dictionary = {}       # Vector3i(nivel, celda) -> agujero o {}
var _cells: Dictionary = {}      # Vector3i(plano, celda) -> geometría que toca la celda
var _veins: Dictionary = {}      # Vector3i(plano, celda 8x8) -> veta o {}
var _noise: Dictionary = {}
var _iron: Variant = null        # casilla de superficie de la veta de hierro garantizada del inicio
var _sink: Dictionary = {}
var _cands: Dictionary = {}      # Vector2i (celda de 0→1) -> posiciones posibles de su agujero

func setup(p_seed: int, p_macro: WorldMacro, p_data: Dictionary = {}) -> void:
	seed_value = p_seed
	macro = p_macro
	data = p_data
	if data.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(MINERALS_PATH))
		if d is Dictionary:
			data = d
		else:
			push_error("Falta o está dañado " + MINERALS_PATH)

## Ruido del plano: la sal suma plano × 1009 (MUNDO_V3.md §2).
func _n(plane: int, salt: int, freq: float) -> FastNoiseLite:
	var key := plane * 1009 + salt
	var n: FastNoiseLite = _noise.get(key)
	if n == null:
		n = FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.seed = (seed_value + key * 7919) & 0x7fffffff
		n.frequency = freq
		_noise[key] = n
	return n

func _rnd(w: WorldGen, x: int, z: int, salt: int) -> float:
	return float(w.hsh(x, z, salt) % 100003) / 100003.0

func _warp(plane: int, x: float, z: float) -> Vector2:
	return Vector2(_n(plane, 501, 1.0 / 48.0).get_noise_2d(x, z), _n(plane, 502, 1.0 / 48.0).get_noise_2d(x, z)) * WARP_M

# ---------------------------------------------------------------- terreno

## Casilla natural (sin excavar) del plano 1..8 en coordenadas de superficie.
func tile(w: WorldGen3, plane: int, sx: int, sz: int) -> int:
	if plane >= 5:
		return _sea(w, plane, sx, sz) if plane < 8 else _inside(sx, sz)
	var c: int = NET[plane][0]
	var px := sx + 0.5
	var pz := sz + 0.5
	var wp := _warp(plane, px, pz)
	var qx := px + wp.x
	var qz := pz + wp.y
	var cell := _cell(w, plane, floori(qx / c), floori(qz / c))
	# salas de los agujeros y claros de los sitios: sin deformar, para que se puedan garantizar
	var rooms: PackedFloat64Array = cell["rooms"]
	for k in range(0, rooms.size(), 3):
		var ex := px - rooms[k]
		var ez := pz - rooms[k + 1]
		if ex * ex + ez * ez < rooms[k + 2] * rooms[k + 2]:
			return FLOOR
	var near := 1.0e9      # metros hasta el suelo abierto más cercano (para la lava)
	var segs: PackedFloat64Array = cell["segs"]
	for k in range(0, segs.size(), 5):
		var ax := segs[k]
		var az := segs[k + 1]
		var bx := segs[k + 2] - ax
		var bz := segs[k + 3] - az
		var t := clampf(((qx - ax) * bx + (qz - az) * bz) / maxf(bx * bx + bz * bz, 0.001), 0.0, 1.0)
		var dx := qx - ax - bx * t
		var dz := qz - az - bz * t
		var e := sqrt(dx * dx + dz * dz) - segs[k + 4]
		if e < 0.0:
			return FLOOR
		near = minf(near, e)
	var discs: PackedFloat64Array = cell["discs"]
	for k in range(0, discs.size(), 3):
		var dx := qx - discs[k]
		var dz := qz - discs[k + 1]
		var e := sqrt(dx * dx + dz * dz) - discs[k + 2]
		near = minf(near, maxf(e, 0.0))
		if e < 0.0:
			var lakes: PackedFloat64Array = cell["lakes"]
			for m in range(0, lakes.size(), 3):
				var lx := qx - lakes[m]
				var lz := qz - lakes[m + 1]
				if lx * lx + lz * lz < lakes[m + 2] * lakes[m + 2]:
					return WATER
			# repisas en el centro de las salas y plataformas grandes
			if e < -5.0 and _n(plane, 503, 1.0 / 14.0).get_noise_2d(px, pz) > 0.45:
				return HIGH
			return FLOOR
	# lava a manchas alrededor de las plataformas: entre ellas queda roca pegada al suelo, que es donde se pica
	if plane == 4 and near < LAVA_M and _n(plane, 504, 1.0 / 17.0).get_noise_2d(px, pz) > -0.12:
		return LAVA
	return ROCK

## Posición (en el espacio deformado) del nodo (i, j).
func _node(w: WorldGen, plane: int, i: int, j: int) -> Vector2:
	var c: int = NET[plane][0]
	return Vector2((i + 0.3 + _rnd(w, i, j, 601 + plane * 1009) * 0.4) * c, (j + 0.3 + _rnd(w, i, j, 602 + plane * 1009) * 0.4) * c)

## Geometría que puede tocar la celda (i, j) del espacio deformado.
func _cell(w: WorldGen3, plane: int, i: int, j: int) -> Dictionary:
	var key := Vector3i(plane, i, j)
	var got: Variant = _cells.get(key)
	if got != null:
		return got
	if _cells.size() > 600:
		_cells.clear()
	var c: int = NET[plane][0]
	var net: Array = NET[plane]
	var box := Rect2(i * c, j * c, c, c)
	var pad := 1.0 + (LAVA_M + 4.0 if plane == 4 else 0.0)
	var segs := PackedFloat64Array()
	var discs := PackedFloat64Array()
	var lakes := PackedFloat64Array()
	var rooms := PackedFloat64Array()
	var add_seg := func(a: Vector2, b: Vector2, r: float) -> void:
		if Rect2(a, Vector2.ZERO).expand(b).grow(r + pad).intersects(box):
			segs.append_array(PackedFloat64Array([a.x, a.y, b.x, b.y, r]))
	for nj in range(j - 1, j + 2):
		for ni in range(i - 1, i + 2):
			var a := _node(w, plane, ni, nj)
			var first := w.hsh(ni, nj, 610 + plane * 1009) % 2
			for dir in 2:
				if dir != first and _rnd(w, ni, nj, 611 + plane * 1009) >= net[3]:
					continue
				var o := Vector2i(1, 0) if dir == 0 else Vector2i(0, 1)
				var b := _node(w, plane, ni + o.x, nj + o.y)
				var r := lerpf(net[1], net[2], _rnd(w, ni, nj, 612 + dir + plane * 1009))
				if plane == 3:      # grieta: tres tramos quebrados
					var side := (b - a).orthogonal().normalized()
					var p1 := a.lerp(b, 0.33) + side * (_rnd(w, ni, nj, 620 + dir) - 0.5) * c * 0.35
					var p2 := a.lerp(b, 0.66) + side * (_rnd(w, ni, nj, 622 + dir) - 0.5) * c * 0.35
					add_seg.call(a, p1, r)
					add_seg.call(p1, p2, r)
					add_seg.call(p2, b, r)
				else:
					add_seg.call(a, b, r)
			var h := _rnd(w, ni, nj, 630 + plane * 1009)
			var rr := _rnd(w, ni, nj, 631 + plane * 1009)
			var radius := 0.0
			match plane:
				1:
					if h < 0.25:
						radius = 4.0 + rr * 3.0
				2:
					radius = 10.0 + rr * 20.0 if h < 0.75 else 0.0       # salas de 20 a 60 m
				3:
					if h < 0.4:      # grieta ciega
						add_seg.call(a, a + Vector2.from_angle(rr * TAU) * c * 0.4, 1.4)
				4:
					radius = 7.0 + rr * 9.0
			if radius > 0.0 and Rect2(a, Vector2.ZERO).grow(radius + pad).intersects(box):
				discs.append_array(PackedFloat64Array([a.x, a.y, radius]))
				# lago a un lado: nunca tapa el centro, donde llegan las galerías, y deja paso por fuera
				if plane == 2 and radius >= 14.0 and _rnd(w, ni, nj, 632) < 0.55:
					var at := a + Vector2.from_angle(_rnd(w, ni, nj, 633) * TAU) * radius * 0.5
					lakes.append_array(PackedFloat64Array([at.x, at.y, radius * 0.3]))
	# agujeros que caen o salen en este plano: sala y ramal hasta el nodo de su celda
	var world_box := box.grow(c)
	for level in [plane - 1, plane]:
		if level < 0 or level > 2:
			continue
		for hole in holes_in(w, level, world_box):
			var at: Vector2 = hole["c"]
			if box.grow(ROOM_R + WARP_M * 2.0).has_point(at):
				rooms.append_array(PackedFloat64Array([at.x, at.y, ROOM_R]))
			var q := at + _warp(plane, at.x, at.y)
			add_seg.call(q, _node(w, plane, floori(q.x / c), floori(q.y / c)), 2.0)
	# sitios subterráneos: claro y ramal
	for s in _sites(plane, world_box.grow(40.0)):
		var at: Vector2 = s["pos"]
		var r: float = s["radius"]
		if box.grow(r + WARP_M * 2.0).has_point(at):
			rooms.append_array(PackedFloat64Array([at.x, at.y, r]))
		var q := at + _warp(plane, at.x, at.y)
		add_seg.call(q, _node(w, plane, floori(q.x / c), floori(q.y / c)), 2.0)
	var res := {"segs": segs, "discs": discs, "lakes": lakes, "rooms": rooms}
	_cells[key] = res
	return res

## Sitios del plano cuyo centro cae en el rectángulo (coordenadas de superficie).
func _sites(plane: int, box: Rect2) -> Array:
	var res: Array = []
	for s in macro.fixed:
		if s["plane"] == plane and box.has_point(s["pos"]):
			res.append(s)
	var kind := WorldMacro.K_UNDER if plane == 1 else (WorldMacro.K_WRECK if plane >= 5 else -1)
	if kind >= 0:
		var g: float = WorldMacro.GRID[kind]
		for j in range(floori(box.position.y / g), floori(box.end.y / g) + 1):
			for i in range(floori(box.position.x / g), floori(box.end.x / g) + 1):
				var s := macro.grid_site(kind, i, j)
				if not s.is_empty() and s["plane"] == plane and box.has_point(s["pos"]):
					res.append(s)
	return res

## Fondo del mar: solo donde la superficie es mar de la profundidad de ese plano. Con escollos.
func _sea(w: WorldGen3, plane: int, sx: int, sz: int) -> int:
	var s := w.sample2(sx, sz)
	if s.y != WorldGen.W_SEA or (s.z > 2 if plane == 5 else s.z != plane - 3):
		return ROCK
	var n := _n(plane, 505, 1.0 / 11.0).get_noise_2d(sx, sz) + _n(plane, 506, 1.0 / 37.0).get_noise_2d(sx, sz) * 0.5
	if n > 0.75:
		return ROCK
	return HIGH if n < -0.7 else FLOOR

## Interiores: una sala por pecio (12 x 10 m) y por guarida marina (radio 20).
func _inside(sx: int, sz: int) -> int:
	var at := Vector2(sx + 0.5, sz + 0.5)
	for s in macro.fixed:
		if s["kind"] == WorldMacro.K_LAIR and s["plane"] >= 5 and at.distance_to(s["pos"]) < 20.0:
			return FLOOR
	var g: float = WorldMacro.GRID[WorldMacro.K_WRECK]
	var w := macro.grid_site(WorldMacro.K_WRECK, floori(at.x / g), floori(at.y / g))
	if not w.is_empty() and absf(at.x - w["pos"].x) < 6.0 and absf(at.y - w["pos"].y) < 5.0:
		return FLOOR
	return ROCK

# ---------------------------------------------------------------- agujeros

## Agujero natural de la celda (i, j) del nivel `level` (baja del plano level al level+1), o {}.
## {"t": casilla noroeste en superficie, "c": centro, "size": 1-3, "from", "to", "kind": "sima" | "boca"}
func hole(w: WorldGen3, level: int, i: int, j: int) -> Dictionary:
	var key := Vector3i(level, i, j)
	var got: Variant = holes.get(key)
	if got != null:
		return got
	var res := _make_hole(w, level, i, j)
	if holes.size() > 2000:
		holes.clear()
	holes[key] = res
	return res

static func _hole(level: int, t: Vector2i, size: int, kind: String) -> Dictionary:
	return {"t": t, "c": Vector2(t.x + size * 0.5, t.y + size * 0.5), "size": size, "from": level, "to": level + 1, "kind": kind}

## La sima 2x2 garantizada del inicio (sitio K_SINK).
func sink() -> Dictionary:
	if _sink.is_empty():
		for s in macro.fixed:
			if s["kind"] == WorldMacro.K_SINK:
				_sink = _hole(0, Vector2i(s["pos"]) - Vector2i.ONE, 2, "sima")
	return _sink

func _make_hole(w: WorldGen3, level: int, i: int, j: int) -> Dictionary:
	var g: int = HOLE_CELL[level]
	if level == 0:
		var s := sink()
		if not s.is_empty() and floori(float(s["t"].x) / g) == i and floori(float(s["t"].y) / g) == j:
			return s
	var salt := 700 + level * 10
	var roll := _rnd(w, i, j, salt)
	var size := 1 if roll < 0.5 else (2 if roll < 0.85 else 3)
	var mouth := level == 0 and _rnd(w, i, j, salt + 1) < 0.2
	if mouth:
		size = 3
	for k in 8:
		var t := _candidate(w, level, i, j, k)
		if _hole_fits(w, level, t, size):
			return _hole(level, t, size, "boca" if mouth else "sima")
	return {}

## Las 8 posiciones que se prueban en una celda (baratas; comprobar cuál vale es lo caro).
func _candidate(w: WorldGen3, level: int, i: int, j: int, k: int) -> Vector2i:
	var g: int = HOLE_CELL[level]
	var salt := 700 + level * 10
	return Vector2i(floori((i + 0.1 + _rnd(w, i, j, salt + 2 + k) * 0.8) * g),
		floori((j + 0.1 + _rnd(w, i, j, salt + 11 + k) * 0.8) * g))

## ¿Puede haber un agujero de la celda con el centro en el rectángulo?
func _may_touch(w: WorldGen3, level: int, i: int, j: int, box: Rect2) -> bool:
	if holes.has(Vector3i(level, i, j)):
		return true
	if level == 0 and not sink().is_empty() and box.has_point(sink()["c"]):
		return true
	var g: int = HOLE_CELL[level]
	if not box.intersects(Rect2((i + 0.1) * g - 2.0, (j + 0.1) * g - 2.0, 0.8 * g + 4.0, 0.8 * g + 4.0)):
		return false
	var wide := box.grow(1.5)
	for k in 8:
		if wide.has_point(Vector2(_candidate(w, level, i, j, k)) + Vector2.ONE):
			return true
	return false

func _hole_fits(w: WorldGen3, level: int, t: Vector2i, size: int) -> bool:
	if w.dist0(t.x, t.y) > w.d0 - 60.0 or t.length_squared() < 120 * 120:
		return false
	var at := Vector2(t.x + size * 0.5, t.y + size * 0.5)
	# a distancia de los agujeros del nivel de arriba (sus llegadas están en este plano)
	if level > 0:
		for h in holes_in(w, level - 1, Rect2(at, Vector2.ZERO).grow(24.0)):
			if at.distance_to(h["c"]) < 20.0:
				return false
	for p in [level, level + 1]:
		if p > 0:
			for s in _sites(p, Rect2(at, Vector2.ZERO).grow(60.0)):
				if at.distance_to(s["pos"]) < s["radius"] + 8.0:
					return false
	if level > 0:
		return true
	# en la superficie: tierra firme, llana y sin rampas, fuera de los sitios
	for s in macro.surface_sites(t.x - 8, t.y - 8, 16):
		if at.distance_to(s["pos"]) < s["radius"] + 8.0:
			return false
	var lv := w.sample2(t.x, t.y).x
	for dz in range(-1, size + 1):
		for dx in range(-1, size + 1):
			var s := w.sample2(t.x + dx, t.y + dz)
			if s.y != WorldGen.W_NONE or s.x != lv or w.ramp_at(t.x + dx, t.y + dz, s.x) != WorldGen.NONE_RAMP:
				return false
	return true

## Agujeros del nivel dado con el centro dentro del rectángulo (coordenadas de superficie).
func holes_in(w: WorldGen3, level: int, box: Rect2) -> Array:
	var res: Array = []
	var g: int = HOLE_CELL[level]
	for j in range(floori(box.position.y / g), floori(box.end.y / g) + 1):
		for i in range(floori(box.position.x / g), floori(box.end.x / g) + 1):
			if not _may_touch(w, level, i, j, box):     # sin calcular la celda: cuesta
				continue
			var h := hole(w, level, i, j)
			if not h.is_empty() and box.has_point(h["c"]):
				res.append(h)
	return res

## ¿La casilla de superficie está en un agujero (con un metro de margen)? Se llama por cada recurso: primero lo barato.
func on_hole(w: WorldGen3, tx: int, tz: int) -> bool:
	var g: int = HOLE_CELL[0]
	var i := floori(float(tx) / g)
	var j := floori(float(tz) / g)
	var key := Vector2i(i, j)
	var list: Variant = _cands.get(key)
	if list == null:
		list = PackedVector2Array()
		for k in 8:
			list.append(Vector2(_candidate(w, 0, i, j, k)))
		var s := sink()
		if not s.is_empty():
			list.append(Vector2(s["t"]))
		_cands[key] = list
	for c: Vector2 in list:
		if tx >= c.x - 1.0 and tz >= c.y - 1.0 and tx <= c.x + 3.0 and tz <= c.y + 3.0:
			var h := hole(w, 0, i, j)
			if h.is_empty():
				return false
			var t: Vector2i = h["t"]
			return tx >= t.x - 1 and tz >= t.y - 1 and tx <= t.x + h["size"] and tz <= t.y + h["size"]
	return false

# ---------------------------------------------------------------- vetas

## Reparto (%) de una capa; sin estaño su parte va a medias a carbón y cobre.
func shares(plane: int, tin: bool) -> Dictionary:
	var res: Dictionary = data["capas"][str(plane)].duplicate()
	if not tin and res.has("estaño"):
		var half: float = float(res["estaño"]) * 0.5
		res["carbon"] = float(res["carbon"]) + half
		res["cobre"] = float(res["cobre"]) + half
		res.erase("estaño")
	return res

func unique_name() -> String:
	var list: Array = data["unicos"]
	return list[posmod(seed_value * 2654435761 >> 7, list.size())]

## ¿El punto está bajo el reino del estaño?
func tin_at(w: WorldGen3, sx: float, sz: float) -> bool:
	var m := macro.mainland(sx - w.center.x, sz - w.center.y)
	return float(m[0]) > 0.0 and macro.kingdoms[m[2]]["resource"] == "estaño"

func richness(w: WorldGen3, plane: int, sx: int, sz: int) -> float:
	if (plane == 3 or plane == 4) and w.far_sample(sx, sz).w == WorldGen3.R_VOLCANIC:
		return float(data["riqueza_volcanica"])
	return 1.0

## Veta de la celda 8x8 (cx, cz) de un plano 0..4: {"m": mineral, "x", "z": centro en superficie, "r"} o {}.
## En la superficie (plano 0) es el mineral de la celda, para las menas de encima del suelo.
func vein(w: WorldGen3, plane: int, cx: int, cz: int) -> Dictionary:
	var key := Vector3i(plane, cx, cz)
	var got: Variant = _veins.get(key)
	if got != null:
		return got
	if _veins.size() > 20000:
		_veins.clear()
	var res := {}
	var sx := cx * 8 + 4
	var sz := cz * 8 + 4
	var salt := 800 + plane * 1009
	if plane == 0 or _rnd(w, cx, cz, salt) < float(data["veta_por_celda"][str(plane)]) * richness(w, plane, sx, sz):
		var list := shares(plane, plane > 0 and tin_at(w, sx, sz))
		var total := 0.0
		for m in list:
			total += float(list[m])
		var roll := _rnd(w, cx, cz, salt + 1) * total
		var acc := 0.0
		var mineral := ""
		for m in list:
			mineral = m
			acc += float(list[m])
			if roll < acc:
				break
		if mineral == "unico":
			mineral = unique_name()
		res = {"m": mineral, "x": cx * 8 + 2.0 + _rnd(w, cx, cz, salt + 2) * 4.0, "z": cz * 8 + 2.0 + _rnd(w, cx, cz, salt + 3) * 4.0,
			"r": 1.2 + _rnd(w, cx, cz, salt + 4) * 1.4}
	_veins[key] = res
	return res

## Casilla (superficie) de la veta de hierro del inicio: la primera pared del plano 1 a la que se llega andando
## desde la sima, ya fuera de su sala (así queda a la vista).
func start_iron(w: WorldGen3) -> Vector2i:
	if _iron != null:
		return _iron
	var s := sink()
	var found := Vector2i.ZERO
	if not s.is_empty():
		var c := Vector2i(s["c"])
		found = c
		var seen := {c: true}
		var queue: Array = [c]
		var i := 0
		while i < queue.size() and found == c and i < 3000:
			var t: Vector2i = queue[i]
			i += 1
			for d in WorldGen.DIRS:
				var n: Vector2i = t + d
				if seen.has(n):
					continue
				seen[n] = true
				if tile(w, 1, n.x, n.y) != ROCK:
					queue.append(n)
				elif found == c and (n - c).length_squared() >= 36:
					found = n
	_iron = found
	return found

## Mineral de la casilla de roca (planos 1-4) o de la celda (plano 0); "" si no hay.
func ore(w: WorldGen3, plane: int, sx: int, sz: int) -> String:
	if plane > 4:
		return ""
	if plane == 1:
		var s := sink()
		if not s.is_empty() and absi(sx - s["t"].x) < 40 and absi(sz - s["t"].y) < 40:
			var iron := start_iron(w)
			if (Vector2i(sx, sz) - iron).length_squared() <= 3:
				return "hierro"
	var v := vein(w, plane, sx >> 3, sz >> 3)
	if v.is_empty():
		return ""
	if plane == 0:
		return v["m"]
	var d := Vector2(sx + 0.5 - v["x"], sz + 0.5 - v["z"]).length()
	return v["m"] if d + _rnd(w, sx, sz, 805) * 0.9 - 0.45 < v["r"] else ""
