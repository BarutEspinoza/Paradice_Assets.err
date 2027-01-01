# © 2026 Byleem Codex.
class_name EnemyDirector
extends Node
## Enemigos (hijo de World, autoridad del servidor): aparición, IA, golpes, botín y réplica.
## El servidor simula; los clientes solo reciben posición, orientación, estado y vida, y dibujan.
## Números en data/enemigos.json.

## Servidor: un golpe de enemigo ha llegado a un jugador (dmg 0 = rodando). `warned` = segundos de aviso.
signal struck(enemy_id: int, peer: int, warned: float, dmg: float)

const GROUP := "enemy"
const ATTACKING := ["windup", "attack"]
const BLOCKS_SIGHT := ["muro", "ventana", "puerta"]   # la puerta abierta no tiene caja: se ve por ella
const FIRES := ["fogata", "antorcha", "farol"]
const ROWS_PER_PACKET := 8
const SIGHT_MAX := 96.0          # m: nadie ve ni dispara más lejos (y entre planos el rayo sería de cientos de km)

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemigos.json"))

var world: World
var auto_spawn := true
var frozen := false              # pruebas: la IA y el movimiento se detienen (la réplica sigue)
var lit_fn: Callable             # (pos: Vector2) -> bool. Sustituible; por defecto world.lights.is_lit
var list: Dictionary = {}        # id -> Enemy
var age := 0.0                   # segundos simulados desde que arrancó este mundo
var _wg: WorldGen = null
var _next := 1
var _next_pack := 1
var _spawn_t := 0.0
var _net_t := 0.0
var _seq := 0
var _seen_seq := 0
var _net_dirty := false
var _sent_any := false
var _next_ok: Dictionary = {}    # especie -> age a partir de la que puede volver a aparecer (las raras)
var _hit_at: Dictionary = {}     # peer -> age del último golpe recibido
var _dead: Dictionary = {}       # peer -> estaba caído
var _calm: Dictionary = {}       # peer -> age hasta la que se le ignora (recién reaparecido)

static func cfg(key: String) -> float:
	return float(data["ajustes"][key])

static func species(kind: String) -> Dictionary:
	return data["especies"][kind]

func rules() -> Dictionary:
	return data["dificultad"].get(world.difficulty, data["dificultad"]["normal"])

func is_lit(pos: Vector2) -> bool:
	if lit_fn.is_valid():
		return lit_fn.call(pos)
	return world.lights.is_lit(pos)

# ------------------------------------------------------------------ bucle
## Si el mundo se cierra o cambia, los enemigos desaparecen con él.
func _check_world() -> bool:
	if world == null:
		return false
	var wg: WorldGen = world.wg if world.started else null
	if wg != _wg:
		clear()
		_wg = wg
		if wg != null:
			EnemySheets.preload_all()    # al abrir el mundo, para que no haya tirón con el primer bicho
	return _wg != null

func clear() -> void:
	for id in list:
		list[id].queue_free()
	list.clear()
	_next_ok.clear()
	_hit_at.clear()
	_dead.clear()
	_calm.clear()
	age = 0.0
	_spawn_t = 0.0
	_seen_seq = 0
	_sent_any = false

## Lo llama World en el servidor en cada fotograma.
func tick(dt: float) -> void:
	if not _check_world():
		return
	if not frozen:
		age += dt
		var players := _players()
		for id in list.keys():
			var e: Enemy = list[id]
			if species(e.kind).has("persona") and e.squad == 0 and e.state != "dead":
				world.squads.form([e], "bandidos")       # las personas solo saben pelear en grupo
			if e.squad != 0:
				continue          # la mueve la táctica de grupo (world.squads)
			EnemyBrain.step(self, e, players, dt)
			if e.state == "dead" and e.t >= cfg("muerto_s"):
				remove(id)
		_spawn_t += dt
		if _spawn_t >= cfg("aparece_cada_s"):
			_spawn_t = 0.0
			_despawn(players)
			if auto_spawn and age >= cfg("gracia_s"):
				try_spawn()
	_net_t += dt
	if _net_dirty or _net_t >= 1.0 / cfg("red_hz"):
		_send()

func _process(delta: float) -> void:
	if not _check_world():
		return
	var server := multiplayer.is_server()
	for id in list:
		list[id].draw(delta, server)

## Jugadores en pie a los que se puede atacar.
func _players() -> Array:
	var res: Array = []
	if world.players_root == null:
		return res
	for p in world.players_root.get_children():
		var id: int = p.peer_id
		if p.hp <= 0.0:
			_dead[id] = true
			continue
		if world.air.aloft(id):
			continue
		if _dead.erase(id):
			_calm[id] = age + cfg("reaparecido_s")
		if age >= float(_calm.get(id, 0.0)):
			res.append(p)
	return res

func attackers() -> int:
	var n := 0
	for id in list:
		if list[id].squad == 0 and list[id].state in ATTACKING:
			n += 1
	return n

func respite(peer: int) -> bool:
	return age - float(_hit_at.get(peer, -100.0)) < cfg("respiro_s")

## Para la cama: ¿hay algún enemigo vivo a menos de `r` metros?
func near(pos: Vector2, r: float) -> bool:
	for id in list:
		if not list[id].state in ["dead", "down", "surrender"] and list[id].combat_pos().distance_to(pos) < r:
			return true
	return world.bosses.near(pos, r)

# ------------------------------------------------------------------ aparecer y desaparecer
## Crea un enemigo sin comprobar las reglas de aparición (ver can_spawn_at).
func spawn(kind: String, pos: Vector2, pack: int = 0) -> Enemy:
	_check_world()
	var e := _make(_next, kind)
	_next += 1
	e.pack = pack
	Movement.place(world.wg, e.st, pos.x, pos.y)
	e.st.floor_fn = world.building.floor_h
	e.home = pos
	e.goal = pos
	e.sync_pos()
	e.yaw = randf() * TAU
	e.think_t = randf() / cfg("ia_hz")      # IA escalonada
	_net_dirty = true
	return e

func _make(id: int, kind: String) -> Enemy:
	var e := Enemy.new()
	e.setup(self, id, kind)
	list[id] = e
	world.add_child(e)
	if multiplayer.is_server():
		e.add_to_group(CombatNet.TARGETS)
	return e

func remove(id: int) -> void:
	if not list.has(id):
		return
	var e: Enemy = list[id]
	e.remove_from_group(GROUP)
	e.remove_from_group(CombatNet.TARGETS)
	e.queue_free()
	list.erase(id)
	_net_dirty = true

func _count(kind: String = "", around: Vector2 = Vector2.INF) -> int:
	var n := 0
	for id in list:
		var e: Enemy = list[id]
		if e.state != "dead" and (kind == "" or e.kind == kind) and (around == Vector2.INF or e.combat_pos().distance_to(around) <= cfg("borrar_m")):
			n += 1
	return n

## "" si `kind` puede aparecer en `pos`; si no, el motivo.
func can_spawn_at(kind: String, pos: Vector2) -> String:
	var s := species(kind)
	# bajo tierra solo lo que vive en las capas 1-4; en el fondo del mar y en los interiores, nada de tierra
	var plane := world.wg.plane_of(pos.x, pos.y)
	if plane != 0 and (plane > 4 or not s.get("subterraneo", false)):
		return "capa"
	var day := world.clock.day()
	if not rules()["agresivos"] and s.get("teme_fuego", false):
		return "dificultad"
	if day <= 1 and kind != "limo":
		return "primera_noche"
	if day < int(s["desde_dia"]):
		return "dia_temprano"
	if s.get("hiberna", false) and world.sky.season_at(pos.x, pos.y) == 3:
		return "hiberna"
	if s.has("cupo_global") and _count(kind) >= int(s["cupo_global"]):
		return "cupo"
	var night := Clock.is_night(world.hora)
	if plane == 0 and ((s["momento"] == "dia" and night) or (s["momento"] == "noche" and not night)):
		return "hora"
	var players: Array = world.players_root.get_children() if world.players_root != null else []
	for p in players:
		if pos.distance_to(Vector2(p.px, p.pz)) < cfg("aparece_min_m"):
			return "cerca_jugador"
	var total := int(round(cfg("cupo_global") * float(rules()["cupo"])))
	if _count() >= total:
		return "cupo"
	if day <= 1 and _count(kind) >= int(s["cupo_por_jugador"]) * maxi(players.size(), 1):
		return "cupo"
	if is_lit(pos):
		return "luz"
	var tile := Vector2i(floori(pos.x), floori(pos.y))
	if not world.building.room_at(tile).is_empty():
		return "hogar"
	if pos.distance_to(Vector2(0.5, 0.5)) < cfg("inicio_libre_m"):
		return "inicio"
	var wg := world.wg
	if wg.tile_is_water(pos.x, pos.y) or wg.level(tile.x, tile.y) >= 1000 or wg.off_limits(tile.x, tile.y) \
			or wg.solid_tile(tile.x, tile.y):
		return "terreno"
	if s.has("bosque_profundo_m") and not deep_forest(pos, float(s["bosque_profundo_m"])):
		return "bosque"
	if world.building.column_used(tile) or not world.get_bld(tile).is_empty():
		return "obstaculo"
	for o in world.solids_near(pos.x, pos.y):
		if pos.distance_to(Vector2(o[0], o[1])) < float(o[4]) + maxf(o[2], o[3]) + float(s["radio"]):
			return "obstaculo"
	return ""

## Bosque en el punto y en los ocho de alrededor a `r` metros.
func deep_forest(pos: Vector2, r: float) -> bool:
	var wg := world.wg
	for i in 9:
		var q := pos if i == 8 else pos + Vector2.from_angle(TAU * i / 8.0) * r
		var forest: bool = wg.region_at(floori(q.x), floori(q.y)) == WorldGen.R_FOREST if wg.gen >= 2 \
				else wg.biome_ids[wg.biome_index(floori(q.x), floori(q.y))] == "bosque"
		if not forest:
			return false
	return true

# ------------------------------------------------------------------ invierno: los lobos bajan a las casas
## La casa o cama de jugador más cercana dentro de `invierno_casas_m`, o Vector2.INF.
func nearest_house(pos: Vector2) -> Vector2:
	var best := Vector2.INF
	var reach := cfg("invierno_casas_m")
	var all: Array = []
	for h in world.building.homes.values():
		all.append(Vector2(h.x + 0.5, h.z + 0.5))
	for b in world.rest.beds.values():
		all.append(Vector2(b.x + 0.5, b.y + 0.5))
	for at in all:
		if pos.distance_to(at) <= reach:
			reach = pos.distance_to(at)
			best = at
	return best

## ¿Hay luz, fuego o techo de hogar en ese punto? (ahí no rondan)
func sheltered(pos: Vector2) -> bool:
	return is_lit(pos) or fire_near(pos) != Vector2.INF or not world.building.room_at(Vector2i(floori(pos.x), floori(pos.y))).is_empty()

## Dónde ronda ahora un lobo de invierno: su sitio se va corriendo hacia la casa, hasta un anillo alrededor.
func winter_home(home: Vector2) -> Vector2:
	var house := nearest_house(home)
	var ring := cfg("invierno_anillo_m")
	if house == Vector2.INF or home.distance_to(house) <= ring:
		return home
	var to := home.move_toward(house, minf(cfg("invierno_paso_m"), home.distance_to(house) - ring))
	if sheltered(to) or world.wg.tile_is_water(to.x, to.y):
		return home
	return to

## Intenta hacer aparecer algo alrededor de cada jugador (una especie, o una manada).
func try_spawn() -> void:
	_check_world()
	if world.players_root == null:
		return
	for p in world.players_root.get_children():
		if p.hp <= 0.0 or world.air.aloft(p.peer_id):
			continue
		var here := Vector2(p.px, p.pz)
		var mult := float(rules()["cupo"])
		var room := int(round(cfg("cupo_por_jugador") * mult)) - _count("", here)
		if room <= 0:
			continue
		var kinds: Array = data["especies"].keys()
		kinds.shuffle()
		for kind in kinds:
			var s := species(kind)
			if not s.get("natural", true):
				continue          # los bandidos solo llegan en un asalto
			if s.has("prob") and (age < float(_next_ok.get(kind, 0.0)) or randf() > float(s["prob"])):
				continue          # raro: pocas veces, y con un descanso entre uno y otro
			var cap := int(s["cupo_por_jugador"])
			if world.clock.day() > 1:
				cap = int(round(cap * mult))
			var left := mini(room, cap - _count(kind, here))
			if left < int(s["grupo"][0]):
				continue
			if _spawn_group(kind, here, mini(left, randi_range(int(s["grupo"][0]), int(s["grupo"][1])))):
				_next_ok[kind] = age + float(s.get("espera_s", 0.0))
				break

func _spawn_group(kind: String, around: Vector2, n: int) -> bool:
	# en invierno los lobos prueban primero por el lado de la casa y más cerca (nunca a menos de `aparece_min_m`)
	var house := Vector2.INF
	if species(kind).get("invierno_casas", false) and world.sky.season_at(around.x, around.y) == 3:
		house = nearest_house(around)
	for i in 8:
		var c := around + Vector2.from_angle(randf() * TAU) * randf_range(cfg("aparece_min_m") + 1.0, cfg("aparece_max_m"))
		if house != Vector2.INF and i < 6:
			var side := (house - around).angle() + randf_range(-0.9, 0.9) if house.distance_to(around) > 1.0 else randf() * TAU
			c = around + Vector2.from_angle(side) * randf_range(cfg("aparece_min_m") + 1.0, cfg("invierno_aparece_max_m"))
		if can_spawn_at(kind, c) != "":
			continue
		var pack := _next_pack
		_next_pack += 1
		var made := 0
		for j in n * 4:
			var at := c if made == 0 else c + Vector2.from_angle(randf() * TAU) * randf_range(1.0, 3.0)
			if can_spawn_at(kind, at) == "":
				spawn(kind, at, pack)
				made += 1
				if made >= n:
					break
		return made > 0
	return false

## Lo que queda lejos de todos se quita (no se guarda: volverá a aparecer algo).
func _despawn(players: Array) -> void:
	for id in list.keys():
		var e: Enemy = list[id]
		if e.squad != 0:
			continue
		var best := INF
		for p in players:
			best = minf(best, e.combat_pos().distance_to(Vector2(p.px, p.pz)))
		var gone := best > cfg("borrar_m")
		# al amanecer los lobos se van en cuanto se pierden de vista
		if e.kind == "lobo" and not Clock.is_night(world.hora) and best > cfg("aparece_min_m"):
			gone = true
		# en invierno el oso se va a dormir en cuanto no está metido en nada ni a la vista
		if species(e.kind).get("hiberna", false) and world.sky.season_at(e.combat_pos().x, e.combat_pos().y) == 3 and best > cfg("aparece_min_m") \
				and e.state in ["idle", "patrol", "return"]:
			gone = true
		if gone and not players.is_empty():
			remove(id)

# ------------------------------------------------------------------ golpes
## Servidor: el enemigo recibe daño de un jugador (lo llama Enemy.take_hit).
func hurt(e: Enemy, dmg: float, who: int, from: Vector2) -> void:
	if not multiplayer.is_server() or e.state in ["dead", "down", "surrender"] or dmg <= 0.0:
		return
	if e.squad != 0:
		dmg = world.squads.defend(e, dmg, from)
	e.hp = maxf(0.0, e.hp - dmg)
	e.hits += 1
	_net_dirty = true
	if e.hp <= 0.0:
		if e.squad != 0 and species(e.kind).has("persona") and not species(e.kind).get("jefe", false):
			world.squads.fall(e)          # cae: los suyos pueden rescatarlo
		else:
			_die(e)
		return
	if e.squad != 0:
		return
	e.target = who
	e.last_pos = from
	e.seen_at = age
	e.provoked = true
	e.ignore_until = 0.0
	# la embestida en marcha no se corta, ni el aviso y el zarpazo del que aguanta (el oso); lo demás sí
	var s := species(e.kind)
	if not (e.state == "attack" and s.get("embiste", false)) and not (e.state in ATTACKING and s.get("aguanta", false)):
		e.set_state("hurt")

func _die(e: Enemy) -> void:
	e.set_state("dead")
	e.remove_from_group(CombatNet.TARGETS)
	for b in species(e.kind)["botin"]:
		if randf() < float(b.get("prob", 1.0)):
			world._scatter(b["id"], randi_range(int(b["min"]), int(b["max"])), e.combat_pos())

## El enemigo descarga su golpe sobre `p`.
func strike(e: Enemy, p: Player) -> void:
	e.hit_done = true
	e.blows += 1                  # el dibujo salta al fotograma de impacto (también en los clientes)
	_net_dirty = true
	var dmg := world.combat.hit_player(p.peer_id, float(species(e.kind)["dano"]) * float(rules()["dano"]), e.combat_pos())
	if dmg > 0.0:
		_hit_at[p.peer_id] = age
	struck.emit(e.id, p.peer_id, e.warned, dmg)

# ------------------------------------------------------------------ percepción
## ¿Hay paso de vista entre dos puntos? Tapan muros, ventanas, puertas cerradas, árboles y el terreno alto.
func line_clear(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var dist := d.length()
	if dist < 0.01:
		return true
	if dist > SIGHT_MAX:
		return false
	var wg := world.wg
	var ya := wg.ground_h(a.x, a.y) + 0.8
	var yb := wg.ground_h(b.x, b.y) + 0.8
	var tiles := {}
	var n := ceili(dist / 0.5)
	for i in n + 1:
		var f := float(i) / n
		var q := a + d * f
		if wg.ground_h(q.x, q.y) > lerpf(ya, yb, f) + 0.2:
			return false
		var base := Vector2i(floori(q.x), floori(q.y))
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				tiles[base + Vector2i(dx, dz)] = true
	for t in tiles:
		var pr := world.prop_present(t)
		if not pr.is_empty() and pr["kind"] == "tree":
			var c := World.prop_pos(pr)
			var near_p := Geometry2D.get_closest_point_to_segment(c, a, b)
			if near_p.distance_to(c) < world.prop_solid_r(pr):
				return false
		for h in range(0, 3):
			var k := Vector3i(t.x, h, t.y)
			var blk := world.building.get_block(k)
			if blk.is_empty() or not blk["p"] in BLOCKS_SIGHT:
				continue
			for o in world.building.boxes_of(k, blk):
				if o[5] < maxf(ya, yb) and o[6] > minf(ya, yb) and _segment_box(a, b, Rect2(o[0] - o[2], o[1] - o[3], o[2] * 2.0, o[3] * 2.0)):
					return false
	return true

static func _segment_box(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	for axis in 2:
		if absf(d[axis]) < 0.00001:
			if a[axis] < r.position[axis] or a[axis] > r.end[axis]:
				return false
			continue
		var u := (r.position[axis] - a[axis]) / d[axis]
		var v := (r.end[axis] - a[axis]) / d[axis]
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
		if t0 > t1:
			return false
	return true

## Vista en cono (y un círculo pegado al cuerpo), sin ver a través de nada.
func sees(e: Enemy, p: Player) -> bool:
	var s := species(e.kind)
	var at := Vector2(p.px, p.pz)
	var from := e.combat_pos()
	var reach := float(s["vista_m"])
	if Clock.is_night(world.hora) and not is_lit(at):
		reach *= float(s["noche"])
	reach *= world.sky.sight_mult(from.x, from.y)      # niebla y ventisca ciegan a todos
	var d := from.distance_to(at)
	if d > reach and d > float(s["cerca_m"]):
		return false
	if d > float(s["cerca_m"]) and not Combat.in_arc(from, e.yaw, at, float(s["cono_grados"]) / 2.0):
		return false
	return line_clear(from, at)

## Oído: metros a los que suena lo que el jugador está haciendo (según su animación replicada).
func noise_of(p: Player) -> float:
	var r: Dictionary = data["ruido"]
	var a: String = p.anim
	if a.begins_with("attack") or a.contains("_attack_") or a.begins_with("use_"):
		return float(r["golpe"])
	if a == "roll":
		return float(r["rodar"])
	if not p.moving:
		return 0.0
	if a.begins_with("crouch"):
		return float(r["agachado"])
	return float(r["correr"] if a in ["run", "sprint"] else r["andar"])

func hears(e: Enemy, p: Player) -> bool:
	var reach := noise_of(p) * world.sky.hearing_mult(p.px, p.pz)      # la lluvia tapa el ruido
	if reach <= 0.0:
		return false
	var at := Vector2(p.px, p.pz)
	var d := e.combat_pos().distance_to(at)
	if d > reach:
		return false
	return d <= reach * float(data["ruido"]["tras_muro"]) or line_clear(e.combat_pos(), at)

## ¿Hay fuego (o luz) lo bastante cerca para espantar?
func fire_near(pos: Vector2) -> Vector2:
	var r := cfg("fuego_m")
	var base := Vector2i(floori(pos.x), floori(pos.y))
	for dz in range(-4, 5):
		for dx in range(-4, 5):
			var t := base + Vector2i(dx, dz)
			var b := world.get_bld(t)
			if not b.is_empty() and b["type"] in FIRES and pos.distance_to(Vector2(t.x + 0.5, t.y + 0.5)) <= r:
				return Vector2(t.x + 0.5, t.y + 0.5)
	return Vector2.INF

# ------------------------------------------------------------------ réplica
func _send() -> void:
	_net_t = 0.0
	var changed := _net_dirty
	_net_dirty = false
	if not world._has_remote():
		return
	if list.is_empty() and not _sent_any:
		return
	_sent_any = not list.is_empty()
	var rows: Array = []
	for id in list:
		var e: Enemy = list[id]
		rows.append([id, e.kind, e.st.x, e.st.z, e.st.y, e.yaw, e.state, e.hp, e.hits, e.moving, e.blows])
	_seq += 1
	# los cambios van por el canal fiable; las posiciones sueltas, sin reenvíos
	if changed:
		cl_state.rpc(_seq, rows)
	else:
		for i in range(0, maxi(rows.size(), 1), ROWS_PER_PACKET):   # cada tanda cabe en un paquete
			_seq += 1
			cl_move.rpc(_seq, rows.slice(i, i + ROWS_PER_PACKET))

@rpc("authority", "call_remote", "reliable")
func cl_state(seq: int, rows: Array) -> void:
	_apply(seq, rows)

@rpc("authority", "call_remote", "unreliable_ordered")
func cl_move(seq: int, rows: Array) -> void:
	_apply(seq, rows, false)

## `full`: foto completa, lo que no venga ya no existe. Las altas y bajas siempre llegan por cl_state.
func _apply(seq: int, rows: Array, full: bool = true) -> void:
	if not _check_world() or seq <= _seen_seq:
		return
	_seen_seq = seq
	var seen := {}
	for r in rows:
		var id: int = r[0]
		seen[id] = true
		var fresh := not list.has(id)
		var e: Enemy = _make(id, r[1]) if fresh else list[id]
		e.st.x = r[2]
		e.st.z = r[3]
		e.st.y = r[4]
		e.yaw = r[5]
		if e.state != r[6]:
			e.set_state(r[6])
		e.hp = r[7]
		e.hits = r[8]
		e.moving = r[9]
		e.blows = r[10]
		if fresh:
			e.seen_hits = e.hits
			e.seen_blows = e.blows
			e.sync_pos()
	for id in list.keys():
		if full and not seen.has(id):
			remove(id)
