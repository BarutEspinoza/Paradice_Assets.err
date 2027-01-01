# © 2026 Byleem Codex.
class_name Capas
extends Node
## Capas del mundo v3 (hijo de World como `layers`, autoridad del anfitrión; MUNDO_V3.md §5 y §11): casillas
## excavadas, agujeros (naturales y perforados), cuerda, escalera y montacargas, traslado entre planos y salida segura.
## Todo se guarda en los diffs del mundo: diffs[cc]["exc"] (un bit por casilla) y diffs[cc]["hole"][casilla noroeste
## del plano de arriba] = {s, by, eq}. En v1/v2 no hay planos y no hace nada.

signal terrain_changed(tiles: Array)
signal hole_changed(tile: Vector2i, hole: Dictionary)
signal plane_changed(peer: int, from: int, to: int)

const TO := ["a la superficie", "al Subsuelo", "a las Cavernas", "al Profundo", "al Corazón"]
const REACH := 1.5            # m desde el borde del agujero para usarlo
const PRELOAD_M := 3.0
const APART := 8.0            # entre agujeros
const NEED := {"persona": 1, "mochila": 2, "carreta": 3, "cofre": 3, "animal": 3, "montura": 3}
const RANK := {"cuerda": 1, "escalera": 2, "montacargas": 3}
const EQ_NAME := {"cuerda": "cuerda", "escalera": "escalera", "montacargas": "montacargas"}
## objeto en la mano -> equipo que pone
const EQ_ITEM := {"cuerda": "cuerda", "anclaje": "cuerda", "escala_mano": "escalera", "montacargas": "montacargas"}
const EQ_COST := {"cuerda": {"cuerda": 1, "anclaje": 1}, "escalera": {"escala_mano": 1}, "montacargas": {"montacargas": 1}}

var world: World
var index: Dictionary = {}    # casilla noroeste (plano de arriba) de cada agujero guardado
var _nodes: Dictionary = {}
var _acc := 0.0

func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func _wg() -> WorldGen3:
	return world.wg as WorldGen3

func clear() -> void:
	index.clear()
	for n in _nodes.values():
		n.queue_free()
	_nodes.clear()

## Tras World.start: pasa al generador lo excavado y anota los agujeros guardados.
func load_world() -> void:
	index.clear()
	var wg := _wg()
	if wg == null:
		return
	for cc in world.diffs:
		var d: Dictionary = world.diffs[cc]
		for t in d.get("hole", {}):
			index[t] = true
		var bits: PackedByteArray = d.get("exc", PackedByteArray())
		for i in bits.size() * 8:
			if bits[i >> 3] & (1 << (i & 7)):
				wg.exc[cc * World.CS + Vector2i(i % World.CS, i / World.CS)] = true
	wg._wins.clear()

# ------------------------------------------------------------------ planos
func plane_of(x: float, z: float) -> int:
	return 0 if _wg() == null else world.wg.plane_of(x, z)

static func offset(plane: int) -> Vector2i:
	return WorldGen3.PLANE_OFF[plane] * WorldGen3.PLANE_S

static func shift(t: Vector2i, from: int, to: int) -> Vector2i:
	return t + offset(to) - offset(from)

static func _tile(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x), floori(z))

# ------------------------------------------------------------------ excavación
func is_carved(t: Vector2i) -> bool:
	var d: Variant = world._d(world.chunk_of(t))
	if d == null or not d.has("exc"):
		return false
	var l := t - world.chunk_of(t) * World.CS
	var i := l.x + l.y * World.CS
	return (d["exc"][i >> 3] & (1 << (i & 7))) != 0

## Servidor: abre las casillas que sean roca de los planos 1-4 (el suelo, el agua y la lava no se tocan).
func carve(tiles: Array) -> Array:
	var done: Array = []
	if _wg() != null and multiplayer.is_server():
		for t in tiles:
			var p := plane_of(t.x, t.y)
			if p >= 1 and p <= 4 and world.wg.is_rock(t.x, t.y) and world.wg.dist0(t.x, t.y) < world.wg.d0:
				done.append(t)
	if not done.is_empty():
		world._bc_node(self, "cl_carve", [done])
	return done

@rpc("authority", "call_remote", "reliable")
func cl_carve(tiles: Array) -> void:
	for t in tiles:
		var cc := world.chunk_of(t)
		var d: Dictionary = world._d(cc, true)
		if not d.has("exc"):
			var empty := PackedByteArray()
			empty.resize(World.CS * World.CS / 8)
			d["exc"] = empty
		var bits: PackedByteArray = d["exc"]
		var l: Vector2i = t - cc * World.CS
		var i := l.x + l.y * World.CS
		bits[i >> 3] |= 1 << (i & 7)
		d["exc"] = bits
		d.get("mhit", {}).erase(t)
		_wg().carve(t)
	world._prop_cache.clear()
	world.building._levels.clear()
	world.rebuild_tiles(tiles)
	terrain_changed.emit(tiles)

# ------------------------------------------------------------------ agujeros
func _stored(t: Vector2i) -> Dictionary:
	var d: Variant = world._d(world.chunk_of(t))
	return {} if d == null else d.get("hole", {}).get(t, {})

## Une el agujero natural (o ninguno) con lo guardado.
func _merge(t: Vector2i, from: int, natural: Dictionary) -> Dictionary:
	var s := _stored(t)
	return {"t": t, "from": from, "to": from + 1, "size": int(s.get("s", natural.get("size", 1))),
		"kind": natural.get("kind", "pozo"), "eq": String(s.get("eq", "")), "by": String(s.get("by", "natural"))}

## Agujeros que salen del plano del punto o llegan a él, a menos de r metros. "t" va en el plano `from`.
func holes_near(x: float, z: float, r: float) -> Array:
	var res: Array = []
	if _wg() == null:
		return res
	var plane := plane_of(x, z)
	var here := Vector2(x, z)
	var seen := {}
	for h in world.wg.holes_near(x, z, r):
		seen[h["t"]] = true
		res.append(_merge(h["t"], h["from"], h))
	for t in index:
		var from := plane_of(t.x, t.y)
		if seen.has(t) or (from != plane and from != plane - 1) or plane > 4:
			continue
		var s := _stored(t)
		var c := Vector2(shift(t, from, plane)) + Vector2.ONE * int(s["s"]) * 0.5
		if c.distance_to(here) <= r:
			res.append(_merge(t, from, {}))
	return res

## Distancia del punto al hueco del agujero, en el plano del punto.
func rect_dist(h: Dictionary, x: float, z: float) -> float:
	var a := Vector2(shift(h["t"], h["from"], plane_of(x, z)))
	var p := Vector2(x, z)
	return p.distance_to(p.clamp(a, a + Vector2.ONE * h["size"]))

## El agujero cuya boca (en cualquiera de sus dos extremos) contiene la casilla, o {}.
func hole_at(t: Vector2i) -> Dictionary:
	var plane := plane_of(t.x, t.y)
	for h in holes_near(t.x + 0.5, t.y + 0.5, 3.0):
		if Rect2i(shift(h["t"], h["from"], plane), Vector2i.ONE * h["size"]).has_point(t):
			return h
	return {}

## El agujero más cercano a la mano, o {}.
func hole_near(x: float, z: float, reach: float = REACH) -> Dictionary:
	var best := {}
	var bd := reach
	for h in holes_near(x, z, reach + 3.0):
		var d := rect_dist(h, x, z)
		if d <= bd:
			bd = d
			best = h
	return best

## Servidor: fija (o con {} borra) los datos guardados de un agujero.
func set_hole(t: Vector2i, data: Dictionary) -> void:
	if multiplayer.is_server():
		world._bc_node(self, "cl_hole", [t, data])

@rpc("authority", "call_remote", "reliable")
func cl_hole(t: Vector2i, data: Dictionary) -> void:
	var d: Dictionary = world._d(world.chunk_of(t), true)
	if data.is_empty():
		d.get("hole", {}).erase(t)
		index.erase(t)
	else:
		d.get_or_add("hole", {})[t] = data.duplicate()
		index[t] = true
	d.get("drill", {}).erase(t)
	hole_changed.emit(t, data)

## "" si `what` (persona, mochila, animal, montura, carreta, cofre) pasa por el agujero; si no, por qué.
func can_pass(hole: Dictionary, what: String) -> String:
	if hole["kind"] == "boca":
		return ""
	var size := int(hole["size"])
	var need: int = NEED.get(what, 1)
	if size < need:
		if what == "mochila":
			return "Con la mochila puesta no cabes: hay que ensancharlo a 2 × 2 o quitártela."
		return "No pasa: hace falta un agujero de 3 × 3 con montacargas."
	var eq: String = hole["eq"]
	if eq == "":
		return "Para bajar hace falta %s." % ["una cuerda y un anclaje", "una escalera de mano (o cuerda sin mochila)",
			"un montacargas (o escalera, o cuerda)"][size - 1]
	if int(RANK[eq]) < need:
		return "Con %s no pasa: hace falta %s." % [EQ_NAME[eq], "montacargas" if need >= 3 else "escalera"]
	return ""

# ------------------------------------------------------------------ perforar
## "" si se puede abrir (o ensanchar hasta `size`) un agujero con esquina noroeste en t, desde su plano al de abajo.
func can_drill(t: Vector2i, size: int) -> String:
	var wg := _wg()
	if wg == null:
		return "Debajo no hay nada."
	var plane := plane_of(t.x, t.y)
	if plane >= 4:
		return "Esto es lo más hondo." if plane == 4 else "Aquí no se puede perforar."
	if size < 1 or size > 3:
		return "Ya es todo lo ancho que puede ser."
	var lv := wg.level(t.x, t.y)
	var down := offset(plane + 1) - offset(plane)
	for dz in size:
		for dx in size:
			var c := t + Vector2i(dx, dz)
			var s := wg.sample2(c.x, c.y)
			if s.y != WorldGen.W_NONE:
				return "No se puede perforar sobre agua ni lava."
			if s.x != lv or s.x >= 1000 or (plane > 0 and s.x >= WorldGen3.ROCK_LV):
				return "El suelo tiene que estar despejado y llano."
			if wg.ramp_at(c.x, c.y, s.x) != WorldGen.NONE_RAMP:
				return "Terreno inclinado."
			if wg.dist0(c.x, c.y) >= wg.d0 - APART:
				return "Fuera de zona."
			if not world.building.site_at(c).is_empty():
				return "Aquí hay restos de otro tiempo: no se perfora."
			if not world.get_bld(c).is_empty() or world.building.column_used(c):
				return "Hay algo construido."
			var p := world.prop_present(c)
			if not p.is_empty() and world._prop_class(p) != "":
				return "Hay un obstáculo en la casilla."
			var below := wg.sample2(c.x + down.x, c.y + down.y)
			if below.y != WorldGen.W_NONE:
				return "Debajo hay agua o lava."
	var mid := Vector2(t) + Vector2.ONE * size * 0.5
	var mid_down := mid + Vector2(down)
	for s in wg.sites_near(mid_down.x, mid_down.y, 80.0):
		if int(s["plane"]) == plane + 1:
			var at: Vector2 = s["pos"] + Vector2(offset(plane + 1))
			if at.distance_to(mid_down) < float(s["radius"]) + 4.0:
				return "Debajo hay restos de otro tiempo."
	# a distancia de los agujeros que tocan este plano o el de abajo
	for at in [mid, mid_down]:
		var p := plane_of(at.x, at.y)
		for h in holes_near(at.x, at.y, APART + 4.0):
			if h["t"] == t and h["from"] == plane:
				continue
			var c := Vector2(shift(h["t"], h["from"], p)) + Vector2.ONE * float(h["size"]) * 0.5
			if c.distance_to(at) < APART:
				return "Demasiado cerca de otro agujero."
	return ""

## Servidor: abre el agujero (ya validado con can_drill) y la sala de llegada de 5 × 5.
func open_hole(t: Vector2i, size: int, by: String) -> void:
	var plane := plane_of(t.x, t.y)
	var old := _stored(t)
	set_hole(t, {"s": size, "by": by, "eq": old.get("eq", "")})
	var a := shift(t, plane, plane + 1) + Vector2i.ONE * ((size - 1) / 2)
	var tiles: Array = []
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			tiles.append(a + Vector2i(dx, dz))
	carve(tiles)

# ------------------------------------------------------------------ salida segura
func _free(t: Vector2i) -> bool:
	var s := world.wg.sample2(t.x, t.y)
	if s.x >= 1000 or s.y != WorldGen.W_NONE or (plane_of(t.x, t.y) > 0 and s.x >= WorldGen3.ROCK_LV):
		return false
	if world.wg.liquid(t.x + 0.5, t.y + 0.5) or world.building.column_used(t):
		return false
	var b := world.get_bld(t)
	if not b.is_empty() and World.BUILD.get(b["type"], {}).get("solid", false):
		return false
	var p := world.prop_present(t)
	return p.is_empty() or world.prop_solid_r(p) <= 0.0

## El punto pedido si hay suelo libre; si no, el más cercano en espiral. Bajo tierra, si todo está cerrado, lo excava.
func safe_exit(x: float, z: float) -> Vector2:
	var c := _tile(x, z)
	if _free(c):
		return Vector2(x, z)
	for r in range(1, 31):
		if r == 7:
			carve([c])
			if _free(c):
				return Vector2(c) + Vector2(0.5, 0.5)
		for i in range(-r, r):
			for t in [c + Vector2i(i, -r), c + Vector2i(r, i), c + Vector2i(-i, r), c + Vector2i(-r, -i)]:
				if _free(t):
					return Vector2(t) + Vector2(0.5, 0.5)
	return Vector2(x, z)

# ------------------------------------------------------------------ usar (servidor)
func _player(id: int) -> Player:
	return world.players_root.get_node_or_null(str(id)) as Player if world.players_root != null else null

## El agujero con esquina t que el jugador tiene a mano, o {}.
func _reachable(p: Player, t: Vector2i) -> Dictionary:
	for h in holes_near(p.px, p.pz, REACH + 4.0):
		if h["t"] == t and rect_dist(h, p.px, p.pz) <= REACH + 0.5:
			return h
	return {}

func _leads_animals(id: int) -> bool:
	for aid in world.animals.list:
		if world.animals.list[aid].leader == id:
			return true
	return false

## Lo que pasaría el jugador: animales con lazo; la mochila solo estorba al bajar (nadie se queda abajo por ella).
func what_of(id: int, down: bool) -> String:
	if _leads_animals(id):
		return "animal"
	return "mochila" if down and String(world.inv.get(id, {}).get("bag", "")) != "" else "persona"

## Traslado validado al otro extremo del agujero. "" o por qué no.
func travel(id: int, t: Vector2i) -> String:
	var p := _player(id)
	if p == null or p.hp <= 0.0:
		return "No se puede ahora."
	var h := _reachable(p, t)
	if h.is_empty():
		return "Demasiado lejos."
	var from := plane_of(p.px, p.pz)
	var down: bool = from == h["from"]
	var to: int = h["to"] if down else h["from"]
	var why := can_pass(h, what_of(id, down))
	if why != "":
		return why
	var c := Vector2(shift(h["t"], h["from"], to)) + Vector2.ONE * float(h["size"]) * 0.5
	var at := safe_exit(c.x, c.y)
	world.preload_area(at.x, at.y)
	why = world.travel(id, at.x, at.y)
	if why != "":
		return why
	world.mining.on_plane(id, to)
	plane_changed.emit(id, from, to)
	world._to(id, "cl_msg", ["%s %s." % ["Bajas" if down else "Subes", TO[to]]])
	return ""

@rpc("any_peer", "call_remote", "reliable")
func srv_use_hole(tx: int, tz: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var why := travel(id, Vector2i(tx, tz))
	if why != "":
		world._to(id, "cl_msg", [why])

## Pone cuerda, escalera o montacargas (desde arriba). Lo que hubiera se devuelve.
@rpc("any_peer", "call_remote", "reliable")
func srv_equip(tx: int, tz: int, eq: String) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := _player(id)
	if p == null or p.hp <= 0.0 or not EQ_COST.has(eq):
		return
	var h := _reachable(p, Vector2i(tx, tz))
	if h.is_empty() or h["kind"] == "boca":
		return
	var why := ""
	if plane_of(p.px, p.pz) != h["from"]:
		why = "Se coloca desde arriba."
	elif int(h["size"]) < int(RANK[eq]):
		why = "La escalera pide un agujero de 2 × 2." if eq == "escalera" else "El montacargas pide un agujero de 3 × 3."
	elif h["eq"] != "" and int(RANK[h["eq"]]) >= int(RANK[eq]):
		why = "Ya tiene %s." % EQ_NAME[h["eq"]]
	elif not Inv.has(world.inv.get(id, {}), EQ_COST[eq]):
		why = "Faltan: " + Economy.ingredients_text(EQ_COST[eq])
	if why != "":
		world._to(id, "cl_msg", [why])
		return
	world.take(id, EQ_COST[eq])
	set_hole(h["t"], {"s": h["size"], "by": h["by"], "eq": eq})
	if h["eq"] != "":
		for k in EQ_COST[h["eq"]]:
			world.give(id, k, EQ_COST[h["eq"]][k], true)
	world._to(id, "cl_msg", ["Has puesto: %s." % EQ_NAME[eq]])

## Recoge el equipo: desde arriba y solo si no hay nadie más abajo que pueda necesitarlo para volver.
@rpc("any_peer", "call_remote", "reliable")
func srv_unequip(tx: int, tz: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := _player(id)
	if p == null or p.hp <= 0.0:
		return
	var h := _reachable(p, Vector2i(tx, tz))
	if h.is_empty() or h["eq"] == "" or plane_of(p.px, p.pz) != h["from"]:
		return
	for other in world.players_root.get_children():
		var op := plane_of(other.px, other.pz)
		if op > h["from"] and op <= 4:
			world._to(id, "cl_msg", ["Hay alguien abajo: déjalo puesto."])
			return
	set_hole(h["t"], {} if h["by"] == "natural" else {"s": h["size"], "by": h["by"], "eq": ""})
	for k in EQ_COST[h["eq"]]:
		world.give(id, k, EQ_COST[h["eq"]][k], true)

# ------------------------------------------------------------------ cliente
## Texto de la tecla de acción junto a un agujero ("" = no hay ninguno a mano).
func prompt(p: Player) -> String:
	var h := hole_near(p.px, p.pz)
	if h.is_empty():
		return ""
	var down: bool = plane_of(p.px, p.pz) == h["from"]
	var to: int = h["to"] if down else h["from"]
	var held := Inv.selected(world.my_inv)
	if down and EQ_ITEM.has(held) and h["kind"] != "boca" and h["eq"] != EQ_ITEM[held]:
		return "%s Poner %s" % [InputHints.tag("F", "X"), EQ_NAME[EQ_ITEM[held]]]
	var why := can_pass(h, "mochila" if down and String(world.my_inv.get("bag", "")) != "" else "persona")
	if why != "":
		return why
	var text := "%s %s %s (%d × %d)" % [InputHints.tag("F", "X"), "Bajar" if down else "Subir", TO[to], h["size"], h["size"]]
	if down and h["eq"] != "":
		text += "\n%s recoger %s" % [InputHints.tag("U", "Cruceta"), EQ_NAME[h["eq"]]]
	return text

## Tecla de acción junto a un agujero. true = atendida.
func act(p: Player) -> bool:
	var h := hole_near(p.px, p.pz)
	if h.is_empty():
		return false
	var held := Inv.selected(world.my_inv)
	if Economy.tool_of(held).get("tipo", "") == "taladro" or held == "carga_mineria":
		return false       # ensanchar: lo atiende la minería
	var t: Vector2i = h["t"]
	if EQ_ITEM.has(held) and h["kind"] != "boca" and h["eq"] != EQ_ITEM[held] and plane_of(p.px, p.pz) == h["from"]:
		ask("srv_equip", [t.x, t.y, EQ_ITEM[held]])
	else:
		ask("srv_use_hole", [t.x, t.y])
	return true

func take_down(p: Player) -> bool:
	var h := hole_near(p.px, p.pz)
	if h.is_empty() or h["eq"] == "" or plane_of(p.px, p.pz) != h["from"]:
		return false
	ask("srv_unequip", [h["t"].x, h["t"].y])
	return true

func _process(delta: float) -> void:
	_acc -= delta
	if _acc > 0.0 or world == null or not world.started or _wg() == null:
		return
	_acc = 0.5
	var p := _player(multiplayer.get_unique_id())
	if p != null:
		# precarga del otro extremo al acercarse
		var h := hole_near(p.px, p.pz, PRELOAD_M)
		if not h.is_empty():
			var to: int = h["to"] if plane_of(p.px, p.pz) == h["from"] else h["from"]
			var c := shift(h["t"], h["from"], to)
			world.preload_area(c.x, c.y)
	if DisplayServer.get_name() != "headless":
		_draw_holes()

# ------------------------------------------------------------------ a la vista (arte hecho en código)
func _draw_holes() -> void:
	var plane := plane_of(world.focus_x, world.focus_z)
	var want := {}
	for h in holes_near(world.focus_x, world.focus_z, 40.0):
		var key := "%s|%d|%s|%d|%d" % [h["t"], h["from"], h["eq"], h["size"], plane]
		want[key] = h
	for k in _nodes.keys():
		if not want.has(k):
			_nodes[k].queue_free()
			_nodes.erase(k)
	for k in want:
		var h: Dictionary = want[k]
		var a := shift(h["t"], h["from"], plane)
		if not _nodes.has(k):
			_nodes[k] = _hole_node(h, plane == h["from"])
			world.add_child(_nodes[k])
		var half: float = float(h["size"]) * 0.5
		_nodes[k].position = Vector3(a.x + half - world.origin_x, world.wg.ground_h(a.x + half, a.y + half), a.y + half - world.origin_z)

func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	b.material = mat
	m.mesh = b
	m.position = at
	parent.add_child(m)

func _hole_node(h: Dictionary, top: bool) -> Node3D:
	var n := Node3D.new()
	var s := float(h["size"])
	var wood := Color("8a5a30")
	var rope := Color("d8b878")
	if top and h["kind"] == "pozo":      # los naturales ya los pinta el terreno
		_box(n, Vector3(s * 0.96, 0.04, s * 0.96), Vector3(0, 0.02, 0), Color("6a4a30"))
		_box(n, Vector3(s * 0.76, 0.04, s * 0.76), Vector3(0, 0.04, 0), Color("08060a"))
	var z := -s * 0.38
	var tall := 0.35 if top else 2.2      # abajo la cuerda o la escalera cuelgan del techo
	match String(h["eq"]):
		"cuerda":
			_box(n, Vector3(0.08, tall + 0.2, 0.08), Vector3(0, (tall + 0.2) * 0.5, z), rope)
			if top:
				_box(n, Vector3(0.22, 0.22, 0.22), Vector3(0, 0.11, z - 0.12), Color("8890a0"))
		"escalera":
			for x in [-0.24, 0.24]:
				_box(n, Vector3(0.08, tall + 0.4, 0.08), Vector3(x, (tall + 0.4) * 0.5, z), wood)
			for i in int((tall + 0.4) / 0.25):
				_box(n, Vector3(0.48, 0.05, 0.06), Vector3(0, 0.2 + i * 0.25, z), rope)
		"montacargas":
			for x in [-s * 0.45, s * 0.45]:
				_box(n, Vector3(0.18, 2.0, 0.18), Vector3(x, 1.0, z), wood)
			_box(n, Vector3(s * 1.05, 0.2, 0.2), Vector3(0, 2.0, z), wood)
			_box(n, Vector3(0.06, 1.7, 0.06), Vector3(0, 1.15, z), rope)
			_box(n, Vector3(s * 0.45, 0.14, s * 0.45), Vector3(0, 0.3, z + s * 0.12), wood)
	return n
