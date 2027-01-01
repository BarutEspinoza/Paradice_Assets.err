# © 2026 Byleem Codex.
class_name Campana
extends Node
## world.alarm: la campana de alarma (autoridad del anfitrión). La tocan un vigía, un perro o un jugador; cada
## persona de la finca va a su puesto según su rol (niños, enfermos y cocinero al refugio; arqueros a lo alto;
## el resto en un escuadrón en la brecha), admite órdenes del jugador y termina tras 60 s sin enemigos.
## Números en data/asaltos.json ("alarma"). Sin vigía ni perro no suena sola.

const ORDERS := ["reunir", "mantener", "replegar"]

var world: World
var frozen := false              # pruebas: se avanza a mano con step()
var at := Vector2.ZERO           # centro de la finca
var posts: Dictionary = {}       # id de persona -> {kind: "refugio"|"campana"|"alto"|"grupo", tile, perch}
var squad := 0
var manual := ""                 # orden dada por un jugador ("" = van a la brecha)
var _on := false
var _acc := 0.0
var _clear_t := 0.0
var _noticed: Dictionary = {}    # quién está reaccionando -> segundos

static func cfg(key: String) -> Variant:
	return Estructuras.data()["alarma"][key]

func active() -> bool:
	return _on

func clear() -> void:
	_on = false
	posts.clear()
	_noticed.clear()
	squad = 0
	manual = ""
	_clear_t = 0.0

func join(peer: int) -> void:
	if _on and peer != multiplayer.get_unique_id():
		cl_alarm.rpc_id(peer, true, at)

@rpc("authority", "call_remote", "reliable")
func cl_alarm(on: bool, pos: Vector2) -> void:
	var antes := _on
	_on = on
	at = pos
	if on:
		Sfx.n().play("campana_alarma", pos)
		Sfx.n().play("grito_alarma", pos)
	elif antes:
		Sfx.n().play("campana_fin", pos)

## Anfitrión: un sonido de algo que solo se sabe aquí; lo oyen todos (pos null = sin sitio).
func suena(id: String, pos: Variant = null) -> void:
	world._bc_node(self, "cl_sonido", [id, pos])

@rpc("authority", "call_remote", "reliable")
func cl_sonido(id: String, pos: Variant) -> void:
	Sfx.n().evento(id, pos)

func _center() -> Vector2:
	var h: Variant = world.raids.home()
	return h if h != null else at

## Enemigos a la vista de la finca (el explorador no cuenta: a ese se le espanta).
func hostiles(around: Vector2) -> Array:
	var res: Array = []
	for e: Enemy in world.enemies.list.values():
		if EnemyDirector.species(e.kind).has("persona") and not e.state in ["dead", "down", "surrender"] \
				and not e.has_meta("explorador") and e.combat_pos().distance_to(around) <= float(cfg("finca_m")):
			res.append(e)
	return res

# ------------------------------------------------------------------ tocar
## Toca la campana en `pos`. false si ya sonaba.
func ring(pos: Vector2) -> bool:
	if _on or not multiplayer.is_server():
		return false
	var h: Variant = world.raids.home()
	at = h if h != null and h.distance_to(pos) <= float(cfg("finca_m")) else pos
	_noticed.clear()
	posts.clear()
	manual = ""
	_clear_t = 0.0
	world._bc_node(self, "cl_alarm", [true, at])
	world._bc("cl_msg", ["¡Suena la campana! Cada uno a su puesto."])
	world.squads._check_world()
	_assign()
	return true

func _tower_near(pos: Vector2, r: float) -> Dictionary:
	var best := {}
	for p in world.defense.watchtowers():
		var d: float = p["pos"].distance_to(pos)
		if d <= r:
			r = d
			best = p
	return best

## Jugador local: al pie del campanario, tocarla.
func use(p: Player) -> bool:
	if _on or _tower_near(Vector2(p.px, p.pz), float(cfg("tocar_m"))).is_empty():
		return false
	if multiplayer.is_server():
		srv_ring()
	else:
		rpc_id(1, "srv_ring")
	return true

func prompt(p: Player) -> String:
	if _on:
		return "Alarma · 4 reunir aquí · 5 mantener · 6 replegarse"
	if not _tower_near(Vector2(p.px, p.pz), float(cfg("tocar_m"))).is_empty():
		return "%s Tocar la campana" % InputHints.tag("F", "X")
	return ""

@rpc("any_peer", "call_remote", "reliable")
func srv_ring() -> void:
	if not world.guard.admit():
		return
	var pos: Variant = world._player_pos(world._sender()) if multiplayer.is_server() else null
	if pos != null and not _tower_near(pos, float(cfg("tocar_m")) + 0.5).is_empty():
		ring(pos)

## Orden del jugador local a su gente.
func order(orden: String) -> void:
	if not _on:
		return
	if multiplayer.is_server():
		srv_order(orden)
	else:
		rpc_id(1, "srv_order", orden)

@rpc("any_peer", "call_remote", "reliable")
func srv_order(orden: String) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server() or not _on or not orden in ORDERS:
		return
	var peer := world._sender()
	var pos: Variant = world._player_pos(peer)
	if pos == null or pos.distance_to(at) > float(cfg("finca_m")):
		return
	manual = orden
	var point: Vector2 = pos
	if orden == "replegar":
		var room := _refuge()
		point = at if room.is_empty() else Vector2(room[0].x + 0.5, room[0].y + 0.5)
		for id in posts:          # los de arriba bajan
			if posts[id]["kind"] == "alto":
				_come_down(world.npcs.list.get(id), posts[id])
				posts[id]["kind"] = "grupo"
	world.squads.order(squad, orden, point)
	suena("orden_" + orden, pos)
	world._to(peer, "cl_msg", ["Orden: %s." % {"reunir": "reunirse aquí", "mantener": "mantener el sitio", "replegar": "replegarse"}[orden]])

# ------------------------------------------------------------------ puestos
func _refuge() -> Array:
	var room := world.building.room_at(Vector2i(floori(at.x), floori(at.y)))
	return room.filter(func(t): return world.building.get_block(Vector3i(t.x, 0, t.y)).is_empty())

## Casilla a la que la campana manda a esta persona andando (refugio o campana), o null.
func refuge_of(n: NPC) -> Variant:
	var p: Dictionary = posts.get(n.npc_id, {})
	return p["tile"] if p.get("kind", "") in ["refugio", "campana"] else null

func _sheltered(n: NPC) -> bool:
	return n.es_nino() or n.job == "cocinero" or n.state == "herido" \
		or float(n.ficha["necesidades"]["salud"]) < float(cfg("salud_enfermo"))

func _assign() -> void:
	var room := _refuge()
	var fighters: Array = []
	var taken := {}
	for id in posts:
		if posts[id].has("perch"):
			taken[posts[id]["perch"]["key"]] = true
	for id in world.npcs.list:
		var n: NPC = world.npcs.list[id]
		var old: Dictionary = posts.get(id, {})
		if n.state == "caido" or (not old.is_empty() and old["kind"] != "campana") or n.combat_pos().distance_to(at) > float(cfg("finca_m")) \
				or (n.ficha.get("vecino", false) and not n.es_nino()):
			continue
		n.tarea = {}
		n.path_to = null
		n.think_t = 0.0
		if _sheltered(n):
			var t: Vector2i = Vector2i(floori(at.x), floori(at.y)) if room.is_empty() else room[posts.size() % room.size()]
			posts[id] = {"kind": "refugio", "tile": t}
			world.squads.release(n)
			continue
		_arm(n)
		posts[id] = {"kind": "grupo"}
		var role := Squads.role_of(n)
		if manual != "replegar" and role in ["arquero", "vigia"]:
			var perch := _free_perch(n.combat_pos(), taken)
			if not perch.is_empty():
				taken[perch["key"]] = true
				posts[id] = {"kind": "alto", "perch": perch}
		fighters.append(n)
	if fighters.is_empty():
		return
	for n: NPC in fighters:
		var p: Dictionary = posts[n.npc_id]
		if p["kind"] == "alto":
			p["stand"] = _stand_by(p["perch"]["key"], n.combat_pos())
			n.set_meta("puesto", p["stand"])
	if not world.squads.list.has(squad):
		squad = world.squads.form(fighters, "aliados")
		if squad != 0:
			var p := _breach()
			world.squads.order(squad, "mantener", p)
	else:        # llegan más: se rehace el grupo con todos
		var all: Array = fighters.duplicate()
		for u: SquadUnit in world.squads.list[squad]["units"]:
			if is_instance_valid(u.node) and not u.node in all:
				all.append(u.node)
		var prev: Dictionary = world.squads.list[squad]
		var was := [prev["order"], prev["point"]]
		world.squads.disband(squad)
		squad = world.squads.form(all, "aliados")
		world.squads.order(squad, was[0], was[1])

func _free_perch(from: Vector2, taken: Dictionary) -> Dictionary:
	var best := {}
	var bd := INF
	for p in world.defense.perches():
		var d: float = p["pos"].distance_to(from)
		if d < bd and not taken.has(p["key"]) and p["pos"].distance_to(at) <= float(cfg("finca_m")):
			bd = d
			best = p
	return best

## Casilla libre al pie de un sitio alto, del lado de dentro.
func _stand_by(k: Vector3i, from: Vector2) -> Vector2:
	var best := Vector2(k.x + 0.5, k.z + 0.5)
	var bd := INF
	for dir: Vector2i in Building.DIR4:
		var t := Vector2i(k.x, k.z) + dir
		var q := Vector2(t.x + 0.5, t.y + 0.5)
		var d := q.distance_to(at) + q.distance_to(from) * 0.1
		if d < bd and NpcPath.coste(world, t) > 0.0:
			bd = d
			best = q
	return best

## Dónde se planta el grupo: por dentro de lo que están rompiendo o, si aún no, del portón que mira al enemigo.
## (Sin buscar caminos: eso ya lo hace el asalto y es caro.)
func _breach() -> Vector2:
	var t: Variant = world.raids.target_piece
	if t == null:
		var foes := hostiles(at)
		if foes.is_empty():
			return at
		var from: Vector2 = foes[0].combat_pos()
		var bd := INF
		for k in world.defense.gates():
			var q := Vector2(k.x + 0.5, k.z + 0.5)
			if q.distance_to(at) <= float(cfg("finca_m")) and q.distance_to(from) < bd:
				bd = q.distance_to(from)
				t = Vector2i(k.x, k.z)
		if t == null:
			return at + (from - at).limit_length(5.0)
	var mid := Vector2(t.x + 0.5, t.y + 0.5)
	return mid + (at - mid).limit_length(2.0)

## Quien va desarmado coge algo de la armería (cualquier cofre de la finca) y lo devuelve al acabar.
func _arm(n: NPC) -> void:
	if not n.ficha["equipo"].get("herramienta", {}).is_empty():
		return
	for t in NpcStore.edificios(world, "cofre", at, float(cfg("finca_m"))):
		if t == world.raids.chest:
			continue
		var found := NpcStore.herramienta(world, t, String(cfg("armas")))
		if not found.is_empty():
			n.ficha["equipo"]["herramienta"] = NpcStore.sacar_casilla(world, t, found["i"])
			n.ficha["arma_de"] = t
			world.npcs.cambiada(n)
			suena("armar_equipo", n.combat_pos())
			return

func _disarm(n: NPC) -> void:
	if not n.ficha.has("arma_de"):
		return
	var t: Vector2i = n.ficha["arma_de"]
	var tool: Dictionary = n.ficha["equipo"].get("herramienta", {})
	var b := NpcStore.cofre(world, t)
	if not tool.is_empty() and not b.is_empty():
		var sl := tool.duplicate()
		sl["n"] = 1
		if Slots.insert(b["s"], 0, b["s"].size(), sl) > 0:
			return          # no cabe: se la queda hasta la próxima
		NpcStore._publicar(world, t, b)
		n.ficha["equipo"].erase("herramienta")
	n.ficha.erase("arma_de")
	world.npcs.cambiada(n)

func _come_down(n: NPC, p: Dictionary) -> void:
	if n == null:
		return
	if n.has_meta("alto"):
		var q: Vector2 = p["stand"]
		Movement.place(world.wg, n.st, q.x, q.y)
		n.remove_meta("alto")
	n.remove_meta("puesto")

## El apostado (lo llama world.squads): sube a su sitio y dispara desde arriba sin moverse.
func step_post(u: SquadUnit, s: Dictionary, dt: float) -> void:
	var n: NPC = u.node
	var p: Dictionary = posts.get(n.npc_id, {})
	if p.get("kind", "") != "alto":
		n.remove_meta("puesto")
		return
	var sq := world.squads
	var perch: Dictionary = p["perch"]
	if world.building.get_block(perch["key"]).get("d", "") != perch["piece"]:      # se ha venido abajo
		_come_down(n, p)
		p["kind"] = "grupo"
		return
	if not n.has_meta("alto"):
		var stand: Vector2 = p["stand"]
		if u.pos().distance_to(stand) > 0.8:
			var moved := sq.spots.walk(u, stand, Squads.cfg("correr"), dt)
			n.moving = moved
			sq._show(u, "run" if moved else "idle")
			return
		n.set_meta("alto", true)
	n.moving = false
	n.st.x = perch["pos"].x
	n.st.z = perch["pos"].y
	n.st.y = perch["y"]
	if u.action != "":
		sq._attack_step(u, dt)
		return
	sq._show(u, "idle")
	if u.role != "arquero":
		return
	var best: SquadUnit = null
	var bd := float(Squads.data["arco"]["alcance_m"])
	for f: SquadUnit in sq.foes_of(u.side):
		var d := f.pos().distance_to(u.pos())
		if d < bd:
			bd = d
			best = f
	if best != null:
		sq.board.note(u, best.key, best.pos(), true)
		sq._try_shoot(u, best, best.pos())

# ------------------------------------------------------------------ bucle
func tick(dt: float) -> void:
	if not frozen:
		step(dt)

func step(dt: float) -> void:
	if not world.started or not multiplayer.is_server():
		return
	_acc += dt
	if _acc < 0.5:
		return
	var passed := _acc
	_acc = 0.0
	if _on:
		_alarm_step(passed)
	else:
		_watch(passed)

## Vigías y perros: ven u huelen, tardan en reaccionar y tocan (el vigía corre a la campana si no está en ella).
func _watch(passed: float) -> void:
	for id in world.npcs.list:
		var n: NPC = world.npcs.list[id]
		if n.ficha.has("arma_de"):        # partida guardada en plena alarma
			_disarm(n)
	var foes: Array = []
	for e: Enemy in world.enemies.list.values():
		if EnemyDirector.species(e.kind).has("persona") and not e.state in ["dead", "down", "surrender"] and not e.has_meta("explorador"):
			foes.append(e)
	if foes.is_empty():
		_noticed.clear()
		posts.clear()
		return
	var center: Variant = world.raids.home()
	world.squads._check_world()
	for id in world.npcs.pets:
		var m: NpcPet = world.npcs.pets[id]
		if m.kind != "dog" or (center != null and m.combat_pos().distance_to(center) > float(cfg("finca_m"))):
			continue
		if not foes.any(func(e): return e.combat_pos().distance_to(m.combat_pos()) <= float(cfg("olfato_m"))):
			continue
		if not _noticed.has(id):
			suena("perro_grune", m.combat_pos())
		_noticed[id] = float(_noticed.get(id, 0.0)) + passed
		if _noticed[id] >= float(cfg("ladra_s")):
			suena("perro_ladra", m.combat_pos())
			world._bc("cl_msg", ["El perro ladra."])
			ring(m.combat_pos())
			return
	for id in world.npcs.list:
		var n: NPC = world.npcs.list[id]
		if n.ficha.get("rol", "") != "vigia" or n.state in ["caido", "dormir"]:
			continue
		var me := n.combat_pos()
		var post := _tower_near(me, float(cfg("torre_alcance_m")))
		var reach := float(cfg("vista_suelo_m")) if post.is_empty() else float(post["vista_m"])
		reach *= world.sky.sight_mult(me.x, me.y)
		var saw: bool = posts.has(id) or foes.any(func(e): return e.combat_pos().distance_to(me) <= reach \
			and (not post.is_empty() or world.squads.board.sees_line(me, e.combat_pos())))
		if not saw:
			continue
		_noticed[id] = float(_noticed.get(id, 0.0)) + passed
		if _noticed[id] < float(cfg("reaccion_s")):
			continue
		var tower := _tower_near(me, float(cfg("finca_m")))
		if not post.is_empty() or tower.is_empty():       # en la campana (o con su cuerno)
			posts.clear()
			ring(me)
			return
		if tower["pos"].distance_to(me) <= float(cfg("torre_alcance_m")):
			posts.clear()
			ring(me)
			return
		posts[id] = {"kind": "campana", "tile": Vector2i(tower["key"].x, tower["key"].z)}
		n.think_t = 0.0

func _alarm_step(passed: float) -> void:
	for id in posts.keys():
		if not world.npcs.list.has(id):
			posts.erase(id)
	_assign()
	for id in posts:       # quien pasa por un portón o una puerta la cierra tras de sí
		var n: NPC = world.npcs.list.get(id)
		if n != null and n.squad != 0:
			world.npcs._close_door(n, false)
	if manual == "" and world.squads.list.has(squad):
		var s: Dictionary = world.squads.list[squad]
		var p := _breach()
		if not s["broken"] and s["point"].distance_to(p) > 1.0:
			world.squads.order(squad, "mantener", p)
	if hostiles(at).is_empty() and world.raids.phase != "asalto":
		_clear_t += passed
		if _clear_t >= float(cfg("fin_s")):
			end()
	else:
		_clear_t = 0.0

## Fin de la alarma: bajan, devuelven las armas, recuento. Las reparaciones las hacen los constructores.
func end() -> void:
	if not _on:
		return
	if world.squads.list.has(squad):
		world.squads.disband(squad)
	var hurt := 0
	var down := 0
	for id in posts:
		var n: NPC = world.npcs.list.get(id)
		if n == null:
			continue
		_come_down(n, posts[id])
		_disarm(n)
		n.tarea = {}
		n.path_to = null
		n.think_t = 0.0
		if n.state == "caido":
			down += 1
		elif float(n.ficha["necesidades"]["salud"]) < 100.0:
			hurt += 1
		if n.state == "pelear":
			world.npcs._estado(n, "ocio")
	var broken: int = world.defense.damaged().size()
	clear()
	_on = true          # para que cl_alarm sepa que sonaba
	world._bc_node(self, "cl_alarm", [false, at])
	world._bc("cl_msg", ["Fin de la alarma: %d heridos, %d caídos y %d piezas dañadas." % [hurt, down, broken]])
