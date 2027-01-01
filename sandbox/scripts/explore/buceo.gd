# © 2026 Byleem Codex.
class_name Diving
extends Node
## Buceo (world.diving, autoridad del anfitrión): profundidad 1-3, oxígeno según el equipo que se lleve,
## peligros y subida sin quedar dentro de una pared. En mundos v1 y v2 la profundidad es un estado sobre el
## mismo sitio; en v3 cada profundidad es su plano (5-7) y se viaja a su fondo. Números: economia.json "buceo".

const HURT_GAP := 2.0

var world: World
var divers: Dictionary = {}      # servidor: peer -> {d, o, max, slow, choke, lamp, settle}
var depths: Dictionary = {}      # todos: peer -> profundidad (1..3)
var mine: Dictionary = {}        # cliente local: {d, o, max, slow}
var hazards: Dictionary = {}     # servidor: id -> {k, x, z, d, a, cool, flee}; clientes: id -> {k, x, z, d}
var auto_hazards := true
var _next := 1
var _spawn_t := 0.0
var _net_t := 0.0
var _ui: CanvasLayer
var _bar: ProgressBar
var _tint: ColorRect
var _hz: Dictionary = {}         # id -> Sprite3D
var _keys := [false, false]
var _grace: Dictionary = {}       # v3: peer -> s sin volver a darlo por sumergido (acaba de subir)

static func cfg(k: String) -> Variant:
	return Economy.data["buceo"][k]

func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func msg(id: int, t: String) -> void:
	world._to(id, "cl_msg", [t])

func clear() -> void:
	divers.clear()
	depths.clear()
	_grace.clear()
	mine.clear()
	hazards.clear()
	for id in _hz:
		_hz[id].queue_free()
	_hz.clear()

func join(peer: int) -> void:
	if peer != multiplayer.get_unique_id():
		for id in depths:
			cl_depth.rpc_id(peer, id, depths[id])

# ------------------------------------------------------------------ equipo
static func gear(inv: Dictionary) -> int:
	if Inv.count(inv, "escafandra") > 0:
		return 3
	if Inv.count(inv, "mascara_buceo") > 0 and Inv.count(inv, "aletas") > 0:
		return 2
	return 1 if Inv.count(inv, "snorkel") > 0 else 0

static func max_depth(inv: Dictionary) -> int:
	var g := gear(inv)
	var d := int(cfg("fondo")[g])
	if g >= 2 and Inv.count(inv, "farol_estanco") > 0 and Inv.count(inv, "aceite_pescado") > 0:
		d += 1
	return mini(d, 3)

## Oxígeno en segundos; -1 = sin límite (escafandra con la manguera al bote).
func oxygen_max(id: int, at: Vector2) -> float:
	var g := gear(world.inv.get(id, {}))
	if g == 3 and _hose(at):
		return -1.0
	return float(cfg("oxigeno_s")[g])

func _hose(at: Vector2) -> bool:
	var s: Array = world.wg.to_plane(at.x, at.y, 0)
	var surf := Vector2(s[0], s[1])
	for bid in world.boats.boats:
		var b: Dictionary = world.boats.boats[bid]
		if b["k"] in ["bote", "velero"] and surf.distance_to(Vector2(b["x"], b["z"])) <= float(cfg("manguera_m")):
			return true
	return false

## Fondo que hay bajo un punto de la superficie (1..3); 0 si no es agua.
static func water_depth(wg: WorldGen, at: Vector2) -> int:
	if not wg.tile_is_water(at.x, at.y):
		return 0
	var s := wg.sample2(floori(at.x), floori(at.y))
	if s.y != WorldGen.W_SEA:
		return 1
	return clampi(s.z - (1 if wg.gen >= 3 else 0), 1, 3)

## v3: punto del fondo del plano de esa profundidad bajo (o junto a) `at`, o null.
static func seabed(wg: WorldGen, at: Vector2, d: int) -> Variant:
	for r in [0.0, 1.0, 2.0, 3.0, 4.0]:
		for i in 12:
			var s: Array = wg.to_plane(at.x + cos(TAU * i / 12.0) * r, at.y + sin(TAU * i / 12.0) * r, 4 + d)
			if wg.sample2(floori(s[0]), floori(s[1])).x < WorldGen3.ROCK_LV:
				return Vector2(s[0], s[1])
			if r == 0.0:
				break
	return null

# ------------------------------------------------------------------ sumergirse y subir
func _position(p: Player) -> Vector2:
	return Vector2(p.px, p.pz)

## delta: +1 baja, -1 sube.
@rpc("any_peer", "call_remote", "reliable")
func srv_dive(delta: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := Boats.player_of(world, id)
	if p == null or p.hp <= 0.0 or world.boats.boat_of(id) != 0 or world.mounts.horse_of(id) != 0:
		return
	var st: Dictionary = divers.get(id, {})
	var d := int(st.get("d", 0))
	var to := d + clampi(delta, -1, 1)
	if to <= 0:
		if d > 0:
			surface(id)
		return
	var at := _position(p)
	var v3 := world.gen >= 3 and world.wg.plane_of(at.x, at.y) >= 5
	var surf: Array = world.wg.to_plane(at.x, at.y, 0)
	var top := Vector2(surf[0], surf[1])
	if d == 0 and not v3 and not world.wg.deep_water(at.x, at.y):
		msg(id, "Aquí no cubre lo bastante para bucear.")
		return
	if to > max_depth(world.inv.get(id, {})):
		msg(id, "Para bajar más necesitas mejor equipo.")
		return
	if to > water_depth(world.wg, top):
		msg(id, "El fondo no llega tan abajo aquí.")
		return
	var dest: Variant = null
	if world.gen >= 3:
		dest = seabed(world.wg, top, to)
		if dest == null:
			msg(id, "El fondo no llega tan abajo aquí.")
			return
	if st.is_empty():
		var m := oxygen_max(id, at)
		st = {"d": 0, "o": float(cfg("oxigeno_s")[gear(world.inv.get(id, {}))]) if m < 0.0 else m, "max": m,
			"slow": 0.0, "choke": 0.0, "lamp": 0.0, "settle": 0.0}
		divers[id] = st
	st["d"] = to
	st["settle"] = 1.5
	_set_depth(id, to)
	_tell(id)
	if dest != null:
		world._to(id, "cl_travel", [dest.x, dest.y])

## Sube a la superficie en un sitio libre (agua abierta o tierra), nunca dentro de una pared ni bajo el hielo.
func surface(id: int) -> void:
	var p := Boats.player_of(world, id)
	if p == null or not divers.has(id):
		return
	var at := _position(p)
	var s: Array = world.wg.to_plane(at.x, at.y, 0)
	var top := Vector2(s[0], s[1])
	var spot: Variant = Boats.safe_spot(world, top, 0.0, float(cfg("subida_m")), 1)
	if spot == null:
		spot = Boats.safe_spot(world, top, 1.0, 60.0, 1)
	if spot == null:
		msg(id, "No hay salida por aquí: busca un hueco.")
		return
	_finish(id)
	if spot.distance_to(at) > 0.05:
		world._to(id, "cl_travel", [spot.x, spot.y])

## Sin aire no se muere: se despierta junto al barco o en la orilla.
func faint(id: int) -> void:
	var p := Boats.player_of(world, id)
	var s: Array = world.wg.to_plane(p.px, p.pz, 0)
	var at := Vector2(s[0], s[1])
	var bid: int = world.boats.nearest(at, 100.0)
	if bid != 0:
		at = Vector2(world.boats.boats[bid]["x"], world.boats.boats[bid]["z"])
	var spot: Variant = Boats.safe_spot(world, at, 1.0, 80.0, 0)
	if bid != 0 or spot == null:
		spot = Boats.safe_spot(world, at, 0.0, 10.0, 1)
	msg(id, "Te has desmayado sin aire. Despiertas %s." % ("junto al barco" if bid != 0 else "a salvo"))
	_finish(id)
	if spot != null:
		world._to(id, "cl_travel", [spot.x, spot.y])

## Deja de bucear sin moverse (subió a un barco, murió o se fue).
func stop(id: int) -> void:
	if divers.has(id):
		_finish(id)

func _finish(id: int) -> void:
	divers.erase(id)
	_grace[id] = 3.0
	_set_depth(id, 0)
	world._to_node(self, id, "cl_me", [{}])

func _set_depth(id: int, d: int) -> void:
	cl_depth(id, d)
	if world._has_remote():
		cl_depth.rpc(id, d)

func _tell(id: int) -> void:
	var st: Dictionary = divers[id]
	world._to_node(self, id, "cl_me", [{"d": st["d"], "o": st["o"], "max": st["max"], "slow": st["slow"] > 0.0}])

@rpc("authority", "call_remote", "reliable")
func cl_depth(id: int, d: int) -> void:
	if d <= 0:
		depths.erase(id)
	else:
		depths[id] = d
	_apply_rides()

@rpc("authority", "call_remote", "reliable")
func cl_me(st: Dictionary) -> void:
	mine = st.duplicate()

# ------------------------------------------------------------------ servidor
## v3: quien esté en el fondo sin estar anotado (partida cargada, por ejemplo) sigue buceando y puede subir.
func _adopt(dt: float) -> void:
	for p in Boats.players_of(world):
		var id: int = p.peer_id
		_grace[id] = maxf(0.0, float(_grace.get(id, 0.0)) - dt)
		var plane := world.wg.plane_of(p.px, p.pz)
		if _grace[id] > 0.0 or divers.has(id) or plane < 5 or plane > 7 or p.hp <= 0.0:
			continue
		var m := oxygen_max(id, _position(p))
		divers[id] = {"d": plane - 4, "o": float(cfg("oxigeno_s")[gear(world.inv.get(id, {}))]), "max": m,
			"slow": 0.0, "choke": 0.0, "lamp": 0.0, "settle": 0.0}
		_set_depth(id, plane - 4)

func tick(dt: float) -> void:
	if world.gen >= 3:
		_adopt(dt)
	for id in divers.keys():
		var st: Dictionary = divers[id]
		var p := Boats.player_of(world, id)
		if p == null or p.hp <= 0.0:
			_finish(id)
			continue
		var at := _position(p)
		var d := int(st["d"])
		st["settle"] = maxf(0.0, st["settle"] - dt)
		# al llegar a la orilla se sale; donde cubre menos, se sube con el fondo
		if world.gen < 3 and st["settle"] <= 0.0:
			if not world.wg.deep_water(at.x, at.y):
				if world.wg.liquid(at.x, at.y):
					_finish(id)
				else:
					surface(id)
				continue
			var bottom := water_depth(world.wg, at)
			if bottom < d:
				d = bottom
				st["d"] = d
				_set_depth(id, d)
		st["slow"] = maxf(0.0, st["slow"] - dt)
		var m := oxygen_max(id, at)
		st["max"] = m
		if d >= 3:
			st["lamp"] += dt
			if st["lamp"] >= float(cfg("aceite_s")):
				st["lamp"] = 0.0
				if Inv.count(world.inv.get(id, {}), "aceite_pescado") > 0:
					world.take(id, {"aceite_pescado": 1})
				if Inv.count(world.inv.get(id, {}), "aceite_pescado") == 0:
					msg(id, "El farol se ha quedado sin aceite.")
					surface(id)
					continue
		if m < 0.0:
			st["o"] = float(cfg("oxigeno_s")[3])
		else:
			var was: float = st["o"]
			st["o"] = clampf(minf(st["o"], m) - float(cfg("gasto")[d - 1]) * dt, 0.0, m)
			if was > m * 0.25 and st["o"] <= m * 0.25:
				msg(id, "¡Queda poco aire!")
		if st["o"] <= 0.0 and m >= 0.0:
			st["choke"] += dt
			if st["choke"] >= 1.0:
				st["choke"] -= 1.0
				var dmg := float(cfg("ahogo_dano_s"))
				if p.hp <= dmg + 0.5:
					faint(id)
					continue
				_hurt(p, dmg, Vector2.INF)
		else:
			st["choke"] = 0.0
	_hazard_tick(dt)
	_net_t += dt
	if _net_t >= 0.2:
		_net_t = 0.0
		for id in divers:
			_tell(id)
		_send_hazards()

func _hurt(p: Player, dmg: float, from: Vector2) -> void:
	var f := Vector2(p.px, p.pz) if from == Vector2.INF else from
	if p.peer_id == multiplayer.get_unique_id():
		p.net_damage(dmg, f.x, f.y)
	else:
		world.guard.damage(p.peer_id, dmg)
		p.net_damage.rpc_id(p.peer_id, dmg, f.x, f.y)

# ------------------------------------------------------------------ peligros
func add_hazard(kind: String, at: Vector2, d: int) -> int:
	var id := _next
	_next += 1
	hazards[id] = {"k": kind, "x": at.x, "z": at.y, "d": d, "a": randf() * TAU, "cool": 0.0, "flee": 0.0}
	return id

func _hazard_tick(dt: float) -> void:
	if divers.is_empty():
		hazards.clear()
		return
	_spawn_t += dt
	if auto_hazards and _spawn_t >= float(cfg("peligro_cada_s")):
		_spawn_t = 0.0
		for id in divers:
			var p := Boats.player_of(world, id)
			var d := int(divers[id]["d"])
			var at := _position(p) + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 7.0)
			var s: Array = world.wg.to_plane(at.x, at.y, 0)
			if hazards.size() < 3 * divers.size() and world.wg.sample2(floori(s[0]), floori(s[1])).y == WorldGen.W_SEA:
				var kinds: Array = cfg("peligros")[d - 1]
				add_hazard(kinds[randi() % kinds.size()], at, d)
	var calm := world.difficulty == "tranquila"
	for hid in hazards.keys():
		var h: Dictionary = hazards[hid]
		var at := Vector2(h["x"], h["z"])
		var prey: Player = null
		var best := 20.0
		for id in divers:
			var p := Boats.player_of(world, id)
			if int(divers[id]["d"]) == int(h["d"]) and at.distance_to(_position(p)) < best:
				best = at.distance_to(_position(p))
				prey = p
		if prey == null:
			hazards.erase(hid)
			continue
		h["cool"] = maxf(0.0, h["cool"] - dt)
		h["flee"] = maxf(0.0, h["flee"] - dt)
		var to := _position(prey)
		var v := Vector2.ZERO
		match h["k"]:
			"medusa":
				h["a"] += dt * 0.3
				v = Vector2.from_angle(h["a"]) * 0.4
			"tiburon":
				if h["flee"] > 0.0:
					v = (at - to).normalized() * 5.0
				elif not calm and Inv.count(world.inv.get(prey.peer_id, {}), "pescado") > 0 and h["cool"] <= 0.0:
					v = (to - at).normalized() * 4.0      # huele el pescado crudo: embiste
				else:      # ronda
					h["a"] += dt * 0.6
					v = (to + Vector2.from_angle(h["a"]) * 4.0 - at).limit_length(1.0) * 2.5
		at += v * dt
		h["x"] = at.x
		h["z"] = at.y
		if h["flee"] <= 0.0 and h["cool"] <= 0.0 and at.distance_to(to) < 0.8:
			h["cool"] = HURT_GAP
			var dmg := float(cfg("dano")[h["k"]])
			if h["k"] == "tiburon" and calm:
				h["flee"] = 4.0
				msg(prey.peer_id, "Un tiburón te ronda.")
				continue
			if h["k"] == "medusa":
				divers[prey.peer_id]["slow"] = 3.0
			_hurt(prey, dmg, at)

## El arpón en la mano ahuyenta al tiburón.
@rpc("any_peer", "call_remote", "reliable")
func srv_scare() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := Boats.player_of(world, id)
	if p == null or not divers.has(id) or Inv.selected(world.inv.get(id, {})) != "arpon":
		return
	for hid in hazards:
		var h: Dictionary = hazards[hid]
		if h["k"] == "tiburon" and _position(p).distance_to(Vector2(h["x"], h["z"])) < float(cfg("arpon_m")):
			h["flee"] = 6.0
			world.eco.wear(id, int(world.inv[id]["sel"]))
			msg(id, "El tiburón se aleja.")

func _send_hazards() -> void:
	if not world._has_remote():
		return
	for id in world.names:
		if id == multiplayer.get_unique_id() or not id in multiplayer.get_peers():
			continue
		var list := {}
		for hid in hazards:
			var h: Dictionary = hazards[hid]
			if divers.has(id) and int(h["d"]) == int(divers[id]["d"]):
				list[hid] = {"k": h["k"], "x": h["x"], "z": h["z"], "d": h["d"]}
		cl_hazards.rpc_id(id, list)

@rpc("authority", "call_remote", "reliable")
func cl_hazards(list: Dictionary) -> void:
	hazards = list

# ------------------------------------------------------------------ cada equipo
func ride_step(p: Player, delta: float) -> void:
	if mine.is_empty():
		p.ride = {}
		return
	var spd: float = Player.SWIM_SPEED
	if Inv.count(world.my_inv, "aletas") > 0:
		spd *= float(cfg("aletas_mult"))
	if not world.my_inv.get("s", []).has(null):
		spd *= float(cfg("cargado_mult"))
	if mine.get("slow", false):
		spd *= 0.6
	var wg := world.wg
	Boats.ride_move(p, delta, spd, (func(x, z): return not wg.liquid(x, z)) if wg.gen < 3 else Callable())
	p.anim = "swim" if p.moving else "swim_idle"

func _apply_rides() -> void:
	for p in Boats.players_of(world):
		if depths.has(p.peer_id):
			p.ride = {"type": "dive", "by": self, "h": -0.15 * depths[p.peer_id]}
		elif p.ride.get("type", "") == "dive":
			p.ride = {}

func _process(_delta: float) -> void:
	if world == null or not world.started:
		return
	_apply_rides()
	var p := Boats.player_of(world, multiplayer.get_unique_id())
	if p != null:
		# en el agua: agacharse baja, saltar sube
		var now := [p._held("agacharse"), p._held("saltar")]
		if p.input_enabled and (p.swimming or not mine.is_empty()):
			if now[0] and not _keys[0]:
				ask("srv_dive", [1])
			if now[1] and not _keys[1] and not mine.is_empty():
				ask("srv_dive", [-1])
		_keys = now
	_draw()

func _draw() -> void:
	if mine.is_empty():
		if _ui != null:
			_ui.visible = false
	else:
		if _ui == null:
			_ui = CanvasLayer.new()
			_ui.layer = -1      # sobre el mundo, debajo de rótulos e interfaz
			_tint = ColorRect.new()
			_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
			_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_ui.add_child(_tint)
			_bar = ProgressBar.new()
			_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
			_bar.position += Vector2(-100, 60)
			_bar.custom_minimum_size = Vector2(200, 16)
			_bar.show_percentage = false
			_ui.add_child(_bar)
			add_child(_ui)
		_ui.visible = true
		_tint.color = Color(0.03, 0.2, 0.42, 0.18 + 0.14 * int(mine["d"]))
		var m: float = mine["max"]
		_bar.max_value = 1.0 if m < 0.0 else m
		_bar.value = 1.0 if m < 0.0 else float(mine["o"])
		_bar.modulate = Color(1.0, 0.45, 0.4) if m > 0.0 and float(mine["o"]) <= m * 0.25 else Color(0.6, 0.85, 1.0)
	for hid in _hz.keys():
		if not hazards.has(hid):
			_hz[hid].queue_free()
			_hz.erase(hid)
	for hid in hazards:
		var h: Dictionary = hazards[hid]
		if not _hz.has(hid):
			_hz[hid] = _make_hazard(h["k"])
			world.add_child(_hz[hid])
		var s: Sprite3D = _hz[hid]
		s.visible = int(h["d"]) == int(mine.get("d", 0))
		s.position = Vector3(h["x"] - world.origin_x, world.wg.ground_h(h["x"], h["z"]) + 0.5, h["z"] - world.origin_z)

static func _make_hazard(kind: String) -> Sprite3D:
	var img := Image.create_empty(24, 16, false, Image.FORMAT_RGBA8)
	match kind:
		"medusa":
			img.fill_rect(Rect2i(7, 2, 10, 6), Color("d890e0"))
			for x in [8, 11, 14]:
				img.fill_rect(Rect2i(x, 8, 2, 7), Color("b060c0"))
		"raya":
			for i in 8:
				img.fill_rect(Rect2i(12 - i, 3 + i, 2 * i + 1, 1), Color("8a7a60"))
			img.fill_rect(Rect2i(12, 11, 1, 5), Color("5a4a38"))
		_:
			img.fill_rect(Rect2i(3, 7, 17, 5), Color("7a8894"))
			img.fill_rect(Rect2i(19, 9, 4, 2), Color("7a8894"))
			img.fill_rect(Rect2i(1, 4, 3, 10), Color("5a6874"))
			for i in 5:
				img.fill_rect(Rect2i(11 - i / 2, 2 + i, i + 1, 1), Color("5a6874"))
	var s := Sprite3D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.pixel_size = 1.0 / 16.0
	s.shaded = false
	return s

func act(p: Player, item: String) -> bool:
	if not depths.has(p.peer_id):
		return false
	if item == "arpon":
		ask("srv_scare")
	else:
		ask("srv_dive", [-1])
	return true

func prompt(p: Player, item: String) -> String:
	if mine.is_empty():
		return "%s bucear" % InputHints.tag("Ctrl", "B") if p.swimming else ""
	var air := "sin límite" if float(mine["max"]) < 0.0 else "%d s" % ceili(mine["o"])
	return "Profundidad %d · aire %s\n%s bajar · %s subir%s" % [mine["d"], air, InputHints.tag("Ctrl", "B"), InputHints.tag("Espacio", "A"),
		" · %s ahuyentar" % InputHints.tag("F", "X") if item == "arpon" else ""]
