# © 2026 Byleem Codex.
class_name Player
extends Node3D
## Jugador. La autoridad (el cliente propietario) calcula el movimiento; px/pz/py/facing/moving/hp se replican
## con MultiplayerSynchronizer. Las posiciones son float64 y se convierten a coordenadas locales (origen flotante).

var peer_id: int = 1
var pname: String = "Jugador"
var tint: Color = Color.WHITE
var px: float = 0.0
var pz: float = 0.0
var py: float = 1.0
var facing: float = 0.0
var moving: bool = false
var hp: float = 100.0
var stamina: float = 100.0        # aguante (replicado y guardado)
var exhausted := false            # al llegar a 0: sin esprintar ni rodar hasta recuperarse un poco
var stamina_regen_mult := 1.0     # gancho para el hambre (< 1 recupera mas despacio)
var _rest_t := 10.0               # s sin gastar aguante
# animacion y equipo (replicados)
var anim: String = "idle"
var anim_seq: int = 0             # cambia cada vez que empieza una accion (reinicia la animacion remota)
var anim_speed: float = 1.0
var loadout: String = ""          # CharLayers.encode; "" = el propio del personaje

var world: World
var actor: SpriteActor
var label: Label3D
var st := Movement.State.new()
var dx: float = 0.0   # posicion mostrada (suavizada) para jugadores remotos
var dz: float = 0.0
var dy: float = 1.0
var input_enabled: bool = true
var injected_dir: Vector2 = Vector2.ZERO   # para pruebas/automatizacion
var sprint_lock := false                  # L3 alterna correr sin mantener el boton
var _placed := false
var spawn_x: float = 0.0
var spawn_z: float = 0.0
signal died
signal hurt(amount: float)
signal gather_hit(entry: Dictionary)   # fotograma de impacto al recoger: aqui se pide al servidor

const WALK_SPEED := 1.8
const CROUCH_SPEED := 1.6
# velocidad (m/s) a la que cada ciclo no desliza los pies
const NATURAL := {"walk": 1.9, "run": 4.2, "sprint": 6.4, "crouch_walk": 1.6, "block_walk": 1.6}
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
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _rolled := 0.0
var _roll_wait := 0.0
var _air_t := 0.0
var _idle_t := 0.0
var _jump_was := false
var _push_t := 0.0                # tiempo empujando contra un escalon
var _jump_buf := 0.0              # pulsacion de salto recordada un instante (antes de tocar suelo)
var _last_air := 0.0
var _shown_seq := -1

static func make(data: Dictionary, p_world: World) -> Player:
	var p := Player.new()
	p.peer_id = data["id"]
	p.name = str(data["id"])
	p.pname = data["name"]
	p.tint = data["tint"]
	p.px = data["x"]
	p.pz = data["z"]
	p.hp = data.get("hp", 100.0)
	p.st.hp = p.hp
	p.stamina = data.get("stamina", STAMINA_MAX)
	p.exhausted = p.stamina <= 0.0
	p.loadout = data.get("loadout", "")
	p.dx = p.px
	p.dz = p.pz
	p.spawn_x = p.px
	p.spawn_z = p.pz
	p.world = p_world
	p.set_multiplayer_authority(p.peer_id)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg := SceneReplicationConfig.new()
	for prop in ["px", "pz", "py", "facing", "moving", "hp", "stamina", "anim", "anim_seq", "anim_speed", "loadout"]:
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
	label.position = Vector3(0, head_m + 0.4, 0)
	add_child(label)

## Cada jugador recibe una persona del pack segun su nombre e id de par (igual en todos los clientes).
func pick_character(pack: PackDB) -> Dictionary:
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
	anim = n
	anim_speed = spd
	anim_seq += 1
	_fired = false
	_combo = false

func _busy() -> bool:
	return not action in ["", "land", "jump_start"]

func is_gathering() -> bool:
	return action != "" and not _target.is_empty()

## Ataque (combo de dos tajos; mantener pulsado = golpe fuerte). src: "raton", "mando" o "".
func request_attack(src: String = "") -> void:
	if not input_enabled or not st.grounded:
		return
	if action in ["attack_slash1", "attack_slash2"]:
		if action_t > action_dur * 0.25:
			_combo = true
		return
	if _busy():
		return
	_atk_mouse = src == "raton"
	_atk_pad = src == "mando"
	_hold_t = 0.0
	_heavy_done = false
	_target = {}
	_start("attack_slash1", 1.0)

## Mirar hacia un punto del mundo.
func face_to(x: float, z: float) -> void:
	if absf(x - px) + absf(z - pz) > 0.05:
		facing = atan2(x - px, z - pz)

## Recoger / usar: animacion segun el recurso y lo que se lleve en la mano.
func request_gather(e: Dictionary) -> bool:
	if _busy() or not st.grounded:
		return false
	var t: Vector2i = e["tile"]
	face_to(t.x + 0.5, t.y + 0.5)
	var hand := equipped("main_hand")
	var n := "interact"
	var spd := 1.2
	if e["type"] == "prop":
		var kind: String = e["kind"]
		if kind == "bush":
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
		stamina = minf(STAMINA_MAX, stamina + REGEN_RATE * stamina_regen_mult * delta)
	if exhausted and stamina >= RECOVERED:
		exhausted = false

func _held(a: String) -> bool:
	return input_enabled and (Input.is_action_pressed(a) or injected.get(a, false))

func _attack_held() -> bool:
	return input_enabled and (Input.is_action_pressed("atacar") or injected.get("atacar", false)
		or (_atk_mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or (_atk_pad and Input.is_action_pressed("accion")))

func _start_roll(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		facing = atan2(dir.x, dir.y)
	_target = {}
	_rolled = 0.0
	_start("roll")

func _start_climb(ledge: Dictionary) -> void:
	_climb_from = Vector3(st.x, st.y, st.z)
	_climb_to = ledge["pos"]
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
	var to: Vector3 = ledge["pos"]
	face_to(to.x, to.z)
	_start_climb(ledge)

func _climb_step() -> void:
	var a := _anim_info("climb_ledge")
	var rm: Array = a.get("root_motion_m", [])
	var k_up := minf(1.0, action_t / action_dur)
	var k_fw := k_up
	if not rm.is_empty():
		k_up = _root("climb_ledge", action_t, anim_speed, 0) / float(rm[-1][0])
		k_fw = _root("climb_ledge", action_t, anim_speed, 1) / float(rm[-1][1])
	st.x = lerpf(_climb_from.x, _climb_to.x, k_fw)
	st.z = lerpf(_climb_from.z, _climb_to.z, k_fw)
	st.y = lerpf(_climb_from.y, _climb_to.y, k_up)
	if action_t >= action_dur:
		Movement.place(world.wg, st, _climb_to.x, _climb_to.z)
		action = ""

func _end_action() -> void:
	var done := action
	action = ""
	if done in ["attack_slash1", "attack_slash2"]:
		if _attack_held() and _hold_t >= HEAVY_HOLD and not _heavy_done and not exhausted:
			_heavy_done = true
			spend(COST_HEAVY)
			_start("attack_heavy")
		elif _combo:
			_start("attack_slash2" if done == "attack_slash1" else "attack_slash1")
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
	_roll_wait = maxf(0.0, _roll_wait - delta)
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
	var block := _held("bloquear") and st.grounded and not dead
	if input_enabled and not dead:
		if Input.is_action_just_pressed("andar"):
			walk_toggle = not walk_toggle
		_hold_t = _hold_t + delta if _attack_held() else 0.0
		# rodar: R/Alt/R3, o B en carrera
		var roll: bool = Input.is_action_just_pressed("rodar") or injected.get("rodar", false)
		if Input.is_action_just_pressed("agacharse") and InputHints.gamepad and moving and dir.length() > 0.5 and not b_blocked:
			roll = true
		if roll and st.grounded and _roll_wait <= 0.0 and not exhausted and not action in ["roll", "climb_ledge", "hurt"]:
			spend(COST_ROLL)
			_start_roll(dir)
	st.hp = hp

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
	if block or crouch:
		spd = CROUCH_SPEED
		if push > 0.0:
			dir = dir.normalized()
	if push > 0.0 and not _busy():
		facing = atan2(dir.x, dir.y)

	match action:
		"roll":
			var d0 := _rolled
			_rolled = _root("roll", action_t + delta, anim_speed, 1)
			dir = Vector2(sin(facing), cos(facing))
			spd = (_rolled - d0) / delta
			jump_press = false
		"attack_slash1", "attack_slash2", "attack_heavy":
			dir *= 0.2
			jump_press = false
		"hurt":
			dir *= 0.25
			jump_press = false
		"land":
			dir *= 0.6
		"interact", "pick_up", "use_axe", "use_pickaxe", "use_tool":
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
	var was_grounded := st.grounded
	var x0 := st.x
	var z0 := st.z
	Movement.step(world.wg, st, dir, jump_press, delta, spd, world.solids_near)
	if was_grounded and not st.grounded and st.vy > 0.0:
		_jump_buf = 0.0
	var v := Vector2(st.x - x0, st.z - z0).length() / delta
	if was_grounded and not st.grounded and st.vy > 0.0:
		spend(COST_JUMP)
	elif run and st.grounded and action in ["", "land"] and v > Movement.SPEED * 0.8:
		spend(SPRINT_DRAIN * delta)
	px = st.x
	pz = st.z
	py = st.y
	hp = st.hp
	moving = v > 0.3

	if was_grounded and not st.grounded and st.vy > 0.0:
		_target = {}
		_start("jump_start")
	_air_t = 0.0 if st.grounded else _air_t + delta
	if st.last_damage > 0.0:
		hurt.emit(st.last_damage)
	if st.dead:
		st.dead = false
		_target = {}
		_start("death")
		action_dur += 0.6
		_publish()
		return
	if st.last_damage > 0.0:
		_start("hurt")
	elif st.grounded and not was_grounded and st.y > -1000.0 and _last_air > 0.2 and action in ["", "jump_start"]:
		_start("land")
	_last_air = _air_t

	if action != "":
		action_t += delta
		if not _target.is_empty() and not _fired and action_t >= _event_t:
			_fired = true
			gather_hit.emit(_target)
		if action == "roll" and (not st.grounded and _air_t > 0.15):
			action = ""
		elif action == "land" and action_t > 0.12 and push > 0.1:
			action = ""
		elif action == "jump_start" and st.grounded:
			action = ""
		elif action_t >= action_dur:
			if action == "roll":
				_roll_wait = ROLL_COOLDOWN
			_end_action()

	# locomocion
	if action == "":
		var n := "idle"
		var k := 1.0
		if not st.grounded and (_air_t > 0.12 or st.vy > 0.0):
			n = "jump_air" if st.vy > 0.0 else "fall"
		elif block:
			n = "block_walk" if moving else "block"
		elif crouch:
			n = "crouch_walk" if moving else "crouch"
		elif moving:
			n = "walk" if v < 2.8 else ("run" if v < 5.4 else "sprint")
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
	exhausted = false
	action = ""
	anim = "idle"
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
	position = Vector3(dx - world.origin_x, dy, dz - world.origin_z)
	if actor != null:
		actor.yaw = facing
		if actor.layered and loadout != "":
			actor.loadout = loadout
		var restart := anim_seq != _shown_seq
		_shown_seq = anim_seq
		var one_shot: bool = anim in ["use_axe", "use_pickaxe", "use_tool"] or not bool(_anim_info(anim).get("loop", true))
		actor.play(anim, not one_shot, restart)
		actor.speed = anim_speed
		actor.update(delta, world.cam_yaw)
