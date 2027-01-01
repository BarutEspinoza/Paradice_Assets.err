# © 2026 Byleem Codex.
class_name Eco
extends Node
## Economía en red (hijo de World, autoridad del servidor): huecos, fabricación con tiempo, pala, cubo,
## edificios de producción, hitos y ayudas de prueba. Los clientes piden por RPC y reciben su inventario.

signal job_changed                      # cliente: fabricación en curso
signal milestone(id: String, t: float)  # cliente: hito conseguido

const QUEUE_MAX := 50
const WORK := ["aserradero", "mina"]        # solo producen con un buey o una vaca sanos y alimentados
const WORKERS := ["buey", "vaca"]
## b["why"] de esos edificios ("" = trabajando). Texto corto para la pantalla y los avisos.
const WHY := {"sin_animal": "falta un buey o una vaca", "sin_forraje": "el animal no tiene forraje",
	"enfermo": "el animal está enfermo"}

var world: World
var jobs: Dictionary = {}        # servidor: peer -> {r, left, t, total}
var my_job: Dictionary = {}      # cliente: {r, t, total, left}
var gather_mult := 1.0           # ayuda de prueba (x1/x2/x5)
var _dig_t: Dictionary = {}

func _id() -> int:
	return world._sender()

func ask(m: String, args: Array = []) -> void:
	Sfx.n().pedido(m, args)
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func _inv(id: int) -> Dictionary:
	if not world.inv.has(id):
		world.inv[id] = {}
	return Inv.norm(world.inv[id])

func _to(peer: int, m: String, args: Array) -> void:
	if peer == multiplayer.get_unique_id():
		callv(m, args)
	else:
		callv("rpc_id", [peer, m] + args)

func msg(id: int, t: String) -> void:
	world._to(id, "cl_msg", [t])

# ------------------------------------------------------------------ bucle del servidor
func tick(dt: float) -> void:
	for id in world.inv:
		var inv: Dictionary = world.inv[id]
		if inv.has("t"):
			inv["t"] = float(inv["t"]) + dt
	for id in jobs.keys():
		var j: Dictionary = jobs[id]
		var left_dt := dt
		while jobs.has(id) and left_dt > 0.0:
			var step := minf(left_dt, float(j["t"]))
			j["t"] = float(j["t"]) - step
			left_dt -= step
			if j["t"] <= 0.0001:
				_finish(id)

# ------------------------------------------------------------------ fabricación
## "" = a mano. Estaciones construidas al alcance del jugador.
func stations_near(pos: Vector2) -> Array:
	var res: Array = []
	var r: float = Economy.data["estaciones"]["alcance_m"]
	var base := Vector2i(floori(pos.x), floori(pos.y))
	var n := ceili(r) + 1
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var t := base + Vector2i(dx, dz)
			var b := world.get_bld(t)
			if not b.is_empty() and Vector2(t.x + 0.5, t.y + 0.5).distance_to(pos) <= r and not b["type"] in res:
				res.append(b["type"])
	return res

static func unlocked(inv: Dictionary, recipe: String) -> bool:
	var d: String = Economy.recipes[recipe]["desbloqueo"]
	return d == "inicio" or inv.get("known", {}).has(d)

## "" si se puede fabricar ahora; si no, el motivo.
func why_not(id: int, recipe: String) -> String:
	if not Economy.recipes.has(recipe) or not Economy.visible_recipe(recipe):
		return "Receta desconocida"
	var inv := _inv(id)
	if not unlocked(inv, recipe):
		return "Aún no la has descubierto"
	var st := Economy.station_of(recipe)
	if st != "mano":
		var pos: Variant = world._player_pos(id)
		if pos == null or not st in stations_near(pos):
			return "Necesitas estar junto a: %s" % Economy.name_of(st).to_lower()
	if not Inv.has(inv, Economy.recipes[recipe]["ingredientes"]):
		return "Faltan materiales."
	return ""

@rpc("any_peer", "call_remote", "reliable")
func srv_craft(recipe: String, times: int = 1) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	if not Economy.recipes.has(recipe):
		return
	if jobs.has(id):
		if jobs[id]["r"] == recipe:
			jobs[id]["left"] = mini(int(jobs[id]["left"]) + clampi(times, 1, QUEUE_MAX), QUEUE_MAX)
			_send_job(id)
		else:
			msg(id, "Espera a terminar lo que estás fabricando (o cancélalo).")
		return
	var why := why_not(id, recipe)
	if why != "":
		msg(id, why)
		return
	jobs[id] = {"r": recipe, "left": clampi(times, 1, QUEUE_MAX), "t": 0.0, "total": 0.0}
	_start(id)

## Empieza la siguiente unidad: los ingredientes se cobran al empezar.
func _start(id: int) -> void:
	var j: Dictionary = jobs[id]
	var r: Dictionary = Economy.recipes[j["r"]]
	world.take(id, r["ingredientes"])
	j["total"] = maxf(float(r["tiempo_s"]), 0.1)
	j["t"] = j["total"]
	_send_job(id)

func _finish(id: int) -> void:
	var j: Dictionary = jobs[id]
	var r: Dictionary = Economy.recipes[j["r"]]
	j["left"] = int(j["left"]) - 1
	world.give(id, r["resultado"], int(r["cantidad"]), true)
	msg(id, "Has fabricado: %s%s" % [Economy.name_of(r["resultado"]), " ×%d" % r["cantidad"] if r["cantidad"] > 1 else ""])
	if r["resultado"] == Temperatura.COAT and String(_inv(id).get("abrigo", "")) == "":
		_auto_wear(id)
	# seguir solo si aún quedan materiales (la estación ya se comprobó al empezar)
	if j["left"] > 0 and Inv.has(_inv(id), r["ingredientes"]):
		_start(id)
	else:
		jobs.erase(id)
		_send_job(id)

@rpc("any_peer", "call_remote", "reliable")
func srv_cancel() -> void:
	if not world.guard.admit(false):
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	if not jobs.has(id):
		return
	var cost: Dictionary = Economy.recipes[jobs[id]["r"]]["ingredientes"]
	jobs.erase(id)
	for k in cost:
		world.give(id, k, cost[k], true)
	_send_job(id)

func _send_job(id: int) -> void:
	var j: Dictionary = jobs.get(id, {})
	_to(id, "cl_job", [j.get("r", ""), float(j.get("t", 0.0)), float(j.get("total", 0.0)), int(j.get("left", 0))])

# ------------------------------------------------------------------ huecos
## op: "sel" (barra rápida), "move" (intercambiar o juntar), "drop" (tirar al suelo), "bag" (equipar mochila).
@rpc("any_peer", "call_remote", "reliable")
func srv_slot(op: String, a: int, b: int = -1) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	var inv := _inv(id)
	var s: Array = inv["s"]
	if a < 0 or a >= s.size():
		return
	match op:
		"sel":
			if a < Inv.HOTBAR:
				inv["sel"] = a
		"move":
			if b < 0 or b >= s.size() or a == b:
				return
			var x: Variant = s[a]
			var y: Variant = s[b]
			if x != null and y != null and x["id"] == y["id"] and Economy.stack_of(x["id"]) > 1:
				var m := mini(int(x["n"]), Economy.stack_of(x["id"]) - int(y["n"]))
				y["n"] = int(y["n"]) + m
				x["n"] = int(x["n"]) - m
				if x["n"] <= 0:
					s[a] = null
			else:
				s[a] = y
				s[b] = x
		"drop":
			var pos: Variant = world._player_pos(id)
			if s[a] == null or pos == null:
				return
			var p := world.players_root.get_node(str(id))
			var at: Vector2 = pos + Vector2(sin(p.facing), cos(p.facing)) * 1.0
			if world.wg.tile_is_water(at.x, at.y):
				at = pos
			# no vuelve al inventario hasta pasados unos segundos
			world.spawn_drop(s[a]["id"], int(s[a]["n"]), at, int(s[a].get("d", -1)), 4.0)
			s[a] = null
			Inv.refill(inv)
		"bag":
			Inv.auto_bag(inv)
	world.send_inv(id)

## Casillas de la interfaz (inventario, armadura, mochila y cofre). Ver ui/slots.gd.
## from_w "all": `to_w` es una operación del cofre (take_all, store_all, stack, sort).
@rpc("any_peer", "call_remote", "reliable")
func srv_box(tx: int, tz: int, from_w: String, fi: int, to_w: String, ti: int, half: bool = false) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	var inv := _inv(id)
	var t := Vector2i(tx, tz)
	var b := world.get_bld(t)
	if b.get("type", "") != "cofre" or not world._in_range(id, tx, tz, 4.5):
		b = {}
	else:
		Slots.box(b)
	var why := ""
	if from_w == "all":
		if b.is_empty() or not to_w in ["take_all", "store_all", "stack", "sort"]:
			return
		Slots.bulk(inv, b, to_w)
	elif (from_w == "box" or to_w == "box") and b.is_empty():
		return
	elif to_w == "quick":
		why = Slots.quick(inv, b, from_w, fi)
	else:
		why = Slots.move(inv, b, from_w, fi, to_w, ti, half)
	if why != "":
		msg(id, why)
	if not b.is_empty():
		Slots.sync(b)
		world._bc("cl_bld", [tx, tz, b])
	Inv.refill(inv)
	world.send_inv(id)

# ------------------------------------------------------------------ ropa de abrigo (inv["abrigo"])
## Con `a` >= 0 se pone la ropa de esa casilla (cambiándola por la puesta); con -1 se la quita.
@rpc("any_peer", "call_remote", "reliable")
func srv_wear(a: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	var inv := _inv(id)
	var s: Array = inv["s"]
	var worn := String(inv.get("abrigo", ""))
	if a < 0:
		if worn == "":
			return
		if Inv.room(inv, worn) < 1:
			msg(id, "No te cabe en la mochila.")
			return
		Inv.add(inv, worn, 1)
		inv["abrigo"] = ""
	elif a < s.size() and s[a] != null and s[a]["id"] == Temperatura.COAT:
		inv["abrigo"] = s[a]["id"]
		s[a] = null if worn == "" else {"id": worn, "n": 1}
		msg(id, "Te has puesto: %s." % Economy.name_of(inv["abrigo"]).to_lower())
	else:
		return
	world.send_inv(id)

func _auto_wear(id: int) -> void:
	var s: Array = _inv(id)["s"]
	for i in s.size():
		if s[i] != null and s[i]["id"] == Temperatura.COAT:
			_inv(id)["abrigo"] = s[i]["id"]
			s[i] = null
			msg(id, "Te has puesto: %s." % Economy.name_of(Temperatura.COAT).to_lower())
			world.send_inv(id)
			return

# ------------------------------------------------------------------ apagar fuego
## Con agua (gasta el cubo de agua; el cubo vacío no se gasta) o echando tierra con la pala.
@rpc("any_peer", "call_remote", "reliable")
func srv_douse(tx: int, tz: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	var t := Vector2i(tx, tz)
	if not world.fire.burning(t) or not world._in_range(id, tx, tz, 3.5):
		return
	var inv := _inv(id)
	var held := Inv.selected(inv)
	if held in ["cubo", "cubo_agua"] and Inv.count(inv, "cubo_agua") > 0:
		world.take(id, {"cubo_agua": 1})
	elif Economy.tool_of(held).get("tipo", "") == "pala":
		wear(id, int(inv["sel"]))
	else:
		msg(id, "Necesitas un cubo de agua o una pala en la mano.")
		return
	world.fire.extinguish(t)
	msg(id, "Fuego apagado.")

## Gasta un punto de durabilidad; al llegar a 0 la herramienta se rompe.
func wear(id: int, slot: int) -> void:
	var inv := _inv(id)
	var sl: Variant = inv["s"][slot]
	if sl == null or not sl.has("d"):
		return
	sl["d"] = int(sl["d"]) - 1
	if sl["d"] <= 0:
		inv["s"][slot] = null
		msg(id, "Se ha roto: %s." % Economy.name_of(sl["id"]))
		Inv.refill(inv)
	world.send_inv(id)

# ------------------------------------------------------------------ pala (recoge del suelo; no rebaja el terreno)
## Tabla de la pala para una casilla: bosque, playa (y orillas), arcilla, grava o nieve.
func soil_key(t: Vector2i) -> String:
	var wg := world.wg
	var near_water := false
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			if wg.tile_is_water(t.x + dx + 0.5, t.y + dz + 0.5):
				near_water = true
	if wg.gen >= 2:
		var s := wg.sample2(t.x, t.y)
		if wg.art_of(s) == wg.biome_ids.find("nieve"):
			return "nieve"
		match wg.soil_of(t.x, t.y, s):
			WorldGen.S_CLAY:
				return "arcilla"
			WorldGen.S_GRAVEL:
				return "grava"
			WorldGen.S_SAND:
				return "playa"
		return "playa" if near_water else "bosque"
	var b: String = wg.biome_ids[wg.biome_index(t.x, t.y)]
	if b == "nieve":
		return "nieve"
	return "playa" if near_water or b == "playa" else "bosque"

## "" si la casilla se puede cavar.
func can_dig(t: Vector2i) -> String:
	if world.fire.burning(t):
		return ""              # la tierra de la pala apaga el fuego
	var wg := world.wg
	var lv := wg.level(t.x, t.y)
	if lv >= 1000 or wg.off_limits(t.x, t.y):
		return "Fuera de zona"
	if wg.solid_tile(t.x, t.y):
		return "Es roca maciza"
	if wg.is_water_tile(t.x, t.y, lv):
		return "No se puede cavar en el agua"
	if wg.ramp_at(t.x, t.y, lv) != WorldGen.NONE_RAMP:
		return "Terreno inclinado"
	if not world.get_bld(t).is_empty() or world.building.column_used(t):
		return "Casilla ocupada"
	var p := world.prop_present(t)
	if not p.is_empty() and world._prop_class(p) != "":
		return "Hay un obstáculo en la casilla"
	if int(dug(t)[1]) >= int(Economy.data["pala"]["capas"]):
		return "Aquí ya no queda nada que cavar"
	return ""

## [daño acumulado, capas sacadas]
func dug(t: Vector2i) -> Array:
	var d: Variant = world._d(world.chunk_of(t))
	return [0, 0] if d == null else d.get("dig", {}).get(t, [0, 0])

@rpc("any_peer", "call_remote", "reliable")
func srv_dig(tx: int, tz: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_dig_t.get(id, -10.0)) < world.hit_cooldown or not world._in_range(id, tx, tz, 3.0):
		return
	_dig_t[id] = now
	var t := Vector2i(tx, tz)
	var inv := _inv(id)
	var slot := Inv.best_tool(inv, "pala")
	if slot < 0:
		msg(id, "Necesitas una pala.")
		return
	if world.fire.burning(t):
		world.fire.extinguish(t)
		wear(id, slot)
		msg(id, "Fuego apagado.")
		return
	var why := can_dig(t)
	if why != "":
		msg(id, why)
		return
	var cfg: Dictionary = Economy.data["pala"]
	var key := soil_key(t)
	var tier: String = Economy.tool_of(inv["s"][slot]["id"])["nivel"]
	var need: String = cfg["nivel_minimo"].get(key, "madera")
	if ToolTiers.TIERS.find(tier) < ToolTiers.TIERS.find(need):
		msg(id, "El suelo está helado: necesitas una pala de %s." % need)
		return
	var cur := dug(t).duplicate()
	cur[0] += ceili(float(ToolTiers.HP) / ToolTiers.HITS["cavar"][tier] * gather_mult)
	wear(id, slot)
	if cur[0] >= ToolTiers.HP:
		var table: Array = cfg[key][int(cur[1])]
		var roll := randf()
		var got: String = table[table.size() - 1][0]
		for e in table:
			roll -= float(e[1])
			if roll <= 0.0:
				got = e[0]
				break
		var c := Vector2(t.x + 0.5, t.y + 0.5)
		world._scatter(got, int(cfg["cantidad"]), c)
		for extra in cfg["extra"].get(got, {}):
			if randf() < float(cfg["extra"][got][extra]):
				world.spawn_drop(extra, 1, c)
		cur = [0, int(cur[1]) + 1]
	var d: Dictionary = world._d(world.chunk_of(t), true)
	if not d.has("dig"):
		d["dig"] = {}
	d["dig"][t] = cur

# ------------------------------------------------------------------ desplantador
## Rasca piedras, ramas, troncos o el suelo (musgo y bichos), arranca hierbas enteras para trasplantarlas y
## recoge las flores ya plantadas. Cantidades en data/economia.json ("desplantador").
@rpc("any_peer", "call_remote", "reliable")
func srv_trowel(tx: int, tz: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_dig_t.get(id, -10.0)) < world.hit_cooldown or not world._in_range(id, tx, tz, 3.5):
		return
	_dig_t[id] = now
	var inv := _inv(id)
	var slot := Inv.best_tool(inv, "desplantador")
	if slot < 0:
		msg(id, "Necesitas un desplantador.")
		return
	var t := Vector2i(tx, tz)
	var cfg: Dictionary = Economy.data["desplantador"]
	var b := world.get_bld(t)
	if not b.is_empty():
		if b["type"] == "flor":
			world._d(world.chunk_of(t))["bld"].erase(t)
			world._bc("cl_bld", [tx, tz, {}])
			world.give(id, "flor", 1)
		return
	var p := world.prop_present(t)
	var key: String = "suelo" if p.is_empty() else p["kind"]
	if not cfg["tablas"].has(key) and key != "flower":
		return
	if key == "suelo":
		var wg := world.wg
		if wg.is_water_tile(t.x, t.y, wg.level(t.x, t.y)) or world.building.column_used(t):
			return
	if key == "flower":
		var removed: Dictionary = world._d(world.chunk_of(t), true)
		removed["rm"][t] = world.game_time
		removed["hits"].erase(t)
		world._bc("cl_hit", [tx, tz, ToolTiers.HP, true])
		wear(id, slot)
		world.give(id, "flor", 1)
		msg(id, "Arrancada entera: se puede plantar en otro sitio.")
		return
	var d: Dictionary = world._d(world.chunk_of(t), true)
	var scraped: Dictionary = d.get_or_add("scrape", {})
	if world.game_time - float(scraped.get(t, -1.0e9)) < float(cfg["vuelve_s"][key]):
		msg(id, "Aquí no queda nada por ahora.")
		return
	scraped[t] = world.game_time
	var iron: bool = Economy.tool_of(inv["s"][slot]["id"])["nivel"] == "hierro"
	wear(id, slot)
	var got: Array = []
	for e in cfg["tablas"][key]:
		if randf() < float(e[1]):
			var n := 1
			if iron and e[0] == "musgo":
				n += 1
			elif iron and e[0] == "insecto":
				n *= 2
			world.give(id, e[0], n, true)
			got.append("%d %s" % [n, Economy.name_of(e[0]).to_lower()])
	msg(id, "No había nada." if got.is_empty() else "Recogido: " + ", ".join(got))

## Llena un cubo en la orilla (el cubo no se gasta).
@rpc("any_peer", "call_remote", "reliable")
func srv_fill() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	var pos: Variant = world._player_pos(id)
	if pos == null or Inv.count(_inv(id), "cubo") < 1:
		return
	for i in 16:
		var p: Vector2 = pos + Vector2.from_angle(TAU * i / 16.0) * 1.2
		if world.wg.liquid(p.x, p.y):
			world.give(id, "cubo_agua", 1)
			return
	if world.well_dir(pos) != Vector2.ZERO:
		world.give(id, "cubo_agua", 1)
		return
	msg(id, "Acércate al agua para llenar el cubo.")

# ------------------------------------------------------------------ animales y panales (ver scripts/animals/)
## Usar el animal `aid` con lo que se lleve en la mano (lazo, tijeras, forraje o nada).
@rpc("any_peer", "call_remote", "reliable")
func srv_animal(aid: int) -> void:
	if not world.guard.admit():
		return
	if multiplayer.is_server():
		world.animals.use(_id(), aid)

@rpc("any_peer", "call_remote", "reliable")
func srv_hive(tx: int, tz: int) -> void:
	if not world.guard.admit():
		return
	if multiplayer.is_server() and world._in_range(_id(), tx, tz, 3.0):
		Abejas.use_wild(world.animals, _id(), Vector2i(tx, tz))

# ------------------------------------------------------------------ producción
static func levels_of(type: String) -> Array:
	return Economy.data["edificios"].get(type, {}).get("niveles", [])

## Coste para pasar del nivel actual al siguiente ({} = nivel máximo).
static func upgrade_cost(b: Dictionary) -> Dictionary:
	var l := levels_of(b["type"])
	var res := {}
	if int(b["level"]) < l.size():
		for k in l[int(b["level"])]["coste"]:
			res[k] = int(l[int(b["level"])]["coste"][k])
	return res

static func capacity_of(b: Dictionary) -> int:
	var l := levels_of(b["type"])
	return 0 if l.is_empty() else int(l[int(b["level"]) - 1]["alm"])

static func total(buf: Dictionary) -> int:
	var n := 0
	for k in buf:
		n += int(buf[k])
	return n

## Un ciclo completo da el principal y, con su probabilidad, los secundarios. Con el almacén lleno se para.
func produce(dt: float) -> void:
	for e in world.all_buildings():
		var b: Dictionary = e[1]
		var l := levels_of(b["type"])
		if l.is_empty():
			continue
		var lv: Dictionary = l[int(b["level"]) - 1]
		var cap := int(lv["alm"])
		if not b.has("buf"):
			b["buf"] = {}
		var buf: Dictionary = b["buf"]
		var n := total(buf)
		if b["type"] in WORK and not _check_worker(e[0], b):
			b["t"] = 0.0
			continue
		if n >= cap:
			b["t"] = 0.0
			continue
		# huerto e invernadero crecen según estación y sequía (parados no pierden lo almacenado)
		var grow: float = world.sky.crop_mult(b["type"], e[0]) if b["type"] in ["huerto", "invernadero"] else 1.0
		var t := float(b.get("t", 0.0)) + dt * grow
		var before := n
		var main: String = Economy.data["edificios"][b["type"]]["principal"]
		while t >= float(lv["ciclo"]) and n < cap:
			t -= float(lv["ciclo"])
			var out := {main: int(lv["n"])}
			for k in lv["prob"]:
				var p := float(lv["prob"][k])
				var q := int(p) + (1 if randf() < fmod(p, 1.0) else 0)
				if q > 0:
					out[k] = int(out.get(k, 0)) + q
			for k in out:
				var add := mini(int(out[k]), cap - n)
				if add > 0:
					buf[k] = int(buf.get(k, 0)) + add
					n += add
		b["t"] = t
		b["stock"] = float(n)
		if n != before:
			world._bc("cl_bld", [e[0].x, e[0].y, b])
			if n >= cap:
				msg(int(b.get("owner", 1)), "%s: ¡LLENO!" % World.BUILD[b["type"]]["label"])

## "" si el animal asignado puede trabajar; si no, el motivo (clave de WHY).
func work_state(t: Vector2i) -> String:
	var d := world.animals
	d._check_world()
	if d.worker_for(t, WORKERS) != null:
		return ""
	var a := d.assigned(t)
	if a == null or a.leader != 0 or a.young:
		return "sin_animal"
	return "enfermo" if a.health in ["enfermo", "moribundo"] else "sin_forraje"

## Anota en el edificio si trabaja, lo difunde al cambiar y avisa al dueño cuando se para.
func _check_worker(t: Vector2i, b: Dictionary) -> bool:
	var why := work_state(t)
	if b.get("why", null) != why:
		b["why"] = why
		world._bc("cl_bld", [t.x, t.y, b])
		if why != "":
			var owner := int(b.get("owner", 1))
			if world.players_root == null or not world.players_root.has_node(str(owner)):
				owner = 1
			msg(owner, "%s parado: %s." % [World.BUILD[b["type"]]["label"], WHY[why]])
	return why == ""

## Asignar un buey o una vaca al edificio (aid < 0: quitar el que haya).
@rpc("any_peer", "call_remote", "reliable")
func srv_assign(tx: int, tz: int, aid: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	var t := Vector2i(tx, tz)
	var b := world.get_bld(t)
	if not b.get("type", "") in WORK or not world._in_range(id, tx, tz, 4.5):
		return
	var d := world.animals
	var old := d.assigned(t)
	if aid < 0:
		if old != null:
			d.release(old)
			msg(id, "Has quitado: %s." % old.kind)
	else:
		var a: Animal = d.list.get(aid)
		if a == null or not a in d.candidates(t, id):
			msg(id, "Ese animal no puede trabajar aquí: tráelo cerca con el lazo.")
			return
		if old != null and old != a:
			d.release(old)
		d.put_to_work(a, t)
		msg(id, "A trabajar: %s." % a.kind)
	_check_worker(t, b)

## Mete en el edificio el forraje que se lleve (normal y enriquecido).
@rpc("any_peer", "call_remote", "reliable")
func srv_feed(tx: int, tz: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	var b := world.get_bld(Vector2i(tx, tz))
	if not b.get("type", "") in WORK or not world._in_range(id, tx, tz, 4.5):
		return
	var inv := _inv(id)
	var food: Dictionary = b.get_or_add("feed", {})
	var cap := int(AnimalDirector.cfg("comedero_cap"))
	var moved := 0
	for k in ["forraje", "forraje_rico"]:
		var n := mini(Inv.count(inv, k), cap - total(food))
		if n > 0:
			world.take(id, {k: n})
			food[k] = int(food.get(k, 0)) + n
			moved += n
	if moved == 0:
		msg(id, "El forraje está lleno." if total(food) >= cap else "No llevas forraje (se hace a mano con fibra).")
		return
	world._bc("cl_bld", [tx, tz, b])
	msg(id, "Forraje: %d de %d." % [total(food), cap])

## Recoger lo almacenado (lo que no quepa se queda dentro).
func collect(id: int, t: Vector2i, b: Dictionary) -> void:
	var buf: Dictionary = b.get("buf", {})
	var inv := _inv(id)
	var got: Array = []
	for k in buf.keys():
		var n := mini(int(buf[k]), Inv.room(inv, k))
		if n <= 0:
			continue
		world.give(id, k, n, true)
		got.append("%d %s" % [n, Economy.name_of(k).to_lower()])
		buf[k] = int(buf[k]) - n
		if buf[k] <= 0:
			buf.erase(k)
	b["stock"] = float(total(buf))
	if got.is_empty():
		msg(id, "Aún no hay nada que recoger." if buf.is_empty() else "Inventario lleno.")
		return
	msg(id, "Recogido: " + ", ".join(got))
	world._bc("cl_bld", [t.x, t.y, b])

# ------------------------------------------------------------------ hitos y ayudas de prueba
func check_milestones(id: int) -> void:
	var inv := _inv(id)
	for h in Economy.data["hitos"]:
		if inv["ms"].has(h["id"]):
			continue
		var all := true
		for k in h["tener"]:
			if not inv["known"].has(k):
				all = false
		if all:
			inv["ms"][h["id"]] = float(inv["t"])
			_to(id, "cl_milestone", [h["id"], float(inv["t"]), bool(inv["help"])])

## Solo el anfitrión: "kit" (material de arranque), "speed" (x1/x2/x5), "reset" (cronómetro a cero).
@rpc("any_peer", "call_remote", "reliable")
func srv_debug(cmd: String, arg: float = 0.0) -> void:
	if not world.guard.admit(false):
		return
	if not multiplayer.is_server():
		return
	var id := _id()
	if id != 1:
		msg(id, "Las ayudas de prueba son solo del anfitrión.")
		return
	var inv := _inv(id)
	match cmd:
		"kit":
			inv["help"] = true
			# los hitos que el kit regala no se cronometran (-1)
			var would: Dictionary = inv["known"].duplicate()
			for k in Economy.data["kit"]:
				would[k] = true
			for h in Economy.data["hitos"]:
				if not inv["ms"].has(h["id"]) and h["tener"].all(func(k): return would.has(k)):
					inv["ms"][h["id"]] = -1.0
			for k in Economy.data["kit"]:
				world.give(id, k, int(Economy.data["kit"][k]), true)
			msg(id, "AYUDA DE PRUEBA: material de arranque entregado.")
		"speed":
			gather_mult = clampf(arg, 1.0, 5.0)
			if gather_mult > 1.0:
				inv["help"] = true
			msg(id, "AYUDA DE PRUEBA: recolección ×%d." % int(gather_mult))
		"reset":
			inv["t"] = 0.0
			inv["ms"] = {}
			inv["help"] = gather_mult > 1.0
			msg(id, "Cronómetro a cero.")
	world.send_inv(id)

# ------------------------------------------------------------------ cliente
@rpc("authority", "call_remote", "reliable")
func cl_job(recipe: String, t: float, total_t: float, left: int) -> void:
	my_job = {} if recipe == "" else {"r": recipe, "t": t, "total": total_t, "left": left}
	job_changed.emit()

@rpc("authority", "call_remote", "reliable")
func cl_milestone(hid: String, t: float, helped: bool) -> void:
	world.my_inv.get_or_add("ms", {})[hid] = t
	world.my_inv["help"] = helped
	milestone.emit(hid, t)
	if hid != "casa": Sfx.n().play("nivel_mejora")

func _process(delta: float) -> void:
	if not my_job.is_empty():
		my_job["t"] = maxf(0.0, float(my_job["t"]) - delta)
