# © 2026 Byleem Codex.
class_name Factions
extends Node
## world.factions (etapa 7, carril 7-A/B): Rastrojeros, Gente del río y Grises. El anfitrión lleva el estado; los
## clientes reciben una copia y contestan lo mismo. Lejos de los jugadores todo es un resumen por día, sin nodos;
## de cerca solo hay su fogata, el trato y, si te odian, una emboscada. Números en data/facciones.json.

const SIDE := "bandidos"

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/facciones.json"))

var world: World
var frozen := false                # pruebas: se avanza a mano con tick_day()

# guardado
var groups: Dictionary = {}        # id -> {pos, stock, got, spent, land, grown, people, level, hunger, fire}
var memory := FactionMemory.new()
var politics := FactionPolitics.new()
var rivals := FactionRivals.new()
var news: Array = []               # {day, t}
var towns: Array = []              # pueblos con los que tratan: {id, name, pos}
var vassals: Dictionary = {}       # id de pueblo (texto) -> {name, owner}
var tribute: Dictionary = {}       # jugador -> {objeto: n}
var last_day := -1
var ambushed: Dictionary = {}      # "jugador|facción" -> día

# cliente
var view_ranks: Dictionary = {}
var marks: Dictionary = {}         # id de enemigo -> apodo (en los dos)

var tracked: Dictionary = {}       # id de enemigo -> {node, faction, player, kind, downed, hits, state, t}
var _downed: Dictionary = {}       # peer -> ya contado
var _t := 0.0
var _slow := 0.0
var _dirty := true
var view: FactionView
var view_troops: Dictionary = {}   # cliente: id de enemigo -> facción

func _ready() -> void:
	view = FactionView.new()
	view.owner_node = self
	add_child(view)

## Atacantes suyos a la vista (para su banderín): id de enemigo -> facción.
func troops() -> Dictionary:
	if not multiplayer.is_server():
		return view_troops
	var res := {}
	for id in tracked:
		res[id] = tracked[id]["faction"]
	return res

## Sonido de un aviso: a todos, o solo al jugador `player` si se dice (lo toca world.alarm en cada equipo).
func _sound(id: String, player: String = "", pos: Variant = null) -> void:
	if player == "":
		world._bc_node(world.alarm, "cl_sonido", [id, pos])
		return
	for peer in world.names:
		if world.names[peer] == player:
			world._to_node(world.alarm, peer, "cl_sonido", [id, pos])

static func cfg(k: String) -> Dictionary:
	return data[k]

static func def_of(id: String) -> Dictionary:
	return data["facciones"][id]

static func title(id: String) -> String:
	return String(def_of(id)["nombre"]) if data["facciones"].has(id) else id

func clear() -> void:
	groups = {}
	memory.clear()
	politics.clear()
	rivals.clear()
	news = []
	towns = []
	vassals = {}
	tribute = {}
	ambushed = {}
	view_ranks = {}
	last_day = -1
	tracked = {}
	marks = {}
	_downed = {}
	_dirty = true
	view_troops = {}
	if view != null:
		view.clear()

# ------------------------------------------------------------------ guardado y red
func save_data() -> Dictionary:
	return {"groups": groups, "att": memory.att, "mem": memory.mem, "today": memory.today, "score": politics.score,
		"state": politics.state, "rivals": rivals.list, "news": news, "towns": towns, "vassals": vassals,
		"tribute": tribute, "last_day": last_day, "ambushed": ambushed}.duplicate(true)

## Partidas sin facciones: empiezan de cero el día en que se cargan.
func load_state(d: Dictionary) -> void:
	clear()
	d = d.duplicate(true)
	groups = d.get("groups", {})
	memory.att = d.get("att", {})
	memory.mem = d.get("mem", {})
	memory.today = d.get("today", {})
	politics.score = d.get("score", {})
	politics.state = d.get("state", {})
	rivals.list = d.get("rivals", [])
	news = d.get("news", [])
	towns = d.get("towns", [])
	vassals = d.get("vassals", {})
	tribute = d.get("tribute", {})
	last_day = int(d.get("last_day", -1))
	ambushed = d.get("ambushed", {})

func _snapshot() -> Dictionary:
	var ranks := {}
	for id in world.names:
		ranks[world.names[id]] = rank(world.names[id])
	return {"groups": groups, "att": memory.att, "state": politics.state, "news": news, "towns": towns,
		"vassals": vassals, "tribute": tribute, "ranks": ranks, "marks": marks, "troops": troops()}.duplicate(true)

func publish() -> void:
	_dirty = false
	if world._has_remote():
		cl_state.rpc(_snapshot())

func join(peer: int) -> void:
	ensure()
	if peer != multiplayer.get_unique_id():
		cl_state.rpc_id(peer, _snapshot())

@rpc("authority", "call_remote", "reliable")
func cl_state(d: Dictionary) -> void:
	groups = d["groups"]
	memory.att = d["att"]
	politics.state = d["state"]
	news = d["news"]
	towns = d["towns"]
	vassals = d["vassals"]
	tribute = d["tribute"]
	view_ranks = d["ranks"]
	marks = d["marks"]
	view_troops = d["troops"]
	for id in marks:
		_label(id)

# ------------------------------------------------------------------ montaje
## Crea lo que falte: campamentos (de la semilla), despensas vacías, relaciones de partida y pueblos vecinos.
func ensure() -> void:
	if world.wg == null or not multiplayer.is_server():
		return
	var fresh := groups.is_empty()
	var i := 0
	for id in data["facciones"]:
		if not groups.has(id):
			var d := def_of(id)
			groups[id] = {"pos": _site(i, d.get("agua", false)), "stock": {}, "got": {}, "spent": {}, "land": d["tierra"].duplicate(),
				"grown": {}, "people": int(d["gente"]), "level": 0, "hunger": 0, "fire": false, "goal": ""}
			_dirty = true
		i += 1
	if not fresh:
		return
	for k in data["relaciones"]:
		politics.score[k] = float(data["relaciones"][k])
	var c := cfg("politica")
	for s in world.wg.sites_near(0.0, 0.0, float(c["pueblos_m"])):
		if VillagePlan.is_village(s) and towns.size() < int(c["pueblos_max"]):
			var v := world.villages.info_of(s)
			towns.append({"id": str(v["id"]), "name": v["name"], "pos": v["pos"], "stock": v["id"]})

func _site(i: int, water: bool) -> Vector2:
	var wg := world.wg
	var r: Array = cfg("campamento")["radio_m"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.seed_value, "campamento", i])
	var base := rng.randf() * TAU
	var fallback := Vector2.from_angle(base + i * TAU / 3.0) * float(r[0])
	for n in 240:
		var a := base + i * TAU / 3.0 + rng.randf_range(-1.0, 1.0)
		var p := Vector2.from_angle(a) * rng.randf_range(float(r[0]), float(r[1]))
		var t := Vector2i(floori(p.x), floori(p.y))
		if wg.outside(p.x, p.y):
			continue
		var lv := wg.level(t.x, t.y)
		if lv >= 1000 or wg.is_water_tile(t.x, t.y, lv):
			continue
		if water and n < 180:
			var near := false
			for u: Vector2i in [Vector2i(6, 0), Vector2i(-6, 0), Vector2i(0, 6), Vector2i(0, -6)]:
				var q: Vector2i = t + u
				near = near or wg.is_water_tile(q.x, q.y, wg.level(q.x, q.y))
			if not near:
				continue
		return Vector2(t.x + 0.5, t.y + 0.5)
	return fallback

# ------------------------------------------------------------------ interfaz (contrato)
func list() -> Array:
	return data["facciones"].keys()

func _who(player: Variant) -> String:
	return String(world.names.get(player, "?")) if player is int else String(player)

func attitude(id: String, player: Variant) -> int:
	return memory.attitude(id, _who(player))

## Cambia la actitud; lo que haces con una pesa en sus aliadas y enemigas.
func change(id: String, player: Variant, delta: int, why: String = "") -> void:
	if not data["facciones"].has(id) or delta == 0:
		return
	var p := _who(player)
	var before := memory.attitude(id, p)
	memory.add(id, p, delta)
	for other in data["facciones"]:
		if other != id:
			var rel := politics.relation(id, other)
			if data["contagio"].has(rel):
				memory.add(other, p, int(delta * float(data["contagio"][rel])))
	_dirty = true
	var now := memory.attitude(id, p)
	var th := cfg("umbrales")
	if before >= int(th["emboscada"]) and now < int(th["emboscada"]):
		_tell(p, "%s te tienen por enemigo%s." % [title(id), "" if why == "" else " (%s)" % why])
		_sound("cuerno_" + id, p)
	elif before <= int(th["trato"]) and now > int(th["trato"]):
		_tell(p, "%s ya tratan contigo." % title(id))
		_sound("silbido_" + id, p)

## Un acto de la tabla, con su tope diario.
func act(id: String, player: Variant, what: String, times: int = 1) -> void:
	var p := _who(player)
	var d := int(data["actos"].get(what, 0)) * times
	d = memory.capped(id, p, what, d, int(data["topes_dia"].get(what, 0)), world.clock.day())
	change(id, p, d, what.replace("_", " "))

## "alianza" | "paz" | "guerra", entre facciones o con un pueblo (su id, como texto o Vector3i).
func relation(a: Variant, b: Variant) -> String:
	return politics.relation(str(a), str(b))

func camps() -> Array:
	var res: Array = []
	for id in groups:
		res.append({"faction": id, "pos": groups[id]["pos"], "stock": groups[id]["stock"], "people": groups[id]["people"]})
	return res

func _tell(player: String, text: String) -> void:
	for id in world.names:
		if world.names[id] == player:
			world._to(id, "cl_msg", [text])

# ------------------------------------------------------------------ la gaceta
func add_news(text: String) -> void:
	news.append({"day": world.clock.day(), "t": text})
	if news.size() > int(cfg("politica")["noticias_max"]):
		news.pop_front()
	_dirty = true

## Noticias de las facciones para la gaceta (las de esta estación y la anterior).
func lines() -> Array:
	var sd := maxi(world.sky.season_days, 1)
	var idx := Gazette.index(world.clock.day(), sd)
	var res: Array = []
	for n in news:
		if idx - Gazette.index(int(n["day"]), sd) <= 1:
			res.append({"kind": "faccion", "t": "Día %d. %s" % [n["day"], n["t"]]})
	return res.slice(maxi(res.size() - 4, 0))

# ------------------------------------------------------------------ el día
func _name_of(k: String) -> String:
	for t in towns:
		if t["id"] == k:
			return t["name"]
	return title(k)

func _relate(a: String, b: String, d: float) -> void:
	var now := politics.shift(a, b, d, cfg("umbrales"))
	if now != "":
		var what: String = {"alianza": "sellan una alianza", "guerra": "entran en guerra", "paz": "vuelven a la paz"}[now]
		add_news("%s y %s %s." % [_name_of(a), _name_of(b), what])
		_sound({"alianza": "alianza_sellada", "guerra": "guerra_tambores", "paz": "paz_vuelve"}[now])

## Lo que paga el primer pueblo en paz por `n` unidades; el género entra en sus existencias.
func _sell(item: String, n: int, fid: String) -> int:
	for t in towns:
		if politics.relation(fid, t["id"]) == "guerra":
			continue
		var coins := floori(Trade.base_price(item) * n * float(cfg("trato")["paga"]))
		if coins <= 0:
			return 0
		var st: Dictionary = world.villages.states.get(t["stock"], {})
		if not st.is_empty():
			st["stock"][item] = int(st["stock"].get(item, 0)) + n
		politics.shift(fid, t["id"], 1.0, cfg("umbrales"))
		return coins
	return 0

## Un día de todas las facciones. Mismo mundo y mismo día, mismo azar.
func tick_day(day: int) -> void:
	ensure()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.seed_value, day, "facciones"])
	last_day = maxi(last_day, day)
	memory.decay(float(data["olvido"]["memoria"]), int(data["olvido"]["calma_por_dia"]))
	for id in groups:
		FactionGoals.day(groups[id], def_of(id), cfg("metas"), _sell.bind(id))
	var c := cfg("politica")
	var noise := float(c["ruido"])
	var ids: Array = groups.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: String = ids[i]
			var b: String = ids[j]
			var k := FactionPolitics.key(a, b)
			var base := float(data["relaciones"].get(k, 0.0))
			var d := rng.randf_range(-noise, noise) + (base - float(politics.score.get(k, 0.0))) * float(c["vuelta_base"])
			if int(groups[a]["hunger"]) > 0 or int(groups[b]["hunger"]) > 0:
				d -= float(c["hambre"])
			elif politics.relation(a, b) != "guerra" and rng.randf() < float(c["trueque_prob"]) \
					and FactionPolitics.barter(groups[a], groups[b], def_of(a), def_of(b)):
				d += float(c["trueque"])
			if rng.randf() < float(c["roce_prob"]):      # una veta o un caladero en disputa
				d -= float(c["roce"])
			_relate(a, b, d)
			if politics.relation(a, b) == "guerra" and world.enemies.rules()["agresivos"] and rng.randf() < float(c["asalto_prob"]):
				if rng.randf() < 0.5:
					raid(a, b, rng)
				else:
					raid(b, a, rng)
		for t in towns:
			_relate(ids[i], t["id"], rng.randf_range(-noise, noise) * 0.8 - float(politics.score.get(FactionPolitics.key(ids[i], t["id"]), 0.0)) * float(c["vuelta_base"]))
	if day % int(cfg("tributo")["cada_dias"]) == 0:
		_collect()
	_dirty = true

## Asalto resumido de `a` contra `b`: queda en la gaceta. En Tranquila, nadie.
func raid(a: String, b: String, rng: RandomNumberGenerator = null) -> Dictionary:
	if not world.enemies.rules()["agresivos"] or not groups.has(a) or not groups.has(b):
		return {}
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.seed = hash([world.seed_value, world.clock.day(), a, b])
	var res := FactionPolitics.raid(groups[a], groups[b], a, b, float(cfg("politica")["botin"]), rng)
	var n := 0
	for item in res["loot"]:
		n += int(res["loot"][item])
	add_news("%s asaltaron a %s: %s." % [title(a), title(b),
		"se llevaron %d cosas" % n if res["winner"] == a else "les rechazaron y perdieron %d cosas" % n])
	_sound("asalto_lejano")
	return res

# ------------------------------------------------------------------ bucle del anfitrión
func tick(dt: float) -> void:
	_t += dt
	if _t < 0.25 or not multiplayer.is_server() or world.players_root == null:
		return
	var passed := _t
	_t = 0.0
	_watch(passed)
	_slow += passed
	if _slow < 1.0:
		return
	_slow = 0.0
	if not frozen:
		ensure()
		var day := world.clock.day()
		if last_day < 0:
			last_day = day
		var from := maxi(last_day + 1, day - 30)
		for d in range(from, day + 1):
			tick_day(d)
		for p in world.players_root.get_children():
			_near(p)
	if _dirty:
		publish()

## La fogata del campamento (se paga con su obra) y la emboscada a quien odian.
func _near(p: Node) -> void:
	var pos := Vector2(p.px, p.pz)
	var peer := int(String(p.name))
	for id in groups:
		var g: Dictionary = groups[id]
		var d: float = pos.distance_to(g["pos"])
		if d <= float(cfg("campamento")["vista_m"]):
			_light(id)
		if d <= float(cfg("emboscada")["territorio_m"]) and p.hp > 0.0:
			ambush(id, peer)

func _light(id: String) -> void:
	var g: Dictionary = groups[id]
	var t := Vector2i(floori(g["pos"].x), floori(g["pos"].y))
	if int(g["level"]) < 1 or not world.get_bld(t).is_empty() or world.building.column_used(t):
		return
	var cost := int(cfg("metas")["coste_fogata"])
	var item: String = def_of(id)["obra"]
	if int(g["stock"].get(item, 0)) < cost:
		return
	FactionGoals.spend(g, item, cost)
	var b := {"type": "fogata", "level": 1, "owner": 0, "owner_name": "", "stock": 0.0, "items": {}, "buf": {}}
	world._d(world.chunk_of(t), true)["bld"][t] = b
	world._bc("cl_bld", [t.x, t.y, b])
	g["fire"] = true
	_dirty = true

## Emboscada anunciada en su territorio. Nunca en Tranquila ni a quien no está. Devuelve los que salen.
func ambush(id: String, peer: int) -> Array:
	var p: Node = world.players_root.get_node_or_null(str(peer))
	if p == null or not world.names.has(peer) or not world.enemies.rules()["agresivos"]:
		return []
	var who: String = world.names[peer]
	if attitude(id, who) >= int(cfg("umbrales")["emboscada"]):
		return []
	var c := cfg("emboscada")
	var k := "%s|%s" % [who, id]
	var day := world.clock.day()
	if day - int(ambushed.get(k, -99)) < int(c["cada_dias"]):
		return []
	var pos := Vector2(p.px, p.pz)
	var res: Array = []
	var troop := composition(id, who)
	for i in 16:
		if res.size() >= mini(int(c["n"]), int(groups.get(id, {}).get("people", 3))):
			break
		var at: Vector2 = pos + Vector2.from_angle(i * TAU / 16.0) * float(c["distancia_m"])
		if NpcPath.coste(world, Vector2i(floori(at.x), floori(at.y))) <= 0.0:
			continue
		var e: Enemy = world.enemies.spawn(troop[res.size() % troop.size()], at)
		e.yaw = atan2(pos.x - at.x, pos.y - at.y)
		track(e, id, who, "emboscada", res.is_empty())
		res.append(e)
	if res.is_empty():
		return res
	ambushed[k] = day
	var squad := world.squads.form(res, SIDE)
	world.squads.order(squad, "atacar", pos)
	world._to(peer, "cl_msg", ["Un silbido de tres notas: %s te tienden una emboscada." % title(id)])
	_sound("silbido_" + id, who, pos)
	return res

# ------------------------------------------------------------------ sus asaltos a ti (lo usa world.raids)
## {faction, player} de quien asaltaría hoy a un jugador conectado y con hogar, o {}.
func raider() -> Dictionary:
	var res := {}
	var worst := int(cfg("umbrales")["emboscada"])
	if not world.enemies.rules()["agresivos"]:
		return res
	for p in world.players_root.get_children():
		var who := String(world.names.get(int(String(p.name)), ""))
		if not world.building.homes.has(who):
			continue
		for id in data["facciones"]:
			if attitude(id, who) < worst:
				worst = attitude(id, who)
				res = {"faction": id, "player": who}
	return res

## Su tropa, con la respuesta a la táctica que recuerdan.
func composition(id: String, player: String) -> Array:
	var res: Array = def_of(id)["tropa"].duplicate()
	var t := memory.tactic(id, player)
	if cfg("rivales")["respuesta"].has(t):
		res.insert(0, cfg("rivales")["respuesta"][t])
	return res

## Las aliadas tuyas echan una mano: un atacante menos por cada una (dos como mucho).
func helped(n: int, player: String, attacker: String) -> int:
	var k := 0
	for id in data["facciones"]:
		if id != attacker and k < 2 and attitude(id, player) > int(cfg("umbrales")["trato"]):
			k += 1
			_tell(player, "%s te avisan y te echan una mano." % title(id))
			_sound("cuerno_" + id, player)
	return n - k

## Sigue a un atacante suyo; `lead` = puede ser el rival con nombre que vuelve.
func track(e: Enemy, id: String, player: String, kind: String, lead: bool = false) -> void:
	e.set_meta("faccion", id)
	if kind == "asalto" and not tracked.values().any(func(t): return t["faction"] == id and t["kind"] == "asalto"):
		_sound("cuerno_" + id, player)        # su cuerno, una vez por asalto
	_dirty = true
	var r := rivals.ready(cfg("rivales"), id, player, world.clock.day()) if lead else {}
	tracked[e.id] = {"node": e, "faction": id, "player": player, "kind": kind, "downed": "", "hits": e.hits, "state": "", "t": 0.0, "rival": r}
	if not r.is_empty():
		r["last_day"] = world.clock.day()
		marks[e.id] = FactionRivals.title(r)
		_label(e.id)
		_tell(player, "%s ha vuelto, y viene preparado." % marks[e.id])
		_sound("rival_vuelve", player)
		_dirty = true

func _label(id: int) -> void:
	var e: Variant = world.enemies.list.get(id)
	if e == null or e.has_node("Apodo"):
		return
	var l := Label3D.new()
	l.name = "Apodo"
	l.text = marks[id]
	l.position.y = 2.2
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.008
	l.modulate = Color(1.0, 0.75, 0.3)
	e.add_child(l)

## Qué lleva en la mano.
func tactic_of(peer: int) -> String:
	var inv: Dictionary = world.inv.get(peer, {})
	var s: Array = inv.get("s", [])
	var sel := int(inv.get("sel", 0))
	var item := "" if sel < 0 or sel >= s.size() or s[sel] == null else String(s[sel]["id"])
	for t in ["arco", "lanza", "espada", "antorcha"]:
		if item.begins_with(t):
			return "fuego" if t == "antorcha" else t
	return "manos"

func _nearest_player(at: Vector2) -> int:
	var best := 0
	var bd := 25.0
	for p in world.players_root.get_children():
		var d := at.distance_to(Vector2(p.px, p.pz))
		if d < bd:
			bd = d
			best = int(String(p.name))
	return best

func _watch(dt: float) -> void:
	if tracked.is_empty():
		return
	for p in world.players_root.get_children():
		var peer := int(String(p.name))
		if p.hp > 0.0:
			_downed.erase(peer)
		elif not _downed.has(peer):
			_downed[peer] = true
			var at := Vector2(p.px, p.pz)
			var best: Variant = null
			for id in tracked:
				var r: Dictionary = tracked[id]
				if is_instance_valid(r["node"]) and r["node"].combat_pos().distance_to(at) < 6.0 \
						and (best == null or r["node"].combat_pos().distance_to(at) < best["node"].combat_pos().distance_to(at)):
					best = r
			if best != null:
				best["downed"] = world.names.get(peer, "")
	var c := cfg("emboscada")
	for id in tracked.keys():
		var r: Dictionary = tracked[id]
		var e: Variant = r["node"]
		var alive: bool = is_instance_valid(e) and world.enemies.list.get(id) == e
		if alive:
			r["state"] = e.state
			r["t"] += dt
			var peer := _nearest_player(e.combat_pos())
			if e.hits > r["hits"]:
				r["hits"] = e.hits
				if peer != 0:
					memory.saw(r["faction"], world.names.get(peer, "?"), tactic_of(peer))
			if r["state"] in ["dead", "down"]:
				_fallen(r, id)
			elif r["kind"] == "emboscada" and (r["t"] > float(c["max_s"]) or (peer == 0 and e.combat_pos().distance_to(groups[r["faction"]]["pos"]) > float(c["lejos_m"]))):
				_gone(r, id)
				world.enemies.remove(id)
		else:
			_gone(r, id)

func _fallen(r: Dictionary, id: int) -> void:
	act(r["faction"], r["player"], "defensa")
	tracked.erase(id)
	marks.erase(id)
	_dirty = true

## Se ha ido vivo: si se rindió, tregua; si derribó a alguien, ya tiene nombre.
func _gone(r: Dictionary, id: int) -> void:
	tracked.erase(id)
	marks.erase(id)
	_dirty = true
	if r["state"] in ["dead", "down"]:
		act(r["faction"], r["player"], "defensa")
	elif r["state"] == "surrender":
		act(r["faction"], r["player"], "perdonar")
		_sound("faccion_tregua", r["player"])
		if not r["rival"].is_empty():
			r["rival"]["truce"] = true
			add_news("%s y %s acuerdan una tregua." % [FactionRivals.title(r["rival"]), r["player"]])
	elif r["downed"] != "" and r["rival"].is_empty():
		var born := rivals.born(cfg("rivales"), r["faction"], r["downed"], memory.tactic(r["faction"], r["downed"]), world.clock.day())
		add_news("%s, de %s, presume de haber tumbado a %s." % [FactionRivals.title(born), title(r["faction"]), r["downed"]])
		_sound("rival_nombre", r["downed"])

# ------------------------------------------------------------------ tu asentamiento
## asentamiento, aldea, pueblo, ciudad o reino según gente, casas y alianzas.
func rank(player: String = "") -> String:
	if player == "":
		player = String(world.names.get(1, world.host_name))
	if not multiplayer.is_server():
		return String(view_ranks.get(player, data["rangos"][0][0]))
	var s := holdings(player)
	var res: String = data["rangos"][0][0]
	for r in data["rangos"]:
		if s["people"] >= int(r[1]) and s["houses"] >= int(r[2]) and s["allies"] >= int(r[3]):
			res = r[0]
	return res

func holdings(player: String) -> Dictionary:
	var people := 1
	for id in world.npcs.list:
		if not world.npcs.list[id].ficha.get("vecino", false):
			people += 1
	var houses := 0
	if world.building.homes.has(player):
		var k: Vector3i = world.building.homes[player]
		houses = maxi(1, NpcStore.edificios(world, "cama", Vector2(k.x, k.z), 60.0).size())
	var allies := 0
	for id in data["facciones"]:
		if attitude(id, player) > int(cfg("umbrales")["trato"]):
			allies += 1
	for vid in world.villages.states:
		if world.villages.allies(player, vid):
			allies += 1
	for k in vassals:
		if vassals[k]["owner"] == player:
			people += 3
	return {"people": people, "houses": houses, "allies": allies}

## Un pueblo aliado acepta ser vasallo de una ciudad o un reino.
func make_vassal(vid: Vector3i, player: String) -> bool:
	if vassals.has(str(vid)) or not rank(player) in ["ciudad", "reino"] or not world.villages.allies(player, vid):
		return false
	var v := world.villages.by_id(vid)
	vassals[str(vid)] = {"name": v["name"], "owner": player, "vid": vid}
	add_news("%s se declara vasallo de %s." % [v["name"], player])
	_sound("vasallo_jura")
	return true

## El tributo sale de las existencias del vasallo, no de la nada.
func _collect() -> void:
	for k in vassals:
		var st: Dictionary = world.villages.states.get(vassals[k]["vid"], {})
		var left := int(cfg("tributo")["unidades"])
		for item in st.get("stock", {}):
			var n := mini(left, int(st["stock"][item]))
			if n <= 0:
				continue
			st["stock"][item] = int(st["stock"][item]) - n
			var box: Dictionary = tribute.get_or_add(vassals[k]["owner"], {})
			box[item] = int(box.get(item, 0)) + n
			left -= n

# ------------------------------------------------------------------ trato (cliente -> anfitrión)
func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

## La facción cuyo campamento está al alcance, o "".
func near_camp(pos: Vector2) -> String:
	for id in groups:
		if pos.distance_to(groups[id]["pos"]) <= float(cfg("trato")["alcance_m"]):
			return id
	return ""

func _at(id: String) -> int:
	var peer := world._sender()
	var p: Node = world.players_root.get_node_or_null(str(peer))
	if not multiplayer.is_server() or p == null or p.hp <= 0.0 or not world.names.has(peer) or not world.inv.has(peer) \
			or near_camp(Vector2(p.px, p.pz)) != id:
		return 0
	return peer

func _no(peer: int, text: String) -> void:
	world._to(peer, "cl_msg", [text])

@rpc("any_peer", "call_remote", "reliable")
func srv_gift(id: String, item: String, n: int) -> void:
	if not world.guard.admit():
		return
	var peer := _at(id)
	if peer == 0 or n <= 0 or n > 99 or item == Trade.COIN or Trade.base_price(item) <= 0:
		return
	if attitude(id, peer) < int(cfg("umbrales")["emboscada"]):
		_no(peer, "%s no quieren nada tuyo." % title(id))
		return
	var inv := Inv.norm(world.inv[peer])
	if Inv.count(inv, item) - int(inv.get("bag", "") == item) < n:
		return
	world.take(peer, {item: n})
	FactionGoals.gain(groups[id], item, n)
	act(id, peer, String(data["regalos"].get(item, "regalo")))
	_sound("faccion_regalo", world.names[peer])
	publish()

## Solo con actitud por encima de 40. Se vende lo que tienen y se paga con sus monedas.
@rpc("any_peer", "call_remote", "reliable")
func srv_trade(id: String, item: String, n: int, buying: bool) -> void:
	if not world.guard.admit():
		return
	var peer := _at(id)
	if peer == 0 or n <= 0 or n > 99 or item == Trade.COIN or Trade.base_price(item) <= 0:
		return
	if attitude(id, peer) <= int(cfg("umbrales")["trato"]):
		_no(peer, "%s aún no comercian contigo." % title(id))
		return
	var g: Dictionary = groups[id]
	var price := maxi(1, floori(Trade.base_price(item) * n * float(cfg("trato")["recargo" if buying else "paga"])))
	var copy := Inv.norm(world.inv[peer]).duplicate(true)
	var give := item if buying else Trade.COIN
	var pay := Trade.COIN if buying else item
	var give_n := n if buying else price
	var pay_n := price if buying else n
	if int(g["stock"].get(give, 0)) < give_n:
		_no(peer, "No les queda tanto.")
		return
	if Inv.count(copy, pay) - int(copy.get("bag", "") == pay) < pay_n:
		_no(peer, "No llevas suficiente.")
		return
	Inv.remove(copy, {pay: pay_n})
	if Inv.add(copy, give, give_n) > 0:
		_no(peer, "No te cabe.")
		return
	world.inv[peer] = copy
	world.send_inv(peer)
	FactionGoals.spend(g, give, give_n)
	FactionGoals.gain(g, pay, pay_n)
	act(id, peer, "comerciar")
	_sound("faccion_trato", world.names[peer])
	publish()

## Saquear el campamento: hasta el 20 % de cada cosa, y lo recuerdan.
@rpc("any_peer", "call_remote", "reliable")
func srv_loot(id: String) -> void:
	if not world.guard.admit():
		return
	var peer := _at(id)
	if peer == 0:
		return
	var total := 0
	for item in groups[id]["stock"].keys():
		var n := floori(int(groups[id]["stock"][item]) * float(cfg("trato")["saqueo"]))
		if n > 0:
			FactionGoals.spend(groups[id], item, n)
			world.give(peer, item, n, true)
			total += n
	if total > 0:
		act(id, peer, "saquear")
		add_news("%s saqueó el campamento de %s." % [world.names[peer], title(id)])
		_no(peer, "Te llevas %d cosas. No lo olvidarán." % total)
		_sound("faccion_saqueo", "", groups[id]["pos"])
		publish()

@rpc("any_peer", "call_remote", "reliable")
func srv_vassal(vid: Vector3i) -> void:
	if not world.guard.admit():
		return
	var peer := world._sender()
	if multiplayer.is_server() and world.names.has(peer) and make_vassal(vid, world.names[peer]):
		publish()

@rpc("any_peer", "call_remote", "reliable")
func srv_tribute() -> void:
	if not world.guard.admit():
		return
	var peer := world._sender()
	if not multiplayer.is_server() or not world.names.has(peer) or world.players_root.get_node_or_null(str(peer)) == null:
		return
	var box: Dictionary = tribute.get(world.names[peer], {})
	tribute.erase(world.names[peer])
	if not box.is_empty():
		_sound("tributo_entrega", world.names[peer])
	for item in box:
		world.give(peer, item, int(box[item]))
	publish()

## Talar o picar cerca de su campamento es quitarles recursos (lo llama World al recoger).
func on_harvest(peer: int, t: Vector2i) -> void:
	for id in groups:
		if Vector2(t.x + 0.5, t.y + 0.5).distance_to(groups[id]["pos"]) <= 40.0:
			act(id, peer, "quitar_recursos")
