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

static func make(data: Dictionary, p_world: World) -> Player:
	var p := Player.new()
	p.peer_id = data["id"]
	p.name = str(data["id"])
	p.pname = data["name"]
	p.tint = data["tint"]
	p.px = data["x"]
	p.pz = data["z"]
	p.dx = p.px
	p.dz = p.pz
	p.spawn_x = p.px
	p.spawn_z = p.pz
	p.world = p_world
	p.set_multiplayer_authority(p.peer_id)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg := SceneReplicationConfig.new()
	for prop in ["px", "pz", "py", "facing", "moving", "hp"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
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

func _physics_process(delta: float) -> void:
	if not is_local() or world == null or world.wg == null or not world.started:
		return
	if not _placed:
		_placed = true
		Movement.place(world.wg, st, px, pz)
		py = st.y
		dy = py
	var dir := Vector2.ZERO
	var jump := false
	if input_enabled:
		dir = _read_dir(world.cam_yaw)
		jump = Input.is_action_pressed("saltar")
	# correr: Shift, L3 (alterna) o inclinar el stick a tope con el mando
	var run := sprint_lock or Input.is_action_pressed("correr") or (InputHints.gamepad and dir.length() > 0.9)
	st.hp = hp
	Movement.step(world.wg, st, dir, jump, delta, Movement.RUN_SPEED if run else Movement.SPEED)
	px = st.x
	pz = st.z
	py = st.y
	hp = st.hp
	moving = dir != Vector2.ZERO
	if moving:
		facing = atan2(dir.x, dir.y)
	if st.last_damage > 0.0:
		hurt.emit(st.last_damage)
	if st.dead:
		st.dead = false
		died.emit()

## Reaparicion: vuelve a (x, z) con vida completa.
func respawn(x: float, z: float) -> void:
	st.hp = 100.0
	hp = 100.0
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
		actor.play("walk" if moving else "idle")
		actor.update(delta, world.cam_yaw)
