# © 2026 Byleem Codex.
extends Node
## Flujo principal: menu, solo/anfitrión/cliente, camara ortografica rotable, entrada y construccion.
## Todo usa `multiplayer` del propio nodo, asi que se pueden instanciar varios Main en un mismo proceso (pruebas).

const PORT := 7777
const Invite := preload("res://scripts/net/invite.gd")
const PortOpener := preload("res://scripts/net/port_opener.gd")
const Tutorial := preload("res://scripts/tutorial/tutorial.gd")
const Efectos := preload("res://scripts/fx/efectos.gd")
const AUTOSAVE_S := 120.0
const DIST := 300.0
const CAM_STICK_SPEED := 2.0   # rad/s con el stick derecho a tope

@export var show_menu := true
@export var render_enabled := true

## Abrir el puerto en el router (UPnP). Solo en el juego con ventana; las pruebas no lo tocan nunca.
var use_upnp := true
var invite_code := ""             # anfitrión: el código para invitar ("" = no hay partida abierta)
var invite_note := ""             # hasta dónde sirve ese código
var _opener: PortOpener            # mientras la partida esté abierta (al cerrarla se quita del router)
var _invite_port := 0
var _asking := false               # aún no ha contestado el router

var pack: PackDB
var world: World
var players: Node3D
var spawner: MultiplayerSpawner
var cam: Camera3D
var hud: HUD
var ui: EcoUI
var tutorial: Tutorial
var fx: Node3D                   # efectos de imagen (hierba, sombras, brillo)
var local_player: Player
var cam_yaw := 0.0
var cam_target := 0.0
var zoom := 2
var build: BuildingMode
var cam_y := 1.0
var placing := ""
var ghost: SpriteActor
var ghost_tile := Vector2i.ZERO
var ghost_ok := false
var playing := false
var is_host := false
var my_name := "Viajero"
var my_color := Color.WHITE
var join_ip := ""
var _tween: Tween
var _auto_t := 0.0
var _save_t := 0.0
var world_name := ""              # carpeta del mundo en curso ("" = sin guardado)
var _dialog: FileDialog
var _info_t := 0.0

func _ready() -> void:
	pack = PackDB.get_instance()
	# zoom entero: 1 m = px_per_m * zoom px. Pack real (48 px de base = 24 px/m) y provisional (16 px/m): zoom 2
	zoom = 1 if pack.px_per_m >= 32.0 else 2
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_setup_input()
	world = World.new()
	world.name = "World"
	add_child(world)
	world.guard.enabled = show_menu
	use_upnp = show_menu and render_enabled and DisplayServer.get_name() != "headless"
	players = Node3D.new()
	players.name = "Players"
	add_child(players)
	world.players_root = players
	spawner = MultiplayerSpawner.new()
	spawner.name = "Spawner"
	add_child(spawner)
	spawner.spawn_path = NodePath("../Players")
	spawner.spawn_function = _spawn_player
	players.child_entered_tree.connect(_on_player_added)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.09, 0.12, 0.16)
	env.environment = e
	add_child(env)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 1.0
	cam.far = 1200.0
	add_child(cam)
	cam.current = render_enabled
	var layer := CanvasLayer.new()
	add_child(layer)
	UIKit.ensure_actions()
	Settings.ensure_buses()
	if render_enabled:
		Settings.load_file()
		Settings.apply_audio()
		if show_menu:
			Settings.apply_video()
	Bindings.apply()
	hud = HUD.new()
	layer.add_child(hud)
	hud.menu.setup(self)
	hud.pause_box.main = self
	hud.minimap.main = self
	hud.mapa.main = self
	layer.visible = render_enabled
	ui = EcoUI.new()
	hud.game.add_child(ui)
	hud.eco_ui = ui
	ui.setup(self)
	hud.debug_pressed.connect(func(): _set_pause(false); ui.toggle_debug())
	hud.log_toggled.connect(func():
		ui.set_log(not ui.log_on)
		hud.pause_box.set_log_text(ui.log_on)
		if ui.log_on:
			world.message.emit("Los tiempos de los hitos se guardan en %s" % ProjectSettings.globalize_path(EcoUI.log_path)))
	build = BuildingMode.new()
	add_child(build)
	build.setup(self)
	tutorial = Tutorial.new()
	hud.game.add_child(tutorial)
	tutorial.setup(self)
	if render_enabled:
		fx = Efectos.new()
		add_child(fx)
		fx.setup(self)
	hud.exit_pressed.connect(back_to_menu)
	hud.resume_pressed.connect(_set_pause.bind(false))
	hud.save_pressed.connect(save_game)
	hud.export_pressed.connect(_export)
	hud.quit_pressed.connect(quit_game)
	world.inventory_changed.connect(_on_inventory)
	hud.equip_cycle.connect(_cycle_equip)
	world.message.connect(hud.push_message)
	world.join_done.connect(_on_join_done)
	world.consumed.connect(func(item): if local_player != null: local_player.apply_food(item))
	world.init_received.connect(_on_init)
	world.traveled.connect(_on_traveled)
	if show_menu:
		SaveStore.import_legacy()
	hud.show_menu(show_menu)
	if not render_enabled:
		hud.visible = false
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): hud.set_status("No se pudo conectar."); _stop_net())
	multiplayer.server_disconnected.connect(func(): back_to_menu("Se perdió la conexión con el anfitrión."))
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.peer_connected.connect(_keep_packets)
	_apply_cmdline()

## Teclado y mando (Xbox: A/B/X/Y, LB/RB, LT/RT, stick izquierdo L3, View = BACK, Menu = START).
func _setup_input() -> void:
	var keys := {"mov_adelante": [KEY_W, KEY_UP], "mov_atras": [KEY_S, KEY_DOWN], "mov_izq": [KEY_A, KEY_LEFT], "mov_der": [KEY_D, KEY_RIGHT],
		"saltar": [KEY_SPACE], "rodar": [KEY_R, KEY_ALT], "agacharse": [KEY_CTRL], "andar": [KEY_Z], "atacar": [KEY_J], "bloquear": [KEY_K],
		"inventario": [KEY_I], "equipo": [KEY_TAB], "hot_1": [KEY_1], "hot_2": [KEY_2], "hot_3": [KEY_3], "rot_izq": [KEY_Q], "rot_der": [KEY_E], "accion": [KEY_F], "comer": [KEY_G], "mejorar": [KEY_U], "panel": [KEY_C],
		"cancelar": [KEY_ESCAPE], "guardar": [KEY_F5], "ayuda": [KEY_F1], "depurar": [KEY_F3], "dbg_borde": [KEY_F4],
		"mapa": [KEY_M], "viajar": [KEY_Y],
		"correr": [KEY_SHIFT], "pausa": [KEY_P], "orden_reunir": [KEY_4], "orden_mantener": [KEY_5], "orden_replegar": [KEY_6]}
	var buttons := {"saltar": [JOY_BUTTON_A], "cancelar": [JOY_BUTTON_B], "accion": [JOY_BUTTON_X], "panel": [JOY_BUTTON_Y],
		"agacharse": [JOY_BUTTON_B], "rodar": [JOY_BUTTON_RIGHT_STICK], "inventario": [JOY_BUTTON_BACK],
		"ayuda": [JOY_BUTTON_DPAD_DOWN], "zoom_menos": [JOY_BUTTON_DPAD_LEFT], "zoom_mas": [JOY_BUTTON_DPAD_RIGHT], "pausa": [JOY_BUTTON_START], "rot_izq": [JOY_BUTTON_LEFT_SHOULDER], "rot_der": [JOY_BUTTON_RIGHT_SHOULDER],
		"mejorar": [JOY_BUTTON_DPAD_UP], "correr": [JOY_BUTTON_LEFT_STICK]}
	# eje, sentido: stick izquierdo para mover, derecho para girar la camara (continuo), gatillos para zoom por pasos
	var axes := {"mov_izq": [JOY_AXIS_LEFT_X, -1.0], "mov_der": [JOY_AXIS_LEFT_X, 1.0], "mov_adelante": [JOY_AXIS_LEFT_Y, -1.0],
		"mov_atras": [JOY_AXIS_LEFT_Y, 1.0], "cam_izq": [JOY_AXIS_RIGHT_X, -1.0], "cam_der": [JOY_AXIS_RIGHT_X, 1.0],
		"bloquear": [JOY_AXIS_TRIGGER_LEFT, 1.0], "atacar": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
		"hot_prev": [JOY_AXIS_RIGHT_Y, -1.0], "hot_next": [JOY_AXIS_RIGHT_Y, 1.0]}
	var mouse := {"bloquear": MOUSE_BUTTON_RIGHT}
	var names := {}
	for a in keys: names[a] = true
	for a in buttons: names[a] = true
	for a in axes: names[a] = true
	for a in names:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a)
		for k in keys.get(a, []):
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
		for b in buttons.get(a, []):
			var jb := InputEventJoypadButton.new()
			jb.button_index = b
			InputMap.action_add_event(a, jb)
		if axes.has(a):
			var jm := InputEventJoypadMotion.new()
			jm.axis = axes[a][0]
			jm.axis_value = axes[a][1]
			InputMap.action_add_event(a, jm)
		if mouse.has(a):
			var mb := InputEventMouseButton.new()
			mb.button_index = mouse[a]
			InputMap.action_add_event(a, mb)
		# zona muerta del stick: 0.2 para movimiento y camara; los gatillos usan el umbral por defecto
		if a.begins_with("mov_") or a.begins_with("cam_"):
			InputMap.action_set_deadzone(a, 0.2)
		elif a.begins_with("hot_p") or a.begins_with("hot_n"):
			InputMap.action_set_deadzone(a, 0.75)
		elif a in ["atacar", "bloquear"]:
			InputMap.action_set_deadzone(a, 0.4)

func _apply_cmdline() -> void:
	var opts := {}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if opts.has("radio"):
		_cli_radius = float(opts["radio"])
	var nm: String = opts.get("nombre", "Viajero")
	var sd := seed_from_text(opts.get("semilla", str(randi() % 1000000)))
	var r := _cli_radius if _cli_radius > 0 else World.new_radius()
	if opts.has("solo"):
		start_solo.call_deferred(sd, r, nm, Color.WHITE, opts.get("mundo", SaveStore.LEGACY_WORLD))
	elif opts.has("anfitrion"):
		host_game.call_deferred(PORT, sd, r, nm, Color.WHITE, opts.get("mundo", SaveStore.LEGACY_WORLD))
	elif opts.has("unirse"):
		join_game.call_deferred(opts.get("ip", "127.0.0.1"), PORT, nm, Color.WHITE)
	if opts.has("tp"):
		var xz: PackedStringArray = opts["tp"].split(",")
		_cli_tp = Vector2(float(xz[0]), float(xz[1]))

var _cli_radius := -1.0
var _cli_tp := Vector2(INF, INF)
var profile: Dictionary = {}       # personaje en uso ({} = partida sin personaje: pruebas y línea de órdenes)
var _saved_at := 0                 # ms del último guardado
var _play_from := 0                # ms desde que corre el tiempo jugado sin apuntar

## Entra en un mundo con un personaje guardado (desde el menú).
func play(p: Dictionary, wname: String, p_seed: int, p_radius: float, multi: bool = false) -> void:
	profile = p
	var color := Color.html(p.get("color", "ffffff"))
	var pname: String = p.get("name", "Viajero")
	if multi:
		host_game(PORT, p_seed, p_radius, pname, color, wname)
	else:
		start_solo(p_seed, p_radius, pname, color, wname)

## `where`: código de invitación, IP o «IP:puerto».
func join(p: Dictionary, where: String) -> void:
	profile = p
	var to := Invite.parse(where, PORT)
	join_game(to["ip"], to["port"], p.get("name", "Viajero"), Color.html(p.get("color", "ffffff")))

## Abre la partida en curso a otros jugadores (menú de pausa).
func open_to_lan() -> void:
	if is_host or world_name == "":
		return
	save_game()
	var wname := world_name
	_set_pause(false)
	playing = false
	_clear_players()
	world.started = false
	world._clear()
	if host_game(PORT, 0, world.radius, my_name, my_color, wname) != OK:
		start_solo(0, world.radius, my_name, my_color, wname)
	world.message.emit("Partida abierta en el puerto %d." % PORT if is_host else "No se pudo abrir el puerto.")

func save_age() -> float:
	return (Time.get_ticks_msec() - _saved_at) / 1000.0

## Lo que el personaje se lleva a otros mundos.
func _save_profile() -> void:
	if profile.is_empty() or not playing or local_player == null or not world.my_inv.has("s"):
		return
	var inv: Dictionary = world._player_data(multiplayer.get_unique_id())["inv"] if multiplayer.is_server() else world.my_inv.duplicate(true)
	profile["inv"] = inv
	profile["loadout"] = local_player.loadout
	var now := Time.get_ticks_msec()
	profile["playtime"] = float(profile.get("playtime", 0.0)) + (now - _play_from) / 1000.0
	_play_from = now
	profile["last"] = int(Time.get_unix_time_from_system())
	Profiles.save(profile)

# ------------------------------------------------------------------ inicio de partidas
static func seed_from_text(t: String) -> int:
	t = t.strip_edges()
	if t.is_valid_int():
		return int(t)
	return t.hash() & 0x7fffffff

## Dificultad elegida para el próximo mundo que se cree.
var new_difficulty := "normal"
var new_season_days := 7

## Si el mundo ya existe se carga; si no, se crea con la semilla dada.
func _begin_world(p_seed: int, p_radius: float, pname: String, color: Color, data: Dictionary) -> void:
	world.load_state(data)
	if data.is_empty():
		world.difficulty = new_difficulty
		world.sky.season_days = new_season_days
		world.start(p_seed, p_radius, {}, 0.0, {}, World.new_gen)
	else:
		world.start(data["seed"], data["radius"], data["diffs"], data["time"], data.get("drops", {}), int(data.get("gen", 1)))
	my_name = pname
	my_color = color
	world.local_id = multiplayer.get_unique_id()
	_saved_at = Time.get_ticks_msec()
	world.srv_join(pname, "#" + color.to_html(false), profile)

## false = el mundo existe pero no se puede leer: no se arranca para no pisarlo.
func _load_data(wname: String, out: Dictionary) -> bool:
	if wname == "" or not SaveStore.exists(wname):
		return true
	out.merge(SaveStore.load_world(wname))
	if out.is_empty():
		hud.set_status("El mundo «%s» está dañado; elige otro nombre." % wname)
		return false
	return true

func start_solo(p_seed: int, p_radius: float, pname: String, color: Color, wname: String = "") -> void:
	_stop_net()
	var data := {}
	if not _load_data(wname, data):
		return
	is_host = false
	world_name = wname
	_save_t = 0.0
	_begin_world(p_seed, p_radius, pname, color, data)

func host_game(port: int, p_seed: int, p_radius: float, pname: String, color: Color, wname: String = "") -> Error:
	_stop_net()
	var data := {}
	if not _load_data(wname, data):
		return ERR_FILE_CORRUPT
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 3)
	if err != OK:
		hud.set_status("No se pudo abrir el puerto %d (¿ya está en uso?)." % port)
		return err
	multiplayer.multiplayer_peer = peer
	is_host = true
	world_name = wname
	_save_t = 0.0
	_begin_world(p_seed, p_radius, pname, color, data)
	_open_invite(port)
	return OK

## El código sale al momento con la dirección de casa; si el router deja abrir el puerto, se cambia por el de
## internet.
func _open_invite(port: int) -> void:
	_invite_port = port
	invite_code = Invite.encode(Invite.local_ip(), port)
	invite_note = "Solo en tu red local."
	if use_upnp:
		_opener = PortOpener.new()
		_opener.start(port)
		_asking = true
		invite_note = "Probando a abrir el puerto en el router..."
	world.message.emit("Código de invitación: %s (también en el menú de pausa)." % invite_code)

func _poll_invite() -> void:
	if not _asking:
		return
	var got := _opener.poll()
	if got.is_empty():
		return
	_asking = false
	if got["ip"] == "":
		invite_note = "El router no deja abrir el puerto: solo red local, o por IP abriéndolo a mano."
	else:
		invite_code = Invite.encode(got["ip"], _invite_port)
		invite_note = "Sirve desde internet."
	world.message.emit("%s Código: %s" % [invite_note, invite_code])

func join_game(ip: String, port: int, pname: String, color: Color) -> Error:
	_stop_net()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		hud.set_status("No se pudo crear el cliente.")
		return err
	multiplayer.multiplayer_peer = peer
	world_name = ""
	my_name = pname
	my_color = color
	hud.set_status("Conectando a %s:%d ..." % [ip, port])
	return OK

func _close_port() -> void:
	if _opener != null:
		_opener.close()
		_opener = null

func _exit_tree() -> void:
	_close_port()

func _stop_net() -> void:
	_close_port()
	_asking = false
	invite_code = ""
	invite_note = ""
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func back_to_menu(reason: String = "") -> void:
	_autosave()
	_save_profile()
	hud.mapa.close()
	build.set_active(false)
	playing = false
	world_name = ""
	_set_pause(false)
	_clear_players()
	world.started = false
	world._clear()
	_stop_net()
	cancel_place()
	ui.close_all()
	_had_tools = {}
	profile = {}
	hud.show_menu(true)
	hud.set_status(reason)

func _clear_players() -> void:
	for c in players.get_children():
		c.free()
	local_player = null

## Al entrar hay parones y ENet, al ver retrasos, tira paquetes sin garantía durante 5 s: las posiciones
## de los demás llegaban tarde. Se le pide que no descarte (es una partida de 4, sobra ancho de banda).
func _keep_packets(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null or (not multiplayer.is_server() and id != 1):
		return
	var peer := enet.get_peer(id)
	if peer != null:
		peer.throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)

func _on_connected() -> void:
	world.local_id = multiplayer.get_unique_id()
	world.ask("srv_join", [my_name, "#" + my_color.to_html(false), profile])

func _on_init() -> void:
	playing = true
	_play_from = Time.get_ticks_msec()
	hud.show_menu(false)

func _on_join_done(id: int) -> void:
	if not multiplayer.is_server():
		return
	var n := players.get_child_count()
	var st := world.saved_player(world.names[id], id)
	var p_load: String = st.get("loadout", "")
	if id == 1 and not profile.is_empty():
		p_load = profile.get("loadout", p_load)
	spawner.spawn({"id": id, "name": world.names[id], "tint": world.colors[id], "x": st.get("x", 0.5 + (n % 4) * 1.6),
		"z": st.get("z", 3.0), "hp": st.get("hp", 100.0), "stamina": st.get("stamina", 100.0), "food": st.get("food", 100.0), "loadout": p_load,
		"char": world.chars.get(id, "")})
	if id == 1:
		_on_init()
		_autosave()

func _spawn_player(data: Variant) -> Node:
	return Player.make(data, world)

func _on_player_added(n: Node) -> void:
	var p := n as Player
	if p == null:
		return
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		world.guard.watch(p)
	if p.peer_id == multiplayer.get_unique_id():
		local_player = p
		p.died.connect(_on_died)
		p.gather_hit.connect(_send_act)
		p.hurt.connect(func(a): world.message.emit("Daño: -%d de vida" % int(a)))
		p.consume.connect(func(item): world.ask("srv_consume", [item]))
		p.rolled.connect(func(): world.combat.ask("srv_roll"))
		p.swung.connect(func(heavy): world.combat.ask("srv_swing", [p.facing, heavy]))
		p.drew.connect(func(): world.combat.ask("srv_draw"))
		p.shot.connect(func(): world.combat.ask("srv_shoot", [p.facing]))
		if _cli_tp.x != INF:
			p.teleport.call_deferred(_cli_tp.x, _cli_tp.y)

func _on_peer_left(id: int) -> void:
	if multiplayer.is_server():
		var p := players.get_node_or_null(str(id))
		world.forget_peer(id)
		if p != null:
			p.queue_free()
		world.message.emit("%s se ha desconectado." % world.names.get(id, "Un jugador"))

func _on_died() -> void:
	var rp := world.respawn_point(multiplayer.get_unique_id(), my_name)
	var where := "tu cama" if world.rest.bed_point() != null else ("tu hogar" if world.building.home_point() != null else ("tu fogata" if rp != Vector2(0.5, 0.5) else "el inicio"))
	world.message.emit("Has muerto. Reapareces en %s." % where)
	world.rest.ask("srv_died", [Vector2(local_player.px, local_player.pz)])
	local_player.respawn(rp.x, rp.y)

# ------------------------------------------------------------------ equipo
var _had_tools := {}
## tipo de herramienta -> objeto que se ve en la mano
const HAND := {"hacha": "axe", "pico": "pickaxe", "espada": "sword", "lanza": "spear", "pala": "hoe", "azada": "hoe",
	"martillo": "hammer", "garrote": "hammer", "taladro": "hammer"}
var _upgrade_ask := {}           # desmontar pide confirmación

func _on_inventory(_inv: Dictionary) -> void:
	ui.refresh()
	# una herramienta recien fabricada se empuña sola
	var have := {}
	for sl in world.my_inv.get("s", []):
		if sl != null and HAND.has(Economy.tool_of(sl["id"]).get("tipo", "")):
			have[sl["id"]] = true
	for id in have:
		if not _had_tools.is_empty() and not _had_tools.has(id):
			equip_item(id)
	if local_player != null:
		have["_"] = true
		_had_tools = have
	if placing != "" and Inv.count(world.my_inv, placing) < 1:
		cancel_place()

func equip_item(id: String) -> void:
	var vis: String = HAND.get(Economy.tool_of(id).get("tipo", ""), "")
	if local_player != null and vis != "" and local_player.equipped("main_hand") != vis:
		local_player.equip("main_hand", vis)
		hud.refresh_equipment(local_player)

## Elige un hueco de la barra rápida: empuña la herramienta o empieza a colocar el objeto.
func select_hot(i: int) -> void:
	if local_player == null:
		return
	world.eco.ask("srv_slot", ["sel", i])
	var s: Array = world.my_inv.get("s", [])
	var id: String = s[i]["id"] if i < s.size() and s[i] != null else ""
	cancel_place()
	if World.BUILD.has(id):
		_begin_place(id)
	elif id != "":
		equip_item(id)
		hud.push_message("En la mano: " + Economy.name_of(id))
	ui.refresh()

func held() -> String:
	var s: Array = world.my_inv.get("s", [])
	var i := int(world.my_inv.get("sel", 0))
	return s[i]["id"] if i < s.size() and s[i] != null else ""

func toggle_equipment() -> void:
	var on := not hud.equip_panel.visible
	ui.close_all()
	hud.equip_panel.visible = on
	if on:
		hud.refresh_equipment(local_player)
	hud.focus_default()

func _cycle_equip(slot: String, step: int) -> void:
	if local_player == null:
		return
	local_player.cycle(slot, step)
	CharLayers.prewarm(local_player.info, local_player.loadout)
	hud.refresh_equipment(local_player)

# ------------------------------------------------------------------ construccion
func _begin_place(type: String) -> void:
	build.set_active(false)
	cancel_place()
	ui.close_all()
	placing = type
	var def: Dictionary = World.BUILD[type]
	ghost = SpriteActor.new()
	add_child(ghost)
	ghost.setup(pack.sprites[def["sprite"]], pack.px_per_m, Color(1, 1, 1, 0.6))
	_footprint = Footprint.new()
	add_child(_footprint)
	hud.push_message("Colocando %s: %s colocar, %s cancelar" % [def["label"], InputHints.pick("clic izquierdo o " + InputHints.kb("F"), InputHints.btn("X")),
		InputHints.pick("Esc / clic derecho", "B")])

var _footprint: Footprint

func cancel_place() -> void:
	placing = ""
	if _footprint != null:
		_footprint.queue_free()
		_footprint = null
	if ghost != null:
		ghost.queue_free()
		ghost = null

func _update_ghost(dt: float) -> void:
	if ghost == null or local_player == null:
		return
	var mp := get_viewport().get_mouse_position()
	var hit := world.pick_ground(cam.project_ray_origin(mp), cam.project_ray_normal(mp), local_player.py)
	if InputHints.gamepad:      # con mando, la casilla de delante
		var f := dig_tile()
		hit = [f.x + 0.5, f.y + 0.5]
	if hit.is_empty():
		ghost.visible = false
		_footprint.visible = false
		return
	ghost.visible = true
	ghost_tile = Vector2i(floori(hit[0]), floori(hit[1]))
	var why := world.can_place(placing, ghost_tile)
	var pp := Vector2(local_player.px, local_player.pz)
	if why == "" and Vector2(ghost_tile.x + 0.5, ghost_tile.y + 0.5).distance_to(pp) > 10.0:
		why = "Demasiado lejos"
	ghost_ok = why == ""
	var lv := world.wg.level(ghost_tile.x, ghost_tile.y)
	ghost.position = Vector3(ghost_tile.x + 0.5 - world.origin_x, float(lv), ghost_tile.y + 0.5 - world.origin_z)
	ghost.spr.modulate = Color(0.6, 1, 0.6, 0.65) if ghost_ok else Color(1, 0.4, 0.4, 0.65)
	ghost.update(dt, cam_yaw)
	_footprint.visible = true
	_footprint.show_at(ghost.position, World.BUILD[placing]["label"], ghost_ok)
	hud.info_lbl.text = "%s colocar · %s cancelar" % [InputHints.tag("F", "X"), InputHints.tag("Esc", "B")] if ghost_ok else why

# ------------------------------------------------------------------ entrada
func _input(ev: InputEvent) -> void:
	InputHints.observe(ev)

func _unhandled_input(ev: InputEvent) -> void:
	if not playing:
		return
	# pausa: pausa/cancelar cierran el submenú o la pausa; el resto lo atiende la interfaz
	if hud.pause_box.visible:
		if (ev.is_action_pressed("pausa") or ev.is_action_pressed("cancelar")) and not hud.pause_box.back():
			local_player.b_blocked = true
			_set_pause(false)
		return
	# mapa grande: abierto se queda con la entrada; M lo abre y View mantenido también
	if hud.mapa.visible:
		hud.mapa.handle(ev)
		return
	if ev.is_action_pressed("mapa") and not build.active:      # construyendo, M cambia el material
		hud.mapa.open()
		return
	if ev is InputEventJoypadButton and ev.is_action_pressed("inventario"):
		hud.mapa.arm_hold()
	if ui.any_open() or hud.equip_panel.visible:
		_panel_input(ev)
		return
	if hud.help_lbl.visible and ev.is_action_pressed("cancelar"):
		local_player.b_blocked = true
		hud.help_lbl.visible = false
		return
	if ev is InputEventJoypadButton and ev.is_action_pressed("correr") and local_player != null:
		local_player.sprint_lock = not local_player.sprint_lock
		return
	if not world.air.aloft(multiplayer.get_unique_id()) and build.handle(ev):
		return
	for i in Inv.HOTBAR:
		if ev.is_action_pressed("hot_%d" % (i + 1)):
			select_hot(i)
			return
	if ev is InputEventMouseButton and ev.pressed:
		match ev.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_zoom(1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(-1)
			MOUSE_BUTTON_RIGHT:
				cancel_place()
			MOUSE_BUTTON_LEFT:
				_click(ev.position)
	if ev.is_action_pressed("rot_izq"):
		rotate_camera(-1)
	elif ev.is_action_pressed("rot_der"):
		rotate_camera(1)
	elif ev.is_action_pressed("zoom_mas"):
		_zoom(1)
	elif ev.is_action_pressed("zoom_menos"):
		_zoom(-1)
	elif ev.is_action_pressed("pausa"):
		_set_pause(not hud.pause_box.visible)
	elif ev.is_action_pressed("cancelar"):
		if local_player != null and placing != "":
			local_player.b_blocked = true
		if placing != "":
			cancel_place()
		elif ev is InputEventKey:      # B del mando no abre la pausa (es agacharse); Start sí
			_set_pause(true)
	elif ev.is_action_pressed("inventario"):
		ui.toggle_inventory()
		hud.focus_default()
	elif ev.is_action_pressed("equipo"):
		toggle_equipment()
	elif ev.is_action_pressed("panel"):
		toggle_craft()
	elif ev.is_action_pressed("depurar"):
		ui.toggle_debug()
	elif ev.is_action_pressed("ayuda"):
		hud.help_lbl.visible = not hud.help_lbl.visible
	elif ev.is_action_pressed("guardar"):
		save_game()
	elif ev.is_action_pressed("orden_reunir") or ev.is_action_pressed("orden_mantener") or ev.is_action_pressed("orden_replegar"):
		for o in ["reunir", "mantener", "replegar"]:
			if ev.is_action_pressed("orden_" + o):
				world.alarm.order(o)
	elif ev.is_action_pressed("dbg_borde") and local_player != null and multiplayer.is_server():
		var c: Vector2i = (world.wg as WorldGen3).rim if world.gen >= 3 else Vector2i.ZERO
		local_player.teleport(c.x + world.wg.d0 - 12.0, c.y + 0.5)
	elif ev.is_action_pressed("comer"):
		_eat()
	elif ev.is_action_pressed("mejorar") and local_player != null and world.explore_cargo(local_player):
		pass
	elif ev.is_action_pressed("mejorar") and ui.open_project():
		pass
	elif ev.is_action_pressed("mejorar"):
		var near := _nearest_bld()
		if not near.is_empty():
			_upgrade(near["tile"])
		elif local_player != null and world.layers.take_down(local_player):
			pass
		elif ev is InputEventJoypadButton:
			_eat()      # D-pad arriba sin edificio al lado: comer
	elif ev.is_action_pressed("accion"):
		if placing != "" and ghost_ok:
			world.ask("srv_place", [placing, ghost_tile.x, ghost_tile.y])
		elif ev is InputEventJoypadButton:
			# X: recoger/usar lo que haya al lado; si no hay nada, atacar
			if not _act_nearest() and placing == "" and local_player != null:
				local_player.request_attack("mando")
		else:
			_act_nearest()

## Entrada con un panel abierto: primero el panel; luego las teclas que abren o cierran paneles.
func _panel_input(ev: InputEvent) -> void:
	if ui.handle(ev):
		return
	# Y del mando: construcción (mantener) o fabricar (pulsar), como sin panel
	if ev is InputEventJoypadButton and ev.is_action("panel") and build.handle(ev):
		return
	if ev.is_action_pressed("cancelar") or ev.is_action_pressed("pausa"):
		if local_player != null:
			local_player.b_blocked = true
		ui.close_all()
	elif ev.is_action_pressed("inventario"):
		ui.toggle_inventory()
	elif ev.is_action_pressed("equipo"):
		toggle_equipment()
	elif ev.is_action_pressed("panel"):
		toggle_craft()
	elif ev.is_action_pressed("depurar"):
		ui.toggle_debug()
	else:
		for i in Inv.HOTBAR:
			if ev.is_action_pressed("hot_%d" % (i + 1)):
				select_hot(i)

## C / Y: cierra lo abierto; si no, la interfaz de lo que haya al lado (cofre, edificio, estación) o fabricar a mano.
func toggle_craft() -> void:
	if ui.any_open():
		ui.close_all()
		return
	var near := _nearest_bld()
	var type: String = "" if near.is_empty() or near["dist"] > 2.5 else world.get_bld(near["tile"])["type"]
	if type == "gaceta":
		open_board(near["tile"])
	elif type == "cofre":
		ui.open_chest(near["tile"])
	elif type in Militia.BUILDINGS:
		ui.open_militia()
	elif type != "" and World.BUILD[type].has("prod"):
		ui.open_building(near["tile"])
	else:
		ui.open_craft(type)

## Mejorar un edificio de producción; una estación se desmonta pulsando dos veces.
func _upgrade(t: Vector2i) -> void:
	var b := world.get_bld(t)
	if not World.BUILD[b["type"]].has("prod"):
		var now := Time.get_ticks_msec()
		if _upgrade_ask.get("t") != t or now - int(_upgrade_ask.get("at", 0)) > 3000:
			_upgrade_ask = {"t": t, "at": now}
			world.message.emit("Pulsa otra vez para desmontar: %s" % World.BUILD[b["type"]]["label"])
			return
		_upgrade_ask = {}
	world.ask("srv_upgrade", [t.x, t.y])

## Tablón propio: la gaceta del pueblo más cercano.
func open_board(t: Vector2i) -> void:
	var v := world.villages.nearest(Vector2(t.x + 0.5, t.y + 0.5))
	if v.is_empty():
		world.message.emit("No hay ningún pueblo lo bastante cerca para traer noticias.")
	else:
		ui.open_trade(v["id"], "gaceta", true)

## Abre o cierra la puerta que haya al alcance.
func try_door() -> bool:
	if local_player == null:
		return false
	var k: Variant = world.building.door_near(local_player.px, local_player.pz, local_player.facing)
	if k == null:
		return false
	world.building_ask("srv_toggle", [k])
	return true

func _zoom(d: int) -> void:
	zoom = clampi(zoom + d, 1, 3 if pack.px_per_m >= 32.0 else 5)

func _set_pause(on: bool) -> void:
	if on:
		ui.close_all()
		hud.help_lbl.visible = false
		hud.pause_box.open()
		# bajo tierra: salida de emergencia, nadie se queda atrapado
		if local_player != null and world.layers.plane_of(local_player.px, local_player.pz) != 0:
			var home := UIKit.button(hud.pause_box.canvas, "Volver a mi cama (deja saco)", 470, 588, 340, 40, go_home, "rojo")
			home.name = "volver_cama"
	else:
		hud.pause_box.visible = false
	if local_player != null:
		local_player.input_enabled = not on

## «Volver a mi cama»: lo de la mochila queda en un saco donde estabas y apareces en tu cama (u hogar, o inicio).
func go_home() -> void:
	_set_pause(false)
	if local_player == null or local_player.hp <= 0.0:
		return
	var rp := world.respawn_point(multiplayer.get_unique_id(), my_name)
	world.rest.ask("srv_died", [Vector2(local_player.px, local_player.pz)])
	local_player.teleport(rp.x, rp.y)
	_on_traveled(rp.x, rp.y)

## Fundido corto al cambiar de sitio de golpe.
func _on_traveled(_x: float, _z: float) -> void:
	if local_player != null:
		cam_y = local_player.dy
	if not render_enabled:
		return
	var veil := ColorRect.new()
	veil.color = Color.BLACK
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.game.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := veil.create_tween()
	tw.tween_property(veil, "color:a", 0.0, 0.4)
	tw.tween_callback(veil.queue_free)

## Gira la camara +-45 grados con una interpolacion corta. Los pasos de 90 dan el encuadre 3/4; los de 45, el isometrico.
func rotate_camera(dir: int) -> void:
	cam_target += dir * PI / 4.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "cam_yaw", cam_target, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _click(pos: Vector2, attack: bool = true) -> void:
	if local_player == null or world.air.craft_of(local_player.peer_id) != -1:
		return
	if build.active:
		if attack:
			build.place()
		return
	if placing != "":
		if ghost_ok:
			world.ask("srv_place", [placing, ghost_tile.x, ghost_tile.y])
		return
	if world.bosses.act(local_player, held()):
		return
	if held() == "martillo" and world.defense.repair_near(local_player):
		return
	if held() == "cana_pescar" and world.fishing.water_ahead(local_player) != null:
		if attack:      # mantener pulsado no relanza ni tira
			world.fishing.act(local_player, held())
		return
	# con lazo, tijeras o comida en la mano, el clic va al animal de al lado
	if (held() in ["lazo", "tijeras"] or held() in AnimalDirector.FOODS) and world.animals.act(local_player, held(), INF):
		return
	# con el pico en la mano, el clic sobre una pared de al lado la pica
	if Economy.tool_of(held()).get("tipo", "") == "pico":
		var high := cam.project_ray_origin(pos)
		var ray := cam.project_ray_normal(pos)
		var on_top := high + ray * ((local_player.py + ChunkBuilder.ROCK_DRAW - high.y) / ray.y)
		var t := Vector2i(floori(on_top.x + world.origin_x), floori(on_top.z + world.origin_z))
		if world.mining.is_wall(t) and world.mining.mine_at(local_player, t, self):
			return
	var best := {}
	var bd := 90.0
	# en marcha el clic ataca: recoger se cancelaria al instante
	var running := attack and local_player.moving
	for e in ([] if running else world.props_near(local_player.px, local_player.pz, 4.5)):
		var a: SpriteActor = e["actor"]
		var sp := cam.unproject_position(a.global_position + Vector3(0, 0.8, 0))
		var d := sp.distance_to(pos)
		if d < bd:
			bd = d
			best = e
	if not best.is_empty():
		if _trowel(best):
			return
		_act(best)
		return
	if not running and Economy.tool_of(held()).get("tipo", "") == "desplantador":
		var at := world.pick_ground(cam.project_ray_origin(pos), cam.project_ray_normal(pos), local_player.py)
		if not at.is_empty() and Vector2(at[0] - local_player.px, at[1] - local_player.pz).length() < 2.5:
			world.eco.ask("srv_trowel", [floori(at[0]), floori(at[1])])
			return
	if not running and Economy.tool_of(held()).get("tipo", "") == "pala":
		var g := world.pick_ground(cam.project_ray_origin(pos), cam.project_ray_normal(pos), local_player.py)
		if not g.is_empty() and Vector2(g[0] - local_player.px, g[1] - local_player.pz).length() < 2.5:
			_dig(Vector2i(floori(g[0]), floori(g[1])))
			return
	if attack:
		var hit := world.pick_ground(cam.project_ray_origin(pos), cam.project_ray_normal(pos), local_player.py)
		if not hit.is_empty() and not local_player.moving:
			local_player.face_to(hit[0], hit[1])
		local_player.request_attack("raton")

## Empieza la animacion; la peticion al servidor sale en su fotograma de impacto.
func _act(e: Dictionary) -> void:
	if e["type"] == "bld":
		var type: String = world.get_bld(e["tile"]).get("type", "")
		var def: Dictionary = World.BUILD.get(type, {})
		if type == "gaceta":
			open_board(e["tile"])
		elif type == "cama":
			world.rest.ask("srv_use_bed", [e["tile"]])
			tutorial.note("cama")
		elif type == "pozo_cubierto":
			if held() == "cubo":
				world.eco.ask("srv_fill")
			else:
				local_player.request_drink()
		elif type in AnimalDirector.BUILDINGS or type in NpcDirector.BUILDINGS:
			world.ask("srv_interact", [e["tile"].x, e["tile"].y])
		elif type == "cofre":
			ui.open_chest(e["tile"])
		elif def.has("prod"):
			ui.open_building(e["tile"])
		elif not ui.recipes_of(type).is_empty():
			ui.open_craft(type)
		return
	else:
		# la herramienta adecuada que se lleve se ve en la mano
		var need: String = World.HARV.get(e["kind"], {}).get("tool", "")
		var slot := Inv.best_tool(world.my_inv, need)
		if slot >= 0:
			equip_item(world.my_inv["s"][slot]["id"])
	if not local_player.request_gather(e) and local_player.info.is_empty():
		_send_act(e)

## Con el desplantador en la mano, lo que se puede rascar o arrancar no se golpea. true = atendido.
func _trowel(e: Dictionary) -> bool:
	if Economy.tool_of(held()).get("tipo", "") != "desplantador" or not _trowelable(e):
		return false
	world.eco.ask("srv_trowel", [e["tile"].x, e["tile"].y])
	return true

func _trowelable(e: Dictionary) -> bool:
	if e["type"] == "bld":
		return world.get_bld(e["tile"]).get("type", "") == "flor"
	return e["kind"] == "flower" or Economy.data["desplantador"]["tablas"].has(e["kind"])

## Casilla que se cava con la pala: la de delante.
func dig_tile() -> Vector2i:
	var p := local_player
	return Vector2i(floori(p.px + sin(p.facing) * 1.0), floori(p.pz + cos(p.facing) * 1.0))

func _dig(t: Vector2i) -> void:
	if local_player.request_gather({"tile": t, "kind": "dig", "type": "dig"}) or local_player.info.is_empty():
		if local_player.info.is_empty():
			world.eco.ask("srv_dig", [t.x, t.y])

func _send_act(e: Dictionary) -> void:
	var t: Vector2i = e["tile"]
	if e.has("mine"):
		world.mining.ask("srv_mine", [t.x, t.y])
	elif e["type"] == "prop":
		world.ask("srv_harvest", [t.x, t.y])
	elif e["type"] == "dig":
		world.eco.ask("srv_dig", [t.x, t.y])
	elif e["type"] == "bld" and world.get_bld(t).get("type", "") in Militia.BUILDINGS:
		ui.open_militia()
	else:
		world.ask("srv_interact", [t.x, t.y])

func _nearest_bld() -> Dictionary:
	if local_player == null:
		return {}
	for e in world.props_near(local_player.px, local_player.pz, 4.5):
		if e["type"] == "bld":
			return e
	return {}

## `repeat`: tecla mantenida (no sube, baja ni lanza la caña una y otra vez).
func _act_nearest(repeat: bool = false) -> bool:
	if local_player == null or world.boats.panel_open() or world.voyage.panel_open():
		return false
	# en el globo, la tecla de usar es solo del globo
	if world.air.craft_of(local_player.peer_id) != -1:
		return not repeat and world.explore_use(local_player, held())
	if held() == "martillo" and world.defense.repair_near(local_player):
		return true
	if not repeat and not build.active and world.alarm.use(local_player):
		return true
	if not build.active and world.bosses.act(local_player, held()):
		return true
	if try_door():
		return true
	if build.active:
		return false
	if repeat and (not local_player.ride.is_empty() or world.explore_prompt(local_player, held()) != ""):
		return false
	var shop := world.villages.target(Vector2(local_player.px, local_player.pz))
	if not shop.is_empty():
		if not repeat:
			ui.open_trade(shop["id"], shop["tab"])
		return not repeat
	if not repeat and world.caravans.act(local_player):
		return true
	var camp := world.factions.near_camp(Vector2(local_player.px, local_player.pz))
	if camp != "":
		if not repeat:
			ui.open_faction(camp)
		return not repeat
	if not repeat and world.explore_use(local_player, held()):
		return true
	if not repeat and _talk():
		return true
	if world.layers.act(local_player) or world.mining.act(local_player, dig_tile(), self):
		return true
	var list := world.props_near(local_player.px, local_player.pz, 3.5)
	# las hierbas ceden el turno a lo que haya igual de cerca
	list.sort_custom(func(a, b): return a["dist"] + (1.2 if a["kind"] == "flower" else 0.0) < b["dist"] + (1.2 if b["kind"] == "flower" else 0.0))
	var tool: String = Economy.tool_of(held()).get("tipo", "")
	if world.animals.act(local_player, held(), INF if list.is_empty() else float(list[0]["dist"])):
		return true
	if tool == "desplantador":
		for e in list:
			if e["dist"] <= 1.6 and _trowel(e):
				return true
		if list.is_empty() or list[0]["dist"] > 1.6:
			world.eco.ask("srv_trowel", [dig_tile().x, dig_tile().y])
			return true
	if list.is_empty() or list[0]["dist"] > 1.6:
		if tool == "pala" and world.eco.can_dig(dig_tile()) == "":
			_dig(dig_tile())
			return true
		if tool == "cubo" and local_player.water_in_reach() != Vector2.ZERO:
			world.eco.ask("srv_fill")
			return true
	# junto al agua y sin nada pegado: beber
	if (list.is_empty() or list[0]["dist"] > 1.6) and local_player.request_drink():
		return true
	if list.is_empty():
		return false
	_act(list[0])
	return true

## Persona o mascota al alcance: abre su ficha o llama a la mascota.
func _talk() -> bool:
	var n := world.npcs.near(local_player.px, local_player.pz, 1.7)
	if n != null:
		ui.open_npc(n.npc_id)
		return true
	var m := world.npcs.pet_near(local_player.px, local_player.pz)
	if m != null:
		world.npcs.ask("srv_pet", [m.id])
		return true
	return false

## Come lo que se lleve en la mano si es comida; si no, la comida más ligera del inventario.
func _eat() -> void:
	if local_player == null:
		return
	var pick := held()
	if Economy.food_of(pick).is_empty():
		pick = ""
		for sl in world.my_inv.get("s", []):
			if sl != null and not Economy.food_of(sl["id"]).is_empty() and Economy.food_of(sl["id"])["hambre"] > 0:
				if pick == "" or Economy.food_of(sl["id"])["hambre"] < Economy.food_of(pick)["hambre"]:
					pick = sl["id"]
	if pick == "":
		world.message.emit("No tienes nada para comer.")
	else:
		local_player.request_eat(pick)

func eat(item: String) -> void:
	if local_player != null:
		local_player.request_eat(item)

# ------------------------------------------------------------------ guardado
func _can_save() -> bool:
	return playing and world.started and world_name != "" and multiplayer.has_multiplayer_peer() and multiplayer.is_server()

func _write_save() -> bool:
	_save_profile()
	var ok := SaveStore.save(world_name, world.save_dict())
	if ok:
		_saved_at = Time.get_ticks_msec()
	return ok

func save_game() -> void:
	if not multiplayer.is_server():
		world.message.emit("Solo el anfitrión puede guardar.")
	elif not _can_save():
		world.message.emit("Esta partida no tiene mundo donde guardar.")
	elif _write_save():
		_save_t = 0.0
		world.message.emit("Partida guardada.")
	else:
		world.message.emit("No se pudo guardar la partida.")

func _autosave() -> void:
	if not _can_save():
		return
	_save_t = 0.0
	world.message.emit("Guardado automático" if _write_save() else "No se pudo guardar la partida.")

func quit_game() -> void:
	_autosave()
	_save_profile()
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and world != null:
		_autosave()
		_save_profile()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and Settings.data["audio"]["silenciar_sin_foco"]:
		AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and world != null:
		AudioServer.set_bus_mute(0, int(Settings.data["audio"]["general"]) <= 0)

## Exporta el mundo en curso a un archivo .paradice (desde el menú se exporta en la pantalla de mundos).
func _export() -> void:
	if not _can_save() or not _write_save():
		world.message.emit("Solo el anfitrión puede exportar el mundo.")
		return
	var path := SaveStore.export_world(world_name)
	var text := "No hay un mundo guardado que exportar."
	if path != "":
		text = "Mundo exportado a: %s" % ProjectSettings.globalize_path(path)
	print(text)
	world.message.emit(text)

func import_file(path: String) -> void:
	hud.menu.import_file(path)

# ------------------------------------------------------------------ bucle
func _process(delta: float) -> void:
	Sfx.n().frame(self, delta)
	_poll_invite()
	if not playing or local_player == null or not world.started:
		return
	# stick derecho: giro continuo de la camara
	if not hud.pause_box.visible:
		var rx := Input.get_axis("cam_izq", "cam_der")
		if rx != 0.0:
			if _tween != null and _tween.is_valid():
				_tween.kill()
			cam_yaw += rx * CAM_STICK_SPEED * delta
			cam_target = cam_yaw
	world.cam_yaw = cam_yaw
	world.update_streaming(local_player.dx, local_player.dz, world.air.view.streaming())
	_update_camera(delta)
	world.air.view.update(self, delta)
	_update_ghost(delta)
	build.update(delta)
	world.building.update_view(delta, local_player.px, local_player.pz, local_player.py, cam_yaw)
	# con un panel abierto el personaje no se mueve (la cruceta y el stick navegan el panel)
	var blocked := hud.pause_box.visible or ui.any_open() or world.boats.panel_open() or world.voyage.panel_open()
	if blocked != _blocked:
		_blocked = blocked
		local_player.input_enabled = not blocked
	if Input.is_action_just_pressed("atacar") and placing == "" and not blocked:
		if not world.bosses.act(local_player, held(), true):
			local_player.request_attack()
	hud.name_lbl.text = "%s%s" % [my_name, "  (anfitrión)" if is_host else ""]
	hud.hp_bar.value = local_player.hp
	hud.stamina_bar.value = local_player.stamina
	hud.stamina_bar.modulate = Color(1, 0.6, 0.4) if local_player.exhausted else Color.WHITE
	hud.food_bar.value = local_player.food
	hud.starve_lbl.visible = local_player.food <= 0.0
	hud.food_bar.modulate = Color(1, 0.55, 0.45) if local_player.food < float(Economy.data["hambre"]["sin_aguante_bajo"]) else Color.WHITE
	if not hud.pause_box.visible and not ui.any_open() and absf(Input.get_action_strength("cam_der") - Input.get_action_strength("cam_izq")) < 0.5:
		for d in [["hot_prev", -1], ["hot_next", 1]]:
			if Input.is_action_just_pressed(d[0]):
				select_hot(posmod(int(world.my_inv.get("sel", 0)) + d[1], Inv.HOTBAR))
	if hud.game.visible:
		_hud_info(delta)
	# mantener el boton de accion pulsado repite el golpe
	if not blocked and not build.active and (Input.is_action_pressed("accion") or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and placing == "" and not _over_ui())):
		_auto_t += delta
		if _auto_t > 0.35:
			_auto_t = 0.0
			if Input.is_action_pressed("accion"):
				_act_nearest(true)
			else:
				_click(get_viewport().get_mouse_position(), false)
	else:
		_auto_t = 0.3
	_save_t += delta
	if _save_t > AUTOSAVE_S:
		_save_t = 0.0
		_autosave()
	if _cli_radius > 0.0 and absf(world.radius - _cli_radius) > 1.0 and multiplayer.is_server():
		world.ask("srv_set_radius", [_cli_radius])

var _blocked := false

func _over_ui() -> bool:
	var mp := hud.get_global_mouse_position()
	return ui.any_open() or world.boats.panel_open() or world.voyage.panel_open() or (hud.equip_panel.visible and hud.equip_panel.get_global_rect().has_point(mp)) \
		or (ui.hotbar.visible and Rect2(ui.hotbar.global_position, Vector2(184, 56)).has_point(mp))

func _update_camera(delta: float) -> void:
	var lp := local_player
	cam_y += (lp.dy - cam_y) * minf(1.0, delta * 6.0)
	var focus := Vector3(lp.position.x, cam_y + 0.9, lp.position.z)
	var pitch := deg_to_rad(pack.pitch_deg)
	var off := Vector3(sin(cam_yaw) * cos(pitch), sin(pitch), cos(cam_yaw) * cos(pitch)) * DIST
	cam.look_at_from_position(focus + off, focus, Vector3.UP)
	# el desplazamiento se ajusta a píxeles de pantalla enteros para que el suelo no parpadee al moverse
	var s := pack.px_per_m * zoom
	var right := cam.global_transform.basis.x
	var up := cam.global_transform.basis.y
	var fr := focus.dot(right)
	var fu := focus.dot(up)
	cam.position += right * (roundf(fr * s) / s - fr) + up * (roundf(fu * s) / s - fu)
	# 1 m = px_per_m px * zoom (entero): los pixeles de los sprites se mantienen nitidos
	var h := float(get_viewport().get_visible_rect().size.y)
	cam.size = h / (pack.px_per_m * zoom)

func _hud_info(delta: float) -> void:
	var lp := local_player
	var d := world.wg.dist0(floori(lp.px), floori(lp.pz))
	hud.dbg_lbl.text = "FPS %d · pos %.0f, %.0f · alt %.1f m\nchunks %d · radio %d m · borde a %d m" % [
		Engine.get_frames_per_second(), lp.px, lp.pz, lp.py, world.chunks.size(), int(world.radius), int(world.radius - d)]
	hud.dbg_lbl.visible = hud.help_lbl.visible and not build.active
	if build.active:
		hud.info_lbl.text = ""
		return
	if placing != "":
		return
	var info := ""
	var near := world.props_near(lp.px, lp.pz, 3.5)
	near.sort_custom(func(a, b): return a["dist"] + (1.2 if a["kind"] == "flower" else 0.0) < b["dist"] + (1.2 if b["kind"] == "flower" else 0.0))
	if not near.is_empty():
		var e: Dictionary = near[0]
		if e["type"] == "prop":
			var h: Dictionary = World.HARV[e["kind"]]
			info = "%s %s Recoger %s" % [InputHints.tag("Clic", "RT"), InputHints.tag("F", "X"), h["label"]] if not InputHints.gamepad else "%s Recoger %s" % [InputHints.tag("F", "X"), h["label"]]
			if e["kind"] == "ore" and ToolTiers.damage(world.my_inv, "ore") == 0:
				info += " (necesitas pico de piedra)"
		else:
			var b := world.get_bld(e["tile"])
			var def: Dictionary = World.BUILD[b["type"]]
			info = def["label"]
			if def.has("prod"):
				var stock := int(b["stock"])
				var cap := Eco.capacity_of(b)
				var cost := world.upgrade_cost(b)
				info = "%s Abrir %s · %d / %d%s\n%s mejorar (%s)" % [InputHints.tag("F", "X"), def["label"].to_lower(), stock, cap, "  ¡LLENO!" if stock >= cap else "",
					InputHints.tag("U", "Cruceta"), Economy.ingredients_text(cost) if not cost.is_empty() else "máximo"]
				if String(b.get("why", "")) != "":
					info += "\nPARADO: " + Eco.WHY[b["why"]]
			elif b["type"] == "pozo_cubierto":
				info = "%s Beber o llenar el cubo\n%s dos veces: desmontar" % [InputHints.tag("F", "X"), InputHints.tag("U", "Cruceta")]
			elif b["type"] == "cofre":
				info = "%s Abrir cofre\n%s desmontar (vacío)" % [InputHints.tag("F", "X"), InputHints.tag("U", "Cruceta")]
			else:
				info = "%s Usar %s\n%s dos veces: desmontar" % [InputHints.tag("F", "X"), def["label"].to_lower(), InputHints.tag("U", "Cruceta")]
	var tool: String = Economy.tool_of(held()).get("tipo", "")
	if (near.is_empty() or near[0]["dist"] > 1.6) and tool == "pala" and world.eco.can_dig(dig_tile()) == "":
		info = "%s cavar (%s)" % [InputHints.tag("Clic / F", "X"), world.eco.soil_key(dig_tile())]
	if Economy.tool_of(held()).get("tipo", "") == "desplantador" and not near.is_empty() and near[0]["dist"] <= 1.6 and _trowelable(near[0]):
		info = "%s Usar el desplantador" % InputHints.tag("F", "X")
	var farm := world.animals.prompt(lp, held())
	if farm != "":
		info = farm
	var explore := world.explore_prompt(lp, held())
	if explore != "":
		info = explore
	var feast := world.caravans.prompt(Vector2(lp.px, lp.pz))
	if feast != "":
		info = feast
	var shop := world.villages.prompt(Vector2(lp.px, lp.pz))
	if shop != "":
		info = shop
	var camp := world.factions.near_camp(Vector2(lp.px, lp.pz))
	if camp != "":
		info = "%s Tratar con %s" % [InputHints.tag("F", "X"), Factions.title(camp)]
	var door: Variant = world.building.door_near(lp.px, lp.pz, lp.facing)
	if door != null:
		info = "%s %s puerta" % [InputHints.tag("F", "X"), "cerrar" if world.building.get_block(door).get("o", false) else "abrir"]
	var bell := world.alarm.prompt(lp)
	if bell != "":
		info = bell
	var lighthouse := world.project.prompt(lp)
	if lighthouse != "":
		info = lighthouse if info == "" else "%s · %s" % [info, lighthouse]
	if held() == "martillo":
		var fix := world.defense.prompt(lp)
		if fix != "":
			info = "%s %s" % [InputHints.tag("Clic / F", "X"), fix]
	if info == "" and not lp.swimming and lp.water_in_reach() != Vector2.ZERO:
		info = "%s beber agua" % InputHints.tag("F", "X")
	if lp.swimming and explore == "":
		info = "Nadando: gasta aguante. Vuelve a la orilla para salir."
	var deep := world.layers.prompt(lp)
	if deep == "" or Economy.tool_of(held()).get("tipo", "") == "taladro" or held() == "carga_mineria":
		deep = world.mining.prompt(lp, dig_tile())
	if deep != "":
		info = deep
	var who := world.npcs.near(lp.px, lp.pz, 1.7)
	if who != null:
		info = "%s Hablar con %s" % [InputHints.tag("F", "X"), who.display_name]
	elif world.npcs.pet_near(lp.px, lp.pz) != null:
		info = "%s Llamar o dejar a la mascota" % InputHints.tag("F", "X")
	if world.air.craft_of(lp.peer_id) != -1:
		info = world.air.prompt(lp, held())
	var boss := world.bosses.prompt(lp, held())
	if boss != "":
		info = boss
	# con un panel abierto el texto de cercanía quedaría escrito encima
	hud.info_lbl.text = "" if ui.any_open() or hud.pause_box.visible else info
