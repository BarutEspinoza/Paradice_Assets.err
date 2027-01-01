# © 2026 Byleem Codex.
class_name Mounts
extends Node
## Montar el caballo (world.mounts, autoridad del anfitrión): silla, alforjas de 8 huecos, galope con aguante
## propio, silbido y huida si pegan al jinete. El caballo se doma con el lazo, como los demás animales.
## Los arreos van aparte del animal, por su id (que se guarda). Números en data/economia.json ("monturas").

const KIND := "caballo"
const WHISTLE_KEY := KEY_H

var world: World
var tacks: Dictionary = {}       # id de animal -> {bags: Array | null} (tiene entrada = tiene silla). Se guarda.
var riders: Dictionary = {}      # peer -> id de animal
var _synced: Dictionary = {}     # servidor: peer -> ya está sobre el caballo
var _hp: Dictionary = {}         # servidor: peer -> vida vista
var _saddles: Dictionary = {}    # id -> Sprite3D
var _whistle_was := false

static func cfg(k: String) -> float:
	return float(Economy.data["monturas"][k])

func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func msg(id: int, t: String) -> void:
	world._to(id, "cl_msg", [t])

func clear() -> void:
	riders.clear()
	_synced.clear()
	_hp.clear()
	_coming.clear()
	_last_at.clear()
	for id in _saddles:
		if is_instance_valid(_saddles[id]):
			_saddles[id].queue_free()
	_saddles.clear()

func load_state(data: Dictionary) -> void:
	clear()
	tacks = data.get("mounts", {}).duplicate(true)

func save_data() -> Dictionary:
	return tacks.duplicate(true)

func join(peer: int) -> void:
	if peer != multiplayer.get_unique_id():
		cl_mounts.rpc_id(peer, riders, tacks)

func share() -> void:
	cl_mounts(riders, tacks)
	if world._has_remote():
		cl_mounts.rpc(riders, tacks)

@rpc("authority", "call_remote", "reliable")
func cl_mounts(r: Dictionary, t: Dictionary) -> void:
	if not multiplayer.is_server():
		riders = r.duplicate()
		tacks = t.duplicate(true)
	_apply_rides()

func horse_of(peer: int) -> int:
	return int(riders.get(peer, 0))

func rider_of(aid: int) -> int:
	for id in riders:
		if riders[id] == aid:
			return id
	return 0

func _horse(aid: int) -> Animal:
	var a: Animal = world.animals.list.get(aid)
	return a if a != null and a.kind == KIND else null

## ¿Puede `id` tocar ese caballo? Domado, adulto, al alcance y sin otro jinete.
func _usable(id: int, aid: int) -> Animal:
	var a := _horse(aid)
	var p := Boats.player_of(world, id)
	if a == null or p == null or p.hp <= 0.0:
		return null
	if not a.tamed or a.young:
		msg(id, "Ese caballo no está domado: usa el lazo." if not a.tamed else "Es demasiado joven.")
		return null
	if a.combat_pos().distance_to(Vector2(p.px, p.pz)) > cfg("alcance_m") + 0.6:
		msg(id, "Demasiado lejos.")
		return null
	var other := rider_of(aid)
	if other != 0 and other != id:
		msg(id, "Ya lo monta otra persona.")
		return null
	return a

# ------------------------------------------------------------------ peticiones
@rpc("any_peer", "call_remote", "reliable")
func srv_saddle(aid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if _usable(id, aid) == null:
		return
	var held := Inv.selected(world.inv.get(id, {}))
	if held == "silla_montar" and not tacks.has(aid):
		world.take(id, {held: 1})
		tacks[aid] = {"bags": null}
		msg(id, "Caballo ensillado.")
	elif held == "alforjas" and tacks.has(aid) and tacks[aid]["bags"] == null:
		world.take(id, {held: 1})
		var bags: Array = []
		bags.resize(int(cfg("alforjas_huecos")))
		tacks[aid]["bags"] = bags
		msg(id, "Alforjas puestas.")
	else:
		msg(id, "Primero la silla." if held == "alforjas" and not tacks.has(aid) else "Ya lo lleva puesto.")
		return
	share()

## Quitar la silla (y las alforjas): solo vacías y sin jinete.
@rpc("any_peer", "call_remote", "reliable")
func srv_unsaddle(aid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server() or not tacks.has(aid):
		return
	var id := world._sender()
	if _usable(id, aid) == null:
		return
	if rider_of(aid) != 0:
		msg(id, "Baja primero del caballo.")
		return
	var bags: Variant = tacks[aid]["bags"]
	if bags != null and bags.any(func(s): return s != null):
		msg(id, "Vacía las alforjas primero.")
		return
	tacks.erase(aid)
	share()
	world.give(id, "silla_montar", 1)
	if bags != null:
		world.give(id, "alforjas", 1)

@rpc("any_peer", "call_remote", "reliable")
func srv_bags(aid: int, store: bool, i: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server() or not tacks.has(aid) or tacks[aid]["bags"] == null:
		return
	var id := world._sender()
	if horse_of(id) != aid and _usable(id, aid) == null:
		return
	if Boats.transfer(world, id, tacks[aid]["bags"], store, i):
		share()
	else:
		msg(id, "No cabe.")

@rpc("any_peer", "call_remote", "reliable")
func srv_mount(aid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if horse_of(id) != 0 or world.boats.boat_of(id) != 0:
		return
	var a := _usable(id, aid)
	if a == null:
		return
	if not tacks.has(aid):
		msg(id, "Necesita una silla de montar.")
		return
	if a.work != null:
		msg(id, "Está trabajando.")
		return
	if _no_go(a.st.x, a.st.z, a.st.y):
		msg(id, "Aquí dentro no se puede montar.")
		return
	riders[id] = aid
	_synced.erase(id)
	_hp[id] = Boats.player_of(world, id).hp
	a.leader = id
	share()
	world._to(id, "cl_travel", [a.st.x, a.st.z])

@rpc("any_peer", "call_remote", "reliable")
func srv_dismount() -> void:
	if not world.guard.admit(false):
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if horse_of(id) == 0:
		return
	var a := _horse(horse_of(id))
	var p := Boats.player_of(world, id)
	var at := Vector2(p.px, p.pz)
	var spot: Variant = Boats.safe_spot(world, at + Vector2(cos(p.facing), -sin(p.facing)) * 0.9, p.py, 3.0, 0)
	if spot == null:
		msg(id, "No hay sitio para bajar.")
		return
	leave(id)
	if a != null:
		a.goal = at
	world._to(id, "cl_travel", [spot.x, spot.y])

## Se acaba la monta: el caballo se queda donde está.
func leave(id: int) -> void:
	if not riders.has(id):
		return
	var a := _horse(riders[id])
	riders.erase(id)
	_synced.erase(id)
	_hp.erase(id)
	if a != null:
		a.leader = 0
		a.home = a.combat_pos()
		a.goal = a.home
		a.path = []
		a.moving = false
		world.animals._set_state(a, "idle")
	share()

## Silbido: el caballo ensillado más cercano (a menos de 100 m) viene.
@rpc("any_peer", "call_remote", "reliable")
func srv_whistle() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := Boats.player_of(world, id)
	if p == null or horse_of(id) != 0:
		return
	var at := Vector2(p.px, p.pz)
	var best: Animal = null
	var d := cfg("silbido_m")
	for aid in tacks:
		var a := _horse(aid)
		if a != null and a.work == null and a.leader == 0 and rider_of(aid) == 0 and a.combat_pos().distance_to(at) < d:
			best = a
			d = a.combat_pos().distance_to(at)
	if best == null:
		msg(id, "Ningún caballo te oye.")
		return
	best.goal = at
	best.home = at
	best.path = world.animals.pens.path(best.tile(), Vector2i(floori(at.x), floori(at.y)))
	best.wait_t = 0.0
	world.animals._set_state(best, "follow")
	_coming[best.id] = {"to": at, "t": 40.0}
	msg(id, "Tu caballo viene.")

var _coming: Dictionary = {}     # id -> {to, t}

# ------------------------------------------------------------------ servidor (después de animals.tick)
func tick(dt: float) -> void:
	for aid in _coming.keys():
		var c: Dictionary = _coming[aid]
		var a := _horse(aid)
		c["t"] -= dt
		if a == null or c["t"] <= 0.0 or a.leader != 0 or a.combat_pos().distance_to(c["to"]) < 1.8:
			_coming.erase(aid)
			continue
		a.goal = c["to"]
		world.animals._set_state(a, "follow")
		a.wait_t = 1.0
	for id in riders.keys():
		var a := _horse(riders[id])
		var p := Boats.player_of(world, id)
		if a == null or p == null or p.hp <= 0.0:
			leave(id)
			continue
		if p.hp < float(_hp.get(id, p.hp)) - 2.0:
			var from := Vector2(p.px, p.pz)
			leave(id)
			a.goal = from + Vector2.from_angle(randf() * TAU) * 9.0
			world.animals._set_state(a, "flee")
			a.t = 0.0
			msg(id, "¡Te han dado! El caballo huye.")
			continue
		_hp[id] = p.hp
		var at := Vector2(p.px, p.pz)
		if not _synced.has(id):
			if at.distance_to(a.combat_pos()) < 2.0:
				_synced[id] = true
			continue
		var moved := at.distance_to(a.combat_pos()) > 0.01
		a.leader = id
		a.st.x = p.px
		a.st.z = p.pz
		a.st.y = p.py
		a.yaw = p.facing
		a.home = at
		a.goal = at
		a.path = []
		a.moving = p.moving or moved
		world.animals._set_state(a, "follow")
	_drop_orphans()

## Si el caballo muere o desaparece, los arreos y la carga quedan en el suelo.
func _drop_orphans() -> void:
	var d := world.animals
	if d._pending != null or d._wg == null:
		return      # aún no se han colocado los animales guardados
	for aid in tacks.keys():
		if _horse(aid) != null:
			_last_at[aid] = _horse(aid).combat_pos()
			continue
		if not _last_at.has(aid):
			continue
		var at: Vector2 = _last_at[aid]
		world.spawn_drop("silla_montar", 1, at)
		var bags: Variant = tacks[aid]["bags"]
		if bags != null:
			world.spawn_drop("alforjas", 1, at)
			for sl in bags:
				if sl != null:
					world.spawn_drop(sl["id"], int(sl["n"]), at, int(sl.get("d", -1)))
		tacks.erase(aid)
		_last_at.erase(aid)
		share()

var _last_at: Dictionary = {}

# ------------------------------------------------------------------ cada equipo
func _no_go(x: float, z: float, y: float) -> bool:
	return world.wg.liquid(x, z) or world.building._roofed(Vector2i(floori(x), floori(z)), y)

func ride_step(p: Player, delta: float) -> void:
	if horse_of(p.peer_id) == 0:
		p.ride = {}
		return
	var r := p.ride
	var stamina := float(r.get("stamina", 100.0))
	var tired: bool = r.get("tired", false)
	var run: bool = not tired and (p.sprint_lock or Input.is_action_pressed("correr") or p.injected.get("correr", false))
	var y := p.st.y
	Boats.ride_move(p, delta, cfg("galope_ms") if run else cfg("paso_ms"), func(x, z): return _no_go(x, z, y))
	stamina = clampf(stamina + (-cfg("gasto_s") if run and p.moving else cfg("recupera_s")) * delta, 0.0, 100.0)
	r["stamina"] = stamina
	r["tired"] = stamina <= 0.0 or (tired and stamina < 30.0)

func _apply_rides() -> void:
	for p in Boats.players_of(world):
		if riders.has(p.peer_id):
			if p.ride.get("type", "") != "horse":
				p.ride = {"type": "horse", "by": self, "h": cfg("altura_jinete")}
		elif p.ride.get("type", "") == "horse":
			p.ride = {}

func _process(_delta: float) -> void:
	if world == null or not world.started:
		return
	_apply_rides()
	var down := Input.is_physical_key_pressed(WHISTLE_KEY)
	if down and not _whistle_was:
		var p := Boats.player_of(world, multiplayer.get_unique_id())
		if p != null and p.input_enabled:
			ask("srv_whistle")
	_whistle_was = down
	for aid in _saddles.keys():
		if not tacks.has(aid) or not is_instance_valid(_saddles[aid]):
			if is_instance_valid(_saddles[aid]):
				_saddles[aid].queue_free()
			_saddles.erase(aid)
	for aid in tacks:
		var a := _horse(aid)
		if a == null:
			continue
		if not _saddles.has(aid):
			_saddles[aid] = _make_saddle()
			a.add_child(_saddles[aid])
		# con jinete local, el caballo se dibuja donde está él
		var who := rider_of(aid)
		var pl := Boats.player_of(world, who) if who != 0 else null
		if pl != null:
			a.position = Vector3(pl.dx - world.origin_x, pl.dy, pl.dz - world.origin_z)
		_saddles[aid].modulate = Color.WHITE if tacks[aid]["bags"] == null else Color(1.0, 0.85, 0.65)

static func _make_saddle() -> Sprite3D:
	var img := Image.create_empty(16, 10, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(2, 1, 12, 4), Color("7a3a18"))
	img.fill_rect(Rect2i(3, 0, 3, 2), Color("5a2a10"))
	img.fill_rect(Rect2i(4, 5, 2, 4), Color("3a2a20"))
	img.fill_rect(Rect2i(10, 4, 5, 4), Color("a8743a"))
	var s := Sprite3D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.pixel_size = 1.0 / 20.0
	s.shaded = false
	s.position = Vector3(0, 1.1, 0.05)
	return s

## El caballo al alcance del jugador (el ensillado primero), o null.
func near_horse(p: Player) -> Animal:
	var at := Vector2(p.px, p.pz)
	var best: Animal = null
	var score := INF
	for aid in world.animals.list:
		var a := _horse(aid)
		if a == null or a.young or a.combat_pos().distance_to(at) > cfg("alcance_m"):
			continue
		var s := a.combat_pos().distance_to(at) + (0.0 if tacks.has(aid) else 0.5)
		if s < score:
			score = s
			best = a
	return best

## F / X del jugador local. true = atendida. Con lazo, comida, arma o tijeras manda la granja.
func act(p: Player, item: String) -> bool:
	if horse_of(p.peer_id) != 0:
		ask("srv_dismount")
		return true
	if not p.ride.is_empty():
		return false
	var a := near_horse(p)
	if a == null:
		return false
	if item == "silla_montar" or item == "alforjas":
		ask("srv_saddle", [a.id])
		return true
	if not tacks.has(a.id) or item in ["lazo", "tijeras"] or item in AnimalDirector.FOODS or Economy.tool_of(item).get("tipo", "") in AnimalDirector.WEAPONS:
		return false
	ask("srv_mount", [a.id])
	return true

func prompt(p: Player, item: String) -> String:
	var f := InputHints.tag("F", "X")
	var u := InputHints.tag("U", "Cruceta")
	var aid := horse_of(p.peer_id)
	if aid != 0:
		return "%s bajar%s · Mayús galopar (%d%%)" % [f, " · %s alforjas" % u if tacks.get(aid, {}).get("bags") != null else "", int(p.ride.get("stamina", 100.0))]
	var a := near_horse(p)
	if a == null or not p.ride.is_empty():
		return ""
	if item == "silla_montar" and not tacks.has(a.id):
		return "%s ensillar" % f
	if item == "alforjas" and tacks.has(a.id) and tacks[a.id]["bags"] == null:
		return "%s poner las alforjas" % f
	if tacks.has(a.id) and not (item in ["lazo", "tijeras"] or item in AnimalDirector.FOODS):
		return "%s montar · %s arreos" % [f, u]
	return ""

## U: alforjas y quitar la silla.
func open_cargo(p: Player) -> bool:
	var aid := horse_of(p.peer_id)
	if aid == 0:
		var a := near_horse(p)
		if a == null or not tacks.has(a.id):
			return false
		aid = a.id
	world.boats.open_panel("Alforjas" if tacks[aid]["bags"] != null else "Arreos (sin alforjas)",
		func(): return ([] if tacks[aid]["bags"] == null else tacks[aid]["bags"]) if tacks.has(aid) else null,
		func(store, i): ask("srv_bags", [aid, store, i]),
		[["Quitar silla y alforjas", func(): ask("srv_unsaddle", [aid])]])
	return true
