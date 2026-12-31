# © 2026 Byleem Codex.
class_name WorldGen
extends RefCounted
## Generacion determinista del mundo (semilla + coordenadas). Sin estado mutable tras set_seed():
## es seguro llamarlo desde hilos de trabajo. Todas las posiciones se manejan como float64 (GDScript)
## y como enteros de baldosa, asi que a 62 km del origen no se pierde precision.
##
## Hay dos versiones del generador (`gen`): la 1 es la original y se conserva sin cambios para que las partidas
## ya guardadas sigan viendo el mismo terreno; los mundos nuevos usan la 2 (regiones de varios km, mar, rios).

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

const GEN := 2
# regiones de la v2
const R_MEADOW := 0
const R_FOREST := 1
const R_SNOW := 2
const R_DRY := 3
const R_DESERT := 4
const R_SWAMP := 5
const R_BEACH := 6
const R_MOUNTAIN := 7
const R_SEA := 8
const REGION_NAMES := ["pradera", "bosque", "nieve", "sabana", "desierto", "pantano", "playa", "montaña", "mar", "volcánico", "taiga",   # 9 en adelante solo v3 (11-18: planos 1-8)
	"subsuelo", "cavernas", "profundo", "corazón", "arrecife", "algas", "abismo", "interior"]
const REGION_ART := ["bosque", "bosque", "nieve", "playa", "playa", "bosque", "playa", "bosque", "playa", "bosque", "bosque"]
# tipos de agua
const W_NONE := 0
const W_SEA := 1
const W_RIVER := 2
const W_LAKE := 3
const W_POND := 4
# suelo que dará la pala (dato; la pala aún no existe)
const SOILS := ["tierra", "arcilla", "arena", "grava"]
const S_EARTH := 0
const S_CLAY := 1
const S_SAND := 2
const S_GRAVEL := 3
const SEA := -0.27             # continentalidad por debajo de la cual hay mar
const BEACH_W := 0.018         # franja de continentalidad que es playa (~60 m)
const LAKE_T := 0.66
## densidad por región: arbol, arbusto, roca, mineral, piedra suelta, ramas, flores
const DENS2 := [
	[0.006, 0.012, 0.003, 0.0, 0.010, 0.003, 0.090],
	[0.085, 0.030, 0.006, 0.0, 0.008, 0.014, 0.035],
	[0.045, 0.008, 0.012, 0.0, 0.006, 0.004, 0.0],
	[0.007, 0.010, 0.008, 0.0, 0.006, 0.006, 0.030],
	[0.001, 0.003, 0.006, 0.0, 0.004, 0.003, 0.003],
	[0.030, 0.025, 0.002, 0.0, 0.002, 0.010, 0.080],
	[0.007, 0.002, 0.004, 0.0, 0.012, 0.006, 0.004],
	[0.012, 0.004, 0.045, 0.002, 0.020, 0.002, 0.004],
	[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
]
const KINDS2 := ["tree", "bush", "rock", "ore", "pebble", "twig", "flower"]
const TREES2 := [
	["nat_oak", "nat_birch", "nat_apple", "nat_maple"],
	["nat_oak", "nat_oak_old", "nat_beech", "nat_birch", "nat_maple", "nat_pine", "nat_spruce", "nat_pine_tall", "nat_sequoia", "nat_fir_young"],
	["nat_pine_snowy", "nat_spruce_snowy", "nat_fir_snowy", "nat_cedar_snowy", "nat_birch_snowy", "nat_oak_bare_snowy"],
	["nat_baobab", "nat_olive", "nat_olive", "nat_dead_tree"],
	["nat_dead_tree"],
	["nat_willow", "nat_willow", "nat_dead_tree", "nat_cypress"],
	["nat_palm_coconut", "nat_palm_short"],
	["nat_pine", "nat_spruce", "nat_fir_young", "nat_pine_tall"],
	[],
]
const BUSHES2 := [
	["nat_bush_green", "nat_bush_round", "nat_bush_berries", "nat_bush_flowering_white"],
	["nat_bush_green", "nat_bush_round", "nat_bush_berries", "nat_bush_blueberry", "nat_bush_holly", "nat_bramble_berries"],
	["nat_bush_snowy", "nat_bush_snowy_berries"],
	["nat_bush_dry", "nat_bush_flowering_white"],
	["nat_bush_dry"],
	["nat_bush_round", "nat_bramble_berries"],
	["nat_bush_dry"],
	["nat_bush_holly", "nat_bush_blueberry"],
	[],
]
const ROCKS2 := [
	["nat_rock_grey", "nat_rock_mossy"],
	["nat_rock_grey", "nat_rock_mossy", "nat_rock_mossy", "nat_rock_big"],
	["nat_rock_snowy"],
	["nat_rock_sandstone"],
	["nat_rock_sandstone"],
	["nat_rock_mossy"],
	["nat_rock_sandstone"],
	["nat_rock_grey", "nat_rock_big", "nat_rock_tall", "nat_rock_pile"],
	[],
]
const FLOWERS2 := [
	["nat_daisy", "nat_poppy", "nat_cosmos", "nat_tulip_red", "nat_dandelion", "nat_bellflower_blue", "nat_grass_flowers", "nat_grass_tall", "nat_herb_clover"],
	["nat_fern", "nat_fern", "nat_bellflower_blue", "nat_herb_clover", "nat_grass_tall"],
	[],
	["nat_grass_tall", "nat_lavender", "nat_dandelion"],
	["nat_grass_tall"],
	["nat_fern", "nat_grass_tall"],
	["nat_grass_tall"],
	["nat_grass_tall", "nat_herb_clover"],
	[],
]
## vetas: hierro, cobre, estaño (plata en el pack), carbón y, raras, oro y cuarzo
const ORES2 := ["nat_ore_iron", "nat_ore_iron", "nat_ore_iron", "nat_ore_copper", "nat_ore_copper", "nat_ore_copper",
	"nat_ore_silver", "nat_ore_silver", "nat_ore_coal", "nat_ore_coal", "nat_ore_gold", "nat_ore_crystal"]
const PEBBLES2 := ["nat_pebbles", "nat_pebbles", "nat_rock_small"]
const TWIGS2 := ["nat_bush_dry"]

var gen: int = GEN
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
# v2
var n_cont: FastNoiseLite
var n_coast: FastNoiseLite
var n_temp: FastNoiseLite
var n_moist: FastNoiseLite
var n_band: FastNoiseLite      # bandas de transición entre regiones
var n_range: FastNoiseLite     # cordilleras
var n_crag: FastNoiseLite      # afloramientos rocosos sueltos
var n_river: FastNoiseLite
var n_lake: FastNoiseLite
var n_pond: FastNoiseLite
var n_warp: FastNoiseLite
var n_hill: FastNoiseLite
var n_peak: FastNoiseLite
var n_cliff: FastNoiseLite
var n_ore: FastNoiseLite
var spawn_forest := Vector2.ZERO   # alrededor del inicio de la v2: bosque, laguna y pedregal garantizados
var spawn_pond := Vector2.ZERO
var spawn_rocks := Vector2.ZERO
# ventanas 7x7 en caché de ground_h (solo hilo principal)
var _wins: Dictionary = {}      # últimas ventanas calculadas (colisiones consultan varias casillas por fotograma)

const DENSITY := {
	"bosque": {"tree": 0.045, "bush": 0.022, "rock": 0.009, "ore": 0.004, "flower": 0.05},
	"nieve": {"tree": 0.03, "bush": 0.008, "rock": 0.016, "ore": 0.005, "flower": 0.0},
	"playa": {"tree": 0.008, "bush": 0.006, "rock": 0.012, "ore": 0.003, "flower": 0.02},
}
## Listas de recursos por bioma de v1 (y las que usa v2 en la montaña del borde), congeladas: salían del pack y un
## árbol o un bioma nuevo cambiaba los mundos ya creados. NO editar este archivo.
const POOLS_PATH := "res://data/pools_v1.json"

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

func setup(p_seed: int, p_radius: float, pack: PackDB, p_gen: int = GEN) -> void:
	seed_value = p_seed
	gen = p_gen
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
	n_cont = _mk(21, 1.0 / 18000.0, 3)
	n_coast = _mk(22, 1.0 / 220.0, 2)
	n_temp = _mk(23, 1.0 / 22000.0, 2)
	n_moist = _mk(24, 1.0 / 20000.0, 2)
	n_band = _mk(25, 1.0 / 22.0, 2)
	n_range = _mk(26, 1.0 / 12000.0, 2)
	n_crag = _mk(27, 1.0 / 450.0)
	n_river = _mk(28, 1.0 / 2200.0)
	n_lake = _mk(29, 1.0 / 350.0)
	n_pond = _mk(30, 1.0 / 22.0)
	n_warp = _mk(31, 1.0 / 260.0)
	n_hill = _mk(32, 0.008, 2)
	n_peak = _mk(33, 0.007, 2)
	n_cliff = _mk(34, 1.0 / 90.0)
	n_ore = _mk(35, 0.06)
	var a := float(hsh(0, 0, 41) % 360) * PI / 180.0
	spawn_forest = Vector2.from_angle(a) * 95.0
	spawn_pond = Vector2.from_angle(a + 2.3) * 72.0
	spawn_rocks = Vector2.from_angle(a + 4.3) * 62.0
	_wins.clear()
	pools.clear()
	if pack != null and pack.ok:
		biome_ids = pack.biome_ids.duplicate()     # solo dibujo: los biomas nuevos van al final del manifiesto
		pools = _frozen_pools("v1" if gen < 2 else "v2")

static func _frozen_pools(section: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(POOLS_PATH))
	if not data is Dictionary or not data.has(section):
		push_error("Falta o está dañado " + POOLS_PATH)
		return {}
	return data[section]

# ---------------------------------------------------------------- interfaz común con v3 (MUNDO_V3.md §11)
# v1 y v2 tienen un solo plano, sin reinos, sitios, agujeros ni roca excavable: aquí van los valores neutros.

## Excavado (lo pondrá World en v3; como `ice`, los hilos no lo reciben). v1/v2 no lo consultan.
var carved: Callable

## Generador de la versión pedida, sin preparar: hay que llamar a setup().
static func make(p_gen: int) -> WorldGen:
	# por ruta y no por nombre de clase: worldgen3.gd hereda de este archivo
	var w: WorldGen = load("res://scripts/worldgen3.gd").new() if p_gen >= 3 and ResourceLoader.exists("res://scripts/worldgen3.gd") else WorldGen.new()
	w.gen = p_gen
	return w

## Copia preparada para un hilo de trabajo (ruido propio). Llamar después de setup().
func for_thread() -> WorldGen:
	var w: WorldGen = get_script().new()
	w.setup(seed_value, radius, null, gen)
	w.pools = pools.duplicate(true)
	w.biome_ids = biome_ids.duplicate()
	return w

## Casilla de la montaña del borde: ahí no se construye ni aparece nada. En las capas cuenta el tope duro (`outside`).
func off_limits(tx: int, tz: int) -> bool:
	if plane_of(tx, tz) != 0:
		return outside(tx + 0.5, tz + 0.5)
	return dist0(tx, tz) >= d0

## Pared maciza o lava de una capa: tampoco se construye, se cava ni aparece nada encima. En la superficie, nunca.
func solid_tile(_tx: int, _tz: int) -> bool:
	return false

## Más allá del tope duro del borde (el mismo que aplica Movement.step).
func outside(x: float, z: float) -> bool:
	return sqrt(x * x + z * z) > radius - 1.0

func plane_of(_x: float, _z: float) -> int:
	return 0

## [x, z] en float64 (Vector2 perdería precisión).
func to_plane(x: float, z: float, _plane: int) -> Array:
	return [x, z]

## Sin hemisferios: quien decida estaciones debe mirar antes `gen`.
func latitude(_z: float) -> float:
	return 0.0

func kingdom_at(_x: float, _z: float) -> int:
	return -1

func kingdom(_i: int) -> Dictionary:
	return {}

func sites_near(_x: float, _z: float, _r: float, _kind := -1) -> Array:
	return []

func site_at(_t: Vector2i) -> Dictionary:
	return {}

func holes_near(_x: float, _z: float, _r: float) -> Array:
	return []

func ore_at(_tx: int, _tz: int) -> String:
	return ""

## Multiplicador de vetas.
func richness(_x: float, _z: float) -> float:
	return 1.0

func is_rock(_tx: int, _tz: int) -> bool:
	return false

## Muestra barata para mapas y vista lejana: Vector4i(nivel, tipo de agua, profundidad, región) como sample2.
func far_sample(x: float, z: float) -> Vector4i:
	var tx := floori(x)
	var tz := floori(z)
	if gen >= 2:
		return sample2(tx, tz)
	var lv := level(tx, tz)
	if lv >= 1000:
		return Vector4i(lv, W_NONE, 0, R_MOUNTAIN)
	if is_water_tile(tx, tz, lv):
		return Vector4i(lv, W_POND, 1, R_FOREST)
	var art: String = biome_ids[biome_index(tx, tz)]
	return Vector4i(lv, W_NONE, 0, R_SNOW if art == "nieve" else (R_BEACH if art == "playa" else R_FOREST))

const MAP_COLORS := [Color("8fbb4e"), Color("3f7a34"), Color("dce8ee"), Color("c9a455"), Color("e8cf88"),
	Color("647a52"), Color("f3e3a6"), Color("958a7c"), Color("1f5590")]   # por región

func map_color(x: float, z: float) -> Color:
	var s := far_sample(x, z)
	if s.x >= 1000:
		return Color("eeddb0")
	if s.y == W_SEA:
		return Color("6fc0e0") if s.z <= 1 else (Color("3a80c0") if s.z == 2 else Color("1f5590"))
	if s.y != W_NONE:
		return Color("3a8fd4")
	return MAP_COLORS[s.w]

# ----------------------------------------------------------------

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
	if gen >= 2:
		return sample2(tx, tz).x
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
	if gen >= 2:
		return d < d0       # en la v2 solo el agua está en el nivel 0
	return d > 24.0 and d < d0 and n_w.get_noise_2d(tx, tz) > -0.15

func biome_index(tx: int, tz: int) -> int:
	var bos := maxi(biome_ids.find("bosque"), 0)
	if gen >= 2:
		return art_of(sample2(tx, tz))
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

## Hielo del invierno (lo pone World; los hilos de generación no lo usan). El terreno no cambia.
var ice: Callable

func frozen(x: float, z: float) -> bool:
	return ice.is_valid() and ice.call(floori(x), floori(z))

## Agua que no está helada: donde se nada, se vadea o se bebe.
func liquid(x: float, z: float) -> bool:
	return tile_is_water(x, z) and not frozen(x, z)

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
	return not frozen(x, z)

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

# ---------------------------------------------------------------- generador v2

static func _ss(a: float, b: float, v: float) -> float:
	var t := clampf((v - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Casilla de la v2: Vector4i(nivel, tipo de agua, profundidad 0-3 (orilla, media, honda), región).
## El nivel 0 es siempre agua; la tierra empieza en 1 y sube como mucho un nivel por casilla (salvo acantilados).
func sample2(tx: int, tz: int) -> Vector4i:
	var d := dist0(tx, tz)
	if d > radius + MT_EXTRA:
		return Vector4i(1000, W_NONE, 0, R_MOUNTAIN)
	var jit := n_band.get_noise_2d(tx, tz)
	# continentalidad: el mar y la costa (cerca del inicio siempre hay tierra)
	var c := n_cont.get_noise_2d(tx, tz) + n_coast.get_noise_2d(tx, tz) * 0.012
	if d < 2200.0:
		c = lerpf(maxf(c, 0.06), c, _ss(800.0, 2200.0, d))
	if c < SEA and d < d0:
		var deep := 1
		if c < SEA - 0.035:
			deep = 3
		elif c < SEA - 0.008:
			deep = 2
		return Vector4i(0, W_SEA, deep, R_SEA)
	# clima, forzado a templado (pradera) cerca del inicio; el contorno de esa zona también es irregular
	var t := n_temp.get_noise_2d(tx, tz)
	var m := n_moist.get_noise_2d(tx, tz)
	if d < 2000.0:
		var k := _ss(300.0, 1600.0, d + n_warp.get_noise_2d(tx * 0.5 + 91.0, tz * 0.5) * 220.0)
		t = lerpf(0.0, t, k)
		m = lerpf(-0.1, m, k)
	var mw := 0.0
	if d > 250.0:
		mw = maxf(_ss(0.26, 0.48, n_range.get_noise_2d(tx, tz)) * _ss(1200.0, 2500.0, d),
			_ss(0.56, 0.76, n_crag.get_noise_2d(tx, tz)) * _ss(250.0, 600.0, d))
	var region := _region2(tx, tz, d, c, t + jit * 0.014, m + n_band.get_noise_2d(tz + 711, tx) * 0.014, mw + jit * 0.08)
	if d < SPAWN_FLAT:
		return Vector4i(1, W_NONE, 0, region)
	# colinas suaves (menos de 1 nivel por casilla) y relieve de montaña
	var h := 1.0 + maxf(0.0, n_hill.get_noise_2d(tx, tz) + 0.2) * 5.0
	if mw > 0.0:
		h += mw * (2.0 + maxf(0.0, n_peak.get_noise_2d(tx, tz) + 0.4) * 12.0)
	var swamp := _ss(0.17, 0.27, m) * _ss(-0.12, -0.02, t) * (1.0 - _ss(0.2, 0.3, t)) * (1.0 - mw)
	h = lerpf(h, 1.3, swamp)
	h = minf(h, 1.0 + maxf(0.0, c - SEA - BEACH_W) * 260.0)
	var water := W_NONE
	var depth := 0
	var wd := 9999.0      # metros aproximados hasta el agua dulce más cercana
	if d < d0:
		var rv := river2(tx, tz)
		wd = maxf(0.0, rv.x - rv.y) / 0.0013
		rv.y *= _ss(60.0, 220.0, d)      # los ríos se afinan hasta desaparecer junto al inicio
		if rv.x < rv.y:
			water = W_RIVER
			depth = 1 if rv.x > rv.y * 0.35 else 2
		var lk := n_lake.get_noise_2d(tx, tz)
		wd = minf(wd, maxf(0.0, LAKE_T - lk) / 0.008)
		if lk > LAKE_T + (1.0 - _ss(60.0, 220.0, d)):
			water = W_LAKE
			depth = 1 if lk < LAKE_T + 0.07 else 2
		if d < 400.0:
			var pd := Vector2(tx, tz).distance_to(spawn_pond) - 13.0 - jit * 4.0
			wd = minf(wd, maxf(0.0, pd))
			if pd < 0.0:
				water = W_LAKE
				depth = 1 if pd > -5.0 else 2
		h = minf(h, 1.0 + wd / 9.0)
		if water == W_NONE and swamp > 0.6 and h < 1.6 and n_pond.get_noise_2d(tx, tz) > 0.36:
			water = W_POND
			depth = 1
	if d < 64.0:
		h = minf(h, 1.0 + (d - SPAWN_FLAT) / 12.0)
	var lv := maxi(int(h), 1)
	if water != W_NONE:
		lv = 0
	elif mw > 0.6 and wd > 40.0:
		# acantilado: muros de hasta 3 niveles que se deshacen en escalones junto a los pasos, el agua y el pie de la sierra
		var room := mini(cliff_room(tx, tz), mini(int(ceilf((wd - 40.0) / 3.0)), int(ceilf((mw - 0.6) * 25.0))))
		if room > 0:
			lv = maxi(maxi(lv / 3 * 3, lv - room), 1)
	# montaña del borde, igual que en la v1
	var rise := mount_rise(tx, tz, d)
	if rise > 0:
		var k2 := (d0 - 1.0) / d
		var front := sample2(roundi(tx * k2), roundi(tz * k2)).x
		return Vector4i(maxi(maxi(lv, front), 1) + rise, W_NONE, 0, R_SNOW if t < -0.22 else R_MOUNTAIN)
	return Vector4i(lv, water, depth, region)

func _region2(tx: int, tz: int, d: float, c: float, t: float, m: float, mw: float) -> int:
	if c < SEA + BEACH_W:
		return R_BEACH
	if d < 400.0:
		if Vector2(tx, tz).distance_to(spawn_forest) < 52.0 + n_band.get_noise_2d(tx, tz) * 16.0:
			return R_FOREST
	if mw > 0.45:
		return R_MOUNTAIN
	if t < -0.2:
		return R_SNOW
	if t > 0.14 and m < -0.02:
		return R_DESERT if m < -0.2 else R_DRY
	if m > 0.22 and t < 0.25:
		return R_SWAMP
	return R_FOREST if m > -0.02 else R_MEADOW

## Cuántos niveles puede apartarse el terreno de la pendiente suave en esta casilla (0 = sin acantilado).
## Vale 0 en los corredores (5 m cada 32 en los dos ejes) y crece de uno en uno al alejarse de ellos: por ahí se
## sube siempre de nivel en nivel, así que desde cualquier pared hay un paso a menos de 40 m.
func cliff_room(tx: int, tz: int) -> int:
	var v := n_cliff.get_noise_2d(tx, tz) - 0.1
	if v <= 0.0:
		return 0
	var wx := int(n_warp.get_noise_2d(tx * 0.7, tz * 0.7) * 12.0)
	var px := posmod(tx + wx, 32)
	var pz := posmod(tz + wx, 32)
	var dx := 0 if px < 5 else mini(px - 4, 32 - px)
	var dz := 0 if pz < 5 else mini(pz - 4, 32 - pz)
	return mini(mini(dx, dz), int(ceilf(v * 25.0)))

func in_cliff_zone(tx: int, tz: int) -> bool:
	return cliff_room(tx, tz) > 0

## Bioma del pack con el que se dibuja una casilla de la v2.
func art_of(s: Vector4i) -> int:
	var name: String = REGION_ART[s.w]
	if s.w == R_MOUNTAIN and s.x >= 14:
		name = "nieve"
	return maxi(biome_ids.find(name), 0)

func region_at(tx: int, tz: int) -> int:
	return sample2(tx, tz).w

## Profundidad del agua: 0 tierra, 1 orilla / poco honda, 2 media, 3 honda (solo v2).
func water_depth(tx: int, tz: int) -> int:
	return sample2(tx, tz).z

## Material que hay bajo la casilla: arena en playas y desiertos, grava en el lecho de los ríos,
## arcilla en sus orillas y en el fondo de los lagos.
func soil_of(tx: int, tz: int, s: Vector4i) -> int:
	if s.y == W_RIVER:
		return S_GRAVEL
	if s.y == W_LAKE or s.y == W_POND:
		return S_CLAY
	if s.w == R_SEA or s.w == R_BEACH or s.w == R_DESERT or s.w == R_DRY:
		return S_SAND
	if s.x <= 2 and near_river(tx, tz):
		return S_CLAY
	return S_EARTH

## Río en la casilla: x = valor del ruido (0 en el centro del cauce), y = semiancho en las mismas unidades.
func river2(tx: int, tz: int) -> Vector2:
	var wx := n_warp.get_noise_2d(tx, tz) * 60.0
	var wz := n_warp.get_noise_2d(tz + 333, tx) * 60.0
	return Vector2(absf(n_river.get_noise_2d(tx + wx, tz + wz)), 0.0042 + 0.0030 * n_warp.get_noise_2d(tx * 2.0, tz * 2.0))

## A menos de ~5 m del agua de un río.
func near_river(tx: int, tz: int) -> bool:
	if dist0(tx, tz) <= 200.0:
		return false
	var rv := river2(tx, tz)
	return rv.x < rv.y + 0.0065

func _kind2(tx: int, tz: int, s: Vector4i, soil: int) -> int:
	if s.y != W_NONE:
		return K_WATER
	if s.w == R_BEACH or s.w == R_DESERT:
		return K_ALT if n_alt.get_noise_2d(tx, tz) > 0.5 else K_FLOOR
	if soil == S_CLAY:
		return K_ALT
	if absf(n_p.get_noise_2d(tx, tz)) < 0.022:
		return K_PATH
	var a := n_alt.get_noise_2d(tx, tz)
	if s.w == R_MOUNTAIN and a > 0.2:
		return K_PATH
	if a > (-0.05 if s.w == R_SWAMP else 0.42):
		return K_ALT
	return K_FLOOR

static func _prop(tx: int, tz: int, id: String, kind: String, hh: int) -> Dictionary:
	return {"t": Vector2i(tx, tz), "id": id, "kind": kind,
		"off": Vector2(float((hh >> 8) % 100) / 100.0 * 0.5 - 0.25, float((hh >> 16) % 100) / 100.0 * 0.5 - 0.25)}

## Recursos de la v2: según la región; minerales agrupados en vetas en montañas y al pie de paredones.
func _prop2(tx: int, tz: int, s: Vector4i, ramp: int) -> Dictionary:
	var lv := s.x
	if s.y != W_NONE or ramp != NONE_RAMP or lv >= 1000:
		return {}
	var d := dist0(tx, tz)
	if d < 5.0:
		return {}
	if d > d0 - 4.0:
		var p := _edge_prop(tx, tz, biome_ids[art_of(s)], lv, d)
		if not p.is_empty() or d >= d0:
			return p
	var region := s.w
	var dens: Array = DENS2[region].duplicate()
	if region == R_MOUNTAIN:
		if n_ore.get_noise_2d(tx, tz) > 0.5:
			dens[3] = 0.22
	if d < 200.0 and Vector2(tx, tz).distance_to(spawn_rocks) < 16.0:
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
				0: pool = TREES2[region]
				1: pool = BUSHES2[region]
				2: pool = ROCKS2[region] if not ROCKS2[region].is_empty() else ROCKS2[R_MEADOW]
				3: pool = [ORES2[hsh(tx >> 3, tz >> 3, 25) % ORES2.size()]]   # una veta es de un solo mineral
				4: pool = PEBBLES2
				5: pool = TWIGS2
				6: pool = FLOWERS2[region]
			if pool.is_empty():
				return {}
			return _prop(tx, tz, pool[hh % pool.size()], kind, hh)
	return {}

## ¿Vuelve a aparecer? (ECONOMIA.md): arbustos, piedras y ramas sueltas sí; árboles, rocas grandes y vetas no.
static func respawns(p: Dictionary) -> bool:
	return p.get("kind", "") in ["bush", "pebble", "twig", "flower"] or p.get("id", "") in ["nat_rock_small", "nat_pebbles"]

func prop_at(tx: int, tz: int) -> Dictionary:
	if gen >= 2:
		var s := sample2(tx, tz)
		if s.x >= 1000 or s.x == 0:
			return {}
		return _prop2(tx, tz, s, ramp_of(tx, tz, s.x, neighbors(tx, tz), false))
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
	var samples: Array = []
	if gen >= 2:
		samples.resize(W * W)
	for j in W:
		for i in W:
			if gen >= 2:
				samples[i + j * W] = sample2(ox + i, oz + j)
				lv[i + j * W] = samples[i + j * W].x
			else:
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
	var reg := PackedByteArray()
	var dp := PackedByteArray()
	var soil := PackedByteArray()
	if gen >= 2:
		reg.resize(W * W)
		dp.resize(W * W)
		soil.resize(W * W)
	var props: Array = []
	var anchors: Array = []    # [posicion local en casillas, tipo] de arboles y rocas (tambien del borde extra)
	for j in W:
		for i in W:
			var tx := ox + i
			var tz := oz + j
			var k := i + j * W
			var inside := i >= PAD and i < CS + PAD and j >= PAD and j < CS + PAD
			var p := {}
			if gen >= 2:
				var s: Vector4i = samples[k]
				bio[k] = art_of(s)
				reg[k] = s.w
				dp[k] = s.z
				# la arcilla de la orilla solo se mira en las casillas bajas (cuesta varias muestras)
				soil[k] = soil_of(tx, tz, s) if inside else S_EARTH
				kind[k] = _kind2(tx, tz, s, soil[k])
				if rp[k] == NONE_RAMP:
					p = _prop2(tx, tz, s, rp[k])
			else:
				var bi := biome_index(tx, tz)
				bio[k] = bi
				kind[k] = surface_kind(tx, tz, wt[k] == 1)
				if rp[k] == NONE_RAMP:
					p = prop_choice(tx, tz, bi, wt[k] == 1, rp[k], lv[k])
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
	var res := {"cx": cx, "cz": cz, "mt": mt, "lv": lv, "rp": rp, "wt": wt, "kind": kind, "bio": bio, "props": props, "anchors": anchors}
	if gen >= 2:
		res["reg"] = reg
		res["dp"] = dp
		res["soil"] = soil
	return res
