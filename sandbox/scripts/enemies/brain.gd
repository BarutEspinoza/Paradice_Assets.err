# © 2026 Byleem Codex.
class_name EnemyBrain
extends RefCounted
## Conducta de un enemigo en el servidor: patrullar, sospechar, perseguir, perder de vista, buscar, volver y atacar.
## Decide a `ia_hz`; los tiempos de ataque y el movimiento van en cada fotograma.

static func step(d: EnemyDirector, e: Enemy, players: Array, dt: float) -> void:
	e.t += dt
	var s := EnemyDirector.species(e.kind)
	match e.state:
		"dead":
			e.moving = false
			return
		"hurt":
			e.moving = false
			if e.t >= EnemyDirector.cfg("herido_s"):
				if d.rules()["agresivos"]:
					e.set_state("chase")
				else:
					_flee_from(e, s, e.last_pos)
		"windup":
			_windup(d, e, s, players, dt)
		"attack":
			_attack(d, e, s, players, dt)
		_:
			e.think_t -= dt
			if e.think_t <= 0.0:
				var gap := 1.0 / EnemyDirector.cfg("ia_hz")
				e.think_t += gap
				e.think_t = maxf(e.think_t, 0.0)
				_think(d, e, s, players)
			_walk(d, e, players, dt)

static func _by_id(players: Array, id: int) -> Player:
	for p in players:
		if p.peer_id == id:
			return p
	return null

# ------------------------------------------------------------------ decidir
static func _think(d: EnemyDirector, e: Enemy, s: Dictionary, players: Array) -> void:
	var me := e.combat_pos()
	if s.get("teme_fuego", false):
		var fire := d.fire_near(me)
		if fire == Vector2.INF and d.is_lit(me):
			fire = e.last_pos
		if fire != Vector2.INF:
			_flee_from(e, s, fire)
			return
	if e.state == "flee":
		if e.t < 4.0:
			return
		_go_home(e)
	if not d.rules()["agresivos"]:
		e.provoked = false
		_patrol(d, e, s)
		return

	# percepción: primero la vista (la presa actual pesa un poco más), después el oído
	var seen: Player = null
	var heard: Player = null
	var best := INF
	if d.age >= e.ignore_until:
		for p in players:
			var dist := me.distance_to(Vector2(p.px, p.pz)) - (1.5 if p.peer_id == e.target else 0.0)
			if dist < best and d.sees(e, p):
				seen = p
				best = dist
		if seen == null:
			for p in players:
				if d.hears(e, p):
					heard = p
					break
	if seen != null:
		e.target = seen.peer_id
		e.last_pos = Vector2(seen.px, seen.pz)
		e.seen_at = d.age
		_tell_pack(d, e)

	var engaged: bool = e.state in ["chase", "search"] or e.provoked
	var dist_t := me.distance_to(e.last_pos)
	if not engaged:
		if seen != null and dist_t <= float(s["provoca_m"]):
			# reacción humana, y los neutrales además advierten antes de enfadarse
			if e.state != "alert":
				e.set_state("alert")
			elif e.t >= maxf(float(s["advierte_s"]), EnemyDirector.cfg("reaccion_s")) or (dist_t <= float(s["encima_m"]) and e.t >= EnemyDirector.cfg("reaccion_s")):
				e.provoked = true
				e.set_state("chase")
			e.moving = false
			e.speed = 0.0
			e.goal = me
			_face(e, e.last_pos)
			return
		if heard != null and float(s["advierte_s"]) <= 0.0 and float(s["provoca_m"]) >= float(s["vista_m"]):
			# los cazadores van a mirar lo que han oído (con error, peor cuanto más lejos)
			e.target = heard.peer_id
			var at := Vector2(heard.px, heard.pz)
			e.last_pos = at + Vector2.from_angle(randf() * TAU) * me.distance_to(at) * 0.15
			e.seen_at = d.age
			e.set_state("search")
		else:
			if e.state == "alert":
				e.set_state("idle")
			_patrol(d, e, s)
			return

	# perseguir, perder de vista, buscar y volver
	var lost := d.age - e.seen_at
	if me.distance_to(e.home) > float(s.get("abandono_m", EnemyDirector.cfg("abandono_m"))):      # el territorial no se aleja
		e.ignore_until = d.age + 5.0
		_go_home(e)
		return
	if lost > EnemyDirector.cfg("olvido_s") or _by_id(players, e.target) == null:
		_go_home(e)
		return
	if seen == null:
		if heard != null and heard.peer_id == e.target:
			e.last_pos = Vector2(heard.px, heard.pz)
			e.seen_at = d.age
		if e.state == "chase" and lost > 0.5 and (me.distance_to(e.last_pos) < 0.8 or lost > 2.5):
			e.set_state("search")
		if e.state == "search":
			if e.t >= EnemyDirector.cfg("buscar_s"):
				_go_home(e)
				return
			# va al último sitio y mira alrededor
			e.speed = float(s["vel"]) * 0.6
			if me.distance_to(e.goal) < 0.5 or e.t < 0.2:
				e.goal = e.last_pos if me.distance_to(e.last_pos) > 1.0 else e.last_pos + Vector2.from_angle(randf() * TAU) * 2.5
			return
		e.goal = e.last_pos
		e.speed = float(s["vel"])
		return
	if e.state != "chase":
		e.set_state("chase")
	var tgt := Vector2(seen.px, seen.pz)
	var gap := me.distance_to(tgt)
	var safe: bool = s.get("teme_fuego", false) and (d.is_lit(tgt) or d.fire_near(tgt) != Vector2.INF)
	var ready: bool = not safe and d.age >= e.cool_until and not d.respite(seen.peer_id)
	if ready and d.attackers() < int(EnemyDirector.cfg("atacantes_max")):
		if gap <= float(s["ataque_desde_m"]) and (not s.get("embiste", false) or gap >= 1.2):
			_start_windup(e, s, tgt)
			return
		# acercarse a distancia de golpe (el que embiste y está pegado toma carrera)
		if s.get("embiste", false) and gap < 1.2:
			e.goal = me + (me - tgt).normalized() * 3.0
		else:
			e.goal = tgt
		e.speed = float(s["vel"])
	else:
		# sin turno: rodear y amenazar
		var ring := float(s["rodea_m"]) + (4.0 if safe else 0.0)
		var from := (me - tgt).normalized() if gap > 0.01 else Vector2.RIGHT
		e.goal = tgt + from.rotated(e.orbit * 0.5) * ring
		e.speed = float(s["vel"]) * 0.7

## La manada se entera de lo que ve uno de los suyos (si está al alcance de la voz).
static func _tell_pack(d: EnemyDirector, e: Enemy) -> void:
	if e.pack == 0:
		return
	for id in d.list:
		var o: Enemy = d.list[id]
		if o == e or o.pack != e.pack or not o.state in ["idle", "patrol", "search"] or o.combat_pos().distance_to(e.combat_pos()) > 20.0:
			continue
		o.target = e.target
		o.last_pos = e.last_pos
		o.seen_at = e.seen_at
		if o.state != "search":
			o.set_state("search")

static func _go_home(e: Enemy) -> void:
	e.target = 0
	e.provoked = false
	e.goal = e.home
	e.speed = float(EnemyDirector.species(e.kind)["vel_patrulla"]) * 1.4
	e.set_state("return")

static func _flee_from(e: Enemy, s: Dictionary, from: Vector2) -> void:
	var away := (e.combat_pos() - from).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	e.goal = e.combat_pos() + away * 6.0
	e.speed = float(s["vel"])
	e.target = 0
	e.provoked = false
	if e.state != "flee":
		e.set_state("flee")

static func _patrol(d: EnemyDirector, e: Enemy, s: Dictionary) -> void:
	var me := e.combat_pos()
	match e.state:
		"return":
			if me.distance_to(e.home) < 0.8 or e.t > 15.0:
				e.home = me
				e.set_state("idle")
		"patrol":
			if me.distance_to(e.goal) < 0.4 or e.t > 6.0:
				e.set_state("idle")
				e.wait_t = randf_range(1.0, 3.0)
				e.speed = 0.0
		"idle":
			e.speed = 0.0
			if e.t >= e.wait_t:
				var winter: bool = s.get("invierno_casas", false) and d.world.sky.season_at(e.home.x, e.home.y) == 3
				if winter:
					e.home = d.winter_home(e.home)
				e.goal = e.home + Vector2.from_angle(randf() * TAU) * randf_range(1.0, EnemyDirector.cfg("patrulla_m"))
				if winter and d.sheltered(e.goal):       # rondan las casas, sin entrar en la luz ni en el hogar
					e.set_state("idle")
					e.wait_t = 0.5
					return
				e.speed = float(s["vel_patrulla"])
				e.set_state("patrol")
		_:
			e.speed = 0.0
			e.set_state("idle")

# ------------------------------------------------------------------ atacar
static func _face(e: Enemy, to: Vector2) -> void:
	var v := to - e.combat_pos()
	if v.length() > 0.05:
		e.yaw = atan2(v.x, v.y)

static func _start_windup(e: Enemy, _s: Dictionary, tgt: Vector2) -> void:
	_face(e, tgt)
	e.aim = (tgt - e.combat_pos()).normalized()
	e.moving = false
	e.warned = 0.0
	e.set_state("windup")

static func _windup(d: EnemyDirector, e: Enemy, s: Dictionary, players: Array, _dt: float) -> void:
	var p := _by_id(players, e.target)
	if p == null:
		_go_home(e)
		return
	# el que embiste fija la línea al empezar: apartarse la esquiva
	if not s.get("embiste", false):
		var at := Vector2(p.px, p.pz)
		if d.line_clear(e.combat_pos(), at):
			_face(e, at)
			e.aim = (at - e.combat_pos()).normalized()
	# el aviso dura lo que el dibujo tarda en lanzarse (anim.json), nunca menos que el de los datos
	var warn := maxf(maxf(float(s["aviso_s"]), EnemySheets.warn_s(e.kind)), EnemyDirector.cfg("aviso_min_s"))
	if e.t >= warn:
		e.warned = e.t
		e.hit_done = false
		e.charged = 0.0
		e.set_state("attack")

static func _attack(d: EnemyDirector, e: Enemy, s: Dictionary, players: Array, dt: float) -> void:
	var before := e.combat_pos()
	var lunge := e.t - dt <= float(s["golpe_s"]) and e.charged >= 0.0
	var hit_at := EnemySheets.hit_delay_s(e.kind)     # segundos del lanzamiento al fotograma de impacto
	var charger: bool = s.get("embiste", false)
	e.moving = lunge
	if lunge:
		var p := _by_id(players, e.target)
		# el salto y el mordisco no atraviesan a la presa; la embestida sigue de largo
		var close: bool = p != null and before.distance_to(Vector2(p.px, p.pz)) < 0.7 and not charger
		# el que no embiste llega justo en el impacto: el resto del avance ya va dibujado en el fotograma
		if not close and (charger or e.t <= hit_at + 0.001):
			Movement.step(d.world.wg, e.st, e.aim, false, dt, float(s["vel_ataque"]), d.world.solids_near)
		for q in players:
			if e.hit_done or e.t < hit_at - 0.001:
				break
			var at := Vector2(q.px, q.pz)
			if e.combat_pos().distance_to(at) <= float(s["alcance_m"]) and absf(q.py - e.st.y) < 1.4 \
					and Combat.in_arc(e.combat_pos(), e.yaw, at, 70.0) and d.line_clear(e.combat_pos(), at):
				d.strike(e, q)
		# contra un muro o un árbol la embestida se acaba
		if charger and not close and e.combat_pos().distance_to(before) < float(s["vel_ataque"]) * dt * 0.3:
			e.charged = -1.0
	elif e.t >= (float(s["golpe_s"]) if e.charged >= 0.0 else 0.0) + float(s["recupera_s"]):
		e.cool_until = d.age + float(s["cadencia_s"])
		e.charged = 0.0
		e.set_state("chase")

# ------------------------------------------------------------------ moverse
static func _walk(d: EnemyDirector, e: Enemy, players: Array, dt: float) -> void:
	var me := e.combat_pos()
	var v := e.goal - me
	var p := _by_id(players, e.target)
	var stop := 0.15
	if p != null and e.goal.distance_to(Vector2(p.px, p.pz)) < 0.5:
		stop = 1.0
	if e.speed <= 0.0 or v.length() <= stop or not e.state in ["patrol", "chase", "search", "return", "flee"]:
		e.moving = false
		if e.state == "search":
			e.yaw += dt * 2.0       # mira alrededor
		return
	var dir := v.normalized()
	# separarse de los demás
	for id in d.list:
		var o: Enemy = d.list[id]
		if o != e and o.state != "dead":
			var away := me - o.combat_pos()
			if away.length() < 0.9 and away.length() > 0.001:
				dir += away.normalized() * (0.9 - away.length())
	dir = dir.limit_length(1.0)
	Movement.step(d.world.wg, e.st, dir, false, dt, e.speed, d.world.solids_near)
	var moved := e.combat_pos() - me
	e.moving = moved.length() > e.speed * dt * 0.1
	if e.moving:
		e.yaw = atan2(moved.x, moved.y)
