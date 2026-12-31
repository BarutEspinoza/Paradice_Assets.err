# © 2026 Byleem Codex.
class_name Expedition
extends RefCounted
## Tus asaltos (una expedición a la vez, solo en el anfitrión): elegir tropa y destino, viajar con tiempo,
## pelear con world.squads y volver con lo que puedan cargar, como mucho el 20 %. A otros jugadores no se les
## asalta (ni conectados ni desconectados); niños y rendidos quedan fuera de combate para la táctica de grupo.
## Números en data/pueblos.json > "expediciones".

var m: Militia
var state: Dictionary = {}      # {target, by, phase: "ida"|"combate"|"vuelta", t, travel, troop: [fichas], loot}
var raided: Dictionary = {}     # destino -> {day, taken: {objeto: n}}
var defenders: Array = []       # nodos del combate en curso
var fighting: Array = []        # soldados del combate en curso
var squads := [0, 0]            # [mía, suya]
var _reload := false

static func cfg(key: String) -> float:
	return float(VillagePlan.data["expediciones"][key])

func world() -> World:
	return m.world

func clear() -> void:
	state = {}
	raided = {}
	defenders = []
	fighting = []
	squads = [0, 0]
	_reload = false

func load_state(data: Dictionary) -> void:
	state = data.get("state", {}).duplicate(true)
	raided = data.get("raided", {}).duplicate(true)
	_reload = not state.is_empty()

func save_data() -> Dictionary:
	if state.get("phase", "") == "combate":
		state["troop"] = fighting.filter(is_instance_valid).map(_ficha)
	return {"state": state.duplicate(true), "raided": raided.duplicate(true)}

func away() -> int:
	return 0 if state.is_empty() or state["phase"] == "combate" else state["troop"].size()

func has(id: String) -> bool:
	return not state.is_empty() and state["troop"].any(func(f): return f["id"] == id)

func summary() -> Dictionary:
	if state.is_empty():
		return {}
	return {"phase": state["phase"], "name": state["target"]["name"], "t": int(maxf(state["t"], 0.0)),
		"troop": state["troop"].size()}

# ------------------------------------------------------------------ destinos
## Pueblos, fincas y campamentos a tiro, los más cercanos primero.
func targets(from: Vector2) -> Array:
	var w := world()
	var res: Array = []
	if w.wg == null or w.wg.gen < 3:
		return res
	var issue := Gazette.index(w.clock.day(), w.sky.season_days)
	for v in w.villages.near(from, cfg("radio_m")):
		var vid: Vector3i = v["id"]
		res.append({"id": "pueblo:" + str(vid), "kind": "pueblo", "name": v["name"], "pos": Vector2(v["plaza"]) + Vector2(0.5, 0.5),
			"vid": vid, "outlaw": false})
		var out := posmod(hash([w.seed_value, vid, issue]), int(cfg("finca_cada"))) == 0     # la gaceta la marca esta estación
		var away_m: Vector2 = Vector2.from_angle(posmod(hash([w.seed_value, vid]), 360) * PI / 180.0) * (float(v["radius"]) + 50.0)
		res.append({"id": "finca:" + str(vid), "kind": "finca", "name": "Finca de %s" % v["name"], "pos": v["pos"] + away_m,
			"vid": vid, "outlaw": out})
	for s in w.wg.sites_near(from.x, from.y, cfg("radio_m"), WorldMacro.K_CAMP):
		res.append({"id": "campamento:" + str(s["id"]), "kind": "campamento", "name": "Campamento de bandidos",
			"pos": s["pos"], "vid": Vector3i.MAX, "outlaw": true})
	for t in res:
		t["secs"] = int(travel_s(from, t["pos"]))
		t["dist"] = int(from.distance_to(t["pos"]))
	res.sort_custom(func(a, b): return a["dist"] < b["dist"])
	return res

static func travel_s(from: Vector2, to: Vector2) -> float:
	return maxf(cfg("viaje_min_s"), from.distance_to(to) / cfg("velocidad_m_s"))

# ------------------------------------------------------------------ salir
## "" = en marcha; si no, el motivo.
func start(ids: Array, target_id: String, by: String, from: Vector2) -> String:
	var w := world()
	if not state.is_empty():
		return "Ya hay una expedición fuera."
	if target_id.begins_with("jugador:"):
		return "No se asalta a otros jugadores."
	if not w.enemies.rules()["agresivos"]:
		return "En Tranquila nadie toma las armas."
	var found := targets(from).filter(func(t): return t["id"] == target_id)
	if found.is_empty():
		return "Ese destino no está a tiro."
	if raided.get(target_id, {}).get("day", -1) == w.clock.day():
		return "Ya se ha asaltado hoy."
	var troop: Array = []
	for id in ids:
		var n: NPC = w.npcs.list.get(id)
		if n != null and not n in troop and n.ficha.get("milicia", false) and m.trained(n) and n.state != "caido" \
				and n.combat_pos().distance_to(from) <= Militia.cfg("alistar_m"):
			troop.append(n)
	if troop.is_empty():
		return "Elige soldados entrenados que estén aquí."
	var t: Dictionary = found[0]
	var travel := travel_s(from, t["pos"])
	state = {"target": t, "by": by, "phase": "ida", "t": travel, "travel": travel, "home": from, "troop": [], "loot": {}, "spots": {}}
	for n: NPC in troop:
		if n.squad != 0:
			w.squads.disband(n.squad)
		state["troop"].append(_ficha(n))
		state["spots"][n.npc_id] = n.combat_pos()      # donde estaba: allí vuelve
		w.npcs._remove(n)
	w.alarm.suena("marcha_salida")
	w._bc("cl_msg", ["%d soldados salen hacia %s (%d s)." % [troop.size(), t["name"], int(travel)]])
	return ""

func _ficha(n: NPC) -> Dictionary:
	var f: Dictionary = n.ficha.duplicate(true)
	f["x"] = n.st.x
	f["z"] = n.st.z
	return f

## Desde un dirigible de asalto: sale la tropa que lleva a bordo, a su velocidad, y vuelve a bordo con el botín
## en la bodega. El gas de ida y vuelta se gasta al salir; la nave espera anclada.
func start_air(cid: int, target_id: String, by: String) -> String:
	var w := world()
	var c: Dictionary = w.air.craft(cid)
	if not state.is_empty():
		return "Ya hay una expedición fuera."
	if c.is_empty() or not Dirigible.is_ship(c) or c["tipo"] != "asalto":
		return "Hace falta un dirigible de asalto."
	if target_id.begins_with("jugador:"):
		return "No se asalta a otros jugadores."
	if not w.enemies.rules()["agresivos"]:
		return "En Tranquila nadie toma las armas."
	if c["npc"].is_empty() or not c["troop"].any(func(f): return f.get("milicia", false)):
		return "Hacen falta tripulación y soldados a bordo."
	if not Dirigible.reachable(c):
		return "Ancla o amarra antes de desembarcar la expedición."
	var from: Vector2 = c["pos"]
	var found := targets(from).filter(func(t): return t["id"] == target_id)
	if found.is_empty():
		return "Ese destino no está a tiro."
	if raided.get(target_id, {}).get("day", -1) == w.clock.day():
		return "Ya se ha asaltado hoy."
	var t: Dictionary = found[0]
	var conf := Dirigible.cfg(c["kind"], c["tipo"])
	var travel := maxf(cfg("viaje_min_s"), from.distance_to(t["pos"]) / (float(conf["ms"]) * Dirigible.crew_power(c)))
	var gas := travel * 2.0 * (float(conf["gas_mantener_s"]) + float(conf["gas_avanzar_s"]))
	if float(c["fuel"]) < gas:
		return "Falta gas para ir y volver (%d)." % ceili(gas)
	c["fuel"] = float(c["fuel"]) - gas
	var troop: Array = c["troop"].filter(func(f): return f.get("milicia", false))
	c["troop"] = c["troop"].filter(func(f): return not f.get("milicia", false))
	Dirigible.count(c)
	c["busy"] = true
	c["marcha"] = false
	c["goal"] = 0
	state = {"target": t, "by": by, "phase": "ida", "t": travel, "travel": travel, "home": w.militia._home(), "troop": troop,
		"loot": {}, "spots": {}, "air": cid}
	w.alarm.suena("marcha_salida")
	w._bc("cl_msg", ["%d soldados salen en dirigible hacia %s (%d s)." % [troop.size(), t["name"], int(travel)]])
	return ""

## Dar media vuelta (en la ida) o tocar retirada (en combate).
func retreat() -> void:
	if state.is_empty():
		return
	if state["phase"] == "ida":
		state["phase"] = "vuelta"
		state["t"] = float(state["travel"]) - float(state["t"])
	elif state["phase"] == "combate":
		_resolve(false)

# ------------------------------------------------------------------ bucle
func step(dt: float) -> void:
	if state.is_empty() or not m.multiplayer.is_server():
		return
	if _reload:
		_restart()
	if state["phase"] == "combate":
		state["t"] -= dt
		var mine := world().squads.status(squads[0])
		var theirs := world().squads.status(squads[1])
		if theirs.is_empty() or theirs["standing"] == 0:
			_resolve(true)
		elif mine.is_empty() or mine["standing"] == 0 or mine["broken"] or state["t"] <= 0.0:
			_resolve(false)
		return
	state["t"] -= dt
	if state["t"] > 0.0:
		return
	if state["phase"] == "ida":
		_arrive()
	else:
		_home()

## Partida cargada a medio combate: nadie se duplica; la tropa vuelve a estar de camino.
func _restart() -> void:
	_reload = false
	var w := world()
	w.npcs._check_world()
	for id in w.npcs.list.keys():
		var n: NPC = w.npcs.list[id]
		if n.ficha.get("exp", false) or (state["phase"] == "combate" and has(id)):
			w.npcs._remove(n)
	if state["phase"] == "combate":
		state["phase"] = "ida"
		state["t"] = 0.0

## Un sitio donde quepa alguien, lo más cerca posible de `at`.
func _spot(at: Vector2, used: Dictionary) -> Vector2:
	var c := Vector2i(floori(at.x), floori(at.y))
	for r in 24:
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := c + Vector2i(dx, dz)
				if maxi(absi(dx), absi(dz)) == r and not used.has(t) and NpcPath.coste(world(), t) > 0.0:
					used[t] = true
					return Vector2(t) + Vector2(0.5, 0.5)
	return at

func _place(f: Dictionary, at: Vector2) -> NPC:
	var w := world()
	var n := w.npcs.crear(f, at)
	n.ficha.erase("x")
	n.ficha.erase("z")
	if w._has_remote():
		w.npcs.cl_ficha.rpc(w.npcs._ficha_red(n))
		w.npcs.cl_place.rpc(w.npcs._row(n))
	return n

func _arrive() -> void:
	var w := world()
	var t: Dictionary = state["target"]
	var at: Vector2 = t["pos"]
	for now in targets(at):
		if now["id"] == t["id"]:
			t["outlaw"] = now["outlaw"]
	var used := {}
	state["phase"] = "combate"
	state["t"] = cfg("combate_max_s")
	fighting = []
	var i := 0
	for f in state["troop"]:
		fighting.append(_place(f, _spot(at + Vector2(-9.0, i % 5 - 2.0 + 0.0), used)))
		i += 1
	defenders = []
	var count := int(VillagePlan.data["expediciones"]["defensores"][t["kind"]])
	for k in count:
		var spot := _spot(at + Vector2(1.0 + k / 4, k % 4 - 1.5), used)
		if t["kind"] == "campamento":
			defenders.append(w.enemies.spawn(["bandido", "bandido_escudo", "bandido_arquero", "bandido_lanza"][k % 4], spot))
		else:
			defenders.append(_place({"vecino": true, "exp": true, "oficio": "vecino", "rol": "apoyo", "pueblo": "exp",
				"equipo": {"herramienta": {"id": "garrote"}}}, spot))
	if t["kind"] == "finca":       # en una finca también hay niños: nadie los toca
		defenders.append(_place({"vecino": true, "exp": true, "nino": true, "pueblo": "exp"}, _spot(at + Vector2(3.0, 0.0), used)))
	squads[0] = w.squads.form(fighting, "aliados")
	squads[1] = w.squads.form(defenders, "bandidos" if t["kind"] == "campamento" else "defensores")
	w.squads.order(squads[0], "atacar", at)
	w.squads.order(squads[1], "mantener", at)
	if not t["outlaw"] and not state.get("marked", false):      # al recargar no se castiga dos veces
		state["marked"] = true
		w.villages.outlaws.crime(state["by"], t["vid"], t["name"])
	w._bc("cl_msg", ["Tu gente ataca: %s." % t["name"]])

# ------------------------------------------------------------------ fin del combate y botín
func _resolve(win: bool) -> void:
	var w := world()
	var t: Dictionary = state["target"]
	var standing := fighting.filter(func(n): return is_instance_valid(n) and not w.squads.out(n)).size()
	for i in 2:
		w.squads.disband(squads[i])
		squads[i] = 0
	state["troop"] = []
	for n in fighting:
		if not is_instance_valid(n):
			continue
		var f := _ficha(n)
		if f["estado"] in ["caido", "rendido"] or float(f["necesidades"]["salud"]) <= 0.0:
			f["necesidades"]["salud"] = maxf(20.0, float(f["necesidades"]["salud"]))     # se lo traen herido
		f["estado"] = "ocio"
		state["troop"].append(f)
		w.npcs._remove(n)
	for n in defenders:
		if not is_instance_valid(n):
			continue
		if n is Enemy:
			w.enemies.remove(n.id)
		else:
			w.npcs._remove(n)
	fighting = []
	defenders = []
	if win:
		state["loot"] = loot(t, standing * int(NpcDirector.mundo("carga")))
		raided.get_or_add(t["id"], {"taken": {}})["day"] = w.clock.day()
		if t["outlaw"]:
			state["loot"]["moneda"] = int(state["loot"].get("moneda", 0)) + int(Proscritos.cfg("recompensa"))
			w.villages.outlaws.reward(state["by"], t["vid"], t["name"])
	state["phase"] = "vuelta"
	state["t"] = state["travel"]
	w.alarm.suena("celebracion" if win else "cuerno_retirada")
	w._bc("cl_msg", ["%s en %s. Vuelven a casa." % ["Victoria" if win else "Retirada", t["name"]]])

## Como mucho la parte fijada de cada cosa que haya, y no más de `cap` unidades. Lo quitado deja de estar allí.
func loot(t: Dictionary, cap: int) -> Dictionary:
	var w := world()
	var have := {}
	var done: Dictionary = raided.get_or_add(t["id"], {"day": -1, "taken": {}})["taken"]
	if t["kind"] == "pueblo":
		have = w.villages.state_of(t["vid"]).get("stock", {})
	else:
		var base: Dictionary = VillagePlan.data["expediciones"][t["kind"] + "_botin"]
		for id in base:
			have[id] = int(base[id]) - int(done.get(id, 0))
	var items: Array = have.keys()
	items.sort_custom(func(a, b): return Trade.base_price(a) > Trade.base_price(b) if Trade.base_price(a) != Trade.base_price(b) else a < b)
	var res := {}
	for id in items:
		var n := mini(floori(int(have[id]) * cfg("parte") + 0.0001), cap)
		if n <= 0:
			continue
		cap -= n
		res[id] = n
		if t["kind"] == "pueblo":
			have[id] = int(have[id]) - n
		else:
			done[id] = int(done.get(id, 0)) + n
	return res

# ------------------------------------------------------------------ llegada a casa
func _home() -> void:
	var w := world()
	var used := {}
	var home: Vector2 = state["home"]
	var hours := float(state["travel"]) * 2.0 * 24.0 / Clock.DAY_S
	var ship: Dictionary = w.air.craft(state.get("air", -1))
	for f in state["troop"]:
		var need: Dictionary = f["necesidades"]
		need["hambre"] = maxf(20.0, float(need["hambre"]) - hours * float(NpcDirector.data["necesidades"]["hambre_h"]))
		if ship.is_empty():
			_place(f, _spot(state["spots"].get(f["id"], home), used))
		else:
			f["embarcado"] = w.game_time
			ship["troop"].append(f)
	var left: Dictionary = state["loot"].duplicate()
	if not ship.is_empty():        # a la bodega; lo que no quepa, a casa
		for id in left.keys():
			left[id] = Slots.insert(ship["cargo"], 0, ship["cargo"].size(), {"id": id, "n": int(left[id])})
			if int(left[id]) <= 0:
				left.erase(id)
		Dirigible.count(ship)
		ship["busy"] = false
		w.air.share()
	for t in NpcStore.edificios(w, "cofre", home, Militia.cfg("armeria_m")):
		NpcStore.meter(w, t, left)
	for id in left:
		w.spawn_drop(id, int(left[id]), home)
	var got: Array = []
	for id in state["loot"]:
		got.append("%d %s" % [state["loot"][id], Economy.name_of(id).to_lower()])
	w.alarm.suena("expedicion_llega")
	w._bc("cl_msg", ["La expedición ha vuelto" + ("." if got.is_empty() else " con " + ", ".join(got) + ".")])
	state = {}
