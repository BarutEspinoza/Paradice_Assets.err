# © 2026 Byleem Codex.
class_name World
extends Node3D
## Mundo: chunks en streaming (generacion en hilos), diffs autoritativos del servidor, recursos, edificios y red.
## El servidor valida y emite diffs; los clientes generan el terreno localmente a partir de la semilla.

const CS := WorldGen.CS
const NEW_RADIUS_V3 := 250000.0
const Estilo := preload("res://scripts/weather/estilo.gd")
const Guard := preload("res://scripts/net/guard.gd")
const Travel := preload("res://scripts/travel/travel.gd")
const Aves := preload("res://scripts/enemies/aves.gd")
const Jefes := preload("res://scripts/goals/jefes/jefes.gd")
const LOAD_R := 3
const UNLOAD_R := 5
const ANIM_R := 2
const MAX_JOBS := 3
const ACTIVE_CHUNK_LIMIT := 1
const REBASE_DIST := 160.0
const PICK_R := 1.5            # recogida automatica de objetos del suelo
const FLY_R := 0.25
const DROP_TTL := 300.0        # s hasta que desaparece un objeto tirado
const DROP_DELAY := 0.45       # s que se ve en el suelo antes de poder recogerlo
const MAX_DROPS := 500
const PRELOAD_TTL := 15.0      # s que se conserva una zona precargada si nadie llega
const TRAVEL_WAIT := 15.0      # s que el anfitrión espera a ver llegar al trasladado
const ARRIVE_R := 8.0
const REGROW_MARGIN := 0.6     # los recursos no vuelven a crecer junto a construcciones
const PLAYER_MARGIN := 1.5     # ni junto a jugadores
const DROP_ICONS := {"tronco": ["mat_log_oak", 0.55], "piedra": ["mat_stone_rock", 1.8], "lingote_hierro": ["mat_ingot_iron", 1.8]}

## Lo que se puede recoger. Cantidades y probabilidades en data/economia.json ("recursos").
const HARV := {
	"tree": {"tool": "hacha", "regrow": 240.0, "label": "árbol"},
	"rock": {"tool": "pico", "regrow": 300.0, "label": "roca"},
	"bush": {"tool": "", "regrow": 120.0, "label": "arbusto"},
	"ore": {"tool": "pico", "regrow": 420.0, "label": "mena"},
	"pebble": {"tool": "", "regrow": 300.0, "label": "piedra suelta"},
	"twig": {"tool": "", "regrow": 180.0, "label": "ramas secas"},
	"flower": {"tool": "", "regrow": 120.0, "label": "hierbas"},
}
## Lo que se coloca en el mundo desde el objeto del mismo id.
const BUILD := {
	"fogata": {"half": Vector2(0.35, 0.35), "solid": true, "label": "Fogata", "sprite": "edif_fogata"},
	"antorcha": {"half": Vector2(0.18, 0.18), "solid": true, "label": "Antorcha", "sprite": "lit_torch_post"},
	"farol": {"half": Vector2(0.2, 0.2), "solid": true, "label": "Farol", "sprite": "lit_lantern_iron"},
	"cama": {"half": Vector2(0.45, 0.48), "solid": true, "label": "Cama", "sprite": "mob_bed_single"},
	"cofre": {"half": Vector2(0.45, 0.33), "solid": true, "label": "Cofre", "sprite": "edif_cofre"},
	"mesa_trabajo": {"half": Vector2(0.5, 0.42), "solid": true, "label": "Mesa de trabajo", "sprite": "edif_banco"},
	"horno": {"half": Vector2(0.47, 0.42), "solid": true, "label": "Horno", "sprite": "eco_horno"},
	"fundicion": {"half": Vector2(0.47, 0.42), "solid": true, "label": "Fundición", "sprite": "eco_fundicion"},
	"yunque": {"half": Vector2(0.4, 0.3), "solid": true, "label": "Yunque", "sprite": "mob_anvil_smith"},
	"telar": {"half": Vector2(0.47, 0.35), "solid": true, "label": "Telar", "sprite": "mob_loom_floor"},
	"cocina": {"half": Vector2(0.45, 0.42), "solid": true, "label": "Cocina de leña", "sprite": "lit_campfire_pot"},
	"curtidor": {"half": Vector2(0.4, 0.4), "solid": true, "label": "Tina de curtido", "sprite": "cnt_barrel_wood"},
	"mesa_cantero": {"half": Vector2(0.45, 0.4), "solid": true, "label": "Mesa de cantero", "sprite": "mob_butcher_block"},
	"aserradero": {"half": Vector2(0.45, 0.45), "solid": true, "label": "Aserradero", "sprite": "edif_aserradero", "prod": true},
	"mina": {"half": Vector2(0.47, 0.47), "solid": true, "label": "Mina", "sprite": "edif_cantera", "prod": true},
	"huerto": {"half": Vector2(0.5, 0.5), "solid": false, "label": "Huerto", "sprite": "edif_huerto", "prod": true},
	"pararrayos": {"half": Vector2(0.18, 0.18), "solid": true, "label": "Pararrayos", "sprite": "eco_pararrayos"},
	"invernadero": {"half": Vector2(0.5, 0.45), "solid": true, "label": "Invernadero", "sprite": "eco_invernadero", "prod": true},
	"brasero": {"half": Vector2(0.25, 0.25), "solid": true, "label": "Brasero", "sprite": "eco_brasero"},
	"pozo_cubierto": {"half": Vector2(0.45, 0.42), "solid": true, "label": "Pozo cubierto", "sprite": "eco_pozo_cubierto"},
	"cancela": {"half": Vector2(0.5, 0.5), "solid": true, "label": "Cancela", "sprite": "eco_cancela"},
	"comedero": {"half": Vector2(0.45, 0.3), "solid": false, "label": "Comedero", "sprite": "eco_comedero"},
	"bebedero": {"half": Vector2(0.45, 0.3), "solid": false, "label": "Bebedero", "sprite": "eco_bebedero"},
	"gallinero": {"half": Vector2(0.45, 0.42), "solid": true, "label": "Gallinero", "sprite": "eco_gallinero"},
	"colmenar": {"half": Vector2(0.35, 0.35), "solid": true, "label": "Colmenar", "sprite": "eco_colmenar"},
	"gaceta": {"half": Vector2(0.4, 0.15), "solid": true, "label": "Gaceta", "sprite": "dec_signpost"},
	"cuartel": {"half": Vector2(0.5, 0.4), "solid": true, "label": "Cuartel", "sprite": "dec_banner_war"},
	"armero": {"half": Vector2(0.45, 0.3), "solid": true, "label": "Armero", "sprite": "mob_locker"},
	"flor": {"half": Vector2(0.2, 0.2), "solid": false, "label": "Flor", "sprite": "nat_daisy"},
	"estaca": {"half": Vector2(0.1, 0.1), "solid": false, "label": "Estaca de zona", "sprite": "dec_signpost"},
	"caja_sueldos": {"half": Vector2(0.4, 0.3), "solid": true, "label": "Caja de sueldos", "sprite": "cnt_chest_gold"},
	"cama_barraca": {"half": Vector2(0.45, 0.48), "solid": true, "label": "Cama de barraca", "sprite": "mob_bed_single"},
	"mesa_comedor": {"half": Vector2(0.5, 0.35), "solid": true, "label": "Mesa de comedor", "sprite": "mob_table_rect"},
	"mastil_amarre": {"half": Vector2(0.2, 0.2), "solid": true, "label": "Mástil de amarre", "sprite": "eco_mastil"},
}
const MAX_LEVEL := 5
const WELL_REACH := 1.8        # desde dónde se saca agua del pozo cubierto

signal inventory_changed(inv: Dictionary)
signal message(text: String)
signal init_received
signal join_done(peer_id: int)
signal buildings_changed
signal consumed(item: String)     # el servidor confirmo que se comio algo
signal traveled(x: float, z: float)   # al jugador de este equipo lo han trasladado

## Generador de los mundos que se creen desde ahora. Los guardados conservan el suyo. Las pruebas de la v2 ponen 2.
static var new_gen := 3

## Radio de un mundo nuevo creado sin pedir otro.
static func new_radius() -> float:
	return NEW_RADIUS_V3 if new_gen >= 3 else 62500.0

var pack: PackDB
var guard: Guard                  # red segura: comprueba a los invitados (scripts/net/)
var building: Building           # construcción por bloques
var defense: Estructuras         # aguante, daños, reparación y trampas de las defensas
var eco: Eco                     # inventario, fabricación, pala, producción e hitos
var combat: CombatNet            # golpes, escudo, armadura, flechas (autoridad del servidor)
var clock: Clock                 # hora y día
var lights: Lights               # oscuridad y alcance de las luces
var enemies: EnemyDirector       # enemigos (autoridad del servidor)
var animals: AnimalDirector      # vida animal (autoridad del servidor)
var npcs: NpcDirector             # personas (autoridad del servidor)
var squads: Squads                 # táctica de grupo de aliados y enemigos (autoridad del servidor)
var militia: Militia              # milicia propia y expediciones (autoridad del servidor)
var raids: Asalto                 # asaltos que recibes (autoridad del servidor)
var alarm: Campana                # la campana de alarma (autoridad del servidor)
var difficulty := "normal"       # "tranquila" | "normal" | "dura"
var ruins: Ruins                 # ruinas: acertijo, guardián y cofre (autoridad del servidor)
var factions: Factions           # facciones (autoridad del servidor)
var villages: Villages           # pueblos: comercio, reputación, encargos y gaceta (autoridad del servidor)
var caravans: Caravanas           # caravanas, fiestas, sequías, migraciones y humo (autoridad del servidor)
var layers: Capas                 # planos: excavado, agujeros y traslado (autoridad del servidor)
var mining: Mineria               # picar, taladro, carga y viejo minero
var rest: RestNet                # cama, sueño y saco al morir
var mapa: Mapa                   # mapa descubierto y marcas de cada jugador
var voyage: Travel               # rumbo fijo y tiempo acelerado (scripts/travel/)
var boats: Boats                 # barcos; montura, buceo y pesca (autoridad del servidor)
var mounts: Mounts
var diving: Diving
var fishing: Fishing
var bosses: Jefes                 # jefes de región (autoridad del servidor; scripts/goals/jefes/)
var air: Aire                     # globos y viento (autoridad del servidor; scripts/air/)
var project: Proyecto             # el Gran Faro (autoridad del servidor; scripts/goals/)
var achievements: Logros          # logros de cada jugador (autoridad del servidor)
var sky: Climate                  # estación y tiempo
var temp: Temperatura             # frío y calor del jugador local
var fire: Fuego                   # rayos y fuego (autoridad del servidor)
var ice: Hielo                    # ríos y lagos helados (cada equipo lo calcula)
var hora: float:                 # 0..24; lo leen audio y luces
	get:
		return clock.hour() if clock != null else Clock.START_H
var ground: Ground               # suelo orgánico (null si el pack no lo trae)
var wg: WorldGen
var started := false
var seed_value := 1
var gen := WorldGen.GEN            # versión del generador: las partidas antiguas siguen en la 1
var radius := 62500.0
var game_time := 0.0
var diffs: Dictionary = {}
var inv: Dictionary = {}          # servidor: peer -> inventario
var my_inv: Dictionary = {}       # copia local del inventario propio (ver Inv)
var names: Dictionary = {}
var colors: Dictionary = {}
var players_root: Node
var local_id := 1
var chunks: Dictionary = {}
var origin_x := 0.0
var origin_z := 0.0
var cam_yaw := 0.0
var focus_x := 0.0
var focus_z := 0.0
var hit_cooldown := 0.3
var load_budget := 1
var drops: Dictionary = {}        # id -> {item, n, x, z, t}
var saved_players: Dictionary = {}  # nombre -> {inv, x, z, hp, loadout}
var chars: Dictionary = {}         # peer -> atuendo (id de persona) del personaje elegido
var used_profiles := false         # este mundo ya se jugó con personajes: uno nuevo entra con las manos vacías
var host_name := ""               # nombre guardado del anfitrion
var _next_drop := 1
var _drop_nodes: Dictionary = {}
var _flying: Array = []           # [nodo, id de jugador, t]
var _acc_drop := 0.0
var _prop_cache: Dictionary = {}

var _mats: Dictionary = {}
var look: Estilo                  # estación y tiempo a la vista (scripts/weather/estilo.gd)
var _water_mats: Array = []
var _mutex := Mutex.new()
var _done: Array = []
var _pending: Dictionary = {}
var _held: Dictionary = {}        # chunk precargado -> instante (_clock) hasta el que no se descarta
var _rev: Dictionary = {}         # chunk -> veces que ha cambiado su terreno (excavación)
var _travels: Dictionary = {}     # servidor: peer -> destino aún no visto {x, z, until}
var _gen_id := 0
var _last_hit: Dictionary = {}
var _dying: Array = []
var _acc_prod := 0.0
var _acc_regrow := 0.0
var _clock := 0.0
var _tasks: Array = []

func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()

func _ready() -> void:
	pack = PackDB.get_instance()
	guard = Guard.new()
	guard.name = "Guard"
	guard.world = self
	add_child(guard)
	building = Building.new()
	building.name = "Building"
	building.world = self
	add_child(building)
	defense = Estructuras.new()
	defense.name = "Defense"
	defense.world = self
	add_child(defense)
	eco = Eco.new()
	eco.name = "Eco"
	eco.world = self
	add_child(eco)
	combat = CombatNet.new()
	combat.name = "Combat"
	combat.world = self
	add_child(combat)
	clock = Clock.new()
	clock.name = "Clock"
	clock.world = self
	add_child(clock)
	lights = Lights.new()
	lights.name = "Lights"
	lights.world = self
	add_child(lights)
	enemies = EnemyDirector.new()
	enemies.name = "Enemies"
	enemies.world = self
	add_child(enemies)
	animals = AnimalDirector.new()
	animals.name = "Animals"
	animals.world = self
	add_child(animals)
	npcs = NpcDirector.new()
	npcs.name = "Npcs"
	npcs.world = self
	add_child(npcs)
	squads = Squads.new()
	squads.name = "Squads"
	squads.world = self
	add_child(squads)
	militia = Militia.new()
	militia.name = "Militia"
	militia.world = self
	add_child(militia)
	raids = Asalto.new()
	raids.name = "Raids"
	raids.world = self
	add_child(raids)
	alarm = Campana.new()
	alarm.name = "Alarm"
	alarm.world = self
	add_child(alarm)
	ruins = Ruins.new()
	ruins.name = "Ruins"
	ruins.world = self
	add_child(ruins)
	building.stamps.template_of = ruins.template_of
	villages = Villages.new()
	villages.name = "Villages"
	villages.world = self
	add_child(villages)
	factions = Factions.new()
	factions.name = "Factions"
	factions.world = self
	add_child(factions)
	caravans = Caravanas.new()
	caravans.name = "Caravans"
	caravans.world = self
	add_child(caravans)
	layers = Capas.new()
	layers.name = "Layers"
	layers.world = self
	add_child(layers)
	mining = Mineria.new()
	mining.name = "Mining"
	mining.world = self
	add_child(mining)
	rest = RestNet.new()
	rest.name = "Rest"
	rest.world = self
	add_child(rest)
	mapa = Mapa.new()
	mapa.name = "Mapa"
	mapa.world = self
	add_child(mapa)
	voyage = Travel.new()
	voyage.name = "Travel"
	voyage.world = self
	add_child(voyage)
	boats = Boats.new()
	mounts = Mounts.new()
	diving = Diving.new()
	fishing = Fishing.new()
	for e in [[boats, "Boats"], [mounts, "Mounts"], [diving, "Diving"], [fishing, "Fishing"]]:
		e[0].name = e[1]
		e[0].world = self
		add_child(e[0])
	bosses = Jefes.new()
	bosses.name = "Bosses"
	bosses.world = self
	add_child(bosses)
	air = Aire.new()
	air.name = "Air"
	air.world = self
	add_child(air)
	project = Proyecto.new()
	project.name = "Project"
	project.world = self
	add_child(project)
	achievements = Logros.new()
	achievements.name = "Achievements"
	achievements.world = self
	add_child(achievements)
	sky = Climate.new()
	sky.name = "Sky"
	sky.world = self
	add_child(sky)
	temp = Temperatura.new()
	temp.name = "Temp"
	temp.world = self
	add_child(temp)
	fire = Fuego.new()
	fire.name = "Fire"
	fire.world = self
	add_child(fire)
	ice = Hielo.new()
	ice.name = "Ice"
	ice.world = self
	add_child(ice)
	pack.sprites["eco_pararrayos"] = Fuego.rod_info()
	for k in AnimalArt.BUILDS:
		pack.sprites["eco_" + k] = AnimalArt.building(k)
	for k in ["invernadero", "brasero", "pozo_cubierto"]:
		pack.sprites["eco_" + k] = EcoSprites.info(k)
	look = Estilo.new()
	look.name = "Look"
	look.world = self
	add_child(look)
	var birds := Aves.new()
	birds.name = "Birds"
	birds.world = self
	add_child(birds)
	for k in ["horno", "fundicion"]:
		if not pack.sprites.has("eco_" + k):
			pack.sprites["eco_" + k] = ItemIcons.station_info("eco_" + k, k)

# ------------------------------------------------------------------ inicio / estado
func start(p_seed: int, p_radius: float, p_diffs: Dictionary = {}, p_time: float = 0.0, p_drops: Dictionary = {}, p_gen: int = WorldGen.GEN) -> void:
	_clear()
	gen = p_gen
	_prop_cache.clear()
	drops = p_drops
	_next_drop = 1
	for id in drops:
		_next_drop = maxi(_next_drop, int(id) + 1)
	pack = PackDB.get_instance()
	if ground == null:
		var g := Ground.new()
		g.load_pack(pack)
		ground = g if g.ok else null
	_water_mats.clear()
	_mats.clear()
	look.forget_land()
	wg = WorldGen.make(p_gen)
	wg.setup(p_seed, p_radius, pack, p_gen)
	wg.ice = ice.solid_tile
	seed_value = p_seed
	radius = p_radius
	diffs = p_diffs
	game_time = p_time
	layers.load_world()
	origin_x = 0.0
	origin_z = 0.0
	_gen_id += 1
	started = true

func _clear() -> void:
	building.clear()
	ruins.clear()
	bosses.clear()
	villages.clear()
	factions.clear()
	caravans.clear()
	militia.clear()
	alarm.clear()
	boats.clear()
	air.clear()
	project.clear()
	achievements.clear()
	voyage.clear()
	mounts.clear()
	diving.clear()
	fishing.clear()
	fire.clear()
	ice.clear()
	layers.clear()
	mining.clear()
	_rev.clear()
	eco.jobs.clear()
	eco.my_job = {}
	eco.gather_mult = 1.0
	for cc in chunks:
		chunks[cc]["node"].queue_free()
	chunks.clear()
	_pending.clear()
	_held.clear()
	_travels.clear()
	_mutex.lock()
	_done.clear()
	_mutex.unlock()
	for a in _dying:
		if is_instance_valid(a):
			a.queue_free()
	_dying.clear()
	for id in _drop_nodes:
		_drop_nodes[id].queue_free()
	_drop_nodes.clear()
	for f in _flying:
		f[0].queue_free()
	_flying.clear()

func apply_radius(r: float) -> void:
	radius = r
	if wg != null:
		wg.set_radius(r)
		var gid := _gen_id + 1
		var s := seed_value
		var df := diffs
		var gt := game_time
		start(s, r, df, gt, drops, gen)
		_gen_id = gid

func chunk_of(t: Vector2i) -> Vector2i:
	return Vector2i(floori(float(t.x) / CS), floori(float(t.y) / CS))

# ------------------------------------------------------------------ guardado
func _player_data(id: int) -> Dictionary:
	var d: Dictionary = saved_players.get(names.get(id, "?"), {}).duplicate(true)
	var pinv: Dictionary = inv.get(id, {}).duplicate(true)
	if eco.jobs.has(id):      # lo cobrado por la fabricación a medias vuelve al inventario
		var cost: Dictionary = Economy.recipes[eco.jobs[id]["r"]]["ingredientes"]
		for k in cost:
			var left := Inv.add(pinv, k, cost[k])
			if left > 0:
				pinv["res"][k] = int(pinv["res"].get(k, 0)) + left
	d["inv"] = pinv
	var p: Node = players_root.get_node_or_null(str(id)) if players_root != null else null
	if p != null:
		d["x"] = p.px
		d["z"] = p.pz
		d["hp"] = p.hp if p.hp > 0.0 else 100.0
		d["stamina"] = p.stamina
		d["food"] = p.food
		if p.loadout != "":
			d["loadout"] = p.loadout
	return d

## Un jugador que se va conserva sus cosas por nombre.
func forget_peer(id: int) -> void:
	boats.leave(id)
	air.leave(id)
	voyage.leave(id)
	mounts.leave(id)
	diving.stop(id)
	if inv.has(id) and names.has(id):
		saved_players[names[id]] = _player_data(id)
	eco.jobs.erase(id)
	inv.erase(id)
	guard.forget(id)

## Estado guardado de un jugador (el anfitrion lo recupera aunque cambie de nombre).
func saved_player(pname: String, id: int) -> Dictionary:
	if saved_players.has(pname):
		return saved_players[pname]
	return saved_players.get(host_name, {}) if id == 1 else {}

func load_state(data: Dictionary) -> void:
	guard.clear()
	saved_players = data.get("players", {}).duplicate(true)
	host_name = data.get("host", "")
	inv.clear()
	names.clear()
	chars.clear()
	used_profiles = data.get("perfiles", false)
	building.homes = data.get("homes", {}).duplicate(true)
	# partidas sin reloj: la hora empieza a contar ahora (08:00)
	clock.zero = float(data.get("clock0", data.get("time", 0.0)))
	difficulty = String(data.get("difficulty", "normal"))
	ruins.load_state(data)
	bosses.load_state(data.get("bosses", {}))
	villages.load_state(data)
	caravans.load_state(data.get("caravans", {}))
	mining.load_state(data)
	boats.load_state(data)
	air.load_state(data.get("air", {}))
	project.load_state(data.get("project", {}))
	achievements.load_state(data.get("achievements", {}))
	voyage.load_state(data.get("travel", {}))
	mounts.load_state(data)
	rest.load_state(data)
	mapa.load_state(data)
	animals.load_state(data.get("animals", {}))
	npcs.load_state(data.get("npcs", {}))
	militia.load_state(data.get("militia", {}))
	raids.load_state(data.get("raids", {}))
	factions.load_state(data.get("factions", {}))
	sky.season_days = int(data.get("season_days", 7))

func save_dict() -> Dictionary:
	var players := saved_players.duplicate(true)
	for id in inv:
		players[names.get(id, "?")] = _player_data(id)
	return {"seed": seed_value, "gen": gen, "radius": radius, "time": game_time, "diffs": diffs.duplicate(true),
		"players": players, "host": names.get(1, host_name), "drops": drops.duplicate(true),
		"homes": building.homes.duplicate(true), "perfiles": used_profiles,
		"clock0": clock.zero, "difficulty": difficulty, "season_days": sky.season_days,
		"beds": rest.beds.duplicate(true), "sacks": rest.sacks.duplicate(true), "animals": animals.save_data(),
		"npcs": npcs.save_data(), "militia": militia.save_data(), "raids": raids.save_data(),
		"ruins": ruins.save_data(), "maps": mapa.save_data(), "quests": mining.save_data(),
		"boats": boats.save_data(), "air": air.save_data(), "mounts": mounts.save_data(), "villages": villages.save_data(),
		"caravans": caravans.save_data(), "factions": factions.save_data(),
		"travel": voyage.save_data(), "bosses": bosses.save_data(),
		"project": project.save_data(), "achievements": achievements.save_data()}

# ------------------------------------------------------------------ diffs
func _d(cc: Vector2i, create: bool = false) -> Variant:
	if diffs.has(cc):
		return diffs[cc]
	if not create:
		return null
	diffs[cc] = {"rm": {}, "hits": {}, "bld": {}}
	return diffs[cc]

func is_removed(t: Vector2i) -> bool:
	var d: Variant = _d(chunk_of(t))
	return d != null and d["rm"].has(t)

func get_hits(t: Vector2i) -> int:
	var d: Variant = _d(chunk_of(t))
	return 0 if d == null else int(d["hits"].get(t, 0))

func get_bld(t: Vector2i) -> Dictionary:
	var d: Variant = _d(chunk_of(t))
	if d == null:
		return {}
	return d["bld"].get(t, {})

func all_buildings() -> Array:
	var res: Array = []
	for cc in diffs:
		for t in diffs[cc]["bld"]:
			res.append([t, diffs[cc]["bld"][t]])
	return res

func count_buildings(type: String) -> int:
	var n := 0
	for e in all_buildings():
		if e[1]["type"] == type:
			n += 1
	return n

# ------------------------------------------------------------------ recursos presentes y obstaculos
## Recurso generado en la casilla (cacheado; no mira los diffs).
func prop_info(t: Vector2i) -> Dictionary:
	if not _prop_cache.has(t):
		if _prop_cache.size() > 20000:
			_prop_cache.clear()
		_prop_cache[t] = wg.prop_at(t.x, t.y)
	return _prop_cache[t]

static func prop_pos(p: Dictionary) -> Vector2:
	return Vector2(p["t"].x + 0.5 + p["off"].x, p["t"].y + 0.5 + p["off"].y)

## Categoria del sprite: "tree", "rock" (rocas y menas), "bush" o "" (flores y hierbas, se pisan).
func _prop_class(p: Dictionary) -> String:
	var cat := String(pack.sprites.get(p["id"], {}).get("category", ""))
	if cat == "naturaleza/arboles":
		return "tree"
	if cat == "naturaleza/rocas" or cat == "naturaleza/minerales":
		return "rock"
	return "bush" if cat == "naturaleza/arbustos" else ""

## Radio que frena al caminar (solo el tronco en los arboles, no la copa).
func prop_solid_r(p: Dictionary) -> float:
	var sz: Array = pack.sprites.get(p["id"], {}).get("size_m", [1.0])
	match _prop_class(p):
		"tree":
			return clampf(float(sz[0]) * 0.07, 0.22, 0.38)
		"rock":
			return clampf(float(sz[0]) * 0.34, 0.25, 0.95)
		"bush":
			return clampf(float(sz[0]) * 0.27, 0.35, 0.6)
	return 0.0

## Radio que ocupa en el suelo: nada construido puede quedar dentro.
func prop_area_r(p: Dictionary) -> float:
	var c := _prop_class(p)
	if c == "rock" or c == "bush":
		return float(pack.sprites[p["id"]].get("size_m", [1.0])[0]) * 0.5
	return prop_solid_r(p) if c == "tree" else 0.05

static func rect_dist(p: Vector2, t: Vector2i, half: Vector2) -> float:
	var c := Vector2(t.x + 0.5, t.y + 0.5)
	return p.distance_to(p.clamp(c - half, c + half))

## Hay una construccion (cultivos incluidos) donde estaria el recurso.
func covered(p: Dictionary, margin: float = 0.0) -> bool:
	var pos := prop_pos(p)
	var r := prop_area_r(p) + margin
	var t: Vector2i = p["t"]
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if building.column_used(t + Vector2i(dx, dz)) and rect_dist(pos, t + Vector2i(dx, dz), Vector2(0.5, 0.5)) < r:
				return true
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var bt := t + Vector2i(dx, dz)
			var b := get_bld(bt)
			if not b.is_empty() and BUILD.has(b["type"]) and rect_dist(pos, bt, BUILD[b["type"]]["half"]) < r:
				return true
	return false

## El recurso que existe ahora mismo en la casilla, o {}.
func prop_present(t: Vector2i) -> Dictionary:
	if is_removed(t):
		return {}
	var p := prop_info(t)
	return {} if p.is_empty() or covered(p) else p

## Obstaculos cercanos a un punto: [cx, cz, medio_x, medio_z, radio]. Sale de la semilla y los diffs del servidor.
func solids_near(x: float, z: float) -> Array:
	var res: Array = []
	var base := Vector2i(floori(x), floori(z))
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var t := base + Vector2i(dx, dz)
			var b := get_bld(t)
			if not b.is_empty() and BUILD.get(b["type"], {}).get("solid", false) and not b.get("o", false):
				var h: Vector2 = BUILD[b["type"]]["half"]
				res.append([t.x + 0.5, t.y + 0.5, h.x, h.y, 0.0])
			var p := prop_present(t)
			if not p.is_empty():
				var r := prop_solid_r(p)
				if r > 0.0:
					res.append([t.x + 0.5 + p["off"].x, t.y + 0.5 + p["off"].y, 0.0, 0.0, r])
	res.append_array(building.solids(x, z))
	res.append_array(ruins.solids(x, z))
	res.append_array(villages.solids(x, z))
	return res

# ------------------------------------------------------------------ objetos en el suelo
func spawn_drop(item: String, n: int, pos: Vector2, dur: int = -1, wait: float = 0.0) -> int:
	while drops.size() >= MAX_DROPS:
		_bc("cl_drop_del", [drops.keys()[0], 0])
	var id := _next_drop
	_next_drop += 1
	var d := {"item": item, "n": n, "x": pos.x, "z": pos.y, "t": game_time}
	if dur > 0:
		d["d"] = dur
	if wait > 0.0:
		d["w"] = game_time + wait
	_bc("cl_drop_add", [id, d])
	return id

## Reparte lo que suelta un recurso en hasta 3 montoncitos alrededor de su sitio.
func _scatter(item: String, total: int, center: Vector2) -> void:
	var piles := mini(total, 3)
	var a0 := randf() * TAU
	for i in piles:
		var n := total / piles + (1 if i < total % piles else 0)
		var pos := center + Vector2.from_angle(a0 + TAU * i / piles) * randf_range(0.2, 0.55)
		if wg.tile_is_water(pos.x, pos.y) or absf(wg.ground_h(pos.x, pos.y) - wg.ground_h(center.x, center.y)) > 0.4:
			pos = center
		spawn_drop(item, n, pos)

func _tick_drops() -> void:
	for id in drops.keys():
		var d: Dictionary = drops[id]
		var age := game_time - float(d["t"])
		if age >= DROP_TTL and not String(d.get("item", "")).begins_with("pieza_"):     # las piezas del faro no se pierden
			_bc("cl_drop_del", [id, 0])
			continue
		if age < DROP_DELAY or game_time < float(d.get("w", 0.0)) or players_root == null:
			continue
		var best := 0
		var bd := PICK_R
		var pos := Vector2(d["x"], d["z"])
		for p in players_root.get_children():
			if p.hp <= 0.0 or not inv.has(p.peer_id) or Inv.room(inv[p.peer_id], d["item"]) <= 0:
				continue
			var dist := pos.distance_to(Vector2(p.px, p.pz))
			if dist <= bd and absf(wg.ground_h(pos.x, pos.y) - p.py) < 1.6:
				bd = dist
				best = p.peer_id
		if best != 0:
			var n := mini(int(d["n"]), Inv.room(inv[best], d["item"]))
			if n >= int(d["n"]):
				_bc("cl_drop_del", [id, best])
			else:       # no cabe todo: el resto se queda en el suelo
				var rest := d.duplicate()
				rest["n"] = int(d["n"]) - n
				_bc("cl_drop_add", [id, rest])
			give(best, d["item"], n, false, int(d.get("d", -1)))

func _drop_node(item: String) -> Node3D:
	var icon: Array = DROP_ICONS.get(item, [])
	if not icon.is_empty() and pack.sprites.has(icon[0]):
		var a := _new_actor(icon[0], self)
		a.spr.pixel_size *= float(icon[1])
		return a
	# sin icono en el pack: el del inventario, a media casilla
	var s := Sprite3D.new()
	s.texture = ItemIcons.icon(item)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.pixel_size = 1.0 / 56.0
	add_child(s)
	return s

func _update_drops(delta: float) -> void:
	for id in drops:
		var d: Dictionary = drops[id]
		if Vector2(d["x"] - focus_x, d["z"] - focus_z).length() > CS * ANIM_R:
			if _drop_nodes.has(id):
				_drop_nodes[id].queue_free()
				_drop_nodes.erase(id)
			continue
		if not _drop_nodes.has(id):
			var made := _drop_node(d["item"])
			made.set_meta("y", wg.ground_h(d["x"], d["z"]))
			_drop_nodes[id] = made
		var node: Node3D = _drop_nodes[id]
		var bob := 0.3 + 0.08 * sin(_clock * 3.0 + float(int(id) % 7))
		node.position = Vector3(d["x"] - origin_x, float(node.get_meta("y")) + bob, d["z"] - origin_z)
		if node is SpriteActor:
			node.update(0.0, cam_yaw)
	for f in _flying.duplicate():
		f[2] += delta
		var p: Node = players_root.get_node_or_null(str(f[1])) if players_root != null else null
		var target: Vector3 = f[0].position
		if p != null:
			target = p.position + Vector3(0, 0.9, 0)
		f[0].position = f[0].position.lerp(target, minf(1.0, delta * 14.0))
		if f[2] > 0.3 or p == null or f[0].position.distance_to(target) < FLY_R:
			f[0].queue_free()
			_flying.erase(f)

@rpc("authority", "call_remote", "reliable")
func cl_drop_add(id: int, d: Dictionary) -> void:
	drops[id] = d

@rpc("authority", "call_remote", "reliable")
func cl_drop_del(id: int, taker: int) -> void:
	Sfx.n().recogida(self, id, taker)
	drops.erase(id)
	if _drop_nodes.has(id):
		var node: Node3D = _drop_nodes[id]
		_drop_nodes.erase(id)
		if taker != 0:
			_flying.append([node, taker, 0.0])
		else:
			node.queue_free()

# ------------------------------------------------------------------ streaming de chunks
func _job(gid: int, w: WorldGen, cx: int, cz: int, rev: int) -> void:
	# cada tarea usa su propia copia (for_thread): los generadores de ruido no se comparten entre hilos
	var data := w.gen_chunk(cx, cz)
	var built := _build_ground(w, data)
	_mutex.lock()
	_done.append({"gid": gid, "rev": rev, "cc": Vector2i(cx, cz), "data": data, "surfs": built[0], "img": built[1]})
	_mutex.unlock()

## Mallas y textura de suelo de un chunk (ejecutable en hilo).
func _build_ground(w: WorldGen, data: Dictionary) -> Array:
	if ground == null:
		return [ChunkBuilder.build(w, data), null]
	var res := ground.compose(w, data)
	return [ChunkBuilder.build(w, data, res, ground, ground.phase(w)), res["img"]]

## `request`: false desde la altura (no se piden chunks nuevos).
func update_streaming(fx: float, fz: float, request: bool = true) -> void:
	focus_x = fx
	focus_z = fz
	if not started:
		return
	var ccx := floori(fx / CS)
	var ccz := floori(fz / CS)
	if absf(fx - origin_x) > REBASE_DIST or absf(fz - origin_z) > REBASE_DIST:
		_rebase(ccx * CS, ccz * CS)
	# resultados
	var budget := load_budget
	while budget > 0:
		_mutex.lock()
		var res: Variant = null
		if not _done.is_empty():
			res = _done.pop_front()
		_mutex.unlock()
		if res == null:
			break
		_pending.erase(res["cc"])
		if res["gid"] != _gen_id:
			continue
		var cc: Vector2i = res["cc"]
		if res["rev"] != _rev.get(cc, 0):
			continue            # se excavó mientras se generaba: se pide otra vez
		if chunks.has(cc) and chunks[cc]["rev"] != res["rev"]:
			_unload(cc)
		if (maxi(absi(cc.x - ccx), absi(cc.y - ccz)) <= UNLOAD_R or _held.has(cc)) and not chunks.has(cc):
			_instantiate(res["data"], res["surfs"], res["img"])
			budget -= 1
	# peticiones
	# hay que recoger las terminadas: si no, el pool guarda cada copia del generador hasta cerrar el motor (y revienta)
	for id in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_tasks.erase(id)
	if request and _pending.size() < MAX_JOBS:
		var want: Array = []
		for dz in range(-LOAD_R, LOAD_R + 1):
			for dx in range(-LOAD_R, LOAD_R + 1):
				var cc := Vector2i(ccx + dx, ccz + dz)
				if not chunks.has(cc) and not _pending.has(cc):
					want.append([dx * dx + dz * dz, cc])
		for cc in _held:      # lo precargado va primero
			if not chunks.has(cc) and not _pending.has(cc) and maxi(absi(cc.x - ccx), absi(cc.y - ccz)) > LOAD_R:
				want.append([-1, cc])
		for cc in _rev:      # y antes aún lo excavado, para que se vea al momento
			if chunks.has(cc) and chunks[cc]["rev"] != _rev[cc] and not _pending.has(cc):
				want.append([-2, cc])
		want.sort_custom(func(a, b): return a[0] < b[0])
		for w in want:
			if _pending.size() >= MAX_JOBS:
				break
			_pending[w[1]] = true
			_tasks.append(WorkerThreadPool.add_task(_job.bind(_gen_id, wg.for_thread(), w[1].x, w[1].y, _rev.get(w[1], 0))))
	# descarga (lo precargado se suelta cuando se llega o cuando caduca)
	for cc in _held.keys():
		if _clock > float(_held[cc]) or maxi(absi(cc.x - ccx), absi(cc.y - ccz)) <= LOAD_R:
			_held.erase(cc)
	for cc in chunks.keys():
		if maxi(absi(cc.x - ccx), absi(cc.y - ccz)) > UNLOAD_R and not _held.has(cc):
			_unload(cc)

## El terreno de esas casillas ha cambiado: sus chunks (y los vecinos que las tocan) se vuelven a generar.
func rebuild_tiles(tiles: Array) -> void:
	var mark := {}
	for t in tiles:
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				mark[chunk_of(t + Vector2i(dx, dz))] = true
	for cc in mark:
		_rev[cc] = int(_rev.get(cc, 0)) + 1

## Prepara en hilos los 9 chunks de alrededor de un punto lejano, antes de viajar allí.
func preload_area(x: float, z: float) -> void:
	var at := Vector2i(floori(x / CS), floori(z / CS))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			_held[at + Vector2i(dx, dz)] = _clock + PRELOAD_TTL

func area_ready(x: float, z: float) -> bool:
	var at := Vector2i(floori(x / CS), floori(z / CS))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if not chunks.has(at + Vector2i(dx, dz)):
				return false
	return true

# ------------------------------------------------------------------ traslados
## Servidor: lleva a un jugador (y los animales que lleve atados) a otro punto. "" o por qué no.
## Quien lo pida (p. ej. un agujero) debe haber validado antes que el jugador puede usarlo.
func travel(id: int, x: float, z: float) -> String:
	if not multiplayer.is_server():
		return "Solo el anfitrión"
	var p: Node = players_root.get_node_or_null(str(id)) if players_root != null else null
	if p == null or p.hp <= 0.0:
		return "No se puede viajar ahora"
	if not is_finite(x) or not is_finite(z) or wg.outside(x, z) or wg.ground_h(x, z) >= 1000.0:
		return "Fuera del mundo"
	if wg.liquid(x, z):
		return "Hay agua en el destino"
	# los animales se mueven al ver llegar al jugador: antes, el lazo se rompería por lejanía
	_travels[id] = {"x": x, "z": z, "until": game_time + TRAVEL_WAIT}
	_to(id, "cl_travel", [x, z])
	return ""

@rpc("authority", "call_remote", "reliable")
func cl_travel(x: float, z: float) -> void:
	preload_area(x, z)
	var p: Node = players_root.get_node_or_null(str(multiplayer.get_unique_id())) if players_root != null else null
	if p != null:
		p.teleport(x, z)
	traveled.emit(x, z)

func _tick_travels() -> void:
	for id in _travels.keys():
		var to: Dictionary = _travels[id]
		var p: Node = players_root.get_node_or_null(str(id)) if players_root != null else null
		if p == null or game_time > float(to["until"]):
			_travels.erase(id)
		elif Vector2(p.px - to["x"], p.pz - to["z"]).length() <= ARRIVE_R:
			_travels.erase(id)
			_bring_animals(id, to["x"], to["z"])

func _bring_animals(id: int, x: float, z: float) -> void:
	var n := 0
	for aid in animals.list:
		var a: Animal = animals.list[aid]
		if a.leader != id:
			continue
		var side := Vector2.from_angle(n * 1.3) * 0.9
		var ax := x + side.x
		var az := z + side.y
		if wg.liquid(ax, az) or absf(wg.ground_h(ax, az) - wg.ground_h(x, z)) > 0.4:
			ax = x
			az = z
		a.move_to(ax, az)
		animals.dirty = true
		n += 1

func load_around_sync(fx: float, fz: float, r: int) -> void:
	var ccx := floori(fx / CS)
	var ccz := floori(fz / CS)
	focus_x = fx
	focus_z = fz
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cc := Vector2i(ccx + dx, ccz + dz)
			if not chunks.has(cc):
				var data := wg.gen_chunk(cc.x, cc.y)
				var built := _build_ground(wg, data)
				_instantiate(data, built[0], built[1])

func _rebase(nx: float, nz: float) -> void:
	origin_x = nx
	origin_z = nz
	for cc in chunks:
		chunks[cc]["node"].position = Vector3(cc.x * CS - origin_x, 0, cc.y * CS - origin_z)

func _unload(cc: Vector2i) -> void:
	chunks[cc]["node"].queue_free()
	chunks.erase(cc)

func _material(bi: int, role: String) -> StandardMaterial3D:
	var key := "%d|%s" % [bi, role]
	if _mats.has(key):
		return _mats[key]
	var biome: String = wg.biome_ids[bi]
	var tid := pack.role_tile(biome, role)
	var tile: Dictionary = pack.tiles.get(tid, {})
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.vertex_color_use_as_albedo = true
	if not tile.is_empty():
		m.albedo_texture = tile["tex"]
		var n: int = tile["frames"]
		if n > 1:
			m.uv1_scale = Vector3(1.0 / n, 1, 1)
			_water_mats.append([m, n, tile["fps"]])
	_mats[key] = m
	return m

func _flat_material(tex: Texture2D, alpha: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.texture_repeat = false
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _ground_material(key: String, img: Image, alpha: bool, repeat: bool) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := _flat_material(ImageTexture.create_from_image(img), alpha)
		m.texture_repeat = repeat
		_mats[key] = m
	return _mats[key]

## Sombra de contacto al pie de los acantilados (solo color de vértice).
func _ao_material() -> StandardMaterial3D:
	if not _mats.has("ao"):
		var m := _flat_material(null, true)
		_mats["ao"] = m
	return _mats["ao"]

## Acantilados: bi >= 0 estilo del bioma; -1 roca de montaña; -2 montaña nevada.
func _cliff_material(bi: int, part: String) -> StandardMaterial3D:
	var key := "cl|%d|%s" % [bi, part]
	if not _mats.has(key):
		if part == "slope":   # ladera nevada: la misma textura del suelo del bioma
			for c in pack.biomes[wg.biome_ids[bi]].get("organic", {}).get("capas", []):
				if c["rol"] == "floor":
					var ms := _flat_material(pack._load_tex(c["superbloque"]), false)
					ms.texture_repeat = true
					_mats[key] = ms
					return ms
			return _material(bi, "floor")
		var d: Dictionary = {}
		if bi >= 0:
			d = pack.biomes[wg.biome_ids[bi]].get("cliff", {})
		else:
			d = pack.manifest.get("montana", {}).get("roca" if bi == -1 else "nieve", {})
		if not d.has(part):
			return _material(maxi(bi, 0), "cliff")
		var m := _flat_material(pack._load_tex(d[part]), part != "body" and part != "top")
		m.texture_repeat = true
		if part != "body" and part != "top":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if part != "foot" and not (part == "lip" and bi >= 0 and wg.biome_ids[bi] == "nieve") else BaseMaterial3D.TRANSPARENCY_ALPHA
			m.alpha_scissor_threshold = 0.45
		_mats[key] = m
	return _mats[key]

## Agua animada del superbloque del bioma (debajo de la textura del chunk).
func _water_material(bi: int) -> StandardMaterial3D:
	var key := "%d|agua" % bi
	if not _mats.has(key):
		var w: Dictionary = ground.water[bi]
		var m := _flat_material(ImageTexture.create_from_image(w["base"]), false)
		var n: int = w["frames"]
		m.texture_repeat = true
		m.uv1_scale = Vector3(1.0 / n, 1, 1)
		if n > 1:
			_water_mats.append([m, n, pack.tiles.get(pack.role_tile(wg.biome_ids[bi], "water"), {}).get("fps", 6.0)])
		_mats[key] = m
	return _mats[key]

func _instantiate(data: Dictionary, surfs: Array, img: Image = null) -> void:
	var cc := Vector2i(data["cx"], data["cz"])
	if chunks.has(cc):
		return
	var node := Node3D.new()
	node.name = "Chunk_%d_%d" % [cc.x, cc.y]
	node.position = Vector3(cc.x * CS - origin_x, 0, cc.y * CS - origin_z)
	var mesh := ArrayMesh.new()
	var tex: ImageTexture = ImageTexture.create_from_image(img) if img != null else null
	for s in surfs:
		if s["v"].is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s["v"]
		arrays[Mesh.ARRAY_TEX_UV] = s["uv"]
		arrays[Mesh.ARRAY_COLOR] = s["c"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat: StandardMaterial3D
		var role: String = s["role"]
		if role.begins_with("ground"):
			mat = _flat_material(tex, role == "ground_alpha")
		elif role == "ao":
			mat = _ao_material()
		elif role.begins_with("cl:"):
			mat = _cliff_material(s["bi"], role.substr(3))
		elif ground != null and role == "water":
			mat = _water_material(s["bi"])
		else:
			mat = _material(s["bi"], role)
		var land := role.begins_with("ground") or role.begins_with("cl:")
		mesh.surface_set_material(mesh.get_surface_count() - 1, look.land(mat, role) if land else mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	add_child(node)
	var entry := {"node": node, "props": {}, "blds": {}, "data": data, "rev": _rev.get(cc, 0)}
	chunks[cc] = entry
	building.on_chunk(cc)
	ruins.on_chunk(cc, entry)
	villages.on_chunk(cc, entry)
	for p in data["props"]:
		if not is_removed(p["t"]) and not covered(p):
			_spawn_prop(entry, p)
	var d: Variant = _d(cc)
	if d != null:
		for t in d["bld"]:
			_spawn_bld(entry, t, d["bld"][t])

func _tile_h(_entry: Dictionary, t: Vector2i) -> float:
	return wg.ground_h(t.x + 0.5, t.y + 0.5)

func _new_actor(id: String, parent: Node3D) -> SpriteActor:
	var a := SpriteActor.new()
	parent.add_child(a)
	a.setup(pack.sprites[id], pack.px_per_m)
	look.dress(a)
	return a

func _spawn_prop(entry: Dictionary, p: Dictionary) -> void:
	var t: Vector2i = p["t"]
	if not pack.sprites.has(p["id"]):
		return
	var cc := chunk_of(t)
	var a := _new_actor(p["id"], entry["node"])
	var y: float = p["y"] if p.has("y") else wg.ground_h(t.x + 0.5 + p["off"].x, t.y + 0.5 + p["off"].y)
	a.position = Vector3(t.x - cc.x * CS + 0.5 + p["off"].x, y, t.y - cc.y * CS + 0.5 + p["off"].y)
	a.yaw = float(wg.hsh(t.x, t.y, 23) % 8) * PI / 4.0
	a.set_meta("kind", p["kind"])
	a.set_meta("tile", t)
	entry["props"][t] = a
	_settle(a, get_hits(t))

func _spawn_bld(entry: Dictionary, t: Vector2i, b: Dictionary) -> void:
	var def: Dictionary = BUILD.get(b["type"], {})
	if def.is_empty() or not pack.sprites.has(def["sprite"]):
		return
	if entry["blds"].has(t):
		return
	var cc := chunk_of(t)
	var a := _new_actor(def["sprite"], entry["node"])
	a.position = Vector3(t.x - cc.x * CS + 0.5, _tile_h(entry, t), t.y - cc.y * CS + 0.5)
	a.set_meta("tile", t)
	entry["blds"][t] = a

## Estado visual estatico de un prop segun los golpes recibidos.
func _settle(a: SpriteActor, hits: int) -> void:
	var kind: String = a.get_meta("kind")
	var hp: int = ToolTiers.HP
	if hits > 0 and a.has_anim("cracking") and float(hits) / hp >= 0.4:
		a.show_frame("cracking", clampi(int(float(hits) / hp * 4.0), 0, 3))
	else:
		a.play("idle", true, true)

func _prop_entry(t: Vector2i) -> Dictionary:
	var cc := chunk_of(t)
	return chunks.get(cc, {})

func _visual_hit(t: Vector2i, hits: int, removed: bool) -> void:
	var e := _prop_entry(t)
	if e.is_empty() or not e["props"].has(t):
		return
	var a: SpriteActor = e["props"][t]
	if removed:
		e["props"].erase(t)
		var anim := "break" if a.has_anim("break") else ("fall" if a.has_anim("fall") else "")
		if anim != "":
			a.play(anim, false, true)
		else:
			a.fade = 0.4
		a.set_meta("dying", true)
		_dying.append(a)
		return
	var hitanim := "hit" if a.has_anim("hit") else ("shake" if a.has_anim("shake") else "")
	if hitanim != "":
		a.play(hitanim, false, true)
		a.set_meta("settle_hits", hits)
	else:
		_settle(a, hits)

# ------------------------------------------------------------------ bucle
func _process(delta: float) -> void:
	if not started:
		return
	_clock += delta
	for wm in _water_mats:
		var f := int(_clock * float(wm[2])) % int(wm[1])
		wm[0].uv1_offset = Vector3(float(f) / float(wm[1]), 0, 0)
	_update_drops(delta)
	var ccx := floori(focus_x / CS)
	var ccz := floori(focus_z / CS)
	for cc in chunks:
		if maxi(absi(cc.x - ccx), absi(cc.y - ccz)) > ANIM_R:
			continue
		var e: Dictionary = chunks[cc]
		for t in e["props"]:
			var a: SpriteActor = e["props"][t]
			Occlusion.apply(a, players_root, local_id, cam_yaw, delta)
			Estilo.sync(a)
			a.update(delta, cam_yaw)
			if a.finished and a.has_meta("settle_hits"):
				var h: int = a.get_meta("settle_hits")
				a.remove_meta("settle_hits")
				_settle(a, h)
		for t in e["blds"]:
			e["blds"][t].update(delta, cam_yaw)
	for a in _dying.duplicate():
		if not is_instance_valid(a):
			_dying.erase(a)
			continue
		if a.is_queued_for_deletion():
			_dying.erase(a)
			continue
		a.update(delta, cam_yaw)
		Estilo.sync(a)
		if a.fade < 0.0 and a.finished:
			a.fade = 0.4
	if multiplayer.is_server():
		voyage.run(delta)        # llama a sim_step una vez, o muchas si se está acelerando

## Un paso de la simulación del anfitrión (lo que pasa al esperar).
func sim_step(delta: float) -> void:
	game_time += delta
	_acc_prod += delta
	eco.tick(delta)
	combat.tick(delta)
	guard.tick(delta)
	enemies.tick(delta)
	bosses.tick(delta)
	_tick_travels()
	animals.tick(delta)
	npcs.tick(delta)
	squads.tick(delta)
	militia.tick(delta)
	raids.tick(delta)
	alarm.tick(delta)
	mounts.tick(delta)
	boats.tick(delta)
	air.tick(delta)
	diving.tick(delta)
	fishing.tick(delta)
	rest.tick(delta)
	ruins.tick(delta)
	villages.tick(delta)
	factions.tick(delta)
	caravans.tick(delta)
	fire.tick(delta)
	defense.tick(delta)      # después de mover a todos: las trampas corrigen posiciones
	_acc_regrow += delta
	if _acc_prod >= 1.0:
		eco.produce(_acc_prod)
		_acc_prod = 0.0
	_acc_drop += delta
	if _acc_drop >= 0.1:
		_acc_drop = 0.0
		_tick_drops()
	if _acc_regrow >= 5.0:
		_tick_regrow()
		_acc_regrow = 0.0

# ------------------------------------------------------------------ consultas para el cliente
func props_near(x: float, z: float, r: float) -> Array:
	var res: Array = []
	var ccx := floori(x / CS)
	var ccz := floori(z / CS)
	var rc := int(ceil(r / CS))
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var e: Dictionary = chunks.get(Vector2i(ccx + dx, ccz + dz), {})
			for t in e.get("props", {}):
				var a: SpriteActor = e["props"][t]
				var kind: String = a.get_meta("kind")
				if not HARV.has(kind):
					continue
				var d := Vector2(t.x + 0.5 - x, t.y + 0.5 - z).length()
				if d <= r:
					res.append({"tile": t, "kind": kind, "dist": d, "actor": a, "type": "prop"})
			for t in e.get("blds", {}):
				var d2 := Vector2(t.x + 0.5 - x, t.y + 0.5 - z).length()
				if d2 <= r:
					res.append({"tile": t, "kind": get_bld(t).get("type", ""), "dist": d2, "actor": e["blds"][t], "type": "bld"})
	res.sort_custom(func(a, b): return a["dist"] < b["dist"])
	return res

## Rayo -> punto del terreno. Devuelve [wx, wz, y] en float64 o [] si falla.
func pick_ground(o: Vector3, d: Vector3, ref_y: float) -> Array:
	if wg == null or absf(d.y) < 0.001:
		return []
	var t := (ref_y + 8.0 - o.y) / d.y
	var last_t := t
	for i in 260:
		var p := o + d * t
		var gh := wg.ground_h(p.x + origin_x, p.z + origin_z)
		if p.y <= gh:
			var lo := last_t
			var hi := t
			for k in 6:
				var mid := (lo + hi) * 0.5
				var pm := o + d * mid
				if pm.y <= wg.ground_h(pm.x + origin_x, pm.z + origin_z):
					hi = mid
				else:
					lo = mid
			var pf := o + d * hi
			return [pf.x + origin_x, pf.z + origin_z, pf.y]
		last_t = t
		t += 0.25
	return []

func can_place(type: String, t: Vector2i) -> String:
	if not BUILD.has(type):
		return "Edificio desconocido"
	var lv := wg.level(t.x, t.y)
	if lv >= 1000 or wg.off_limits(t.x, t.y):
		return "Fuera de zona"
	if wg.solid_tile(t.x, t.y):
		return "Es roca maciza"
	if wg.is_water_tile(t.x, t.y, lv):
		return "No se puede construir en el agua"
	if wg.ramp_at(t.x, t.y, lv) != WorldGen.NONE_RAMP:
		return "Terreno inclinado"
	if not get_bld(t).is_empty() or building.column_used(t):
		return "Casilla ocupada"
	if not building.site_at(t).is_empty():
		return Building.SITE_WHY
	if not layers.hole_at(t).is_empty():
		return "Hay un agujero"
	var half: Vector2 = BUILD[type]["half"]
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var p := prop_present(t + Vector2i(dx, dz))
			if p.is_empty() or _prop_class(p) == "":
				continue
			if (dx == 0 and dz == 0) or rect_dist(prop_pos(p), t, half) < prop_area_r(p):
				return "Hay un obstáculo en la casilla"
	if players_root != null:
		for pl in players_root.get_children():
			if rect_dist(Vector2(pl.px, pl.pz), t, half) < Movement.RAD:
				return "Hay un jugador en la casilla"
	if Vector2(t).length() < 2.0:
		return "Demasiado cerca del inicio"
	return ""

## Dirección al pozo cubierto al alcance de la mano, o cero.
func well_dir(pos: Vector2) -> Vector2:
	var base := Vector2i(floori(pos.x), floori(pos.y))
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var t := base + Vector2i(dx, dz)
			var at := Vector2(t.x + 0.5, t.y + 0.5)
			if get_bld(t).get("type", "") == "pozo_cubierto" and at.distance_to(pos) <= WELL_REACH:
				return (at - pos).normalized() if at != pos else Vector2.DOWN
	return Vector2.ZERO

func has_items(peer_inv: Dictionary, cost: Dictionary) -> bool:
	return Inv.has(peer_inv, cost)

func upgrade_cost(b: Dictionary) -> Dictionary:
	return Eco.upgrade_cost(b)

func respawn_point(id: int, pname: String = "") -> Vector2:
	var bed: Variant = rest.bed_point()
	if bed != null:
		return bed
	var home: Variant = building.home_point()
	if home != null:
		return home
	for e in all_buildings():
		var b: Dictionary = e[1]
		var mine: bool = b["owner_name"] == pname if b.get("owner_name", "") != "" and pname != "" else b["owner"] == id
		if b["type"] == "fogata" and mine:
			return Vector2(e[0].x + 0.5, e[0].y + 1.6)
	return Vector2(0.5, 0.5)

# ------------------------------------------------------------------ montura, barcos, buceo y pesca (scripts/explore/)
## F / X (o clic con la caña) del jugador local. true = atendida.
func explore_use(p: Player, item: String) -> bool:
	if air.craft_of(p.peer_id) != -1:
		return air.act(p, item)
	return air.act(p, item) or diving.act(p, item) or fishing.act(p, item) or boats.act(p, item) or mounts.act(p, item)

func explore_prompt(p: Player, item: String) -> String:
	if air.craft_of(p.peer_id) != -1:
		return air.prompt(p, item)
	for s in [air, diving, fishing, mounts, boats]:
		var t: String = s.prompt(p, item)
		if t != "":
			return t
	return ""

## U / cruceta arriba: alforjas o carga del barco.
func explore_cargo(p: Player) -> bool:
	if air.craft_of(p.peer_id) != -1:
		return air.open_cargo(p)
	return (boats.boat_of(p.peer_id) == 0 and mounts.open_cargo(p)) or boats.open_cargo(p) or air.open_cargo(p)

# ------------------------------------------------------------------ red: utilidades
func _sender() -> int:
	var s := multiplayer.get_remote_sender_id()
	return 1 if s == 0 else s

func _has_remote() -> bool:
	return multiplayer.has_multiplayer_peer() and not multiplayer.get_peers().is_empty()

## Ejecuta localmente (servidor) y envia a todos los clientes.
func _bc(m: String, args: Array) -> void:
	callv(m, args)
	if _has_remote():
		callv("rpc", [m] + args)

func _to(peer: int, m: String, args: Array) -> void:
	if m == "cl_travel":
		guard.grant(peer, Vector2(args[0], args[1]))
	if peer == multiplayer.get_unique_id():
		callv(m, args)
	else:
		callv("rpc_id", [peer, m] + args)

## Como _bc, pero hacia un componente hijo (Layers...).
func _bc_node(node: Node, m: String, args: Array) -> void:
	node.callv(m, args)
	if _has_remote():
		node.callv("rpc", [m] + args)

## Como _to, pero hacia un componente hijo (Rest...).
func _to_node(node: Node, peer: int, m: String, args: Array) -> void:
	if peer == multiplayer.get_unique_id():
		node.callv(m, args)
	else:
		node.callv("rpc_id", [peer, m] + args)

## Peticion cliente -> servidor.
func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func _player_pos(id: int) -> Variant:
	if players_root == null:
		return null
	var p := players_root.get_node_or_null(str(id))
	if p == null:
		return null
	return Vector2(p.px, p.pz)

func _in_range(id: int, tx: int, tz: int, r: float) -> bool:
	var pp: Variant = _player_pos(id)
	if pp == null:
		return false
	return Vector2(tx + 0.5 - pp.x, tz + 0.5 - pp.y).length() <= r

func give(id: int, item: String, n: int, silent: bool = false, dur: int = -1) -> void:
	if not inv.has(id):
		inv[id] = {}
	var i: Dictionary = inv[id]
	var left := Inv.add(i, item, n, dur)
	Inv.auto_bag(i)
	if left > 0:      # no cabe: al suelo, a los pies (o en reserva si no hay jugador)
		var p: Variant = _player_pos(id)
		if p != null:
			spawn_drop(item, left, p, dur, 4.0)
			_to(id, "cl_msg", ["Inventario lleno: %d %s al suelo." % [left, Economy.name_of(item).to_lower()]])
		else:
			i["res"][item] = int(i["res"].get(item, 0)) + left
	send_inv(id)
	if not silent and n - left > 0:
		_to(id, "cl_msg", ["+%d %s" % [n - left, Economy.name_of(item)]])
	eco.check_milestones(id)

func send_inv(id: int) -> void:
	_to(id, "cl_inv", [Inv.norm(inv[id])])

func take(id: int, cost: Dictionary) -> void:
	Inv.remove(inv[id], cost)
	send_inv(id)

# ------------------------------------------------------------------ bloques
## Peticiones de construcción por bloques (las atiende el nodo Building del servidor).
func building_ask(m: String, args: Array) -> void:
	if multiplayer.is_server():
		building.callv(m, args)
	else:
		building.callv("rpc_id", [1, m] + args)

func _bc_blk(k: Vector3i, b: Dictionary) -> void:
	_bc("cl_blk", [k, b])

@rpc("authority", "call_remote", "reliable")
func cl_blk(k: Vector3i, b: Dictionary) -> void:
	Sfx.n().bloque(self, k, b)
	building.apply(k, b)

@rpc("authority", "call_remote", "reliable")
func cl_home(k: Vector3i) -> void:
	building.my_home = k

# ------------------------------------------------------------------ red: servidor
@rpc("any_peer", "call_remote", "reliable")
func srv_join(pname: String, color_html: String, profile: Dictionary = {}) -> void:
	if not guard.admit(false, true):
		return
	if not multiplayer.is_server():
		return
	var id := _sender()
	if id != 1:
		if names.has(id):      # ya está dentro: no se cambia de nombre ni de inventario a mitad
			return
		var taken: Array = []
		for other in Array(multiplayer.get_peers()) + [1]:
			if other != id and names.has(other):
				taken.append(names[other])
		pname = Guard.clean_name(pname, taken)
		if not Color.html_is_valid(color_html):
			color_html = "#ffffff"
	names[id] = pname
	colors[id] = Color.html(color_html)
	chars[id] = str(profile.get("role", "")).left(64)
	if not inv.has(id):
		# el inventario viaja con el personaje; uno sin estrenar recoge lo que el mundo guardara a su nombre
		if profile.get("inv") is Dictionary:
			inv[id] = profile["inv"].duplicate(true) if id == 1 else Guard.clean_inv(profile["inv"])
		elif not profile.is_empty() and used_profiles and not saved_players.has(pname):
			inv[id] = {}
		else:
			inv[id] = Inv.from_old(saved_player(pname, id).get("inv", {}).duplicate(true))
	if not profile.is_empty():
		used_profiles = true
	Inv.norm(inv[id])
	_to(id, "cl_init", [seed_value, radius, diffs, game_time, drops, gen])
	send_inv(id)
	clock.send(id)
	ruins.join(id)
	rest.join(id)
	mapa.join(id)
	fire.join(id)
	building.send_home(id)
	animals.join(id)
	npcs.join(id)
	raids.join(id)
	factions.join(id)
	alarm.join(id)
	boats.join(id)
	air.join(id)
	project.join(id)
	achievements.join(id)
	voyage.join(id)
	bosses.join(id)
	mounts.join(id)
	diving.join(id)
	join_done.emit(id)

@rpc("any_peer", "call_remote", "reliable")
func srv_harvest(tx: int, tz: int) -> void:
	if not guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _sender()
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_hit.get(id, -10.0)) < hit_cooldown:
		return
	if not _in_range(id, tx, tz, 4.5):
		return
	var t := Vector2i(tx, tz)
	if is_removed(t):
		return
	var p := prop_present(t)
	if p.is_empty() or not HARV.has(p["kind"]):
		return
	_last_hit[id] = now
	animals.on_harvest(id, t)
	factions.on_harvest(id, t)
	var kind: String = p["kind"]
	var h: Dictionary = HARV[kind]
	var pinv: Dictionary = Inv.norm(inv.get_or_add(id, {}))
	var dmg := ToolTiers.damage(pinv, kind)
	if dmg <= 0:
		_to(id, "cl_msg", ["Necesitas un pico de piedra o mejor."])
		return
	var table: Array = Economy.data["recursos"].get(p["id"] if kind == "ore" else kind, Economy.data["recursos"].get(kind, []))
	var hits := get_hits(t) + ceili(dmg * eco.gather_mult)
	var cc := chunk_of(t)
	var d: Dictionary = _d(cc, true)
	if h["tool"] != "":
		var slot := Inv.best_tool(pinv, h["tool"])
		if slot >= 0:
			eco.wear(id, slot)
	if hits >= ToolTiers.HP:
		d["rm"][t] = game_time
		d["hits"].erase(t)
		_bc("cl_hit", [tx, tz, hits, true])
		for e in table:
			if randf() < float(e["p"]):
				var n := randi_range(int(e["min"]), int(e["max"]))
				if n > 0:
					_scatter(e["id"], n, prop_pos(p))
	else:
		d["hits"][t] = hits
		_bc("cl_hit", [tx, tz, hits, false])

@rpc("any_peer", "call_remote", "reliable")
func srv_consume(item: String) -> void:
	if not guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _sender()
	if Economy.food_of(item).is_empty() or not has_items(inv.get(id, {}), {item: 1}):
		return
	take(id, {item: 1})
	guard.ate(id, item)
	_to(id, "cl_consumed", [item])

@rpc("authority", "call_remote", "reliable")
func cl_consumed(item: String) -> void:
	consumed.emit(item)

## Coloca una estación o edificio: gasta el objeto fabricado.
@rpc("any_peer", "call_remote", "reliable")
func srv_place(type: String, tx: int, tz: int) -> void:
	if not guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _sender()
	if not BUILD.has(type) or air.aloft(id):
		return
	var t := Vector2i(tx, tz)
	if not _in_range(id, tx, tz, 10.0):
		_to(id, "cl_msg", ["Demasiado lejos."])
		return
	var why := can_place(type, t)
	if why != "":
		_to(id, "cl_msg", [why])
		return
	if not has_items(inv.get(id, {}), {type: 1}):
		_to(id, "cl_msg", ["No tienes: %s." % BUILD[type]["label"].to_lower()])
		return
	take(id, {type: 1})
	var b := {"type": type, "level": 1, "owner": id, "owner_name": names.get(id, ""), "stock": 0.0, "items": {}, "buf": {}}
	_d(chunk_of(t), true)["bld"][t] = b
	_bc("cl_bld", [tx, tz, b])
	_to(id, "cl_msg", ["Colocado: %s" % BUILD[type]["label"]])

## Mejora un edificio de producción; en una estación (o cofre vacío) la desmonta y devuelve el objeto.
@rpc("any_peer", "call_remote", "reliable")
func srv_upgrade(tx: int, tz: int) -> void:
	if not guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _sender()
	var t := Vector2i(tx, tz)
	var b := get_bld(t)
	if b.is_empty() or not _in_range(id, tx, tz, 6.0):
		return
	var label: String = BUILD[b["type"]]["label"]
	if not BUILD[b["type"]].has("prod"):
		if not b.get("items", {}).is_empty():
			_to(id, "cl_msg", ["Vacía el cofre antes de desmontarlo."])
			return
		animals.on_dismantle(id, b)
		_d(chunk_of(t))["bld"].erase(t)
		_bc("cl_bld", [tx, tz, {}])
		give(id, b["type"], 1)
		return
	var cost := upgrade_cost(b)
	if cost.is_empty():
		_to(id, "cl_msg", ["Nivel máximo."])
		return
	if not has_items(inv.get(id, {}), cost):
		_to(id, "cl_msg", ["Para mejorar faltan: " + Economy.ingredients_text(cost)])
		return
	take(id, cost)
	b["level"] += 1
	_bc("cl_bld", [tx, tz, b])
	_to(id, "cl_msg", ["%s mejorado al nivel %d" % [label, b["level"]]])

@rpc("any_peer", "call_remote", "reliable")
func srv_interact(tx: int, tz: int) -> void:
	if not guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := _sender()
	var t := Vector2i(tx, tz)
	var b := get_bld(t)
	if b.is_empty() or not _in_range(id, tx, tz, 4.5):
		return
	var def: Dictionary = BUILD[b["type"]]
	if animals.interact_bld(id, t, b) or npcs.interact_bld(id, t, b) or militia.interact_bld(id, t, b):
		return
	if def.has("prod"):
		eco.collect(id, t, b)
	elif b["type"] == "cofre":
		_use_chest(id, t, b)

## Paso rápido sin abrir el cofre: guarda los materiales (no la barra rápida ni las herramientas); si no hay, los saca.
func _use_chest(id: int, t: Vector2i, b: Dictionary) -> void:
	var pinv: Dictionary = Inv.norm(inv.get_or_add(id, {}))
	Slots.box(b)
	var moved := 0
	for i in range(Inv.HOTBAR, pinv["s"].size()):
		var sl: Variant = pinv["s"][i]
		if sl != null and Economy.stack_of(sl["id"]) > 1:
			var n := int(sl["n"])
			var left := Slots.insert(b["s"], 0, b["s"].size(), sl)
			moved += n - left
			if left <= 0:
				pinv["s"][i] = null
			else:
				sl["n"] = left
	var took := moved == 0
	if took:
		moved = Slots.bulk(pinv, b, "take_all")
	Slots.sync(b)
	Inv.refill(pinv)
	send_inv(id)
	_to(id, "cl_msg", ["%s: %d" % ["Sacado del cofre" if took else "Guardado en el cofre", moved]])
	_bc("cl_bld", [t.x, t.y, b])

@rpc("any_peer", "call_remote", "reliable")
func srv_set_radius(r: float) -> void:
	if not guard.admit(false):
		return
	if not multiplayer.is_server() or _sender() != 1:
		return
	if not is_finite(r) or r < 100.0 or r > 1.0e7:
		return
	_bc("cl_radius", [r])

func _tick_regrow() -> void:
	for cc in diffs.keys():
		var rm: Dictionary = diffs[cc]["rm"]
		for t in rm.keys():
			var p := prop_info(t)
			# solo los mundos nuevos (gen 2) dejan sin volver árboles, rocas grandes y vetas
			if not p.is_empty() and ((gen >= 2 and not WorldGen.respawns(p)) or _regrow_blocked(p)):
				continue
			var rg: float = 240.0
			if not p.is_empty() and HARV.has(p["kind"]):
				rg = HARV[p["kind"]]["regrow"]
			if game_time - float(rm[t]) >= rg:
				rm.erase(t)
				diffs[cc]["hits"].erase(t)
				_bc("cl_regrow", [t.x, t.y])

func _regrow_blocked(p: Dictionary) -> bool:
	if covered(p, REGROW_MARGIN) or not layers.hole_at(p["t"]).is_empty():
		return true
	if players_root != null:
		for pl in players_root.get_children():
			if prop_pos(p).distance_to(Vector2(pl.px, pl.pz)) < prop_area_r(p) + PLAYER_MARGIN:
				return true
	return false

# ------------------------------------------------------------------ red: clientes
@rpc("authority", "call_remote", "reliable")
func cl_init(p_seed: int, p_radius: float, p_diffs: Dictionary, p_time: float, p_drops: Dictionary, p_gen: int) -> void:
	if multiplayer.is_server():
		init_received.emit()
		return
	start(p_seed, p_radius, p_diffs, p_time, p_drops, p_gen)
	init_received.emit()

@rpc("authority", "call_remote", "reliable")
func cl_hit(tx: int, tz: int, hits: int, removed: bool) -> void:
	var t := Vector2i(tx, tz)
	Sfx.n().golpe(self, t, removed)
	if not multiplayer.is_server():
		var d: Dictionary = _d(chunk_of(t), true)
		if removed:
			d["rm"][t] = game_time
			d["hits"].erase(t)
		else:
			d["hits"][t] = hits
	_visual_hit(t, hits, removed)

@rpc("authority", "call_remote", "reliable")
func cl_regrow(tx: int, tz: int) -> void:
	var t := Vector2i(tx, tz)
	if not multiplayer.is_server():
		var d: Variant = _d(chunk_of(t))
		if d != null:
			d["rm"].erase(t)
			d["hits"].erase(t)
	var e := _prop_entry(t)
	if not e.is_empty() and not e["props"].has(t):
		var p := prop_present(t)
		if not p.is_empty():
			_spawn_prop(e, p)

@rpc("authority", "call_remote", "reliable")
func cl_bld(tx: int, tz: int, b: Dictionary) -> void:
	var t := Vector2i(tx, tz)
	Sfx.n().edificio(self, t, b)
	if not multiplayer.is_server():
		var d: Dictionary = _d(chunk_of(t), true)
		if b.is_empty():
			d["bld"].erase(t)
		else:
			d["bld"][t] = b
	var e := _prop_entry(t)
	if not e.is_empty() and not b.is_empty():
		_spawn_bld(e, t, b)
	if not b.is_empty():
		_hide_covered(t)
	elif not e.is_empty() and e["blds"].has(t):
		e["blds"][t].queue_free()
		e["blds"].erase(t)
	buildings_changed.emit()

## Quita de la vista lo que quede debajo de una construccion nueva.
func _hide_covered(t: Vector2i) -> void:
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var pt := t + Vector2i(dx, dz)
			var e := _prop_entry(pt)
			if not e.is_empty() and e["props"].has(pt) and covered(prop_info(pt)):
				e["props"][pt].queue_free()
				e["props"].erase(pt)

@rpc("authority", "call_remote", "reliable")
func cl_inv(i: Dictionary) -> void:
	my_inv = i
	inventory_changed.emit(i)

@rpc("authority", "call_remote", "reliable")
func cl_msg(text: String) -> void:
	Sfx.n().mensaje(text)
	message.emit(text)

@rpc("authority", "call_remote", "reliable")
func cl_radius(r: float) -> void:
	apply_radius(r)
	message.emit("Radio del mundo: %d m" % int(r))
