# © 2026 Byleem Codex.
class_name WorldMacro
extends RefCounted
## Lo grande del mundo v3 (MUNDO_V3.md §2, §4 y §6): 8 reinos, costa, estrechos y cordilleras, parcelas de bioma,
## comarca de inicio y sitios reservados. Los datos se preparan una vez y luego solo se leen (se comparten entre
## copias de hilo); los ruidos y las cachés son propios de cada copia.
## Salvo que se diga otra cosa, las coordenadas van relativas al centro del disco (`rx`, `rz`).

const RADIUS := 250000.0
const RING := 140000.0          # del centro del disco al de cada reino
const KR := 65000.0             # radio de un reino
const ISLE_R := 6000.0          # isla central
const ARCH := 30000.0           # rejilla de los archipiélagos
const PARCEL := 24000.0         # rejilla de las parcelas de bioma
const NODE := 64

# regiones (las mismas que WorldGen.R_*; 9 y 10 son nuevas)
const MEADOW := 0
const FOREST := 1
const SNOW := 2
const DRY := 3
const DESERT := 4
const SWAMP := 5
const MOUNTAIN := 7
const VOLCANIC := 9
const TAIGA := 10
## amplitud de las colinas por región
const AMP := [4.0, 5.0, 4.5, 3.0, 3.0, 0.5, 1.0, 5.0, 0.0, 6.0, 5.0]

# tipos de sitio
const K_CAPITAL := 0
const K_CITY := 1
const K_TOWN := 2
const K_VILLAGE := 3
const K_CAMP := 4
const K_RUIN := 5
const K_UNDER := 6
const K_WRECK := 7
const K_LAIR := 8
const K_MAST := 9
const K_MINER := 10             # campamento del viejo minero (solo el del inicio)
const K_SINK := 11              # sima del inicio
const SITE_R := [160.0, 110.0, 70.0, 45.0, 20.0, 14.0, 14.0, 12.0, 28.0, 8.0, 10.0, 6.0]
const GRID := {K_TOWN: 18000.0, K_VILLAGE: 6000.0, K_CAMP: 4000.0, K_RUIN: 1500.0, K_UNDER: 1000.0, K_WRECK: 2000.0}
const GRID_ORDER := [K_TOWN, K_VILLAGE, K_CAMP, K_RUIN, K_UNDER, K_WRECK]
## ningún sitio de rejilla a menos de esto del inicio: la primera aldea y la primera ruina son las garantizadas
const START_CLEAR := {K_TOWN: 1500.0, K_VILLAGE: 1500.0, K_CAMP: 1500.0, K_RUIN: 1300.0, K_UNDER: 500.0, K_WRECK: 1000.0}
const FLAT := 40.0              # metros alrededor de un sitio en los que el terreno se acerca a su altura

var seed_value: int = 1
# ---- datos de solo lectura tras prepare()
var center := Vector2i.ZERO     # centro del disco, en coordenadas de mundo (múltiplo de 64)
var start_kingdom := 0
var k_x := PackedFloat64Array()
var k_z := PackedFloat64Array()
var borders: Array = []         # borders[k] = frontera entre el reino k y el k+1: {type: "estrecho"/"cordillera", width}
var islands: Dictionary = {}    # Vector2i (celda ARCH) -> Vector3(x, z, radio)
var p_x := PackedFloat64Array()     # parcelas de bioma
var p_z := PackedFloat64Array()
var p_k := PackedInt32Array()
var p_b := PackedInt32Array()
var p_grid: Dictionary = {}     # Vector2i (celda PARCEL) -> índice
var kingdoms: Array = []        # ficha de cada reino (pos en coordenadas de mundo)
var fixed: Array = []           # sitios fijos: inicio, capitales, ciudades, guaridas y mástiles
# ---- ruidos y cachés de esta copia
var n_k1: FastNoiseLite
var n_k2: FastNoiseLite
var n_wx: FastNoiseLite
var n_wz: FastNoiseLite
var n_rg: FastNoiseLite
var n_isl: FastNoiseLite
var _grid_cache: Dictionary = {}

func _noise(salt: int, freq: float, octaves: int = 1) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = (seed_value + salt * 7919) & 0x7fffffff
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	n.fractal_octaves = octaves
	return n

func _init_noise() -> void:
	n_k1 = _noise(101, 1.0 / 45000.0)
	n_k2 = _noise(102, 1.0 / 7000.0)
	n_wx = _noise(103, 1.0 / 16000.0)
	n_wz = _noise(104, 1.0 / 16000.0)
	n_rg = _noise(105, 1.0 / 6000.0)
	n_isl = _noise(106, 1.0 / 1500.0)

func hsh(x: int, z: int, salt: int) -> int:
	var v: int = (x * 73856093) ^ (z * 19349663) ^ (salt * 83492791) ^ (seed_value * 2654435761)
	v = (v ^ (v >> 15)) * 2246822519
	v = (v ^ (v >> 13)) * 3266489917
	v = v ^ (v >> 16)
	return v & 0x7fffffff

## 0..1 a partir del hash.
func rnd(x: int, z: int, salt: int) -> float:
	return float(hsh(x, z, salt) % 1000003) / 1000003.0

static func _ss(a: float, b: float, v: float) -> float:
	var t := clampf((v - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Copia para otro hilo: datos compartidos (no cambian), ruidos y cachés nuevos.
func clone() -> WorldMacro:
	var m := WorldMacro.new()
	m.seed_value = seed_value
	m.center = center
	m.start_kingdom = start_kingdom
	m.k_x = k_x
	m.k_z = k_z
	m.borders = borders
	m.islands = islands
	m.p_x = p_x
	m.p_z = p_z
	m.p_k = p_k
	m.p_b = p_b
	m.p_grid = p_grid
	m.kingdoms = kingdoms
	m.fixed = fixed
	m._init_noise()
	return m

func prepare(p_seed: int) -> void:
	seed_value = p_seed
	_init_noise()
	_grid_cache = {}
	_place_kingdoms()
	_find_start()
	_place_islands()
	_place_parcels()
	_assign_biomes()
	_kingdom_cards()
	_place_fixed()

# ---------------------------------------------------------------- reinos y costa

func _place_kingdoms() -> void:
	k_x.resize(8)
	k_z.resize(8)
	for k in 8:
		# rumbo desde el norte en el sentido del reloj; norte = -Z
		var a := deg_to_rad(22.5 + 45.0 * k + (rnd(k, 0, 201) * 10.0 - 5.0))
		var r := RING + rnd(k, 0, 202) * 16000.0 - 8000.0
		k_x[k] = sin(a) * r
		k_z[k] = -cos(a) * r
	start_kingdom = 0 if hsh(0, 0, 203) % 2 == 0 else 7
	# fronteras: las del ecuador (1 y 5) son estrechos; de las otras 6, entre 2 y 4 cordilleras
	var others := [0, 2, 3, 4, 6, 7]
	for i in range(others.size() - 1, 0, -1):
		var j := hsh(i, 0, 204) % (i + 1)
		var t: int = others[i]
		others[i] = others[j]
		others[j] = t
	var n := 2 + hsh(0, 0, 205) % 3
	var ranges := others.slice(0, n)
	# el reino inicial necesita un vecino unido por cordillera (ahí está el estaño)
	var mine := [start_kingdom, posmod(start_kingdom - 1, 8)]
	if not ranges.has(mine[0]) and not ranges.has(mine[1]):
		ranges[0] = mine[hsh(0, 0, 206) % 2]
	borders = []
	for k in 8:
		borders.append({"type": "cordillera" if ranges.has(k) else "estrecho", "width": 8500.0 + rnd(k, 0, 207) * 5000.0})

## Nearest kingdom (por su centro).
func nearest_kingdom(rx: float, rz: float) -> int:
	var best := 0
	var bd := INF
	for k in 8:
		var dx := rx - k_x[k]
		var dz := rz - k_z[k]
		var d := dx * dx + dz * dz
		if d < bd:
			bd = d
			best = k
	return best

## [metros a la costa de la tierra principal (negativo = mar), peso de cordillera, reino más cercano]
func mainland(rx: float, rz: float) -> Array:
	var k := nearest_kingdom(rx, rz)
	var ax := rx - k_x[k]
	var az := rz - k_z[k]
	var d1 := ax * ax + az * az
	var n2 := n_k2.get_noise_2d(rx, rz)
	var c := KR + n_k1.get_noise_2d(rx, rz) * 9000.0 + n2 * 1500.0 - sqrt(d1)
	var mw := 0.0
	for side in 2:
		var j := posmod(k + (1 if side == 0 else -1), 8)
		var bx := rx - k_x[j]
		var bz := rz - k_z[j]
		var sx := k_x[j] - k_x[k]
		var sz := k_z[j] - k_z[k]
		var db := (bx * bx + bz * bz - d1) / (2.0 * sqrt(sx * sx + sz * sz))     # metros a la frontera
		var b: Dictionary = borders[k if side == 0 else j]
		if b["type"] == "estrecho":
			c = minf(c, db - float(b["width"]) * 0.5)
		else:
			mw = maxf(mw, 1.0 - _ss(1500.0, 5000.0, db + n_rg.get_noise_2d(rx, rz) * 1500.0))
	return [c, mw, k]

## Metros a la costa contando la isla central y los archipiélagos.
func coast(rx: float, rz: float, main_c: float) -> float:
	var c := main_c
	var r := sqrt(rx * rx + rz * rz)
	if r < 20000.0:
		c = maxf(c, ISLE_R - r + n_isl.get_noise_2d(rx, rz) * 700.0)
	if c < 0.0:
		var ix := floori(rx / ARCH)
		var iz := floori(rz / ARCH)
		var wob := n_isl.get_noise_2d(rx, rz) * 500.0
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var key := Vector2i(ix + dx, iz + dz)
				if islands.has(key):
					var i: Vector3 = islands[key]
					var ex := rx - i.x
					var ez := rz - i.y
					c = maxf(c, i.z - sqrt(ex * ex + ez * ez) + wob)
	return c

func _place_islands() -> void:
	islands = {}
	var n := ceili(RADIUS / ARCH)
	for j in range(-n, n):
		for i in range(-n, n):
			if hsh(i, j, 210) % 3 != 0:
				continue
			var rad := 1000.0 + rnd(i, j, 211) * 3500.0
			var x := i * ARCH + rad + 600.0 + rnd(i, j, 212) * (ARCH - 2.0 * rad - 1200.0)
			var z := j * ARCH + rad + 600.0 + rnd(i, j, 213) * (ARCH - 2.0 * rad - 1200.0)
			if sqrt(x * x + z * z) > RADIUS - 12000.0:
				continue
			# ninguna isla pegada a tierra: cerraría un estrecho
			if float(mainland(x, z)[0]) > -(rad + 6000.0):
				continue
			islands[Vector2i(i, j)] = Vector3(x, z, rad)

## Inicio: en la orilla del reino inicial que da al mar interior, unos 1 300 m tierra adentro. (0,0) es ese punto.
func _find_start() -> void:
	var a := atan2(k_x[start_kingdom], -k_z[start_kingdom])
	var best := Vector2.ZERO
	# se prefiere el rumbo del reino y 1 300 m tierra adentro; si la orilla queda en la franja cálida o el mar
	# hondo lejos (una ensenada), se prueba más al norte o más cerca del agua (sin salir del reino)
	for turn in [1.0, 0.85, 0.7, 0.55, 0.4, 1.15]:
		var dir := Vector2(sin(a * turn), -cos(a * turn))
		for inland in [1300.0, 900.0, 600.0]:
			var lo := 30000.0
			var hi := lo
			while hi < RING and float(mainland(dir.x * hi, dir.y * hi)[0]) < inland:
				lo = hi
				hi += 500.0
			for i in 12:
				var mid := (lo + hi) * 0.5
				if float(mainland(dir.x * mid, dir.y * mid)[0]) < inland:
					lo = mid
				else:
					hi = mid
			var p := dir * hi
			if best == Vector2.ZERO:
				best = p
			if -p.y >= 61000.0 and nearest_kingdom(p.x, p.y) == start_kingdom and _sea_close(p):
				center = -Vector2i(roundi(p.x / NODE) * NODE, roundi(p.y / NODE) * NODE)
				return
	center = -Vector2i(roundi(best.x / NODE) * NODE, roundi(best.y / NODE) * NODE)

## ¿Hay mar de profundidad 2 a menos de unos 2 400 m?
func _sea_close(p: Vector2) -> bool:
	for k in 24:
		var dir := Vector2.from_angle(TAU * k / 24.0)
		for i in range(3, 25):
			var q := p + dir * (i * 100.0)
			if float(mainland(q.x, q.y)[0]) < -110.0:
				return true
	return false

## Latitud (z - centro) de un punto relativo: es rz.
static func band_of(rz: float) -> int:
	var a := absf(rz)
	if a < 20000.0:
		return 0       # central
	if a < 60000.0:
		return 1       # cálida
	if a <= 160000.0:
		return 2       # templada
	return 3           # fría

# ---------------------------------------------------------------- biomas en parcelas

func _place_parcels() -> void:
	p_x = PackedFloat64Array()
	p_z = PackedFloat64Array()
	p_k = PackedInt32Array()
	p_b = PackedInt32Array()
	p_grid = {}
	var n := ceili(RADIUS / PARCEL)
	for j in range(-n, n):
		for i in range(-n, n):
			var x := (i + 0.5 + rnd(i, j, 220) * 0.7 - 0.35) * PARCEL
			var z := (j + 0.5 + rnd(i, j, 221) * 0.7 - 0.35) * PARCEL
			var m := mainland(x, z)
			if float(m[0]) < 2500.0:
				continue
			p_grid[Vector2i(i, j)] = p_x.size()
			p_x.append(x)
			p_z.append(z)
			p_k.append(m[2])
			p_b.append(-1)

## Parcela del reino k más cercana al punto (ya deformado) y la segunda: [i1, d1, i2, d2]; -1 si no hay.
func two_parcels(qx: float, qz: float, k: int) -> Array:
	var ci := floori(qx / PARCEL)
	var cj := floori(qz / PARCEL)
	var i1 := -1
	var i2 := -1
	var d1 := INF
	var d2 := INF
	for dj in range(-2, 3):
		for di in range(-2, 3):
			var key := Vector2i(ci + di, cj + dj)
			if not p_grid.has(key):
				continue
			var p: int = p_grid[key]
			if p_k[p] != k:
				continue
			var dx := qx - p_x[p]
			var dz := qz - p_z[p]
			var d := dx * dx + dz * dz
			if d < d1:
				d2 = d1
				i2 = i1
				d1 = d
				i1 = p
			elif d < d2:
				d2 = d
				i2 = p
	return [i1, sqrt(d1), i2, sqrt(d2)]

## Deformación de las fronteras de parcela (±3 km).
func warp(rx: float, rz: float) -> Vector2:
	return Vector2(n_wx.get_noise_2d(rx, rz), n_wz.get_noise_2d(rx, rz)) * 3000.0

## Vecinas de cada parcela dentro de su reino (ninguna otra cae en el círculo que las une).
func _adjacency() -> Array:
	var adj: Array = []
	for p in p_x.size():
		adj.append([])
	for p in p_x.size():
		for q in range(p + 1, p_x.size()):
			if p_k[q] != p_k[p]:
				continue
			var mx := (p_x[p] + p_x[q]) * 0.5
			var mz := (p_z[p] + p_z[q]) * 0.5
			var r2 := Vector2(p_x[q] - mx, p_z[q] - mz).length_squared()
			if r2 > PARCEL * PARCEL:
				continue
			var free := true
			for o in p_x.size():
				if o != p and o != q and p_k[o] == p_k[p] and Vector2(p_x[o] - mx, p_z[o] - mz).length_squared() < r2 * 0.6:
					free = false
					break
			if free:
				adj[p].append(q)
				adj[q].append(p)
	return adj

## Vecinas de p (sin contar `skip`) que ya son de la región b.
func _same(adj: Array, p: int, b: int, skip: int = -1) -> int:
	var n := 0
	for q in adj[p]:
		if q != skip and p_b[q] == b:
			n += 1
	return n

## Franja fría: basta con que la parcela (24 km) asome más allá de 160 km.
func _cold(p: int) -> bool:
	return absf(p_z[p]) > 150000.0

func _allowed(p: int, b: int) -> bool:
	if b == DESERT or b == DRY:
		return band_of(p_z[p]) == 1
	if b == SNOW or b == TAIGA:
		return _cold(p)
	return true

## Relleno de una parcela libre según su franja.
func _fill(p: int) -> Array:
	match band_of(p_z[p]):
		1: return [DRY, DESERT, MEADOW, FOREST]
		3: return [TAIGA, SNOW]
	return [FOREST, MEADOW]

## Cuánto se amontonan las regiones de estas parcelas: una pareja pesa poco y una cadena mucho.
func _clump(adj: Array, set_: Dictionary) -> int:
	var n := 0
	for p in set_:
		var s := _same(adj, p, p_b[p])
		n += s * s
	return n

func _around(adj: Array, p: int, q: int) -> Dictionary:
	var res := {p: true, q: true}
	for o in adj[p]:
		res[o] = true
	for o in adj[q]:
		res[o] = true
	return res

## Deshace manchas: intercambia regiones dentro del reino (los cupos no cambian) y repinta el relleno, mientras
## baje el amontonamiento.
func _spread(list: Array, adj: Array, quota: Dictionary, locked: int) -> void:
	for pass_n in 6:
		var changed := false
		for p in list:
			if p == locked or _same(adj, p, p_b[p]) == 0:
				continue
			var a := p_b[p]
			var count := 0
			for o in list:
				count += int(p_b[o] == a)
			if count > int(quota.get(a, 0)):
				var near := _around(adj, p, p)
				for b in _fill(p):
					var before := _clump(adj, near)
					p_b[p] = b
					if _clump(adj, near) < before:
						a = b
						changed = true
						break
					p_b[p] = a
			for q in list:
				var b := p_b[q]
				if q == locked or b == a or not _allowed(p, b) or not _allowed(q, a):
					continue
				var near := _around(adj, p, q)
				var before := _clump(adj, near)
				p_b[p] = b
				p_b[q] = a
				if _clump(adj, near) < before:
					changed = true
					break
				p_b[p] = a
				p_b[q] = b
		if not changed:
			break

func _quota(list: Array, adj: Array, region: int, band: int) -> void:
	var best := -1
	var score := INF
	for p in list:
		if p_b[p] >= 0:
			continue
		var s := rnd(p, region, 223)
		s += _same(adj, p, region) * 10.0
		if band >= 0:
			var a := absf(p_z[p])
			var lo := 20000.0 if band == 1 else 150000.0
			var hi := 60000.0 if band == 1 else RADIUS
			s += maxf(0.0, maxf(lo - a, a - hi)) / 1000.0
		if s < score:
			score = s
			best = p
	if best >= 0:
		p_b[best] = region

func _assign_biomes() -> void:
	var lists: Array = []
	for k in 8:
		lists.append([])
	for p in p_x.size():
		lists[p_k[p]].append(p)
	# la parcela del inicio es pradera (cuenta para el cupo)
	var s := -Vector2(center)
	var w := warp(s.x, s.y)
	var start_p: int = two_parcels(s.x + w.x, s.y + w.y, start_kingdom)[0]
	if start_p >= 0:
		p_b[start_p] = MEADOW
	var adj := _adjacency()
	for k in 8:
		var list: Array = lists[k]
		var warm := list.any(func(p): return band_of(p_z[p]) == 1)
		var cold := list.any(_cold)
		# primero las franjas, que tienen menos sitio donde ir
		if warm:
			_quota(list, adj, DESERT, 1)
			_quota(list, adj, DRY, 1)
		if cold:
			_quota(list, adj, SNOW, 3)
			_quota(list, adj, TAIGA, 3)
		_quota(list, adj, SWAMP, -1)
		_quota(list, adj, MOUNTAIN, -1)
		_quota(list, adj, FOREST, -1)
		_quota(list, adj, FOREST, -1)
		if k != start_kingdom or start_p < 0:
			_quota(list, adj, MEADOW, -1)
		for p in list:
			if p_b[p] >= 0:
				continue
			var cands := _fill(p)
			var low := 1 << 20
			var best: Array = []
			for c in cands:
				var n := _same(adj, p, c)
				if n < low:
					low = n
					best = [c]
				elif n == low:
					best.append(c)
			p_b[p] = best[hsh(p, 1, 222) % best.size()]
		var quota := {SWAMP: 1, MOUNTAIN: 1, FOREST: 2, MEADOW: 1}
		if warm:
			quota[DESERT] = 1
			quota[DRY] = 1
		if cold:
			quota[SNOW] = 1
			quota[TAIGA] = 1
		_spread(list, adj, quota, start_p)
	# 3 volcánicos en el mundo, en reinos distintos y nunca en el inicial
	var order: Array = []
	for k in 8:
		if k != start_kingdom:
			order.append(k)
	order.sort_custom(func(a, b): return hsh(a, 0, 224) < hsh(b, 0, 224))
	var done := 0
	for k in order:
		if done == 3:
			break
		# solo se sustituye una parcela de relleno: las que sobran de su tipo
		var count := {}
		for p in lists[k]:
			count[p_b[p]] = int(count.get(p_b[p], 0)) + 1
		var best := -1
		var score := -1
		for p in lists[k]:
			var b := p_b[p]
			var need := 2 if b == FOREST else 1
			if b == SWAMP or b == MOUNTAIN or int(count[b]) <= need:
				continue
			var sc := int(count[b]) * 1000 + hsh(p, 0, 225) % 1000
			if sc > score:
				score = sc
				best = p
		if best >= 0:
			p_b[best] = VOLCANIC
			done += 1

func _kingdom_cards() -> void:
	var tin_opts: Array = []
	if borders[start_kingdom]["type"] == "cordillera":
		tin_opts.append(posmod(start_kingdom + 1, 8))
	if borders[posmod(start_kingdom - 1, 8)]["type"] == "cordillera":
		tin_opts.append(posmod(start_kingdom - 1, 8))
	var tin: int = tin_opts[hsh(0, 0, 230) % tin_opts.size()]
	var res := {tin: "estaño"}
	# especias, seda y madera ligera: repartidas por los dos hemisferios
	var north: Array = []
	var south: Array = []
	for k in 8:
		if k != tin:
			(north if k_z[k] < 0.0 else south).append(k)
	for l in [north, south]:
		l.sort_custom(func(a, b): return hsh(a, 1, 231) < hsh(b, 1, 231))
	var goods := ["especias", "seda", "madera ligera"]
	for i in 3:
		var from: Array = north if i == 0 else (south if i == 1 else (north if hsh(0, 0, 232) % 2 == 0 else south))
		res[from.pop_front()] = goods[i]
	var rest := north + south
	rest.sort_custom(func(a, b): return hsh(a, 2, 233) < hsh(b, 2, 233))
	var others := ["sal", "ámbar", "mármol", "añil"]
	for i in rest.size():
		res[rest[i]] = others[i]
	kingdoms = []
	for k in 8:
		var biomes := {}
		for p in p_x.size():
			if p_k[p] == k:
				biomes[p_b[p]] = int(biomes.get(p_b[p], 0)) + 1
		kingdoms.append({"id": k, "pos": Vector2(k_x[k] + center.x, k_z[k] + center.y), "radius": KR,
			"north": k_z[k] < 0.0, "start": k == start_kingdom, "resource": res[k], "biomes": biomes,
			"next": posmod(k + 1, 8), "prev": posmod(k - 1, 8),
			"border_next": borders[k]["type"], "border_prev": borders[posmod(k - 1, 8)]["type"]})

# ---------------------------------------------------------------- nodos cada 64 m

## Valores grandes en un punto: [costa, montaña, amplitud de colinas, pantano, deformación x, z, sequedad].
func node_at(rx: float, rz: float) -> PackedFloat64Array:
	var m := mainland(rx, rz)
	var c := coast(rx, rz, m[0])
	var mw: float = m[1]
	var w := warp(rx, rz)
	var amp: float = AMP[FOREST]
	var sw := 0.0
	var dry := 0.0
	var two := two_parcels(rx + w.x, rz + w.y, m[2])
	var a: int = two[0]
	if a >= 0:
		var b: int = two[2]
		var edge: float = (two[3] - two[1]) * 0.5 if b >= 0 else 1.0e9
		if b < 0:
			b = a
		var t := clampf(0.5 + edge / 600.0, 0.0, 1.0)       # el relieve se funde en 600 m
		amp = lerpf(AMP[p_b[b]], AMP[p_b[a]], t)
		sw = lerpf(float(p_b[b] == SWAMP), float(p_b[a] == SWAMP), t)
		dry = lerpf(float(p_b[b] == DESERT or p_b[b] == VOLCANIC), float(p_b[a] == DESERT or p_b[a] == VOLCANIC), t)
		var tm := clampf(0.5 + edge / 3000.0, 0.0, 1.0)
		mw = maxf(mw, lerpf(float(p_b[b] == MOUNTAIN), float(p_b[a] == MOUNTAIN), tm))
	return PackedFloat64Array([c, mw, amp, sw, w.x, w.y, dry])

## Bioma sin parcela (islas): según la latitud.
func default_region(rz: float) -> int:
	match band_of(rz):
		0: return FOREST
		1: return DRY
		2: return FOREST
	return TAIGA

# ---------------------------------------------------------------- sitios

func _site(kind: int, a: int, b: int, rx: float, rz: float, kingdom: int, plane: int = 0) -> Dictionary:
	var h := hsh(a * 16 + kind, b, 240)
	var tier := 1
	match kind:
		K_CAPITAL: tier = 5
		K_CITY: tier = 4
		K_TOWN: tier = 3
		K_VILLAGE: tier = 2
	var pos := Vector2i(roundi(rx) + center.x, roundi(rz) + center.y)
	return {"id": Vector3i(kind, a, b), "kind": kind, "plane": plane, "pos": Vector2(pos), "radius": SITE_R[kind],
		"rot": h % 4, "kingdom": kingdom, "tier": tier, "seed": h}

func _srx(s: Dictionary) -> float:
	return s["pos"].x - center.x

func _srz(s: Dictionary) -> float:
	return s["pos"].y - center.y

## ¿Pisa la reserva de algún sitio fijo del mismo plano?
func _hits_fixed(x: float, z: float, r: float, plane: int) -> bool:
	for s in fixed:
		if s["plane"] == plane and s["kind"] != K_MAST:
			var dx: float = _srx(s) - x
			var dz: float = _srz(s) - z
			var lim: float = s["radius"] + r + 24.0
			if dx * dx + dz * dz < lim * lim:
				return true
	return false

## Punto de tierra llana de sobra para un sitio de radio r.
func _buildable(x: float, z: float, r: float, mountain_ok: bool = false) -> bool:
	var m := mainland(x, z)
	if coast(x, z, m[0]) < r + 140.0:
		return false
	if mountain_ok:
		return true
	return float(node_at(x, z)[1]) < 0.3

## Primer punto válido en espiral desde (x, z).
func _spiral(x: float, z: float, r: float, step: float, k: int, mountain_ok: bool = false) -> Vector2:
	for i in 400:
		var a := i * 2.39996
		var d := step * sqrt(float(i))
		var qx := x + cos(a) * d
		var qz := z + sin(a) * d
		if (k < 0 or nearest_kingdom(qx, qz) == k) and _buildable(qx, qz, r, mountain_ok) and not _hits_fixed(qx, qz, r, 0):
			return Vector2(qx, qz)
	return Vector2(INF, INF)

func _add_at(kind: int, a: int, b: int, p: Vector2, k: int, plane: int = 0) -> Dictionary:
	if not is_finite(p.x):
		return {}
	var s := _site(kind, a, b, p.x, p.y, k, plane)
	fixed.append(s)
	return s

func _place_start() -> void:
	var sx := -float(center.x)
	var sz := -float(center.y)
	# mismo ángulo que los claros del bosque, la laguna y el pedregal de WorldGen
	var base := float(hsh(0, 0, 41) % 360) * PI / 180.0
	var camp := Vector2.from_angle(base + 3.3) * 116.0
	_add_at(K_MINER, 0, 0, Vector2(sx + camp.x, sz + camp.y), start_kingdom)
	var spots := [[K_SINK, 325.0, 2.0], [K_VILLAGE, 450.0, 0.9], [K_RUIN, 900.0, 3.9]]
	for spot in spots:
		var kind: int = spot[0]
		var p := Vector2.ZERO
		for i in 36:
			var a: float = base + spot[2] + i * 0.7
			p = Vector2(sx, sz) + Vector2.from_angle(a) * float(spot[1])
			if _buildable(p.x, p.y, SITE_R[kind]) and not _hits_fixed(p.x, p.y, SITE_R[kind], 0):
				break
		# id con celda 1000000: no choca con las celdas de rejilla
		_add_at(kind, 1000000, 0, p, start_kingdom)

func _place_fixed() -> void:
	fixed = []
	_place_start()
	for k in 8:
		var p := _spiral(k_x[k] + rnd(k, 0, 241) * 8000.0 - 4000.0, k_z[k] + rnd(k, 0, 242) * 8000.0 - 4000.0, 160.0, 900.0, k)
		var cap := _add_at(K_CAPITAL, k, 0, p, k)
		kingdoms[k]["capital"] = cap.get("id", Vector3i.ZERO)
		# puerto: desde el centro del reino hacia fuera hasta la costa del océano
		var port := Vector2(INF, INF)
		var out := Vector2(k_x[k], k_z[k]).normalized()
		for turn in [0.0, 0.25, -0.25, 0.5, -0.5, 0.75, -0.75, 0.12, -0.12, 0.37, -0.37]:
			var dir := out.rotated(turn)
			var t := 30000.0
			while t < 100000.0:
				var q := Vector2(k_x[k], k_z[k]) + dir * t
				var c: float = mainland(q.x, q.y)[0]
				if c < 420.0:
					if c > 260.0 and not _hits_fixed(q.x, q.y, 110.0, 0):
						port = q
					break
				t += clampf((c - 340.0) * 0.6, 60.0, 4000.0)
			if is_finite(port.x):
				break
		var pc := _add_at(K_CITY, k, 0, port, k)
		if not pc.is_empty():
			pc["port"] = true
		for j in [1, 2]:
			var a: float = TAU * rnd(k, j, 243) + j * PI
			_add_at(K_CITY, k, j, _spiral(k_x[k] + cos(a) * 30000.0, k_z[k] + sin(a) * 30000.0, 110.0, 1200.0, k), k)
	_place_lairs()
	# mástil de amarre dentro de cada capital, ciudad y puerto
	var masts: Array = []
	for s in fixed:
		if s["kind"] == K_CAPITAL or s["kind"] == K_CITY:
			var m := _site(K_MAST, s["id"].y, s["id"].z * 2 + int(s["kind"] == K_CITY), _srx(s) + s["radius"] * 0.6, _srz(s), s["kingdom"])
			m["parent"] = s["id"]
			masts.append(m)
	fixed.append_array(masts)

## Parcela de una región, preferentemente en el reino k (o en el hemisferio pedido si k < 0).
func _parcel_of(region: int, k: int, south: int = -1) -> int:
	var best := -1
	var score := INF
	for p in p_x.size():
		if p_b[p] != region:
			continue
		var s := rnd(p, region, 244)
		if k >= 0 and p_k[p] != k:
			s += 10.0
		if south >= 0 and (p_z[p] > 0.0) != (south == 1):
			s += 100.0
		if Vector2(p_x[p] + center.x, p_z[p] + center.y).length() < 16000.0:
			s += 1000.0
		if s < score:
			score = s
			best = p
	return best

## 8 guaridas: bosque (inicial), montaña (reino del estaño), nieve, pantano, desierto, cueva (plano 3),
## mar profundo (plano 7) y bosque del sur. Ninguna a menos de 8 km del inicio.
func _place_lairs() -> void:
	var tin := 0
	for k in 8:
		if kingdoms[k]["resource"] == "estaño":
			tin = k
	var specs := [["bosque", FOREST, start_kingdom, -1, 0], ["montaña", MOUNTAIN, tin, -1, 0], ["nieve", SNOW, -1, -1, 0],
		["pantano", SWAMP, hsh(0, 0, 245) % 8, -1, 0], ["desierto", DESERT, -1, -1, 0], ["cueva", MOUNTAIN, hsh(0, 0, 246) % 8, -1, 3],
		["mar profundo", -1, -1, -1, 7], ["bosque del sur", FOREST, -1, 1, 0]]
	for i in specs.size():
		var sp: Array = specs[i]
		var p := Vector2(INF, INF)
		var k: int = sp[2]
		if sp[1] >= 0:
			var q := _parcel_of(sp[1], k, sp[3])
			if q >= 0:
				k = p_k[q]
				var w := warp(p_x[q], p_z[q])
				var c := Vector2(p_x[q] - w.x, p_z[q] - w.y)
				for j in 200:
					var t := c + Vector2.from_angle(j * 2.39996) * (400.0 * sqrt(float(j)) + 200.0)
					if t.distance_to(-Vector2(center)) > 9000.0 and _buildable(t.x, t.y, 28.0, true) and not _hits_fixed(t.x, t.y, 28.0, 0):
						p = t
						break
		else:
			for j in 600:
				var t := Vector2.from_angle(j * 2.39996 + rnd(0, 0, 247) * TAU) * (30000.0 + j * 300.0)
				if coast(t.x, t.y, mainland(t.x, t.y)[0]) < -8000.0:
					p = t
					k = -1
					break
		var s := _add_at(K_LAIR, i, 0, p, k, sp[4])
		if not s.is_empty():
			s["boss"] = sp[0]

## Sitio de rejilla de la celda (i, j), o {} si no lo hay o lo tapa uno mayor. Depende solo de la semilla.
func grid_site(kind: int, i: int, j: int) -> Dictionary:
	var key := Vector3i(kind, i, j)
	if _grid_cache.has(key):
		return _grid_cache[key]
	if _grid_cache.size() > 20000:
		_grid_cache.clear()
	var s := _make_grid_site(kind, i, j)
	_grid_cache[key] = s
	return s

func _make_grid_site(kind: int, i: int, j: int) -> Dictionary:
	var g: float = GRID[kind]
	# la rejilla va en coordenadas de mundo
	var wx := roundi((i + 0.15 + rnd(i, j, 250 + kind) * 0.7) * g)
	var wz := roundi((j + 0.15 + rnd(i, j, 260 + kind) * 0.7) * g)
	var rx := float(wx - center.x)
	var rz := float(wz - center.y)
	var r: float = SITE_R[kind]
	if rx * rx + rz * rz > (RADIUS - 8000.0) * (RADIUS - 8000.0):
		return {}
	if float(wx) * wx + float(wz) * wz < START_CLEAR[kind] * START_CLEAR[kind]:
		return {}
	var plane := 0
	var m := mainland(rx, rz)
	var c := coast(rx, rz, m[0])
	if kind == K_WRECK:
		if c > -80.0:
			return {}
		plane = 5 if c > -250.0 else (6 if c > -6000.0 else 7)
	elif c < r + 140.0 or (kind != K_UNDER and float(node_at(rx, rz)[1]) >= 0.3):
		return {}
	if kind == K_UNDER:
		plane = 1
	if _hits_fixed(rx, rz, r, plane):
		return {}
	for other in GRID_ORDER:
		if other == kind:
			break
		# solo compiten los del mismo plano
		if (other == K_UNDER or other == K_WRECK) or (plane != 0):
			continue
		var reach: float = SITE_R[other] + r + 24.0
		var og: float = GRID[other]
		for cj in range(floori((wz - reach) / og), floori((wz + reach) / og) + 1):
			for ci in range(floori((wx - reach) / og), floori((wx + reach) / og) + 1):
				var o := grid_site(other, ci, cj)
				if not o.is_empty() and Vector2(o["pos"].x - wx, o["pos"].y - wz).length() < reach:
					return {}
	return _site(kind, i, j, rx, rz, m[2] if c > 0.0 else -1, plane)

## Posición (mundo) del n-ésimo sitio fijo de una clase.
func fixed_of(kind: int, n: int) -> Vector2:
	var list := fixed.filter(func(s): return s["kind"] == kind)
	return list[n % list.size()]["pos"] if not list.is_empty() else Vector2.ZERO

## Sitios cuyo centro está a menos de r de (x, z) (coordenadas de mundo). kind < 0: todos.
func sites_near(x: float, z: float, r: float, kind: int = -1) -> Array:
	var res: Array = []
	for s in fixed:
		if (kind < 0 or s["kind"] == kind) and Vector2(s["pos"].x - x, s["pos"].y - z).length() <= r:
			res.append(s)
	for g in GRID_ORDER:
		if kind >= 0 and g != kind:
			continue
		var cell: float = GRID[g]
		for j in range(floori((z - r) / cell), floori((z + r) / cell) + 1):
			for i in range(floori((x - r) / cell), floori((x + r) / cell) + 1):
				var s := grid_site(g, i, j)
				if not s.is_empty() and Vector2(s["pos"].x - x, s["pos"].y - z).length() <= r:
					res.append(s)
	return res

## Sitios de superficie que tocan el cuadrado [x0, x0+side] ampliado con la franja de aplanado.
func surface_sites(x0: int, z0: int, side: int) -> Array:
	var res: Array = []
	for s in fixed:
		if s["plane"] == 0 and s["kind"] != K_MAST and _touches(s, x0, z0, side):
			res.append(s)
	for g in [K_TOWN, K_VILLAGE, K_CAMP, K_RUIN]:
		var cell: float = GRID[g]
		var reach: float = SITE_R[g] + FLAT
		for j in range(floori((z0 - reach) / cell), floori((z0 + side + reach) / cell) + 1):
			for i in range(floori((x0 - reach) / cell), floori((x0 + side + reach) / cell) + 1):
				var s := grid_site(g, i, j)
				if not s.is_empty() and _touches(s, x0, z0, side):
					res.append(s)
	return res

func _touches(s: Dictionary, x0: int, z0: int, side: int) -> bool:
	var px: float = s["pos"].x
	var pz: float = s["pos"].y
	var dx := maxf(0.0, maxf(x0 - px, px - (x0 + side)))
	var dz := maxf(0.0, maxf(z0 - pz, pz - (z0 + side)))
	var lim: float = s["radius"] + FLAT
	return dx * dx + dz * dz < lim * lim
