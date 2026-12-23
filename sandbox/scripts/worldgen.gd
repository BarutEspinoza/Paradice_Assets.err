# © 2026 Byleem Codex.
class_name WorldGen
extends RefCounted
## Generacion determinista del mundo (semilla + coordenadas). Sin estado mutable tras set_seed():
## es seguro llamarlo desde hilos de trabajo. Todas las posiciones se manejan como float64 (GDScript)
## y como enteros de baldosa, asi que a 62 km del origen no se pierde precision.

const CS := 16                 # metros (baldosas) por lado de chunk
const PAD := 3                 # borde extra de niveles alrededor del chunk
const W := CS + 2 * PAD
const SPAWN_FLAT := 16.0
const WARP := 0.42             # m que se deforma como mucho el contorno de las terrazas
const LIFT := 0.12             # ondulación de la altura de cada nivel (desniveles de 0.76 a 1.24 m: se saltan igual)
const LEDGE := 7.0             # ancho medio de las repisas de la montaña del borde
const MT_EXTRA := 24.0         # metros de montaña dibujada más allá del radio
const NONE_RAMP := 255
const K_FLOOR := 0
const K_ALT := 1
const K_PATH := 2
const K_WATER := 3
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]  # +x -x +z -z

var seed_value: int = 1
var radius: float = 62500.0
var band: float = 5000.0
var d0: float = 57500.0
var biome_ids: Array = ["bosque"]
var pools: Dictionary = {}     # bioma -> tipo -> [ids de sprite]
var n_h: FastNoiseLite
var n_d: FastNoiseLite
var n_t: FastNoiseLite
var n_m: FastNoiseLite
var n_w: FastNoiseLite
var n_alt: FastNoiseLite
var n_p: FastNoiseLite
var n_sc: FastNoiseLite       # manchas de densidad de los detalles del suelo
var n_wx: FastNoiseLite       # deformación del contorno de las terrazas
var n_wz: FastNoiseLite
var n_hh: FastNoiseLite       # ondulación de altura
var n_mt: FastNoiseLite       # repisas y picos de la montaña
# ventanas 7x7 en caché de ground_h (solo hilo principal)
var _wins: Dictionary = {}      # últimas ventanas calculadas (colisiones consultan varias casillas por fotograma)

const DENSITY := {
	"bosque": {"tree": 0.045, "bush": 0.022, "rock": 0.009, "ore": 0.004, "flower": 0.05},
	"nieve": {"tree": 0.03, "bush": 0.008, "rock": 0.016, "ore": 0.005, "flower": 0.0},
	"playa": {"tree": 0.008, "bush": 0.006, "rock": 0.012, "ore": 0.003, "flower": 0.02},
}
const KIND_CATS := {"tree": ["naturaleza/arboles"], "bush": ["naturaleza/arbustos"], "rock": ["naturaleza/rocas"],
	"ore": ["naturaleza/minerales"], "flower": ["naturaleza/flores", "naturaleza/hierbas", "naturaleza/desierto_agua"]}

func _mk(salt: int, freq: float, octaves: int = 1) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = (seed_value + salt * 7919) & 0x7fffffff
	n.frequency = freq
	if octaves > 1:
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = octaves
	else:
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
	return n

func setup(p_seed: int, p_radius: float, pack: PackDB) -> void:
	seed_value = p_seed
	set_radius(p_radius)
	n_h = _mk(1, 0.014, 3)
	n_d = _mk(2, 0.07)
	n_t = _mk(3, 0.0035, 2)
	n_m = _mk(4, 0.0045, 2)
	n_w = _mk(5, 0.022)
	n_alt = _mk(6, 0.05)
	n_p = _mk(7, 0.012)
	n_sc = _mk(8, 0.22)
	n_wx = _mk(9, 0.45, 2)
	n_wz = _mk(10, 0.45, 2)
	n_hh = _mk(11, 0.07)
	n_mt = _mk(12, 0.05)
	_wins.clear()
	pools.clear()
	if pack != null and pack.ok:
		biome_ids = pack.biome_ids.duplicate()
		for b in biome_ids:
			pools[b] = {}
			for kind in KIND_CATS:
				var arr: Array = []
				for cat in KIND_CATS[kind]:
					arr.append_array(pack.sprites_of(cat, b))
				pools[b][kind] = arr

func set_radius(r: float) -> void:
	radius = r
	band = clampf(r * 0.08, 40.0, 5000.0)
	d0 = r - band
	_wins.clear()

func hsh(x: int, z: int, salt: int) -> int:
	var v: int = (x * 73856093) ^ (z * 19349663) ^ (salt * 83492791) ^ (seed_value * 2654435761)
	v = (v ^ (v >> 15)) * 2246822519
	v = (v ^ (v >> 13)) * 3266489917
	v = v ^ (v >> 16)
	return v & 0x7fffffff

func dist0(tx: int, tz: int) -> float:
	return sqrt(float(tx) * float(tx) + float(tz) * float(tz))

## Nivel entero (1 nivel = 1 m) de la baldosa.
func level(tx: int, tz: int) -> int:
	var d := dist0(tx, tz)
	if d > radius + MT_EXTRA:
		return 1000
	if d < SPAWN_FLAT:
		return 1
	var base := _base_level(tx, tz, d)
	var rise := mount_rise(tx, tz, d)
	if rise > 0:
		# nunca por debajo del terreno que hay justo delante de la montaña: así el primer escalón siempre corta
		var k := (d0 - 1.0) / d
		base = maxi(base, _base_level(roundi(tx * k), roundi(tz * k), d0 - 1.0))
	return base + rise

func _base_level(tx: int, tz: int, d: float) -> int:
	var s := 0.0
	if d > d0 - band:
		s = clampf((d - (d0 - band)) / band, 0.0, 1.0)
	var lmax := 7.0 * (1.0 + 1.5 * s)
	var v := n_h.get_noise_2d(tx, tz) * 1.0 + 0.45 + n_d.get_noise_2d(tx, tz) * 0.05
	v = clampf(v, 0.0, 0.999)
	var base := int(v * lmax)
	if d < 64.0:
		base = mini(base, 1 + int((d - SPAWN_FLAT) / 12.0))
	return base

## Metros que la montaña del borde sube sobre el terreno (0 fuera de ella). Repisas cada vez más altas
## (5, 5, 6, 7, 8, 9 m) con contornos y picos irregulares. El primer escalón (>= 5 m) es infranqueable.
func mount_rise(tx: int, tz: int, d: float) -> int:
	if d < d0:
		return 0
	var t := d - d0 - (n_d.get_noise_2d(tx * 1.7, tz * 1.7) * 0.5 + 0.5) * 1.2
	if t < 0.0:
		return 0
	var wob := n_mt.get_noise_2d(tx, tz)
	var k := clampi(int(maxf(0.0, t + wob * 4.0) / LEDGE), 0, 5)
	var rise := 5
	for i in k:
		rise += 5 + i
	if k >= 2:
		rise += int(maxf(0.0, n_mt.get_noise_2d(tx * 0.8 + 400.0, tz * 0.8)) * 8.0)
	return rise

func is_water_tile(tx: int, tz: int, lv: int) -> bool:
	if lv != 0:
		return false
	var d := dist0(tx, tz)
	return d > 24.0 and d < d0 and n_w.get_noise_2d(tx, tz) > -0.15

func biome_index(tx: int, tz: int) -> int:
	var bos := maxi(biome_ids.find("bosque"), 0)
	if dist0(tx, tz) < 30.0:
		return bos
	var t := n_t.get_noise_2d(tx, tz)
	var m := n_m.get_noise_2d(tx, tz)
	if t < -0.2:
		var i := biome_ids.find("nieve")
		return i if i >= 0 else bos
	if m < -0.22:
		var j := biome_ids.find("playa")
		return j if j >= 0 else bos
	return bos

func surface_kind(tx: int, tz: int, water: bool) -> int:
	if water:
		return K_WATER
	if absf(n_p.get_noise_2d(tx, tz)) < 0.022:
		return K_PATH
	if n_alt.get_noise_2d(tx, tz) > 0.42:
		return K_ALT
	return K_FLOOR

## Rampa de la baldosa: indice de DIRS hacia el que sube 1 m, o NONE_RAMP. nl = niveles vecinos [+x,-x,+z,-z].
func ramp_of(tx: int, tz: int, lv: int, nl: Array, water: bool) -> int:
	if water or lv >= 1000 or dist0(tx, tz) >= d0:
		return NONE_RAMP
	var h := hsh(tx >> 1, tz >> 1, 11)     # en grupos: rampas anchas
	if h % 100 >= 22:
		return NONE_RAMP
	var start := (h >> 8) % 4
	for k in 4:
		var i := (start + k) % 4
		if nl[i] == lv + 1:
			return i
	return NONE_RAMP

func neighbors(tx: int, tz: int) -> Array:
	return [level(tx + 1, tz), level(tx - 1, tz), level(tx, tz + 1), level(tx, tz - 1)]

func ramp_at(tx: int, tz: int, lv: int) -> int:
	if lv >= 1000:
		return NONE_RAMP
	return ramp_of(tx, tz, lv, neighbors(tx, tz), is_water_tile(tx, tz, lv))

## Ondulación de la altura del nivel lv en (x, z): bilineal entre esquinas de casilla (sin grietas en la malla).
func lift(lv: int, x: float, z: float) -> float:
	if lv <= 0 or lv >= 1000:
		return 0.0
	var ix := floorf(x)
	var iz := floorf(z)
	var fx := x - ix
	var fz := z - iz
	var ax := ix + lv * 37.0
	var az := iz - lv * 53.0
	var top := lerpf(n_hh.get_noise_2d(ax, az), n_hh.get_noise_2d(ax + 1.0, az), fx)
	var bot := lerpf(n_hh.get_noise_2d(ax, az + 1.0), n_hh.get_noise_2d(ax + 1.0, az + 1.0), fx)
	return clampf(lerpf(top, bot, fz), -1.0, 1.0) * LIFT

## Nivel con contorno orgánico en un punto: mediana ponderada (bilineal y deformada con ruido) de las casillas
## vecinas. lv/rp/wt son una ventana de casillas de lado w con origen (ox, oz). Igual para malla y movimiento.
func sample_lv(x: float, z: float, lv: PackedInt32Array, rp: PackedByteArray, wt: PackedByteArray, ox: int, oz: int, w: int) -> int:
	var tx := floori(x)
	var tz := floori(z)
	var k := (tx - ox) + (tz - oz) * w
	var own := lv[k]
	if wt[k] == 1 or rp[k] != NONE_RAMP or own >= 1000:
		return own
	# junto a la boca de una rampa no se deforma
	var fx := x - tx
	var fz := z - tz
	if (fx > 0.4 and (rp[k + 1] == 0 or rp[k + 1] == 1)) or (fx < 0.6 and (rp[k - 1] == 0 or rp[k - 1] == 1)) \
			or (fz > 0.4 and (rp[k + w] == 2 or rp[k + w] == 3)) or (fz < 0.6 and (rp[k - w] == 2 or rp[k - w] == 3)):
		return own
	var ux := x + clampf(n_wx.get_noise_2d(x, z) * 2.0, -1.0, 1.0) * WARP - 0.5
	var uz := z + clampf(n_wz.get_noise_2d(x, z) * 2.0, -1.0, 1.0) * WARP - 0.5
	var ix := floori(ux)
	var iz := floori(uz)
	var gx := ux - ix
	var gz := uz - iz
	var q := (ix - ox) + (iz - oz) * w
	var l0 := lv[q]
	var l1 := lv[q + 1]
	var l2 := lv[q + w]
	var l3 := lv[q + w + 1]
	if l0 == l1 and l0 == l2 and l0 == l3:
		return l0
	var ws := [(1.0 - gx) * (1.0 - gz), gx * (1.0 - gz), (1.0 - gx) * gz, gx * gz]
	var ls := [l0, l1, l2, l3]
	var best := mini(l0, mini(l1, mini(l2, l3)))
	for c in 4:
		var v: int = ls[c]
		if v <= best:
			continue
		var acc := 0.0
		for e in 4:
			if ls[e] >= v:
				acc += ws[e]
		if acc >= 0.5:
			best = v
	return best

## Altura de una casilla-rampa (dirección r) en el punto (x, z) de la casilla (tx, tz).
func ramp_h(lv: int, r: int, tx: int, tz: int, x: float, z: float) -> float:
	var fx := clampf(x - tx, 0.0, 1.0)
	var fz := clampf(z - tz, 0.0, 1.0)
	var t: float = [fx, 1.0 - fx, fz, 1.0 - fz][r]
	var a := lv + lift(lv, x, z)
	return lerpf(a, lv + 1.0 + lift(lv + 1, x, z), t)

func _window(tx: int, tz: int) -> Array:
	var key := Vector2i(tx, tz)
	if _wins.has(key):
		return _wins[key]
	const N := 7
	var ox := tx - 3
	var oz := tz - 3
	var lv := PackedInt32Array()
	lv.resize(N * N)
	var wt := PackedByteArray()
	wt.resize(N * N)
	var rp := PackedByteArray()
	rp.resize(N * N)
	rp.fill(NONE_RAMP)
	for j in N:
		for i in N:
			lv[i + j * N] = level(ox + i, oz + j)
			wt[i + j * N] = 1 if is_water_tile(ox + i, oz + j, lv[i + j * N]) else 0
	for j in range(1, N - 1):
		for i in range(1, N - 1):
			var k := i + j * N
			rp[k] = ramp_of(ox + i, oz + j, lv[k], [lv[k + 1], lv[k - 1], lv[k + N], lv[k - N]], wt[k] == 1)
	if _wins.size() >= 128:
		_wins.clear()
	_wins[key] = [lv, rp, wt, ox, oz]
	return _wins[key]

## Altura del suelo en metros para una posicion continua (float64).
func ground_h(x: float, z: float) -> float:
	var tx := floori(x)
	var tz := floori(z)
	var win := _window(tx, tz)
	var k := 3 + 3 * 7
	var lv: int = win[0][k]
	if lv >= 1000:
		return 1000.0
	var r: int = win[1][k]
	if r != NONE_RAMP:
		return ramp_h(lv, r, tx, tz, x, z)
	var sl := sample_lv(x, z, win[0], win[1], win[2], win[3], win[4], 7)
	return 1000.0 if sl >= 1000 else sl + lift(sl, x, z)

func tile_is_water(x: float, z: float) -> bool:
	var tx := floori(x)
	var tz := floori(z)
	# la tierra de un escalón puede sobresalir sobre la casilla de al lado, pero nunca sobre el agua
	return is_water_tile(tx, tz, level(tx, tz))

## Agua profunda: la casilla y sus ocho vecinas son agua. El resto del agua es orilla y se vadea andando.
func deep_water(x: float, z: float) -> bool:
	var win := _window(floori(x), floori(z))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if win[2][3 + dx + (3 + dz) * 7] == 0:
				return false
	return true

## Esquinas [nw, ne, sw, se] de una baldosa dados nivel y rampa.
static func corners(lv: int, r: int) -> Array:
	var c := [float(lv), float(lv), float(lv), float(lv)]
	match r:
		0: c[1] += 1.0; c[3] += 1.0
		1: c[0] += 1.0; c[2] += 1.0
		2: c[2] += 1.0; c[3] += 1.0
		3: c[0] += 1.0; c[1] += 1.0
	return c

## Prop de una baldosa o {} si no hay. Es la misma funcion que usa el chunk (coherencia servidor/cliente).
func prop_choice(tx: int, tz: int, bi: int, water: bool, ramp: int, lv: int) -> Dictionary:
	if water or ramp != NONE_RAMP or lv >= 1000:
		return {}
	if dist0(tx, tz) < 5.0:
		return {}
	var bname: String = biome_ids[bi]
	var d := dist0(tx, tz)
	if d > d0 - 4.0:
		var p := _edge_prop(tx, tz, bname, lv, d)
		if not p.is_empty() or d >= d0:
			return p
	var dens: Dictionary = DENSITY.get(bname, DENSITY["bosque"])
	var r := float(hsh(tx, tz, 21) % 100000) / 100000.0
	var acc := 0.0
	for kind in ["tree", "bush", "rock", "ore", "flower"]:
		acc += float(dens[kind])
		if r < acc:
			var pool: Array = pools.get(bname, {}).get(kind, [])
			if pool.is_empty():
				return {}
			var hh := hsh(tx, tz, 22)
			return {"t": Vector2i(tx, tz), "id": pool[hh % pool.size()], "kind": kind,
				"off": Vector2(float((hh >> 8) % 100) / 100.0 * 0.5 - 0.25, float((hh >> 16) % 100) / 100.0 * 0.5 - 0.25)}
	return {}

## Montaña del borde: pedregal al pie de los paredones y coníferas ralas en las repisas bajas.
func _edge_prop(tx: int, tz: int, bname: String, lv: int, d: float) -> Dictionary:
	var top := 0
	for n in neighbors(tx, tz):
		if n < 1000:
			top = maxi(top, n - lv)
	var rise := mount_rise(tx, tz, d)
	var r := hsh(tx, tz, 24) % 100
	var kind := ""
	if top >= 3:
		if r < 42:
			kind = "rock"
	elif d >= d0 and rise < 17:
		if r < 5:
			kind = "tree"
		elif r < 11:
			kind = "rock"
	if kind == "":
		return {}
	var pool: Array = pools.get(bname, {}).get(kind, [])
	if kind == "tree":
		pool = pool.filter(func(id): return id.contains("pine") or id.contains("spruce") or id.contains("fir") or id.contains("cedar"))
	if pool.is_empty():
		return {}
	var hh := hsh(tx, tz, 22)
	return {"t": Vector2i(tx, tz), "id": pool[hh % pool.size()], "kind": "scenery" if d >= d0 else kind,
		"off": Vector2(float((hh >> 8) % 100) / 100.0 * 0.5 - 0.25, float((hh >> 16) % 100) / 100.0 * 0.5 - 0.25)}

func prop_at(tx: int, tz: int) -> Dictionary:
	var lv := level(tx, tz)
	if lv >= 1000:
		return {}
	var water := is_water_tile(tx, tz, lv)
	var ramp := ramp_of(tx, tz, lv, neighbors(tx, tz), water)
	return prop_choice(tx, tz, biome_index(tx, tz), water, ramp, lv)

## Datos puros de un chunk. Sin nodos: ejecutable en hilo.
func gen_chunk(cx: int, cz: int) -> Dictionary:
	var ox := cx * CS - PAD
	var oz := cz * CS - PAD
	var lv := PackedInt32Array()
	lv.resize(W * W)
	for j in W:
		for i in W:
			lv[i + j * W] = level(ox + i, oz + j)
	var wt := PackedByteArray()
	wt.resize(W * W)
	for j in W:
		for i in W:
			wt[i + j * W] = 1 if is_water_tile(ox + i, oz + j, lv[i + j * W]) else 0
	var mt := PackedByteArray()   # metros de montaña de la casilla
	mt.resize(W * W)
	for j in W:
		for i in W:
			mt[i + j * W] = mini(mount_rise(ox + i, oz + j, dist0(ox + i, oz + j)), 255)
	var rp := PackedByteArray()
	rp.resize(W * W)
	rp.fill(NONE_RAMP)
	for j in range(1, W - 1):
		for i in range(1, W - 1):
			var k := i + j * W
			rp[k] = ramp_of(ox + i, oz + j, lv[k], [lv[k + 1], lv[k - 1], lv[k + W], lv[k - W]], wt[k] == 1)
	# tipo y bioma incluyen el borde extra: el suelo orgánico mira las celdas vecinas
	var kind := PackedByteArray()
	kind.resize(W * W)
	var bio := PackedByteArray()
	bio.resize(W * W)
	var props: Array = []
	var anchors: Array = []    # [posicion local en casillas, tipo] de arboles y rocas (tambien del borde extra)
	for j in W:
		for i in W:
			var tx := ox + i
			var tz := oz + j
			var k := i + j * W
			var bi := biome_index(tx, tz)
			bio[k] = bi
			kind[k] = surface_kind(tx, tz, wt[k] == 1)
			var inside := i >= PAD and i < CS + PAD and j >= PAD and j < CS + PAD
			var p := prop_choice(tx, tz, bi, wt[k] == 1, rp[k], lv[k]) if rp[k] == NONE_RAMP else {}
			if p.is_empty():
				continue
			if inside:
				var px: float = tx + 0.5 + p["off"].x
				var pz: float = tz + 0.5 + p["off"].y
				var sl := sample_lv(px, pz, lv, rp, wt, ox, oz, W)
				p["y"] = sl + lift(sl, px, pz)
				props.append(p)
			if p["kind"] in ["tree", "rock", "ore", "bush"]:
				anchors.append([Vector2(i - PAD + 0.5, j - PAD + 0.5) + p["off"], "tree" if p["kind"] == "tree" else "rock"])
	return {"cx": cx, "cz": cz, "mt": mt, "lv": lv, "rp": rp, "wt": wt, "kind": kind, "bio": bio, "props": props, "anchors": anchors}
