# © 2026 Byleem Codex.
class_name Proyecto
extends Node
## world.project: el Gran Faro (hijo de World, autoridad del anfitrión). Se funda sobre una torre de piedra (que
## conserva su campana) y sube por fases: materiales entregados, trabajo de tu gente y apoyo de otros. Lo entregado
## queda anotado aquí: nunca se cobra de más. Al encenderlo hay fiesta y créditos, y su cima amarra dirigibles.
## Números en data/proyecto.json. Las piezas de jefe se comprueban como objetos del inventario.

signal changed                    # en todos los equipos
signal party                      # en todos los equipos, una sola vez: se ha encendido

const PX_M := 16                  # píxeles de arte por metro
const PARTY_S := 40.0

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/proyecto.json"))

var world: World
var frozen := false               # pruebas: se avanza a mano con step()
## {} o {pos: Vector3i (base de la torre), founder, phase, given: {objeto: n}, work: float, donors: {nombre: n}, lit}
var state: Dictionary = {}
var _t := 0.0
var _dirty := false
var _sprite: Sprite3D
var _drawn := -1
var _party_t := 0.0
var _spark_t := 0.0

func clear() -> void:
	state = {}
	_dirty = false
	_party_t = 0.0
	_drawn = -1
	if _sprite != null:
		_sprite.queue_free()
		_sprite = null

func save_data() -> Dictionary:
	return state.duplicate(true)

func load_state(d: Dictionary) -> void:
	clear()
	state = d.duplicate(true)

# ------------------------------------------------------------------ consulta
func founded() -> bool:
	return not state.is_empty()

func lit() -> bool:
	return bool(state.get("lit", false))

## Fase en obra (0..n-1); n = encendido.
func phase() -> int:
	return int(state.get("phase", 0))

static func phases() -> Array:
	return data["fases"]

func current() -> Dictionary:
	return {} if not founded() or lit() else phases()[phase()]

func need(item: String) -> int:
	return int(current().get("materiales", {}).get(item, 0))

func given(item: String) -> int:
	return int(state.get("given", {}).get(item, 0))

func center() -> Vector2:
	var k: Vector3i = state.get("pos", Vector3i.ZERO)
	return Vector2(k.x + 0.5, k.z + 0.5)

## La columna de la torre que sostiene el faro.
func occupies(t: Vector2i) -> bool:
	return founded() and state["pos"].x == t.x and state["pos"].z == t.y

func protects(k: Vector3i) -> bool:
	return occupies(Vector2i(k.x, k.z))

## Base de la torre de piedra más cercana a `pos` dentro del alcance, o null.
func tower_near(pos: Vector2) -> Variant:
	var best: Variant = null
	var bd := float(data["alcance_m"])
	var r := ceili(bd)
	var base := Vector2i(floori(pos.x), floori(pos.y))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := Vector3i(base.x + dx, 0, base.y + dz)
			var d := pos.distance_to(Vector2(k.x + 0.5, k.z + 0.5))
			if d <= bd and world.building.get_block(k).get("d", "") == "torre_piedra":
				bd = d
				best = k
	return best

## Desde `pos` se puede tratar con el faro: el fundado o, si no hay, una torre donde fundarlo.
func spot(pos: Vector2) -> Variant:
	if not founded():
		return tower_near(pos)
	return state["pos"] if pos.distance_to(center()) <= float(data["alcance_m"]) else null

func prompt(p: Player) -> String:
	if lit() or spot(Vector2(p.px, p.pz)) == null:
		return ""
	return "%s %s" % [InputHints.tag("U", "↑"), "Gran Faro" if founded() else "Empezar el Gran Faro"]

## Quién apoya la obra: pueblos aliados, facciones que te aprecian y otros jugadores que han traído material.
func supporters() -> Array:
	var res: Array = []
	var people: Array = world.names.values()
	for n in state.get("donors", {}):
		if not n in people:
			people.append(n)
	for vid in world.villages.states:
		for n in people:
			if world.villages.allies(n, vid):
				res.append("pueblo %s" % world.villages.states[vid]["name"])
				break
	for f in Factions.data["facciones"]:
		for n in people:
			if world.factions.attitude(f, n) >= int(data["apoyo_actitud"]):
				res.append(Factions.title(f))
				break
	for n in state.get("donors", {}):
		if n != state.get("founder", ""):
			res.append(n)
	return res

## Tu gente que está trabajando cerca de la obra.
func workers() -> Array:
	var c: Dictionary = data["gente"]
	return world.npcs.list.values().filter(func(n): return not n.ficha.get("vecino", false) and n.actividad == "trabajar" \
		and not n.state in ["caido", "herido", "dormir"] and n.combat_pos().distance_to(center()) <= float(c["radio_m"]))

## Lo que ve el panel (vale también en el cliente).
func summary() -> Dictionary:
	return state.get("view", {"apoyos": [], "gente": 0})

# ------------------------------------------------------------------ pedidos
func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

@rpc("any_peer", "call_remote", "reliable")
func srv_found() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server() or founded():
		return
	var id := world._sender()
	var pos: Variant = world._player_pos(id)
	var k: Variant = null if pos == null else tower_near(pos)
	if k == null:
		world._to(id, "cl_msg", ["El Gran Faro se levanta sobre una torre de piedra."])
		return
	state = {"pos": k, "founder": String(world.names.get(id, "?")), "phase": 0, "given": {}, "work": 0.0, "donors": {}, "lit": false}
	world._bc("cl_msg", ["%s pone la primera piedra del Gran Faro." % state["founder"]])
	_share()

## Entrega lo que lleves de lo que aún falta en esta fase, y ni una unidad más.
@rpc("any_peer", "call_remote", "reliable")
func srv_give() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server() or not founded() or lit():
		return
	var id := world._sender()
	var pos: Variant = world._player_pos(id)
	if pos == null or pos.distance_to(center()) > float(data["alcance_m"]) + 0.5 or not world.inv.has(id):
		return
	var inv := Inv.norm(world.inv[id])
	var cost := {}
	for item in current()["materiales"]:
		var n := mini(Inv.count(inv, item), need(item) - given(item))
		if n > 0:
			cost[item] = n
	if cost.is_empty():
		world._to(id, "cl_msg", ["No llevas nada de lo que falta."])
		return
	world.take(id, cost)
	var total := 0
	for item in cost:
		state["given"][item] = given(item) + cost[item]
		total += cost[item]
	var pname := String(world.names.get(id, "?"))
	state["donors"][pname] = int(state["donors"].get(pname, 0)) + total
	world._to(id, "cl_msg", ["Entregado al Gran Faro: %s." % Economy.ingredients_text(cost)])
	_advance()
	_share()

# ------------------------------------------------------------------ obra
## Trabajo de tu gente durante `dt` segundos.
func step(dt: float) -> void:
	if not multiplayer.is_server() or not founded() or lit():
		return
	var goal := float(current()["trabajo"])
	if float(state["work"]) < goal:
		var c: Dictionary = data["gente"]
		var sum := 0.0
		for n in workers():
			sum += float(c["constructor_mult"]) if n.job == "constructor" else 1.0
		if sum > 0.0:
			state["work"] = minf(goal, float(state["work"]) + sum * float(c["unidades_s"]) * dt)
			_dirty = true
	_advance()

## Qué le falta a la fase; vacío = completa.
func missing() -> Array:
	var res: Array = []
	if not founded() or lit():
		return res
	var f := current()
	for item in f["materiales"]:
		if given(item) < need(item):
			res.append(item)
	if float(state["work"]) < float(f["trabajo"]):
		res.append("trabajo")
	if supporters().size() < int(f["apoyos"]):
		res.append("apoyo")
	return res

func _advance() -> void:
	if not founded() or lit() or not missing().is_empty():
		return
	var done: String = current()["nombre"]
	state["phase"] = phase() + 1
	state["given"] = {}
	state["work"] = 0.0
	if phase() >= phases().size():
		state["lit"] = true
		_share()
		world._bc("cl_msg", ["¡El Gran Faro se ha encendido! Hay fiesta."])
		world._bc_node(self, "cl_party", [])
	else:
		world._bc("cl_msg", ["Gran Faro: terminado «%s»." % done])
		_share()

func tick(dt: float) -> void:
	step(dt)
	if founded() and not lit() and (_dirty or state.get("view", {}) != _view()):
		_share()

func _view() -> Dictionary:
	return {"apoyos": supporters(), "gente": workers().size()}

func _share() -> void:
	_dirty = false
	if founded():
		state["view"] = _view() if not lit() else {"apoyos": [], "gente": 0}
	world._bc_node(self, "cl_state", [state])

func join(peer: int) -> void:
	if founded() and peer != multiplayer.get_unique_id():
		cl_state.rpc_id(peer, state)

@rpc("authority", "call_remote", "reliable")
func cl_state(d: Dictionary) -> void:
	if not multiplayer.is_server():
		state = d
	if lit():
		world.air.set("_masts", null)      # al encenderse aparece el amarre de la cima
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func cl_party() -> void:
	_party_t = PARTY_S
	Sfx.n().play("faro_encendido")
	Sfx.n().play("faro_fiesta")
	Sfx.n().play("campana_fin", center())
	party.emit()

# ------------------------------------------------------------------ dibujo
func _process(delta: float) -> void:
	if world == null or not world.started:
		return
	if multiplayer.is_server() and not frozen:
		_t += delta
		if _t >= 1.0:
			tick(_t)
			_t = 0.0
	if not founded():
		return
	if _sprite == null:
		_sprite = Sprite3D.new()
		_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_sprite.shaded = false
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_sprite.pixel_size = 1.0 / PX_M
		add_child(_sprite)
		_drawn = -1
	if _drawn != phase():
		_drawn = phase()
		var img := art(_drawn)
		_sprite.texture = ImageTexture.create_from_image(img)
		_sprite.offset = Vector2(0, img.get_height() * 0.5)
	var k: Vector3i = state["pos"]
	var top := world.building.base_y(Vector2i(k.x, k.z)) + float(Building.DEF["torre_piedra"]["h"])
	_sprite.position = Vector3(k.x + 0.5 - world.origin_x, top, k.z + 0.5 - world.origin_z)
	if _party_t > 0.0:
		_party_t -= delta
		_spark_t -= delta
		if _spark_t <= 0.0:
			_spark_t = 0.6
			_spark(_sprite.position + Vector3(randf_range(-3, 3), randf_range(5, 10), randf_range(-3, 3)))

## Un cohete de la fiesta: chispas de un color que se apagan solas.
func _spark(at: Vector3) -> void:
	Sfx.n().play("faro_cohete", center())
	var fx := CPUParticles3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.18, 0.18)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color.from_hsv(randf(), 0.7, 1.0)
	mesh.material = mat
	fx.mesh = mesh
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.amount = 40
	fx.lifetime = 1.4
	fx.spread = 180.0
	fx.initial_velocity_min = 2.0
	fx.initial_velocity_max = 4.0
	fx.gravity = Vector3(0, -2.0, 0)
	fx.position = at
	add_child(fx)
	fx.emitting = true
	get_tree().create_timer(2.0).timeout.connect(fx.queue_free)

static func _box(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var r := Rect2i(x, y, w, h).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if r.has_area():
		img.fill_rect(r, c)

## Dibujo de la fase (0 = recién fundado … 4 = encendido), de 3 m de ancho y con el pie abajo.
static func art(stage: int) -> Image:
	var stone := Color("b8b2a4")
	var dark := Color("6a645c")
	var wood := Color("8a5a30")
	var gold := Color("e6b92c")
	var light := Color("fff2a8")
	var heights := [1, 2, 5, 7, 11]      # metros sobre la torre
	var h: int = heights[clampi(stage, 0, 4)] * PX_M
	var img := Image.create_empty(48, h, false, Image.FORMAT_RGBA8)
	var shaft := mini(h, 5 * PX_M)
	if stage >= 1:      # fuste, que se estrecha
		for y in shaft:
			var half := 14 - y * 5 / (5 * PX_M)
			_box(img, 24 - half, h - 1 - y, half * 2, 1, dark if y % 8 == 0 else stone)
			_box(img, 24 + half - 3, h - 1 - y, 3, 1, dark)
		for y in range(12, shaft - 8, 24):
			_box(img, 22, h - y - 10, 4, 8, Color("2a1c10"))
	if stage >= 2:      # balcón y campana
		_box(img, 8, h - 5 * PX_M, 32, 4, wood)
		_box(img, 11, h - 5 * PX_M - 14, 2, 14, wood)
		_box(img, 20, h - 5 * PX_M - 10, 8, 7, gold)
		_box(img, 18, h - 5 * PX_M - 4, 12, 2, gold.darkened(0.2))
		_box(img, 35, h - 5 * PX_M - 14, 2, 14, wood)
	if stage >= 3:      # salón de los reinos con sus ocho banderines
		var top := h - 7 * PX_M
		_box(img, 13, top + 4, 22, 2 * PX_M - 18, stone)
		var flags := ["c8482e", "e6b92c", "5a8a3a", "2e6ea8", "8a4a7a", "e8e8f0", "f0a818", "4a3a6a"]
		for i in flags.size():
			_box(img, 9 + i * 4, top, 3, 5 + i % 2 * 2, Color(flags[i]))
	if stage >= 4:      # linterna encendida, tejado y mástil de amarre
		var base := h - 7 * PX_M
		_box(img, 14, base - 20, 20, 20, light)
		for x in [14, 23, 32]:
			_box(img, x, base - 20, 2, 20, dark)
		for x in [0, 4, 38, 44]:
			_box(img, x, base - 12, 4, 2, light)
		for i in 10:
			_box(img, 12 + i, base - 22 - i, 24 - i * 2, 1, Color("9a2e28"))
		_box(img, 23, 0, 2, base - 31, wood)
		_box(img, 18, 3, 12, 2, wood)
		_box(img, 25, 6, 9, 6, Color("c8482e"))
	else:      # andamio
		for x in [5, 41]:
			_box(img, x, 0, 2, h, wood)
		for y in range(3, h, 14):
			_box(img, 5, y, 38, 2, wood.lightened(0.15))
	return img
