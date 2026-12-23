# © 2026 Byleem Codex.
class_name WorldGen
extends RefCounted
## Generacion determinista del mundo (semilla + coordenadas). Sin estado mutable tras set_seed():
## es seguro llamarlo desde hilos de trabajo. Todas las posiciones se manejan como float64 (GDScript)
## y como enteros de baldosa, asi que a 62 km del origen no se pierde precision.

const CS := 16                 # metros (baldosas) por lado de chunk
const PAD := 2                 # borde extra de niveles alrededor del chunk
const W := CS + 2 * PAD
const SPAWN_FLAT := 16.0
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
	if d > radius + 3.0:
		return 1000
	if d < SPAWN_FLAT:
		return 1
	var s := 0.0
	if d > d0 - band:
		s = clampf((d - (d0 - band)) / band, 0.0, 1.0)
	var lmax := 7.0 * (1.0 + 1.5 * s)
	var v := n_h.get_noise_2d(tx, tz) * 1.0 + 0.45 + n_d.get_noise_2d(tx, tz) * 0.05
	v = clampf(v, 0.0, 0.999)
	var base := int(v * lmax)
	if d < 64.0:
		base = mini(base, 1 + int((d - SPAWN_FLAT) / 12.0))
	if d > d0:
		# franja del borde: escalones de 4 m separados por >= 8 niveles de base: acantilados infranqueables
		base += 28 * (1 + int((d - d0) / band * 40.0))
	return base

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
	var h := hsh(tx, tz, 11)
	if h % 100 >= 24:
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

## Altura del suelo en metros para una posicion continua (float64).
func ground_h(x: float, z: float) -> float:
	var tx := floori(x)
	var tz := floori(z)
	var lv := level(tx, tz)
	if lv >= 1000:
		return 1000.0
	var r := ramp_at(tx, tz, lv)
	if r == NONE_RAMP:
		return float(lv)
	var fx := x - tx
	var fz := z - tz
	match r:
		0: return lv + fx
		1: return lv + 1.0 - fx
		2: return lv + fz
	return lv + 1.0 - fz

func tile_is_water(x: float, z: float) -> bool:
	var tx := floori(x)
	var tz := floori(z)
	return is_water_tile(tx, tz, level(tx, tz))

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
				props.append(p)
			if p["kind"] in ["tree", "rock", "ore", "bush"]:
				anchors.append([Vector2(i - PAD + 0.5, j - PAD + 0.5) + p["off"], "tree" if p["kind"] == "tree" else "rock"])
	return {"cx": cx, "cz": cz, "lv": lv, "rp": rp, "wt": wt, "kind": kind, "bio": bio, "props": props, "anchors": anchors}
