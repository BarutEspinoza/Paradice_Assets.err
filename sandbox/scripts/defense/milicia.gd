# © 2026 Byleem Codex.
class_name Militia
extends Node
## world.militia: hasta 20 personas tuyas alistadas en el cuartel. Se equipan SOLO con lo que hay en el armero
## (cada objeto está en un único sitio: armero, mano de la persona o su equipo aquí), comen y cobran como las
## demás y obedecen órdenes de grupo (world.squads). Las expediciones van en expedicion.gd. Todo lo decide el
## anfitrión; números en data/pueblos.json > "milicia" y "expediciones".

signal view_changed(view: Dictionary)

const BUILDINGS := ["cuartel", "armero"]
const HEAD := ["gorro", "casco"]
const BODY := ["peto"]
const LEGS := ["piernas", "grebas"]
const WEAPONS := ["espada", "lanza", "arco", "garrote"]

var world: World
var kit: Dictionary = {}        # id de persona -> {casilla: montón}: lo que lleva puesto además de la herramienta
var expedition := Expedition.new()
var view: Dictionary = {}       # cliente: lo último recibido
var squad := 0                  # escuadrón de las órdenes de grupo
var _t := 0.0

static func cfg(key: String) -> float:
	return float(VillagePlan.data["milicia"][key])

func _ready() -> void:
	expedition.m = self

func clear() -> void:
	kit.clear()
	expedition.clear()
	view = {}
	squad = 0

func load_state(data: Dictionary) -> void:
	kit = data.get("kit", {}).duplicate(true)
	expedition.load_state(data.get("exp", {}))

func save_data() -> Dictionary:
	return {"kit": kit.duplicate(true), "exp": expedition.save_data()}

func tick(dt: float) -> void:
	if not world.started:
		return
	expedition.step(dt)
	_t += dt
	if _t >= 1.0:
		_t = 0.0
		check()

# ------------------------------------------------------------------ tropa
func soldiers() -> Array:
	var res: Array = world.npcs.list.values().filter(func(n): return n.ficha.get("milicia", false))
	res.sort_custom(func(a, b): return a.npc_id < b.npc_id)
	return res

func count() -> int:
	return soldiers().size() + expedition.away() + world.air.militia_aboard()

func trained(n: NPC) -> bool:
	return world.game_time >= float(n.ficha.get("entrenado", 0.0))

## Quien se fue (despedido, muerto) o cambió de oficio deja su equipo en el armero.
func check() -> void:
	world.npcs._check_world()
	for n: NPC in soldiers():
		if n.job != "vecino":
			discharge(n)
	for id in kit.keys():
		if not world.npcs.list.has(id) and not expedition.has(id) and not world.air.holds(id):
			var at := _home()
			for slot in kit[id]:
				_store(kit[id][slot], at)
			kit.erase(id)

## "" = alistada; si no, el motivo.
func enlist(id: String) -> String:
	var n: NPC = world.npcs.list.get(id)
	if n == null or n.ficha.get("vecino", false) or n.es_nino():
		return "Solo se alista a tu propia gente."
	if n.ficha.get("milicia", false):
		return "Ya está en la milicia."
	if count() >= int(cfg("max")):
		return "La milicia está completa (%d)." % int(cfg("max"))
	var barracks := NpcStore.edificios(world, "cuartel", n.combat_pos(), cfg("alistar_m"))
	if barracks.is_empty():
		return "Hace falta un cuartel cerca."
	var tool: Dictionary = n.ficha["equipo"].get("herramienta", {})
	if not tool.is_empty():          # la herramienta de trabajo no va a la guerra
		world.spawn_drop(tool["id"], 1, n.combat_pos(), int(tool.get("d", -1)))
		n.ficha["equipo"].erase("herramienta")
	n.ficha["milicia"] = true
	n.ficha["oficio_antes"] = n.job
	n.ficha["oficio"] = "vecino"     # sin equipo de oficio: solo lo del armero
	n.ficha["sueldo"] = maxi(int(n.ficha["sueldo"]), int(cfg("sueldo")))
	n.ficha["entrenado"] = world.game_time + cfg("entrena_s")
	n.ficha["haciendo"] = ""
	n.tarea = {}
	_dress(n)
	world.alarm.suena("alistar", n.combat_pos())
	return ""

func discharge(n: NPC) -> void:
	unequip(n)
	if n.job == "vecino":
		n.ficha["oficio"] = n.ficha.get("oficio_antes", "vecino")
	for k in ["milicia", "oficio_antes", "entrenado", "rol", "proteccion", "ropa"]:
		n.ficha.erase(k)
	if n.squad != 0:
		world.squads.disband(n.squad)
	world.npcs.cambiada(n)

# ------------------------------------------------------------------ armería
func _racks(at: Vector2) -> Array:
	return NpcStore.edificios(world, "armero", at, cfg("armeria_m"))

func _home() -> Vector2:
	for n in soldiers():
		if n.ficha["cama"] != null:
			return Vector2(n.ficha["cama"]) + Vector2(0.5, 0.5)
	var p: Variant = world._player_pos(1)
	return Vector2.ZERO if p == null else p

func _box(t: Vector2i) -> Dictionary:
	return Slots.box(world.get_bld(t))

## Devuelve un montón al armero; si no cabe (o no hay), al suelo.
func _store(sl: Dictionary, at: Vector2) -> void:
	var left := int(sl["n"])
	for t in _racks(at):
		var b := _box(t)
		var one := sl.duplicate()
		one["n"] = left
		left = Slots.insert(b["s"], 0, b["s"].size(), one)
		NpcStore._publicar(world, t, b)
		if left <= 0:
			return
	world.spawn_drop(String(sl["id"]), left, at, int(sl.get("d", -1)))

## Saca del armero hasta `n` de la primera casilla que cumpla `ok` en orden de `score`; {} si no hay.
func _pull(at: Vector2, score: Callable, n: int = 1) -> Dictionary:
	var best := {}
	var bs := 0.0
	for t in _racks(at):
		var b := _box(t)
		for i in b["s"].size():
			var sl: Variant = b["s"][i]
			if sl != null and float(score.call(sl["id"])) > bs:
				bs = float(score.call(sl["id"]))
				best = {"t": t, "i": i}
	if best.is_empty():
		return {}
	var box := _box(best["t"])
	var src: Dictionary = box["s"][best["i"]]
	var out := src.duplicate()
	out["n"] = mini(n, int(src["n"]))
	src["n"] = int(src["n"]) - int(out["n"])
	if src["n"] <= 0:
		box["s"][best["i"]] = null
	NpcStore._publicar(world, best["t"], box)
	return out

static func _weapon_score(id: String, arrows: bool) -> float:
	var t := Economy.tool_of(id)
	if not String(t.get("tipo", "")) in WEAPONS or (t["tipo"] == "arco" and not arrows):
		return 0.0
	return float(t.get("dano", 1)) + 1.0

static func _armor_score(id: String, kinds: Array) -> float:
	if not id.get_slice("_", 0) in kinds:
		return 0.0
	return float(Combat.data["armadura"].get(id, {}).get("quita", 0.0))

func _arrows(at: Vector2) -> int:
	var n := 0
	for t in _racks(at):
		n += NpcStore.contar(_box(t), "flechas")
	return n

## Rellena lo que le falte con lo que haya en el armero.
func equip(n: NPC) -> void:
	var at := n.combat_pos()
	var k: Dictionary = kit.get(n.npc_id, {})
	if not n.ficha["equipo"].has("herramienta"):
		var arrows := _arrows(at) >= int(cfg("flechas"))
		var w := _pull(at, func(id): return _weapon_score(id, arrows))
		if not w.is_empty():
			w.erase("n")
			n.ficha["equipo"]["herramienta"] = w
	var kind := Combat.kind_of(String(n.ficha["equipo"].get("herramienta", {}).get("id", "")))
	if kind == "arco" and not k.has("arrows"):
		var a := _pull(at, func(id): return 1.0 if id == "flechas" else 0.0, int(cfg("flechas")))
		if not a.is_empty():
			k["arrows"] = a
	if kind in ["espada", "garrote"] and not k.has("shield"):
		var s := _pull(at, func(id): return float(Combat.data["bloqueo"]["escudos"].get(id, {}).get("quita", 0.0)))
		if not s.is_empty():
			k["shield"] = s
	for e in [["head", HEAD], ["body", BODY], ["legs", LEGS]]:
		if not k.has(e[0]):
			var p := _pull(at, func(id): return _armor_score(id, e[1]))
			if not p.is_empty():
				k[e[0]] = p
	if not k.is_empty():
		kit[n.npc_id] = k
	_dress(n)

func unequip(n: NPC) -> void:
	var at := n.combat_pos()
	var tool: Dictionary = n.ficha["equipo"].get("herramienta", {})
	if not tool.is_empty():
		var sl := tool.duplicate()
		sl["n"] = 1
		n.ficha["equipo"].erase("herramienta")
		_store(sl, at)
	for slot in kit.get(n.npc_id, {}):
		_store(kit[n.npc_id][slot], at)
	kit.erase(n.npc_id)
	_dress(n)

## Rol, protección y aspecto según lo que lleva de verdad.
func _dress(n: NPC) -> void:
	var k: Dictionary = kit.get(n.npc_id, {})
	var kind := Combat.kind_of(String(n.ficha["equipo"].get("herramienta", {}).get("id", "")))
	var rol := "apoyo"
	if kind == "arco" and k.has("arrows"):
		rol = "arquero"
	elif kind == "lanza":
		rol = "lancero"
	elif k.has("shield"):
		rol = "escudero"
	n.ficha["rol"] = rol
	var arm: Array = ["head", "body", "legs"].map(func(s): return k.get(s))
	n.ficha["proteccion"] = Combat.armor_fraction(arm)
	n.ficha["ropa"] = "persona_8_guardia" if k.has("body") else ""
	var u := world.squads.unit_of(n)
	if u != null:
		u.role = rol
	world.npcs.cambiada(n)

# ------------------------------------------------------------------ órdenes de grupo
func order(what: String, at: Vector2) -> String:
	if what == "disolver":
		world.squads.disband(squad)
		squad = 0
		return ""
	if not what in Squads.ORDERS:
		return "Orden desconocida."
	var troop: Array = soldiers().filter(func(n): return trained(n) and n.state != "caido" and n.combat_pos().distance_to(at) <= cfg("orden_m"))
	if troop.is_empty():
		return "No hay soldados entrenados cerca."
	var st := world.squads.status(squad)
	if st.is_empty() or st["total"] != troop.size() or troop.any(func(n): return n.squad != squad):
		world.squads.disband(squad)
		squad = world.squads.form(troop, "aliados")
	world.squads.order(squad, what, at)
	world.alarm.suena("orden_" + what, at)
	return ""

# ------------------------------------------------------------------ red
func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

## {peer, name, pos} de quien pide, o {}; con `near` exige un cuartel o un armero a mano.
func _who(near: bool = true) -> Dictionary:
	if not multiplayer.is_server():
		return {}
	var id := world._sender()
	var pos: Variant = world._player_pos(id)
	if pos == null or not world.names.has(id):
		return {}
	if near and BUILDINGS.all(func(t): return NpcStore.edificios(world, t, pos, cfg("alcance_m")).is_empty()):
		world._to(id, "cl_msg", ["Acércate al cuartel o al armero."])
		return {}
	return {"peer": id, "name": world.names[id], "pos": pos}

func _done(w: Dictionary, why: String) -> void:
	if why != "":
		world._to(w["peer"], "cl_msg", [why])
	_send(w["peer"])

@rpc("any_peer", "call_remote", "reliable")
func srv_view() -> void:
	if not world.guard.admit(false):
		return
	var w := _who(false)
	if not w.is_empty():
		_send(w["peer"])

@rpc("any_peer", "call_remote", "reliable")
func srv_enlist(id: String) -> void:
	if not world.guard.admit():
		return
	var w := _who()
	if not w.is_empty():
		_done(w, enlist(id))

@rpc("any_peer", "call_remote", "reliable")
func srv_discharge(id: String) -> void:
	if not world.guard.admit():
		return
	var w := _who()
	var n: NPC = world.npcs.list.get(id)
	if not w.is_empty() and n != null and n.ficha.get("milicia", false):
		discharge(n)
		_done(w, "")

## Equipar (o devolver el equipo de) toda la tropa que esté en casa.
@rpc("any_peer", "call_remote", "reliable")
func srv_equip(on: bool) -> void:
	if not world.guard.admit():
		return
	var w := _who()
	if w.is_empty():
		return
	for n in soldiers():
		if on:
			equip(n)
		else:
			unequip(n)
	if not soldiers().is_empty():
		world.alarm.suena("armar_equipo", w["pos"])
	_done(w, "")

## Dejar en el armero las armas y armaduras de las casillas (no lo que llevas puesto), o sacarlo todo.
@rpc("any_peer", "call_remote", "reliable")
func srv_rack(deposit: bool) -> void:
	if not world.guard.admit():
		return
	var w := _who()
	if w.is_empty() or not world.inv.has(w["peer"]):
		return
	var racks := _racks(w["pos"])
	if racks.is_empty():
		_done(w, "No hay ningún armero cerca.")
		return
	var pinv := Inv.norm(world.inv[w["peer"]])
	for t in racks:
		var b := _box(t)
		if deposit:
			for i in pinv["s"].size():
				var sl: Variant = pinv["s"][i]
				if sl == null or not is_military(sl["id"]):
					continue
				var left := Slots.insert(b["s"], 0, b["s"].size(), sl)
				if left <= 0:
					pinv["s"][i] = null
				else:
					sl["n"] = left
		else:
			Slots.bulk(pinv, b, "take_all")
		NpcStore._publicar(world, t, b)
	Inv.refill(pinv)
	world.send_inv(w["peer"])
	_done(w, "")

static func is_military(id: String) -> bool:
	return id == "flechas" or _weapon_score(id, true) > 0.0 or Combat.data["armadura"].has(id) or Combat.data["bloqueo"]["escudos"].has(id)

@rpc("any_peer", "call_remote", "reliable")
func srv_order(what: String) -> void:
	if not world.guard.admit():
		return
	var w := _who(false)
	if not w.is_empty():
		_done(w, order(what, w["pos"]))

@rpc("any_peer", "call_remote", "reliable")
func srv_raid(ids: Array, target: String) -> void:
	if not world.guard.admit():
		return
	var w := _who()
	if not w.is_empty() and ids.size() <= 64 and target.length() <= 96:
		_done(w, expedition.start(ids, target, w["name"], w["pos"]))

@rpc("any_peer", "call_remote", "reliable")
func srv_retreat() -> void:
	if not world.guard.admit(false):
		return
	var w := _who(false)
	if not w.is_empty():
		expedition.retreat()
		_done(w, "")

## Lo que enseña la pantalla.
func view_for(pname: String, pos: Vector2) -> Dictionary:
	var troop: Array = []
	for n: NPC in soldiers():
		var gear: Array = []
		var tool: Dictionary = n.ficha["equipo"].get("herramienta", {})
		if not tool.is_empty():
			gear.append(tool["id"])
		for s in kit.get(n.npc_id, {}):
			gear.append(kit[n.npc_id][s]["id"])
		troop.append({"id": n.npc_id, "name": n.display_name, "rol": n.ficha.get("rol", "apoyo"), "gear": gear,
			"ready": trained(n) and n.state != "caido", "hp": int(n.ficha["necesidades"]["salud"])})
	var recruits: Array = []
	for n: NPC in world.npcs.list.values():
		if not n.ficha.get("vecino", false) and not n.ficha.get("milicia", false) and not n.es_nino():
			recruits.append({"id": n.npc_id, "name": n.display_name, "job": n.job})
	var armory := {}
	for t in _racks(pos):
		var b := world.get_bld(t)
		for id in b.get("items", {}):
			armory[id] = int(armory.get(id, 0)) + int(b["items"][id])
	return {"troop": troop, "recruits": recruits, "armory": armory, "max": int(cfg("max")),
		"targets": expedition.targets(pos).slice(0, 8), "exp": expedition.summary(),
		"wanted": world.villages.outlaws.until(pname)}

func _send(peer: int) -> void:
	var pos: Variant = world._player_pos(peer)
	if pos != null:
		world._to_node(self, peer, "cl_view", [view_for(world.names.get(peer, "?"), pos)])

@rpc("authority", "call_remote", "reliable")
func cl_view(data: Dictionary) -> void:
	view = data
	view_changed.emit(data)

## Las personas y expediciones se ven en la pantalla que abre cada jugador junto al cuartel o el armero.
func interact_bld(_peer: int, _t: Vector2i, b: Dictionary) -> bool:
	return b["type"] in BUILDINGS
