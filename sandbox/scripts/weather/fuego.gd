# © 2026 Byleem Codex.
class_name Fuego
extends Node3D
## Rayos y fuego (hijo de World como «Fire»; decide el servidor). En tormenta cae un rayo cerca de los
## jugadores; la paja y la madera pueden arder, el fuego se propaga y lo que se quema se quita del mundo.

signal lightning(pos: Vector2)
signal fire_changed

const ROD := "pararrayos"
## Muebles de madera que arden. El cofre no: no se pierden objetos guardados (supuesto).
const WOOD_BLD := ["mesa_trabajo", "telar", "cama"]
const METAL := ["_hierro", "_bronce"]

static var data: Dictionary:
	get:
		return Weather.data["fuego"]

var world: World
var fires: Dictionary = {}       # Vector2i -> {left, next, g} (en los clientes, true)
var rng := RandomNumberGenerator.new()
var strike_in := -1.0            # s hasta el próximo rayo
var warned: Array = []           # servidor: rayos sobre una persona, con aviso: {peer, pos, t}
var _groups: Dictionary = {}     # id -> {casilla: true}: casillas que ha tocado cada incendio
var _next_g := 1
var _nodes: Dictionary = {}      # casilla -> Sprite3D
var _bolts: Array = []           # [nodo, s que le quedan]
var _flash: ColorRect
var _anim := 0.0
static var _flames: Array = []

func _ready() -> void:
	rng.randomize()

func clear() -> void:
	fires = {}
	_groups = {}
	warned = []
	strike_in = -1.0
	for n in _nodes.values():
		n.queue_free()
	_nodes = {}

func burning(tile: Vector2i) -> bool:
	return fires.has(tile)

## Al entrar: lo que esté ardiendo.
func join(id: int) -> void:
	if id != multiplayer.get_unique_id() and not fires.is_empty():
		cl_fires.rpc_id(id, fires.keys())

# ------------------------------------------------------------------ qué arde
static func _wood_block(b: Dictionary) -> bool:
	# el tejado de adobe es de paja; el adobe de muros y suelos es tierra
	return b.get("m", "") == "madera" or (b.get("m", "") == "adobe" and b.get("p", "") in Building.ROOFS)

func _blocks(t: Vector2i) -> Array:
	var res: Array = []
	var d: Variant = world.building._blk(t)
	if d == null or d.is_empty():
		return res
	for h in range(Building.FLOOR_H, Building.MAX_H + 1):
		var k := Vector3i(t.x, h, t.y)
		if d.has(k) and _wood_block(d[k]):
			res.append(k)
	return res

func flammable(t: Vector2i) -> bool:
	if protected(t):
		return false
	return not _blocks(t).is_empty() or world.get_bld(t).get("type", "") in WOOD_BLD \
		or world.prop_present(t).get("kind", "") == "tree"

func _online() -> Array:
	var res: Array = []
	if world.players_root != null:
		for p in world.players_root.get_children():
			res.append(world.names.get(p.peer_id, ""))
	return res

## Las casas (hogar y cama) y muebles de quien no está conectado no arden.
func protected(t: Vector2i) -> bool:
	var online := _online()
	var owner := String(world.get_bld(t).get("owner_name", ""))
	if owner != "" and not owner in online:
		return true
	var spots: Array = []
	for n in world.building.homes:
		if not n in online:
			var k: Vector3i = world.building.homes[n]
			spots.append(Vector2i(k.x, k.z))
	for n in world.rest.beds:
		if not n in online:
			spots.append(world.rest.beds[n])
	for s in spots:
		var room := world.building.room_at(s)
		if room.is_empty():        # casa abierta: se protege su entorno
			if maxi(absi(t.x - s.x), absi(t.y - s.y)) <= 3:
				return true
			continue
		for c in room:
			if maxi(absi(t.x - c.x), absi(t.y - c.y)) <= 1:
				return true
	return false

func _raining(t: Vector2i) -> bool:
	return world.sky.state(t.x + 0.5, t.y + 0.5) in ["lluvia", "tormenta"]

# ------------------------------------------------------------------ servidor
## Prende una casilla. `g` = incendio del que viene (0 = uno nuevo).
func ignite(t: Vector2i, g: int = 0) -> bool:
	if not multiplayer.is_server() or world.difficulty == "tranquila" or fires.has(t) or not flammable(t):
		return false
	if g == 0:
		g = _next_g
		_next_g += 1
		_groups[g] = {}
	var seen: Dictionary = _groups[g]
	if not seen.has(t) and seen.size() >= int(data["tope"]):
		return false
	seen[t] = true
	fires[t] = {"left": float(data["arde_s"]), "next": float(data["propaga_s"]), "g": g}
	_publish()
	return true

func extinguish(t: Vector2i) -> bool:
	if not fires.has(t):
		return false
	fires.erase(t)
	_publish()
	return true

## Lo quemado desaparece del mundo (y así se guarda). La piedra y el ladrillo se quedan.
func _consume(t: Vector2i) -> void:
	for k in _blocks(t):
		world._bc_blk(k, {})
	if world.get_bld(t).get("type", "") in WOOD_BLD:
		world._d(world.chunk_of(t))["bld"].erase(t)
		world._bc("cl_bld", [t.x, t.y, {}])
	if world.prop_present(t).get("kind", "") == "tree":
		var d: Dictionary = world._d(world.chunk_of(t), true)
		d["rm"][t] = world.game_time
		d["hits"].erase(t)
		world._bc("cl_hit", [t.x, t.y, ToolTiers.HP, true])

func _step_fires(dt: float) -> void:
	var changed := false
	for t in fires.keys():
		var f: Dictionary = fires[t]
		f["next"] -= dt
		f["left"] -= dt
		var out := false
		if f["next"] <= 0.001:
			f["next"] += float(data["propaga_s"])
			var p := float(data["propaga_p"])
			if world.sky.drought(t.x + 0.5, t.y + 0.5):
				p = minf(1.0, p * float(data["sequia_mas"]))
			for u in Building.DIR4:
				var n: Vector2i = t + u
				var q := p * (1.0 - float(data["lluvia_menos"])) if _raining(n) else p
				if rng.randf() < q:
					ignite(n, f["g"])
			out = _raining(t) and rng.randf() < float(data["lluvia_apaga_p"])
		if f["left"] <= 0.001:
			_consume(t)
			fires.erase(t)
			changed = true
		elif out:
			fires.erase(t)
			changed = true
	if changed:
		_publish()
	var alive := {}
	for t in fires:
		alive[fires[t]["g"]] = true
	for g in _groups.keys():
		if not alive.has(g):
			_groups.erase(g)

func _publish() -> void:
	fire_changed.emit()
	if world._has_remote():
		cl_fires.rpc(fires.keys())

@rpc("authority", "call_remote", "reliable")
func cl_fires(tiles: Array) -> void:
	fires = {}
	for t in tiles:
		fires[t] = true
	fire_changed.emit()

# ------------------------------------------------------------------ rayos
## Casilla del pararrayos que cubre ese punto, o null.
func rod_near(pos: Vector2) -> Variant:
	var best: Variant = null
	var bd := float(data["pararrayos_m"])
	for e in world.all_buildings():
		if e[1]["type"] == ROD:
			var d: float = Vector2(e[0].x + 0.5, e[0].y + 0.5).distance_to(pos)
			if d <= bd:
				bd = d
				best = e[0]
	return best

## Cae un rayo en ese punto (el pararrayos lo desvía).
func strike(pos: Vector2) -> void:
	if not world.sky.outdoors(pos.x, pos.y):
		return
	var rod: Variant = rod_near(pos)
	if rod != null:
		pos = Vector2(rod.x + 0.5, rod.y + 0.5)
	cl_lightning(pos)
	if world._has_remote():
		cl_lightning.rpc(pos)
	if rod != null:
		return
	if world.difficulty != "tranquila" and world.players_root != null:
		for p in world.players_root.get_children():
			if p.hp > 0.0 and Vector2(p.px, p.pz).distance_to(pos) <= float(data["alcance_dano_m"]):
				var dmg := float(data["dano"])
				if p.peer_id == multiplayer.get_unique_id():
					p.net_damage(dmg, p.px, p.pz)
				else:
					world.guard.damage(p.peer_id, dmg)
					p.net_damage.rpc_id(p.peer_id, dmg, p.px, p.pz)
	var t := Vector2i(floori(pos.x), floori(pos.y))
	if rng.randf() < float(data["incendio_p"]):
		ignite(t)

## Lo más alto alrededor: árboles, muros, tejados y torres.
func highest_near(c: Vector2) -> Vector2:
	var r := int(data["radio_rayo_m"])
	var base := Vector2i(floori(c.x), floori(c.y))
	var found: Array = []      # [altura, punto]
	var top := -INF
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dz * dz > r * r:
				continue
			var t := base + Vector2i(dx, dz)
			var h := 0.0
			var pr := world.prop_present(t)
			if pr.get("kind", "") == "tree":
				var sz: Array = world.pack.sprites.get(pr["id"], {}).get("size_m", [])
				h = float(sz[2]) if sz.size() >= 3 else 3.0
			var d: Variant = world.building._blk(t)
			if d != null and not d.is_empty():
				for y in range(Building.MAX_H, -1, -1):
					if d.has(Vector3i(t.x, y, t.y)):
						h = maxf(h, y + 1.0)
						break
			if h <= 0.0:
				continue
			h += world.wg.ground_h(t.x + 0.5, t.y + 0.5)
			top = maxf(top, h)
			found.append([h, Vector2(t.x + 0.5, t.y + 0.5)])
	var best := found.filter(func(e): return e[0] >= top - 1.0)
	if best.is_empty():
		return c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, r)
	return best[rng.randi_range(0, best.size() - 1)][1]

func _has_metal(id: int) -> bool:
	var inv: Dictionary = world.inv.get(id, {})
	var items: Array = [Inv.selected(inv)]
	for sl in inv.get("arm", []):
		if sl != null:
			items.append(sl["id"])
	for i in items:
		if METAL.any(func(s): return String(i).ends_with(s)):
			return true
	return false

## Persona con metal, sin techo y sin nada alto a 3 m.
func exposed(p: Player) -> bool:
	if not _has_metal(p.peer_id):
		return false
	var base := Vector2i(floori(p.px), floori(p.pz))
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var t := base + Vector2i(dx, dz)
			if world.building.column_used(t) or world.prop_present(t).get("kind", "") == "tree":
				return false
	return true

## Elige dónde cae el próximo rayo para un jugador.
func storm_strike(p: Player) -> void:
	var at := Vector2(p.px, p.pz)
	if exposed(p) and rng.randf() < float(data["metal_p"]):
		warned.append({"peer": p.peer_id, "pos": at, "t": float(data["aviso_s"])})
		world._to(p.peer_id, "cl_msg", ["¡Se te eriza el pelo! El metal atrae el rayo: muévete."])
	else:
		strike(highest_near(at))

func _step_storm(dt: float) -> void:
	for w in warned.duplicate():
		w["t"] -= dt
		if w["t"] <= 0.0:
			warned.erase(w)
			strike(w["pos"])
	var under: Array = []
	if world.players_root != null:
		for p in world.players_root.get_children():
			if p.hp > 0.0 and world.sky.state(p.px, p.pz) == "tormenta":
				under.append(p)
	if under.is_empty():
		strike_in = -1.0
		return
	if strike_in < 0.0:
		strike_in = rng.randf_range(float(data["rayo_min_s"]), float(data["rayo_max_s"]))
	strike_in -= dt
	if strike_in <= 0.0:
		strike_in = -1.0
		storm_strike(under[rng.randi_range(0, under.size() - 1)])

## Lo llama World en el servidor.
func tick(dt: float) -> void:
	_step_storm(dt)
	if not fires.is_empty() and fires.values()[0] is Dictionary:      # una copia de cliente no se avanza
		_step_fires(dt)

# ------------------------------------------------------------------ apagar (cliente)
## Con agua o pala en la mano, la acción o el clic apagan la casilla que arde más cerca.
func _unhandled_input(ev: InputEvent) -> void:
	if world == null or not world.started or fires.is_empty() or world.players_root == null:
		return
	var click: bool = ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
	if not click and not ev.is_action_pressed("accion"):
		return
	var held := Inv.selected(world.my_inv)
	if not held in ["cubo", "cubo_agua"] and Economy.tool_of(held).get("tipo", "") != "pala":
		return
	var p: Node = world.players_root.get_node_or_null(str(multiplayer.get_unique_id()))
	if p == null:
		return
	var best: Variant = null
	var bd := float(data["apagar_m"])
	for t in fires:
		var d := Vector2(t.x + 0.5, t.y + 0.5).distance_to(Vector2(p.px, p.pz))
		if d <= bd:
			bd = d
			best = t
	if best != null:
		world.eco.ask("srv_douse", [best.x, best.y])
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ dibujo
@rpc("authority", "call_remote", "reliable")
func cl_lightning(pos: Vector2) -> void:
	if not world.sky.outdoors(world.focus_x, world.focus_z):      # bajo tierra no se ve ni se oye
		return
	lightning.emit(pos)
	if DisplayServer.get_name() == "headless" or world.wg == null:
		return
	_draw_bolt(pos)

func _draw_bolt(pos: Vector2) -> void:
	var img := Image.create(24, 160, false, Image.FORMAT_RGBA8)
	var x := 12
	for y in 160:
		if y % 10 == 0:
			x = clampi(x + randi_range(-6, 6), 3, 20)
		img.fill_rect(Rect2i(x - 2, y, 5, 1), Color("9ac8ff"))
		img.fill_rect(Rect2i(x - 1, y, 3, 1), Color.WHITE)
	var s := _sprite(ImageTexture.create_from_image(img), 1.0 / 16.0)
	s.position = Vector3(pos.x - world.origin_x, world.wg.ground_h(pos.x, pos.y) + 5.0, pos.y - world.origin_z)
	_bolts.append([s, 0.3])
	if _flash == null:
		var layer := CanvasLayer.new()
		add_child(layer)
		_flash = ColorRect.new()
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_flash)
	_flash.color = Color(0.9, 0.95, 1.0, Settings.flash_alpha(0.45))

func _sprite(tex: Texture2D, pixel: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = pixel
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	add_child(s)
	Lights.above_night(s)
	return s

static func _flame_frames() -> Array:
	if _flames.is_empty():
		for k in 3:
			var img := Image.create(20, 28, false, Image.FORMAT_RGBA8)
			for layer in [[Color("c8321e"), 1.0], [Color("f08020"), 0.68], [Color("ffe060"), 0.38]]:
				for x in 20:
					var edge: float = 1.0 - absf(x - 9.5) / 10.0
					var h := int(26.0 * edge * layer[1] * (0.75 + 0.25 * sin(x * 1.9 + k * 2.1)))
					if h > 0:
						img.fill_rect(Rect2i(x, 28 - h, 1, h), layer[0])
			_flames.append(ImageTexture.create_from_image(img))
	return _flames

func _flame_h(t: Vector2i) -> float:
	var list := _blocks(t)
	if not list.is_empty():
		return maxi(list[-1].y, 0) + 0.7
	return 1.4 if world.prop_present(t).get("kind", "") == "tree" else 0.6

func _process(delta: float) -> void:
	if world == null or not world.started or world.wg == null or DisplayServer.get_name() == "headless":
		return
	_anim += delta
	for t in _nodes.keys():
		if not fires.has(t):
			_nodes[t].queue_free()
			_nodes.erase(t)
	var frames := _flame_frames()
	for t in fires:
		if not _nodes.has(t):
			_nodes[t] = _sprite(frames[0], 1.0 / 20.0)
		var s: Sprite3D = _nodes[t]
		s.texture = frames[(int(_anim * 9.0) + absi(t.x + t.y)) % frames.size()]
		s.position = Vector3(t.x + 0.5 - world.origin_x, world.wg.ground_h(t.x + 0.5, t.y + 0.5) + _flame_h(t), t.y + 0.5 - world.origin_z)
	for b in _bolts.duplicate():
		b[1] -= delta
		if b[1] <= 0.0:
			b[0].queue_free()
			_bolts.erase(b)
	if _flash != null:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 2.0)

## Poste de hierro (no viene en el pack).
static func rod_info() -> Dictionary:
	var img := Image.create(16, 80, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(6, 8, 4, 68), Color("2a2c32"))
	img.fill_rect(Rect2i(7, 9, 2, 66), Color("9aa2ae"))
	img.fill_rect(Rect2i(7, 1, 2, 8), Color("e4eaf4"))
	img.fill_rect(Rect2i(4, 14, 8, 2), Color("c0c4cc"))
	img.fill_rect(Rect2i(3, 74, 10, 5), Color("4a4c54"))
	return {"id": "eco_pararrayos", "tex": ImageTexture.create_from_image(img), "frame_w": 16, "frame_h": 80, "anchor_px": [8, 77], "scale": 1.0,
		"views": 1, "anims": {"idle": {"row": 0, "frames": 1, "fps": 1}}, "size_m": [0.4, 0.4, 2.4], "category": "eco/estacion", "tags": []}
