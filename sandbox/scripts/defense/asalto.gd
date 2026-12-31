# © 2026 Byleem Codex.
class_name Asalto
extends Node
## world.raids: los asaltos que recibes (autoridad del anfitrión). Aviso un día antes (humo del campamento y un
## explorador que se puede espantar), ataque al atardecer o de noche, entrar rompiendo solo lo rompible, robar
## como mucho el 20 % de cada cofre y llevárselo a su campamento. Los atacantes son Enemy en un escuadrón de
## world.squads; aquí se les dice qué romper, qué robar y cuándo irse. Números en data/asaltos.json.

const COMPOSITION := ["bandido", "bandido_escudo", "bandido_arquero", "bandido", "bandido_lanza", "bandido"]
const SIDE := "bandidos"

var world: World
var frozen := false              # pruebas: se avanza a mano con step()

# guardado
var next_day := -1               # día del próximo asalto (-1 = sin fecha: aún no hay hogar)
var warned := false              # ya se ha anunciado el de `next_day`
var scared := false              # se espantó al explorador: vienen menos
var attack_h := 20.0
var faction := ""                # facción que ataca ("" = bandidos)
var target := ""                 # jugador al que van a por (solo facciones)
var camp: Variant = null         # Vector2i del campamento (humo y, al volver, lo robado)
var smoke: Variant = null        # casilla de su fogata
var chest: Variant = null        # casilla del cofre con lo robado

# asalto en curso (no se guarda: si se cierra a medias, vuelven otro día)
var phase := ""                  # "" | "asalto" | "huida"
var loot: Dictionary = {}        # lo que ya está a salvo en su campamento
var raiders: Dictionary = {}     # id de enemigo -> {node, bag, job, t, pos}
var squad := 0
var total := 0
var lost := 0
var scout: Variant = null        # Enemy
var target_piece: Variant = null # casilla que están rompiendo
var entry := Vector2.ZERO        # por dónde llegan y por dónde se van
var _scout_t := 0.0
var _scout_fled := false
var _time := 0.0
var _acc := 0.0
var _think := 0.0
var _look_at := 0.0
var _taken: Dictionary = {}      # cofre -> unidades que aún se pueden robar en este asalto

# clientes
var cl_phase := ""
var cl_count := 0
var cl_camp: Variant = null

static func cfg(key: String) -> Variant:
	return Estructuras.data()["asalto"][key]

func clear() -> void:
	next_day = -1
	warned = false
	scared = false
	faction = ""
	target = ""
	camp = null
	smoke = null
	chest = null
	_reset()

func _reset() -> void:
	phase = ""
	loot = {}
	raiders = {}
	squad = 0
	total = 0
	lost = 0
	scout = null
	_scout_fled = false
	target_piece = null
	_taken = {}
	_time = 0.0
	_look_at = 0.0

# ------------------------------------------------------------------ guardado y red
func save_data() -> Dictionary:
	var pending := loot.duplicate()
	for id in raiders:          # lo que llevan encima acaba en su campamento
		_add(pending, raiders[id]["bag"])
	return {"next_day": next_day, "warned": warned, "scared": scared, "attack_h": attack_h, "camp": camp,
		"smoke": smoke, "chest": chest, "loot": pending,
		"faction": faction, "target": target}

func load_state(d: Dictionary) -> void:
	clear()
	next_day = int(d.get("next_day", -1))
	warned = bool(d.get("warned", false))
	scared = bool(d.get("scared", false))
	attack_h = float(d.get("attack_h", 20.0))
	camp = d.get("camp")
	smoke = d.get("smoke")
	chest = d.get("chest")
	loot = d.get("loot", {}).duplicate()
	faction = String(d.get("faction", ""))
	target = String(d.get("target", ""))

func join(peer: int) -> void:
	if peer != multiplayer.get_unique_id():
		cl_state.rpc_id(peer, phase, total, camp)

func _publish() -> void:
	world._bc_node(self, "cl_state", [phase, total, camp])

@rpc("authority", "call_remote", "reliable")
func cl_state(p: String, n: int, at: Variant) -> void:
	cl_phase = p
	cl_count = n
	cl_camp = at

func _say(text: String) -> void:
	world._bc("cl_msg", [text])

# ------------------------------------------------------------------ cuándo y cuántos
func connected() -> int:
	return 0 if world.players_root == null else world.players_root.get_child_count()

## El hogar que se asalta: el de alguien conectado; si no, cualquiera. null = no hay.
func home() -> Variant:
	var homes: Dictionary = world.building.homes
	if homes.is_empty():
		return null
	if faction != "":        # una facción solo va a por su enemigo, y si está conectado
		if not world.names.values().has(target) or not homes.has(target):
			return null
		var h: Vector3i = homes[target]
		return Vector2(h.x + 0.5, h.z + 0.5)
	var k: Vector3i = homes.values()[0]
	for id in world.names:
		if homes.has(world.names[id]):
			k = homes[world.names[id]]
			break
	return Vector2(k.x + 0.5, k.z + 0.5)

## "" si hoy podría haber asalto; si no, por qué no.
func blocked() -> String:
	if connected() == 0:
		return "nadie"
	if not world.enemies.rules()["agresivos"]:
		return "tranquila"
	return "" if home() != null else "sin_hogar"

## Cofres de la finca (nunca el del campamento).
func chests(at: Vector2) -> Array:
	var res := NpcStore.edificios(world, "cofre", at, float(cfg("finca_m")))
	res.erase(chest)
	return res

## Lo que hay en la finca: cuanto más, más vienen.
func wealth(at: Vector2) -> int:
	var n := 0
	for t in chests(at):
		var b := world.get_bld(t)
		for id in b.get("items", {}):
			n += int(b["items"][id])
	for t in NpcStore.edificios(world, "caja_sueldos", at, float(cfg("finca_m"))):
		n += NpcStore.monedas(world.get_bld(t))
	return n

func people(at: Vector2) -> int:
	var n := connected()
	for id in world.npcs.list:
		var p: NPC = world.npcs.list[id]
		if not p.ficha.get("vecino", false) and p.combat_pos().distance_to(at) <= float(cfg("finca_m")) * 2.0:
			n += 1
	return n

func size_for(riches: int, folk: int, hard: bool, was_scared: bool) -> int:
	var n := float(cfg("min")) + floorf(riches / float(cfg("riqueza_por_atacante"))) + floorf(maxi(folk - 1, 0) * float(cfg("por_persona")))
	n = minf(n, float(cfg("max")))
	if hard:
		n *= float(cfg("dura_x"))
	if was_scared:
		n *= float(cfg("espantado_x"))
	return clampi(roundi(n), int(cfg("min")), int(cfg("max")))

func schedule(day: int) -> void:
	var gap: Array = cfg("cada_dias")
	next_day = day + randi_range(int(gap[0]), int(gap[1]))
	warned = false
	scared = false

# ------------------------------------------------------------------ bucle
func tick(dt: float) -> void:
	if not frozen:
		step(dt)

func step(dt: float) -> void:
	if not world.started or not multiplayer.is_server():
		return
	if phase != "":
		_raid_step(dt)
		return
	_acc += dt
	if _acc < 0.5:
		return
	var passed := _acc
	_acc = 0.0
	if not loot.is_empty() and camp != null:      # lo de un asalto a medias (partida cargada)
		_stash()
	_tidy_camp()
	if scout != null:
		_scout_step(passed)
	var why := blocked()
	if why != "" and faction != "" and not warned:
		faction = ""
	if why != "":
		if why == "tranquila" and warned:
			_cancel_warning()
		return
	var day := world.clock.day()
	if next_day < 0:
		next_day = maxi(int(cfg("primer_dia")), day + 1)
	var h := world.hora
	if not warned:
		if day >= next_day:          # nadie estaba para verlo venir: se anuncia primero
			next_day = day + 1
		elif day == next_day - 1 and h >= float(cfg("aviso_h")) and h < 20.0:
			warn()
	elif day > next_day:
		_cancel_warning()
		next_day = day + 1
	elif day == next_day and (h >= attack_h or h < Clock.DAWN):
		start()

func _cancel_warning() -> void:
	warned = false
	scared = false
	faction = ""
	_remove_scout()
	_put_out()

# ------------------------------------------------------------------ aviso
## Anuncia el asalto: humo en su campamento, huellas y un explorador mirando la finca.
func warn() -> void:
	var who: Dictionary = world.factions.raider()
	faction = String(who.get("faction", ""))
	target = String(who.get("player", ""))
	var at: Variant = home()
	if at == null:
		return
	warned = true
	scared = false
	var hours: Array = cfg("ataque_h")
	attack_h = randf_range(float(hours[0]), float(hours[1]))
	var dist: Array = cfg("campamento_m")
	if chest == null:       # con un botín sin recoger, siguen en el mismo sitio
		camp = null
		var spot := _open_around(at, randf() * TAU, float(dist[0]), float(dist[1]))
		if spot != Vector2.INF:
			camp = Vector2i(floori(spot.x), floori(spot.y))
	if camp == null:
		camp = Vector2i(floori(at.x + float(dist[0])), floori(at.y))
	_light_smoke()
	var toward: float = (Vector2(camp) - at).angle()
	var post := _open_around(at, toward, float(cfg("explorador_m")), float(cfg("explorador_m")) + 6.0)
	if post != Vector2.INF:
		var e: Enemy = world.enemies.spawn("bandido", post)
		e.set_meta("explorador", true)
		e.yaw = atan2(at.x - post.x, at.y - post.y)
		var id := world.squads.form([e], SIDE)
		world.squads.order(id, "mantener", post)
		scout = e
		_scout_t = 0.0
		_scout_fled = false
	world.alarm.suena("aviso_asalto")
	_say("Humo en el %s y huellas cerca: alguien vigila la finca. Mañana habrá asalto." % _compass(at, Vector2(camp)))
	if faction != "":
		_say("Un estandarte en alto: son %s." % Factions.title(faction))

static func _compass(from: Vector2, to: Vector2) -> String:
	var v := to - from
	if absf(v.x) > absf(v.y):
		return "este" if v.x > 0.0 else "oeste"
	return "sur" if v.y > 0.0 else "norte"

func _scout_step(passed: float) -> void:
	if not is_instance_valid(scout) or world.enemies.list.get(scout.id) != scout or scout.state in ["dead", "down", "surrender"]:
		scout = null         # caído: tampoco cuenta lo que vio
		scared = true
		_say("El explorador ha caído: vendrán menos.")
		return
	_scout_t += passed
	var me: Vector2 = scout.combat_pos()
	if _scout_fled:
		if _scout_t > 12.0 or me.distance_to(Vector2(camp)) < 6.0:
			_remove_scout()
		return
	var scare: bool = scout.hits > 0
	var near := float(cfg("espanta_m"))
	for p in world.players_root.get_children():
		scare = scare or Vector2(p.px, p.pz).distance_to(me) < near
	for id in world.npcs.list:
		var n: NPC = world.npcs.list[id]
		scare = scare or (not n.es_nino() and n.state != "caido" and n.combat_pos().distance_to(me) < near)
	if scare:
		scared = true
		_scout_fled = true
		_scout_t = 0.0
		if scout.squad != 0:
			var away := me + (Vector2(camp) - me).limit_length(30.0)
			world.squads.order(scout.squad, "replegar", away)
			world.squads.list[scout.squad]["broken"] = true     # corre sin turnos
		world.alarm.suena("explorador_huye", me)
		_say("Has espantado al explorador: vendrán menos.")
	elif _scout_t > float(cfg("explorador_h")) * Clock.DAY_S / 24.0:
		_remove_scout()

func _remove_scout() -> void:
	if scout != null and is_instance_valid(scout):
		if scout.squad != 0:
			world.squads.disband(scout.squad)
		world.enemies.remove(scout.id)
	scout = null

# ------------------------------------------------------------------ campamento
## Casilla despejada a entre `lo` y `hi` metros de `at`, hacia `angle` si se puede.
func _open_around(at: Vector2, angle: float, lo: float, hi: float) -> Vector2:
	for i in 48:
		var a := angle + (i % 16) * TAU / 16.0 * (1.0 if i % 2 == 0 else -1.0)
		var q := at + Vector2.from_angle(a) * lerpf(lo, hi, randf())
		if _free(Vector2i(floori(q.x), floori(q.y))):
			return Vector2(floorf(q.x) + 0.5, floorf(q.y) + 0.5)
	return Vector2.INF

func _free(t: Vector2i) -> bool:
	return NpcPath.coste(world, t) > 0.0 and world.get_bld(t).is_empty() and not world.building.column_used(t) \
		and not world.wg.is_water_tile(t.x, t.y, world.wg.level(t.x, t.y))

func _place(t: Vector2i, type: String) -> void:
	var b := {"type": type, "level": 1, "owner": 0, "owner_name": "", "stock": 0.0, "items": {}, "buf": {}}
	world._d(world.chunk_of(t), true)["bld"][t] = b
	world._bc("cl_bld", [t.x, t.y, b])

func _unplace(t: Vector2i) -> void:
	var d: Variant = world._d(world.chunk_of(t))
	if d != null and d["bld"].erase(t):
		world._bc("cl_bld", [t.x, t.y, {}])

func _light_smoke() -> void:
	_put_out()
	var t: Vector2i = camp
	for u in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(2, 0)]:
		if _free(t + u):
			smoke = t + u
			_place(smoke, "fogata")
			return

func _put_out() -> void:
	if smoke != null and world.get_bld(smoke).get("type", "") == "fogata":
		_unplace(smoke)
	smoke = null

## Lo robado, a un cofre en su campamento: ahí se recupera.
func _stash() -> void:
	if chest == null or world.get_bld(chest).get("type", "") != "cofre":
		var t: Vector2i = camp
		for i in 25:
			var q := t + Vector2i(i % 5 - 2, i / 5 - 2)
			if _free(q) or i == 24:
				t = q if _free(q) else t
				break
		chest = t
		_place(chest, "cofre")
	var b := world.get_bld(chest)
	Slots.box(b)
	for id in loot:
		var left := Slots.insert(b["s"], 0, b["s"].size(), {"id": id, "n": int(loot[id])})
		if left > 0:
			b["over"][id] = int(b["over"].get(id, 0)) + left
	Slots.sync(b)
	loot = {}
	world._bc("cl_bld", [chest.x, chest.y, b])

func _tidy_camp() -> void:
	if chest != null:
		var b := world.get_bld(chest)
		if b.is_empty() or b.get("items", {}).is_empty():
			if not b.is_empty():
				_unplace(chest)
			chest = null
			world.alarm.suena("botin_recuperado")
			_say("Has recuperado todo lo del campamento.")
	if smoke != null and not warned and chest == null:
		_put_out()

# ------------------------------------------------------------------ el asalto
## Empieza ya (también lo usan las pruebas). `n` y `from` fuerzan el tamaño y por dónde llegan.
func start(n: int = 0, from: Vector2 = Vector2.INF) -> bool:
	var at: Variant = home()
	if at == null or phase != "":
		return false
	if faction != "" and world.factions.attitude(faction, target) >= int(Factions.cfg("umbrales")["emboscada"]):
		_cancel_warning()         # hubo arreglo
		schedule(world.clock.day())
		return false
	_remove_scout()
	if n <= 0:
		n = size_for(wealth(at), people(at), world.difficulty == "dura", scared)
		if faction != "":
			n = maxi(world.factions.helped(n, target, faction), int(cfg("min")))
	var troop: Array = COMPOSITION if faction == "" else world.factions.composition(faction, target)
	if camp == null:
		var dist: Array = cfg("campamento_m")
		var spot := _open_around(at, randf() * TAU, float(dist[0]), float(dist[1]))
		camp = Vector2i(floori(spot.x), floori(spot.y)) if spot != Vector2.INF else Vector2i(floori(at.x) + 70, floori(at.y))
	entry = from
	if entry == Vector2.INF:
		var far := float(cfg("aparece_m"))
		entry = _open_around(at, (Vector2(camp) - at).angle(), far, far + 6.0)
	if entry == Vector2.INF:
		return false
	_reset()
	var members: Array = []
	for i in n:
		var kind: String = "jefa" if i == 0 and n >= int(cfg("jefa_desde")) else troop[i % troop.size()]
		var p := entry
		for j in 40:
			var q := entry + Vector2((i % 4) * 1.2 - 1.8, (i / 4) * 1.2) if j == 0 else entry + Vector2.from_angle(randf() * TAU) * randf_range(0.5, 5.0)
			if NpcPath.coste(world, Vector2i(floori(q.x), floori(q.y))) > 0.0:
				p = q
				break
		var e: Enemy = world.enemies.spawn(kind, p)
		e.yaw = atan2(at.x - p.x, at.y - p.y)
		e.set_meta("asalto", true)
		e.add_to_group(Trampas.HOSTILES)
		if faction != "":
			world.factions.track(e, faction, target, "asalto", i == (1 if n >= int(cfg("jefa_desde")) else 0))
		raiders[e.get_instance_id()] = {"node": e, "bag": {}, "job": {}, "t": 0.0, "pos": p}
		members.append(e)
	total = n
	squad = world.squads.form(members, SIDE)
	world.squads.order(squad, "atacar", _objective(at))
	phase = "asalto"
	warned = false
	_assign(raiders.values(), at)       # que sepan qué hacer antes del primer paso
	_think = 0.5
	for u: SquadUnit in world.squads.list[squad]["units"]:
		u.think_t = 0.0       # deciden antes de dar el primer paso (si no, buscan camino al cofre tras el muro)
	_publish()
	_say("¡Vienen %d asaltantes por el %s!" % [n, _compass(at, entry)])
	return true

## Adónde van: el cofre más cercano por donde llegan, o la casa.
func _objective(at: Vector2) -> Vector2:
	var best := at
	var bd := INF
	for t in chests(at):
		var p := Vector2(t.x + 0.5, t.y + 0.5)
		if _allowance(t) > 0 and p.distance_to(entry) < bd:
			bd = p.distance_to(entry)
			best = p
	return best

## Unidades que aún se pueden sacar de ese cofre: el 20 % de lo que tenía al llegar.
func _allowance(t: Vector2i) -> int:
	if not _taken.has(t):
		var n := 0
		var b := world.get_bld(t)
		for id in b.get("items", {}):
			n += int(b["items"][id])
		_taken[t] = floori(n * float(cfg("tope_cofre")) + 0.0001)
	return _taken[t]

static func _add(into: Dictionary, what: Dictionary) -> void:
	for id in what:
		into[id] = int(into.get(id, 0)) + int(what[id])

static func _count(bag: Dictionary) -> int:
	var n := 0
	for id in bag:
		n += int(bag[id])
	return n

func _standing(r: Dictionary) -> bool:
	var e: Variant = r["node"]
	return is_instance_valid(e) and world.enemies.list.get(e.id) == e and not world.squads.out(e)

func standing() -> Array:
	return raiders.values().filter(_standing)

func _raid_step(dt: float) -> void:
	_time += dt
	_think -= dt
	if _think > 0.0:
		return
	_think = 0.5
	var up: Array = []
	var chief_down := false
	for id in raiders.keys():
		var r: Dictionary = raiders[id]
		if _standing(r):
			r["pos"] = r["node"].combat_pos()
			up.append(r)
			continue
		# caído, rendido o muerto: suelta lo que llevaba
		for item in r["bag"]:
			world._scatter(item, int(r["bag"][item]), r["pos"])
		if is_instance_valid(r["node"]):
			chief_down = chief_down or EnemyDirector.species(r["node"].kind).get("jefe", false)
			r["node"].remove_meta("asalto")
			r["node"].remove_meta("rompe")
		raiders.erase(id)
		lost += 1
	if up.is_empty():
		_finish()
		return
	var at: Variant = home()
	if at == null:
		at = entry
	if phase == "huida":
		for r in up:
			if r["pos"].distance_to(entry) < 5.0 or _time > float(cfg("huida_s")):
				_leave(r)
		if raiders.is_empty():
			_finish()
		return
	var h := world.hora
	if lost * 2 >= total:
		_retreat("Han perdido a la mitad: se retiran.")
	elif chief_down:
		_retreat("Ha caído la jefa: se retiran.")
	elif h >= Clock.DAWN and h < 12.0:
		_retreat("Amanece: se retiran.")
	elif _time > float(cfg("max_s")):
		_retreat("Se cansan y se retiran.")
	else:
		_assign(up, at)

## Qué hace cada uno: romper lo que corta el paso, robar o irse con la mochila llena.
func _assign(up: Array, at: Vector2) -> void:
	var cap := int(cfg("mochila"))
	var open: Array = chests(at).filter(func(t): return _allowance(t) > 0)
	var working := up.filter(func(r): return _count(r["bag"]) < cap)
	if working.is_empty() or (open.is_empty() and not chests(at).is_empty()):
		_retreat("Se van con lo que pueden cargar.")
		return
	var goal := _objective(at)
	# el paso se mira desde el que más lejos está: los de dentro ya han pasado
	var lead: Dictionary = working[0]
	for r in working:
		if r["pos"].distance_to(goal) > lead["pos"].distance_to(goal):
			lead = r
	# buscar por dónde entrar es caro: solo si lo que rompían ya no está o cada pocos segundos
	var gone: bool = target_piece != null and not (world.defense.breakable(target_piece) \
		and not world.building.get_block(Vector3i(target_piece.x, 0, target_piece.y)).get("o", false))
	if gone or _time >= _look_at:
		_look_at = _time + float(cfg("mirar_paso_s"))
		target_piece = world.defense.weakest_toward(lead["pos"], goal)
	if world.squads.list.has(squad) and not world.squads.list[squad]["broken"]:
		var s: Dictionary = world.squads.list[squad]
		if s["order"] != "atacar" or s["point"].distance_to(goal) > 0.5:
			world.squads.order(squad, "atacar", goal)
	for r in up:
		var e: Enemy = r["node"]
		var job := {}
		if _count(r["bag"]) >= cap:
			job = {"kind": "salir"}
			if r["pos"].distance_to(entry) < 5.0:
				_leave(r)
				continue
		elif target_piece != null:
			job = {"kind": "romper", "t": target_piece}
		elif not open.is_empty():
			var best: Vector2i = open[0]
			for t in open:
				if Vector2(t).distance_squared_to(r["pos"]) < Vector2(best).distance_squared_to(r["pos"]):
					best = t
			job = {"kind": "robar", "t": best}
		if job.hash() != r["job"].hash():
			r["job"] = job
			r["t"] = 0.0
		if job.get("kind", "") == "romper":
			e.set_meta("rompe", true)
		else:
			e.remove_meta("rompe")

func _retreat(why: String) -> void:
	phase = "huida"
	_time = 0.0
	target_piece = null
	for r in raiders.values():
		r["job"] = {}
		if is_instance_valid(r["node"]):
			r["node"].remove_meta("rompe")
	if world.squads.list.has(squad):
		world.squads.order(squad, "replegar", entry)
		world.squads.list[squad]["broken"] = true     # corren todos
	_publish()
	_say(why)

## Un asaltante sale de la zona con su carga.
func _leave(r: Dictionary) -> void:
	var e: Enemy = r["node"]
	_add(loot, r["bag"])
	r["bag"] = {}
	raiders.erase(e.get_instance_id())
	world.enemies.remove(e.id)

func _finish() -> void:
	var stolen := _count(loot)
	world.alarm.suena("derrota" if stolen > 0 else "celebracion")
	if stolen > 0:
		_stash()
		_say("Se han llevado %d cosas a su campamento, al %s. Puedes ir a recuperarlas." % [stolen, _compass(home() if home() != null else entry, Vector2(camp))])
	else:
		_say("El asalto ha terminado: no se llevan nada.")
		_put_out()
	faction = ""
	var kept := loot
	_reset()
	loot = kept
	schedule(world.clock.day())
	_publish()

# ------------------------------------------------------------------ cada asaltante (lo llama world.squads)
## ¿Tiene algo que hacer antes que perseguir a ese rival?
func wants(u: SquadUnit, f: SquadUnit, at: Vector2, d: float) -> bool:
	var r: Dictionary = raiders.get(u.key, {})
	if r.is_empty() or r["job"].is_empty():
		return false
	if f == null:
		return true
	if u.role == "arquero" and d <= float(Squads.data["arco"]["alcance_m"]) and world.squads.board.sees_line(u.pos(), at):
		return false
	return d > 3.0 or not world.squads.board.sees_line(u.pos(), at)

func step_unit(u: SquadUnit, dt: float) -> void:
	var sq := world.squads
	var r: Dictionary = raiders.get(u.key, {})
	if r.is_empty() or r["job"].is_empty():
		u.job = "hold"
		return
	var job: Dictionary = r["job"]
	var me := u.pos()
	if job["kind"] == "salir":
		_walk(u, entry, Squads.cfg("correr"), dt)
		return
	var t: Vector2i = job["t"]
	var mid := Vector2(t.x + 0.5, t.y + 0.5)
	if me.distance_to(mid) > 1.7:
		r["t"] = 0.0
		# la casilla libre de al lado que da hacia él
		var stand := mid
		var best := INF
		for dir: Vector2i in Building.DIR4:
			var q := mid + Vector2(dir)
			var cost := me.distance_to(q) + (u.key % 3) * 0.2
			if cost < best and sq.spots.cost(t + dir, false) > 0.0:       # recordado: preguntar al mundo es caro
				best = cost
				stand = q
		# si ya hay otro en el hueco, espera detrás: empujar cada paso no sirve y sale caro
		if me.distance_to(stand) < 2.0 and sq.near_units(stand).any(func(o): return o != u and o.pos().distance_to(stand) < 0.6):
			u.node.moving = false
			sq._show(u, "idle")
			return
		_walk(u, stand, Squads.cfg("correr" if me.distance_to(stand) > 5.0 else "andar"), dt)
		return
	u.node.moving = false
	u.node.yaw = atan2(mid.x - me.x, mid.y - me.y)
	r["t"] += dt
	if job["kind"] == "romper":
		var every := float(cfg("golpe_s"))
		sq._show(u, "windup" if fmod(r["t"], every) < every * 0.6 else "attack")
		if r["t"] >= every:
			r["t"] = 0.0
			var chief: bool = EnemyDirector.species(u.node.kind).get("jefe", false)
			if world.defense.damage(t, float(cfg("golpe_pieza_jefa" if chief else "golpe_pieza")), u.node):
				_think = 0.0
		return
	sq._show(u, "idle")
	if r["t"] >= float(cfg("robar_s")):
		r["t"] = 0.0
		if _steal(r, t) == 0:
			r["job"] = {}
			_think = 0.0

func _walk(u: SquadUnit, goal: Vector2, speed: float, dt: float) -> void:
	var moved := world.squads.spots.walk(u, goal, speed, dt)
	u.node.moving = moved
	world.squads._show(u, ("run" if speed > Squads.cfg("andar") else "walk") if moved else "idle")

## Mete en la mochila un puñado del cofre; nunca más de lo permitido. Devuelve cuánto.
func _steal(r: Dictionary, t: Vector2i) -> int:
	var b := world.get_bld(t)
	if b.get("type", "") != "cofre":
		return 0
	var want := mini(mini(_allowance(t), int(cfg("robar_de_golpe"))), int(cfg("mochila")) - _count(r["bag"]))
	if want <= 0:
		return 0
	Slots.box(b)
	var got := 0
	for sl in b["s"]:
		if sl == null or got >= want:
			continue
		# las herramientas gastadas se dejan (perderían el desgaste)
		if sl.has("d"):
			continue
		var m := mini(want - got, int(sl["n"]))
		sl["n"] = int(sl["n"]) - m
		got += m
		r["bag"][sl["id"]] = int(r["bag"].get(sl["id"], 0)) + m
	if got == 0:
		_taken[t] = 0
		return 0
	for i in b["s"].size():
		if b["s"][i] != null and int(b["s"][i]["n"]) <= 0:
			b["s"][i] = null
	_taken[t] = int(_taken[t]) - got
	NpcStore._publicar(world, t, b)
	world.alarm.suena("saqueo", Vector2(t.x + 0.5, t.y + 0.5))
	return got
