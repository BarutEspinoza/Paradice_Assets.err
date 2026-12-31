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
var _net_t := 0.0
var _nodes: Dictionary = {}    # id -> Sprite3D
var _town: Sprite3D
var _town_t := 0.0
var _masts: Variant = null
var _was_up := false
var _was_down := false
var _was_jump := false

func _ready() -> void:
	view = VistaAerea.new()
	view.name = "View"
	view.world = world
	add_child(view)
	world.buildings_changed.connect(func(): _masts = null)
	world.pack.sprites["eco_mastil"] = Mastil.info()

static func is_craft_item(item: String) -> bool:
	return data["globos"].has(item)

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

func moored(id: int) -> bool:
	return list.has(id) and list[id]["moored"]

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
		Globo.step(self, c, int(c["n"]), dt)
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
	var cfg: Dictionary = data["globos"][kind]
	var cargo: Array = []
	cargo.resize(int(cfg["huecos"]) + int(cfg["cofres"]) * Slots.BOX_SIZE)
	var id := _next
	_next += 1
	var dt := float(data["paso_s"])
	list[id] = {"id": id, "kind": kind, "pos": pos, "h": 0.0, "alt": 0, "goal": 0, "vel": Vector2.ZERO, "vh": 0.0,
		"fuel": 0.0, "tela": 100.0, "lastre": int(data["lastre"]), "cargo": cargo, "aboard": [], "crew": [],
		"moored": false, "at": world.game_time, "n": floori(world.game_time / dt)}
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
		cl_crafts.rpc(list)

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
		if who in c["crew"] and craft_of(peer) == -1 and c["aboard"].size() < int(data["globos"][c["kind"]]["personas"]):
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
	return float(list[id]["h"]) <= 0.0 and Vector2(p.px, p.pz).distance_to(list[id]["pos"]) <= float(data["embarque_m"]) + 0.6

func nearest(at: Vector2, r: float) -> int:
	var best := -1
	for id in list:
		var d := at.distance_to(list[id]["pos"])
		if d <= r and float(list[id]["h"]) <= 0.0:
			r = d
			best = id
	return best

## Montar el globo que se lleva en la mano, delante y en tierra firme.
@rpc("any_peer", "call_remote", "reliable")
func srv_deploy() -> void:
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
				msg(id, "Has montado: %s. Cárgalo con carbón." % data["globos"][kind]["nombre"].to_lower())
				return
	msg(id, "Busca un claro para montar el globo.")

@rpc("any_peer", "call_remote", "reliable")
func srv_board(cid: int) -> void:
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if craft_of(id) != -1 or world.boats.boat_of(id) != 0 or world.mounts.horse_of(id) != 0 or not _near(id, cid):
		return
	var c: Dictionary = list[cid]
	if c["aboard"].size() >= int(data["globos"][c["kind"]]["personas"]):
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
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var cid := craft_of(id)
	if cid == -1:
		return
	var c: Dictionary = list[cid]
	if float(c["h"]) > 0.0:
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
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var cid := craft_of(id)
	if cid == -1:
		return
	var c: Dictionary = list[cid]
	var want := clampi(level, 0, 3)
	if want > int(c["goal"]) and float(c["fuel"]) <= 0.0:
		msg(id, "No queda carbón en el quemador.")
		return
	if want > 1 and float(c["tela"]) < float(data["tela_minima_para_subir"]):
		msg(id, "Con la tela tan rota no se puede subir más.")
	c["goal"] = want
	share()

## Soltar un saco de lastre: sube una altura de golpe, sin carbón.
@rpc("any_peer", "call_remote", "reliable")
func srv_ballast() -> void:
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var cid := craft_of(id)
	if cid == -1:
		return
	var c: Dictionary = list[cid]
	if int(c["lastre"]) <= 0 or float(c["h"]) <= 0.0:
		msg(id, "No hay lastre que soltar." if int(c["lastre"]) <= 0 else "El lastre se suelta en el aire.")
		return
	c["lastre"] = int(c["lastre"]) - 1
	c["h"] = minf(3.0, float(c["h"]) + 1.0)
	c["alt"] = Globo.level_of(c["h"])
	c["goal"] = mini(3, maxi(int(c["goal"]), c["alt"]))
	share()
	tell(c, "Lastre fuera: quedan %d sacos." % c["lastre"])

@rpc("any_peer", "call_remote", "reliable")
func srv_fuel(cid: int) -> void:
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if not _near(id, cid):
		return
	var c: Dictionary = list[cid]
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
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if not _near(id, cid):
		return
	var c: Dictionary = list[cid]
	var why := ""
	if not c["aboard"].is_empty() or float(c["h"]) > 0.0:
		why = "Hay alguien a bordo."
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
	if floori(c["fuel"]) > 0:
		world.give(id, "carbon", floori(c["fuel"]))

# ------------------------------------------------------------------ servidor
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
	if dirty:
		share()
	_net_t += _dt
	if _net_t >= NET_S and not list.is_empty():
		_net_t = 0.0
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
		if up and not _was_up:
			ask("srv_goal", [mini(3, int(c["goal"]) + 1)])
		if down and not _was_down:
			ask("srv_goal", [maxi(0, int(c["goal"]) - 1)])
		if jump and not _was_jump and float(c["h"]) > 0.0:
			ask("srv_ballast")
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
		if not _nodes.has(id):
			var n := Sprite3D.new()
			n.texture = Globo.art(list[id]["kind"])
			n.pixel_size = 1.0 / 16.0
			n.offset = Vector2(0, n.texture.get_height() / 2.0)
			n.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			n.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			n.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			n.shaded = false
			_nodes[id] = n
			world.add_child(n)
		var s := shown(list[id])
		var at: Vector2 = s[0]
		# un poco por delante de sus pasajeros para que la cesta les tape las piernas
		var front := Vector2(sin(world.cam_yaw), cos(world.cam_yaw)) * 0.3
		_nodes[id].position = Vector3(at.x + front.x - world.origin_x, world.wg.ground_h(at.x, at.y) + float(s[1]) * float(data["metros_por_altura"]), at.y + front.y - world.origin_z)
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
		ask("srv_goal" if float(list[mine]["h"]) > 0.0 else "srv_leave", [0] if float(list[mine]["h"]) > 0.0 else [])
		return true
	if is_craft_item(item):
		ask("srv_deploy")
		return true
	var id := nearest(Vector2(p.px, p.pz), float(data["embarque_m"]))
	if id == -1 or not p.ride.is_empty():
		return false
	if item == "carbon":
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
	if mine != -1:
		var c: Dictionary = list[mine]
		var keys := "%s subir · %s bajar" % [InputHints.tag("W", "Stick arriba"), InputHints.tag("S", "Stick abajo")]
		if float(c["h"]) > 0.0:
			return "%s · %s tomar tierra · %s lastre · %s quemador y carga" % [keys, f, InputHints.tag("Espacio", "A"), u]
		return "%s bajar del globo · %s subir · %s quemador y carga" % [f, InputHints.tag("W", "Stick arriba"), u]
	if is_craft_item(item):
		return "%s montar el globo" % f
	var id := nearest(Vector2(p.px, p.pz), float(data["embarque_m"]))
	if id == -1 or not p.ride.is_empty():
		return ""
	var verb := "echar carbón" if item == "carbon" else ("remendar la tela" if item == "tela_encerada" else "subir al globo")
	return "%s %s · %s quemador y carga" % [f, verb, u]

func open_cargo(p: Player) -> bool:
	var id := craft_of(p.peer_id)
	if id == -1:
		id = nearest(Vector2(p.px, p.pz), float(data["embarque_m"]))
	if id == -1:
		return false
	var c: Dictionary = list[id]
	world.boats.open_panel("%s · carbón %d · tela %d %% · lastre %d" % [data["globos"][c["kind"]]["nombre"], floori(c["fuel"]), roundi(c["tela"]), c["lastre"]],
		func(): return list[id]["cargo"] if list.has(id) else null,
		func(store, i): ask("srv_cargo", [id, store, i]),
		[["Echar carbón (%d)" % int(data["carbon_por_vez"]), func(): ask("srv_fuel", [id])], ["Remendar la tela", func(): ask("srv_repair", [id])],
			["Soltar lastre", func(): ask("srv_ballast")], ["Desmontar el globo", func(): ask("srv_pickup", [id])]])
	return true
