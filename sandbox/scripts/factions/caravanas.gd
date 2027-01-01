# © 2026 Byleem Codex.
class_name Caravanas
extends Node
## Mundo vivo (world.caravans, etapa 7, carril 7-C): caravanas entre pueblos, escolta y rescate, fiestas de
## estación, escasez tras sequías, migraciones y humo de campamentos. Manda el anfitrión; el cliente solo recibe
## lo que dibuja (caravanas cercanas y humo). Lejos todo es un número que avanza. La carga sale de las existencias
## del pueblo de origen y la paga sale de la carga: no se crea nada. Números en data/mundo_vivo.json.
## De world.factions solo se lee `relation` y `camps`, y puede no estar.

const OUT := ["dead", "down", "surrender"]

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mundo_vivo.json"))

var world: World
var list: Dictionary = {}      # anfitrión: id -> caravana
var known: Dictionary = {}     # anfitrión: pueblos pisados por alguien (solo de ellos salen caravanas)
var news: Array = []           # anfitrión: {day, village, text}
var fed: Dictionary = {}       # anfitrión: "nombre|pueblo" -> estación en la que ya comió en la fiesta
var seen: Array = []           # equipo local: caravanas a la vista [id, x, z, estado, dx, dz, destino]
var smoke: Array = []          # equipo local: campamentos con humo [Vector2]
var auto := true               # pruebas: sin salidas ni manadas solas
var view: CaravanasVista
var _next := 1
var _day := 0
var _t := 0.0
var _net_t := 0.0
var _herd_t := 0.0
var _herd: Array = []
var _herd_dir := Vector2.RIGHT
var _smoke_told: Array = []
var _sent: Dictionary = {}     # anfitrión: peer -> lo último que se le mandó

static func cfg(group: String, key: String) -> float:
	return float(data[group][key])

func _ready() -> void:
	view = CaravanasVista.new()
	view.owner_node = self
	add_child(view)

## Solo lo de esta sesión: lo guardado lo pone load_state (que llega antes que World.start).
func clear() -> void:
	seen.clear()
	smoke.clear()
	_herd.clear()
	_smoke_told.clear()
	_sent.clear()
	if view != null:
		view.clear()

# ------------------------------------------------------------------ guardado
## Partidas sin la clave "caravans" cargan vacías. Los atacantes no se guardan: vuelven a aparecer.
func load_state(d: Dictionary) -> void:
	var c: Dictionary = d.duplicate(true)
	list = c.get("list", {})
	known = c.get("known", {})
	news = c.get("news", [])
	fed = c.get("fed", {})
	_next = int(c.get("next", 1))
	_day = int(c.get("day", 0))
	for id in list:
		list[id]["foes"] = []
		list[id].erase("t")          # el reloj de avance vuelve a empezar al cargar

func save_data() -> Dictionary:
	var d := {"list": list, "known": known, "news": news, "fed": fed, "next": _next, "day": _day}.duplicate(true)
	for id in d["list"]:
		d["list"][id]["foes"] = []
	return d

# ------------------------------------------------------------------ calendario (todos los equipos)
func season_index() -> int:
	return Gazette.index(world.clock.day(), world.sky.season_days)

func day_in_season() -> int:
	return posmod(world.clock.day() - 1, maxi(world.sky.season_days, 1))

func feast_today() -> bool:
	return day_in_season() == int(cfg("fiestas", "dia"))

func feast_name(v: Dictionary) -> String:
	return "Fiesta " + String(data["fiestas"]["nombres"][Weather.season_name(world.sky.season_at(v["pos"].x, v["pos"].y))])

## Lo que migra ahora: {animal ("" si ninguno), rio, mar (peces rezagados de la estación anterior), dir}, o {}.
func migration() -> Dictionary:
	if day_in_season() >= int(cfg("migracion", "dias")):
		return {}
	var idx := season_index()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.seed_value, idx, "migracion"])
	var s := world.sky.season()
	var res := {"animal": "", "rio": "", "mar": "", "dir": Vector2.from_angle(TAU * rng.randf())}
	if Weather.season_name(s) in data["migracion"]["estaciones"]:
		var a: Array = data["migracion"]["animales"]
		res["animal"] = a[rng.randi() % a.size()]
	var prev: String = Fishing.SEASONS[posmod(s - 1, 4)]
	for sea in [false, true]:
		var fish: Array = []
		for f in Fishing.data["especies"]:
			var e: Dictionary = Fishing.data["especies"][f]
			if e["mar"] == sea and prev in e["estaciones"]:
				fish.append(f)
		if not fish.is_empty():
			res["mar" if sea else "rio"] = fish[rng.randi() % fish.size()]
	return res

## Gancho de la pesca: los peces que migran pican también (y a menudo).
func fish_table(table: Array, sea: bool) -> Array:
	var f: String = migration().get("mar" if sea else "rio", "")
	return table if f == "" else table + [f, f]

# ------------------------------------------------------------------ sequía (anfitrión; lo llama Villages)
## Tras una sequía el pueblo tiene menos comida y la cobra más cara durante unos días.
func season_effects(st: Dictionary, v: Dictionary, restocked: bool) -> void:
	var day := world.clock.day()
	if world.sky.drought(v["pos"].x, v["pos"].y):
		st["seca_hasta"] = day + int(cfg("sequia", "despues_dias"))
	if day >= int(st.get("seca_hasta", 0)):
		st.erase("sequia")
		return
	var first := not st.has("sequia")
	st["sequia"] = cfg("sequia", "precio")
	if first or restocked:
		for item in data["sequia"]["comida"]:
			if st["stock"].has(item):
				st["stock"][item] = int(float(st["stock"][item]) * cfg("sequia", "queda"))
	if first:
		add_news(st["id"], "La sequía ha dejado %s con poca comida y precios altos." % st["name"])

# ------------------------------------------------------------------ noticias
func add_news(vid: Vector3i, text: String) -> void:
	news.append({"day": world.clock.day(), "village": vid, "text": text})
	if news.size() > 60:
		news.pop_front()

## Líneas que la gaceta de ese pueblo añade a su edición.
func lines(vid: Vector3i) -> Array:
	var res: Array = []
	var v := world.villages.by_id(vid)
	if v.is_empty():
		return res
	var day := world.clock.day()
	var d := day_in_season()
	var feast := int(cfg("fiestas", "dia"))
	if d <= feast:
		res.append({"kind": "noticia", "t": "%s el día %d en la plaza." % [feast_name(v), day + feast - d]})
	var m := migration()
	if not m.is_empty():
		if m["animal"] != "":
			res.append({"kind": "noticia", "t": "Pasan manadas de %ss hacia el %s." % [m["animal"], heading(m["dir"])]})
		if m["rio"] != "":
			res.append({"kind": "noticia", "t": "Se ven bancos de %s en los ríos." % Fishing.data["especies"][m["rio"]]["nombre"].to_lower()})
	for p in camp_positions():
		if p.distance_to(v["pos"]) <= cfg("humo", "ver_m"):
			res.append({"kind": "noticia", "t": "Se ve humo de campamento al %s." % heading(p - v["pos"])})
	var recent := news.filter(func(n): return n["village"] == vid and day - int(n["day"]) <= world.sky.season_days)
	for n in recent.slice(maxi(recent.size() - int(data["noticias"]), 0)):
		res.append({"kind": "noticia", "t": "Día %d. %s" % [n["day"], n["text"]]})
	return res

static func heading(d: Vector2) -> String:
	var names := ["este", "sureste", "sur", "suroeste", "oeste", "noroeste", "norte", "noreste"]
	return names[posmod(roundi(d.angle() / (PI / 4.0)), 8)]

# ------------------------------------------------------------------ facciones (defensivo: pueden no estar)
var factions_override: Object = null     # las pruebas ponen aquí unas facciones de mentira

func _factions() -> Object:
	if factions_override != null:
		return factions_override
	var f: Variant = world.get("factions")
	return f if f is Object else null

func camps() -> Array:
	var f := _factions()
	if f == null or not f.has_method("camps"):
		return []
	var res: Variant = f.call("camps")
	return res if res is Array else []

func camp_positions() -> Array:
	var res: Array = []
	for c in camps():
		var p: Variant = c.get("pos") if c is Dictionary else null
		if p is Vector2 or p is Vector2i:
			res.append(Vector2(p))
	return res

func relation(a: String, b: String) -> String:
	var f := _factions()
	if f == null or not f.has_method("relation"):
		return "paz"
	return String(f.call("relation", a, b))

## Probabilidad de emboscada en el camino de a a b. En Tranquila nadie asalta.
func ambush_prob(a: Dictionary, b: Dictionary) -> float:
	if world.difficulty == "tranquila":
		return 0.0
	var res := cfg("emboscada", "prob")
	for c in camps():
		if not c is Dictionary or not (c.get("pos") is Vector2 or c.get("pos") is Vector2i):
			continue
		var p := Vector2(c.get("pos"))
		if Geometry2D.get_closest_point_to_segment(p, a["pos"], b["pos"]).distance_to(p) > cfg("emboscada", "campamento_m"):
			continue
		var fid := String(c.get("faction", ""))
		var rels := [relation(fid, str(a["id"])), relation(fid, str(b["id"]))]
		if "guerra" in rels:
			return cfg("emboscada", "prob_guerra")
		if "alianza" in rels:
			res = 0.0
	return res

# ------------------------------------------------------------------ salida (anfitrión)
## Pueblo vecino más cercano, o {}.
func _neighbour(v: Dictionary) -> Dictionary:
	var best := {}
	for o in world.villages.near(v["pos"], cfg("caravanas", "destino_m")):
		if o["id"] != v["id"] and (best.is_empty() or v["pos"].distance_to(o["pos"]) < v["pos"].distance_to(best["pos"])):
			best = o
	return best

## Sale una caravana de ese pueblo con lo que le sobra. Devuelve su id, o 0 si no hay qué llevar o a dónde.
func depart(vid: Vector3i) -> int:
	if list.size() >= int(cfg("caravanas", "max")) or list.values().any(func(c): return c["a"] == vid):
		return 0
	var v := world.villages.by_id(vid)
	var b := {} if v.is_empty() else _neighbour(v)
	if b.is_empty() or relation(str(vid), str(b["id"])) == "guerra":
		return 0
	var st := world.villages.state_of(vid)
	var full := Trade.full_stock(st["kind"])
	var items: Array = []
	for i in full:
		if Economy.max_dur(i) == 0 and i != "mochila_intermedia" and int(st["stock"].get(i, 0)) > full[i] * cfg("caravanas", "excedente"):
			items.append(i)
	items.sort_custom(func(x, y): return int(st["stock"][x]) * Trade.base_price(x) > int(st["stock"][y]) * Trade.base_price(y))
	var cargo := {}
	for i in items.slice(0, int(cfg("caravanas", "clases"))):
		var n := floori(int(st["stock"][i]) * cfg("caravanas", "lleva"))
		if n > 0:
			cargo[i] = n
			st["stock"][i] = int(st["stock"][i]) - n
	if cargo.is_empty():
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.seed_value, vid, world.clock.day(), "caravana"])
	var id := _next
	_next += 1
	var from: Vector2 = Vector2(v["plaza"]) + Vector2(0.5, 3.5)
	var to: Vector2 = Vector2(b["plaza"]) + Vector2(0.5, 3.5)
	var c := {"id": id, "a": vid, "b": b["id"], "dest": b["name"], "home": v["name"], "from": from, "to": to, "cargo": cargo,
		"s": 0.0, "with": 0.0, "state": "espera", "wait": world.game_time + cfg("caravanas", "espera_s"), "t": world.game_time,
		"amb": rng.randf_range(0.25, 0.75) if rng.randf() < ambush_prob(v, b) else -1.0, "luck": rng.randf(),
		"hp": cfg("emboscada", "aguante"), "foes": [], "until": world.clock.day() + int(cfg("caravanas", "plazo_dias")), "quest": 0}
	list[id] = c
	c["quest"] = _quest(c, "escolta")
	add_news(vid, "Sale una caravana hacia %s." % b["name"])
	return id

## Valor en monedas de la parte de la carga que se paga.
func pay_value(cargo: Dictionary) -> int:
	var res := 0
	var share := _share(cargo)
	for i in share:
		res += share[i] * Trade.base_price(i)
	return res

func _share(cargo: Dictionary) -> Dictionary:
	var res := {}
	for i in cargo:
		var n := maxi(floori(cargo[i] * cfg("caravanas", "paga_parte")), mini(int(cargo[i]), 1))
		if n > 0:
			res[i] = n
	return res

func _quest(c: Dictionary, type: String) -> int:
	var st := world.villages.state_of(c["a"])
	st["quest_seq"] = int(st.get("quest_seq", 0)) + 1
	st["quests"].append({"id": st["quest_seq"], "type": type, "item": "", "n": 1, "reward": pay_value(c["cargo"]),
		"rep": int(cfg("caravanas", "rep_" + type)), "until": c["until"], "by": "", "kills": 0, "caravan": c["id"], "dest": c["dest"]})
	return st["quest_seq"]

func _quest_of(c: Dictionary) -> Dictionary:
	var q := Quests.find(world.villages.state_of(c["a"]), c["quest"])
	return q if q.get("caravan", 0) == c["id"] else {}

func _drop_quest(c: Dictionary) -> void:
	var q := _quest_of(c)
	if not q.is_empty():
		world.villages.state_of(c["a"])["quests"].erase(q)

func pos_of(c: Dictionary) -> Vector2:
	var from: Vector2 = c["from"]
	return from.move_toward(c["to"], float(c["s"]))

func _players() -> Array:
	return [] if world.players_root == null else world.players_root.get_children()

func _player_within(p: Vector2, r: float) -> bool:
	return _players().any(func(pl): return pl.hp > 0.0 and p.distance_to(Vector2(pl.px, pl.pz)) <= r)

## El jugador conectado que lleva el encargo, o null.
func _holder(q: Dictionary) -> Player:
	if q.get("by", "") == "":
		return null
	for pl in _players():
		if world.names.get(pl.peer_id, "") == q["by"] and pl.hp > 0.0:
			return pl
	return null

# ------------------------------------------------------------------ avance (anfitrión)
func tick(dt: float) -> void:
	if world.wg == null or world.wg.gen < 3:
		return
	for c in list.values():
		_step(c, dt)
	_drive_herd(dt)
	_herd_t += dt
	_t += dt
	if _t >= 1.0:
		_t = 0.0
		for p in _players():
			for v in world.villages.near(Vector2(p.px, p.pz), Villages.NEAR_M):
				known[v["id"]] = true
		if world.clock.day() != _day:
			_day = world.clock.day()
			if auto:
				_daily()
		if auto and _herd_t >= cfg("migracion", "cada_s") and world.animals.auto_spawn:
			_herd_t = 0.0
			migrate()
	_net_t += dt
	if _net_t >= 0.25:
		_net_t = 0.0
		_send()

func _daily() -> void:
	var rng := RandomNumberGenerator.new()
	for vid in known:
		rng.seed = hash([world.seed_value, vid, _day, "salida"])
		if rng.randf() < cfg("caravanas", "salida_prob"):
			depart(vid)

func _step(c: Dictionary, dt: float) -> void:
	var now := world.game_time
	var gone := maxf(0.0, now - float(c.get("t", now)))
	c["t"] = now
	match String(c["state"]):
		"espera":
			var h := _holder(_quest_of(c))
			if now >= float(c["wait"]) or (h != null and pos_of(c).distance_to(Vector2(h.px, h.pz)) <= cfg("caravanas", "escolta_m")):
				c["state"] = "viaje"
				_sound("carreta_sale", pos_of(c))
		"viaje":
			_travel(c, gone)
		"emboscada":
			_fight(c, dt)
		"asaltada":
			_rescue(c)

func _travel(c: Dictionary, gone: float) -> void:
	var total: float = c["from"].distance_to(c["to"])
	var next := minf(total, float(c["s"]) + gone * cfg("caravanas", "vel_m_s"))
	var amb := float(c["amb"]) * total
	var hit := float(c["amb"]) >= 0.0 and next >= amb
	if hit:
		next = maxf(float(c["s"]), amb)
	var h := _holder(_quest_of(c))
	if h != null and pos_of(c).distance_to(Vector2(h.px, h.pz)) <= cfg("caravanas", "escolta_m"):
		c["with"] = float(c["with"]) + next - float(c["s"])
	c["s"] = next
	if hit:
		_ambush(c)
	elif next >= total:
		_arrive(c)

## Cerca de alguien se pelea de verdad; lejos se resuelve con la suerte echada al salir.
func _ambush(c: Dictionary) -> void:
	c["amb"] = -1.0
	if world.difficulty == "tranquila":
		return
	var at := pos_of(c)
	if _player_within(at, cfg("emboscada", "cerca_m")):
		c["foes"] = _spawn_foes(at, int(cfg("emboscada", "enemigos")))
		if not c["foes"].is_empty():
			c["state"] = "emboscada"
			_sound("carreta_emboscada", at)
			world._bc("cl_msg", ["¡Emboscan la caravana de %s!" % c["home"]])
			return
	if float(c["luck"]) < cfg("emboscada", "perdida_resumida"):
		_raided(c)

func _spawn_foes(at: Vector2, n: int) -> Array:
	var res: Array = []
	var r := cfg("emboscada", "aparecen_m")
	var turn := TAU * randf()
	for i in 16:
		var p := at + Vector2.from_angle(turn + i * TAU / 16.0) * r
		if NpcPath.coste(world, Vector2i(floori(p.x), floori(p.y))) <= 0.0:
			continue
		var e := world.enemies.spawn(data["emboscada"]["enemigo"], p)
		e.home = at
		e.goal = at
		res.append(e.id)
		if res.size() >= n:
			break
	return res

## Quita de la lista los caídos. false = alguno desapareció sin caer (nadie cerca): no cuenta como victoria.
func _count_foes(c: Dictionary) -> bool:
	var clean := true
	for id in c["foes"].duplicate():
		var e: Enemy = world.enemies.list.get(id)
		if e == null:
			c["foes"].erase(id)
			clean = false
		elif e.state in OUT:
			c["foes"].erase(id)
	return clean

func _fight(c: Dictionary, dt: float) -> void:
	var clean := _count_foes(c)
	var at := pos_of(c)
	if not clean or (not c["foes"].is_empty() and not _player_within(at, cfg("emboscada", "cerca_m") * 1.5)):
		_clear_foes(c)          # se han ido todos: lo que pase lo dice la suerte
		c["state"] = "viaje"
		if float(c["luck"]) < cfg("emboscada", "perdida_resumida"):
			_raided(c)
		return
	if c["foes"].is_empty():
		c["state"] = "viaje"
		world._bc("cl_msg", ["La caravana de %s sigue su camino." % c["home"]])
		return
	for id in c["foes"]:
		var e: Enemy = world.enemies.list[id]
		if e.combat_pos().distance_to(at) <= cfg("emboscada", "dano_m"):
			c["hp"] = float(c["hp"]) - cfg("emboscada", "dano_s") * dt
	if float(c["hp"]) <= 0.0:
		_clear_foes(c)
		_raided(c)

## Sonido del mundo vivo en el sitio donde pasa; cada equipo lo oye si está cerca.
func _sound(id: String, pos: Vector2) -> void:
	world._bc_node(world.alarm, "cl_sonido", [id, pos])

func _clear_foes(c: Dictionary) -> void:
	for id in c["foes"]:
		world.enemies.remove(id)
	c["foes"] = []

func _raided(c: Dictionary) -> void:
	_drop_quest(c)
	c["state"] = "asaltada"
	c["until"] = world.clock.day() + int(cfg("caravanas", "plazo_dias"))
	c["quest"] = _quest(c, "rescate")
	add_news(c["a"], "Asaltada la caravana que iba a %s. Se busca quien la rescate." % c["dest"])
	world._bc("cl_msg", ["Han asaltado la caravana de %s." % c["home"]])
	_sound("carreta_asaltada", pos_of(c))

## Con el encargo aceptado y al llegar al sitio aparecen quienes la retienen; vencidos, la carga sigue su viaje.
func _rescue(c: Dictionary) -> void:
	if world.clock.day() > int(c["until"]):
		_clear_foes(c)
		_drop_quest(c)
		add_news(c["a"], "Se perdió la carga de la caravana a %s." % c["dest"])
		list.erase(c["id"])
		return
	var at := pos_of(c)
	var h := _holder(_quest_of(c))
	if not c["foes"].is_empty():
		if not _count_foes(c):
			_clear_foes(c)
			c.erase("guarded")
			return
	elif not c.get("guarded", false):
		if h != null and at.distance_to(Vector2(h.px, h.pz)) <= cfg("emboscada", "rescate_m"):
			c["foes"] = _spawn_foes(at, int(cfg("emboscada", "guardias")))
			c["guarded"] = not c["foes"].is_empty()
		return
	if c["foes"].is_empty() and h != null and at.distance_to(Vector2(h.px, h.pz)) <= cfg("emboscada", "rescate_m"):
		_finish(c, h, "rescate", "%s rescató la caravana que iba a %s." % [world.names[h.peer_id], c["dest"]])

func _arrive(c: Dictionary) -> void:
	var q := _quest_of(c)
	var h := _holder(q)
	var total: float = c["from"].distance_to(c["to"])
	if h != null and float(c["with"]) >= total * cfg("caravanas", "escolta_min") \
			and pos_of(c).distance_to(Vector2(h.px, h.pz)) <= cfg("caravanas", "escolta_m"):
		_finish(c, h, "escolta", "%s escoltó una caravana hasta %s." % [world.names[h.peer_id], c["dest"]])
		return
	_drop_quest(c)
	_deliver(c)
	_sound("carreta_llega", pos_of(c))
	add_news(c["b"], "Llegó una caravana de %s." % c["home"])
	list.erase(c["id"])

## Paga (una parte de la carga; lo que no quepa sigue en ella), entrega el resto y apunta el hecho.
func _finish(c: Dictionary, h: Player, type: String, text: String) -> void:
	var peer: int = h.peer_id
	var pname: String = world.names[peer]
	var got: Array = []
	if world.inv.has(peer):
		var inv := Inv.norm(world.inv[peer])
		var share := _share(c["cargo"])
		for i in share:
			var n: int = share[i] - Inv.add(inv, i, share[i])
			c["cargo"][i] -= n
			if n > 0:
				got.append("%d %s" % [n, Economy.name_of(i).to_lower()])
		world.send_inv(peer)
	_drop_quest(c)
	_deliver(c)
	var rep := int(cfg("caravanas", "rep_" + type))
	world.villages.add_reputation(pname, c["a"], rep)
	world.villages.add_reputation(pname, c["b"], rep)
	world.villages.add_fact(type, c["a"], text)
	_sound("carreta_llega", pos_of(c))
	world._to(peer, "cl_msg", ["%s cumplido%s." % [type.capitalize(), "" if got.is_empty() else ": " + ", ".join(got)]])
	list.erase(c["id"])

func _deliver(c: Dictionary) -> void:
	var st := world.villages.state_of(c["b"])
	if st.is_empty():
		var found := world.villages.near(c["to"], 100.0).filter(func(v): return v["id"] == c["b"])
		if found.is_empty():
			return
		st = world.villages.state_of(c["b"])
	for i in c["cargo"]:
		st["stock"][i] = int(st["stock"].get(i, 0)) + int(c["cargo"][i])

# ------------------------------------------------------------------ fiestas
## El pueblo en cuya plaza hay fiesta junto a `pos`, o {}.
func feast_at(pos: Vector2) -> Dictionary:
	if not feast_today():
		return {}
	var v := world.villages.of(pos)
	if v.is_empty() or pos.distance_to(Vector2(v["plaza"]) + Vector2(0.5, 0.5)) > cfg("fiestas", "alcance_m"):
		return {}
	return v

func prompt(pos: Vector2) -> String:
	var v := feast_at(pos)
	return "" if v.is_empty() else "%s %s de %s: comer con el pueblo" % [InputHints.tag("F", "X"), feast_name(v), v["name"]]

## Acción del jugador local. true = atendida.
func act(p: Player) -> bool:
	if feast_at(Vector2(p.px, p.pz)).is_empty():
		return false
	if multiplayer.is_server():
		srv_feast()
	else:
		srv_feast.rpc_id(1)
	return true

## Una ración por fiesta, sacada de las existencias del pueblo.
@rpc("any_peer", "call_remote", "reliable")
func srv_feast() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var pos: Variant = world._player_pos(id)
	if pos == null or not world.inv.has(id):
		return
	var v := feast_at(pos)
	if v.is_empty():
		return
	var key := "%s|%s" % [world.names.get(id, "?"), v["id"]]
	if fed.get(key, -1) == season_index():
		world._to(id, "cl_msg", ["Ya has comido en esta fiesta."])
		return
	var st := world.villages.state_of(v["id"])
	for item in data["fiestas"]["comida"]:
		if int(st["stock"].get(item, 0)) <= 0:
			continue
		if Inv.add(Inv.norm(world.inv[id]), item, 1) > 0:
			world._to(id, "cl_msg", ["No te cabe la ración."])
			return
		st["stock"][item] = int(st["stock"][item]) - 1
		fed[key] = season_index()
		world.send_inv(id)
		world.villages.add_reputation(world.names[id], v["id"], int(cfg("fiestas", "rep")))
		world._to_node(world.alarm, id, "cl_sonido", ["fiesta_brindis", null])
		world._to(id, "cl_msg", ["%s: te sirven %s." % [feast_name(v), Economy.name_of(item).to_lower()]])
		return
	world._to(id, "cl_msg", ["Este año no queda comida para la fiesta."])

# ------------------------------------------------------------------ manadas que migran
## Junto a cada jugador sin manada a la vista aparece una que cruza en el rumbo de la migración. Respeta el cupo
## de salvajes. Lejos de todos no existe: solo es la noticia de la gaceta.
func migrate() -> Array:
	var m := migration()
	_herd = _herd.filter(func(id): return world.animals.list.has(id) and not world.animals.list[id].tamed)
	if m.get("animal", "") == "" or not _herd.is_empty():
		return _herd
	_herd_dir = m["dir"]
	for p in _players():
		var at := Vector2(p.px, p.pz) - _herd_dir * cfg("migracion", "aparece_m")
		for i in 32:
			if _herd.size() >= int(cfg("migracion", "manada")) or world.animals._wild() >= int(AnimalDirector.cfg("cupo_salvajes")):
				break
			var q := at + Vector2.from_angle(i * 2.4) * (1.0 + i * 0.25)
			if world.animals._free_spot(q):
				_herd.append(world.animals.spawn(m["animal"], q).id)
		if not _herd.is_empty():
			world._to_node(world.alarm, p.peer_id, "cl_sonido", ["manada_paso", null])
			world._to(p.peer_id, "cl_msg", ["Pasa una manada de %ss hacia el %s." % [m["animal"], heading(_herd_dir)]])
			break
	return _herd

func _drive_herd(dt: float) -> void:
	for id in _herd:
		var a: Animal = world.animals.list.get(id)
		if a != null and not a.tamed and a.leader == 0:
			a.home += _herd_dir * cfg("migracion", "vel_m_s") * dt

# ------------------------------------------------------------------ réplica
func _send() -> void:
	var smokes := camp_positions()
	for p in _players():
		var at := Vector2(p.px, p.pz)
		var rows: Array = []
		for c in list.values():
			var q := pos_of(c)
			if at.distance_to(q) <= cfg("caravanas", "ver_m"):
				var d: Vector2 = c["from"].direction_to(c["to"])
				rows.append([c["id"], q.x, q.y, c["state"], d.x, d.y, c["dest"]])
		var near := smokes.filter(func(s): return at.distance_to(s) <= cfg("humo", "ver_m"))
		var packet := [rows, near.duplicate()]
		if _sent.get(p.peer_id, [[], []]) != packet:
			_sent[p.peer_id] = packet
			world._to_node(self, p.peer_id, "cl_state", packet)

@rpc("authority", "call_remote", "reliable")
func cl_state(rows: Array, smokes: Array) -> void:
	seen = rows
	smoke = smokes
	for s in smokes:
		if not s in _smoke_told:
			_smoke_told.append(s)
			world.message.emit("Se ve humo a lo lejos, al %s." % heading(s - Vector2(world.focus_x, world.focus_z)))
