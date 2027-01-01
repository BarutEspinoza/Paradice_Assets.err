# © 2026 Byleem Codex.
class_name Mineria
extends Node
## Minería (hijo de World como `mining`, autoridad del anfitrión; MUNDO_V3.md §5): picar paredes, taladro y carga de
## minería, la misión del viejo minero y la vara de zahorí. Los números están en data/minerales.json ("mineria").

const REACH := 2.2            # hasta el centro de la casilla que se pica
const TALK_M := 2.5
const QUEST_IRON := 4
const START_KIT := {"vara_zahori": 1, "cuerda": 2, "anclaje": 2}
const REWARD := {"escala_mano": 1, "antorcha": 10, "carbon": 10, "cuerda": 4}
const DIRS_ES := ["norte", "nordeste", "este", "sureste", "sur", "suroeste", "oeste", "noroeste"]

var world: World
var quests: Dictionary = {}    # nombre -> {step: 0|1|2, iron: bool}
var _t: Dictionary = {}        # peer -> último golpe
var _miner: SpriteActor
var _miner_at: Variant = null  # Vector2, o false si este mundo no tiene

func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func clear() -> void:
	_t.clear()
	_miner_at = null
	if _miner != null:
		_miner.queue_free()
		_miner = null

func load_state(data: Dictionary) -> void:
	quests = data.get("quests", {}).duplicate(true)

func save_data() -> Dictionary:
	return quests.duplicate(true)

func cfg() -> Dictionary:
	return (world.wg as WorldGen3).planos.data["mineria"]

func _msg(id: int, text: String) -> void:
	world._to(id, "cl_msg", [text])

func _quest(id: int) -> Dictionary:
	return quests.get_or_add(world.names.get(id, "?"), {"step": 0, "iron": false})

func on_plane(id: int, plane: int) -> void:
	if plane == 1:
		_quest(id)["bajado"] = true

# ------------------------------------------------------------------ picar
static func pick_tier(inv: Dictionary) -> String:
	var i := Inv.best_tool(inv, "pico")
	return "mano" if i < 0 else String(Economy.tool_of(inv["s"][i]["id"])["nivel"])

## ¿Pared de los planos 1-4? (el suelo nunca se puede picar)
func is_wall(t: Vector2i) -> bool:
	if not world.wg is WorldGen3:
		return false
	var p := world.wg.plane_of(t.x, t.y)
	return p >= 1 and p <= 4 and world.wg.is_rock(t.x, t.y) and world.wg.dist0(t.x, t.y) < world.wg.d0

## "" si con ese inventario se puede picar la casilla; si no, el motivo.
func can_mine(t: Vector2i, inv: Dictionary) -> String:
	if not is_wall(t):
		return "Ahí no hay pared que picar."
	var need: String = cfg()["pico_minimo"][str(world.wg.plane_of(t.x, t.y))]
	if ToolTiers.TIERS.find(pick_tier(inv)) < ToolTiers.TIERS.find(need):
		return "Esta roca pide un pico de %s." % need
	for d in WorldGen.DIRS:       # solo una cara a la vista: no se pica a través de la roca
		if not world.wg.is_rock(t.x + d.x, t.y + d.y):
			return ""
	return "No llegas: pica primero la pared de delante."

@rpc("any_peer", "call_remote", "reliable")
func srv_mine(tx: int, tz: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_t.get(id, -10.0)) < world.hit_cooldown or not world._in_range(id, tx, tz, REACH):
		return
	var t := Vector2i(tx, tz)
	var inv := Inv.norm(world.inv.get_or_add(id, {}))
	var why := can_mine(t, inv)
	if why != "":
		_msg(id, why)
		return
	_t[id] = now
	var d: Dictionary = world._d(world.chunk_of(t), true)
	var hits := int(d.get_or_add("mhit", {}).get(t, 0))
	hits += ceili(float(ToolTiers.HP) / float(cfg()["golpes"][pick_tier(inv)]) * world.eco.gather_mult)
	world.eco.wear(id, Inv.best_tool(inv, "pico"))
	if hits < ToolTiers.HP:
		d["mhit"][t] = hits
		world._bc_node(self, "cl_rock", [t, false])
		return
	var plane := world.wg.plane_of(tx, tz)
	var ore: String = world.wg.ore_at(tx, tz)        # antes de abrirla: excavada ya no tiene veta
	if world.layers.carve([t]).is_empty():
		return
	world._bc_node(self, "cl_rock", [t, true])
	var at := Vector2(tx + 0.5, tz + 0.5)
	if randf() < float(cfg()["piedra_p"]) or ore == "":
		world._scatter("piedra", 1, at)
	if ore != "":
		var n: Array = cfg()["cantidad"]
		world._scatter(cfg()["objeto"][ore], randi_range(int(n[0]), int(n[1])), at)
		if ore == "hierro" and plane == 1:
			_quest(id)["iron"] = true

@rpc("authority", "call_remote", "reliable")
func cl_rock(t: Vector2i, broken: bool) -> void:
	Sfx.n().golpe(world, t, broken)

# ------------------------------------------------------------------ taladro y carga
## Qué abriría el taladro o la carga apuntando a t: [casilla noroeste, tamaño] (ensancha el agujero que haya).
func _target(t: Vector2i) -> Array:
	var h: Dictionary = world.layers.hole_at(t)
	if h.is_empty():
		return [t, 1, h]
	return [h["t"], int(h["size"]) + 1, h]

func _drill_why(id: int, t: Vector2i, blast: bool) -> String:
	if not world.wg is WorldGen3:
		return "Debajo no hay nada."
	if not world._in_range(id, t.x, t.y, 3.5):
		return "Demasiado lejos."
	var tg := _target(t)
	var h: Dictionary = tg[2]
	var plane := world.wg.plane_of(t.x, t.y)
	if not h.is_empty() and (h["from"] != plane or h["kind"] == "boca"):
		return "Ese agujero no se ensancha desde aquí."
	var soft: Array = cfg()["taladro_capas"]
	if not blast and plane < 4 and not soft.any(func(p): return int(p) == plane):
		return "El suelo es demasiado duro para el taladro: usa una carga de minería."
	return world.layers.can_drill(tg[0], tg[1])

@rpc("any_peer", "call_remote", "reliable")
func srv_drill(tx: int, tz: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_t.get(id, -10.0)) < world.hit_cooldown:
		return
	var inv := Inv.norm(world.inv.get_or_add(id, {}))
	var slot := Inv.best_tool(inv, "taladro")
	if slot < 0:
		_msg(id, "Necesitas un taladro de tornillo.")
		return
	var t := Vector2i(tx, tz)
	var why := _drill_why(id, t, false)
	if why != "":
		_msg(id, why)
		return
	_t[id] = now
	var tg := _target(t)
	var nw: Vector2i = tg[0]
	var size: int = tg[1]
	var d: Dictionary = world._d(world.chunk_of(nw), true)
	var turns := int(d.get_or_add("drill", {}).get(nw, 0)) + 1
	var need := int(cfg()["taladro_golpes"][str(size)])
	world.eco.wear(id, slot)
	if turns < need:
		d["drill"][nw] = turns
		if turns % 4 == 1:
			_msg(id, "Barrenando: %d de %d." % [turns, need])
		return
	d["drill"].erase(nw)
	world.layers.open_hole(nw, size, "taladro")
	_msg(id, "El pozo ya mide %d × %d." % [size, size])

@rpc("any_peer", "call_remote", "reliable")
func srv_blast(tx: int, tz: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if Inv.count(world.inv.get(id, {}), "carga_mineria") < 1:
		return
	var t := Vector2i(tx, tz)
	var why := _drill_why(id, t, true)
	if why != "":
		_msg(id, why)
		return
	var tg := _target(t)
	world.take(id, {"carga_mineria": 1})
	world.layers.open_hole(tg[0], tg[1], "carga")
	_msg(id, "¡La carga ha abierto un hueco de %d × %d!" % [tg[1], tg[1]])

# ------------------------------------------------------------------ viejo minero y vara de zahorí
## Dónde está el viejo minero, o null.
func miner_pos() -> Variant:
	if _miner_at == null:
		_miner_at = false
		if world.wg is WorldGen3:
			var near: Array = world.wg.sites_near(0.0, 0.0, 250.0, WorldMacro.K_MINER)
			if not near.is_empty():
				_miner_at = Vector2(near[0]["pos"])
	return _miner_at if _miner_at is Vector2 else null

func _near_miner(x: float, z: float) -> bool:
	var m: Variant = miner_pos()
	return m != null and Vector2(x, z).distance_to(m) <= TALK_M

@rpc("any_peer", "call_remote", "reliable")
func srv_talk() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var at: Variant = world._player_pos(id)
	if at == null or not _near_miner(at.x, at.y):
		return
	var q := _quest(id)
	var inv := Inv.norm(world.inv.get_or_add(id, {}))
	if int(q["step"]) == 0:
		q["step"] = 1
		for k in START_KIT:
			world.give(id, k, START_KIT[k], true)
		_msg(id, "Viejo minero: toma mi vara de zahorí, dos cuerdas y dos anclajes. La vara te lleva a la sima.")
		_msg(id, "Viejo minero: baja sin la mochila puesta, pica con pico de piedra y tráeme %d de hierro." % QUEST_IRON)
	elif int(q["step"]) == 1:
		if q["iron"] and Inv.count(inv, "mineral_hierro") >= QUEST_IRON:
			q["step"] = 2
			world.take(id, {"mineral_hierro": QUEST_IRON})
			for k in REWARD:
				world.give(id, k, REWARD[k], true)
			_msg(id, "Viejo minero: eso es hierro de abajo. Quédate la escalera y las antorchas.")
		else:
			_msg(id, "Viejo minero: aún me faltan %d de hierro de la primera capa. Cuerda arriba antes de bajar." % QUEST_IRON)
	else:
		if Inv.count(inv, "vara_zahori") < 1:
			world.give(id, "vara_zahori", 1, true)
		_msg(id, "Viejo minero: cuanto más hondo, más raro lo que brilla. Y el suelo no se pica: se baja.")

## Lo que dice la vara en un punto: la sima más cercana y lo rico del subsuelo.
func rod_text(x: float, z: float) -> String:
	if not world.wg is WorldGen3:
		return "La vara no se mueve."
	var plane := world.wg.plane_of(x, z)
	if plane >= 4:
		return "La vara no se mueve: esto es lo más hondo."
	var here := Vector2(x, z)
	var best := Vector2.INF
	for r in [150.0, 500.0, 1300.0, 2600.0]:
		for h in world.layers.holes_near(x, z, r):
			if h["from"] != plane:
				continue
			var c := Vector2(h["t"]) + Vector2.ONE * float(h["size"]) * 0.5
			if c.distance_to(here) < best.distance_to(here):
				best = c
		if best != Vector2.INF:
			break
	var w3 := world.wg as WorldGen3
	var s := w3.to_plane(x, z, 0)
	var veins := 0
	for dz in range(-6, 7):
		for dx in range(-6, 7):
			veins += int(not w3.planos.vein(w3, plane + 1, (floori(s[0]) >> 3) + dx, (floori(s[1]) >> 3) + dz).is_empty())
	var share := veins / 169.0 / float(w3.planos.data["veta_por_celda"][str(plane + 1)])
	var rich := "pobre" if share < 0.9 else ("rico" if share > 1.12 else "normal")
	var where := "No notas ninguna sima cerca"
	if best != Vector2.INF:
		var v := best - here
		var dir: String = DIRS_ES[posmod(roundi(atan2(v.x, -v.y) / (PI / 4.0)), 8)]
		where = "La vara tira hacia el %s (%s)" % [dir, "aquí mismo" if v.length() < 15.0 else "unos %d m" % (roundi(v.length() / 10.0) * 10)]
	return "%s. Aquí el subsuelo es %s." % [where, rich]

# ------------------------------------------------------------------ cliente
func prompt(p: Player, front: Vector2i) -> String:
	if _near_miner(p.px, p.pz):
		return "%s Hablar con el viejo minero" % InputHints.tag("F", "X")
	var held := Inv.selected(world.my_inv)
	var tool: String = Economy.tool_of(held).get("tipo", "")
	if tool == "pico" and is_wall(front):
		var why := can_mine(front, world.my_inv)
		return "%s Picar la pared" % InputHints.tag("F", "X") if why == "" else why
	if tool == "taladro" or held == "carga_mineria":
		return "%s %s" % [InputHints.tag("F", "X"), "Barrenar el suelo" if tool == "taladro" else "Colocar la carga"]
	if tool == "vara":
		return "%s Usar la vara de zahorí" % InputHints.tag("F", "X")
	return ""

## Tecla de acción: minero, pared de delante, taladro, carga o vara. true = atendida.
func act(p: Player, front: Vector2i, main: Node) -> bool:
	if _near_miner(p.px, p.pz):
		ask("srv_talk")
		return true
	var held := Inv.selected(world.my_inv)
	var tool: String = Economy.tool_of(held).get("tipo", "")
	if tool == "taladro":
		ask("srv_drill", [front.x, front.y])
		return true
	if held == "carga_mineria":
		ask("srv_blast", [front.x, front.y])
		return true
	if tool == "vara":
		world.message.emit(rod_text(p.px, p.pz))
		return true
	return mine_at(p, front, main)

## Picar con la animación del pico; la petición sale en el golpe.
func mine_at(p: Player, t: Vector2i, main: Node) -> bool:
	if not is_wall(t) or Vector2(t.x + 0.5 - p.px, t.y + 0.5 - p.pz).length() > REACH:
		return false
	var slot := Inv.best_tool(world.my_inv, "pico")
	if slot < 0:
		return false
	main.equip_item(world.my_inv["s"][slot]["id"])
	var e := {"tile": t, "kind": "rock", "type": "prop", "mine": true}
	if not p.request_gather(e) and p.info.is_empty():
		ask("srv_mine", [t.x, t.y])
	return true

func _process(delta: float) -> void:
	if world == null or not world.started or DisplayServer.get_name() == "headless":
		return
	var m: Variant = miner_pos()
	if m == null:
		return
	if _miner == null:
		var ids: Array = world.pack.sprites.keys().filter(func(id):
			var s: Dictionary = world.pack.sprites[id]
			return s.get("is_character", false) and s["tags"].has("persona"))
		ids.sort()
		if ids.is_empty():
			return
		_miner = world._new_actor(ids[0], world)
	_miner.position = Vector3(m.x - world.origin_x, world.wg.ground_h(m.x, m.y), m.y - world.origin_z)
	_miner.visible = Vector2(world.focus_x, world.focus_z).distance_to(m) < 60.0
	_miner.update(delta, world.cam_yaw)
