# © 2026 Byleem Codex.
class_name Villages
extends Node
## Pueblos (hijo de World, `world.villages`; carril 5-C). Los trazados salen de la semilla en cada equipo; las
## existencias, la reputación, los encargos, los hechos y la gaceta los lleva el anfitrión y solo él los cambia.
## En mundos v1/v2 no hay sitios y por tanto no hay pueblos.

signal view_changed(view: Dictionary)      # cliente: datos del pueblo abierto en pantalla

const NEAR_M := 150.0          # a esta distancia el pueblo «despierta» (existencias, personas)
const MAX_FACTS := 300
const LOOK_AHEAD := 190.0

var world: World
var states: Dictionary = {}    # servidor: id -> estado del pueblo
var rep: Dictionary = {}       # servidor: nombre -> {id: puntos}
var facts: Array = []          # servidor: hechos ocurridos de verdad, {id, day, issue, village, kind, text}
var view: Dictionary = {}      # cliente: lo último recibido
var outlaws := Proscritos.new()  # servidor: quién está marcado en la gaceta
var _next_fact := 1
var _t := 0.0
var _info: Dictionary = {}     # id -> VillagePlan.info
var _peopled: Dictionary = {}  # id -> ya se han pedido sus habitantes
var _counted: Dictionary = {}  # lobos muertos ya apuntados
var _looted: Dictionary = {}   # ruinas cuyo saqueo ya está anotado
var _actors: Dictionary = {}   # clave de casilla -> SpriteActor de una cosa del pueblo
var _decor: Dictionary = {}    # chunk -> [[sprite, casilla, mx, mz]]

func clear() -> void:
	view = {}
	_info.clear()
	_peopled.clear()
	_counted.clear()
	_actors.clear()
	_decor.clear()
	_looted.clear()
	outlaws.wanted.clear()

func load_state(data: Dictionary) -> void:
	var d: Dictionary = data.get("villages", {}).duplicate(true)
	states = d.get("states", {})
	rep = d.get("rep", {})
	facts = d.get("facts", [])
	_next_fact = int(d.get("next", 1))
	outlaws.world = world
	outlaws.wanted = d.get("proscritos", {})

func save_data() -> Dictionary:
	return {"states": states, "rep": rep, "facts": facts, "next": _next_fact,
		"proscritos": outlaws.wanted}.duplicate(true)

# ------------------------------------------------------------------ consultas (todos los equipos)
static func _center(site: Dictionary) -> Vector2i:
	return Vector2i(site["pos"])

## Puntos de interés del pueblo de ese sitio (ver VillagePlan.info).
func info_of(site: Dictionary) -> Dictionary:
	var id: Vector3i = site["id"]
	if not _info.has(id):
		_info[id] = VillagePlan.info(site, _center(site))
		_info[id]["site"] = site
	return _info[id]

## Pueblos cuyo centro está a menos de r metros.
func near(pos: Vector2, r: float) -> Array:
	var res: Array = []
	if world.wg == null or world.wg.gen < 3 or world.wg.plane_of(pos.x, pos.y) != 0:
		return res
	for s in world.wg.sites_near(pos.x, pos.y, r):
		if VillagePlan.is_village(s):
			res.append(info_of(s))
	return res

## El pueblo en cuyo terreno está el punto, o {}: {id, name, kind, pos, radius, plaza, casas, camas, taberna…}.
func of(pos: Vector2) -> Dictionary:
	for v in near(pos, 115.0):
		if pos.distance_to(v["pos"]) <= v["radius"]:
			return v
	return {}

## El pueblo con ese id (se busca también a partir de lo ya guardado), o {}.
func by_id(vid: Vector3i) -> Dictionary:
	if _info.has(vid):
		return _info[vid]
	if states.has(vid):
		return info_of(states[vid]["site"])
	return {}

func resource_of(v: Dictionary) -> String:
	return String(world.wg.kingdom(v["kingdom"]).get("resource", ""))

func winter_at(v: Dictionary) -> bool:
	return world.sky.season_at(v["pos"].x, v["pos"].y) == 3

## Bloque base de un pueblo: no se desmonta (la casa es de otros).
func protects(k: Vector3i) -> bool:
	var t := Vector2i(k.x, k.z)
	return world.building.stamps.blocks(world.chunk_of(t)).has(k) and not of(Vector2(t) + Vector2(0.5, 0.5)).is_empty()

# ------------------------------------------------------------------ estado (anfitrión)
func state_of(vid: Vector3i) -> Dictionary:
	var v := by_id(vid)
	if v.is_empty():
		return {}
	if not states.has(vid):
		states[vid] = {"id": vid, "site": v["site"], "name": v["name"], "kind": v["kind"], "kingdom": v["kingdom"],
			"stock": {}, "sold": {}, "cycle": -1, "quests": [], "quest_day": 0, "gazette": {}, "taken": [], "trade": {},
			"storm_day": -99, "empty": {}}
	_refresh(states[vid], v)
	return states[vid]

func _refresh(st: Dictionary, v: Dictionary) -> void:
	var day := world.clock.day()
	var cycle := (day - 1) / int(Trade.cfg()["repone_dias"])
	var restocked := cycle != int(st["cycle"])
	if restocked:
		Trade.restock(st, world.seed_value, cycle)
		st["empty"] = {}
	world.caravans.season_effects(st, v, restocked)
	if world.sky.state(v["pos"].x, v["pos"].y) == "tormenta":
		st["storm_day"] = day
	if int(st["quest_day"]) != day:
		st["quest_day"] = day
		for q in st["quests"].duplicate():
			if day > int(q["until"]):
				st["quests"].erase(q)
				if q["by"] != "":
					Reputation.add(rep, q["by"], st["id"], Reputation.cfg("encargo_vencido"))
		Quests.refresh(st, _world_state(st, v), world.seed_value)
	var issue := Gazette.index(day, world.sky.season_days)
	if st["gazette"].is_empty() or int(st["gazette"]["issue"]) != issue:
		st["gazette"] = Gazette.edition(st, facts, day, world.sky.season_days,
			world.sky.season_at(v["pos"].x, v["pos"].y), winter_at(v), resource_of(v))

func _world_state(st: Dictionary, v: Dictionary) -> Dictionary:
	var day := world.clock.day()
	var season := world.sky.season_at(v["pos"].x, v["pos"].y)
	var sp: Dictionary = VillagePlan.data["encargos"]["cazar"]
	var wolves := season == 3 and day >= 2
	for id in world.enemies.list:
		var e: Enemy = world.enemies.list[id]
		if e.kind == sp["especie"] and e.state != "dead" and e.combat_pos().distance_to(v["pos"]) <= float(sp["radio_m"]):
			wolves = true
	return {"day": day, "season": season, "wolves": wolves and world.difficulty != "tranquila", "storm": day - int(st["storm_day"]) <= 2,
		"resource": resource_of(v)}

## Anota un hecho ocurrido; la gaceta de la estación siguiente lo contará.
func add_fact(kind: String, vid: Vector3i, text: String) -> Dictionary:
	var day := world.clock.day()
	var f := {"id": _next_fact, "day": day, "issue": Gazette.index(day, world.sky.season_days), "village": vid,
		"kind": kind, "text": text}
	_next_fact += 1
	facts.append(f)
	if facts.size() > MAX_FACTS:
		facts.pop_front()
	return f

func reputation(player_name: String, village_id: Vector3i) -> int:
	return Reputation.get_of(rep, player_name, village_id)

func add_reputation(player_name: String, village_id: Vector3i, d: int) -> int:
	return Reputation.add(rep, player_name, village_id, d)

## Con 75 o más, el pueblo acude a defenderte (lo usará la etapa 6).
func allies(player_name: String, village_id: Vector3i) -> bool:
	return reputation(player_name, village_id) >= Reputation.cfg("aliados")

## Robo, violencia o defensa vistos por otros sistemas (personas, asaltos).
func report(kind: String, player_name: String, village_id: Vector3i) -> void:
	if not multiplayer.is_server() or state_of(village_id).is_empty() or not kind in ["robo", "violencia", "defensa"]:
		return
	add_reputation(player_name, village_id, Reputation.cfg(kind))
	var what: String = {"robo": "robó en %s", "violencia": "atacó a la gente de %s", "defensa": "defendió %s"}[kind]
	add_fact(kind, village_id, "%s %s." % [player_name, what % states[village_id]["name"]])

# ------------------------------------------------------------------ gente en busca de trabajo
func candidates(village: Variant, player_name: String = "") -> Array:
	var village_id := id_of(village)
	var v := by_id(village_id)
	if v.is_empty() or (player_name != "" and outlaws.is_wanted(player_name)):     # a un proscrito no se le trabaja
		return []
	var taken: Array = states.get(village_id, {}).get("taken", [])
	return Candidates.list(v, world.seed_value, world.clock.day(), taken,
		player_name != "" and reputation(player_name, village_id) >= Reputation.cfg("expertos"))

## Al contratar: deja de estar disponible. Devuelve su ficha, o {} si ya no estaba.
func take_candidate(village_id: Vector3i, candidate_id: String, player_name: String = "") -> Dictionary:
	if not multiplayer.is_server():
		return {}
	for c in candidates(village_id, player_name):
		if c["id"] == candidate_id:
			state_of(village_id)["taken"].append(candidate_id)
			add_fact("contrato", village_id, "%s se marchó a trabajar%s." % [c["nombre"],
				"" if player_name == "" else " para " + player_name])
			return c
	return {}

# ------------------------------------------------------------------ bucle del anfitrión
func tick(dt: float) -> void:
	_watch_wolves()
	_t += dt
	if _t < 1.0 or world.players_root == null:
		return
	_t = 0.0
	for p in world.players_root.get_children():
		for v in near(Vector2(p.px, p.pz), NEAR_M):
			state_of(v["id"])
			_people(v["id"])
	for id in states:
		_refresh(states[id], by_id(id))
	_watch_ruins()
	outlaws.tick()

func _people(vid: Vector3i) -> void:
	var npcs: Variant = world.get("npcs")
	if _peopled.has(vid) or npcs == null or not npcs.has_method("residents"):
		return
	_peopled[vid] = true
	# una persona por casa: duerme en la primera cama (o en el centro si no hay)
	var homes: Array = []
	for h in by_id(vid).get("casas", []):
		homes.append(h["camas"][0] if not h["camas"].is_empty() else h["centro"])
	npcs.residents(vid, homes)

## La gente guarda el pueblo como texto: se busca entre los visitados.
func id_of(village: Variant) -> Vector3i:
	if village is Vector3i:
		return village
	for k in states:
		if str(k) == String(village):
			return k
	return Vector3i.MAX

## Aviso de que alguien de la lista ha sido contratado.
func hired(village: Variant, ficha: Dictionary, player_name: String = "") -> void:
	take_candidate(id_of(village), String(ficha.get("id", "")), player_name)

## Los lobos cazados cuentan para quien tenga el encargo y esté cerca de la presa.
func _watch_wolves() -> void:
	var sp: Dictionary = VillagePlan.data["encargos"]["cazar"]
	for id in world.enemies.list:
		var e: Enemy = world.enemies.list[id]
		if e.state != "dead" or e.kind != sp["especie"] or _counted.get(id) == e:
			continue
		_counted[id] = e
		for vid in states:
			var v := by_id(vid)
			if e.combat_pos().distance_to(v["pos"]) > float(sp["radio_m"]):
				continue
			for q in states[vid]["quests"]:
				if q["type"] != "cazar" or q["by"] == "" or int(q["kills"]) >= int(q["n"]):
					continue
				var peer := _peer_of(q["by"])
				var pp: Variant = world._player_pos(peer)
				if pp != null and pp.distance_to(e.combat_pos()) <= float(sp["cerca_jugador_m"]):
					q["kills"] = int(q["kills"]) + 1
					world._to(peer, "cl_msg", ["Lobos cazados: %d de %d." % [q["kills"], q["n"]]])

func _watch_ruins() -> void:
	for id in world.ruins.states:
		if _looted.has(id) or not world.ruins.states[id]["looted"]:
			continue
		_looted[id] = true
		if facts.any(func(f): return f["kind"] == "ruina" and f.get("ruin") == id):
			continue
		# lo cuenta el pueblo conocido más cercano
		var best := Vector3i.ZERO
		var bd := 3000.0
		for vid in states:
			var v := by_id(vid)
			for e in world.wg.sites_near(v["pos"].x, v["pos"].y, bd):
				if e["id"] == id and v["pos"].distance_to(e["pos"]) < bd:
					bd = v["pos"].distance_to(e["pos"])
					best = vid
		if best != Vector3i.ZERO:
			add_fact("ruina", best, "Alguien abrió el cofre de unas ruinas cercanas.")["ruin"] = id

func _peer_of(pname: String) -> int:
	for id in world.names:
		if world.names[id] == pname:
			return id
	return 0

# ------------------------------------------------------------------ peticiones (cliente -> anfitrión)
func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

## Comprueba que el jugador vive y está junto a ese punto del pueblo. {} = no (ya se le ha dicho por qué).
func _at(vid: Vector3i, spots: Array) -> Dictionary:
	var id := world._sender()
	var p: Node = world.players_root.get_node_or_null(str(id)) if world.players_root != null else null
	if p == null or p.hp <= 0.0 or not world.names.has(id):
		return {}
	var v := by_id(vid)
	if v.is_empty():
		var found := near(Vector2(p.px, p.pz), NEAR_M).filter(func(x): return x["id"] == vid)
		if found.is_empty():
			return {}
		v = found[0]
	var reach := float(Trade.cfg()["alcance_m"])
	var ok := false
	for key in spots:
		for t in (v[key] if v[key] is Array else [v[key]]):
			ok = ok or Vector2(p.px - t.x - 0.5, p.pz - t.y - 0.5).length() <= reach
	if not ok:
		world._to(id, "cl_msg", ["Demasiado lejos."])
		return {}
	return {"peer": id, "name": world.names[id], "v": v, "st": state_of(vid)}

## La gaceta propia (tablón construido): deja leer la del pueblo sin estar en él.
func _by_board(vid: Vector3i) -> bool:
	var id := world._sender()
	var pp: Variant = world._player_pos(id)
	if pp == null:
		return false
	var base := Vector2i(floori(pp.x), floori(pp.y))
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			if world.get_bld(base + Vector2i(dx, dz)).get("type", "") == "gaceta":
				return not state_of(vid).is_empty()
	return false

@rpc("any_peer", "call_remote", "reliable")
func srv_view(vid: Vector3i) -> void:
	if not world.guard.admit(false):
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if _by_board(vid):
		_send(id, vid, ["gaceta"])
		return
	var w := _at(vid, ["puestos", "gaceta", "cartografo"])
	if not w.is_empty():
		_send(id, vid)

@rpc("any_peer", "call_remote", "reliable")
func srv_buy(vid: Vector3i, item: String, n: int) -> void:
	if not world.guard.admit():
		return
	_trade(vid, item, n, true)

@rpc("any_peer", "call_remote", "reliable")
func srv_sell(vid: Vector3i, item: String, n: int) -> void:
	if not world.guard.admit():
		return
	_trade(vid, item, n, false)

func _trade(vid: Vector3i, item: String, n: int, buying: bool) -> void:
	if not multiplayer.is_server() or n <= 0 or n > 999:
		return
	var w := _at(vid, ["puestos"])
	if w.is_empty():
		return
	var id: int = w["peer"]
	var v: Dictionary = w["v"]
	var st: Dictionary = w["st"]
	var r := reputation(w["name"], vid)
	if r <= int(Trade.cfg()["rep_sin_trato"]):
		world._to(id, "cl_msg", ["En %s no quieren tratar contigo." % v["name"]])
		return
	if not world.inv.has(id):
		return
	var inv := Inv.norm(world.inv[id])
	st["recargo"] = outlaws.surcharge(w["name"])
	var res: Dictionary = Trade.buy(st, inv, item, n, winter_at(v), resource_of(v), r) if buying \
		else Trade.sell(st, inv, item, n, winter_at(v), resource_of(v), r)
	st.erase("recargo")
	if res.has("why"):
		world._to(id, "cl_msg", [res["why"]])
		_send(id, vid)
		return
	n = int(res.get("n", n))
	var total: int = res["total"]
	world.send_inv(id)
	world._to(id, "cl_msg", ["%s %d %s por %d monedas." % ["Compras" if buying else "Vendes", n, Economy.name_of(item).to_lower(), total]])
	_traded(st, w["name"], vid, total)
	if total >= Reputation.cfg("por_monedas"):
		add_fact("comercio", vid, "%s %s %d de %s en el mercado." % [w["name"], "compró" if buying else "vendió", n, Economy.name_of(item).to_lower()])
	if buying and int(st["stock"].get(item, 0)) == 0 and not st["empty"].has(item):
		st["empty"][item] = true
		add_fact("escasez", vid, "Se agotó %s en el mercado." % Economy.name_of(item).to_lower())
	_send(id, vid)

## Comerciar da reputación poco a poco: un punto cada tantas monedas, con tope por día.
func _traded(st: Dictionary, pname: String, vid: Vector3i, coins: int) -> void:
	var day := world.clock.day()
	var t: Array = st["trade"].get(pname, [day, 0, 0])     # [día, monedas sueltas, puntos dados hoy]
	if t[0] != day:
		t = [day, t[1], 0]
	t[1] += coins
	var per := Reputation.cfg("por_monedas")
	var gain := mini(int(t[1]) / per, Reputation.cfg("max_comercio_dia") - int(t[2]))
	t[1] = int(t[1]) % per
	if gain > 0:
		t[2] += gain
		add_reputation(pname, vid, gain)
	st["trade"][pname] = t

@rpc("any_peer", "call_remote", "reliable")
func srv_accept(vid: Vector3i, qid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var w := _at(vid, ["gaceta"])
	if w.is_empty():
		return
	var q := Quests.find(w["st"], qid)
	if outlaws.is_wanted(w["name"]):
		world._to(w["peer"], "cl_msg", ["Nadie firma contratos con un proscrito."])
	elif q.is_empty() or q["by"] != "":
		world._to(w["peer"], "cl_msg", ["Ese encargo ya no está libre."])
	else:
		q["by"] = w["name"]
		world._to(w["peer"], "cl_msg", ["Encargo aceptado: %s." % Quests.text(q)])
	_send(w["peer"], vid)

@rpc("any_peer", "call_remote", "reliable")
func srv_finish(vid: Vector3i, qid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var w := _at(vid, ["gaceta"])
	if w.is_empty():
		return
	var id: int = w["peer"]
	var st: Dictionary = w["st"]
	var q := Quests.find(st, qid)
	if q.is_empty() or q["by"] != w["name"] or not world.inv.has(id):
		return
	if q.has("caravan"):          # escolta y rescate los resuelve world.caravans al cumplirse
		world._to(id, "cl_msg", ["Se paga al terminar el viaje."])
		return
	var copy := Inv.norm(world.inv[id]).duplicate(true)
	if q["type"] == "cazar":
		if int(q["kills"]) < int(q["n"]):
			world._to(id, "cl_msg", ["Aún faltan lobos."])
			return
	elif not Inv.has(copy, {q["item"]: q["n"]}):
		world._to(id, "cl_msg", ["Aún no llevas %d %s." % [q["n"], Economy.name_of(q["item"]).to_lower()]])
		return
	else:
		Inv.remove(copy, {q["item"]: q["n"]})
	if Inv.add(copy, Trade.COIN, int(q["reward"])) > 0:
		world._to(id, "cl_msg", ["No te caben las monedas."])
		return
	st["quests"].erase(q)          # antes de pagar: no se cobra dos veces
	world.inv[id] = copy
	if q["item"] != "":
		st["stock"][q["item"]] = int(st["stock"].get(q["item"], 0)) + int(q["n"])
	world.send_inv(id)
	add_reputation(w["name"], vid, int(q["rep"]))
	var did: String = "cazó los lobos que rondaban" if q["type"] == "cazar" else "trajo %d de %s" % [q["n"], Economy.name_of(q["item"]).to_lower()]
	add_fact("encargo", vid, "%s %s." % [w["name"], did])
	world._to(id, "cl_msg", ["Encargo cumplido: +%d monedas." % q["reward"]])
	_send(id, vid)

## El cartógrafo vende el mapa de los alrededores: descubre las celdas y marca pueblos y ruinas.
@rpc("any_peer", "call_remote", "reliable")
func srv_map(vid: Vector3i) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var w := _at(vid, ["cartografo"])
	if w.is_empty():
		return
	var id: int = w["peer"]
	var v: Dictionary = w["v"]
	var price := int(VillagePlan.data["cartografo"]["precio"])
	var inv := Inv.norm(world.inv.get(id, {}))
	if Inv.count(inv, Trade.COIN) < price:
		world._to(id, "cl_msg", ["El mapa cuesta %d monedas." % price])
		return
	world.take(id, {Trade.COIN: price})
	var radius := float(VillagePlan.data["cartografo"]["radio_m"])
	var e := world.mapa.entry(w["name"])
	var c := Mapa.cell_of(world.wg, v["pos"].x, v["pos"].y)
	var cells := ceili(radius / Mapa.CELL)
	for dz in range(-cells, cells + 1):
		for dx in range(-cells, cells + 1):
			if Vector2(dx, dz).length() * Mapa.CELL <= radius:
				Mapa.discover(e, c + Vector3i(0, dx, dz))
	for s in world.wg.sites_near(v["pos"].x, v["pos"].y, radius):
		var kind: int = -1
		if VillagePlan.is_village(s):
			kind = 1       # refugio
		elif SiteStamps.is_ruin(s):
			kind = 2       # recurso
		if kind >= 0 and Mapa.mark_at(e, int(s["plane"]), s["pos"].x, s["pos"].y, 1.0) < 0:
			Mapa.add_mark(e, int(s["plane"]), s["pos"].x, s["pos"].y, kind)
	if id != multiplayer.get_unique_id():
		world.mapa.cl_map.rpc_id(id, e)
	add_fact("mapa", vid, "%s compró un mapa al cartógrafo." % w["name"])
	world._to(id, "cl_msg", ["El cartógrafo te dibuja los alrededores."])
	_send(id, vid)

# ------------------------------------------------------------------ respuesta
## Todo lo que la pantalla enseña, con los precios ya calculados para ese jugador.
func view_for(pname: String, vid: Vector3i) -> Dictionary:
	var v := by_id(vid)
	var st := state_of(vid)
	var r := reputation(pname, vid)
	var winter := winter_at(v)
	var res := resource_of(v)
	var goods := {}
	st["recargo"] = outlaws.surcharge(pname)
	for item in VillagePlan.data["precios"]:
		goods[item] = [Trade.buy_price(st, item, winter, res, r), Trade.sell_price(st, item, winter, res, r), int(st["stock"].get(item, 0))]
	st.erase("recargo")
	var gazette: Dictionary = st["gazette"].duplicate(true)
	gazette["lines"] = outlaws.lines() + world.factions.lines() + world.caravans.lines(vid) + gazette["lines"]
	return {"id": vid, "name": v["name"], "kind": v["kind"], "rep": r, "rank": Reputation.rank(r), "goods": goods,
		"quests": st["quests"].duplicate(true), "gazette": gazette, "me": pname,
		"map_price": int(VillagePlan.data["cartografo"]["precio"])}

func _send(peer: int, vid: Vector3i, only: Array = []) -> void:
	var data := view_for(world.names.get(peer, "?"), vid)
	if not only.is_empty():
		data["goods"] = {}
		data["quests"] = []
	world._to_node(self, peer, "cl_view", [data])

@rpc("authority", "call_remote", "reliable")
func cl_view(data: Dictionary) -> void:
	view = data
	view_changed.emit(data)

# ------------------------------------------------------------------ cosas a la vista y colisión
## Lo que puede usar el jugador local aquí: {"id", "tab"} o {}.
func target(pos: Vector2) -> Dictionary:
	var v := of(pos)
	if v.is_empty():
		return {}
	var best := {}
	var bd := 2.6
	for e in [["comprar", v["puestos"]], ["gaceta", [v["gaceta"]]], ["mapa", [v["cartografo"]]]]:
		for t in e[1]:
			var d := Vector2(pos.x - t.x - 0.5, pos.y - t.y - 0.5).length()
			if d < bd:
				bd = d
				best = {"id": v["id"], "tab": e[0]}
	return best

func prompt(pos: Vector2) -> String:
	var t := target(pos)
	if t.is_empty():
		return ""
	var what: String = {"comprar": "Comerciar", "gaceta": "Leer la gaceta", "mapa": "Ver al cartógrafo"}[t["tab"]]
	return "%s %s (%s)" % [InputHints.tag("F", "X"), what, by_id(t["id"])["name"]]

## El pueblo del que informa un tablón propio colocado en `pos` (el más cercano a menos de 2 km), o {}.
func nearest(pos: Vector2, r: float = 2000.0) -> Dictionary:
	var list := near(pos, r)
	list.sort_custom(func(a, b): return pos.distance_to(a["pos"]) < pos.distance_to(b["pos"]))
	return {} if list.is_empty() else list[0]

func _cells(cc: Vector2i) -> Array:
	if not _decor.has(cc):
		var res: Array = []
		for e in world.building.site_stamps().sites(cc):
			if VillagePlan.is_village(e[0]):
				for d in VillagePlan.decor(e[0], _center(e[0])):
					if world.chunk_of(d[1]) == cc:
						res.append(d)
		_decor[cc] = res
	return _decor[cc]

func on_chunk(cc: Vector2i, entry: Dictionary) -> void:
	for d in _cells(cc):
		if not world.pack.sprites.has(d[0]):
			continue
		var t: Vector2i = d[1]
		var a: SpriteActor = world._new_actor(d[0], entry["node"])
		a.position = Vector3(t.x - cc.x * World.CS + 0.5, world.building.base_y(t), t.y - cc.y * World.CS + 0.5)
		_actors[Vector3i(t.x, hash(d[0]), t.y)] = a

func solids(x: float, z: float) -> Array:
	var res: Array = []
	var cc := world.chunk_of(Vector2i(floori(x), floori(z)))
	for d in _cells(cc):
		var t: Vector2i = d[1]
		if float(d[2]) > 0.0 and absf(t.x + 0.5 - x) < 3.0 and absf(t.y + 0.5 - z) < 3.0:
			res.append([t.x + 0.5, t.y + 0.5, d[2], d[3], 0.0])
	return res

func _process(delta: float) -> void:
	for k in _actors.keys():
		if not is_instance_valid(_actors[k]):
			_actors.erase(k)
		else:
			_actors[k].update(delta, world.cam_yaw)
