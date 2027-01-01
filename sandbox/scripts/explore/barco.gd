# © 2026 Byleem Codex.
class_name Boats
extends Node
## Balsa, canoa, bote y velero (world.boats, autoridad del anfitrión): botar, subir, bajar, carga, viento,
## deriva y tormenta. El que lleva el timón (el primero que sube) calcula su movimiento, como a pie.
## También guarda lo que comparten montura y buceo: sitio seguro, paso de vehículo y panel de carga.
## Números en data/economia.json ("barcos").

const NET_S := 0.1
const BOARD_M := 2.6

var world: World
var boats: Dictionary = {}       # id -> {k, x, z, yaw, cargo: Array, anchored, riders: Array} (se guarda sin riders)
var _next := 1
var _synced: Dictionary = {}     # servidor: peer -> ya ha llegado al barco (antes no manda su posición)
var _storm: Dictionary = {}      # servidor: id -> s de tormenta con gente encima
var _net_t := 0.0
var _dirty_pos := false
var _nodes: Dictionary = {}      # id -> Node3D
var panel: CargoPanel

static func cfg(kind: String) -> Dictionary:
	return Economy.data["barcos"][kind]

static func is_boat(item: String) -> bool:
	return Economy.data["barcos"].has(item)

# ------------------------------------------------------------------ comunes (montura, buceo)
## ¿Se puede estar de pie ahí? Tierra (o hielo) sin agua, sin construcciones ni obstáculos.
static func walkable(w: World, at: Vector2) -> bool:
	var wg := w.wg
	if wg.outside(at.x, at.y) or wg.ground_h(at.x, at.y) >= 1000.0 or wg.liquid(at.x, at.y):
		return false
	var t := Vector2i(floori(at.x), floori(at.y))
	if not w.get_bld(t).is_empty() or w.building.column_used(t):
		return false
	var p := w.prop_present(t)
	return p.is_empty() or w.prop_solid_r(p) <= 0.0

## Punto más cercano donde quedar sin meterse en una pared, o null. `ref_h`: altura desde la que se baja o sube.
## `water`: 0 solo tierra, 1 primero agua, 2 primero tierra y si no agua.
static func safe_spot(w: World, from: Vector2, ref_h: float, max_r: float, water: int) -> Variant:
	var passes: Array = [["land"], ["water", "land"], ["land", "water"]][water]
	for what in passes:
		var r := 0.0
		while r <= max_r:
			for i in (1 if r == 0.0 else 16):
				var at := from + Vector2.from_angle(TAU * i / 16.0) * r
				if what == "water":
					if not w.wg.outside(at.x, at.y) and w.wg.liquid(at.x, at.y):
						return at
				elif walkable(w, at) and w.wg.ground_h(at.x, at.y) - ref_h <= 1.7:
					return at
			r += 0.7 if r < 6.0 else 2.0
	return null

## Paso de quien va montado, en barco o buceando: entrada normal, sin saltos ni acciones.
## `deny(x, z)` marca por dónde no se puede ir.
static func ride_move(p: Player, delta: float, speed: float, deny: Callable) -> void:
	var w := p.world
	if p.input_enabled:
		p.tick_food(delta)
	p._regen(delta)
	var dir := p._read_dir(w.cam_yaw) if p.input_enabled else Vector2.ZERO
	p.action = ""
	p.swimming = false
	p.st.hp = p.hp
	var x0 := p.st.x
	var z0 := p.st.z
	if dir != Vector2.ZERO:
		p.facing = atan2(dir.x, dir.y)
	p.st.deny = deny
	Movement.step(w.wg, p.st, dir, false, delta, speed, w.solids_near)
	p.st.deny = Callable()
	p.px = p.st.x
	p.pz = p.st.z
	p.py = p.st.y
	p.moving = Vector2(p.st.x - x0, p.st.z - z0).length() > 0.2 * delta
	p.anim = "idle"
	p.anim_speed = 1.0

static func players_of(w: World) -> Array:
	return [] if w.players_root == null else w.players_root.get_children()

static func player_of(w: World, id: int) -> Player:
	return null if w.players_root == null else w.players_root.get_node_or_null(str(id)) as Player

# ------------------------------------------------------------------ estado
func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func _all(m: String, args: Array) -> void:
	callv(m, args)
	if world._has_remote():
		callv("rpc", [m] + args)

func msg(id: int, t: String) -> void:
	world._to(id, "cl_msg", [t])

func clear() -> void:
	_synced.clear()
	_storm.clear()
	for id in boats:
		boats[id]["riders"] = []
	for id in _nodes:
		_nodes[id].queue_free()
	_nodes.clear()
	if panel != null:
		panel.close()

func load_state(data: Dictionary) -> void:
	clear()
	var d: Dictionary = data.get("boats", {})
	_next = int(d.get("next", 1))
	boats = d.get("list", {}).duplicate(true)
	for id in boats:
		boats[id]["riders"] = []
		_next = maxi(_next, int(id) + 1)

func save_data() -> Dictionary:
	var list := boats.duplicate(true)
	for id in list:
		list[id]["riders"] = []
	return {"next": _next, "list": list}

func join(peer: int) -> void:
	if peer != multiplayer.get_unique_id():
		cl_boats.rpc_id(peer, boats)

func share() -> void:
	_all("cl_boats", [boats])

@rpc("authority", "call_remote", "reliable")
func cl_boats(list: Dictionary) -> void:
	if not multiplayer.is_server():
		boats = list.duplicate(true)
	_apply_rides()

@rpc("authority", "call_remote", "reliable")
func cl_pos(list: Array) -> void:
	for e in list:
		if boats.has(e[0]):
			boats[e[0]]["x"] = e[1]
			boats[e[0]]["z"] = e[2]
			boats[e[0]]["yaw"] = e[3]

## Id del barco en el que va ese jugador (0 = ninguno).
func boat_of(peer: int) -> int:
	for id in boats:
		if peer in boats[id]["riders"]:
			return id
	return 0

func nearest(at: Vector2, r: float) -> int:
	var best := 0
	for id in boats:
		var d := at.distance_to(Vector2(boats[id]["x"], boats[id]["z"]))
		if d <= r:
			r = d
			best = id
	return best

# ------------------------------------------------------------------ peticiones
## Botar el barco que se lleva en la mano en el agua de delante.
@rpc("any_peer", "call_remote", "reliable")
func srv_launch() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := player_of(world, id)
	if p == null or p.hp <= 0.0 or boat_of(id) != 0:
		return
	var kind := Inv.selected(world.inv.get(id, {}))
	if not is_boat(kind):
		return
	var at := Vector2(p.px, p.pz)
	var spot: Variant = null
	for d in [1.6, 2.2, 2.8]:
		for i in 9:
			var a: float = p.facing + (i + 1) / 2 * 0.5 * (1 if i % 2 == 1 else -1)
			var q: Vector2 = at + Vector2(sin(a), cos(a)) * d
			if world.wg.liquid(q.x, q.y) and nearest(q, 1.2) == 0:
				spot = q
				break
		if spot != null:
			break
	if spot == null:
		msg(id, "Ponte mirando al agua para botar el barco.")
		return
	world.take(id, {kind: 1})
	var cargo: Array = []
	cargo.resize(int(cfg(kind)["carga"]))
	boats[_next] = {"k": kind, "x": spot.x, "z": spot.y, "yaw": p.facing, "cargo": cargo, "anchored": true, "riders": []}
	_next += 1
	share()
	msg(id, "Has botado: %s." % Economy.name_of(kind).to_lower())

@rpc("any_peer", "call_remote", "reliable")
func srv_board(bid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := player_of(world, id)
	if p == null or p.hp <= 0.0 or not boats.has(bid) or boat_of(id) != 0 or world.mounts.horse_of(id) != 0:
		return
	var b: Dictionary = boats[bid]
	if Vector2(p.px, p.pz).distance_to(Vector2(b["x"], b["z"])) > BOARD_M + 0.6:
		msg(id, "Demasiado lejos.")
		return
	if b["riders"].size() >= int(cfg(b["k"])["plazas"]):
		msg(id, "No cabe nadie más.")
		return
	if b["k"] == "balsa" and world.sky.state(b["x"], b["z"]) == "tormenta":
		msg(id, "Con esta tormenta la balsa no se tiene.")
		return
	if not world.wg.liquid(b["x"], b["z"]):
		msg(id, "El barco está atrapado en el hielo.")
		return
	world.diving.stop(id)
	b["riders"].append(id)
	_synced.erase(id)
	share()
	world._to(id, "cl_travel", [b["x"], b["z"]])

@rpc("any_peer", "call_remote", "reliable")
func srv_leave() -> void:
	if not world.guard.admit(false):
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var bid := boat_of(id)
	if bid == 0:
		return
	var b: Dictionary = boats[bid]
	var at := Vector2(b["x"], b["z"])
	var spot: Variant = safe_spot(world, at, 0.0, 2.8, 2)
	if spot == null:
		msg(id, "No hay por dónde bajar.")
		return
	_drop_rider(bid, id)
	# junto a tierra queda amarrado; en agua abierta, a la deriva (salvo con el ancla echada)
	if b["riders"].is_empty() and not world.wg.liquid(spot.x, spot.y):
		b["anchored"] = true
	share()
	world._to(id, "cl_travel", [spot.x, spot.y])

func _drop_rider(bid: int, id: int) -> void:
	boats[bid]["riders"].erase(id)
	_synced.erase(id)

## Sale sin más (muerte o desconexión).
func leave(id: int) -> void:
	var bid := boat_of(id)
	if bid != 0:
		_drop_rider(bid, id)
		share()

@rpc("any_peer", "call_remote", "reliable")
func srv_anchor(bid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server() or not boats.has(bid):
		return
	var id := world._sender()
	if not _near(id, bid):
		return
	boats[bid]["anchored"] = not boats[bid]["anchored"]
	share()
	msg(id, "Ancla echada." if boats[bid]["anchored"] else "Ancla levada.")

func _near(id: int, bid: int) -> bool:
	var p := player_of(world, id)
	return p != null and p.hp > 0.0 and (id in boats[bid]["riders"] or Vector2(p.px, p.pz).distance_to(Vector2(boats[bid]["x"], boats[bid]["z"])) <= BOARD_M + 0.6)

## Vuelve a ser un objeto: solo vacío y sin nadie encima.
@rpc("any_peer", "call_remote", "reliable")
func srv_pickup(bid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server() or not boats.has(bid):
		return
	var id := world._sender()
	if not _near(id, bid):
		return
	var b: Dictionary = boats[bid]
	if not b["riders"].is_empty():
		msg(id, "Hay alguien a bordo.")
		return
	if b["cargo"].any(func(s): return s != null):
		msg(id, "Vacía la carga antes de recogerlo.")
		return
	boats.erase(bid)
	share()
	world.give(id, b["k"], 1)

## Mueve un montón entre la mochila y una carga. store: hueco `i` del inventario; si no, de la carga.
## Solo se quita del origen lo que ha entrado en el destino.
static func transfer(w: World, id: int, cargo: Array, store: bool, i: int) -> bool:
	var inv := Inv.norm(w.inv.get_or_add(id, {}))
	var src: Array = inv["s"] if store else cargo
	if i < 0 or i >= src.size() or src[i] == null:
		return false
	var sl: Dictionary = src[i]
	var n := int(sl["n"])
	var left := Slots.insert(cargo, 0, cargo.size(), sl) if store else Inv.add(inv, sl["id"], n, int(sl.get("d", -1)))
	if left >= n:
		return false
	if left <= 0:
		src[i] = null
	else:
		sl["n"] = left
	w.send_inv(id)
	return true

@rpc("any_peer", "call_remote", "reliable")
func srv_cargo(bid: int, store: bool, i: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server() or not boats.has(bid):
		return
	var id := world._sender()
	if not _near(id, bid):
		return
	if transfer(world, id, boats[bid]["cargo"], store, i):
		share()
	else:
		msg(id, "No cabe." )

# ------------------------------------------------------------------ servidor
func tick(dt: float) -> void:
	var changed := false
	for bid in boats.keys():
		var b: Dictionary = boats[bid]
		for id in b["riders"].duplicate():
			var p := player_of(world, id)
			if p == null or p.hp <= 0.0:
				_drop_rider(bid, id)
				changed = true
		if b["riders"].is_empty():
			if not b["anchored"]:
				var d := world.sky.wind_dir(b["x"], b["z"]) * float(Economy.data["barcos_ajustes"]["deriva_ms"]) * dt
				if world.wg.liquid(b["x"] + d.x * 6.0, b["z"] + d.y * 6.0):
					b["x"] += d.x
					b["z"] += d.y
					_dirty_pos = true
			continue
		var pilot := player_of(world, b["riders"][0])
		# viajando con rumbo lo mueve world.voyage, no el timonel
		var at := Vector2(b["x"], b["z"]) if world.voyage.sails(bid) else Vector2(pilot.px, pilot.pz)
		var was := Vector2(b["x"], b["z"])
		if world.voyage.sails(bid):
			pass
		elif not _synced.has(pilot.peer_id):
			if at.distance_to(was) < 2.0:
				_synced[pilot.peer_id] = true
		elif at.distance_to(was) < 4.0 and world.wg.liquid(at.x, at.y) and at != was:
			b["x"] = at.x
			b["z"] = at.y
			b["yaw"] = pilot.facing
			b["anchored"] = false
			_dirty_pos = true
		if b["k"] == "balsa" and world.sky.state(b["x"], b["z"]) == "tormenta":
			_storm[bid] = float(_storm.get(bid, 0.0)) + dt
			if _storm[bid] >= float(Economy.data["barcos_ajustes"]["vuelco_s"]):
				_storm.erase(bid)
				for id in b["riders"].duplicate():
					_drop_rider(bid, id)
					msg(id, "¡La tormenta ha volcado la balsa! La carga sigue atada.")
				b["anchored"] = false
				changed = true
		else:
			_storm.erase(bid)
	if changed:
		share()
	_net_t += dt
	if _net_t >= NET_S and _dirty_pos:
		_net_t = 0.0
		_dirty_pos = false
		if world._has_remote():
			var list: Array = []
			for bid in boats:
				list.append([bid, boats[bid]["x"], boats[bid]["z"], boats[bid]["yaw"]])
			cl_pos.rpc(list)

# ------------------------------------------------------------------ cada equipo
func speed_of(kind: String, at: Vector2, dir: Vector2) -> float:
	var c: Dictionary = cfg(kind)
	var v := float(c["vel"])
	if not c.get("vela", false) or dir == Vector2.ZERO:
		return v
	var align := (dir.normalized().dot(world.sky.wind_dir(at.x, at.y)) + 1.0) / 2.0
	var force := clampf(float(world.sky.wind(at.x, at.y)) / 2.0, 0.0, 1.0)
	return maxf(1.2, v * (0.25 + 0.75 * align * (0.4 + 0.6 * force)))

func ride_step(p: Player, delta: float) -> void:
	var bid := boat_of(p.peer_id)
	if bid == 0:
		p.ride = {}
		return
	var b: Dictionary = boats[bid]
	var seat: int = b["riders"].find(p.peer_id)
	if seat == 0 and not world.voyage.sails(bid):
		var dir := p._read_dir(world.cam_yaw) if p.input_enabled else Vector2.ZERO
		var wg := world.wg
		ride_move(p, delta, speed_of(b["k"], Vector2(p.px, p.pz), dir), func(x, z): return not wg.liquid(x, z))
		return
	# pasajero: va donde va el barco
	ride_move(p, delta, 0.0, Callable())
	var off := Vector2(sin(b["yaw"]), cos(b["yaw"])) * -0.6 * seat
	p.st.x = b["x"] + off.x
	p.st.z = b["z"] + off.y
	p.st.y = world.wg.ground_h(b["x"], b["z"])
	p.px = p.st.x
	p.pz = p.st.z
	p.py = p.st.y

func _apply_rides() -> void:
	for p in players_of(world):
		var bid := boat_of(p.peer_id)
		if bid != 0:
			p.ride = {"type": "boat", "by": self, "h": float(cfg(boats[bid]["k"])["alto"])}
		elif p.ride.get("type", "") == "boat":
			p.ride = {}

func _process(_delta: float) -> void:
	if world == null or not world.started:
		return
	_apply_rides()
	for bid in _nodes.keys():
		if not boats.has(bid):
			_nodes[bid].queue_free()
			_nodes.erase(bid)
	for bid in boats:
		var b: Dictionary = boats[bid]
		if not _nodes.has(bid):
			_nodes[bid] = _make_node(b["k"])
			world.add_child(_nodes[bid])
		var at := Vector2(b["x"], b["z"])
		var yaw: float = b["yaw"]
		var riders: Array = b["riders"]
		if not riders.is_empty():
			var pilot := player_of(world, riders[0])
			if pilot != null and pilot.is_local():
				at = Vector2(pilot.dx, pilot.dz)
				yaw = pilot.facing
		var n: Node3D = _nodes[bid]
		n.position = Vector3(at.x - world.origin_x, 0.12, at.y - world.origin_z)
		n.rotation.y = yaw

## Casco visto desde arriba (y la vela), dibujado en código.
static func _make_node(kind: String) -> Node3D:
	var size: Array = cfg(kind)["tam"]
	var w := int(float(size[0]) * 16.0)
	var h := int(float(size[1]) * 16.0)
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var wood := Color("8a5a30")
	var light := Color("b98a52")
	for y in h:
		var k := absf((y + 0.5) / h * 2.0 - 1.0)
		var half := w / 2.0 if kind == "balsa" else w / 2.0 * sqrt(maxf(0.0, 1.0 - k * k * k * k))
		for x in w:
			var dx := absf(x + 0.5 - w / 2.0)
			if dx > half:
				continue
			var c := light if (x / 4) % 2 == 0 else light.darkened(0.12)
			if dx > half - 2.0 or y < 2 or y > h - 3:
				c = wood.darkened(0.2)
			img.set_pixel(x, y, c)
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(size[0], size[1])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material = mat
	mesh.mesh = q
	root.add_child(mesh)
	if cfg(kind).get("vela", false):
		var sail := Image.create_empty(32, 48, false, Image.FORMAT_RGBA8)
		sail.fill_rect(Rect2i(15, 0, 2, 48), wood)
		for y in range(4, 36):
			sail.fill_rect(Rect2i(17, y, (y - 2) / 3 + 3, 1), Color("eee6d0"))
		var s := Sprite3D.new()
		s.texture = ImageTexture.create_from_image(sail)
		s.pixel_size = 0.07
		s.offset = Vector2(0, 24)
		s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.position = Vector3(0, 0, 0.6)
		root.add_child(s)
	return root

## F / X del jugador local. true = atendida.
func act(p: Player, item: String) -> bool:
	if boat_of(p.peer_id) != 0:
		ask("srv_leave")
		return true
	if is_boat(item):
		ask("srv_launch")
		return true
	var bid := nearest(Vector2(p.px, p.pz), BOARD_M)
	if bid != 0 and p.ride.is_empty():
		ask("srv_board", [bid])
		return true
	return false

func prompt(p: Player, item: String) -> String:
	var f := InputHints.tag("F", "X")
	var u := InputHints.tag("U", "Cruceta")
	var bid := boat_of(p.peer_id)
	if bid != 0:
		return "%s bajar · %s carga y ancla" % [f, u]
	if is_boat(item):
		return "%s botar (mirando al agua)" % f
	bid = nearest(Vector2(p.px, p.pz), BOARD_M)
	if bid != 0 and p.ride.is_empty():
		return "%s subir a %s · %s carga" % [f, Economy.name_of(boats[bid]["k"]).to_lower(), u]
	return ""

# ------------------------------------------------------------------ panel de carga
func open_panel(title: String, cargo: Callable, send: Callable, extra: Array) -> void:
	if panel == null:
		panel = CargoPanel.new()
		add_child(panel)
	panel.open(world, title, cargo, send, extra)

func panel_open() -> bool:
	return panel != null and panel.is_open()

func open_cargo(p: Player) -> bool:
	var bid := boat_of(p.peer_id)
	if bid == 0:
		bid = nearest(Vector2(p.px, p.pz), BOARD_M)
	if bid == 0:
		return false
	open_panel("Carga: " + Economy.name_of(boats[bid]["k"]),
		func(): return boats[bid]["cargo"] if boats.has(bid) else null,
		func(store, i): ask("srv_cargo", [bid, store, i]),
		[["Marcar rumbo y acelerar (Y)", func():
			panel.close()
			world.voyage.panel.open()],
		["Echar o levar ancla", func(): ask("srv_anchor", [bid])], ["Recoger el barco", func(): ask("srv_pickup", [bid])]])
	return true

## Dos listas de montones: pulsar pasa el montón al otro lado. Lo usan barcos y alforjas.
class CargoPanel extends CanvasLayer:
	var world: World
	var cargo: Callable       # -> Array de huecos, o null si ya no existe
	var send: Callable        # (store: bool, hueco)
	var box: PanelContainer
	var _cols: Array = []
	var _seen := ""

	func open(w: World, title: String, p_cargo: Callable, p_send: Callable, extra: Array) -> void:
		close()
		world = w
		cargo = p_cargo
		send = p_send
		layer = 20
		box = PanelContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		add_child(box)
		var v := VBoxContainer.new()
		box.add_child(v)
		var head := Label.new()
		head.text = title
		v.add_child(head)
		var h := HBoxContainer.new()
		v.add_child(h)
		_cols = []
		for name in ["Mochila", "Carga"]:
			var sc := ScrollContainer.new()
			sc.custom_minimum_size = Vector2(230, 260)
			h.add_child(sc)
			var col := VBoxContainer.new()
			col.set_meta("title", name)
			sc.add_child(col)
			_cols.append(col)
		for e in extra + [["Cerrar", close]]:
			var b := Button.new()
			b.text = e[0]
			b.pressed.connect(e[1])
			v.add_child(b)
		_seen = ""
		_fill()

	func is_open() -> bool:
		return box != null

	func close() -> void:
		if box == null:
			return
		box.queue_free()
		box = null

	func _fill() -> void:
		var c: Variant = cargo.call()
		if c == null:
			close()
			return
		var lists: Array = [world.my_inv.get("s", []), c]
		var now := str(lists)
		if now == _seen:
			return
		_seen = now
		for k in 2:
			var col: VBoxContainer = _cols[k]
			for n in col.get_children():
				n.queue_free()
			var head := Label.new()
			head.text = "%s (%d/%d)" % [col.get_meta("title"), Slots.used(lists[k]), lists[k].size()]
			col.add_child(head)
			var first: Button = null
			for i in lists[k].size():
				var sl: Variant = lists[k][i]
				if sl == null:
					continue
				var b := Button.new()
				b.text = "%s ×%d" % [Economy.name_of(sl["id"]), int(sl["n"])]
				b.pressed.connect(func(): send.call(k == 0, i))
				col.add_child(b)
				if first == null:
					first = b
			if first != null and box.get_viewport().gui_get_focus_owner() == null:
				first.grab_focus.call_deferred()

	func _process(_delta: float) -> void:
		if box != null:
			_fill()

	func _input(ev: InputEvent) -> void:
		if box != null and (ev.is_action_pressed("cancelar") or ev.is_action_pressed("inventario")):
			close()
			get_viewport().set_input_as_handled()
