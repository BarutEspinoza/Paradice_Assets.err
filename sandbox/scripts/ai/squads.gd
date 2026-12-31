# © 2026 Byleem Codex.
class_name Squads
extends Node
## Táctica de grupo (world.squads, autoridad del anfitrión), la misma para aliados y enemigos.
##   form(miembros, bando, roles = {}) -> id · order(id, "reunir"|"mantener"|"replegar"|"atacar", punto) ·
##   disband(id) · status(id) · out(nodo)
## Miembros: nodos `NPC` o `Enemy`. Bandos distintos se pelean; "aliados" es el de los jugadores.
## Números en data/enemigos.json > "escuadron".

const ORDERS := ["reunir", "mantener", "replegar", "atacar"]
const ROLES := ["escudero", "arquero", "lancero", "sanador", "vigia", "apoyo"]

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemigos.json"))["escuadron"]

var world: World
var frozen := false              # pruebas: se avanza a mano con step()
var clock := 0.0                 # = world.game_time: vale igual en el juego y en las pruebas que avanzan a mano
var board: SquadBoard
var spots: SquadSpots
var tokens := AttackTokens.new()
var list: Dictionary = {}        # id -> escuadrón
var units: Dictionary = {}       # instancia -> SquadUnit (miembros y rivales sueltos)
var _next := 1
var _wg: WorldGen = null
var _cells: Dictionary = {}      # casilla de 4 m -> unidades
var _by_side: Dictionary = {}

static func cfg(key: String) -> float:
	return float(data[key])

func _init() -> void:
	board = SquadBoard.new(self)
	spots = SquadSpots.new(self)

func clear() -> void:
	for id in list.keys():
		disband(id)
	units.clear()
	tokens.clear()
	board.clear()
	spots.clear()

# ------------------------------------------------------------------ interfaz
func form(members: Array, side: String, roles: Dictionary = {}) -> int:
	var id := _next
	_next += 1
	var s := {"id": id, "side": side, "units": [], "order": "mantener", "point": Vector2.ZERO, "home": Vector2.ZERO,
		"dir": Vector2(0, 1), "center": Vector2.ZERO, "total": 0, "standing": [], "fallen": 0, "foes_seen": 0,
		"mark": 0, "morale": 100.0, "broken": false, "had_leader": false, "leader_up": false, "think_t": 0.0,
		"auto": false}
	var sum := Vector2.ZERO
	for n in members:
		if not is_instance_valid(n) or (n is NPC and n.es_nino()):
			continue
		var u := _enlist(n, s, String(roles.get(n, role_of(n))))
		sum += u.pos()
	if s["units"].is_empty():
		return 0
	list[id] = s
	s["total"] = s["units"].size()
	s["point"] = sum / s["units"].size()
	s["home"] = s["point"]
	s["center"] = s["point"]
	s["standing"] = s["units"].duplicate()
	return id

func order(id: int, orden: String, punto: Vector2) -> void:
	var s: Dictionary = list.get(id, {})
	if s.is_empty() or not orden in ORDERS:
		return
	s["order"] = orden
	s["point"] = punto
	s["broken"] = false

func disband(id: int) -> void:
	var s: Dictionary = list.get(id, {})
	if s.is_empty():
		return
	for u: SquadUnit in s["units"].duplicate():
		_leave(u, s)
	list.erase(id)

## {total, standing, fallen, surrendered, morale, order, broken}
func status(id: int) -> Dictionary:
	var s: Dictionary = list.get(id, {})
	if s.is_empty():
		return {}
	var down := 0
	var gave := 0
	var up := 0
	for u: SquadUnit in s["units"]:
		if not is_instance_valid(u.node):
			continue
		down += int(u.down())
		gave += int(u.surrendered())
		up += int(not u.out())
	return {"total": s["total"], "standing": up, "fallen": down, "surrendered": gave, "morale": s["morale"],
		"order": s["order"], "broken": s["broken"]}

## ¿Está fuera de combate? (muerto, caído o rendido)
func out(n: Node) -> bool:
	if not is_instance_valid(n):
		return true
	var u: SquadUnit = units.get(n.get_instance_id())
	if u != null:
		return u.out()
	return n is Enemy and n.state == "dead"

func unit_of(n: Node) -> SquadUnit:
	return units.get(n.get_instance_id())

static func role_of(n: Node) -> String:
	if n is Enemy:
		return String(EnemyDirector.species(n.kind).get("rol", "apoyo"))
	var f: Dictionary = n.ficha
	if String(f.get("rol", "")) in ROLES:
		return f["rol"]
	var tool := String(Economy.tool_of(String(f["equipo"].get("herramienta", {}).get("id", ""))).get("tipo", ""))
	if tool == "arco":
		return "arquero"
	match n.job:
		"guardia": return "lancero" if tool == "lanza" else "escudero"
		"sanador": return "sanador"
		"cazador": return "lancero" if tool == "lanza" else "apoyo"
	return "apoyo"

func _enlist(n: Node3D, s: Dictionary, role: String) -> SquadUnit:
	var old: SquadUnit = units.get(n.get_instance_id())
	if old != null and old.squad != 0:
		var o: Dictionary = list.get(old.squad, {})
		if not o.is_empty():
			_leave(old, o)
			o["total"] = o["units"].size()
	var u := SquadUnit.new()
	u.setup(n, s["side"], role if role in ROLES else "apoyo")
	u.squad = s["id"]
	u.think_t = randf() * cfg("piensa_s")
	units[u.key] = u
	n.squad = u.squad
	s["units"].append(u)
	if n is Enemy:
		n.set_state("idle")
		if EnemyDirector.species(n.kind).get("jefe", false):
			s["had_leader"] = true
			s["leader_up"] = true
	if n is NPC:
		n.st.floor_fn = world.building.floor_h
		if s["side"] != "aliados":
			n.add_to_group(CombatNet.TARGETS)
	return u

func _leave(u: SquadUnit, s: Dictionary) -> void:
	s["units"].erase(u)
	units.erase(u.key)
	tokens.release(u.key)
	if is_instance_valid(u.node):
		u.node.squad = 0
		if u.node is NPC:
			u.node.remove_from_group(CombatNet.TARGETS)
			if u.node.state == "rendido":
				world.npcs._estado(u.node, "ocio")

# ------------------------------------------------------------------ guardia suelto (misma IA, lo mueve NpcDirector)
func act(n: NPC, dt: float) -> void:
	var u: SquadUnit = units.get(n.get_instance_id())
	if u == null or u.squad == 0:
		var id := form([n], "aliados")
		if id == 0:
			return
		list[id]["auto"] = true
		list[id]["order"] = "atacar"
		u = units[n.get_instance_id()]
	var s: Dictionary = list[u.squad]
	if not s["auto"]:
		return
	clock = world.game_time
	spots.tick(dt)
	_index()
	_squad_step(s, dt)
	_unit_step(u, s, dt)

func release(n: NPC) -> void:
	var u: SquadUnit = units.get(n.get_instance_id())
	if u != null and u.squad != 0 and list.get(u.squad, {}).get("auto", false):
		disband(u.squad)

# ------------------------------------------------------------------ bucle
func _check_world() -> bool:
	var wg: WorldGen = world.wg if world != null and world.started else null
	if wg != _wg:
		clear()
		_wg = wg
	return _wg != null

func tick(dt: float) -> void:
	if _check_world() and not frozen:
		step(dt)

func step(dt: float) -> void:
	if not _check_world() or list.is_empty():
		return
	clock = world.game_time
	spots.tick(dt)
	tokens.prune(clock)
	_prune()
	_index()
	for id in list.keys():
		var s: Dictionary = list.get(id, {})
		if s.is_empty() or s["auto"]:
			continue
		_squad_step(s, dt)
		for u: SquadUnit in s["units"].duplicate():
			if is_instance_valid(u.node) and u.squad == id:
				_unit_step(u, s, dt)

func players() -> Array:
	return world.enemies._players()

func _prune() -> void:
	for id in list.keys():
		var s: Dictionary = list[id]
		for u: SquadUnit in s["units"].duplicate():
			var gone := not is_instance_valid(u.node) or u.node.is_queued_for_deletion()
			if not gone and u.node is Enemy:
				gone = world.enemies.list.get(u.node.id) != u.node
			elif not gone and u.node is NPC:
				gone = world.npcs.list.get(u.node.npc_id) != u.node
			if gone:
				s["units"].erase(u)
				units.erase(u.key)
				tokens.release(u.key)
		if s["units"].is_empty():
			list.erase(id)
	for k in units.keys():
		if not is_instance_valid(units[k].node):
			units.erase(k)

## Rivales sueltos (jugadores, fieras, personas que no están en ningún grupo).
func _loose(n: Node3D, side: String) -> SquadUnit:
	var u: SquadUnit = units.get(n.get_instance_id())
	if u == null:
		u = SquadUnit.new()
		u.setup(n, side, "apoyo")
		units[u.key] = u
	return u

func _index() -> void:
	_by_side.clear()
	_cells.clear()
	var all: Array = []
	for id in list:
		for u: SquadUnit in list[id]["units"]:
			if is_instance_valid(u.node):
				all.append(u)
	for p in players():
		all.append(_loose(p, "aliados"))
	var hostile := false
	for id in list:
		hostile = hostile or list[id]["side"] != "aliados"
	if hostile:
		for id in world.npcs.list:
			var n: NPC = world.npcs.list[id]
			if n.squad == 0 and not n.es_nino():
				all.append(_loose(n, "aliados"))
	for id in world.enemies.list:
		var e: Enemy = world.enemies.list[id]
		if e.squad == 0 and e.state != "dead":
			all.append(_loose(e, "fieras"))
	for u: SquadUnit in all:
		if not _by_side.has(u.side):
			_by_side[u.side] = []
		_by_side[u.side].append(u)
		var p := u.pos()
		var c := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
		if not _cells.has(c):
			_cells[c] = []
		_cells[c].append(u)

func units_of(side: String) -> Array:
	return _by_side.get(side, [])

func near_units(p: Vector2) -> Array:
	var res: Array = []
	var c := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			res.append_array(_cells.get(c + Vector2i(dx, dz), []))
	return res

func hostile(a: String, b: String) -> bool:
	if a == b:
		return false
	if a == "fieras" or b == "fieras":
		var other := b if a == "fieras" else a
		return other == "aliados"
	return world.enemies.rules()["agresivos"]

func foes_of(side: String) -> Array:
	var res: Array = []
	for other in _by_side:
		if hostile(side, other):
			for f: SquadUnit in _by_side[other]:
				if not f.out():
					res.append(f)
	return res

# ------------------------------------------------------------------ el grupo
func _squad_step(s: Dictionary, dt: float) -> void:
	s["think_t"] -= dt
	if s["think_t"] > 0.0:
		return
	s["think_t"] = cfg("grupo_s")
	var standing: Array = []
	var sum := Vector2.ZERO
	var leader := false
	for u: SquadUnit in s["units"]:
		if u.out():
			continue
		standing.append(u)
		sum += u.pos()
		leader = leader or (u.node is Enemy and EnemyDirector.species(u.node.kind).get("jefe", false))
	s["standing"] = standing
	s["leader_up"] = leader
	if standing.is_empty():
		return
	var center := sum / standing.size()
	s["center"] = center

	# amenaza: centro de lo que alguien del grupo conoce, y la marcada para concentrar el fuego
	var seen := {}
	for u: SquadUnit in standing:
		for k in u.known:
			var e: Variant = board.ready(u, k)
			var f: SquadUnit = units.get(k)
			if e != null and f != null and is_instance_valid(f.node) and not f.out() and hostile(s["side"], f.side):
				seen[k] = e["pos"]
	s["foes_seen"] = seen.size()
	var threat := Vector2.ZERO
	var mark := 0
	var best := -INF
	for k in seen:
		threat += seen[k]
		var score := threat_score(units[k]) - center.distance_to(seen[k]) * 0.15 + (0.5 if k == s["mark"] else 0.0)
		if score > best:
			best = score
			mark = k
	s["mark"] = mark
	s["threat"] = Vector2.INF if seen.is_empty() else threat / seen.size()
	if not seen.is_empty():
		var d: Vector2 = s["threat"] - (s["point"] if s["order"] in ["mantener", "reunir"] else center)
		if d.length() > 0.5:
			s["dir"] = d.normalized()

	s["morale"] = SquadMorale.value(self, s)
	if s["morale"] < float(data["moral"]["repliega"]) and not s["broken"] and s["total"] > 1:
		s["broken"] = true
		s["order"] = "replegar"
		s["point"] = s["home"]
	_formation(s, standing)
	_rescues(s, standing)

## Qué rival preocupa más, por lo que se ve: jefe, arquero, quien rompe la puerta.
func threat_score(f: SquadUnit) -> float:
	var res := 1.0
	if f.node is Enemy and EnemyDirector.species(f.node.kind).get("jefe", false):
		res = 4.0
	elif f.role == "arquero":
		res = 3.0
	if not f.is_player() and f.node.has_meta("rompe"):
		res += 2.0
	return res

func _formation(s: Dictionary, standing: Array) -> void:
	var dir: Vector2 = s["dir"]
	var threat: Vector2 = s.get("threat", Vector2.INF)
	var anchor: Vector2 = s["point"]
	if s["order"] == "atacar" and threat != Vector2.INF:       # sin amenaza a la vista, van al punto
		anchor = (s["center"] as Vector2).move_toward(threat - dir * cfg("distancia_m"), 3.0)
	var groups := {}
	for u: SquadUnit in standing:
		var g := u.role
		if u.own_health() < cfg("rotar_vida") and g != "arquero":
			g = "atras"          # rotar: el herido pasa atrás y los demás cierran el hueco
		if not groups.has(g):
			groups[g] = []
		groups[g].append(u)
	var lay: Dictionary = data["formacion"]
	for g in groups:
		var row: Array = groups[g]
		var at: Array = lay[g]
		var side := dir.orthogonal()
		row.sort_custom(func(a, b): return a.pos().dot(side) < b.pos().dot(side))     # sin cruzarse
		for i in row.size():
			row[i].slot = spots.slot(anchor, dir, float(at[0]), i, row.size(), float(at[1]))

## Rescatar: a cada caído, uno que lo arrastre; y si alguien golpea a un herido, el escudero se interpone.
func _rescues(s: Dictionary, standing: Array) -> void:
	for u: SquadUnit in standing:
		if u.job == "interponer":
			u.job = "hold"
	for c: SquadUnit in units_of(s["side"]):     # también a los suyos que no son del grupo
		if c.is_player() or not c.down():
			if c.rescuer != 0:
				c.rescuer = 0
			continue
		var r: SquadUnit = units.get(c.rescuer)
		if r != null and is_instance_valid(r.node) and not r.out() and r.rescue == c.key:
			continue
		c.rescuer = 0
		if standing.size() < 2:
			continue
		var best: SquadUnit = null
		var bd := cfg("rescate_m")
		for u: SquadUnit in standing:
			if u.rescue != 0 or u.role in ["arquero", "vigia"]:
				continue
			var d := u.pos().distance_to(c.pos()) - (6.0 if u.role == "sanador" else 0.0) + (4.0 if u.role == "escudero" else 0.0)
			if d < bd:
				bd = d
				best = u
		if best != null:
			best.rescue = c.key
			best.help_t = 0.0
			c.rescuer = best.key
	for w: SquadUnit in s["units"]:
		if not (w.down() or (not w.out() and w.looks_hurt(clock))):
			continue
		var attacker := Vector2.INF
		for f: SquadUnit in foes_of(s["side"]):
			if f.pos().distance_to(w.pos()) < 3.0:
				attacker = f.pos()
				break
		if attacker == Vector2.INF:
			continue
		var guard: SquadUnit = null
		var gd := 10.0
		for u: SquadUnit in standing:
			if u != w and u.rescue == 0 and u.job != "interponer" and u.role in ["escudero", "lancero", "apoyo"]:
				var d := u.pos().distance_to(w.pos()) - (5.0 if u.role == "escudero" else 0.0)
				if d < gd:
					gd = d
					guard = u
		if guard != null:
			guard.job = "interponer"
			guard.goal = w.pos() + (attacker - w.pos()).limit_length(0.9)

# ------------------------------------------------------------------ cada uno
func _unit_step(u: SquadUnit, s: Dictionary, dt: float) -> void:
	var n := u.node
	if u.is_npc() and n.es_nino():
		return
	if n is Enemy:
		n.t += dt
		if n.state == "dead":
			n.moving = false
			if n.t >= EnemyDirector.cfg("muerto_s"):
				world.enemies.remove(n.id)
			return
	else:
		n.moving = false
	if u.down():
		u.action = ""
		tokens.release(u.key)
		if n is Enemy:
			n.moving = false
			u.down_t += dt
			if u.down_t >= cfg("desangra_s"):        # nadie llegó
				world.enemies._die(n)
		return
	u.down_t = 0.0
	if n.has_meta("puesto") and not u.surrendered():       # apostado en lo alto: lo lleva la campana
		u.cool = maxf(0.0, u.cool - dt)
		world.alarm.step_post(u, s, dt)
		return
	if u.surrendered():
		n.moving = false
		_show(u, "surrender")
		if foes_near(u, cfg("rendido_libre_m")) == null:
			_surrender_end(u, s, dt)
		return
	u.cool = maxf(0.0, u.cool - dt)
	if u.hurt_t > 0.0:
		u.hurt_t -= dt
		_show(u, "hurt")
		return
	u.think_t -= dt
	if u.think_t <= 0.0:
		u.think_t += cfg("piensa_s")
		var foes := foes_of(u.side)
		board.perceive(u, foes)
		board.share(u, s["standing"])
		_decide(u, s, foes)
		if u.out():
			return
	if u.action != "":
		_attack_step(u, dt)
		return
	_move_step(u, s, dt)

func foes_near(u: SquadUnit, r: float) -> SquadUnit:
	for f: SquadUnit in foes_of(u.side):
		if f.pos().distance_to(u.pos()) <= r and board.sees_line(u.pos(), f.pos()):
			return f
	return null

## Elige rival: lo conocido, con el fuego concentrado en el marcado.
func _pick(u: SquadUnit, s: Dictionary) -> SquadUnit:
	var me := u.pos()
	var best: SquadUnit = null
	var bs := -INF
	for k in u.known:
		var e: Variant = board.ready(u, k)
		var f: SquadUnit = units.get(k)
		if e == null or f == null or not is_instance_valid(f.node) or f.out() or not hostile(u.side, f.side):
			continue
		var d := me.distance_to(e["pos"])
		var score := -d
		if u.role == "arquero":
			score = threat_score(f) * 2.0 - d * 0.3 + (3.0 if k == s["mark"] else 0.0)
		else:
			score += (1.5 if k == s["mark"] else 0.0) + (1.5 if k == u.target else 0.0) - (tokens.count(k, "golpe") * 1.0)
		if score > bs:
			bs = score
			best = f
	return best

func _decide(u: SquadUnit, s: Dictionary, foes: Array) -> void:
	if u.action != "":
		return
	var me := u.pos()
	u.run = false
	if u.rescue != 0:
		var c: SquadUnit = units.get(u.rescue)
		if c != null and is_instance_valid(c.node) and c.down():
			u.job = "rescatar"
			tokens.release(u.key)
			return
		u.rescue = 0
		u.job = "hold"
	var f := _pick(u, s)
	u.target = 0 if f == null else f.key
	var at: Vector2 = me if f == null else u.known[f.key]["pos"]
	var d := me.distance_to(at)

	if s["broken"]:
		u.job = "replegar"
		var near := foes_near(u, 3.0)
		if near != null and s["morale"] < float(data["moral"]["rinde"]) and u.side != "aliados" \
				and not (u.node is Enemy and EnemyDirector.species(u.node.kind).get("jefe", false)):
			_give_up(u)
		return
	if u.job == "interponer":
		if f != null and d <= _reach(u):
			_try_strike(u, f, at)
		return
	u.job = "hold"
	if s["order"] == "replegar":
		u.job = "replegar"
		if f != null and d <= _reach(u):
			_try_strike(u, f, at)
		return
	if u.node.has_meta("asalto") and world.raids.wants(u, f, at, d):     # romper, robar o irse
		u.job = "asalto"
		tokens.release(u.key)
		return
	if f == null:
		return
	var hurt := u.own_health() < cfg("rotar_vida")
	if u.role == "arquero":
		if d <= float(data["arco"]["cerca_m"]):
			if not _try_strike(u, f, at):
				u.job = "apartarse"
				u.goal = me + (me - at).normalized() * 3.0
		elif d <= float(data["arco"]["alcance_m"]) and f.key == u.target:
			_try_shoot(u, f, at)
		elif s["order"] == "atacar":
			u.job = "acercarse"
			u.goal = at
		return
	if u.role in ["sanador", "vigia"] or hurt:
		if d <= _reach(u):
			_try_strike(u, f, at)
		return
	# cuerpo a cuerpo: solo quien tiene ficha se adelanta
	var engage := cfg("entra_m")
	if s["order"] == "atacar":
		engage = cfg("persigue_m")
	elif s["order"] == "reunir":
		engage = _reach(u)
	if d <= engage and tokens.take(u.key, f.key, "golpe", int(data["fichas"]["golpe"]), clock + 1.5):
		u.job = "atacar"
		u.run = d > 3.0
		u.goal = at
		if d <= _reach(u):
			_try_strike(u, f, at)
		return
	# sin ficha: si hay un arquero enfrente con línea, se busca dónde cortarla
	if u.role != "escudero" and f.role == "arquero" and d > 4.0 and board.sees_line(me, at):
		if clock >= u.spot_t:
			u.spot_t = clock + 1.2
			u.spot = spots.best(u, at, false, 0.0)
		if u.spot != Vector2.INF and spots.covered_from(u.spot, at):
			u.job = "cubrirse"
			u.goal = u.spot

func _reach(u: SquadUnit) -> float:
	if u.node is Enemy:
		return float(EnemyDirector.species(u.node.kind).get("alcance_m", 1.4))
	if u.role == "arquero":
		return 1.3
	var id := String(u.node.ficha["equipo"].get("herramienta", {}).get("id", ""))
	return float(Combat.melee(id)["alcance"])

func _try_strike(u: SquadUnit, f: SquadUnit, at: Vector2) -> bool:
	u.node.yaw = atan2(at.x - u.pos().x, at.y - u.pos().y)
	if u.cool > 0.0 or not tokens.take(u.key, f.key, "golpe", int(data["fichas"]["golpe"]), clock + 1.5):
		return false
	u.target = f.key
	u.shot = false
	u.action = "windup"
	u.act_t = 0.0
	return true

func _try_shoot(u: SquadUnit, f: SquadUnit, at: Vector2) -> void:
	var me := u.pos()
	u.job = "apuntar"
	var clear := u.node.has_meta("alto") or (board.sees_line(me, at) and not spots.ally_in_line(u, me, at))   # desde lo alto se tira por encima
	if not clear:
		if clock >= u.spot_t:
			u.spot_t = clock + 1.0
			u.spot = spots.best(u, at, true, float(data["arco"]["ideal_m"]))
		if u.spot != Vector2.INF and me.distance_to(u.spot) > 0.3:
			u.job = "buscar_tiro"
			u.goal = u.spot
		return
	u.node.yaw = atan2(at.x - me.x, at.y - me.y)
	if u.cool > 0.0 or not tokens.take(u.key, f.key, "tiro", int(data["fichas"]["tiro"]), clock + 2.0):
		return
	u.shot = true
	u.aim = f.pos()
	u.action = "windup"
	u.act_t = 0.0

func _warn(u: SquadUnit) -> float:
	if u.shot:
		return float(data["arco"]["tensar_s"])
	if u.node is Enemy:
		return maxf(float(EnemyDirector.species(u.node.kind).get("aviso_s", 0.5)), EnemyDirector.cfg("aviso_min_s"))
	return float(data["persona"]["aviso_s"])

func _attack_step(u: SquadUnit, dt: float) -> void:
	u.act_t += dt
	var f: SquadUnit = units.get(u.target)
	if u.action == "windup":
		_show(u, "windup")
		if f == null or not is_instance_valid(f.node) or f.out():
			_end_attack(u, 0.0)
			return
		if u.act_t < _warn(u):
			return
		_resolve(u, f)
		u.action = "recover"
		u.act_t = 0.0
	_show(u, "attack")
	if u.act_t >= float(data["persona"]["recupera_s"]):
		_end_attack(u, float(data["arco"]["cadencia_s"] if u.shot else data["persona"]["cadencia_s"]))

func _end_attack(u: SquadUnit, cool: float) -> void:
	u.action = ""
	u.cool = cool
	tokens.release(u.key)
	_show(u, "idle")

## El golpe o la flecha llegan: solo al rival elegido (nunca a un compañero) y nunca a través de un muro.
func _resolve(u: SquadUnit, f: SquadUnit) -> void:
	var me := u.pos()
	var at := f.pos()
	var enemy: Enemy = u.node as Enemy
	if enemy != null:
		enemy.blows += 1
		world.enemies._net_dirty = true
	if u.shot:
		if not u.node.has_meta("alto") and (not board.line(me, u.aim) or spots.ally_in_line(u, me, u.aim)):
			return
		world.combat.show_arrow(me, u.aim)
		if at.distance_to(u.aim) <= 0.8:
			damage(f, _damage_of(u), me)
		return
	if me.distance_to(at) <= _reach(u) + 0.35 and Combat.in_arc(me, u.node.yaw, at, 70.0) \
			and board.line(me, at):
		damage(f, _damage_of(u), me)

func _damage_of(u: SquadUnit) -> float:
	if u.node is Enemy:
		var s := EnemyDirector.species(u.node.kind)
		return float(s.get("dano_arco" if u.shot else "dano", 8)) * float(world.enemies.rules()["dano"])
	if u.shot:
		return float(data["arco"]["dano"])
	var id := String(u.node.ficha["equipo"].get("herramienta", {}).get("id", ""))
	return float(Combat.melee(id)["dano"])

func damage(f: SquadUnit, dmg: float, from: Vector2) -> void:
	if f.out():
		return
	f.hit_at = clock
	if f.is_player():
		world.combat.hit_player(f.node.peer_id, dmg, from)
	elif f.is_npc():
		world.npcs.golpear(f.node, dmg, from)
	else:
		world.enemies.hurt(f.node, dmg, 0, from)

## Un miembro recibe un golpe (lo llaman EnemyDirector.hurt y NpcDirector.golpear). Devuelve el daño tras el escudo.
func defend(n: Node, dmg: float, from: Vector2) -> float:
	var u: SquadUnit = units.get(n.get_instance_id())
	if u == null:
		return dmg
	u.hit_at = clock
	if n is NPC:
		dmg *= 1.0 - float(n.ficha.get("proteccion", 0.0))     # armadura de la armería (milicia)
	var to := from - u.pos()
	var front := to.length() < 0.3 or Vector2(sin(u.node.yaw), cos(u.node.yaw)).dot(to.normalized()) > 0.3
	if u.role == "escudero" and front and u.action == "":
		dmg *= 1.0 - float(data["persona"]["escudo"])
	elif u.node is Enemy and u.action != "windup":
		u.hurt_t = EnemyDirector.cfg("herido_s")
	# quien golpea queda a la vista (y se reacciona)
	for f: SquadUnit in foes_of(u.side):
		if f.pos().distance_to(from) < 0.5:
			board.note(u, f.key, from, false)
			break
	return dmg

## Un bandido sin vida queda en el suelo: los suyos pueden rescatarlo.
func fall(e: Enemy) -> void:
	var u: SquadUnit = units.get(e.get_instance_id())
	e.set_state("down")
	e.moving = false
	e.remove_from_group(CombatNet.TARGETS)
	if u != null:
		u.action = ""
		u.down_t = 0.0
		tokens.release(u.key)

func _give_up(u: SquadUnit) -> void:
	u.action = ""
	tokens.release(u.key)
	u.job = "rendido"
	if u.node is Enemy:
		u.node.set_state("surrender")
		u.node.remove_from_group(CombatNet.TARGETS)
	else:
		world.npcs._estado(u.node, "rendido")

## Un rendido al que dejan en paz acaba marchándose (los enemigos) o vuelve con los suyos.
func _surrender_end(u: SquadUnit, s: Dictionary, dt: float) -> void:
	u.help_t += dt
	if u.help_t < cfg("rendido_s"):
		return
	if u.node is Enemy:
		world.enemies.remove(u.node.id)
	else:
		world.npcs._estado(u.node, "ocio")
		_leave(u, s)

func _move_step(u: SquadUnit, s: Dictionary, dt: float) -> void:
	var goal := u.slot if u.job in ["hold", "apuntar"] else u.goal
	var run := u.run
	match u.job:
		"asalto":
			world.raids.step_unit(u, dt)
			return
		"rescatar":
			_rescue_step(u, s, dt)
			return
		"replegar":
			var turn := int(clock / cfg("turno_s")) % 2
			var home: Vector2 = s["point"]
			var idx: int = s["units"].find(u)
			# retirada por turnos: medio grupo se mueve mientras el otro da la cara (rotos: corren todos)
			if not s["broken"] and idx % 2 != turn:
				_show(u, "idle")
				var f: SquadUnit = units.get(u.target)
				if f != null and is_instance_valid(f.node):
					u.node.yaw = atan2(f.pos().x - u.pos().x, f.pos().y - u.pos().y)
				return
			goal = home + Vector2.from_angle(idx * 2.4) * (0.5 + 0.25 * (idx % 4))
			run = true
	var speed := cfg("correr" if run or u.pos().distance_to(goal) > 5.0 else "andar")
	var moved := spots.walk(u, goal, speed, dt)
	u.node.moving = moved
	_show(u, ("run" if speed > cfg("andar") else "walk") if moved else "idle")

## Llegar al caído, arrastrarlo atrás y levantarlo.
func _rescue_step(u: SquadUnit, s: Dictionary, dt: float) -> void:
	var c: SquadUnit = units.get(u.rescue)
	if c == null or not is_instance_valid(c.node) or not c.down():
		u.rescue = 0
		u.job = "hold"
		return
	var me := u.pos()
	if me.distance_to(c.pos()) > 1.3:
		var moved := spots.walk(u, c.pos(), cfg("correr"), dt)
		u.node.moving = moved
		_show(u, "run" if moved else "idle")
		return
	var near := foes_near(u, cfg("seguro_m"))
	var safe: Vector2 = s["center"] - Vector2(s["dir"]) * 5.0
	if near != null and me.distance_to(safe) > 0.8:
		var moved := spots.walk(u, safe, cfg("arrastrar"), dt)
		u.node.moving = moved
		_show(u, "walk")
		if c.pos().distance_to(u.pos()) > 0.9:       # el caído viene detrás (con las mismas paredes)
			var back := spots.walk(c, u.pos() + (c.pos() - u.pos()).limit_length(0.8), cfg("arrastrar") * 1.6, dt)
			c.node.moving = back
		if moved:
			u.help_t = 0.0
			return
	_show(u, "idle")
	u.help_t += dt
	if u.help_t < cfg("vendar_sanador_s" if u.role == "sanador" else "vendar_s"):
		return
	_revive(c)
	u.rescue = 0
	u.job = "hold"

func _revive(c: SquadUnit) -> void:
	c.rescuer = 0
	c.down_t = 0.0
	if c.node is NPC:
		world.npcs.curar(c.node, cfg("vendas_cura"))
	elif c.node is Enemy:
		c.node.hp = c.node.max_hp * cfg("vendas_cura") / 100.0
		c.node.set_state("idle")
		c.node.add_to_group(CombatNet.TARGETS)
		world.enemies._net_dirty = true

## Lo que se ve: estado (enemigos) o animación (personas).
func _show(u: SquadUnit, what: String) -> void:
	var n := u.node
	if n is Enemy:
		var st := what
		if what in ["walk", "run"]:
			st = "flee" if u.job == "replegar" else "chase"
		elif what == "idle":
			st = "block" if u.role == "escudero" and u.target != 0 else "idle"
		if n.state != st:
			n.set_state(st)
		return
	var npc: NPC = n
	match what:
		"windup", "attack": npc.anim = "attack_slash1"
		"surrender": npc.anim = "crouch"
		"hurt": npc.anim = "hurt"
		"idle": npc.anim = "block" if u.role == "escudero" and u.target != 0 else "idle"
		_: npc.anim = what
	if not npc.state in ["herido", "rendido", "caido"]:
		world.npcs._estado(npc, "pelear")
