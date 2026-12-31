# © 2026 Byleem Codex.
class_name Logros
extends Node
## world.achievements: logros de cada jugador (por nombre; autoridad del anfitrión). Cada uno es una medida
## («stat») que llega a `n`; las medidas se leen de los sistemas que ya existen. Lista en data/logros.json.

signal unlocked(id: String)        # en el equipo del jugador
signal changed

static var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/logros.json"))["logros"]

var world: World
var frozen := false                # pruebas: se avanza a mano con check()
var bosses_double: Object = null   # pruebas: ocupa el sitio de world.bosses
var players: Dictionary = {}       # servidor: nombre -> {got: {id: día}, c: {medida: valor}}
var mine: Dictionary = {}          # este equipo: id -> día
var _t := 0.0
var _day := -1
var _raid := false
var _raid_clean := true

func clear() -> void:
	players = {}
	mine = {}
	_day = -1
	_raid = false
	_raid_clean = true

func save_data() -> Dictionary:
	return players.duplicate(true)

func load_state(d: Dictionary) -> void:
	clear()
	players = d.duplicate(true)

static func def(id: String) -> Dictionary:
	for a in data:
		if a["id"] == id:
			return a
	return {}

func entry(pname: String) -> Dictionary:
	if not players.has(pname):
		players[pname] = {"got": {}, "c": {}}
	return players[pname]

func _keep(e: Dictionary, stat: String, v: int) -> void:
	e["c"][stat] = maxi(int(e["c"].get(stat, 0)), v)

## Lo que pasa y se acaba: se apunta mientras se ve.
func _watch(id: int, e: Dictionary, p: Player) -> void:
	if world.boats.boat_of(id) != 0:
		_keep(e, "barco", 1)
	if world.mounts.riders.has(id):
		_keep(e, "monta", 1)
	if world.air.aloft(id):
		_keep(e, "vuela", 1)
	_keep(e, "hondo", int(world.diving.depths.get(id, 0)))
	var plane := world.wg.plane_of(p.px, p.pz)
	if plane >= 1 and plane <= 4:
		_keep(e, "plano", plane)
	elif plane == 0:
		_keep(e, "lejos", int(Vector2(p.px, p.pz).length()))
	var pname := String(world.names.get(id, "?"))
	var done := 0
	for f in world.villages.facts:
		if f["kind"] == "encargo" and String(f["text"]).begins_with(pname + " "):
			done += 1
	_keep(e, "encargos", done)

## Valor actual de una medida para un jugador conectado.
func value(id: int, stat: String) -> int:
	var pname := String(world.names.get(id, "?"))
	var e := entry(pname)
	var inv: Dictionary = world.inv.get(id, {})
	if stat.begins_with("sabe:"):
		for k in stat.substr(5).split("|"):
			if inv.get("known", {}).has(k):
				return 1
		return 0
	match stat:
		"anos":
			return int(e["c"].get("noches", 0)) / (4 * maxi(world.sky.season_days, 1))
		"pescados":
			var n := 0
			for k in inv.get("peces", {}):
				n += int(inv["peces"][k])
			return n
		"especies":
			return inv.get("peces", {}).size()
		"mansos":
			return world.animals.list.values().filter(func(a): return a.tamed).size()
		"gente":
			return 1 + world.npcs.list.values().filter(func(n): return not n.ficha.get("vecino", false)).size()
		"milicia":
			return world.militia.count()
		"monedas":
			return Inv.count(inv, Trade.COIN)
		"aliado":
			for vid in world.villages.states:
				if world.villages.allies(pname, vid):
					return 1
			return 0
		"paz":
			for f in Factions.data["facciones"]:
				if world.factions.attitude(f, pname) < int(Factions.cfg("umbrales")["trato"]):
					return 0
			return 1
		"rango":
			var r := world.factions.rank(pname)
			for i in Factions.data["rangos"].size():
				if Factions.data["rangos"][i][0] == r:
					return i
			return 0
		"mapa":
			var n := 0
			for blk in world.mapa.entry(pname)["blk"].values():
				if blk.is_empty():
					n += Mapa.BLK * Mapa.BLK
				else:
					for byte in blk:
						var b: int = byte
						while b != 0:
							b &= b - 1
							n += 1
			return n
		"ruinas":
			return world.ruins.states.values().filter(func(s): return s.get("looted", false)).size()
		"jefes":      # el carril de jefes puede no estar
			var bosses: Variant = bosses_double if bosses_double != null else world.get("bosses")
			if bosses == null:
				return 0
			return bosses.list().filter(func(b): return bosses.defeated(b)).size()
		"faro_empezado":
			return int(world.project.founded())
		"faro_aporte":
			return int(world.project.state.get("donors", {}).has(pname))
		"faro_encendido":
			return int(world.project.lit())
	return int(e["c"].get(stat, 0))

## Mira a todos los conectados y da lo que se haya cumplido (una sola vez).
func check() -> void:
	if not multiplayer.is_server() or world.players_root == null:
		return
	var day := world.clock.day()
	var nights := 0 if _day < 0 else maxi(day - _day, 0)
	_day = day
	# un asalto es limpio si mientras dura no cae nadie
	var raid := world.raids.phase != ""
	if raid:
		if not _raid:
			_raid_clean = true
		if world.players_root.get_children().any(func(p): return p.hp <= 0.0) \
				or world.npcs.list.values().any(func(n): return n.state == "caido"):
			_raid_clean = false
	var clean := _raid and not raid and _raid_clean
	_raid = raid
	for p in world.players_root.get_children():
		var id: int = p.peer_id
		if not world.names.has(id):
			continue
		var e := entry(world.names[id])
		e["c"]["noches"] = int(e["c"].get("noches", 0)) + nights
		if clean:
			e["c"]["asalto_limpio"] = 1
		_watch(id, e, p)
		for a in data:
			if not e["got"].has(a["id"]) and value(id, a["stat"]) >= int(a["n"]):
				e["got"][a["id"]] = day
				world._to_node(self, id, "cl_unlock", [a["id"], day])

func _process(delta: float) -> void:
	if world == null or not world.started or frozen or not multiplayer.is_server():
		return
	_t += delta
	if _t >= 1.0:
		_t = 0.0
		check()

func join(peer: int) -> void:
	var got: Dictionary = entry(String(world.names.get(peer, "?")))["got"]
	world._to_node(self, peer, "cl_all", [got])

@rpc("authority", "call_remote", "reliable")
func cl_all(got: Dictionary) -> void:
	mine = got.duplicate()
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func cl_unlock(id: String, day: int) -> void:
	if mine.has(id):
		return
	mine[id] = day
	world.message.emit("Logro: %s" % def(id).get("nombre", id))
	Sfx.n().play("nivel_mejora")
	unlocked.emit(id)
	changed.emit()
