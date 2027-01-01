# © 2026 Byleem Codex.
class_name Aire
extends Node
## Aeronaves (world.air, autoridad del anfitrión). API del contrato de la etapa 8: crafts(), craft(id),
## craft_of(peer), wind(pos, alt, game_time), advance(id, seconds), moored(id), save_data(), load_state(), clear().
## Cada nave lleva su reloj ("at") y avanza a pasos fijos. El dirigible (8-B) es otra `kind` en este sistema.
## Números en data/aeronaves.json.

const NET_S := 0.1

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/aeronaves.json"))

var world: World
var list: Dictionary = {}      # id -> {id, kind, pos, h, alt, goal, vel, vh, fuel, tela, lastre, cargo, aboard, crew, moored, at, n}
var view: VistaAerea
var frozen := false            # pruebas y capturas: solo advance() mueve las naves
var dirty := false             # servidor: hay que repartir la lista
var _next := 1
var _nodes: Dictionary = {}    # id -> Sprite3D
var _town: Sprite3D
var _town_t := 0.0
var _masts: Variant = null
var _was_up := false
var _was_down := false
var _was_jump := false
var _was_side := 0
var _net_ms := 0
var _watch_t := 0.0
var _seen_rivals: Dictionary = {}
var fleets: Flotas

func _ready() -> void:
	view = VistaAerea.new()
	view.name = "View"
	view.world = world
	add_child(view)
	fleets = Flotas.new()
	fleets.name = "Fleets"
	fleets.world = world
	add_child(fleets)
	world.buildings_changed.connect(func(): _masts = null)
	world.pack.sprites["eco_mastil"] = Mastil.info()

static func is_craft_item(item: String) -> bool:
	return data["globos"].has(item) or data["dirigibles"].has(item)

## Los números de una nave: su globo, o su casco con su reparto.
static func cfg_of(c: Dictionary) -> Dictionary:
	return Dirigible.cfg(c["kind"], c["tipo"]) if Dirigible.is_ship(c) else data["globos"][c["kind"]]

## El dibujo de ahora mismo: las hélices giran si la nave anda y el quemador se ve mientras sube.
static func art(c: Dictionary) -> Texture2D:
	var t := Time.get_ticks_msec() / 110
	if Dirigible.is_ship(c):
		var gira: bool = c.get("marcha", false) and float(c["h"]) > 0.0 and int(c.get("npc_n", 0)) > 0 and float(c["fuel"]) > 0.0
		return Dirigible.art(c["kind"], c["tipo"], int(c.get("npc_n", 0)), t % 4 if gira else 0)
	return Globo.art(c["kind"], 1 + t % 2 if float(c["vh"]) > 0.01 and float(c["fuel"]) > 0.0 else 0)

## ¿Hay que dibujarla mirando a la izquierda de la pantalla? (el dibujo tiene la proa a la derecha)
static func flipped(rumbo: Vector2, cam_yaw: float) -> bool:
	return rumbo.x * cos(cam_yaw) - rumbo.y * sin(cam_yaw) < -0.1

# ------------------------------------------------------------------ API
func crafts() -> Array:
	return list.keys()

func craft(id: int) -> Dictionary:
	return list.get(id, {})

func craft_of(peer: int) -> int:
	for id in list:
		if peer in list[id]["aboard"]:
			return id
	return -1

func aloft(peer: int) -> bool:
	var id := craft_of(peer)
	return id != -1 and float(list[id]["h"]) > 0.0

## Sujeta: en un mástil o (dirigible) anclada en el aire.
func moored(id: int) -> bool:
	return list.has(id) and (list[id]["moored"] or list[id].get("anchored", false))

## ¿Va esa persona embarcada en alguna nave?
func holds(npc_id: String) -> bool:
	for c in list.values():
		for f in c.get("npc", []) + c.get("troop", []):
			if f["id"] == npc_id:
				return true
	return false

## Soldados de la milicia que están a bordo (siguen contando para el tope).
func militia_aboard() -> int:
	var n := 0
	for c in list.values():
		for f in c.get("npc", []) + c.get("troop", []):
			n += 1 if f.get("milicia", false) else 0
	return n

## Corta el viaje acelerado si lo lleva esta nave.
func stop_voyage(c: Dictionary, why: String) -> void:
	var v := world.voyage
	if v != null and v.active() and v.state["kind"] == "aire" and v.state["vid"] == c["id"]:
		v.interrupt(why)

func wind(pos: Vector2, alt: int, game_time: float) -> Vector2:
	return Viento.at(world, data, pos, alt, game_time)

## Mueve la nave como si pasaran esos segundos.
func advance(id: int, seconds: float) -> void:
	if not list.has(id) or seconds <= 0.0:
		return
	var c: Dictionary = list[id]
	var dt := float(data["paso_s"])
	c["at"] = float(c["at"]) + seconds
	var upto := floori(float(c["at"]) / dt + 0.0001)
	while int(c["n"]) < upto:
		if Dirigible.is_ship(c):
			Dirigible.step(self, c, int(c["n"]), dt)
		else:
			Globo.step(self, c, int(c["n"]), dt)
		Flotas.pirates(self, c, int(c["n"]), dt)
		c["n"] = int(c["n"]) + 1
		c["alt"] = Globo.level_of(c["h"])

## Como en los barcos: suelta a la gente y los nodos; las naves se quedan (World.start() llama aquí tras load_state).
func clear() -> void:
	for id in list:
		list[id]["aboard"] = []
	_masts = null
	for id in _nodes:
		_nodes[id].queue_free()
	_nodes.clear()
	view.clear()
	fleets.clear()
	_seen_rivals.clear()

func load_state(d: Dictionary) -> void:
	clear()
	list.clear()
	_next = int(d.get("next", 1))
	list = d.get("list", {}).duplicate(true)
	for id in list:
		list[id]["aboard"] = []
		_next = maxi(_next, int(id) + 1)

func save_data() -> Dictionary:
	var res := list.duplicate(true)
	for id in res:
		res[id]["aboard"] = []
	return {"next": _next, "list": res}

## Nave nueva en el suelo (botar desde la mochila; también las pruebas y las facciones).
func spawn(kind: String, pos: Vector2) -> int:
	var cfg: Dictionary = Dirigible.cfg(kind, "carguero") if Dirigible.is_kind(kind) else data["globos"][kind]
	var cargo: Array = []
	cargo.resize(int(cfg["huecos"]) + int(cfg["cofres"]) * Slots.BOX_SIZE)
	var id := _next
	_next += 1
	var dt := float(data["paso_s"])
	list[id] = {"id": id, "kind": kind, "pos": pos, "h": 0.0, "alt": 0, "goal": 0, "vel": Vector2.ZERO, "vh": 0.0,
		"fuel": 0.0, "tela": 100.0, "lastre": int(data["lastre"]), "cargo": cargo, "aboard": [], "crew": [],
		"moored": false, "at": world.game_time, "n": floori(world.game_time / dt)}
	if Dirigible.is_kind(kind):
		Dirigible.setup(list[id])
	var mast: Variant = mast_near(pos, 4.0)
	if mast != null:
		list[id]["pos"] = mast
		list[id]["moored"] = true
	share()
	return id

## Amarre a menos de r metros, o null.
func mast_near(pos: Vector2, r: float) -> Variant:
	if _masts == null:
		_masts = Mastil.built(world)
	var best: Variant = null
	for m in _masts:
		var d := pos.distance_to(m)
		if d <= r:
			r = d
			best = m
	return best if best != null else Mastil.village(world, pos, minf(r, float(data["mastil"]["pueblo_m"])))

## Posición y altura para dibujar (entre paso y paso).
func shown(c: Dictionary) -> Array:
	var rest := 0.0
	if multiplayer.is_server() and not frozen:
		rest = clampf(float(c["at"]) - int(c["n"]) * float(data["paso_s"]), 0.0, float(data["paso_s"]))
	return [Vector2(c["pos"]) + Vector2(c["vel"]) * rest, clampf(float(c["h"]) + float(c["vh"]) * rest, 0.0, 3.0)]

# ------------------------------------------------------------------ red
func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func share() -> void:
	dirty = false
	cl_crafts(list)
	if world._has_remote():
		var out := list.duplicate()
		for id in out:      # a los clientes van las cuentas, no las fichas
			if out[id].has("npc"):
				out[id] = out[id].duplicate()
				out[id]["npc"] = []
				out[id]["troop"] = []
		cl_crafts.rpc(out)

func msg(id: int, t: String) -> void:
	world._to(id, "cl_msg", [t])

func tell(c: Dictionary, t: String) -> void:
	for id in c["aboard"]:
		msg(id, t)

func join(peer: int) -> void:
	# quien iba a bordo al guardar o al desconectarse vuelve a su sitio
	var who: String = world.names.get(peer, "?")
	for id in list:
		var c: Dictionary = list[id]
		if who in c["crew"] and craft_of(peer) == -1 and c["aboard"].size() < int(cfg_of(c)["personas"]):
			c["aboard"].append(peer)
	share()

## Muerte o desconexión.
func leave(peer: int, forget: bool = false) -> void:
	var id := craft_of(peer)
	if id == -1:
		return
	list[id]["aboard"].erase(peer)
	if forget:
		list[id]["crew"].erase(world.names.get(peer, "?"))
	share()

@rpc("authority", "call_remote", "reliable")
func cl_crafts(all: Dictionary) -> void:
	if not multiplayer.is_server():
		list = all.duplicate(true)
	_apply_rides()

@rpc("authority", "call_remote", "reliable")
func cl_pos(rows: Array) -> void:
	for e in rows:
		if not list.has(e[0]):
			continue
		var c: Dictionary = list[e[0]]
		c["pos"] = e[1]
		c["h"] = e[2]
		c["alt"] = Globo.level_of(e[2])
		c["vel"] = e[3]
		c["vh"] = e[4]
		c["fuel"] = e[5]
		c["tela"] = e[6]

# ------------------------------------------------------------------ peticiones
func _me() -> Player:
	return Boats.player_of(world, world._sender())

func _near(peer: int, id: int) -> bool:
	if not list.has(id):
		return false
	var p := Boats.player_of(world, peer)
	if p == null or p.hp <= 0.0:
		return false
	if peer in list[id]["aboard"]:
		return true
	return Dirigible.reachable(list[id]) and Vector2(p.px, p.pz).distance_to(list[id]["pos"]) <= float(data["embarque_m"]) + 0.6

func nearest(at: Vector2, r: float) -> int:
	var best := -1
	for id in list:
		var d := at.distance_to(list[id]["pos"])
		if d <= r and Dirigible.reachable(list[id]):
			r = d
			best = id
	return best

## Montar el globo que se lleva en la mano, delante y en tierra firme.
@rpc("any_peer", "call_remote", "reliable")
func srv_deploy() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := _me()
	if p == null or p.hp <= 0.0 or craft_of(id) != -1:
		return
	var kind := Inv.selected(world.inv.get(id, {}))
	if not is_craft_item(kind):
		return
	var at := Vector2(p.px, p.pz)
	for d in [2.0, 2.8, 3.6]:
		for i in 9:
			var a: float = p.facing + (i + 1) / 2 * 0.5 * (1 if i % 2 == 1 else -1)
			var q: Vector2 = at + Vector2(sin(a), cos(a)) * d
			if Boats.walkable(world, q) and nearest(q, 3.0) == -1 and absf(world.wg.ground_h(q.x, q.y) - p.py) < 1.2:
				world.take(id, {kind: 1})
				spawn(kind, q)
				if Dirigible.is_kind(kind):
					msg(id, "Has montado: %s. Falta gas de pantano y tripulación." % data["dirigibles"][kind]["nombre"].to_lower())
				else:
					msg(id, "Has montado: %s. Cárgalo con carbón." % data["globos"][kind]["nombre"].to_lower())
				return
	msg(id, "Busca un claro para montar el globo.")

@rpc("any_peer", "call_remote", "reliable")
func srv_board(cid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if craft_of(id) != -1 or world.boats.boat_of(id) != 0 or world.mounts.horse_of(id) != 0 or not _near(id, cid):
		return
	var c: Dictionary = list[cid]
	if c["aboard"].size() >= int(cfg_of(c)["personas"]):
		msg(id, "No cabe nadie más.")
		return
	world.diving.stop(id)
	c["aboard"].append(id)
	var who: String = world.names.get(id, "?")
	if not who in c["crew"]:
		c["crew"].append(who)
	share()

@rpc("any_peer", "call_remote", "reliable")
func srv_leave() -> void:
	if not world.guard.admit(false):
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var cid := craft_of(id)
	if cid == -1:
		return
	var c: Dictionary = list[cid]
	if not Dirigible.reachable(c) and not c["moored"]:
		msg(id, "Todavía no habéis tocado tierra.")
		return
	var spot: Variant = Boats.safe_spot(world, c["pos"], world.wg.ground_h(c["pos"].x, c["pos"].y), 4.0, 2)
	if spot == null:
		msg(id, "No hay por dónde bajar.")
		return
	leave(id, true)
	world._to(id, "cl_travel", [spot.x, spot.y])

## Altura que se quiere (0 = tomar tierra).
@rpc("any_peer", "call_remote", "reliable")
func srv_goal(level: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var cid := craft_of(id)
	if cid == -1:
		return
	var c: Dictionary = list[cid]
	var want := clampi(level, 0, 3)
	if c.get("busy", false):
		msg(id, "La tropa está fuera: el dirigible espera aquí.")
		return
	if want > int(c["goal"]) and float(c["fuel"]) <= 0.0:
		msg(id, "No queda gas." if Dirigible.is_ship(c) else "No queda carbón en el quemador.")
		return
	if want > 1 and float(c["tela"]) < float(data["tela_minima_para_subir"]):
		msg(id, "Con la tela tan rota no se puede subir más.")
	c["goal"] = want
	share()

## Soltar un saco de lastre: sube una altura de golpe, sin carbón.
@rpc("any_peer", "call_remote", "reliable")
func srv_ballast() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var cid := craft_of(id)
	if cid == -1:
		return
	var c: Dictionary = list[cid]
	if c.get("busy", false):
		return
	if int(c["lastre"]) <= 0 or float(c["h"]) <= 0.0:
		msg(id, "No hay lastre que soltar." if int(c["lastre"]) <= 0 else "El lastre se suelta en el aire.")
		return
	c["lastre"] = int(c["lastre"]) - 1
	c["anchored"] = false
	c["h"] = minf(3.0, float(c["h"]) + 1.0)
	c["alt"] = Globo.level_of(c["h"])
	c["goal"] = mini(3, maxi(int(c["goal"]), c["alt"]))
	share()
	tell(c, "Lastre fuera: quedan %d sacos." % c["lastre"])

@rpc("any_peer", "call_remote", "reliable")
func srv_fuel(cid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if not _near(id, cid):
		return
	var c: Dictionary = list[cid]
	if Dirigible.is_ship(c):
		_load_gas(id, c)
		return
	var room := floori(float(data["globos"][c["kind"]]["carbon_max"]) - float(c["fuel"]))
	var n := mini(mini(room, int(data["carbon_por_vez"])), Inv.count(world.inv.get(id, {}), "carbon"))
	if n <= 0:
		msg(id, "El depósito está lleno." if room <= 0 else "No tienes carbón.")
		return
	world.take(id, {"carbon": n})
	c["fuel"] = float(c["fuel"]) + n
	share()
	msg(id, "Carbón en el quemador: %d." % floori(c["fuel"]))

@rpc("any_peer", "call_remote", "reliable")
func srv_repair(cid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if not _near(id, cid):
		return
	var c: Dictionary = list[cid]
	if float(c["tela"]) >= 100.0:
		msg(id, "La tela está entera.")
		return
	if not Inv.has(world.inv.get(id, {}), {"tela_encerada": 1}):
		msg(id, "Necesitas tela encerada.")
		return
	world.take(id, {"tela_encerada": 1})
	c["tela"] = minf(100.0, float(c["tela"]) + float(data["tela_por_arreglo"]))
	share()
	msg(id, "Tela remendada: %d %%." % roundi(c["tela"]))

@rpc("any_peer", "call_remote", "reliable")
func srv_cargo(cid: int, store: bool, i: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if not _near(id, cid):
		return
	if Boats.transfer(world, id, list[cid]["cargo"], store, i):
		share()
	else:
		msg(id, "No cabe.")

## Vuelve a ser un objeto: en el suelo, vacío, entero y sin nadie.
@rpc("any_peer", "call_remote", "reliable")
func srv_pickup(cid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if not _near(id, cid):
		return
	var c: Dictionary = list[cid]
	var why := ""
	if not c["aboard"].is_empty() or not Dirigible.reachable(c):
		why = "Hay alguien a bordo."
	elif not c.get("npc", []).is_empty() or not c.get("troop", []).is_empty() or c.get("busy", false):
		why = "Baja antes a la tripulación y a la tropa."
	elif c["cargo"].any(func(s): return s != null):
		why = "Vacía la carga antes de recogerlo."
	elif float(c["tela"]) < 100.0:
		why = "Remienda la tela antes de recogerlo."
	if why != "":
		msg(id, why)
		return
	list.erase(cid)
	share()
	world.give(id, c["kind"], 1)
	if Dirigible.is_ship(c):      # el gas vuelve a los barriles vacíos que lleves; el resto se escapa
		var g: Dictionary = data["gas"]
		var n := mini(floori(float(c["fuel"]) / float(g["por_barril"])), Inv.count(world.inv.get(id, {}), g["envase"]))
		if n > 0:
			world.take(id, {g["envase"]: n})
			world.give(id, g["objeto"], n)
	elif floori(c["fuel"]) > 0:
		world.give(id, "carbon", floori(c["fuel"]))

# ------------------------------------------------------------------ dirigibles
func _load_gas(peer: int, c: Dictionary) -> void:
	var g: Dictionary = data["gas"]
	var room := ceili((float(cfg_of(c)["gas_max"]) - float(c["fuel"])) / float(g["por_barril"]) - 0.001)
	var n := mini(maxi(room, 0), mini(5, Inv.count(world.inv.get(peer, {}), g["objeto"])))
	if n <= 0:
		msg(peer, "El depósito está lleno." if room <= 0 else "No tienes barriles de gas de pantano.")
		return
	world.take(peer, {g["objeto"]: n})
	world.give(peer, g["envase"], n)
	c["fuel"] = minf(float(cfg_of(c)["gas_max"]), float(c["fuel"]) + n * float(g["por_barril"]))
	share()
	msg(peer, "Gas en la bolsa: %d." % floori(c["fuel"]))

## Llenar un barril vacío en el agua de un pantano.
@rpc("any_peer", "call_remote", "reliable")
func srv_gas() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := _me()
	var g: Dictionary = data["gas"]
	if p == null or p.hp <= 0.0 or Inv.count(world.inv.get(id, {}), g["envase"]) <= 0 or not Dirigible.swamp_near(world, Vector2(p.px, p.pz)):
		return
	world.take(id, {g["envase"]: 1})
	world.give(id, g["objeto"], 1)
	msg(id, "Las burbujas del pantano llenan el barril.")

## El dirigible de quien pide (a bordo o al pie), o {}.
func _ship(cid: int) -> Dictionary:
	if not multiplayer.is_server() or not _near(world._sender(), cid) or not Dirigible.is_ship(list[cid]):
		return {}
	return list[cid]

## Virar (-1 / +1, un octavo) y echar a andar o parar las hélices.
@rpc("any_peer", "call_remote", "reliable")
func srv_steer(turn: int, toggle: bool) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var cid := craft_of(world._sender())
	if cid == -1 or not Dirigible.is_ship(list[cid]):
		return
	var c: Dictionary = list[cid]
	var v := world.voyage
	if v.active() and v.state["kind"] == "aire" and v.state["vid"] == cid:
		return      # durante el viaje el rumbo es el acordado
	c["rumbo"] = posmod(int(c["rumbo"]) + clampi(turn, -1, 1), 8)
	if toggle:
		c["marcha"] = not c["marcha"]
	share()
	if toggle and c["marcha"] and (int(c["npc_n"]) == 0 or float(c["fuel"]) <= 0.0):
		msg(world._sender(), "Sin tripulación no avanza." if int(c["npc_n"]) == 0 else "Sin gas no avanza.")
	else:
		tell(c, "Rumbo %s, hélices %s." % [["norte", "noreste", "este", "sureste", "sur", "suroeste", "oeste", "noroeste"][c["rumbo"]], "en marcha" if c["marcha"] else "paradas"])

## `role`: "npc" (tripulación) o "troop" (tropa o pasaje). on = embarcar.
@rpc("any_peer", "call_remote", "reliable")
func srv_people(cid: int, role: String, on: bool) -> void:
	if not world.guard.admit():
		return
	var c := _ship(cid)
	if c.is_empty() or not role in ["npc", "troop"]:
		return
	var id := world._sender()
	if not Dirigible.reachable(c) or c["busy"]:
		msg(id, "Se embarca en tierra, amarrado o anclado.")
		return
	var n := Dirigible.embark(self, c, role) if on else Dirigible.disembark(self, c, role)
	share()
	if n == 0:
		msg(id, "No hay nadie que pueda embarcar cerca." if on else "No hay nadie que bajar, o no hay dónde pisar.")
	else:
		msg(id, ("Embarcan %d." if on else "Bajan %d.") % n)

@rpc("any_peer", "call_remote", "reliable")
func srv_refit(cid: int, tipo: String) -> void:
	if not world.guard.admit():
		return
	var c := _ship(cid)
	if c.is_empty():
		return
	var why := Dirigible.refit(c, tipo)
	share()
	msg(world._sender(), why if why != "" else "Reparto: %s." % tipo)

## Expedición con la tropa del dirigible de asalto.
@rpc("any_peer", "call_remote", "reliable")
func srv_raid(cid: int, target: String) -> void:
	if not world.guard.admit():
		return
	var c := _ship(cid)
	if c.is_empty():
		return
	var id := world._sender()
	var why := world.militia.expedition.start_air(cid, target, world.names.get(id, "?"))
	share()
	if why != "":
		msg(id, why)

# ------------------------------------------------------------------ servidor
## Un dirigible enemigo que se acerca también detiene el viaje.
func _watch_rivals(dt: float) -> void:
	_watch_t += dt
	var v := world.voyage
	if _watch_t < 1.0 or v == null or not v.active() or v.state["kind"] != "aire" or not list.has(v.state["vid"]):
		return
	_watch_t = 0.0
	var c: Dictionary = list[v.state["vid"]]
	var who: String = world.names.get(v.state["by"], "?")
	for f in Flotas.flights(world, c["pos"], world.game_time):
		if f["faction"] != "" and world.factions.attitude(f["faction"], who) < int(Factions.cfg("umbrales")["emboscada"]) \
				and Vector2(f["pos"]).distance_to(c["pos"]) <= float(data["flotas"]["avisa_m"]) \
				and world.game_time - float(_seen_rivals.get(f["id"], -INF)) > 600.0:
			_seen_rivals[f["id"]] = world.game_time
			v.interrupt("Un dirigible de %s os corta el paso." % f["name"])
			return

func tick(_dt: float) -> void:
	for id in list.keys():
		var c: Dictionary = list[id]
		for peer in c["aboard"].duplicate():
			var p := Boats.player_of(world, peer)
			if p != null and p.hp <= 0.0:
				leave(peer, true)
		if c["aboard"].is_empty() and int(c["goal"]) != 0:
			c["goal"] = 0
			dirty = true
		if not frozen:
			advance(id, world.game_time - float(c["at"]))
	_watch_rivals(_dt)
	if dirty:
		share()
	# por reloj de pared: acelerando hay muchos pasos por fotograma
	if Time.get_ticks_msec() - _net_ms >= int(NET_S * 1000.0) and not list.is_empty():
		_net_ms = Time.get_ticks_msec()
		if world._has_remote():
			var rows: Array = []
			for id in list:
				var c: Dictionary = list[id]
				var s := shown(c)
				rows.append([id, s[0], s[1], c["vel"], c["vh"], c["fuel"], c["tela"]])
			cl_pos.rpc(rows)

# ------------------------------------------------------------------ cada equipo
func ride_step(p: Player, delta: float) -> void:
	var id := craft_of(p.peer_id)
	if id == -1:
		p.ride = {}
		return
	var c: Dictionary = list[id]
	if p.input_enabled:
		p.tick_food(delta)
		# adelante sube, atrás baja, saltar suelta lastre
		var up := Input.is_action_pressed("mov_adelante")
		var down := Input.is_action_pressed("mov_atras")
		var jump := Input.is_action_pressed("saltar")
		var side := int(Input.is_action_pressed("mov_der")) - int(Input.is_action_pressed("mov_izq"))
		var ship := Dirigible.is_ship(c)
		if up and not _was_up:
			ask("srv_goal", [mini(3, int(c["goal"]) + 1)])
		if down and not _was_down:
			ask("srv_goal", [maxi(0, int(c["goal"]) - 1)])
		if ship:       # izquierda y derecha viran; saltar mueve o para las hélices
			if side != 0 and side != _was_side:
				ask("srv_steer", [side, false])
			if jump and not _was_jump:
				ask("srv_steer", [0, true])
		elif jump and not _was_jump and float(c["h"]) > 0.0:
			ask("srv_ballast")
		_was_side = side
		_was_up = up
		_was_down = down
		_was_jump = jump
	p._regen(delta)
	p.action = ""
	p.swimming = false
	p.moving = false
	p.anim = "idle"
	p.anim_speed = 1.0
	p.st.hp = p.hp
	var s := shown(c)
	var seat: int = c["aboard"].find(p.peer_id)
	var at: Vector2 = s[0] + Vector2((seat % 2) * 0.5 - 0.25, (seat / 2) * 0.4) * (0.0 if c["aboard"].size() < 2 else 1.0)
	p.st.x = at.x
	p.st.z = at.y
	p.st.y = world.wg.ground_h(at.x, at.y) + float(s[1]) * float(data["metros_por_altura"])
	p.px = p.st.x
	p.pz = p.st.z
	p.py = p.st.y

func _apply_rides() -> void:
	for p in Boats.players_of(world):
		if craft_of(p.peer_id) != -1:
			p.ride = {"type": "air", "by": self, "h": 0.25}
		elif p.ride.get("type", "") == "air":
			p.ride = {}

func _process(delta: float) -> void:
	if world == null or not world.started:
		return
	_apply_rides()
	if not multiplayer.is_server():
		for id in list:      # entre un aviso y el siguiente, sigue su rumbo
			var c: Dictionary = list[id]
			c["pos"] = Vector2(c["pos"]) + Vector2(c["vel"]) * delta
			c["h"] = clampf(float(c["h"]) + float(c["vh"]) * delta, 0.0, 3.0)
	for id in _nodes.keys():
		if not list.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)
	for id in list:
		if _nodes.has(id) and _nodes[id].texture.get_size() != art(list[id]).get_size():
			_nodes[id].queue_free()
			_nodes.erase(id)
		if not _nodes.has(id):
			var n := Sprite3D.new()
			n.texture = art(list[id])
			n.pixel_size = 1.0 / 16.0
			n.offset = Vector2(0, n.texture.get_height() / 2.0)
			n.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			n.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			n.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			n.shaded = false
			_nodes[id] = n
			world.add_child(n)
			if Dirigible.is_ship(list[id]):
				var rope := MeshInstance3D.new()
				var mesh := BoxMesh.new()
				mesh.size = Vector3(0.08, float(data["metros_por_altura"]), 0.08)
				var mat := StandardMaterial3D.new()
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.albedo_color = Color("5a4028")
				mesh.material = mat
				rope.mesh = mesh
				rope.name = "Rope"
				rope.position.y = -float(data["metros_por_altura"]) / 2.0
				n.add_child(rope)
		_nodes[id].texture = art(list[id])
		_nodes[id].flip_h = Dirigible.is_ship(list[id]) and flipped(Dirigible.heading(list[id]["rumbo"]), world.cam_yaw)
		var s := shown(list[id])
		var at: Vector2 = s[0]
		# un poco por delante de sus pasajeros para que la cesta les tape las piernas
		var front := Vector2(sin(world.cam_yaw), cos(world.cam_yaw)) * 0.3
		_nodes[id].position = Vector3(at.x + front.x - world.origin_x, world.wg.ground_h(at.x, at.y) + float(s[1]) * float(data["metros_por_altura"]), at.y + front.y - world.origin_z)
		if _nodes[id].has_node("Rope"):
			_nodes[id].get_node("Rope").visible = list[id]["anchored"]
		_nodes[id].modulate = Color(1, 1, 1, 0.75) if not list[id]["aboard"].is_empty() and float(s[1]) <= 0.0 else Color.WHITE
	_show_town_mast(delta)

## El mástil de la plaza del pueblo cercano.
func _show_town_mast(delta: float) -> void:
	_town_t -= delta
	if _town_t <= 0.0:
		_town_t = 1.0
		var at: Variant = Mastil.village(world, Vector2(world.focus_x, world.focus_z), 80.0)
		if _town == null:
			var info := Mastil.info()
			_town = Sprite3D.new()
			_town.texture = info["tex"]
			_town.pixel_size = 1.0 / 24.0
			_town.offset = Vector2(0, 52)
			_town.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			_town.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_town.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			world.add_child(_town)
		_town.visible = at != null
		if at != null:
			_town.set_meta("at", Vector2(at) - Mastil.DOCK)
	if _town != null and _town.visible:
		var p: Vector2 = _town.get_meta("at")
		_town.position = Vector3(p.x - world.origin_x, world.wg.ground_h(p.x, p.y), p.y - world.origin_z)

## F / X del jugador local. true = atendida.
func act(p: Player, item: String) -> bool:
	var mine := craft_of(p.peer_id)
	if mine != -1:
		var m: Dictionary = list[mine]
		if Dirigible.reachable(m) or m["moored"]:
			ask("srv_leave")
		else:
			ask("srv_goal", [0])
		return true
	if item == data["gas"]["envase"] and Dirigible.swamp_near(world, Vector2(p.px, p.pz)):
		ask("srv_gas")
		return true
	if is_craft_item(item):
		ask("srv_deploy")
		return true
	var id := nearest(Vector2(p.px, p.pz), float(data["embarque_m"]))
	if id == -1 or not p.ride.is_empty():
		return false
	if item == ("gas_pantano" if Dirigible.is_ship(list[id]) else "carbon"):
		ask("srv_fuel", [id])
	elif item == "tela_encerada":
		ask("srv_repair", [id])
	else:
		ask("srv_board", [id])
	return true

func prompt(p: Player, item: String) -> String:
	var f := InputHints.tag("F", "X")
	var u := InputHints.tag("U", "Cruceta")
	var mine := craft_of(p.peer_id)
	if mine != -1 and Dirigible.is_ship(list[mine]):
		var d: Dictionary = list[mine]
		var down := "bajar por la cuerda" if d["anchored"] else ("bajar" if Dirigible.reachable(d) else "anclar o amarrar")
		return "%s altura · %s virar · %s hélices · %s %s · %s mandos y carga" % [InputHints.tag("W/S", "Stick arriba/abajo"),
			InputHints.tag("A/D", "Stick a los lados"), InputHints.tag("Espacio", "A"), f, down, u]
	if mine != -1:
		var c: Dictionary = list[mine]
		var keys := "%s subir · %s bajar" % [InputHints.tag("W", "Stick arriba"), InputHints.tag("S", "Stick abajo")]
		if float(c["h"]) > 0.0:
			return "%s · %s tomar tierra · %s lastre · %s quemador y carga" % [keys, f, InputHints.tag("Espacio", "A"), u]
		return "%s bajar del globo · %s subir · %s quemador y carga" % [f, InputHints.tag("W", "Stick arriba"), u]
	if is_craft_item(item):
		return "%s montar el %s" % [f, "dirigible" if Dirigible.is_kind(item) else "globo"]
	if item == data["gas"]["envase"] and Dirigible.swamp_near(world, Vector2(p.px, p.pz)):
		return "%s llenar el barril de gas" % f
	var id := nearest(Vector2(p.px, p.pz), float(data["embarque_m"]))
	if id == -1 or not p.ride.is_empty():
		return ""
	var ship := Dirigible.is_ship(list[id])
	var verb := "cargar gas" if ship and item == "gas_pantano" else ("echar carbón" if not ship and item == "carbon" else ("remendar la tela" if item == "tela_encerada" else ("subir al dirigible" if ship else "subir al globo")))
	return "%s %s · %s quemador y carga" % [f, verb, u]

func open_cargo(p: Player) -> bool:
	var id := craft_of(p.peer_id)
	if id == -1:
		id = nearest(Vector2(p.px, p.pz), float(data["embarque_m"]))
	if id == -1:
		return false
	var c: Dictionary = list[id]
	var course := ["Marcar rumbo y acelerar", func():
		world.boats.panel.close()
		world.voyage.panel.open()]
	if Dirigible.is_ship(c):
		_open_ship(id, course)
		return true
	world.boats.open_panel("%s · carbón %d · tela %d %% · lastre %d" % [data["globos"][c["kind"]]["nombre"], floori(c["fuel"]), roundi(c["tela"]), c["lastre"]],
		func(): return list[id]["cargo"] if list.has(id) else null,
		func(store, i): ask("srv_cargo", [id, store, i]),
		[course, ["Echar carbón (%d)" % int(data["carbon_por_vez"]), func(): ask("srv_fuel", [id])], ["Remendar la tela", func(): ask("srv_repair", [id])],
			["Soltar lastre", func(): ask("srv_ballast")], ["Desmontar el globo", func(): ask("srv_pickup", [id])]])
	return true

func _open_ship(id: int, course: Array) -> void:
	var c: Dictionary = list[id]
	var conf := cfg_of(c)
	var next: String = Dirigible.TYPES[(Dirigible.TYPES.find(c["tipo"]) + 1) % Dirigible.TYPES.size()]
	var rows: Array = [course, ["Cargar gas", func(): ask("srv_fuel", [id])], ["Remendar la tela", func(): ask("srv_repair", [id])],
		["Embarcar tripulación", func(): ask("srv_people", [id, "npc", true])], ["Bajar tripulación", func(): ask("srv_people", [id, "npc", false])]]
	if int(conf["tropa"]) > 0:
		var who := "tropa" if c["tipo"] == "asalto" else "pasaje"
		rows.append(["Embarcar " + who, func(): ask("srv_people", [id, "troop", true])])
		rows.append(["Bajar " + who, func(): ask("srv_people", [id, "troop", false])])
	if c["tipo"] == "asalto" and int(c["troop_n"]) > 0:
		for t in world.militia.expedition.targets(c["pos"]).slice(0, 3):
			var tid: String = t["id"]
			rows.append(["Atacar: %s" % t["name"], func(): ask("srv_raid", [id, tid])])
	if c["busy"]:
		rows.append(["Tocar retirada", func(): world.militia.ask("srv_retreat")])
	rows.append(["Cambiar reparto a %s" % next, func(): ask("srv_refit", [id, next])])
	rows.append(["Desmontar el dirigible", func(): ask("srv_pickup", [id])])
	world.boats.open_panel("%s (%s) · gas %d · tela %d %% · tripulación %d/%d · gente %d/%d" % [conf["nombre"], c["tipo"], floori(c["fuel"]),
			roundi(c["tela"]), c["npc_n"], conf["tripulacion"], c["troop_n"], conf["tropa"]],
		func(): return list[id]["cargo"] if list.has(id) else null,
		func(store, i): ask("srv_cargo", [id, store, i]), rows)
