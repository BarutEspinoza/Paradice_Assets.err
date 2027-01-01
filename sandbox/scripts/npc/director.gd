# © 2026 Byleem Codex.
class_name NpcDirector
extends Node
## Personas (world.npcs, autoridad del anfitrión): contratar, necesidades, horario, caminos, trabajo, paga y
## marcha. Cerca de un jugador se simulan enteras; lejos, resumidas. Números en data/npc.json.

const GROUP := "npc"
const MONEDA := "moneda"
const BEDS := ["cama", "cama_barraca"]
const BUILDINGS := ["caja_sueldos", "estaca", "mesa_comedor", "cama_barraca"]
const JOBS := ["agricultor", "lenador", "minero", "pastor", "cocinero", "constructor", "guardia", "cazador", "comerciante", "sanador"]

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/npc.json"))

signal changed                     # cambió la ficha de alguien (para la pantalla)

var world: World
var list: Dictionary = {}          # id -> NPC
var pets: Dictionary = {}          # id -> NpcPet
var frozen := false                # pruebas: se avanza a mano con step()
var plantones: Dictionary = {}     # casilla -> game_time en que vuelve el árbol
var gone: Array = []               # últimas marchas: [nombre, motivo]
var _jobs: Dictionary = {}
var _next := 1
var _next_pet := 1
var _wg: WorldGen = null
var _pending: Variant = null
var _net_t := 0.0
var _info_t := 0.0
var _dirty: Dictionary = {}        # id -> true (ficha por mandar)
var _sent: Dictionary = {}         # id -> resumen de lo último mandado
var _said: Dictionary = {}         # clave -> game_time
var _rooms: Dictionary = {}        # casilla de cama -> [clase, camas en la sala, game_time]
var _clima: Dictionary = {}        # celda -> [estado, grados]
var _paths := 0
var _day := -1
var _villages_done: Dictionary = {}

static func oficio(job: String) -> Dictionary:
	return data["oficios"].get(job, data["oficios"]["vecino"])

static func mundo(key: String) -> Variant:
	return data["mundo"][key]

static func sueldo_base(level: int) -> float:
	var a: Array = data["sueldo_por_nivel"]
	return float(a[clampi(level, 1, a.size()) - 1])

# ------------------------------------------------------------------ mundo y guardado
func _check_world() -> bool:
	if world == null:
		return false
	var wg: WorldGen = world.wg if world.started else null
	if wg != _wg:
		if _wg != null and _pending == null and multiplayer.is_server():
			_pending = save_data()
		clear()
		_wg = wg
		if wg != null:
			for job in JOBS:
				_jobs[job] = load("res://scripts/npc/oficios/%s.gd" % job).new()
				_jobs[job].setup(self)
			if _pending != null and multiplayer.is_server():
				_restore(_pending)
			_pending = null
	return _wg != null

func clear() -> void:
	for id in list:
		_free(list[id])
	list.clear()
	for id in pets:
		_free(pets[id])
	pets.clear()
	plantones.clear()
	gone.clear()
	_dirty.clear()
	_sent.clear()
	_said.clear()
	_rooms.clear()
	_clima.clear()
	_villages_done.clear()
	_next = 1
	_next_pet = 1
	_day = -1

func _free(n: Node) -> void:
	n.name = "Fuera%d" % n.get_instance_id()
	for g in n.get_groups():
		n.remove_from_group(g)
	n.queue_free()

func load_state(saved: Dictionary) -> void:
	_wg = null
	clear()
	_pending = saved.duplicate(true)

func save_data() -> Dictionary:
	if _pending != null:
		return _pending.duplicate(true)
	var rows: Array = []
	for id in list:
		var f: Dictionary = list[id].ficha.duplicate(true)
		f["x"] = list[id].st.x
		f["z"] = list[id].st.z
		rows.append(f)
	var p: Array = []
	for id in pets:
		var m: NpcPet = pets[id]
		p.append({"id": m.id, "kind": m.kind, "x": m.home.x, "z": m.home.y, "dueno": m.owner_name})
	return {"next": _next, "list": rows, "plantones": plantones.duplicate(), "mascotas": p,
		"pueblos": _villages_done.duplicate()}

func _restore(saved: Dictionary) -> void:
	for f in saved.get("list", []):
		_add(f.duplicate(true), Vector2(f["x"], f["z"]))
	_next = maxi(_next, int(saved.get("next", 1)))
	plantones = saved.get("plantones", {}).duplicate()
	_villages_done = saved.get("pueblos", {}).duplicate()
	for m in saved.get("mascotas", []):
		var pet := spawn_pet(m["kind"], Vector2(m["x"], m["z"]))
		pet.owner_name = m.get("dueno", "")

## Completa una ficha (la de un pueblo puede traer solo nombre y oficio).
func normalizar(src: Dictionary) -> Dictionary:
	var f := src.duplicate(true)
	if String(f.get("id", "")) == "" or list.has(f["id"]):
		f["id"] = "npc_%03d" % _next
		_next += 1
	if String(f.get("nombre", "")) == "":
		var used: Array = list.values().map(func(n): return n.display_name)
		var names: Array = data["nombres"].filter(func(x): return not x in used)
		if names.is_empty():
			names = data["nombres"]
		f["nombre"] = names[randi() % names.size()]
	if not data["oficios"].has(f.get("oficio", "")):
		f["oficio"] = "vecino"
	f["nivel"] = clampi(int(f.get("nivel", 1)), 1, 3)
	if not f.has("rasgos"):
		var all: Array = data["rasgos"].duplicate()
		all.shuffle()
		f["rasgos"] = all.slice(0, 2)
	f["sueldo"] = int(f.get("sueldo", sueldo_base(f["nivel"])))
	var n := NpcNeeds.nueva()
	n.merge(f.get("necesidades", {}), true)
	f["necesidades"] = n
	if not f.has("turno"):
		f["turno"] = "vecino" if f.get("vecino", false) else "dia"
	var r := NpcRoutine.normalizar(f.get("rutina", []))
	f["rutina"] = r if not r.is_empty() else NpcRoutine.de_turno(f["turno"], f["rasgos"])
	for k in [["cama", null], ["zona", null], ["cofre", null], ["entrega", null], ["estado", "ocio"], ["pueblo", ""]]:
		if not f.has(k[0]):
			f[k[0]] = k[1]
	for k in ["cama", "cofre", "entrega"]:
		if f[k] is Array:
			f[k] = Vector2i(int(f[k][0]), int(f[k][1]))
	if f["zona"] != null and not f["zona"] is Array:
		f["zona"] = null
	if not f.has("equipo"):
		f["equipo"] = {}
	if not f.has("bolsa"):
		f["bolsa"] = {}
	if not f.has("dia_pago"):
		f["dia_pago"] = world.clock.day()
	return f

func _add(src: Dictionary, at: Vector2) -> NPC:
	var f := normalizar(src)
	var num := String(f["id"]).get_slice("_", 1)
	if num.is_valid_int():
		_next = maxi(_next, int(num) + 1)
	var n := NPC.new()
	n.setup(self, f)
	list[n.npc_id] = n
	world.add_child(n)
	Movement.place(world.wg, n.st, at.x, at.y)
	n.st.y = world.building.floor_h(at.x, at.y, n.st.y, n.st.y)
	n.state = f["estado"]
	n.last_t = world.game_time
	n.think_t = randf() * float(mundo("piensa_s"))       # escalonados
	n.far_t = randf() * float(mundo("resumen_s"))
	cambiada(n)
	return n

## Crea a una persona sin comprobar nada (pueblos, pruebas).
func crear(ficha: Dictionary, at: Vector2) -> NPC:
	_check_world()
	return _add(ficha, at)

# ------------------------------------------------------------------ pueblos y contratar
## Habitantes de un pueblo. La primera vez, con `homes` (casillas), crea uno por casa.
func residents(village_id: Variant, homes: Array = []) -> Array:
	_check_world()
	if multiplayer.is_server() and not homes.is_empty() and not _villages_done.has(str(village_id)):
		_villages_done[str(village_id)] = true
		var i := 0
		for h in homes:
			_add({"vecino": true, "pueblo": str(village_id), "cama": Vector2i(int(h.x), int(h.y))}, Vector2(h.x + 0.5, h.y + 1.5))
			if i % 4 == 1:
				spawn_pet("dog" if i % 8 == 1 else "cat", Vector2(h.x + 1.5, h.y + 0.5))
			i += 1
	return list.values().filter(func(n): return n.ficha.get("vecino", false) and n.ficha.get("pueblo", "") == str(village_id))

## Camas puestas bajo techo que no son de nadie, las más cercanas a `at` primero.
func camas_libres(at: Vector2) -> Array:
	var used := {}
	for id in list:
		if not list[id].ficha.get("vecino", false) and list[id].ficha["cama"] != null:
			used[list[id].ficha["cama"]] = true
	for name in world.rest.beds:
		used[world.rest.beds[name]] = true
	var res: Array = []
	for e in world.all_buildings():
		if e[1]["type"] in BEDS and not used.has(e[0]) and not world.building.room_at(e[0]).is_empty():
			res.append(e[0])
	res.sort_custom(func(p, q): return Vector2(p).distance_squared_to(at) < Vector2(q).distance_squared_to(at))
	return res

## "" = contratada; si no, el motivo. Se presenta junto a quien la contrata y se va a su cama.
func hire(ficha: Dictionary, peer: int) -> String:
	if not multiplayer.is_server() or not _check_world():
		return "No se puede ahora"
	var pos: Variant = world._player_pos(peer)
	if pos == null:
		return "No hay nadie que contrate"
	var id := String(ficha.get("id", ""))
	if id != "" and list.has(id) and not list[id].ficha.get("vecino", false):
		return "Ya trabaja contigo"
	if not String(ficha.get("oficio", "")) in JOBS:
		return "No tiene un oficio conocido"
	var beds := camas_libres(pos)
	if beds.is_empty():
		return "Necesitas una cama libre bajo techo"
	var f := ficha.duplicate(true)
	f.erase("vecino")
	f.erase("rutina")
	f["turno"] = "dia"
	f["cama"] = beds[0]
	f["cofre"] = null
	f["zona"] = null
	f["dia_pago"] = world.clock.day()
	if list.has(id):
		_remove(list[id])
	var n := _add(f, pos + Vector2(0.9, 0.0))
	world._bc("cl_msg", ["%s (%s) se ha unido a tu gente." % [n.display_name, oficio(n.job)["nombre"].to_lower()]])
	return ""

func dismiss(id: String, why: String = "") -> void:
	var n: NPC = list.get(id)
	if n == null:
		return
	var at := n.combat_pos()
	for item in n.ficha["bolsa"]:      # no se lleva lo tuyo
		world._scatter(item, int(n.ficha["bolsa"][item]), at)
	var tool: Dictionary = n.ficha["equipo"].get("herramienta", {})
	if not tool.is_empty():
		world.spawn_drop(tool["id"], 1, at, int(tool.get("d", -1)))
	gone.append([n.display_name, why])
	world._bc("cl_msg", ["%s se marcha%s." % [n.display_name, "" if why == "" else ": " + why]])
	_remove(n)

func _remove(n: NPC) -> void:
	var id := n.npc_id
	_close_door(n, true)
	list.erase(id)
	_dirty.erase(id)
	_sent.erase(id)
	_free(n)
	if world._has_remote():
		cl_gone.rpc(id)
	changed.emit()

func spawn_pet(kind: String, at: Vector2) -> NpcPet:
	var m := NpcPet.new()
	m.setup(self, _next_pet, kind)
	_next_pet += 1
	pets[m.id] = m
	world.add_child(m)
	Movement.place(world.wg, m.st, at.x, at.y)
	m.home = at
	m.goal = at
	return m

# ------------------------------------------------------------------ consultas
## Persona a mano de (x, z), o null.
func near(x: float, z: float, r: float = 2.0) -> NPC:
	var best: NPC = null
	var bd := r
	for id in list:
		var dist: float = list[id].combat_pos().distance_to(Vector2(x, z))
		if dist < bd:
			bd = dist
			best = list[id]
	return best

func pet_near(x: float, z: float, r: float = 1.4) -> NpcPet:
	for id in pets:
		if pets[id].combat_pos().distance_to(Vector2(x, z)) < r:
			return pets[id]
	return null

func centro(n: NPC) -> Vector2:
	var z: Variant = n.ficha["zona"]
	if z != null:
		return Vector2((z[0] + z[2]) * 0.5 + 0.5, (z[1] + z[3]) * 0.5 + 0.5)
	var c: Variant = n.ficha["cama"]
	return Vector2(c.x + 0.5, c.y + 0.5) if c != null else n.combat_pos()

func zona(n: NPC) -> Array:
	var z: Variant = n.ficha["zona"]
	if z != null:
		return z
	var c := centro(n)
	var r := int(mundo("zona_radio"))
	return [floori(c.x) - r, floori(c.y) - r, floori(c.x) + r, floori(c.y) + r]

func cofres(n: NPC) -> Array:
	var res: Array = []
	if n.ficha["cofre"] != null and world.get_bld(n.ficha["cofre"]).get("type", "") == "cofre":
		res.append(n.ficha["cofre"])
	for t in NpcStore.edificios(world, "cofre", centro(n), float(mundo("cofre_m"))):
		if not t in res:
			res.append(t)
	return res

func cofre_de(n: NPC) -> Variant:
	var c := cofres(n)
	return null if c.is_empty() else c[0]

func entrega_de(n: NPC) -> Variant:
	var t: Variant = n.ficha["entrega"]
	return t if t != null and world.get_bld(t).get("type", "") == "cofre" else cofre_de(n)

func cofre_con(n: NPC, item: String) -> Variant:
	for t in cofres(n):
		if NpcStore.contar(NpcStore.cofre(world, t), item) > 0:
			return t
	return null

## ["casa"|"barraca"|"", camas en la sala] de su cama.
func vivienda(n: NPC) -> Array:
	var bed: Variant = n.ficha["cama"]
	if n.ficha.get("vecino", false):
		return ["casa", 1]
	if bed == null or not world.get_bld(bed).get("type", "") in BEDS:
		return ["", 0]
	var c: Array = _rooms.get(bed, [])
	if c.is_empty() or absf(world.game_time - float(c[2])) > 5.0:
		var room := world.building.room_at(bed)
		var beds := 0
		for t in room:
			beds += int(world.get_bld(t).get("type", "") in BEDS)
		c = ["" if room.is_empty() else ("barraca" if beds > 1 else "casa"), beds, world.game_time]
		_rooms[bed] = c
	return [c[0], c[1]]

## [estado del tiempo, grados] de la zona (se recalcula cada pocos segundos).
func clima(at: Vector2) -> Array:
	var k := Vector2i(floori(at.x / 64.0), floori(at.y / 64.0))
	var c: Array = _clima.get(k, [])
	if c.is_empty() or absf(world.game_time - float(c[2])) > 5.0:
		c = [world.sky.state(at.x, at.y), world.sky.temperature(at.x, at.y), world.game_time]
		_clima[k] = c
	return c

func _bajo_techo(at: Vector2) -> bool:
	var t := Vector2i(floori(at.x), floori(at.y))
	for h in range(1, Building.MAX_H + 1):
		if world.building.get_block(Vector3i(t.x, h, t.y)).get("p", "") in Building.ROOFS:
			return true
	return false

func _fuegos(at: Vector2, r: float) -> Array:
	var res: Array = []
	for type in ["fogata", "brasero"]:
		res.append_array(NpcStore.edificios(world, type, at, r))
	return res

# ------------------------------------------------------------------ avisos y ficha
func avisar(text: String, key: String) -> void:
	if world.game_time - float(_said.get(key, -INF)) < 600.0:
		return
	_said[key] = world.game_time
	world._bc("cl_msg", [text])

func cambiada(n: NPC) -> void:
	_dirty[n.npc_id] = true

func curar(n: NPC, hp: float) -> void:
	var need: Dictionary = n.ficha["necesidades"]
	need["salud"] = minf(100.0, float(need["salud"]) + hp)
	if n.state == "caido":
		n.state = "herido"
		n.down_t = 0.0
	cambiada(n)

func herir(n: NPC, hp: float) -> void:
	var need: Dictionary = n.ficha["necesidades"]
	need["salud"] = maxf(0.0, float(need["salud"]) - hp)
	cambiada(n)

# ------------------------------------------------------------------ plantones y herramientas
func replantar(t: Vector2i) -> void:
	plantones[t] = world.game_time + float(mundo("rebrote_s"))

func plantones_en(z: Array) -> int:
	var n := 0
	for t in plantones:
		n += int(t.x >= z[0] and t.x <= z[2] and t.y >= z[1] and t.y <= z[3])
	return n

func _brotar() -> void:
	for t in plantones.keys():
		if world.game_time < float(plantones[t]):
			continue
		var p := world.prop_info(t)
		if not p.is_empty() and world._regrow_blocked(p):
			continue
		plantones.erase(t)
		var d: Variant = world._d(world.chunk_of(t))
		if d != null and d["rm"].has(t):
			d["rm"].erase(t)
			d["hits"].erase(t)
			world._bc("cl_regrow", [t.x, t.y])

## Desgaste de la herramienta de la persona.
func gastar(n: NPC) -> void:
	var tool: Dictionary = n.ficha["equipo"].get("herramienta", {})
	if tool.has("d"):
		tool["d"] = int(tool["d"]) - 1
		if tool["d"] <= 0:
			n.ficha["equipo"].erase("herramienta")
			avisar("A %s se le ha roto: %s." % [n.display_name, Economy.name_of(tool["id"]).to_lower()], n.npc_id + "rota")

# ------------------------------------------------------------------ bucle
func tick(dt: float) -> void:
	if _check_world() and not frozen:
		step(dt)

## Anfitrión: un paso de la simulación.
func step(dt: float) -> void:
	_paths = 0
	var players: Array = [] if world.players_root == null else world.players_root.get_children()
	var day := world.clock.day()
	if day != _day:
		_day = day
		_pagar(day)
	var near_m := float(mundo("cerca_m"))
	for id in list.keys():
		var n: NPC = list.get(id)
		if n == null:
			continue
		var close := false
		for p in players:
			if Vector2(p.px - n.st.x, p.pz - n.st.z).length() < near_m:
				close = true
				break
		n.near = close
		if close:
			n.think_t -= dt
			if n.think_t <= 0.0:
				n.think_t += float(mundo("piensa_s"))
				_pensar(n)
			if list.has(id) and not _en_grupo(n):
				_mover(n, dt)
		elif not _en_grupo(n):
			n.far_t -= dt
			if n.far_t <= 0.0:
				n.far_t += float(mundo("resumen_s"))
				_resumen(n)
	for id in pets:
		pets[id].step(dt)
	_info_t += dt
	if _info_t >= 1.0:
		_info_t = 0.0
		_brotar()
		_send_fichas()
	_net_t += dt
	if _net_t >= 1.0 / float(mundo("red_hz")):
		_net_t = 0.0
		_send_rows()

## En un escuadrón con órdenes la mueve world.squads (el guardia que pelea solo, no).
func _en_grupo(n: NPC) -> bool:
	return n.squad != 0 and not world.squads.list.get(n.squad, {}).get("auto", false)

func _pagar(day: int) -> void:
	for id in list.keys():
		var n: NPC = list[id]
		if n.ficha.get("vecino", false):
			continue
		var days := day - int(n.ficha["dia_pago"])
		if days <= 0:
			continue
		n.ficha["dia_pago"] = day
		var need: Dictionary = n.ficha["necesidades"]
		need["paga_debida"] = int(need["paga_debida"]) + days
		cobrar(n)
		cambiada(n)

## Saca de las cajas de sueldos todos los días que se le deban y alcancen.
func cobrar(n: NPC) -> void:
	var need: Dictionary = n.ficha["necesidades"]
	var pay := int(n.ficha["sueldo"])
	for t in NpcStore.edificios(world, "caja_sueldos", centro(n), float(mundo("caja_m"))):
		var have := NpcStore.monedas(world.get_bld(t))
		var days := mini(int(need["paga_debida"]), have / maxi(pay, 1))
		if days > 0:
			NpcStore.poner_monedas(world, t, have - days * pay)
			need["paga_debida"] = int(need["paga_debida"]) - days
	if int(need["paga_debida"]) > 0:
		avisar("A %s se le deben %d días de sueldo: faltan monedas en la caja." % [n.display_name, need["paga_debida"]], n.npc_id + "paga")

# ------------------------------------------------------------------ decidir
func _contexto(n: NPC) -> Dictionary:
	var home := vivienda(n)
	var at := n.combat_pos()
	var bed: Variant = n.ficha["cama"]
	var in_bed: bool = home[0] != "" and bed != null and (not n.near or at.distance_to(Vector2(bed.x + 0.5, bed.y + 0.5)) < 1.8)
	var cold := false
	var w := clima(at)
	if float(w[1]) < float(mundo("frio_grados")) and not _bajo_techo(at):
		cold = _fuegos(at, float(mundo("fuego_m"))).is_empty()
	return {"actividad": n.actividad, "en_cama": in_bed, "cama": home[0], "camas_sala": home[1], "frio": cold,
		"trabajando": n.state == "trabajar",
		"comedor": not NpcStore.edificios(world, "mesa_comedor", centro(n), float(mundo("comedor_m"))).is_empty()}

## Necesidades, pago y marcha. false = se ha ido (o ha muerto).
func _vivir(n: NPC) -> bool:
	var gt := world.game_time
	var h := clampf((gt - n.last_t) * 24.0 / Clock.DAY_S, 0.0, 12.0)
	n.last_t = gt
	if h <= 0.0:
		return true
	if n.ficha.get("vecino", false):
		if n.state == "caido":          # los vecinos no mueren: se levantan solos
			n.down_t += h * Clock.DAY_S / 24.0
			if n.down_t >= float(mundo("levanta_h")) * Clock.DAY_S / 24.0:
				curar(n, 35.0)
		return true
	NpcNeeds.avanzar(n.ficha, h, _contexto(n))
	var need: Dictionary = n.ficha["necesidades"]
	cambiada(n)
	if n.state == "caido":
		n.down_t += h * Clock.DAY_S / 24.0
		if world.difficulty == "dura" and n.down_t >= float(mundo("rescate_s")):
			for id in list:
				list[id].ficha["susto"] = 24.0
			world._bc("cl_msg", ["%s ha muerto: nadie llegó a rescatarlo." % n.display_name])
			gone.append([n.display_name, "muerte"])
			_remove(n)
			return false
		if world.difficulty != "dura" and n.down_t >= float(mundo("levanta_h")) * Clock.DAY_S / 24.0:
			curar(n, 35.0)
	elif float(need["salud"]) <= 0.0:
		n.state = "caido"
		n.down_t = 0.0
		n.tarea = {}
		world._bc("cl_msg", ["¡%s ha caído!" % n.display_name])
	if int(need["paga_debida"]) > 0:
		cobrar(n)
	var why := NpcNeeds.motivo_de_marcha(n.ficha)
	if why != "":
		dismiss(n.npc_id, why)
		return false
	return true

## Qué le toca hacer ahora: peligro, salud, hambre o sueño extremos, clima, rutina.
func _decidir(n: NPC) -> String:
	var need: Dictionary = n.ficha["necesidades"]
	var c: Dictionary = data["necesidades"]
	if n.state == "caido":
		return "caido"
	if _en_grupo(n):
		return "pelear"
	if world.alarm.refuge_of(n) != null:
		return "refugiarse"
	var brave: bool = n.job == "guardia" or "valiente" in n.ficha["rasgos"]
	var reach := float(mundo("guardia_ve_m" if brave else "peligro_m"))
	if n.ficha.get("rol", "") == "vigia" and not world.alarm.active():
		reach = 3.0          # su trabajo es avisar, no salir a su encuentro
	if world.enemies.near(n.combat_pos(), reach):
		return "pelear" if n.job == "guardia" else "refugiarse"
	if n.ficha.get("vecino", false):
		if String(clima(n.combat_pos())[0]) in mundo("clima_refugio"):
			return "refugiarse"
		return NpcRoutine.tramo(n.ficha["rutina"], world.hora)[1]
	if float(need["salud"]) < float(c["salud_grave"]):
		return "herido"
	if float(need["hambre"]) < float(c["hambre_urgente"]):
		return "comer"
	if float(need["descanso"]) < float(c["sueno_urgente"]):
		return "dormir"
	var w := clima(n.combat_pos())
	if String(w[0]) in mundo("clima_refugio"):
		return "refugiarse"
	var act: String = NpcRoutine.tramo(n.ficha["rutina"], world.hora)[1]
	if act == "dormir" or act == "comer":
		return act
	if float(w[1]) < float(mundo("frio_grados")) and act == "ocio":
		return "fuego"
	if act == "trabajar" and float(need["animo"]) < float(data["animo"]["se_niega"]):
		n.problema("se niega a trabajar: está harto")
		return "ocio"
	return act

func _pensar(n: NPC) -> void:
	if not _vivir(n):
		return
	var act := _decidir(n)
	if act != n.actividad:
		n.actividad = act
		n.tarea = {}
		n.path = []
		n.path_to = null
		n.retry_t = 0.0
		if act != "trabajar":
			n.ficha["haciendo"] = ""
		if n.ficha.get("problema", "").begins_with("se niega") and act == "trabajar":
			n.problema("")
	n.dest = null if act in ["trabajar", "pelear", "caido"] else _destino(n, act)

## Casilla a la que ir para hacer `act`, o null.
func _destino(n: NPC, act: String) -> Variant:
	var bed: Variant = n.ficha["cama"]
	if act == "refugiarse" and world.alarm.refuge_of(n) != null:
		return world.alarm.refuge_of(n)
	match act:
		"dormir", "herido", "refugiarse":
			return bed
		"comer":
			if int(n.ficha.get("comido", -1)) == _turno_comida(n) and float(n.ficha["necesidades"]["hambre"]) >= float(data["necesidades"]["hambre_urgente"]):
				return _destino(n, "ocio")
			if n.ficha.get("vecino", false):
				return bed
			for t in cofres(n):
				if NpcStore.comida(NpcStore.cofre(world, t)) != "":
					return t
			return cofre_de(n)
		"fuego", "ocio":
			var fires := _fuegos(centro(n), float(mundo("cofre_m")))
			if not fires.is_empty():
				var f: Vector2i = fires[0]
				return f + Building.DIR4[hash(n.npc_id) % 4]
			return bed + Vector2i(0, 1) if bed != null else null
	return null

func _turno_comida(n: NPC) -> int:
	return world.clock.day() * 24 + int(NpcRoutine.tramo(n.ficha["rutina"], world.hora)[0])

func comer(n: NPC, chest: Variant) -> void:
	var food := ""
	if chest != null:
		food = NpcStore.comida(NpcStore.cofre(world, chest))
	if food == "" or not NpcStore.sacar(world, chest, {food: 1}):
		n.problema("no hay comida")
		return
	var need: Dictionary = n.ficha["necesidades"]
	need["hambre"] = minf(100.0, float(need["hambre"]) + float(data["necesidades"]["comida"]))
	n.ficha["comido"] = _turno_comida(n)
	n.ficha["comidas"] = int(n.ficha.get("comidas", 0)) + 1
	if n.ficha.get("problema", "") == "no hay comida":
		n.problema("")
	cambiada(n)

## El trabajo siguiente: primero entregar la carga y tener herramienta.
func _siguiente(n: NPC) -> Dictionary:
	if not _jobs.has(n.job):
		return {}
	var total := Eco.total(n.ficha["bolsa"])
	if total >= int(mundo("carga")):
		var out: Variant = entrega_de(n)
		if out == null:
			return NpcJob.falta("un cofre donde dejar lo que trae")
		return NpcJob.hacer(out, 3.0, func():
			if not NpcStore.meter(world, out, n.ficha["bolsa"]):
				n.problema("el cofre de entrega está lleno"), "interact", "entregando")
	var need := String(oficio(n.job)["herramienta"])
	var tool: Dictionary = n.ficha["equipo"].get("herramienta", {})
	if need != "" and not Economy.tool_of(tool.get("id", "")).get("tipo", "") in need.split("|"):
		for t in cofres(n):
			var found := NpcStore.herramienta(world, t, need)
			if not found.is_empty():
				return NpcJob.hacer(t, 2.0, func():
					var again := NpcStore.herramienta(world, t, need)
					if not again.is_empty():
						n.ficha["equipo"]["herramienta"] = NpcStore.sacar_casilla(world, t, again["i"])
						cambiada(n), "interact", "cogiendo herramientas")
		return NpcJob.falta("falta herramienta: " + need.replace("|", " o "))
	var res: Dictionary = _jobs[n.job].tarea(n)
	if res.is_empty() and total > 0 and entrega_de(n) != null:
		var out2: Variant = entrega_de(n)
		return NpcJob.hacer(out2, 3.0, func(): NpcStore.meter(world, out2, n.ficha["bolsa"]), "interact", "entregando")
	return res

func _terminar(n: NPC) -> void:
	var fn: Callable = n.tarea["fn"]
	n.tarea = {}
	fn.call()
	n.ficha["tareas"] = int(n.ficha.get("tareas", 0)) + 1
	cambiada(n)

func _quejarse(n: NPC, what: String) -> void:
	n.problema(what if what.begins_with("falta") or what.begins_with("el ") else "falta " + what)

# ------------------------------------------------------------------ moverse y actuar
func _estado(n: NPC, s: String) -> void:
	if n.state != s:
		n.state = s
		n.ficha["estado"] = s
		cambiada(n)

func _mover(n: NPC, dt: float) -> void:
	n.moving = false
	n.anim = "idle"
	n.retry_t = maxf(0.0, n.retry_t - dt)
	_close_door(n, false)
	if n.state == "caido":
		return
	var act := n.actividad
	if act != "pelear" and n.squad != 0:
		world.squads.release(n)
	if act == "pelear":
		_pelear(n, dt)
		return
	var dest: Variant = n.dest
	if act == "trabajar":
		if n.tarea.is_empty():
			if n.retry_t > 0.0:
				_estado(n, "trabajar")
				return
			var t := _siguiente(n)
			if t.has("falta"):
				_quejarse(n, t["falta"])
				n.ficha["haciendo"] = ""
				n.retry_t = 5.0
				_estado(n, "trabajar")
				return
			if t.is_empty():
				n.retry_t = 5.0
				n.problema("")
				_estado(n, "trabajar")
				return
			n.problema("")
			n.tarea = t
			n.work_t = 0.0
			n.ficha["haciendo"] = t["texto"]
			cambiada(n)
		dest = n.tarea["t"]
	var shown := "ocio" if act == "fuego" else act
	if dest != null and not _andar(n, dest, dt, act == "refugiarse"):
		_estado(n, "refugiarse" if act == "refugiarse" else "ir")
		return
	_estado(n, shown)
	match act:
		"trabajar":
			n.anim = n.tarea["anim"]
			n.work_t += dt * NpcNeeds.eficacia(n.ficha)
			if n.work_t >= float(n.tarea["s"]):
				_terminar(n)
		"comer":
			var hungry := float(n.ficha["necesidades"]["hambre"])
			if not n.ficha.get("vecino", false) and (int(n.ficha.get("comido", -1)) != _turno_comida(n) or hungry < float(data["necesidades"]["hambre_urgente"])):
				n.anim = "eat"
				if n.retry_t <= 0.0:
					n.retry_t = 6.0
					comer(n, cofre_de(n) if dest == null or world.get_bld(dest).get("type", "") != "cofre" else dest)

## Avanza hacia `dest` (o su lado). true = ha llegado.
func _andar(n: NPC, dest: Vector2i, dt: float, run: bool) -> bool:
	var here := Vector2i(floori(n.st.x), floori(n.st.z))
	if n.path_to != dest:
		if n.retry_t > 0.0 and n.path_to == null:
			return false
		if _paths >= int(mundo("rutas_por_tick")):
			return false
		_paths += 1
		var p := NpcPath.buscar(world, here, dest)
		if p.is_empty():
			n.vetar(dest)
			n.problema("no puede llegar")
			n.tarea = {}
			n.retry_t = 5.0
			return false
		if n.ficha.get("problema", "") == "no puede llegar":
			n.problema("")
		n.path = [] if p == [here] else p
		n.path_to = dest
	if n.path.is_empty():
		var v := Vector2(dest.x + 0.5, dest.y + 0.5) - n.combat_pos()
		if v.length() > 2.3:          # lo han movido: buscar otra vez
			n.path_to = null
			return false
		if v.length() > 0.1:
			n.yaw = atan2(v.x, v.y)
		return true
	var next: Vector2i = n.path[0]
	if NpcPath.coste(world, next) <= 0.0:       # el camino ha cambiado
		n.path_to = null
		return false
	_open_door(n, next)
	var target := Vector2(next.x + 0.5, next.y + 0.5)
	var v := target - n.combat_pos()
	var sp := float(mundo("correr" if run else "andar")) * world.sky.move_mult(n.st.x, n.st.z, v.normalized())
	var move := sp * dt
	if v.length() <= move:
		n.st.x = target.x
		n.st.z = target.y
		n.path.pop_front()
	else:
		var u := v.normalized() * move
		n.st.x += u.x
		n.st.z += u.y
	n.st.y = world.building.floor_h(n.st.x, n.st.z, n.st.y, world.wg.ground_h(n.st.x, n.st.z))
	n.yaw = atan2(v.x, v.y)
	n.moving = true
	n.anim = "run" if run else "walk"
	return false

func _open_door(n: NPC, t: Vector2i) -> void:
	var k := Vector3i(t.x, 0, t.y)
	var b := world.building.get_block(k)
	var gate := world.get_bld(t)
	if b.get("p", "") == "puerta" and not b.get("o", false):
		_close_door(n, true)
		_set_door(k, true)
		n.door = t
	elif gate.get("type", "") == "cancela" and not gate.get("o", false):
		_close_door(n, true)
		gate["o"] = true
		world.animals.pens.invalidate()
		world._bc("cl_bld", [t.x, t.y, gate])
		n.door = t

func _set_door(k: Vector3i, open: bool) -> void:
	for i in Building.DOOR_H:
		var c := k + Vector3i(0, i, 0)
		var b := world.building.get_block(c).duplicate()
		if not b.is_empty():
			b["o"] = open
			world._bc_blk(c, b)

## Cierra tras de sí la puerta que abrió, salvo que haya alguien en el hueco.
func _close_door(n: NPC, now: bool) -> void:
	if n.door == null:
		return
	var t: Vector2i = n.door
	var c := Vector2(t.x + 0.5, t.y + 0.5)
	if not now and n.combat_pos().distance_to(c) < 1.3:
		return
	for p in (world.players_root.get_children() if world.players_root != null else []):
		if c.distance_to(Vector2(p.px, p.pz)) < 0.9:
			return
	for id in list:
		var o: NPC = list[id]
		if o != n and c.distance_to(o.combat_pos()) < 0.9:
			return
	n.door = null
	var k := Vector3i(t.x, 0, t.y)
	if world.building.get_block(k).get("p", "") == "puerta":
		_set_door(k, false)
		return
	var gate := world.get_bld(t)
	if gate.get("type", "") == "cancela":
		gate["o"] = false
		world.animals.pens.invalidate()
		world._bc("cl_bld", [t.x, t.y, gate])

## El guardia que pelea solo usa la misma táctica que cualquier grupo (world.squads).
func _pelear(n: NPC, dt: float) -> void:
	_estado(n, "pelear")
	world.squads.act(n, dt)

## Anfitrión: golpe recibido. Cae, pero un golpe no mata (ni toca a niños, caídos o rendidos).
func golpear(n: NPC, dmg: float, from: Vector2) -> void:
	if not multiplayer.is_server() or dmg <= 0.0 or not n.targetable():
		return
	if n.squad != 0:
		dmg = world.squads.defend(n, dmg, from)
	var armor := 0.0
	var wear: Dictionary = oficio(n.job)["equipo"]
	armor += float({"leather": 0.2, "chain": 0.35, "plate": 0.5}.get(wear.get("body", ""), 0.0))
	armor += 0.1 if wear.get("head", "") == "helmet" else 0.0
	herir(n, dmg * (1.0 - armor))
	if float(n.ficha["necesidades"]["salud"]) <= 0.0:
		_estado(n, "caido")
		n.down_t = 0.0
		n.tarea = {}
		n.path = []
		n.actividad = "caido"
		n.anim = "idle"
		n.moving = false
		world._bc("cl_msg", ["¡%s ha caído!" % n.display_name])

# ------------------------------------------------------------------ resumidas (lejos de todos)
func _resumen(n: NPC) -> void:
	var elapsed := clampf(world.game_time - n.last_t, 0.0, 720.0)
	_close_door(n, true)
	if not _vivir(n):
		return
	var act := _decidir(n)
	n.actividad = act
	n.path = []
	n.path_to = null
	n.tarea = {}
	n.moving = false
	if act == "caido":
		return
	_estado(n, "ocio" if act == "fuego" else act)
	if n.ficha.get("vecino", false):
		return
	var at: Variant = null
	if act == "trabajar":
		var budget := float(n.ficha.get("resto", 0.0)) + elapsed * NpcNeeds.eficacia(n.ficha)
		for i in int(mundo("tareas_resumen")):
			var t := _siguiente(n)
			if t.has("falta"):
				_quejarse(n, t["falta"])
				budget = 0.0
				break
			if t.is_empty():
				budget = 0.0
				break
			var cost := float(t["s"]) + float(mundo("camino_resumen_s"))
			if budget < cost:
				break
			budget -= cost
			n.problema("")
			at = t["t"]
			n.tarea = t
			# al terminar se mira desde dónde se hizo (curar, cazar)
			_colocar(n, t["t"])
			_terminar(n)
		n.ficha["resto"] = minf(budget, 300.0)
	else:
		at = _destino(n, act)
		if act == "comer" and int(n.ficha.get("comido", -1)) != _turno_comida(n):
			comer(n, at if at != null and world.get_bld(at).get("type", "") == "cofre" else cofre_de(n))
	if at != null:
		_colocar(n, at)
	if world._has_remote():
		cl_place.rpc(_row(n))

## Deja a la persona junto a la casilla sin caminar (solo resumidas).
func _colocar(n: NPC, t: Vector2i) -> void:
	var spot := t
	if NpcPath.coste(world, t) <= 0.0:
		for d in NpcPath.DIRS:
			if NpcPath.coste(world, t + d) > 0.0:
				spot = t + d
				break
	Movement.place(world.wg, n.st, spot.x + 0.5, spot.y + 0.5)

# ------------------------------------------------------------------ red
func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func _row(n: NPC) -> Array:
	return [n.npc_id, n.st.x, n.st.y, n.st.z, n.yaw, n.state, n.anim, n.moving]

func _send_rows() -> void:
	if not world._has_remote():
		return
	var rows: Array = []
	for id in list:
		if list[id].near:          # las resumidas solo se mandan cuando se mueven (cl_place)
			rows.append(_row(list[id]))
		if rows.size() == 10:      # que cada paquete quepa en uno de red
			cl_rows.rpc(rows, [])
			rows = []
	var p: Array = []
	for id in pets:
		p.append(pets[id].row())
		if p.size() == 10:
			cl_rows.rpc([], p)
			p = []
	if not rows.is_empty() or not p.is_empty():
		cl_rows.rpc(rows, p)

func _send_fichas() -> void:
	if _dirty.is_empty():
		return
	for id in _dirty:
		if list.has(id) and world._has_remote():
			var f := _ficha_red(list[id])
			if f.hash() != _sent.get(id, 0):
				_sent[id] = f.hash()
				cl_ficha.rpc(f)
	_dirty.clear()
	changed.emit()

## La ficha que ven los clientes: sin el plano entero y con las necesidades en enteros.
func _ficha_red(n: NPC) -> Dictionary:
	var f := n.ficha.duplicate()
	f["plano_n"] = f.get("plano", {}).size()
	for k in ["plano", "resto", "horas_mal", "susto"]:
		f.erase(k)
	var need: Dictionary = f["necesidades"].duplicate()
	for k in need:
		need[k] = int(need[k])
	f["necesidades"] = need
	return f

## Al entrar un jugador.
func join(peer: int) -> void:
	if not _check_world() or peer == multiplayer.get_unique_id():
		return
	for id in list:
		cl_ficha.rpc_id(peer, _ficha_red(list[id]))
		cl_place.rpc_id(peer, _row(list[id]))
	for id in pets:
		cl_rows.rpc_id(peer, [], [pets[id].row()])

@rpc("authority", "call_remote", "reliable")
func cl_ficha(f: Dictionary) -> void:
	if not _check_world():
		return
	var n: NPC = list.get(f["id"])
	if n == null:
		n = NPC.new()
		n.setup(self, f)
		list[n.npc_id] = n
		world.add_child(n)
	else:
		n.ficha = f
	n.state = f["estado"]
	changed.emit()

@rpc("authority", "call_remote", "unreliable_ordered")
func cl_rows(rows: Array, p: Array) -> void:
	if not _check_world():
		return
	for r in rows:
		var n: NPC = list.get(r[0])
		if n != null:
			n.st.x = r[1]
			n.st.y = r[2]
			n.st.z = r[3]
			n.yaw = r[4]
			n.state = r[5]
			n.anim = r[6]
			n.moving = r[7]
	for r in p:
		var m: NpcPet = pets.get(r[0])
		if m == null:
			m = NpcPet.new()
			m.setup(self, r[0], r[1])
			pets[m.id] = m
			world.add_child(m)
		m.st.x = r[2]
		m.st.y = r[3]
		m.st.z = r[4]
		m.yaw = r[5]
		m.moving = r[6]
		m.owner_name = r[7]

@rpc("authority", "call_remote", "reliable")
func cl_place(row: Array) -> void:
	cl_rows([row], [])

@rpc("authority", "call_remote", "reliable")
func cl_gone(id: String) -> void:
	var n: NPC = list.get(id)
	if n != null:
		list.erase(id)
		_free(n)
		changed.emit()

## Ajustes desde la ficha. `what`: oficio, rol, turno, sueldo, zona, cofre, entrega, cama, plano, despedir, ayudar.
## Los sitios se toman de donde esté quien lo pide.
@rpc("any_peer", "call_remote", "reliable")
func srv_config(id: String, what: String, arg: String = "") -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server() or not _check_world():
		return
	var peer := world._sender()
	var n: NPC = list.get(id)
	var pos: Variant = world._player_pos(peer)
	if n == null or pos == null or n.ficha.get("vecino", false):
		return
	if arg.length() > 32 or not what in ["oficio", "rol", "turno", "sueldo", "zona", "cofre", "entrega", "cama", "plano", "despedir", "ayudar"]:
		return
	if (peer != 1 or what in ["ayudar", "cofre", "entrega", "cama"]) and n.combat_pos().distance_to(pos) > 40.0:
		world._to(peer, "cl_msg", ["Demasiado lejos."])
		return
	var said := ""
	match what:
		"oficio":
			if arg in JOBS and arg != n.job:
				n.ficha["oficio"] = arg
				var tool: Dictionary = n.ficha["equipo"].get("herramienta", {})
				if not tool.is_empty():        # deja la herramienta del oficio anterior
					world.spawn_drop(tool["id"], 1, n.combat_pos(), int(tool.get("d", -1)))
					n.ficha["equipo"].erase("herramienta")
				said = "Ahora es %s." % oficio(arg)["nombre"].to_lower()
		"turno":
			if NpcRoutine.TURNOS.has(arg):
				n.ficha["turno"] = arg
				n.ficha["rutina"] = NpcRoutine.de_turno(arg, n.ficha["rasgos"])
				said = "Turno: %s." % NpcRoutine.TURNOS[arg].to_lower()
		"sueldo":
			n.ficha["sueldo"] = clampi(int(n.ficha["sueldo"]) + signi(int(arg)), int(sueldo_base(n.ficha["nivel"])), int(data["sueldo_max"]))
		"zona":
			n.ficha["zona"] = zona_en(pos)
			var z: Array = n.ficha["zona"]
			said = "Zona: %d × %d m." % [z[2] - z[0] + 1, z[3] - z[1] + 1]
		"plano":
			n.ficha["plano"] = plano_de(zona(n))
			said = "Plano guardado: %d bloques." % n.ficha["plano"].size()
		"cofre", "entrega":
			var c := NpcStore.edificios(world, "cofre", pos, 4.5)
			if c.is_empty():
				said = "No hay ningún cofre a tu lado."
			else:
				n.ficha[what] = c[0]
				said = "Cofre asignado."
		"cama":
			var free := camas_libres(pos).filter(func(t): return Vector2(t.x + 0.5, t.y + 0.5).distance_to(pos) < 4.5)
			if free.is_empty():
				said = "No hay una cama libre bajo techo a tu lado."
			else:
				n.ficha["cama"] = free[0]
				said = "Cama asignada."
		"rol":
			if arg in ["", "vigia"]:
				n.ficha["rol"] = arg
				said = "Hará de vigía." if arg == "vigia" else "Ya no hace de vigía."
		"ayudar":
			if n.state == "caido" and n.combat_pos().distance_to(pos) < 3.0:
				curar(n, 25.0)
				said = "Lo has puesto en pie."
		"despedir":
			dismiss(id, "lo has despedido")
			return
	n.tarea = {}
	n.path_to = null
	n.cache = {}
	cambiada(n)
	_send_fichas()
	if said != "":
		world._to(peer, "cl_msg", ["%s: %s" % [n.display_name, said]])

## Zona con las estacas clavadas cerca (su rectángulo) o, si hay menos de dos, alrededor del sitio.
func zona_en(pos: Vector2) -> Array:
	var stakes := NpcStore.edificios(world, "estaca", pos, float(mundo("estacas_m")))
	if stakes.size() < 2:
		var r := int(mundo("zona_radio"))
		return [floori(pos.x) - r, floori(pos.y) - r, floori(pos.x) + r, floori(pos.y) + r]
	var lo: Vector2i = stakes[0]
	var hi: Vector2i = stakes[0]
	for t in stakes:
		lo = lo.min(t)
		hi = hi.max(t)
	var m := int(mundo("zona_max")) - 1
	return [lo.x, lo.y, mini(hi.x, lo.x + m), mini(hi.y, lo.y + m)]

## Copia de los bloques que hay en una zona.
func plano_de(z: Array) -> Dictionary:
	var res := {}
	for x in range(int(z[0]), int(z[2]) + 1):
		for y in range(int(z[1]), int(z[3]) + 1):
			for h in range(Building.FLOOR_H, Building.MAX_H + 1):
				var k := Vector3i(x, h, y)
				var b := world.building.get_block(k)
				if not b.is_empty() and not b.has("top"):
					var c := b.duplicate()
					c.erase("o")
					res[k] = c
	return res

## Contratar a alguien de la lista de un pueblo (el anfitrión usa su propia ficha, no la del cliente).
@rpc("any_peer", "call_remote", "reliable")
func srv_hire(village_id: String, index: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var peer := world._sender()
	var v: Variant = world.get("villages")
	if v == null:
		return
	var who: String = world.names.get(peer, "")
	var town: Dictionary = v.by_id(v.id_of(village_id))
	var at: Variant = world._player_pos(peer)
	if peer != 1 and (town.is_empty() or at == null or at.distance_to(town["pos"]) > 250.0):
		return
	var cands: Array = v.candidates(village_id, who)
	if index < 0 or index >= cands.size():
		return
	var why := hire(cands[index], peer)
	if why != "":
		world._to(peer, "cl_msg", [why])
	elif v.has_method("hired"):
		v.hired(village_id, cands[index], who)

@rpc("any_peer", "call_remote", "reliable")
func srv_pet(id: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var peer := world._sender()
	var m: NpcPet = pets.get(id)
	var pos: Variant = world._player_pos(peer)
	if m == null or pos == null or m.combat_pos().distance_to(pos) > 2.5:
		return
	var who: String = world.names.get(peer, "")
	var what := "el perro" if m.kind == "dog" else "el gato"
	if m.owner_name == who:
		m.owner_name = ""
		m.home = m.combat_pos()
		m.goal = m.home
		world._to(peer, "cl_msg", ["Aquí se queda %s." % what])
	else:
		m.owner_name = who
		world._to(peer, "cl_msg", ["Te sigue %s." % what])

## Caja de sueldos: deja las monedas que lleves; si no llevas, recoge las que haya.
func interact_bld(peer: int, t: Vector2i, b: Dictionary) -> bool:
	if not b["type"] in BUILDINGS:
		return false
	if b["type"] != "caja_sueldos":
		return true
	var inv := Inv.norm(world.inv.get_or_add(peer, {}))
	var mine := Inv.count(inv, MONEDA)
	var box := NpcStore.monedas(b)
	if mine > 0:
		world.take(peer, {MONEDA: mine})
		NpcStore.poner_monedas(world, t, box + mine)
		world._to(peer, "cl_msg", ["Caja de sueldos: %d monedas." % (box + mine)])
		for id in list:
			if int(list[id].ficha["necesidades"]["paga_debida"]) > 0:
				cobrar(list[id])
	elif box > 0:
		NpcStore.poner_monedas(world, t, 0)
		world.give(peer, MONEDA, box)
	else:
		world._to(peer, "cl_msg", ["Caja de sueldos vacía: deja monedas para pagar a tu gente."])
	return true

func _process(delta: float) -> void:
	if not _check_world():
		return
	var server := multiplayer.is_server()
	for id in list:
		list[id].draw(delta, server)
	for id in pets:
		pets[id].draw(delta)
