# © 2026 Byleem Codex.
class_name WorldGen3
extends WorldGen
## Generador v3 (MUNDO_V3.md): disco de 250 km con 8 reinos, mismos formatos que la v2.
## Lo grande sale de WorldMacro en nodos cada 64 m y se interpola; lo fino, por casilla. Un punto suelto y un trozo
## completo dan lo mismo. El terreno de los planos subterráneos y marinos (§5 y §7), los agujeros y las vetas
## salen de PlanosGen (explore/planos_gen.gd).

const R_VOLCANIC := 9
const R_TAIGA := 10
const PLANE_S := 524288
const PLANE_OFF := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const ROCK_LV := 4
const W_LAVA := 5               # tipo de agua de la lava: pared (nivel de roca), no excavable
const BEACH_M := 60.0
const COMARCA := 3750.0         # domina hasta unos 3 km y funde hasta 4,5
const DENS3 := [[0.001, 0.003, 0.030, 0.0, 0.018, 0.002, 0.0], [0.065, 0.012, 0.008, 0.0, 0.006, 0.010, 0.010]]     # volcánico, taiga
const TREES3 := [["nat_dead_tree"], ["nat_pine", "nat_spruce", "nat_fir_young", "nat_pine_tall", "nat_pine_snowy"]]
const BUSHES3 := [["nat_bush_dry"], ["nat_bush_holly", "nat_bush_blueberry"]]
const ROCKS3 := [["nat_rock_grey", "nat_rock_tall", "nat_rock_big"], ["nat_rock_mossy", "nat_rock_grey"]]
const FLOWERS3 := [[], ["nat_fern", "nat_grass_tall"]]
## bioma del pack con que se dibuja cada región (arte prestado mientras falte el propio)
const ART3 := ["bosque", "bosque", "nieve", "playa", "playa", "bosque", "playa", "bosque", "playa", "bosque", "bosque",
	"playa", "nieve", "nieve", "playa", "playa", "playa", "nieve", "playa"]      # 11-18: planos 1-8
const MAP3 := [Color("8fbb4e"), Color("3f7a34"), Color("eef4f8"), Color("c9a455"), Color("e8cf88"),
	Color("647a52"), Color("f3e3a6"), Color("958a7c"), Color("1f5590"), Color("5a2e2a"), Color("6f9a8c"),
	Color("8a6a4e"), Color("77849c"), Color("5d5478"), Color("7c463c"), Color("7ec8b8"), Color("4c8a6e"), Color("2c3c66"), Color("9a7650")]
const MAP_ROCK := Color("1a1620")

var macro: WorldMacro
var center := Vector2i.ZERO     # centro del disco (geografía y latitud)
var rim := Vector2i.ZERO        # centro del borde: el del disco; con un radio de pruebas menor, el inicio
var _cells: Dictionary = {}     # Vector2i (celda de 64 m) -> [nodos (28 valores), reino, parcelas, sitios]
var _nodes: Dictionary = {}
var planos: PlanosGen
## casillas excavadas (Vector2i en coordenadas de su plano). World lo llena con carve(); los hilos reciben copia.
var exc: Dictionary = {}
var _last_key := Vector2i(1 << 30, 0)   # última celda usada: las casillas vecinas casi siempre son de la misma
var _last: Array = []

func setup(p_seed: int, p_radius: float, pack: PackDB, _p_gen: int = 3) -> void:
	super.setup(p_seed, minf(p_radius, WorldMacro.RADIUS), pack, 3)
	var m := WorldMacro.new()
	m.prepare(p_seed)
	_adopt(m)

func _adopt(m: WorldMacro) -> void:
	macro = m
	center = m.center
	rim = center if radius >= 200000.0 else Vector2i.ZERO
	_cells = {}
	_nodes = {}
	_last_key = Vector2i(1 << 30, 0)
	var data: Dictionary = {} if planos == null else planos.data
	planos = PlanosGen.new()
	planos.setup(seed_value, m, data)

## Comparte los datos ya preparados: copia en menos de 2 ms.
func for_thread() -> WorldGen:
	var w := WorldGen3.new()
	w._setup_noise(seed_value, radius)
	w.pools = pools.duplicate(true)
	w.biome_ids = biome_ids.duplicate()
	var copy := macro.clone()
	w._adopt(copy)
	w.planos.setup(seed_value, copy, planos.data)
	w.planos.holes = planos.holes.duplicate()
	w.exc = exc.duplicate()
	return w

func _setup_noise(p_seed: int, p_radius: float) -> void:
	super.setup(p_seed, p_radius, null, 3)

# ---------------------------------------------------------------- planos y borde

## Los planos se cuentan desde el centro del disco, no desde el inicio: el disco llega a más de S/2 de (0,0).
func plane_of(x: float, z: float) -> int:
	var k := Vector2i(roundi((x - center.x) / PLANE_S), roundi((z - center.y) / PLANE_S))
	return maxi(PLANE_OFF.find(k), 0)

func to_plane(x: float, z: float, plane: int) -> Array:
	var d: Vector2i = PLANE_OFF[plane] - PLANE_OFF[plane_of(x, z)]
	return [x + float(d.x * PLANE_S), z + float(d.y * PLANE_S)]

## Metros desde el centro del borde (en cualquier plano).
func dist0(tx: int, tz: int) -> float:
	var x := float(tx - center.x)
	var z := float(tz - center.y)
	if absf(x) > PLANE_S / 2 or absf(z) > PLANE_S / 2:
		x -= float(roundi(x / PLANE_S) * PLANE_S)
		z -= float(roundi(z / PLANE_S) * PLANE_S)
	x += center.x - rim.x
	z += center.y - rim.y
	return sqrt(x * x + z * z)

func outside(x: float, z: float) -> bool:
	var s := to_plane(x, z, 0)
	var dx: float = s[0] - rim.x
	var dz: float = s[1] - rim.y
	return sqrt(dx * dx + dz * dz) > radius - 1.0

func latitude(z: float) -> float:
	var rz := z - center.y
	return rz - float(roundi(rz / PLANE_S) * PLANE_S)

## Pared maciza de un plano (ni suelo, ni agua, ni lava, ni excavada). Solo se excava en los planos 1-4.
func is_rock(tx: int, tz: int) -> bool:
	if plane_of(tx, tz) == 0:
		return false
	var s := sample2(tx, tz)
	return s.x == ROCK_LV and s.y == W_NONE

func is_carved(tx: int, tz: int) -> bool:
	return exc.has(Vector2i(tx, tz)) or (carved.is_valid() and carved.call(tx, tz))

## Excava una casilla de roca. Quien lo llame debe rehacer el trozo y sus vecinos.
func carve(t: Vector2i) -> void:
	exc[t] = true
	_wins.clear()

## Casilla de un plano distinto de la superficie: roca (nivel 4), suelo 1-2, agua 0 o lava.
func _plane_sample(tx: int, tz: int) -> Vector4i:
	var plane := plane_of(tx, tz)
	if plane == 0 or dist0(tx, tz) > radius + MT_EXTRA:
		return Vector4i(1000, W_NONE, 0, R_MOUNTAIN)
	var region := 10 + plane
	if dist0(tx, tz) >= d0:
		return Vector4i(ROCK_LV, W_NONE, 0, region)
	var off: Vector2i = PLANE_OFF[plane] * PLANE_S
	var k := planos.tile(self, plane, tx - off.x, tz - off.y)
	if k == PlanosGen.ROCK and is_carved(tx, tz):
		k = PlanosGen.FLOOR          # a la altura del suelo vecino (las galerías van a nivel 1)
	match k:
		PlanosGen.FLOOR: return Vector4i(1, W_NONE, 0, region)
		PlanosGen.HIGH: return Vector4i(2, W_NONE, 0, region)
		PlanosGen.WATER: return Vector4i(0, W_LAKE, 1, region)
		PlanosGen.LAVA: return Vector4i(ROCK_LV, W_LAVA, W_LAVA, region)
	return Vector4i(ROCK_LV, W_NONE, 0, region)

func solid_tile(tx: int, tz: int) -> bool:
	return plane_of(tx, tz) != 0 and sample2(tx, tz).x >= ROCK_LV

## Junto a lo excavado no hay contorno orgánico: un túnel de 1 m se recorre entero.
func sample_lv(x: float, z: float, lv: PackedInt32Array, rp: PackedByteArray, wt: PackedByteArray, ox: int, oz: int, w: int) -> int:
	if not exc.is_empty() or carved.is_valid():
		var tx := floori(x)
		var tz := floori(z)
		if plane_of(tx, tz) != 0:
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					if is_carved(tx + dx, tz + dz):
						return lv[(tx - ox) + (tz - oz) * w]
	return super.sample_lv(x, z, lv, rp, wt, ox, oz, w)

## Bajo tierra no hay montaña del borde: se borra después para no pagar la comprobación casilla a casilla.
func gen_chunk(cx: int, cz: int) -> Dictionary:
	var res := super.gen_chunk(cx, cz)
	if plane_of(cx * CS, cz * CS) != 0:
		res["mt"].fill(0)
	return res

# ---------------------------------------------------------------- vetas y agujeros

## Mineral de la casilla: planos 1-4 solo en roca; en la superficie, el de la celda (menas sobre el suelo).
func ore_at(tx: int, tz: int) -> String:
	var plane := plane_of(tx, tz)
	if plane > 4 or (plane > 0 and not is_rock(tx, tz)):
		return ""
	var off: Vector2i = PLANE_OFF[plane] * PLANE_S
	return planos.ore(self, plane, tx - off.x, tz - off.y)

func richness(x: float, z: float) -> float:
	var s := to_plane(x, z, 0)
	return planos.richness(self, plane_of(x, z), floori(s[0]), floori(s[1]))

## Agujeros que salen del plano del punto o llegan a él. "t" es la casilla noroeste en el plano `from`;
## la llegada es to_plane(t, to).
func holes_near(x: float, z: float, r: float) -> Array:
	var plane := plane_of(x, z)
	var s := to_plane(x, z, 0)
	var at := Vector2(s[0], s[1])
	var res: Array = []
	for level in [plane - 1, plane]:
		if level < 0 or level > 2 or plane > 3:
			continue
		var off: Vector2i = PLANE_OFF[level] * PLANE_S
		for h in planos.holes_in(self, level, Rect2(at, Vector2.ZERO).grow(r + 1.0)):
			if at.distance_to(h["c"]) <= r:
				res.append({"t": h["t"] + off, "size": h["size"], "from": h["from"], "to": h["to"], "kind": h["kind"]})
	return res


# ---------------------------------------------------------------- reinos y sitios

func kingdom_at(x: float, z: float) -> int:
	if plane_of(x, z) >= 5:
		return -1
	var s := to_plane(x, z, 0)
	var m := macro.mainland(s[0] - center.x, s[1] - center.y)
	return m[2] if float(m[0]) > 0.0 else -1

func kingdom(i: int) -> Dictionary:
	return macro.kingdoms[i] if i >= 0 and i < macro.kingdoms.size() else {}

## Posiciones siempre en coordenadas de superficie; en un plano distinto de 0 solo salen los de ese plano.
func sites_near(x: float, z: float, r: float, kind := -1) -> Array:
	var p := plane_of(x, z)
	var s := to_plane(x, z, 0)
	var res := macro.sites_near(s[0], s[1], r, kind)
	return res if p == 0 else res.filter(func(q): return q["plane"] == p)

func site_at(t: Vector2i) -> Dictionary:
	if plane_of(t.x, t.y) != 0:
		return {}
	for s in _cell(t.x >> 6, t.y >> 6)[3]:
		var p: Vector2 = s["pos"]
		if Vector2(t.x + 0.5 - p.x, t.y + 0.5 - p.y).length() <= s["radius"]:
			return s
	return {}

# ---------------------------------------------------------------- muestreo

func _node(i: int, j: int) -> PackedFloat64Array:
	var key := Vector2i(i, j)
	if not _nodes.has(key):
		if _nodes.size() > 8192:
			_nodes.clear()
		_nodes[key] = macro.node_at(float(i * 64 - center.x), float(j * 64 - center.y))
	return _nodes[key]

## Celda de 64 m: sus 4 nodos, el reino y las parcelas que compiten dentro, y los sitios que la tocan.
func _cell(i: int, j: int) -> Array:
	var key := Vector2i(i, j)
	if key == _last_key:
		return _last
	var c: Variant = _cells.get(key)
	if c != null:
		_last_key = key
		_last = c
		return c
	if _cells.size() > 4096:
		_cells.clear()
	var f := PackedFloat64Array()
	f.append_array(_node(i, j))
	f.append_array(_node(i + 1, j))
	f.append_array(_node(i, j + 1))
	f.append_array(_node(i + 1, j + 1))
	var rx := float(i * 64 + 32 - center.x)
	var rz := float(j * 64 + 32 - center.y)
	var k := macro.nearest_kingdom(rx, rz)
	var w := macro.warp(rx, rz)
	var two := macro.two_parcels(rx + w.x, rz + w.y, k)
	var cands := PackedInt32Array()
	if two[0] >= 0:
		cands.append(two[0])
		# la mezcla por casilla solo puede llegar a unos 250 m del límite
		if two[2] >= 0 and two[3] - two[1] < 700.0:
			cands.append(two[2])
	var res := [f, k, cands, macro.surface_sites(i * 64, j * 64, 64)]
	_cells[key] = res
	_last_key = key
	_last = res
	return res

## Región de tierra según las parcelas (q = punto relativo ya deformado); `mix` desplaza el límite.
func _parcel_region(cands: PackedInt32Array, qx: float, qz: float, rz: float, mix: float) -> int:
	if cands.is_empty():
		return macro.default_region(rz)
	var a := cands[0]
	if cands.size() > 1:
		var b := cands[1]
		var ax := qx - macro.p_x[a]
		var az := qz - macro.p_z[a]
		var bx := qx - macro.p_x[b]
		var bz := qz - macro.p_z[b]
		if (sqrt(bx * bx + bz * bz) - sqrt(ax * ax + az * az)) * 0.5 + mix < 0.0:
			a = b
	return macro.p_b[a]

## La comarca del inicio: pradera con manchas de bosque.
func _comarca_region(tx: int, tz: int, ds: float) -> int:
	if ds < 400.0 and Vector2(tx, tz).distance_to(spawn_forest) < 52.0 + n_band.get_noise_2d(tx, tz) * 16.0:
		return R_FOREST
	if ds > 170.0 and n_warp.get_noise_2d(tx * 0.6 + 500.0, tz * 0.6) > 0.3:
		return R_FOREST
	return R_MEADOW

static func _depth_of(c: float) -> int:
	if c >= -40.0:
		return 1
	if c >= -250.0:
		return 2
	return 3 if c >= -6000.0 else 4

## Casilla: Vector4i(nivel, tipo de agua, profundidad 0-4, región), como la v2.
func sample2(tx: int, tz: int) -> Vector4i:
	if tx - center.x > PLANE_S / 2 or center.x - tx > PLANE_S / 2 or tz - center.y > PLANE_S / 2 or center.y - tz > PLANE_S / 2:
		return _plane_sample(tx, tz)
	var ex0 := float(tx - rim.x)
	var ez0 := float(tz - rim.y)
	var d := sqrt(ex0 * ex0 + ez0 * ez0)     # como dist0, ya sabiendo que es superficie
	if d > radius + MT_EXTRA:
		return Vector4i(1000, W_NONE, 0, R_MOUNTAIN)
	var cell := _cell(tx >> 6, tz >> 6)
	var f: PackedFloat64Array = cell[0]
	var fx := (tx & 63) / 64.0
	var fz := (tz & 63) / 64.0
	var w00 := (1.0 - fx) * (1.0 - fz)
	var w10 := fx * (1.0 - fz)
	var w01 := (1.0 - fx) * fz
	var w11 := fx * fz
	var c := f[0] * w00 + f[7] * w10 + f[14] * w01 + f[21] * w11
	# el ruido fino de la costa (±60 m) solo se pide donde puede cambiar algo
	if c < 400.0 and (c > -320.0 or absf(c + 6000.0) < 64.0):
		c += n_coast.get_noise_2d(tx, tz) * 60.0
	if c < 0.0 and d < d0:
		return Vector4i(0, W_SEA, _depth_of(c), R_SEA)
	var ds := sqrt(float(tx) * tx + float(tz) * tz)       # metros al inicio
	var mw := f[1] * w00 + f[8] * w10 + f[15] * w01 + f[22] * w11
	var amp := f[2] * w00 + f[9] * w10 + f[16] * w01 + f[23] * w11
	var sw := f[3] * w00 + f[10] * w10 + f[17] * w01 + f[24] * w11
	var rz := float(tz - center.y)
	var comarca := ds < 5000.0 and ds < COMARCA + n_warp.get_noise_2d(tx * 0.2, tz * 0.2) * 900.0
	if ds < 4500.0:
		var k := _ss(1800.0, 4500.0, ds)
		mw *= k
		sw *= k
		amp = lerpf(4.0, amp, k)
	if ds > 250.0:
		mw = maxf(mw, _ss(0.56, 0.76, n_crag.get_noise_2d(tx, tz)) * _ss(250.0, 600.0, ds))    # afloramientos
	var region: int
	if c < BEACH_M:
		region = R_BEACH
	elif comarca:
		region = R_MOUNTAIN if mw > 0.45 else _comarca_region(tx, tz, ds)
	else:
		var qx := float(tx - center.x) + f[4] * w00 + f[11] * w10 + f[18] * w01 + f[25] * w11
		var qz := rz + f[5] * w00 + f[12] * w10 + f[19] * w01 + f[26] * w11
		var cands: PackedInt32Array = cell[2]
		if cands.size() == 1:
			region = macro.p_b[cands[0]]
		else:
			region = _parcel_region(cands, qx, qz, rz, n_band.get_noise_2d(tx, tz) * 90.0 + n_wx.get_noise_2d(tx * 0.05, tz * 0.05) * 120.0)
		if mw > 0.35 and mw + n_band.get_noise_2d(tx, tz) * 0.08 > 0.45:
			region = R_MOUNTAIN
		elif region == R_MOUNTAIN:
			region = R_MEADOW        # la falda de la sierra
	if ds < SPAWN_FLAT:
		return Vector4i(1, W_NONE, 0, region)
	# colinas suaves (menos de 1 nivel por casilla) y relieve de montaña
	var h := 1.0 + maxf(0.0, n_hill.get_noise_2d(tx, tz) + 0.2) * amp
	if mw > 0.0:
		h += mw * (2.0 + maxf(0.0, n_peak.get_noise_2d(tx, tz) + 0.4) * 12.0)
	var swamp := sw * (1.0 - mw)
	h = lerpf(h, 1.3, swamp)
	h = minf(h, 1.0 + maxf(0.0, c - BEACH_M) / 12.0)
	var water := W_NONE
	var depth := 0
	var wd := 9999.0      # metros aproximados hasta el agua dulce más cercana
	# sitios que alcanzan esta casilla: sin agua dentro y terreno llevado a su altura
	var site_d := 1.0e9    # metros desde el borde de la reserva más cercana
	var site: Dictionary = {}
	for s in cell[3]:
		var p: Vector2 = s["pos"]
		var ex := tx + 0.5 - p.x
		var ez := tz + 0.5 - p.y
		var e := sqrt(ex * ex + ez * ez) - float(s["radius"])
		if e < site_d and e < WorldMacro.FLAT:
			site_d = e
			site = s
	if d < d0:
		# desierto y volcán secan el agua poco a poco (un corte brusco dejaría escalones)
		var dry := f[6] * w00 + f[13] * w10 + f[20] * w01 + f[27] * w11
		var rv := river2(tx, tz)
		rv.y *= _ss(60.0, 220.0, ds) * clampf(1.0 - dry * 2.0, 0.0, 1.0)      # los ríos se afinan hasta desaparecer junto al inicio
		wd = maxf(0.0, rv.x - rv.y) / 0.0013 + dry * 300.0
		if rv.x < rv.y:
			water = W_RIVER
			depth = 1 if rv.x > rv.y * 0.35 else 2
		if dry < 0.99:
			var lk := n_lake.get_noise_2d(tx, tz)
			wd = minf(wd, maxf(0.0, LAKE_T - lk) / 0.008 + dry * 300.0)
			if lk > LAKE_T + (1.0 - _ss(60.0, 220.0, ds)) + dry:
				water = W_LAKE
				depth = 1 if lk < LAKE_T + 0.07 else 2
		if ds < 400.0:
			var pd := Vector2(tx, tz).distance_to(spawn_pond) - 13.0 - n_band.get_noise_2d(tx, tz) * 4.0
			wd = minf(wd, maxf(0.0, pd))
			if pd < 0.0:
				water = W_LAKE
				depth = 1 if pd > -5.0 else 2
		if site_d < 12.0:
			wd = maxf(wd, 12.0 - site_d)
			water = W_NONE
			depth = 0
		h = minf(h, 1.0 + wd / 9.0)
		if water == W_NONE and swamp > 0.6 and h < 1.6 and site_d >= 12.0 and n_pond.get_noise_2d(tx, tz) > 0.36:
			water = W_POND
			depth = 1
	if ds < 64.0:
		h = minf(h, 1.0 + (ds - SPAWN_FLAT) / 12.0)
	if not site.is_empty():
		var p: Vector2 = site["pos"]
		var base := float(clampi(roundi(1.0 + maxf(0.0, n_hill.get_noise_2d(p.x, p.y) + 0.2) * 3.0), 1, 2))
		var slack := maxf(0.0, site_d) * 0.5
		h = clampf(h, base - slack, base + slack)
		if water == W_NONE:
			h = minf(h, 1.0 + wd / 9.0)
	var lv := maxi(int(h), 1)
	if water != W_NONE:
		lv = 0
	elif mw > 0.6 and wd > 40.0 and site.is_empty():
		# acantilado: muros de hasta 3 niveles que se deshacen en escalones junto a los pasos, el agua y el pie de la sierra
		var room := mini(cliff_room(tx, tz), mini(int(ceilf((wd - 40.0) / 3.0)), int(ceilf((mw - 0.6) * 25.0))))
		if room > 0:
			lv = maxi(maxi(lv / 3 * 3, lv - room), 1)
	var rise := mount_rise(tx, tz, d) if d >= d0 else 0
	if rise > 0:
		var k2 := (d0 - 1.0) / d
		var front := sample2(rim.x + roundi((tx - rim.x) * k2), rim.y + roundi((tz - rim.y) * k2)).x
		return Vector4i(maxi(maxi(lv, front), 1) + rise, W_NONE, 0, R_SNOW if WorldMacro.band_of(rz) == 3 else R_MOUNTAIN)
	return Vector4i(lv, water, depth, region)

func level(tx: int, tz: int) -> int:
	return sample2(tx, tz).x

func near_river(tx: int, tz: int) -> bool:
	if tx * tx + tz * tz <= 40000:
		return false
	var rv := river2(tx, tz)
	return rv.x < rv.y + 0.0065

func art_of(s: Vector4i) -> int:
	var name: String = ART3[s.w]
	if s.w == R_MOUNTAIN and s.x >= 14:
		name = "nieve"
	return maxi(biome_ids.find(name), 0)

func soil_of(tx: int, tz: int, s: Vector4i) -> int:
	if s.w > R_TAIGA:
		return S_SAND if s.w >= 15 and s.w <= 17 else (S_CLAY if s.y == W_LAKE else S_GRAVEL)
	if s.w == R_VOLCANIC and s.y == W_NONE:
		return S_GRAVEL
	return super.soil_of(tx, tz, s)

func _kind2(tx: int, tz: int, s: Vector4i, soil: int) -> int:
	if s.w > R_TAIGA:
		if s.y == W_LAKE:
			return K_WATER
		return K_ALT if n_alt.get_noise_2d(tx, tz) > 0.3 else K_FLOOR
	if s.y == W_NONE and s.w == R_VOLCANIC:
		return K_PATH if n_alt.get_noise_2d(tx, tz) > -0.1 else K_ALT
	return super._kind2(tx, tz, s, soil)

## Recursos: las tablas de la v2 y las de las regiones nuevas; nada dentro de los sitios ni en la roca.
func _prop2(tx: int, tz: int, s: Vector4i, ramp: int) -> Dictionary:
	var lv := s.x
	if s.y != W_NONE or ramp != NONE_RAMP or lv >= 1000 or absi(tx - center.x) > PLANE_S / 2 or absi(tz - center.y) > PLANE_S / 2:
		return {}
	var ds := sqrt(float(tx) * tx + float(tz) * tz)
	if ds < 5.0:
		return {}
	for st in _cell(tx >> 6, tz >> 6)[3]:
		var p: Vector2 = st["pos"]
		var ex := tx + 0.5 - p.x
		var ez := tz + 0.5 - p.y
		var reach: float = st["radius"] + 2.0
		if ex * ex + ez * ez < reach * reach:
			return {}
	var d := dist0(tx, tz)
	if d > d0 - 4.0:
		var e := _edge_prop(tx, tz, biome_ids[art_of(s)], lv, d)
		if not e.is_empty() or d >= d0:
			return e
	var region := s.w
	var extra := region - R_VOLCANIC      # >= 0: regiones propias de la v3
	var dens: Array = DENS2[region] if extra < 0 else DENS3[extra]
	if region == R_MOUNTAIN and n_ore.get_noise_2d(tx, tz) > 0.5:
		dens = [dens[0], dens[1], dens[2], 0.22, dens[4], dens[5], dens[6]]
	if ds < 200.0 and Vector2(tx, tz).distance_to(spawn_rocks) < 16.0:
		dens = [0.0, 0.004, 0.13, 0.035, 0.09, 0.004, 0.01]    # pedregal del inicio, con alguna veta
	var r := float(hsh(tx, tz, 21) % 100000) / 100000.0
	var acc := 0.0
	for i in 7:
		acc += float(dens[i])
		if r < acc:
			var kind: String = KINDS2[i]
			var hh := hsh(tx, tz, 22)
			var pool: Array
			match i:
				0: pool = TREES2[region] if extra < 0 else TREES3[extra]
				1: pool = BUSHES2[region] if extra < 0 else BUSHES3[extra]
				2:
					pool = ROCKS2[region] if extra < 0 else ROCKS3[extra]
					if pool.is_empty():
						pool = ROCKS2[R_MEADOW]
				3: pool = [planos.data["sprite_superficie"][planos.ore(self, 0, tx, tz)]]   # reparto de la capa 0
				4: pool = PEBBLES2
				5: pool = TWIGS2
				6: pool = FLOWERS2[region] if extra < 0 else FLOWERS3[extra]
			if pool.is_empty() or planos.on_hole(self, tx, tz):
				return {}
			return _prop(tx, tz, pool[hh % pool.size()], kind, hh)
	return {}

func prop_at(tx: int, tz: int) -> Dictionary:
	if plane_of(tx, tz) != 0:
		return {}
	return super.prop_at(tx, tz)

# ---------------------------------------------------------------- mapas

## Muestra barata (sin ríos, lagos ni sitios) para mapas y vista lejana.
func far_sample(x: float, z: float) -> Vector4i:
	var tx := floori(x)
	var tz := floori(z)
	if plane_of(x, z) != 0:
		return sample2(tx, tz)
	var d := dist0(tx, tz)
	if d > radius + MT_EXTRA:
		return Vector4i(1000, W_NONE, 0, R_MOUNTAIN)
	var rx := float(tx - center.x)
	var rz := float(tz - center.y)
	var f := macro.node_at(rx, rz)
	var c := f[0] + n_coast.get_noise_2d(tx, tz) * 60.0
	if c < 0.0 and d < d0:
		return Vector4i(0, W_SEA, _depth_of(c), R_SEA)
	var mw := f[1]
	var ds := sqrt(float(tx) * tx + float(tz) * tz)
	var region: int
	if c < BEACH_M:
		region = R_BEACH
	elif ds < COMARCA:
		region = _comarca_region(tx, tz, ds)
	else:
		var two := macro.two_parcels(rx + f[4], rz + f[5], macro.nearest_kingdom(rx, rz))
		region = macro.p_b[two[0]] if two[0] >= 0 else macro.default_region(rz)
		if mw > 0.45:
			region = R_MOUNTAIN
		elif region == R_MOUNTAIN:
			region = R_MEADOW
	var h := 1.0 + maxf(0.0, n_hill.get_noise_2d(tx, tz) + 0.2) * f[2]
	if mw > 0.0:
		h += mw * (2.0 + maxf(0.0, n_peak.get_noise_2d(tx, tz) + 0.4) * 12.0)
	h = minf(lerpf(h, 1.3, f[3] * (1.0 - mw)), 1.0 + maxf(0.0, c - BEACH_M) / 12.0)
	return Vector4i(maxi(int(h), 1) + mount_rise(tx, tz, d), W_NONE, 0, region)

func map_color(x: float, z: float) -> Color:
	var s := far_sample(x, z)
	if s.x >= 1000:
		return Color("eeddb0")
	if s.y == W_SEA:
		return [Color("6fc0e0"), Color("6fc0e0"), Color("3a80c0"), Color("1f5590"), Color("12325c")][s.z]
	if s.y != W_NONE:
		return Color("ff6a1a") if s.y == W_LAVA else Color("3a8fd4")
	if plane_of(x, z) != 0 and s.x == ROCK_LV:
		return MAP_ROCK
	return MAP3[s.w]
