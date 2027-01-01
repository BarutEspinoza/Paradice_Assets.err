# © 2026 Byleem Codex.
class_name Player
extends Node3D
## Jugador. La autoridad (el cliente propietario) calcula el movimiento; px/pz/py/facing/moving/hp se replican
## con MultiplayerSynchronizer. Las posiciones son float64 y se convierten a coordenadas locales (origen flotante).

var peer_id: int = 1
var pname: String = "Jugador"
var char_id := ""                  # atuendo del personaje elegido ("" = según el nombre)
var tint: Color = Color.WHITE
var px: float = 0.0
var pz: float = 0.0
var py: float = 1.0
var facing: float = 0.0
var moving: bool = false
var hp: float = 100.0
var stamina: float = 100.0        # aguante (replicado y guardado)
var exhausted := false            # al llegar a 0: sin esprintar ni rodar hasta recuperarse un poco
var weather_regen_mult := 1.0     # gancho para el frío y el calor
var stamina_regen_mult := 1.0     # gancho para el hambre (< 1 recupera mas despacio)
var food: float = 100.0           # comida 0-100 (replicada y guardada); poca comida: no se recupera aguante
var _hp_seen := -1.0
var _heal_t := 0.0
var _starve_t := 0.0
var _rest_t := 10.0               # s sin gastar aguante
# animacion y equipo (replicados)
var anim: String = "idle"
var anim_seq: int = 0             # cambia cada vez que empieza una accion (reinicia la animacion remota)
var anim_speed: float = 1.0
var loadout: String = ""          # CharLayers.encode; "" = el propio del personaje
var anim_start: float = 0.0       # fraccion de la animacion en la que arranca (fase de las piernas; replicado)

var world: World
var actor: SpriteActor
var label: Label3D
var _label_y := 2.2
var st := Movement.State.new()
var dx: float = 0.0   # posicion mostrada (suavizada) para jugadores remotos
var dz: float = 0.0
var dy: float = 1.0
var input_enabled: bool = true
var ride: Dictionary = {}          # montado, en barco o buceando (scripts/explore/): {type, by, h}
var build_mode := false            # construyendo: atacar/bloquear/rodar pasan a colocar/quitar/girar
var injected_dir: Vector2 = Vector2.ZERO   # para pruebas/automatizacion
var sprint_lock := false                  # L3 alterna correr sin mantener el boton
var _placed := false
var spawn_x: float = 0.0
var spawn_z: float = 0.0
signal died
signal hurt(amount: float)
signal gather_hit(entry: Dictionary)   # fotograma de impacto al recoger: aqui se pide al servidor
signal consume(item: String)            # fotograma "consume" al comer: el servidor quita el objeto
signal rolled                           # empieza a rodar (el servidor abre la ventana sin daño)
signal swung(heavy: bool)               # impacto de un golpe (el servidor decide a quién y cuánto)
signal drew                             # empieza a tensar el arco
signal shot                             # suelta la flecha

const WALK_SPEED := 1.8
const CROUCH_SPEED := 1.6
# velocidad (m/s) a la que cada ciclo no desliza los pies
const NATURAL := {"walk": 1.9, "run": 4.2, "sprint": 6.4, "crouch_walk": 1.6, "block_walk": 1.6, "swim": 1.4, "walk_hurt": 0.9}
const HEAVY_HOLD := 0.35
const ROLL_COOLDOWN := 0.2
const STAMINA_MAX := 100.0
const SPRINT_DRAIN := 10.0        # por segundo
const COST_ROLL := 20.0
const COST_HEAVY := 25.0
const COST_JUMP := 6.0
const REGEN_DELAY := 1.0
const REGEN_RATE := 22.0          # por segundo
const RECOVERED := 25.0           # se deja de estar agotado
const TIRED_SPEED := 0.7
const SWIM_SPEED := 1.6
const SWIM_DRAIN := 5.0           # por segundo nadando
const FLOAT_DRAIN := 1.5          # por segundo flotando
const RUN_ATTACK_FROM := 2.8      # m/s: a partir de aqui el ataque en marcha es el de carrera
const MOVING_ATTACK_SPEED := 0.85
const LOW_HP := 30.0              # por debajo: cojea
const LIMP_SPEED := 1.2
const HEAVY_DAMAGE := 8.0         # desde aqui el golpe interrumpe (hurt_front/back)
const LIGHT_FALL := 20.0
const KNOCK_SPEED := 3.5
const KNOCK_TIME := 0.14
const WADE_PX := 7.0              # filas sumergidas al vadear
const DRINK_STAMINA := 30.0

var info: Dictionary = {}
var action := ""                  # accion en curso ("" = locomocion)
var action_t := 0.0
var action_dur := 0.0
var walk_toggle := false
var b_blocked := false            # B ya se uso para cerrar algo: no agacharse/rodar hasta soltarlo
var injected := {}                # pruebas: {"agacharse": true, "bloquear": true, "atacar": true}
var _combo := false
var _hold_t := 0.0
var _heavy_done := false
var _atk_mouse := false           # el ataque en curso se pidio con el raton / con X (para mantener pulsado)
var _atk_pad := false
var _fired := false
var _target := {}
var _event_t := 0.0
var _climb_x := 0.0               # desde donde se trepa (float64)
var _climb_z := 0.0
var _climb_y := 0.0
var _climb_to := Vector3.ZERO     # destino: x, z relativos a la salida; y absoluta
var _rolled := 0.0
var _bow := false                 # el ataque en curso es tensar el arco
var _stun_t := 0.0                # guardia rota: sin poder actuar
var _roll_wait := 0.0
var _air_t := 0.0
var _idle_t := 0.0
var _jump_was := false
var _push_t := 0.0                # tiempo empujando contra un escalon
var swimming := false
var _ice_tile := Vector2i(1 << 30, 0)   # casilla de hielo que se pisaba
var _v := 0.0                     # velocidad horizontal real del ultimo paso
var _knock := Vector2.ZERO
var _knock_t := 0.0
var _food := ""
var _jump_buf := 0.0              # pulsacion de salto recordada un instante (antes de tocar suelo)
var _last_air := 0.0
var _shown_seq := -1

static func make(data: Dictionary, p_world: World) -> Player:
	var p := Player.new()
	p.peer_id = data["id"]
	p.name = str(data["id"])
	p.pname = data["name"]
	p.tint = data["tint"]
	p.char_id = data.get("char", "")
	p.px = data["x"]
	p.pz = data["z"]
	p.hp = data.get("hp", 100.0)
	p.st.hp = p.hp
	p.stamina = data.get("stamina", STAMINA_MAX)
	p.exhausted = p.stamina <= 0.0
	p.food = data.get("food", 100.0)
	p.loadout = data.get("loadout", "")
	p.dx = p.px
	p.dz = p.pz
	p.spawn_x = p.px
	p.spawn_z = p.pz
	p.world = p_world
	p.st.can_swim = true
	p.set_multiplayer_authority(p.peer_id)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg := SceneReplicationConfig.new()
	for prop in ["px", "pz", "py", "facing", "moving", "hp", "stamina", "food", "anim", "anim_seq", "anim_speed", "anim_start", "loadout"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE if prop == "loadout" else SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	sync.replication_config = cfg
	sync.replication_interval = 0.05
	sync.root_path = NodePath("..")
	sync.set_multiplayer_authority(p.peer_id)
	p.add_child(sync)
	return p

func _ready() -> void:
	var pack := PackDB.get_instance()
	var cinfo: Dictionary = pick_character(pack)
	var head_m := 1.8
	info = cinfo
	if cinfo.has("pages") and is_local():
		if loadout == "":
			loadout = CharLayers.encode(cinfo.get("loadout", {}))
		CharLayers.prewarm(cinfo, loadout)
	if not cinfo.is_empty():
		actor = SpriteActor.new()
		add_child(actor)
		var persona: bool = cinfo.get("tags", []).has("persona")
		# en el pack real el color propio del personaje manda: el tinte solo lo matiza (el nombre conserva el color completo)
		actor.setup(cinfo, pack.px_per_m, Color.WHITE.lerp(tint, 0.3) if persona else tint)
		var sz: Array = cinfo.get("size_m", [])
		if sz.size() >= 3:
			head_m = float(sz[2])
	label = Label3D.new()
	label.text = pname
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.012
	label.font_size = 28
	label.outline_size = 8
	label.modulate = tint.lightened(0.4)
	_label_y = head_m + 0.4
	label.position = Vector3(0, _label_y, 0)
	add_child(label)
	Lights.above_night(label)     # el nombre se lee de noche (lo dibuja la capa de luz por encima de la oscuridad)

## Cada jugador recibe una persona del pack segun su nombre e id de par (igual en todos los clientes).
func pick_character(pack: PackDB) -> Dictionary:
	if pack.sprites.has(char_id):
		return pack.sprites[char_id]
	var ids: Array = []
	for id in pack.sprites:
		var s: Dictionary = pack.sprites[id]
		if s.get("is_character", false) and s["tags"].has("persona"):
			ids.append(id)
	ids.sort()
	if ids.is_empty():
		return pack.sprites.get("personaje", {})
	return pack.sprites[ids[posmod(hash(pname) + peer_id, ids.size())]]

func is_local() -> bool:
	return is_multiplayer_authority()

func teleport(x: float, z: float) -> void:
	px = x
	pz = z
	dx = x
	dz = z
	if world != null and world.wg != null:
		_placed = true
		Movement.place(world.wg, st, x, z)
		st.y += 0.2
		st.grounded = false
		py = st.y
		dy = py

## Devuelve la direccion relativa a la camara con longitud 0..1 (el stick analogico da longitudes intermedias).
func _read_dir(cam_yaw: float) -> Vector2:
	# get_vector ya normaliza el teclado (diagonales) y aplica la zona muerta 0.2 del stick
	var v := Input.get_vector("mov_izq", "mov_der", "mov_atras", "mov_adelante", 0.2)
	if injected_dir != Vector2.ZERO:
		v = Vector2(injected_dir.x, -injected_dir.y)
	var fw := Vector2(-sin(cam_yaw), -cos(cam_yaw))
	var rt := Vector2(cos(cam_yaw), -sin(cam_yaw))
	var d := fw * v.y + rt * v.x
	return d if d.length() > 0.01 else Vector2.ZERO

# ------------------------------------------------------------------ equipo
func equipped(slot: String) -> String:
	return CharLayers.decode(loadout).get(slot, "")

func equip(slot: String, id: String) -> void:
	var lo := CharLayers.decode(loadout)
	lo[slot] = id
	loadout = CharLayers.encode(lo)

## Pasa a la opcion siguiente/anterior de una ranura y devuelve su id.
func cycle(slot: String, step: int) -> String:
	var opts := CharLayers.options(info, slot)
	var i := maxi(opts.find(equipped(slot)), 0)
	var id: String = opts[posmod(i + step, opts.size())]
	equip(slot, id)
	return id

# ------------------------------------------------------------------ acciones
func _anim_info(n: String) -> Dictionary:
	return info.get("anims", {}).get(n, {})

func _duration(n: String, spd: float = 1.0) -> float:
	var a := _anim_info(n)
	if a.is_empty():
		return 0.4 / spd
	return float(a["frames"]) / float(a["fps"]) / spd

## Instante (s) del evento de impacto de una animacion.
func _event_time(n: String, spd: float) -> float:
	for e in _anim_info(n).get("events", []):
		if e["name"] in ["hit", "pick", "use"]:
			return float(e["frame"]) / float(_anim_info(n)["fps"]) / spd
	return _duration(n, spd) * 0.5

func _start(n: String, spd: float = 1.0) -> void:
	action = n
	action_t = 0.0
	action_dur = _duration(n, spd)
	anim_start = 0.0
	anim = n
	anim_speed = spd
	anim_seq += 1
	_fired = false
	_combo = false
	_bow = false

func _busy() -> bool:
	return not action in ["", "land", "jump_start", "hurt_light"]

func is_gathering() -> bool:
	return action != "" and not _target.is_empty()

## Ataque (combo de dos tajos; en marcha usa walk_attack_*/run_attack_*; parado y manteniendo = golpe fuerte).
## src: "raton", "mando" o "".
func request_attack(src: String = "") -> void:
	if build_mode or not ride.is_empty() or not input_enabled or not st.grounded or swimming or _stun_t > 0.0 or _bow:
		return
	if _holds_bow():
		if not _busy() or action.begins_with("hurt"):
			_start_draw()
		return
	if _combo_attack(action):
		if action_t > action_dur * 0.25:
			_combo = true
		return
	if _busy() and not action.begins_with("hurt"):
		return
	_atk_mouse = src == "raton"
	_atk_pad = src == "mando"
	_hold_t = 0.0
	_heavy_done = false
	_target = {}
	if moving and _v > 0.3:
		var p := -1.0
		if actor != null and actor.anim in ["walk", "run", "sprint", "walk_hurt"]:
			p = actor.phase()
		_start_moving_attack(0, p)
	else:
		_start("attack_slash1", 1.0)

func _holds_bow() -> bool:
	return world != null and Combat.is_bow(Inv.selected(world.my_inv))

## Tensar y soltar: se usa el gesto del tajo, alargado hasta el tiempo de tensado.
func _start_draw() -> void:
	if Inv.count(world.my_inv, Combat.data["arco"]["municion"]) < 1:
		world.message.emit("No te quedan flechas.")
		return
	var t := float(Combat.data["arco"]["tensar_s"])
	_target = {}
	_start("attack_slash1", _duration("attack_slash1") / (t * 1.25))
	_bow = true
	drew.emit()

static func _attacking(n: String) -> bool:
	return n == "attack_heavy" or _combo_attack(n)

## Instante del impacto: golpe normal o fuerte (data/combate.json), o soltar la flecha.
func _impact_time() -> float:
	if _bow:
		return float(Combat.data["arco"]["tensar_s"])
	var heavy := action == "attack_heavy"
	var t := float(Combat.data["golpe"]["impacto_fuerte_s" if heavy else "impacto_s"])
	return minf(t, action_dur * 0.9)

static func _combo_attack(n: String) -> bool:
	return n.begins_with("attack_slash") or "_attack_" in n

## Ataque sin dejar de avanzar. `part`: 1, 2 o 0 (la que sea); `p`: fase de las piernas (0..1, < 0 = desconocida).
## Se elige parte y fotograma inicial (antes del impacto) con el menor salto de piernas.
func _start_moving_attack(part: int, p: float) -> void:
	var base := "run_attack_" if _v >= RUN_ATTACK_FROM else "walk_attack_"
	var best_part := maxi(part, 1)
	var best_f := 0
	var best := INF
	if p >= 0.0:
		for c in ([1, 2] if part == 0 else [part]):
			var lc: Dictionary = _anim_info(base + str(c)).get("loco", {})
			for f in 4:
				var d := absf(fposmod(float(lc.get("phase0", 0.0)) + f * float(lc.get("phase_per_frame", 0.0)) - p + 0.5, 1.0) - 0.5)
				d += f * 0.002
				if d < best:
					best = d
					best_part = c
					best_f = f
	_start(base + str(best_part))
	_seek_action(best_f)

## Continua la accion desde el fotograma `f` (tambien en los demas pares).
func _seek_action(f: float) -> void:
	var a := _anim_info(action)
	if a.is_empty() or f <= 0.0:
		return
	action_t = f / float(a["fps"])
	anim_start = f / float(a["frames"])

## Fraccion de ciclo de locomocion en la que acaba un ataque en marcha.
func _end_phase(n: String) -> float:
	var a := _anim_info(n)
	var lc: Dictionary = a.get("loco", {})
	return fposmod(float(lc.get("phase0", 0.0)) + float(a.get("frames", 0)) * float(lc.get("phase_per_frame", 0.0)), 1.0)

## Pasa el ataque en curso de parado a en marcha (o al reves) en el mismo fotograma: ni se corta ni se desliza.
func _adapt_attack(push: float, spd: float) -> void:
	var standing := action.begins_with("attack_slash")
	var part := int(action.right(1))
	var f := action_t * float(_anim_info(action).get("fps", 18))
	var n := ""
	if standing and push > 0.3:
		n = ("run" if spd * MOVING_ATTACK_SPEED >= RUN_ATTACK_FROM else "walk") + "_attack_%d" % part
	elif not standing and push < 0.1:
		n = "attack_slash%d" % part
	if n == "":
		return
	if _bow:
		return
	var fired := _fired
	var combo := _combo
	_start(n)
	_seek_action(f)
	_fired = fired
	_combo = combo

# ------------------------------------------------------------------ comer, beber, daño
## Come un objeto del inventario; cura en el fotograma "consume".
func request_eat(item: String = "bayas") -> bool:
	if not ride.is_empty() or not input_enabled or _busy() or not st.grounded or swimming:
		return false
	_target = {}
	_food = item
	_start("eat")
	_event_t = _event_time_of("eat", "consume")
	return true

## Direccion hacia el agua al alcance de la mano, o cero.
func water_in_reach() -> Vector2:
	if world == null or world.wg == null or py > 1.35:
		return Vector2.ZERO
	var fw := Vector2(sin(facing), cos(facing))
	for i in 8:
		var u := fw.rotated(TAU * ((i + 1) / 2) / 8.0 * (1 if i % 2 == 1 else -1))
		for d in [0.0, 0.5, 0.8, 1.1]:
			if world.wg.liquid(px + u.x * d, pz + u.y * d):
				return u
	return world.well_dir(Vector2(px, pz))

func request_drink() -> bool:
	if not ride.is_empty() or not input_enabled or _busy() or not st.grounded or swimming:
		return false
	var u := water_in_reach()
	if u == Vector2.ZERO:
		return false
	facing = atan2(u.x, u.y)
	_target = {}
	_food = "agua"
	_start("drink")
	_event_t = _event_time_of("drink", "consume")
	return true

func _event_time_of(n: String, event: String) -> float:
	for e in _anim_info(n).get("events", []):
		if e["name"] == event:
			return float(e["frame"]) / float(_anim_info(n)["fps"])
	return _duration(n) * 0.5

## El servidor confirma que habia comida: aqui se aplica su efecto.
func apply_food(item: String) -> void:
	var f: Dictionary = Economy.food_of(item)
	food = minf(float(Economy.data["hambre"]["max"]), food + float(f.get("hambre", 0.0)))
	hp = minf(100.0, hp + float(f.get("salud", 0.0)))
	st.hp = hp
	if randf() < float(f.get("riesgo", 0.0)):
		take_damage(float(f["dano"]))

## Hambre suave: baja con el tiempo; con poca no se recupera aguante, con bastante vuelve la salud. Nunca mata.
func tick_food(delta: float) -> void:
	var h: Dictionary = Economy.data["hambre"]
	food = maxf(0.0, food - float(h["por_min"]) / 60.0 * delta)
	stamina_regen_mult = 0.0 if food < float(h["sin_aguante_bajo"]) else 1.0
	if st.hp != _hp_seen:
		_heal_t = 0.0
	if food > float(h["salud_sobre"]) and st.hp > 0.0 and st.hp < 100.0:
		_heal_t += delta
		if _heal_t >= float(h["salud_cada_s"]):
			_heal_t = 0.0
			st.hp = minf(100.0, st.hp + 1.0)
			hp = st.hp
	_hp_seen = st.hp
	if food > 0.0 or action == "death":
		_starve_t = 0.0
		return
	_starve_t += delta
	if _starve_t >= float(h["inanicion_cada_s"]):
		_starve_t -= float(h["inanicion_cada_s"])
		take_damage(float(h["inanicion_dano"]))

## Daño de cualquier origen. `from`: posicion (x, z) del atacante, Vector2.INF si no lo hay (caidas).
func take_damage(amount: float, from: Vector2 = Vector2.INF, lower_hp: bool = true, flinch: bool = true) -> void:
	if action == "death" or amount <= 0.0:
		return
	if lower_hp:
		hp = maxf(0.0, hp - amount)
		st.hp = hp
		hurt.emit(amount)
	if hp <= 0.0:
		_die()
		return
	if from != Vector2.INF:
		var away := Vector2(px, pz) - from
		if away.length() > 0.01:
			_knock = away.normalized() * KNOCK_SPEED
			_knock_t = KNOCK_TIME
	if not flinch or swimming or action == "climb_ledge" or action == "roll":
		return
	var front := true
	if from != Vector2.INF:
		front = Vector2(sin(facing), cos(facing)).dot(from - Vector2(px, pz)) >= 0.0
	var light := amount < (LIGHT_FALL if from == Vector2.INF else HEAVY_DAMAGE)
	# un golpe leve no interrumpe lo que se esta haciendo
	if light and not action in ["", "land", "jump_start", "hurt_light"]:
		return
	_target = {}
	_start("hurt_light" if light else ("hurt_front" if front else "hurt_back"))

## Golpe que el servidor ya ha calculado (escudo y armadura incluidos).
func receive_hit(dmg: float, from: Vector2, block_cost: float, broken: bool) -> void:
	if block_cost <= 0.0:
		take_damage(dmg, from)
		return
	spend(block_cost)
	take_damage(dmg, from, true, false)
	if broken and action != "death":
		_stun_t = float(Combat.data["bloqueo"]["guardia_rota_s"])
		exhausted = true
		_target = {}
		_start("hurt_front")
		action_dur = _stun_t

## Daño pedido por el servidor (enemigos futuros): la vida la lleva el cliente propietario.
@rpc("any_peer", "call_local", "reliable")
func net_damage(amount: float, from_x: float, from_z: float) -> void:
	var s := multiplayer.get_remote_sender_id()
	if is_local() and (s == 1 or s == 0):
		take_damage(amount, Vector2(from_x, from_z))

func _die() -> void:
	_target = {}
	_knock_t = 0.0
	_stun_t = 0.0
	_start("death")
	action_dur += 0.6

const AIM_HALF_DEG := 50.0

## Ayuda de apuntado (accesibilidad): antes del impacto o de soltar la flecha, gira hacia el enemigo más
## cercano que esté más o menos delante y al alcance. Solo cambia hacia dónde mira quien juega.
func _aim_assist() -> void:
	if not Settings.acc("ayuda_apuntado") or world == null:
		return
	var reach := float(Combat.data["arco"]["alcance"]) if _bow else float(Combat.melee(Inv.selected(world.my_inv))["alcance"]) + 0.5
	var from := Vector2(px, pz)
	var best := Vector2.INF
	for n in get_tree().get_nodes_in_group(CombatNet.TARGETS):
		if not world.is_ancestor_of(n) or (n.has_method("targetable") and not n.targetable()):
			continue
		var to: Vector2 = n.combat_pos()
		if from.distance_to(to) - float(n.combat_radius()) <= reach and from.distance_to(to) < from.distance_to(best) \
				and Combat.in_arc(from, facing, to, AIM_HALF_DEG):
			best = to
	if best != Vector2.INF:
		face_to(best.x, best.y)

## Mirar hacia un punto del mundo.
func face_to(x: float, z: float) -> void:
	if absf(x - px) + absf(z - pz) > 0.05:
		facing = atan2(x - px, z - pz)

## Recoger / usar: animacion segun el recurso y lo que se lleve en la mano.
func request_gather(e: Dictionary) -> bool:
	if not ride.is_empty() or _busy() or not st.grounded or swimming:
		return false
	var t: Vector2i = e["tile"]
	face_to(t.x + 0.5, t.y + 0.5)
	var hand := equipped("main_hand")
	var n := "interact"
	var spd := 1.2
	if e["type"] == "prop":
		var kind: String = e["kind"]
		if kind in ["bush", "pebble", "twig"]:
			n = "pick_up"
			spd = 1.4
		elif kind == "tree" and hand == "axe":
			n = "use_axe"
			spd = 1.5
		elif kind in ["rock", "ore"] and hand == "pickaxe":
			n = "use_pickaxe"
			spd = 1.5
		else:
			n = "use_tool"
			spd = 1.5
	_start(n, spd)
	_target = e
	_event_t = _event_time(n, spd)
	return true

func spend(cost: float) -> void:
	stamina = maxf(0.0, stamina - cost)
	_rest_t = 0.0
	if stamina <= 0.0:
		exhausted = true

func _regen(delta: float) -> void:
	_rest_t += delta
	if _rest_t >= REGEN_DELAY:
		stamina = minf(STAMINA_MAX, stamina + REGEN_RATE * stamina_regen_mult * weather_regen_mult * delta)
	if exhausted and stamina >= RECOVERED:
		exhausted = false

func _held(a: String) -> bool:
	return input_enabled and (Input.is_action_pressed(a) or injected.get(a, false))

func _attack_held() -> bool:
	return not build_mode and input_enabled and (Input.is_action_pressed("atacar") or injected.get("atacar", false)
		or (_atk_mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or (_atk_pad and Input.is_action_pressed("accion")))

func _start_roll(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		facing = atan2(dir.x, dir.y)
	_target = {}
	_rolled = 0.0
	_start("roll")

func _start_climb(ledge: Dictionary) -> void:
	_climb_x = st.x
	_climb_z = st.z
	_climb_y = st.y
	_climb_to = Vector3(float(ledge["x"]) - st.x, ledge["pos"].y, float(ledge["z"]) - st.z)
	_target = {}
	_start("climb_ledge", 1.3)

## Valor interpolado de una curva de root_motion_m en el instante `t` de la accion (componente `c`).
func _root(n: String, t: float, spd: float, c: int) -> float:
	var a := _anim_info(n)
	var rm: Array = a.get("root_motion_m", [])
	if rm.is_empty():
		return 0.0
	var f := clampf(t * float(a["fps"]) * spd, 0.0, rm.size() - 1.0)
	var i := int(f)
	return lerpf(float(rm[i][c]), float(rm[mini(i + 1, rm.size() - 1)][c]), f - i)

func _climb_to_ledge(ledge: Dictionary) -> void:
	face_to(ledge["x"], ledge["z"])
	_start_climb(ledge)

func _climb_step() -> void:
	var a := _anim_info("climb_ledge")
	var rm: Array = a.get("root_motion_m", [])
	var k_up := minf(1.0, action_t / action_dur)
	var k_fw := k_up
	if not rm.is_empty():
		k_up = _root("climb_ledge", action_t, anim_speed, 0) / float(rm[-1][0])
		k_fw = _root("climb_ledge", action_t, anim_speed, 1) / float(rm[-1][1])
	st.x = _climb_x + _climb_to.x * k_fw
	st.z = _climb_z + _climb_to.z * k_fw
	st.y = lerpf(_climb_y, _climb_to.y, k_up)
	if action_t >= action_dur:
		Movement.place(world.wg, st, _climb_x + _climb_to.x, _climb_z + _climb_to.z)
		action = ""

func _end_action(push: float = 0.0) -> void:
	var done := action
	action = ""
	if _bow:
		_bow = false
	elif _combo_attack(done):
		var standing := done.begins_with("attack_slash")
		var other := 3 - int(done.right(1))
		if standing and _attack_held() and _hold_t >= HEAVY_HOLD and not _heavy_done and not exhausted:
			_heavy_done = true
			spend(COST_HEAVY)
			_start("attack_heavy")
		elif _combo:
			if push > 0.3 and _v > 0.3:
				_start_moving_attack(other, -1.0 if standing else _end_phase(done))
			else:
				_start("attack_slash%d" % other)
		elif not standing:      # las piernas siguen donde las dejo el ataque
			anim_start = _end_phase(done)
			anim_seq += 1
	elif done == "death":
		action = "death"    # se queda tendido hasta reaparecer
		if not _fired:
			_fired = true
			died.emit()
	if action == "":
		_target = {}

func _physics_process(delta: float) -> void:
	if not is_local() or world == null or world.wg == null or not world.started:
		return
	if not _placed:
		_placed = true
		Movement.place(world.wg, st, px, pz)
		py = st.y
		dy = py
	if not ride.is_empty() and action != "death":
		ride["by"].ride_step(self, delta)
		return
	_roll_wait = maxf(0.0, _roll_wait - delta)
	_stun_t = maxf(0.0, _stun_t - delta)
	if world.building != null and not st.floor_fn.is_valid():
		st.floor_fn = world.building.floor_h
	if input_enabled:
		tick_food(delta)
	if not swimming:
		_regen(delta)
	var dead := action == "death"
	var dir := Vector2.ZERO
	var jump := false
	if input_enabled and not dead:
		dir = _read_dir(world.cam_yaw)
		jump = Input.is_action_pressed("saltar") or injected.get("saltar", false)
	_jump_buf = 0.12 if jump and not _jump_was else maxf(0.0, _jump_buf - delta)
	var jump_press := _jump_buf > 0.0
	_jump_was = jump
	if not Input.is_action_pressed("agacharse"):
		b_blocked = false
	var crouch := _held("agacharse") and not b_blocked and st.grounded and not dead
	var block := _held("bloquear") and not build_mode and st.grounded and not dead and _stun_t <= 0.0
	if input_enabled and not dead:
		if Input.is_action_just_pressed("andar"):
			walk_toggle = not walk_toggle
		_hold_t = _hold_t + delta if _attack_held() else 0.0
		# rodar: R/Alt/R3, o B en carrera
		var roll: bool = Input.is_action_just_pressed("rodar") or injected.get("rodar", false)
		if Input.is_action_just_pressed("agacharse") and InputHints.gamepad and moving and dir.length() > 0.5 and not b_blocked:
			roll = true
		if roll and not build_mode and st.grounded and _roll_wait <= 0.0 and not exhausted and not swimming and _stun_t <= 0.0 and not action in ["roll", "climb_ledge", "hurt_front", "hurt_back"]:
			spend(COST_ROLL)
			_start_roll(dir)
			rolled.emit()
	st.hp = hp
	_check_ice()
	var deep := st.grounded and st.y < 0.3 and world.wg.deep_water(st.x, st.z)
	if deep != swimming:
		swimming = deep
		if swimming and not action in ["", "death", "climb_ledge"]:
			action = ""
			_target = {}
	if swimming:
		crouch = false
		block = false
		jump_press = false

	if action == "climb_ledge":
		action_t += delta
		_climb_step()
		_publish()
		return

	# velocidad deseada
	var push := dir.length()
	var run := sprint_lock or Input.is_action_pressed("correr") or (InputHints.gamepad and push > 0.9)
	run = run and not exhausted
	var spd := Movement.RUN_SPEED if run else (WALK_SPEED if walk_toggle else Movement.SPEED)
	if exhausted:
		spd *= TIRED_SPEED
	var low := hp > 0.0 and hp < LOW_HP
	if low:
		run = false
		spd = minf(spd, LIMP_SPEED)
	if swimming:
		run = false
		spd = SWIM_SPEED * (TIRED_SPEED if exhausted else 1.0)
	if block or crouch:
		spd = CROUCH_SPEED
		if push > 0.0:
			dir = dir.normalized()
	if _combo_attack(action):
		_adapt_attack(push, spd)
	if push > 0.0 and (not _busy() or "_attack_" in action):
		facing = atan2(dir.x, dir.y)

	match action:
		"roll":
			var d0 := _rolled
			_rolled = _root("roll", action_t + delta, anim_speed, 1)
			dir = Vector2(sin(facing), cos(facing))
			spd = (_rolled - d0) / delta
			jump_press = false
		"attack_slash1", "attack_slash2", "attack_heavy":
			dir = Vector2.ZERO
			jump_press = false
		"walk_attack_1", "walk_attack_2", "run_attack_1", "run_attack_2":
			spd *= MOVING_ATTACK_SPEED
			jump_press = false
		"hurt_front", "hurt_back":
			dir = Vector2.ZERO
			jump_press = false
		"land":
			dir *= 0.6
		"interact", "pick_up", "use_axe", "use_pickaxe", "use_tool", "eat", "drink":
			if push > 0.3 and (_fired or action_t < 0.1) or jump_press:
				action = ""   # moverse cancela
				_target = {}
			else:
				dir = Vector2.ZERO
				jump_press = false

	# saltar contra una terraza de un nivel: trepar
	if jump_press and st.grounded and not _busy() and not crouch and not block:
		var ledge := Movement.ledge_ahead(world.wg, st, dir if dir != Vector2.ZERO else Vector2(sin(facing), cos(facing)), world.solids_near)
		if not ledge.is_empty():
			_climb_to_ledge(ledge)
			return
	# caminar contra un escalon de un nivel lo sube solo; saltando se alcanza uno de dos niveles
	var walking := push > 0.3 and action in ["", "land"] and st.grounded and not crouch and not block
	_push_t = _push_t + delta if walking and Movement.wall_ahead(world.wg, st, dir) else 0.0
	var grab := not st.grounded and push > 0.3 and action in ["", "jump_start"] and st.vy < 2.0 and st.apex - st.y < 1.5
	if _push_t > 0.08 or (grab and Movement.wall_ahead(world.wg, st, dir)):
		var auto := Movement.ledge_ahead(world.wg, st, dir, world.solids_near)
		if not auto.is_empty():
			_push_t = 0.0
			_climb_to_ledge(auto)
			return
	if action != "roll":
		spd *= world.sky.move_mult(st.x, st.z, dir) if not world.building._roofed(Vector2i(floori(st.x), floori(st.z)), st.y) else 1.0
	if _knock_t > 0.0:     # retroceso: manda sobre la entrada
		_knock_t -= delta
		dir = _knock
		spd = 1.0
		jump_press = false
	var was_grounded := st.grounded
	var x0 := st.x
	var z0 := st.z
	Movement.step(world.wg, st, dir, jump_press, delta, spd, world.solids_near)
	if was_grounded and not st.grounded and st.vy > 0.0:
		_jump_buf = 0.0
	var v := Vector2(st.x - x0, st.z - z0).length() / delta
	_v = v
	if was_grounded and not st.grounded and st.vy > 0.0:
		spend(COST_JUMP)
	elif run and st.grounded and action in ["", "land"] and v > Movement.SPEED * 0.8:
		spend(SPRINT_DRAIN * delta)
	px = st.x
	pz = st.z
	py = st.y
	hp = st.hp
	moving = v > 0.3
	if swimming:
		spend((SWIM_DRAIN if moving else FLOAT_DRAIN) * delta)

	if was_grounded and not st.grounded and st.vy > 0.0:
		_target = {}
		_start("jump_start")
	_air_t = 0.0 if st.grounded else _air_t + delta
	if st.last_damage > 0.0:
		hurt.emit(st.last_damage)
	if st.dead:
		st.dead = false
		_die()
		_publish()
		return
	if st.last_damage > 0.0:
		take_damage(st.last_damage, Vector2.INF, false)
	elif st.grounded and not was_grounded and st.y > -1000.0 and _last_air > 0.2 and action in ["", "jump_start"]:
		_start("land")
	_last_air = _air_t

	if action != "":
		if _combo_attack(action):
			if "_attack_" in action:     # las piernas van al ritmo del suelo
				var lc: Dictionary = _anim_info(action).get("loco", {})
				var an := String(lc.get("anim", "walk"))
				var cycle := float(_anim_info(action).get("fps", 18)) * float(lc.get("phase_per_frame", 0.1))
				var loco_cycle := float(_anim_info(an).get("fps", 11)) / float(_anim_info(an).get("frames", 8))
				anim_speed = clampf(v / (float(NATURAL[an]) * cycle / loco_cycle), 0.6, 1.5)
			action_t += delta * (1.0 if _bow else anim_speed)
		else:
			action_t += delta
		if not _target.is_empty() and not _fired and action_t >= _event_t:
			_fired = true
			gather_hit.emit(_target)
		if _attacking(action) and not _fired and action_t >= _impact_time():
			_fired = true
			_aim_assist()
			if _bow:
				shot.emit()
			else:
				swung.emit(action == "attack_heavy")
		if action in ["eat", "drink"] and not _fired and action_t >= _event_t:
			_fired = true
			if action == "eat":
				consume.emit(_food)
			else:
				stamina = minf(STAMINA_MAX, stamina + DRINK_STAMINA)
				world.temp.drank()
		if action == "roll" and (not st.grounded and _air_t > 0.15):
			action = ""
		elif action in ["land", "hurt_light"] and action_t > 0.12 and push > 0.1:
			action = ""
		elif "_attack_" in action and not st.grounded and _air_t > 0.15:
			action = ""
		elif action == "jump_start" and st.grounded:
			action = ""
		elif action_t >= action_dur:
			if action == "roll":
				_roll_wait = ROLL_COOLDOWN
			_end_action(push)

	# locomocion
	if action == "":
		var n := "idle"
		var k := 1.0
		if swimming:
			n = "swim" if moving else "swim_idle"
		elif not st.grounded and (_air_t > 0.12 or st.vy > 0.0):
			n = "jump_air" if st.vy > 0.0 else "fall"
		elif block:
			n = "block_walk" if moving else "block"
		elif crouch:
			n = "crouch_walk" if moving else "crouch"
		elif moving:
			n = "walk_hurt" if low else ("walk" if v < RUN_ATTACK_FROM else ("run" if v < 5.4 else "sprint"))
		elif low:
			n = "idle_hurt"
		if n == "idle" and not moving:
			_idle_t += delta
			if _idle_t > 7.0:
				n = "idle_alt"
				if _idle_t > 7.0 + _duration("idle_alt"):
					_idle_t = 0.0
		else:
			_idle_t = 0.0
		if NATURAL.has(n):
			k = clampf(v / NATURAL[n], 0.6, 1.5)
		anim = n
		anim_speed = k
	else:
		_idle_t = 0.0

## El hielo se rompe bajo los pies: al agua.
func _check_ice() -> void:
	var here := Vector2i(floori(st.x), floori(st.z))
	var solid: bool = st.y < 0.3 and world.wg.frozen(st.x, st.z)
	if _ice_tile == here and st.y < 0.3 and not solid and world.wg.tile_is_water(st.x, st.z):
		spend(float(Weather.data["hielo"]["aguante_caida"]))
		_target = {}
		if action != "death":
			action = ""
		world.message.emit("¡El hielo se ha roto! Has caído al agua.")
	_ice_tile = here if solid else Vector2i(1 << 30, 0)

func _publish() -> void:
	px = st.x
	pz = st.z
	py = st.y
	moving = false

## Reaparicion: vuelve a (x, z) con vida completa.
func respawn(x: float, z: float) -> void:
	st.hp = 100.0
	hp = 100.0
	stamina = STAMINA_MAX
	food = maxf(food, 50.0)
	exhausted = false
	action = ""
	anim = "idle"
	anim_start = 0.0
	swimming = false
	_knock_t = 0.0
	_target = {}
	teleport(x, z)

func _process(delta: float) -> void:
	if world == null:
		return
	if is_local():
		dx = px
		dz = pz
		dy = py
	else:
		var k := minf(1.0, delta * 14.0)
		if absf(px - dx) > 8.0 or absf(pz - dz) > 8.0:
			dx = px
			dz = pz
		dx += (px - dx) * k
		dz += (pz - dz) * k
		dy += (py - dy) * k
	position = Vector3(dx - world.origin_x, dy + float(ride.get("h", 0.0)), dz - world.origin_z)
	if actor != null:
		actor.yaw = facing
		if actor.layered and loadout != "":
			actor.loadout = loadout
		var restart := anim_seq != _shown_seq
		_shown_seq = anim_seq
		var one_shot: bool = anim in ["use_axe", "use_pickaxe", "use_tool"] or not bool(_anim_info(anim).get("loop", true))
		actor.play(anim, not one_shot, restart)
		if restart and anim_start > 0.0:
			actor.seek(anim_start)
		actor.speed = anim_speed
		# vadeando la orilla se ven las piernas bajo el agua
		var wading := ride.is_empty() and world.wg != null and dy < 0.3 and not anim.begins_with("swim") and anim != "death" and world.wg.liquid(dx, dz)
		actor.water_row = float(info.get("anchor_px", [0, 0])[1]) - WADE_PX if wading else -1.0
		label.position.y = _label_y - (0.8 if anim.begins_with("swim") else 0.0)
		actor.update(delta, world.cam_yaw)
