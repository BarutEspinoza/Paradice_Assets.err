# © 2026 Byleem Codex.
class_name Ruins
extends Node
## Ruinas (hijo de World, autoridad del anfitrión): pista, losas que se pisan en orden, guardián y cofre.
## Todo ocurre al moverse: el cofre se abre al acercarse con el acertijo resuelto y el guardián vencido.
## `states` se guarda con el mundo: id de sitio -> {tpl, v, step, solved, guard_dead, looted}.

const GUARD_M := 18.0        # el guardián aparece cuando alguien llega a esta distancia del centro
const OPEN_M := 1.5
const CHEST_HALF := Vector2(0.45, 0.33)
const RUNE_NAMES := {"A": "la roja", "B": "la de barro", "C": "la de madera"}
const ORDERS := ["ABC", "ACB", "BAC", "BCA", "CAB", "CBA"]

var world: World
var states: Dictionary = {}
var _guards: Dictionary = {}   # id de sitio -> Enemy vivo
var _on: Dictionary = {}       # peer -> losa que está pisando
var _inside: Dictionary = {}   # peer -> ruina en la que está (para dar la pista una vez)
var _at_chest: Dictionary = {} # peer -> ya se le ha dicho por qué no se abre
var _actors: Dictionary = {}   # id de sitio -> SpriteActor del cofre

## Al cambiar de mundo: solo lo que no se guarda.
func clear() -> void:
	_guards.clear()
	_on.clear()
	_inside.clear()
	_at_chest.clear()
	_actors.clear()

func load_state(data: Dictionary) -> void:
	states = data.get("ruins", {}).duplicate(true)

func save_data() -> Dictionary:
	return states.duplicate(true)

static func order_of(site: Dictionary) -> String:
	return ORDERS[posmod(int(site["seed"]) / 7, ORDERS.size())]

static func hint_of(site: Dictionary) -> String:
	var parts: Array = []
	for ch in order_of(site):
		parts.append(RUNE_NAMES[ch])
	return "Una inscripción dice: pisa %s, luego %s y al final %s." % parts

## Plantilla recordada de un sitio visitado ("" = la que diga la semilla).
func template_of(site: Dictionary) -> String:
	return states.get(site["id"], {}).get("tpl", "")

func state_of(site: Dictionary) -> Dictionary:
	return states.get(site["id"], {})

func _visit(site: Dictionary, lay: Dictionary) -> Dictionary:
	var id: Vector3i = site["id"]
	if not states.has(id):
		states[id] = {"tpl": lay["tpl"], "v": int(SiteStamps.templates()[lay["tpl"]]["version"]),
			"step": 0, "solved": false, "guard_dead": false, "looted": false}
		_share(id)
	return states[id]

# ------------------------------------------------------------------ servidor
func tick(_dt: float) -> void:
	if world.players_root == null:
		return
	_tick_guards()
	for p in world.players_root.get_children():
		if p.hp <= 0.0:
			continue
		var id: int = p.peer_id
		var here := Vector2i(floori(p.px), floori(p.pz))
		var found := Vector3i.ZERO
		var rune := ""
		var chest := false
		for e in world.building.site_stamps().sites(world.chunk_of(here)):
			var site: Dictionary = e[0]
			if not SiteStamps.is_ruin(site):
				continue
			var off: Vector2i = e[1]
			var at: Vector2 = site["pos"]
			var d := Vector2(p.px - off.x - at.x, p.pz - off.y - at.y).length()
			if d > GUARD_M:
				continue
			var lay: Dictionary = world.building.site_stamps().layout(site, off)
			if lay["tpl"] == "":
				continue
			var st := _visit(site, lay)
			_wake_guard(site, lay, st)
			if d > float(site["radius"]):
				continue
			found = site["id"]
			if _inside.get(id) != found and not st["solved"]:
				world._to(id, "cl_msg", [hint_of(site)])
			rune = lay["runes"].get(here, "")
			if rune != "" and _on.get(id) != here:
				_step(id, site, st, rune)
			var c: Variant = lay["chest"]
			if c != null and Vector2(p.px - c.x - 0.5, p.pz - c.y - 0.5).length() <= OPEN_M \
					and absf(p.py - world.wg.ground_h(c.x + 0.5, c.y + 0.5)) < 1.0:
				chest = true
				_open(id, site, st)
		if found == Vector3i.ZERO:
			_inside.erase(id)
		else:
			_inside[id] = found
		if rune == "":
			_on.erase(id)
		else:
			_on[id] = here
		if not chest:
			_at_chest.erase(id)

func _step(peer: int, site: Dictionary, st: Dictionary, rune: String) -> void:
	if st["solved"]:
		return
	var order := order_of(site)
	var was := int(st["step"])
	if rune == order[was]:
		st["step"] = was + 1
	else:
		st["step"] = 1 if rune == order[0] else 0
	if int(st["step"]) >= order.length():
		st["solved"] = true
		world._to(peer, "cl_msg", ["Las losas brillan: el sello del cofre se ha roto."])
	elif int(st["step"]) > 0:
		world._to(peer, "cl_msg", ["La losa se ilumina (%d de %d)." % [st["step"], order.length()]])
	elif was > 0:
		world._to(peer, "cl_msg", ["Las losas se apagan."])
	_share(site["id"])

func _wake_guard(site: Dictionary, lay: Dictionary, st: Dictionary) -> void:
	var id: Vector3i = site["id"]
	if st["guard_dead"] or _guards.has(id) or lay["guard"] == null:
		return
	var kind: String = SiteStamps.templates()[lay["tpl"]]["guardian"]
	var g: Vector2i = lay["guard"]
	_guards[id] = world.enemies.spawn(kind, Vector2(g.x + 0.5, g.y + 0.5))

## Vencido = muerto. Si solo se ha retirado (lejos, amanecer, invierno) volverá a salir.
func _tick_guards() -> void:
	for id in _guards.keys():
		var e: Variant = _guards[id]
		if not is_instance_valid(e) or world.enemies.list.get(e.id) != e:
			_guards.erase(id)
		elif e.state == "dead":
			_guards.erase(id)
			states[id]["guard_dead"] = true
			_share(id)

func guard_of(site: Dictionary) -> Enemy:
	var e: Variant = _guards.get(site["id"])
	return e if is_instance_valid(e) else null

func _open(peer: int, site: Dictionary, st: Dictionary) -> void:
	if st["looted"]:
		return
	var why := ""
	if not st["solved"]:
		why = "El cofre está sellado. " + hint_of(site)
	elif not st["guard_dead"]:
		why = "El guardián protege el cofre."
	if why != "":
		if not _at_chest.has(peer):
			_at_chest[peer] = true
			world._to(peer, "cl_msg", [why])
		return
	st["looted"] = true           # antes de dar nada: nunca se vacía dos veces
	_share(site["id"])
	world._to(peer, "cl_msg", ["Has abierto el cofre de la ruina."])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site["seed"]) + 1
	for b in SiteStamps.templates()[st["tpl"]]["botin"]:
		if rng.randf() < float(b.get("prob", 1.0)):
			world.give(peer, b["id"], rng.randi_range(int(b["min"]), int(b["max"])))

# ------------------------------------------------------------------ red
func _share(id: Vector3i) -> void:
	if world._has_remote():
		cl_ruin.rpc(id, states[id])

func join(peer: int) -> void:
	if peer != multiplayer.get_unique_id():
		cl_all.rpc_id(peer, states)

@rpc("authority", "call_remote", "reliable")
func cl_all(all: Dictionary) -> void:
	states = all
	world.building.restamp()

@rpc("authority", "call_remote", "reliable")
func cl_ruin(id: Vector3i, st: Dictionary) -> void:
	var fresh := not states.has(id)
	states[id] = st
	if fresh:
		world.building.restamp()

# ------------------------------------------------------------------ cofre a la vista y colisión
func _chests(cc: Vector2i) -> Array:
	var res: Array = []
	for e in world.building.site_stamps().sites(cc):
		if SiteStamps.is_ruin(e[0]):
			var c: Variant = world.building.site_stamps().layout(e[0], e[1])["chest"]
			if c != null:
				res.append([e[0], c])
	return res

func on_chunk(cc: Vector2i, entry: Dictionary) -> void:
	if not world.pack.sprites.has("edif_cofre"):
		return
	for e in _chests(cc):
		var c: Vector2i = e[1]
		if world.chunk_of(c) != cc:
			continue
		var a: SpriteActor = world._new_actor("edif_cofre", entry["node"])
		a.position = Vector3(c.x - cc.x * World.CS + 0.5, world.wg.ground_h(c.x + 0.5, c.y + 0.5), c.y - cc.y * World.CS + 0.5)
		_actors[e[0]["id"]] = a

func solids(x: float, z: float) -> Array:
	var res: Array = []
	for e in _chests(world.chunk_of(Vector2i(floori(x), floori(z)))):
		var c: Vector2i = e[1]
		if absf(c.x + 0.5 - x) < 3.0 and absf(c.y + 0.5 - z) < 3.0:
			res.append([c.x + 0.5, c.y + 0.5, CHEST_HALF.x, CHEST_HALF.y, 0.0])
	return res

func _process(delta: float) -> void:
	for id in _actors.keys():
		if not is_instance_valid(_actors[id]):
			_actors.erase(id)
		else:
			_actors[id].update(delta, world.cam_yaw)
