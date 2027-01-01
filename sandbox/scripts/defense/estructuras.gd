# © 2026 Byleem Codex.
class_name Estructuras
extends Node
## world.defense: aguante y daño de las piezas (solo en el anfitrión), reparación con martillo, sitios altos para
## arqueros y vigías, y las trampas (trampas.gd). El daño viaja dentro del bloque ("dmg"), así que se guarda y
## se replica con los diffs. Los números están en data/asaltos.json.

signal broken(key: Vector3i, piece: String, attacker: Variant)   # anfitrión: una pieza se ha roto

const WALLISH := ["muro", "ventana", "murete", "poste"]    # al romperse una, cae el resto de la columna
const BLOCKING := ["muro", "ventana", "murete", "poste", "cerca", "puerta"]
const SEARCH_MARGIN := 14        # casillas alrededor del trayecto al buscar por dónde entrar
const SEARCH_MAX := 6000

static var _data: Dictionary = {}

var world: World
var traps := Trampas.new()

static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/asaltos.json"))
	return _data

func _ready() -> void:
	traps.world = world

func tick(dt: float) -> void:
	traps.tick(dt)

## Han cambiado bloques.
func invalidate() -> void:
	traps.dirty = true

# ------------------------------------------------------------------ aguante
## Aguante total de un bloque; 0 = no se rompe.
static func max_hp(b: Dictionary) -> float:
	if b.is_empty():
		return 0.0
	var a: Dictionary = data()["aguante"]
	if b.has("d"):
		return float(a["defensas"].get(b["d"], 0))
	return float(a.get(b.get("m", ""), {}).get(b.get("p", ""), 0))

## Bloque que recibe los golpes de `tile_key` (Vector2i = columna; Vector3i = bloque), o null si nada se rompe.
func target_key(tile_key: Variant) -> Variant:
	var b := world.building
	var t: Vector2i = tile_key if tile_key is Vector2i else Vector2i(tile_key.x, tile_key.z)
	var k := Vector3i.ZERO
	if tile_key is Vector2i:
		var found := false
		for h in Building.MAX_H + 1:
			k = Vector3i(t.x, h, t.y)
			if max_hp(b.get_block(k)) > 0.0:
				found = true
				break
		if not found:
			return null
	else:
		k = tile_key
	var blk := b.get_block(k)
	if blk.has("top"):
		k.y -= int(blk["top"])
		blk = b.get_block(k)
	elif blk.get("p", "") in WALLISH and not blk.has("d"):      # los golpes van al pie del muro
		while k.y > 0:
			var under := b.get_block(k + Vector3i(0, -1, 0))
			if under.has("d") or not under.get("p", "") in WALLISH or max_hp(under) <= 0.0:
				break
			k.y -= 1
			blk = under
	if max_hp(blk) <= 0.0 or world.villages.protects(k) or world.project.protects(k):
		return null
	return k

func breakable(tile: Variant) -> bool:
	return target_key(tile) != null

## Aguante que le queda (0 si no se rompe).
func hp_left(tile_key: Variant) -> float:
	var k: Variant = target_key(tile_key)
	if k == null:
		return 0.0
	var b := world.building.get_block(k)
	return max_hp(b) - float(b.get("dmg", 0.0))

## Anfitrión: golpea una pieza. true si se ha roto.
func damage(tile_key: Variant, amount: float, attacker: Variant = null) -> bool:
	if not multiplayer.is_server() or amount <= 0.0:
		return false
	var k: Variant = target_key(tile_key)
	if k == null:
		return false
	var b := world.building.get_block(k)
	var total := float(b.get("dmg", 0.0)) + amount
	if total < max_hp(b):
		_set_damage(k, b, total)
		return false
	var piece := Building.id_of(b)
	if b.get("p", "") in WALLISH and not b.has("d"):
		for h in range(k.y, Building.MAX_H + 1):
			var up := Vector3i(k.x, h, k.z)
			var other := world.building.get_block(up)
			if not other.has("d") and other.get("p", "") in WALLISH and max_hp(other) > 0.0:
				world._bc_blk(up, {})
	else:
		world.building.remove_piece(k, b)
	world.squads.spots.forget_paths()
	broken.emit(k, piece, attacker)
	return true

func _set_damage(k: Vector3i, b: Dictionary, total: float) -> void:
	for i in Building.height_of(b):
		var c := k + Vector3i(0, i, 0)
		var n := world.building.get_block(c).duplicate()
		if n.is_empty():
			continue
		if total > 0.0:
			n["dmg"] = total
		else:
			n.erase("dmg")
		world._bc_blk(c, n)

## 0 = intacto, 1 = agrietado, 2 = a punto de caer (para el dibujo).
func crack_level(_k: Vector3i, b: Dictionary) -> int:
	var d := float(b.get("dmg", 0.0))
	if d <= 0.0:
		return 0
	var m := max_hp(b)
	return 0 if m <= 0.0 else (2 if d >= m * 0.5 else 1)

# ------------------------------------------------------------------ por dónde entrar
## Coste de cruzar una casilla para un asaltante; < 0 = no se puede. Lo que se puede romper cuesta más.
func _cross(t: Vector2i) -> float:
	var wg := world.wg
	var lv := wg.level(t.x, t.y)
	if lv >= 1000 or wg.off_limits(t.x, t.y) or wg.solid_tile(t.x, t.y):
		return -1.0
	var b := world.building.get_block(Vector3i(t.x, 0, t.y))
	if b.get("p", "") in BLOCKING and not b.get("o", false):
		return 2.0 + hp_left(Vector3i(t.x, 0, t.y)) / 10.0 if breakable(Vector3i(t.x, 0, t.y)) else -1.0
	if wg.is_water_tile(t.x, t.y, lv) and world.building.get_block(Vector3i(t.x, Building.FLOOR_H, t.y)).is_empty():
		return -1.0
	var bld := world.get_bld(t)
	if not bld.is_empty() and World.BUILD.get(bld["type"], {}).get("solid", false) and not bld.get("o", false):
		return -1.0
	var trap: String = b.get("d", "")
	return 3.0 if trap in ["foso", "estacas"] else 1.0      # las trampas de un uso no se ven

## Primera pieza que hay que romper en el camino más barato de `from` a `to` (posiciones en metros), o null si
## se llega sin romper nada o no hay manera.
func weakest_toward(from: Vector2, to: Vector2) -> Variant:
	var a := Vector2i(floori(from.x), floori(from.y))
	var z := Vector2i(floori(to.x), floori(to.y))
	var box := Rect2i(a, Vector2i.ONE).expand(z).expand(z + Vector2i.ONE).grow(SEARCH_MARGIN)
	var prev := {a: a}
	var g := {a: 0.0}
	var heap: Array = []
	NpcPath._push(heap, [0.0, a])
	var n := 0
	while not heap.is_empty() and n < SEARCH_MAX:
		var cur: Vector2i = NpcPath._pop(heap)[1]
		n += 1
		if cur == z or (absi(cur.x - z.x) + absi(cur.y - z.y) == 1 and _cross(z) < 0.0):
			var first: Variant = null
			while cur != a:
				var b := world.building.get_block(Vector3i(cur.x, 0, cur.y))
				if b.get("p", "") in BLOCKING and not b.get("o", false):
					first = cur
				cur = prev[cur]
			return first
		for u in Building.DIR4:
			var next: Vector2i = cur + u
			if not box.has_point(next):
				continue
			var c := _cross(next)
			if c < 0.0 or absi(world.wg.level(next.x, next.y) - world.wg.level(cur.x, cur.y)) > 1:
				continue
			var cost: float = g[cur] + c
			if cost < float(g.get(next, INF)):
				g[next] = cost
				prev[next] = cur
				NpcPath._push(heap, [cost + (absi(next.x - z.x) + absi(next.y - z.y)), next])
	return null

## Portón cerrado: lleva la tranca echada (un asaltante no lo abre, solo lo rompe).
func barred(tile: Vector2i) -> bool:
	var b := world.building.get_block(Vector3i(tile.x, 0, tile.y))
	return b.get("d", "") in ["porton", "porton_reforzado"] and not b.get("o", false)

# ------------------------------------------------------------------ altura
func _bases() -> Array:
	var res: Array = []
	for cc in world.diffs:
		var blk: Dictionary = world.diffs[cc].get("blk", {})
		for k in blk:
			if blk[k].has("d") and not blk[k].has("top"):
				res.append([k, blk[k]])
	return res

## Portones puestos (claves de la base).
func gates() -> Array:
	return _bases().filter(func(e): return e[1]["d"] in ["porton", "porton_reforzado"]).map(func(e): return e[0])

## Sitios altos donde apostar arqueros: [{key, piece, pos, y}].
func perches() -> Array:
	var res: Array = []
	for e in _bases():
		var k: Vector3i = e[0]
		var id: String = e[1]["d"]
		if id in ["muro_adarve", "torre_piedra", "campanario"]:
			res.append({"key": k, "piece": id, "pos": Vector2(k.x + 0.5, k.z + 0.5),
				"y": world.building.base_y(Vector2i(k.x, k.z)) + Building.height_of(e[1])})
	return res

## Puestos de vigía con campana: [{key, piece, pos, y, vista_m}].
func watchtowers() -> Array:
	var sight: Dictionary = data()["vigias"]
	var res: Array = []
	for p in perches():
		if sight.has(p["piece"]):
			p["vista_m"] = float(sight[p["piece"]])
			res.append(p)
	return res

# ------------------------------------------------------------------ reparar
## Piezas dañadas (claves de la base).
func damaged() -> Array:
	var res: Array = []
	for cc in world.diffs:
		var blk: Dictionary = world.diffs[cc].get("blk", {})
		for k in blk:
			if float(blk[k].get("dmg", 0.0)) > 0.0 and not blk[k].has("top"):
				res.append(k)
	return res

## El 30 % de lo que cuesta la pieza, redondeando hacia arriba.
static func repair_cost(b: Dictionary) -> Dictionary:
	var r: Dictionary = Economy.recipes[Economy.block_recipe(Building.id_of(b), b["m"])]
	var res := {}
	for item in r["ingredientes"]:
		res[item] = ceili(float(r["ingredientes"][item]) / float(r["cantidad"]) * float(data()["reparar"]["parte_del_coste"]) - 0.0001)
	return res

## Pieza dañada al alcance de la mano, o null.
func damaged_near(x: float, z: float) -> Variant:
	var reach := float(data()["reparar"]["alcance_m"])
	var best: Variant = null
	var bd := reach
	var base := Vector2i(floori(x), floori(z))
	var r := ceili(reach)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var t := base + Vector2i(dx, dz)
			for h in Building.MAX_H + 1:
				var k := Vector3i(t.x, h, t.y)
				var b := world.building.get_block(k)
				if float(b.get("dmg", 0.0)) <= 0.0 or b.has("top"):
					continue
				var d := Vector2(t.x + 0.5 - x, t.y + 0.5 - z).length()
				if d < bd:
					bd = d
					best = k
	return best

## Jugador local: pide reparar lo que tenga al lado. true si había algo.
func repair_near(p: Player) -> bool:
	var k: Variant = damaged_near(p.px, p.pz)
	if k == null:
		return false
	p.face_to(k.x + 0.5, k.z + 0.5)
	if multiplayer.is_server():
		srv_repair(k)
	else:
		rpc_id(1, "srv_repair", k)
	return true

## Texto de ayuda con el martillo en la mano, o "".
func prompt(p: Player) -> String:
	var k: Variant = damaged_near(p.px, p.pz)
	if k == null:
		return ""
	var b := world.building.get_block(k)
	return "Reparar (%s)" % Economy.ingredients_text(repair_cost(b))

## Anfitrión: deja la pieza entera sin cobrar (constructores, pruebas).
func restore(k: Vector3i) -> void:
	if multiplayer.is_server():
		_set_damage(k, world.building.get_block(k), 0.0)

@rpc("any_peer", "call_remote", "reliable")
func srv_repair(k: Vector3i) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var b := world.building.get_block(k)
	if float(b.get("dmg", 0.0)) <= 0.0 or b.has("top") or not world._in_range(id, k.x, k.z, float(data()["reparar"]["alcance_m"]) + 1.0):
		return
	var inv := Inv.norm(world.inv.get_or_add(id, {}))
	if Inv.selected(inv) != "martillo":
		world._to(id, "cl_msg", ["Necesitas el martillo en la mano."])
		return
	var cost := repair_cost(b)
	if not Inv.has(inv, cost):
		world._to(id, "cl_msg", ["Para reparar faltan: " + Economy.ingredients_text(cost)])
		return
	world.take(id, cost)
	world.eco.wear(id, int(inv["sel"]))
	restore(k)
	world._to(id, "cl_msg", ["Reparado: %s." % Building.name_of_piece(Building.id_of(b)).to_lower()])
