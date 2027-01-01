# © 2026 Byleem Codex.
extends Node
## Red segura (hijo de World, «Guard»). El anfitrión no se cree lo que manda un invitado:
## - `admit()` abre cada RPC `any_peer`: remitente dentro de la partida, vivo y sin saturar.
## - de cada jugador remoto se revisa posición, altura, vida y comida a cada réplica; lo imposible no entra en la
##   copia del anfitrión y, si insiste, se le devuelve a lo aceptado (`cl_fix`).
## Límite conocido: la réplica de un invitado llega también a los otros invitados sin pasar por aquí.

const BURST := 60.0            # peticiones seguidas
const RATE := 30.0             # peticiones por segundo sostenidas
const FOOT_MS := 9.0           # corriendo son 6,8; el margen cubre rodar y retrocesos
const HORSE_MS := 14.0         # galope 10
const BOAT_MS := 16.0
const BURST_S := 2.5           # segundos de camino que se pueden acumular (tirones de red)
const SLACK_M := 4.0
const RIDE_M := 40.0           # pasajero: lo más lejos que puede verse de su nave
const VOYAGE_M := 700.0        # con el tiempo acelerado la nave avanza mucho entre réplicas
const RIDE_GRACE := 3.0
const GRANT_S := 20.0
const GRANT_M := 8.0
const AIR_M := 3.0             # más alto que esto sobre el suelo solo se puede caer
const HOVER_S := 2.0
const FIX_AFTER := 0.7         # s insistiendo en una posición imposible antes de corregir
const HP_FIX_AFTER := 1.5      # la vida puede tardar un viaje de red en cuadrar

var world: World
## El juego real siempre revisa. Las pruebas antiguas mueven a sus invitados a mano y lo dejan apagado
## (ver Main._ready); tests/test_seguridad.gd lo enciende.
var enabled := true
var fixes: Dictionary = {}     # peer -> correcciones enviadas
var _buckets: Dictionary = {}  # peer -> [fichas, ms]
var _st: Dictionary = {}       # peer -> estado aceptado

func clear() -> void:
	_buckets.clear()
	_st.clear()
	fixes.clear()

func forget(id: int) -> void:
	_buckets.erase(id)
	_st.erase(id)
	fixes.erase(id)

# ------------------------------------------------------------------ peticiones
## true = atender. Las llamadas del propio anfitrión pasan siempre. `alive`: un muerto no puede pedirlo.
func admit(alive: bool = true, joining: bool = false) -> bool:
	var s := multiplayer.get_remote_sender_id()
	if s == 0:
		return true
	if not multiplayer.is_server():
		return false
	var now := Time.get_ticks_msec()
	var b: Array = _buckets.get_or_add(s, [BURST, now])
	b[0] = minf(BURST, float(b[0]) + (now - int(b[1])) * RATE / 1000.0)
	b[1] = now
	if float(b[0]) < 1.0:
		return false
	b[0] = float(b[0]) - 1.0
	if joining or s == 1:
		return true
	if not world.names.has(s):
		return false
	if alive:
		var p := _player(s)
		return p != null and p.hp > 0.0
	return true

# ------------------------------------------------------------------ estado aceptado
func _player(id: int) -> Player:
	return world.players_root.get_node_or_null(str(id)) as Player if world.players_root != null else null

## Desde que aparece el jugador de un invitado.
func watch(p: Player) -> void:
	if not multiplayer.is_server() or p.peer_id == 1:
		return
	var sync := p.get_node_or_null("Sync") as MultiplayerSynchronizer
	if sync == null:
		return
	_st[p.peer_id] = {"x": p.px, "z": p.pz, "y": p.py, "t": Time.get_ticks_msec(), "walk": SLACK_M, "bad": 0.0,
		"hp": p.hp, "hp_c": 1.0, "food": p.food, "food_c": 0.0, "heal": 0.0, "hp_bad": 0.0, "hover": 0.0,
		"grants": [], "ride": [], "fix": 0, "revived": 0}
	sync.synchronized.connect(_on_sync.bind(p))
	sync.delta_synchronized.connect(_clean.bind(p))

## El anfitrión ha trasladado a alguien (World._to con cl_travel): ese salto es legítimo.
func grant(id: int, at: Vector2, r: float = GRANT_M) -> void:
	if _st.has(id):
		_st[id]["grants"].append([at, r, Time.get_ticks_msec() + int(GRANT_S * 1000)])

## Muerte o «volver a mi cama»: puede aparecer en su cama, su hogar, su fogata o el inicio; si había muerto,
## revive con la vida entera.
func respawned(id: int) -> void:
	if not _st.has(id):
		return
	var s: Dictionary = _st[id]
	var who: String = world.names.get(id, "")
	grant(id, Vector2(0.5, 0.5), 3.0)
	var homes: Array = []
	if world.rest.beds.has(who):
		homes.append(world.rest.beds[who])
	if world.building.homes.has(who):
		var k: Vector3i = world.building.homes[who]
		homes.append(Vector2i(k.x, k.z))
	for t in homes:
		for c in [t] + world.building.room_at(t):
			grant(id, Vector2(c.x + 0.5, c.y + 0.5), 2.0)
	for e in world.all_buildings():
		if e[1]["type"] == "fogata" and (String(e[1].get("owner_name", "")) == who or e[1].get("owner", 0) == id):
			grant(id, Vector2(e[0].x + 0.5, e[0].y + 1.6), 3.0)
	if float(s["hp"]) <= 0.5:
		s["hp"] = 100.0
		s["food"] = maxf(float(s["food"]), 50.0)
		s["revived"] = Time.get_ticks_msec() + 1000
		var p := _player(id)
		if p != null:
			p.hp = 100.0

## Daño que ha decidido el anfitrión: cuenta aunque el invitado no se lo aplique.
func damage(id: int, amount: float) -> void:
	if not enabled or not _st.has(id) or amount <= 0.0:
		return
	var s: Dictionary = _st[id]
	s["hp"] = maxf(0.0, float(s["hp"]) - amount)
	var p := _player(id)
	if p != null:
		p.hp = minf(p.hp, float(s["hp"]))

## Comida que ha gastado el anfitrión: solo así suben comida y vida.
func ate(id: int, item: String) -> void:
	if not _st.has(id):
		return
	var f := Economy.food_of(item)
	_st[id]["food_c"] = float(_st[id]["food_c"]) + maxf(0.0, float(f.get("hambre", 0.0)))
	_st[id]["hp_c"] = float(_st[id]["hp_c"]) + maxf(0.0, float(f.get("salud", 0.0)))

## Vida que vuelve sola (World.sim_step: cuenta también el tiempo acelerado).
func tick(dt: float) -> void:
	var h: Dictionary = Economy.data["hambre"]
	for id in _st:
		var s: Dictionary = _st[id]
		if float(s["hp"]) <= 0.0 or float(s["hp"]) >= 100.0 or float(s["food"]) <= float(h["salud_sobre"]):
			continue
		s["heal"] = float(s["heal"]) + dt
		while float(s["heal"]) >= float(h["salud_cada_s"]):
			s["heal"] = float(s["heal"]) - float(h["salud_cada_s"])
			s["hp_c"] = minf(maxf(2.0, float(s["hp_c"])), float(s["hp_c"]) + 1.0)

# ------------------------------------------------------------------ cada réplica
## Textos y ángulos que solo se dibujan: que no rompan nada.
func _clean(p: Player) -> void:
	if not is_finite(p.facing):
		p.facing = 0.0
	if not is_finite(p.anim_speed):
		p.anim_speed = 1.0
	if not is_finite(p.anim_start):
		p.anim_start = 0.0
	p.anim_speed = clampf(p.anim_speed, 0.0, 8.0)
	p.anim_start = clampf(p.anim_start, 0.0, 1.0)
	if p.anim.length() > 32:
		p.anim = "idle"
	if p.loadout.length() > 512:
		p.loadout = ""

## [velocidad máxima, centro de la nave o null, radio] según cómo viaje.
func _ride(id: int) -> Array:
	var sailing := world.voyage.active()
	var cid: int = world.air.craft_of(id)
	if cid != -1:
		return [BOAT_MS, world.air.list[cid]["pos"], VOYAGE_M if sailing else RIDE_M]
	var bid: int = world.boats.boat_of(id)
	if bid != 0:
		var b: Dictionary = world.boats.boats[bid]
		if b["riders"].find(id) == 0 and not world.voyage.sails(bid):
			return [BOAT_MS, null, 0.0]      # el timonel mueve el barco: cuenta su velocidad
		return [BOAT_MS, Vector2(b["x"], b["z"]), VOYAGE_M if sailing else RIDE_M]
	if world.mounts.horse_of(id) != 0:
		return [HORSE_MS, null, 0.0]
	return []

func _on_sync(p: Player) -> void:
	_clean(p)
	var id := p.peer_id
	if not enabled or not _st.has(id) or not world.started or world.wg == null:
		return
	var s: Dictionary = _st[id]
	var now := Time.get_ticks_msec()
	var dt := minf(5.0, (now - int(s["t"])) / 1000.0)
	s["t"] = now
	_check_move(p, s, id, now, dt)
	_check_life(p, s, now, dt)
	p.stamina = clampf(p.stamina, 0.0, Player.STAMINA_MAX) if is_finite(p.stamina) else 0.0
	if (float(s["bad"]) > FIX_AFTER or float(s["hp_bad"]) > HP_FIX_AFTER) and now - int(s["fix"]) > 1000:
		s["fix"] = now
		fixes[id] = int(fixes.get(id, 0)) + 1
		cl_fix.rpc_id(id, s["x"], s["z"], s["hp"], s["food"])

func _check_move(p: Player, s: Dictionary, id: int, now: int, dt: float) -> void:
	var ride := _ride(id)
	if not ride.is_empty():
		s["ride"] = [ride, now + int(RIDE_GRACE * 1000)]
	elif not s["ride"].is_empty() and now < int(s["ride"][1]):
		ride = s["ride"][0]          # recién bajado: aún llegan posiciones de la nave
	var vmax: float = FOOT_MS if ride.is_empty() else float(ride[0])
	s["walk"] = minf(vmax * BURST_S + SLACK_M, float(s["walk"]) + vmax * dt)
	var ok := is_finite(p.px) and is_finite(p.pz) and is_finite(p.py) and absf(p.py) < 5000.0
	var jumped := false
	if ok:
		var at := Vector2(p.px, p.pz)
		var d := at.distance_to(Vector2(s["x"], s["z"]))
		s["grants"] = s["grants"].filter(func(g): return now < int(g[2]))
		if d > 2.0:
			for g in s["grants"]:
				if at.distance_to(g[0]) <= float(g[1]):
					jumped = true
					break
		if jumped:
			s["grants"] = []
			s["walk"] = SLACK_M
		elif not ride.is_empty() and ride[1] != null and at.distance_to(ride[1]) <= float(ride[2]):
			jumped = true
		elif d <= float(s["walk"]) and not world.wg.outside(at.x, at.y):
			s["walk"] = float(s["walk"]) - d
		else:
			ok = false
	# altura: nadie sube ni flota en el aire (globos y naves aparte)
	if ok and not jumped and (ride.is_empty() or ride[1] == null):
		if p.py - _support(p.px, p.pz, p.py) > AIR_M:
			if p.py > float(s["y"]) + 1.2:
				ok = false
			elif p.py > float(s["y"]) - 0.05:
				s["hover"] = float(s["hover"]) + dt
				ok = float(s["hover"]) < HOVER_S
			else:
				s["hover"] = 0.0
		else:
			s["hover"] = 0.0
	if ok:
		s["x"] = p.px
		s["z"] = p.pz
		s["y"] = p.py
		s["bad"] = 0.0
	else:
		s["bad"] = float(s["bad"]) + maxf(dt, 0.001)
		p.px = s["x"]
		p.pz = s["z"]
		p.py = s["y"]

## Suelo (o tejado) más alto alrededor.
func _support(x: float, z: float, y: float) -> float:
	var best := -1.0e9
	for dz in [-0.6, 0.0, 0.6]:
		for dx in [-0.6, 0.0, 0.6]:
			var h := world.wg.ground_h(x + dx, z + dz)
			best = maxf(best, maxf(h, float(world.building.floor_h(x + dx, z + dz, y + 0.3, h))))
	return best

## Vida y comida solo bajan por lo que diga el invitado; suben con lo que el anfitrión ha visto.
func _check_life(p: Player, s: Dictionary, now: int, dt: float) -> void:
	var over := false
	for k in ["hp", "food"]:
		var have := float(s[k])
		var said: float = p.get(k)
		if not is_finite(said):
			said = have
			over = true
		var top := minf(100.0, have + float(s[k + "_c"]))
		if said > top + 0.01:
			over = over or said > top + 1.0
		else:
			if said > have:
				s[k + "_c"] = maxf(0.0, float(s[k + "_c"]) - (said - have))
			if said >= have or now >= int(s["revived"]):
				s[k] = maxf(0.0, said)
		p.set(k, minf(maxf(0.0, said) if is_finite(said) else have, float(s[k])))
	s["hp_bad"] = float(s["hp_bad"]) + maxf(dt, 0.001) if over else 0.0

@rpc("authority", "call_remote", "reliable")
func cl_fix(x: float, z: float, hp: float, food: float) -> void:
	var p := _player(multiplayer.get_unique_id())
	if p == null:
		return
	if Vector2(p.px - x, p.pz - z).length() > 1.0:
		world.preload_area(x, z)
		p.teleport(x, z)
	p.food = minf(p.food, food)
	if hp <= 0.0:
		if p.hp > 0.0:
			p.take_damage(p.hp + 1.0)
	elif p.hp > hp:
		p.hp = hp
		p.st.hp = hp

# ------------------------------------------------------------------ al entrar
## Nombre presentable y distinto del de los que ya están.
static func clean_name(raw: String, taken: Array) -> String:
	var n := ""
	for c in raw.left(64):
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			n += c
	n = n.strip_edges().left(20)
	if n == "":
		n = "Viajero"
	var res := n
	var i := 2
	while res in taken:
		res = "%s %d" % [n.left(17), i]
		i += 1
	return res

static func _id_ok(v: Variant) -> bool:
	return (v is String or v is StringName) and String(v).length() > 0 and String(v).length() <= 48

static func _num(v: Variant, lo: int, hi: int) -> int:
	if not (v is int or v is float) or not is_finite(float(v)):
		return lo
	return clampi(int(v), lo, hi)

static func _slot(v: Variant) -> Variant:
	if not (v is Dictionary) or not _id_ok(v.get("id")):
		return null
	var id := String(v["id"])
	var n := _num(v.get("n"), 0, Economy.stack_of(id))
	if n <= 0:
		return null
	var res := {"id": id, "n": n}
	if Economy.max_dur(id) > 0:
		res["d"] = _num(v.get("d", Economy.max_dur(id)), 1, Economy.max_dur(id))
	return res

## El inventario que trae un personaje, con forma, pilas, durabilidad y huecos dentro de las reglas. No puede
## saber si de verdad se ganó: el personaje vive en el equipo de su dueño.
static func clean_inv(raw: Dictionary) -> Dictionary:
	if not raw.has("s"):
		return {}
	var bags: Dictionary = Economy.data["inventario"]["mochilas"]
	var bag := String(raw["bag"]) if _id_ok(raw.get("bag")) and bags.has(String(raw["bag"])) else ""
	var res := {"bag": bag, "sel": _num(raw.get("sel"), 0, Inv.HOTBAR - 1), "res": {}, "known": {}, "ms": {},
		"help": raw.get("help") == true, "t": float(_num(raw.get("t"), 0, 1000000000)), "s": []}
	var src: Array = raw["s"] if raw["s"] is Array else []
	for i in mini(src.size(), Inv.capacity(res)):
		res["s"].append(_slot(src[i]))
	if raw.get("arm") is Array:
		var arm: Array = [null, null, null, null, null]
		for i in mini(raw["arm"].size(), arm.size()):
			var sl: Variant = _slot(raw["arm"][i])
			if sl != null and Slots.arm_slot_of(sl["id"]) == i:
				sl["n"] = 1
				arm[i] = sl
		res["arm"] = arm
	for key in ["res", "peces"]:
		if raw.get(key) is Dictionary and raw[key].size() <= 200:
			var d := {}
			for k in raw[key]:
				if _id_ok(k):
					var top := 99999 if key == "peces" else Economy.stack_of(String(k)) * 4
					if _num(raw[key][k], 0, top) > 0:
						d[String(k)] = _num(raw[key][k], 0, top)
			res[key] = d
	if raw.get("known") is Dictionary and raw["known"].size() <= 1000:
		for k in raw["known"]:
			if _id_ok(k):
				res["known"][String(k)] = true
	if raw.get("ms") is Dictionary and raw["ms"].size() <= 200:
		for k in raw["ms"]:
			if _id_ok(k) and (raw["ms"][k] is float or raw["ms"][k] is int) and is_finite(float(raw["ms"][k])):
				res["ms"][String(k)] = float(raw["ms"][k])
	if raw.has("abrigo"):
		res["abrigo"] = Temperatura.COAT if raw["abrigo"] is String and raw["abrigo"] == Temperatura.COAT else ""
	if raw.has("nobag"):
		res["nobag"] = raw["nobag"] == true
	return res
