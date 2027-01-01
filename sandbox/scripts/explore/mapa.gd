# © 2026 Byleem Codex.
class_name Mapa
extends Node
## Mapa descubierto y marcas de cada jugador (hijo de World). Celdas de 250 m en coordenadas de superficie,
## una rejilla por capa. maps[nombre] = {blk: {Vector3i(capa, bx, bz): 512 bytes, o vacío si está entero},
## marks: [{p, x, z, t}]}. El anfitrión guarda el de todos; cada cliente lleva además su copia.

const CELL := 250.0
const BLK := 64                 # celdas por lado de bloque
const BYTES := BLK * BLK / 8
const MAX_BLOCKS := 1500        # tope por jugador: menos de 1 MB guardado
const MAX_MARKS := 100
const MARK_TYPES := 4
const LAYERS := ["Superficie", "Subsuelo", "Cavernas", "Profundo", "Corazón", "Arrecife", "Algas", "Abismo", "Interiores"]
const TICK := 0.5

var world: World
var maps: Dictionary = {}       # servidor: nombre -> entrada
var _local := empty()           # cliente: la suya
var _t := 0.0

static func empty() -> Dictionary:
	return {"blk": {}, "marks": []}

## Capa y celda de un punto del mundo (de cualquier plano).
static func cell_of(wg: WorldGen, x: float, z: float) -> Vector3i:
	var s := wg.to_plane(x, z, 0)
	return Vector3i(wg.plane_of(x, z), floori(s[0] / CELL), floori(s[1] / CELL))

static func discover(e: Dictionary, c: Vector3i) -> void:
	var key := Vector3i(c.x, c.y >> 6, c.z >> 6)
	var blk: Dictionary = e["blk"]
	var b: PackedByteArray
	if blk.has(key):
		b = blk[key]
		if b.is_empty():
			return
	elif blk.size() >= MAX_BLOCKS:
		return
	else:
		b = PackedByteArray()
		b.resize(BYTES)
	var i := (c.z & 63) * BLK + (c.y & 63)
	if b[i >> 3] & (1 << (i & 7)):
		return
	b[i >> 3] |= 1 << (i & 7)
	blk[key] = PackedByteArray() if b.count(255) == BYTES else b

static func is_known(e: Dictionary, c: Vector3i) -> bool:
	var v: Variant = e["blk"].get(Vector3i(c.x, c.y >> 6, c.z >> 6))
	if v == null:
		return false
	var b: PackedByteArray = v
	var i := (c.z & 63) * BLK + (c.y & 63)
	return b.is_empty() or b[i >> 3] & (1 << (i & 7)) != 0

## En la superficie se ve la celda y sus vecinas; en las demás capas, solo la que se pisa.
static func reveal(e: Dictionary, wg: WorldGen, x: float, z: float) -> void:
	var c := cell_of(wg, x, z)
	var r := 1 if c.x == 0 else 0
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			discover(e, c + Vector3i(0, dx, dz))

static func add_mark(e: Dictionary, p: int, x: float, z: float, t: int) -> bool:
	if e["marks"].size() >= MAX_MARKS or p < 0 or p >= LAYERS.size() or t < 0 or t >= MARK_TYPES \
			or not is_finite(x) or not is_finite(z) or absf(x) > 1.0e6 or absf(z) > 1.0e6:
		return false
	e["marks"].append({"p": p, "x": x, "z": z, "t": t})
	return true

## Índice de la marca de la capa más cercana a menos de `reach` metros, o -1.
static func mark_at(e: Dictionary, p: int, x: float, z: float, reach: float) -> int:
	var best := -1
	var bd := reach
	for i in e["marks"].size():
		var m: Dictionary = e["marks"][i]
		var d := Vector2(m["x"] - x, m["z"] - z).length()
		if m["p"] == p and d <= bd:
			bd = d
			best = i
	return best

static func del_mark(e: Dictionary, p: int, x: float, z: float) -> void:
	var i := mark_at(e, p, x, z, 1.0)
	if i >= 0:
		e["marks"].remove_at(i)

# ------------------------------------------------------------------ estado
func load_state(data: Dictionary) -> void:
	maps = data.get("maps", {}).duplicate(true)
	_local = empty()

func save_data() -> Dictionary:
	return maps.duplicate(true)

func entry(pname: String) -> Dictionary:
	if not maps.has(pname):
		maps[pname] = empty()
	return maps[pname]

## El mapa del jugador de este equipo.
func mine() -> Dictionary:
	if not multiplayer.is_server():
		return _local
	return entry(world.names.get(multiplayer.get_unique_id(), "?"))

## Al entrar: el anfitrión hereda el mapa guardado aunque cambie de nombre; un cliente recibe el suyo.
func join(id: int) -> void:
	var pname: String = world.names.get(id, "?")
	if id == 1 and not maps.has(pname) and maps.has(world.host_name):
		maps[pname] = maps[world.host_name].duplicate(true)
	if id != multiplayer.get_unique_id():
		cl_map.rpc_id(id, entry(pname))

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or world == null or not world.started or world.players_root == null:
		return
	_t = TICK
	var server := multiplayer.is_server()
	for p in world.players_root.get_children():
		if server:
			reveal(entry(world.names.get(p.peer_id, "?")), world.wg, p.px, p.pz)
		elif p.peer_id == multiplayer.get_unique_id():
			reveal(_local, world.wg, p.px, p.pz)

# ------------------------------------------------------------------ marcas
func mark(p: int, x: float, z: float, t: int) -> void:
	if add_mark(mine(), p, x, z, t) and not multiplayer.is_server():
		srv_mark.rpc_id(1, p, x, z, t)

func unmark(p: int, x: float, z: float) -> void:
	del_mark(mine(), p, x, z)
	if not multiplayer.is_server():
		srv_unmark.rpc_id(1, p, x, z)

@rpc("any_peer", "call_remote", "reliable")
func srv_mark(p: int, x: float, z: float, t: int) -> void:
	if not world.guard.admit(false):
		return
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and world.names.has(id):
		add_mark(entry(world.names[id]), p, x, z, t)

@rpc("any_peer", "call_remote", "reliable")
func srv_unmark(p: int, x: float, z: float) -> void:
	if not world.guard.admit(false):
		return
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and world.names.has(id):
		del_mark(entry(world.names[id]), p, x, z)

@rpc("authority", "call_remote", "reliable")
func cl_map(e: Dictionary) -> void:
	_local = e
