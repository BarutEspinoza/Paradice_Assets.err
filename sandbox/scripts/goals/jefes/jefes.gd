# © 2026 Byleem Codex.
extends Node
## Jefes (world.bosses, autoridad del anfitrión): guaridas, combates en 3 fases, brotes, arpón y piezas del faro.
## Los jefes se buscan, no persiguen. Números en data/jefes.json. Sin class_name: se usa con preload.
## Guardado (clave "bosses"): id -> {defeated, pending, by: [nombres], seen: [nombres]}.

## Servidor: un jefe ha caído (o se ha calmado). `players` = peers que lo lograron y siguen conectados.
signal defeated_boss(id: String, players: Array)

const Jefe := preload("res://scripts/goals/jefes/jefe.gd")
const Vista := preload("res://scripts/goals/jefes/vista.gd")
const IDS := ["bosque", "montana", "cuevas", "nieve", "pantano", "mar"]
const SEED_ITEM := "semilla_arbol"

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/jefes.json"))

var world: World
var states: Dictionary = {}       # id -> {defeated, pending, by, seen}
var live: Dictionary = {}         # id -> Jefe (el que está a la vista de alguien)
var frozen := false               # pruebas: los jefes no atacan ni se reinician
var _lairs: Dictionary = {}       # id -> [Vector2 mundo, plano]
var _wg: WorldGen = null
var _slow := 0.0
var _net_t := 0.0
var _dirty := false
var _sent := false
var _seq := 0
var _seen_seq := 0
var _arpon: Dictionary = {}       # peer -> reloj del último arponazo
var _clock := 0.0
var _vista: CanvasLayer

static func cfg(k: String) -> float:
	return float(data["ajustes"][k])

static func info(id: String) -> Dictionary:
	return data["jefes"][id]

func _ready() -> void:
	_vista = Vista.new()
	_vista.bosses = self
	add_child(_vista)

# ------------------------------------------------------------------ interfaz
func list() -> Array:
	return IDS.duplicate()

func defeated(id: String) -> bool:
	return bool(states.get(id, {}).get("defeated", false))

## Punto de la guarida en coordenadas de mundo (las de cuevas, en su plano).
func where(id: String) -> Vector2:
	return _lair(id)[0]

func plane(id: String) -> int:
	return _lair(id)[1]

# ------------------------------------------------------------------ guardado
func load_state(d: Dictionary) -> void:
	clear()
	states = d.duplicate(true)
	_lairs.clear()

func save_data() -> Dictionary:
	return states.duplicate(true)

## Al cambiar o reiniciar el mundo: solo lo que no se guarda.
func clear() -> void:
	for id in live:
		live[id].queue_free()
	live.clear()
	_arpon.clear()
	_seen_seq = 0
	_sent = false
	_wg = null

func state_of(id: String) -> Dictionary:
	if not states.has(id):
		states[id] = {"defeated": false, "pending": false, "by": [], "seen": []}
	return states[id]

# ------------------------------------------------------------------ guaridas
func _lair(id: String) -> Array:
	var wg := world.wg
	if wg != _wg:
		_wg = wg
		_lairs.clear()
	if not _lairs.has(id):
		_lairs[id] = _find(id)
	return _lairs[id]

## v3: las guaridas que ya reserva la geografía del mundo (macro.gd). Antiguos: el primer sitio que encaje.
func _find(id: String) -> Array:
	var wg := world.wg
	if wg is WorldGen3:
		for s in wg.macro.fixed:
			if s["kind"] == WorldMacro.K_LAIR and s.get("boss", "") == info(id)["guarida"]:
				# el mar profundo se pelea en la superficie, sobre su fosa; la cueva, en su plano
				var p: int = 0 if int(s["plane"]) >= 5 else int(s["plane"])
				var at: Vector2 = s["pos"]
				var q: Array = wg.to_plane(at.x, at.y, p)
				return [Vector2(floorf(q[0]) + 0.5, floorf(q[1]) + 0.5), p]
	var want: int = {"bosque": WorldGen.R_FOREST, "montana": WorldGen.R_MOUNTAIN, "cuevas": WorldGen.R_MOUNTAIN,
		"nieve": WorldGen.R_SNOW, "pantano": WorldGen.R_SWAMP, "mar": WorldGen.R_SEA}[id]
	var base := IDS.find(id) * TAU / IDS.size()
	var spare := Vector2(0.5, 0.5) + Vector2.from_angle(base) * 200.0
	var found_spare := false
	for i in 4000:
		var r := 150.0 + 12.0 * i
		if r > wg.radius - 40.0:
			break
		var at := Vector2(0.5, 0.5) + Vector2.from_angle(base + i * 2.39996) * r
		at = at.floor() + Vector2(0.5, 0.5)
		if not _fits(id, at):
			continue
		if not found_spare:
			spare = at
			found_spare = true
		if wg.gen < 2 or wg.region_at(floori(at.x), floori(at.y)) == want:
			return [at, 0]
	return [spare, 0]

func _fits(id: String, at: Vector2) -> bool:
	for d in [Vector2.ZERO, Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5)]:
		var q: Vector2 = at + d
		if info(id).get("agua", false) != world.wg.tile_is_water(q.x, q.y) or world.wg.ground_h(q.x, q.y) >= 1000.0:
			return false
	return true

## Distancia en superficie (sirve entre planos).
func surface_dist(a: Vector2, b: Vector2) -> float:
	var p := world.wg.to_plane(a.x, a.y, 0)
	var q := world.wg.to_plane(b.x, b.y, 0)
	return Vector2(p[0] - q[0], p[1] - q[1]).length()

# ------------------------------------------------------------------ servidor
func _players() -> Array:
	var res: Array = []
	if world.players_root == null:
		return res
	for p in world.players_root.get_children():
		if p.hp > 0.0 and not world.air.aloft(p.peer_id):
			res.append(p)
	return res

func pname(peer: int) -> String:
	return String(world.names.get(peer, "?"))

func tick(dt: float) -> void:
	if not world.started:
		return
	_clock += dt
	_slow -= dt
	var players := _players()
	if _slow <= 0.0:
		_slow = 1.0
		for id in IDS:
			_watch(id, players)
	for id in live.keys():
		var b = live[id]
		if not frozen:
			b.step(dt, players)
		if b.state == "muerto" and b.t >= cfg("muerte_s"):
			_drop_node(id)
			_dirty = true
	_net_t += dt
	if _dirty or _net_t >= 1.0 / cfg("red_hz"):
		_send()

## Una vez por segundo: señal en el mapa, aparición a la vista y pieza pendiente.
func _watch(id: String, players: Array) -> void:
	var at := where(id)
	var near := false
	var st := state_of(id)
	for p in players:
		var here := Vector2(p.px, p.pz)
		var who := pname(p.peer_id)
		if not st["defeated"] and not who in st["seen"] and surface_dist(here, at) <= cfg("senal_m"):
			st["seen"].append(who)
			_signal_map(id, p)
			_share()
		if here.distance_to(at) <= cfg("ver_m"):
			near = true
	var stays: bool = not st["defeated"] or id == "bosque"      # el espíritu calmado se queda en su claro
	if near and stays and not live.has(id):
		_make(id)
		if st["defeated"]:
			live[id].set_state("calma")
		_dirty = true
	elif not near and live.has(id):
		_drop_node(id)
		_dirty = true
	if st["pending"]:
		_deliver(id, players)

func _signal_map(id: String, p: Player) -> void:
	var at := where(id)
	var s := world.wg.to_plane(at.x, at.y, 0)
	var here := world.wg.to_plane(p.px, p.pz, 0)
	var d := Vector2(s[0] - here[0], s[1] - here[1])
	var dirs := ["este", "sureste", "sur", "suroeste", "oeste", "noroeste", "norte", "noreste"]
	var text := "Algo grande habita cerca: %s, a %d m al %s. Marcado en el mapa." % [info(id)["nombre"], int(d.length()),
		dirs[posmod(roundi(d.angle() / (PI / 4.0)), 8)]]
	if plane(id) != 0:
		text += " Está bajo tierra (%s)." % Mapa.LAYERS[plane(id)]
	world._to_node(self, p.peer_id, "cl_lair", [plane(id), float(s[0]), float(s[1]), text])

@rpc("authority", "call_remote", "reliable")
func cl_lair(p: int, x: float, z: float, text: String) -> void:
	world.mapa.mark(p, x, z, 3)
	if p != 0:
		world.mapa.mark(0, x, z, 3)
	world.message.emit(text)

func _make(id: String) -> Node3D:
	var b = Jefe.new()
	b.setup(self, id)
	live[id] = b
	world.add_child(b)
	if multiplayer.is_server():
		b.add_to_group(CombatNet.TARGETS)
		b.wake_up()
	return b

func _drop_node(id: String) -> void:
	var b = live[id]
	b.remove_from_group(CombatNet.TARGETS)
	b.queue_free()
	live.erase(id)

## El jefe `b` ha caído o se ha calmado.
func fall(b: Node3D, calmed: bool) -> void:
	var st := state_of(b.id)
	if st["defeated"]:
		return
	st["defeated"] = true      # antes de dar nada: la pieza sale una sola vez
	st["pending"] = true
	st["by"] = b.fighters.keys()
	b.remove_from_group(CombatNet.TARGETS)
	b.shapes.clear()
	b.set_state("calma" if b.id == "bosque" else "muerto")
	var name: String = info(b.id)["nombre"]
	for p in world.players_root.get_children():
		world._to(p.peer_id, "cl_msg", [("%s se ha calmado." if calmed else "%s ha caído.") % name])
	var peers: Array = []
	for p in world.players_root.get_children():
		if pname(p.peer_id) in st["by"]:
			peers.append(p.peer_id)
	_deliver(b.id, _players())
	_share()
	_dirty = true
	defeated_boss.emit(b.id, peers)

## La pieza va al inventario de quien luchó; si nadie puede cogerla, espera en la guarida.
func _deliver(id: String, players: Array) -> void:
	var st := state_of(id)
	if not st["pending"]:
		return
	var item: String = info(id)["pieza"]
	var at := where(id)
	var best: Player = null
	for p in players:
		if Vector2(p.px, p.pz).distance_to(at) > cfg("arena_m") + 6.0 or Inv.room(world.inv.get(p.peer_id, {}), item) < 1:
			continue
		if best == null or pname(p.peer_id) in st["by"]:
			best = p
	if best == null:
		return
	st["pending"] = false
	world.give(best.peer_id, item, 1)
	world._to_node(self, best.peer_id, "cl_pieza", [])
	_share()

## Quien recibe la pieza lo oye.
@rpc("authority", "call_remote", "reliable")
func cl_pieza() -> void:
	Sfx.n().play("pieza_faro")

# ------------------------------------------------------------------ brotes y arpón
## F, clic o ataque del jugador de este equipo. true = atendido.
func act(p: Player, item: String, only_attack: bool = false) -> bool:
	if not only_attack:
		var i := _brote_near(p)
		if i >= 0:
			if Inv.count(world.my_inv, SEED_ITEM) < 1:
				world.message.emit("Necesitas semillas de árbol para el brote.")
			else:
				ask("srv_plant", [i])
			return true
	if _can_harpoon(p, item):
		ask("srv_harpoon")
		return true
	return false

func prompt(p: Player, item: String) -> String:
	if _brote_near(p) >= 0:
		return "%s Plantar el brote (semilla de árbol)" % InputHints.tag("F", "X")
	if _can_harpoon(p, item):
		return "%s Arponear" % InputHints.tag("Clic / F", "X")
	return ""

func _brote_near(p: Player) -> int:
	var b = live.get("bosque")
	if b == null or not b.state in Jefe.FIGHTING:
		return -1
	var spots: Array = b.brotes()
	for i in spots.size():
		if not b.planted & (1 << i) and Vector2(p.px, p.pz).distance_to(spots[i]) <= cfg("brote_m"):
			return i
	return -1

func _can_harpoon(p: Player, item: String) -> bool:
	var b = live.get("mar")
	return b != null and b.state in Jefe.FIGHTING and p.ride.get("type", "") == "boat" \
		and Vector2(p.px, p.pz).distance_to(b.combat_pos()) <= cfg("arpon_m") + b.combat_radius() \
		and (Combat.is_bow(item) or Combat.melee(item)["arma"])

func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func _asker() -> Player:
	if not multiplayer.is_server():
		return null
	var p := world.players_root.get_node_or_null(str(world._sender())) as Player
	return p if p != null and p.hp > 0.0 else null

@rpc("any_peer", "call_remote", "reliable")
func srv_plant(i: int) -> void:
	if not world.guard.admit():
		return
	var p := _asker()
	var b = live.get("bosque")
	if p == null or b == null or not b.state in Jefe.FIGHTING or i < 0 or i >= int(info("bosque")["brotes"]) or b.planted & (1 << i):
		return
	if Vector2(p.px, p.pz).distance_to(b.brotes()[i]) > cfg("brote_m") + 0.6:
		return
	if b.state == "cambio":
		world._to(p.peer_id, "cl_msg", ["El espíritu ruge: espera un momento."])
		return
	if not world.has_items(world.inv.get(p.peer_id, {}), {SEED_ITEM: 1}):
		world._to(p.peer_id, "cl_msg", ["Necesitas semillas de árbol."])
		return
	world.take(p.peer_id, {SEED_ITEM: 1})
	b.plant(i, p.peer_id)

## Desde un barco no se puede golpear como a pie: el anfitrión aplica el arma de la mano.
@rpc("any_peer", "call_remote", "reliable")
func srv_harpoon() -> void:
	if not world.guard.admit():
		return
	var p := _asker()
	var b = live.get("mar")
	if p == null or b == null or not b.state in Jefe.FIGHTING or world.boats.boat_of(p.peer_id) == 0:
		return
	var id := p.peer_id
	if _clock - float(_arpon.get(id, -10.0)) < cfg("arpon_cada_s"):
		return
	var from := Vector2(p.px, p.pz)
	if from.distance_to(b.combat_pos()) > cfg("arpon_m") + b.combat_radius() + 0.6:
		return
	var inv := Inv.norm(world.inv.get_or_add(id, {}))
	var held := Inv.selected(inv)
	var slot := int(inv["sel"])
	var dmg := 0.0
	if Combat.is_bow(held):
		var ammo: String = Combat.data["arco"]["municion"]
		if Inv.count(inv, ammo) < 1:
			world._to(id, "cl_msg", ["No te quedan flechas."])
			return
		Inv.remove(inv, {ammo: 1})
		world.send_inv(id)
		dmg = float(Economy.tool_of(held)["dano"])
	else:
		var w := Combat.melee(held)
		if not w["arma"]:
			return
		dmg = float(w["dano"])
	_arpon[id] = _clock
	world.combat.show_arrow(from, b.combat_pos())
	b.take_hit(dmg, id, from)
	world.eco.wear(id, slot)

## ¿Hay un combate a menos de `r` metros? (para la cama y el viaje)
func near(pos: Vector2, r: float) -> bool:
	for id in live:
		if live[id].state in Jefe.FIGHTING and live[id].combat_pos().distance_to(pos) < r + cfg("despierta_m"):
			return true
	return false

func dirty() -> void:
	_dirty = true

# ------------------------------------------------------------------ red
func join(peer: int) -> void:
	if peer != multiplayer.get_unique_id():
		cl_all.rpc_id(peer, states)

func _share() -> void:
	if world._has_remote():
		cl_all.rpc(states)

@rpc("authority", "call_remote", "reliable")
func cl_all(all: Dictionary) -> void:
	states = all.duplicate(true)

func _send() -> void:
	_net_t = 0.0
	var changed := _dirty
	_dirty = false
	if not world._has_remote() or (live.is_empty() and not _sent):
		return
	_sent = not live.is_empty()
	var rows: Array = []
	for id in live:
		rows.append(live[id].row())
	_seq += 1
	if changed:
		cl_state.rpc(_seq, rows)
	else:
		cl_move.rpc(_seq, rows)

@rpc("authority", "call_remote", "reliable")
func cl_state(seq: int, rows: Array) -> void:
	_apply(seq, rows)

@rpc("authority", "call_remote", "unreliable_ordered")
func cl_move(seq: int, rows: Array) -> void:
	_apply(seq, rows)

func _apply(seq: int, rows: Array) -> void:
	if not world.started or seq <= _seen_seq:
		return
	_seen_seq = seq
	var seen := {}
	for r in rows:
		var id: String = r[0]
		seen[id] = true
		if not live.has(id):
			_make(id)
		live[id].apply(r)
	for id in live.keys():
		if not seen.has(id):
			_drop_node(id)
