# © 2026 Byleem Codex.
class_name CombatNet
extends Node
## Combate en red (hijo de World, autoridad del servidor). El cliente solo dice qué hace (rodar, golpear,
## tensar, soltar); el daño, el escudo, la armadura, las flechas y la ventana de rodar los decide el servidor
## con su copia del inventario.
##
## Objetivos: cualquier nodo bajo World, en el grupo TARGETS, con
##   combat_pos() -> Vector2 · combat_radius() -> float · take_hit(dano: float, atacante: int, desde: Vector2)

const TARGETS := "combat_target"
## Margen de reloj entre cliente y servidor al validar el tensado.
const LAG := 0.1

signal arrow_fired(from: Vector2, to: Vector2)   # para dibujar la flecha (en todos los equipos)
signal fx(kind: String, pos: Vector2)           # "bloqueo" | "guardia_rota" | "armadura" (en todos los equipos)

var world: World
var _f: Dictionary = {}   # servidor: peer -> {st, rest, roll_until, roll_ready, broken_until, swing_ready, draw_at}

func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _player(id: int) -> Player:
	return world.players_root.get_node_or_null(str(id)) as Player if world.players_root != null else null

## Estado de combate que lleva el servidor de cada jugador.
func fighter(id: int) -> Dictionary:
	if not _f.has(id):
		_f[id] = {"st": Player.STAMINA_MAX, "rest": 0.0, "roll_until": 0.0, "roll_ready": 0.0,
			"broken_until": 0.0, "swing_ready": 0.0, "draw_at": -1.0}
	return _f[id]

## Aguante que vale: el menor entre lo que lleva la cuenta el servidor y lo que dice el cliente
## (así correr o saltar cuentan, y un cliente no puede inflarlo).
func stamina_of(id: int) -> float:
	var p := _player(id)
	return minf(float(fighter(id)["st"]), p.stamina if p != null else Player.STAMINA_MAX)

func tick(dt: float) -> void:
	for id in _f:
		var f: Dictionary = _f[id]
		f["rest"] += dt
		if f["rest"] >= Player.REGEN_DELAY:
			f["st"] = minf(Player.STAMINA_MAX, f["st"] + Player.REGEN_RATE * dt)

func _spend(f: Dictionary, cost: float) -> void:
	f["st"] = maxf(0.0, f["st"] - cost)
	f["rest"] = 0.0

## El que pide: jugador vivo y sin la guardia rota. Devuelve 0 si no puede actuar.
func _actor() -> int:
	if not multiplayer.is_server():
		return 0
	var id := world._sender()
	var p := _player(id)
	if p == null or p.hp <= 0.0 or _now() < float(fighter(id)["broken_until"]):
		return 0
	return id

@rpc("any_peer", "call_remote", "reliable")
func srv_roll() -> void:
	if not world.guard.admit():
		return
	var id := _actor()
	if id == 0:
		return
	var f := fighter(id)
	var c: Dictionary = Combat.data["rodar"]
	if _now() < float(f["roll_ready"]) or float(f["st"]) <= 0.0:
		return
	_spend(f, float(c["aguante"]))
	f["roll_until"] = _now() + float(c["invulnerable_s"])
	f["roll_ready"] = _now() + float(c["cadencia_s"])

# ------------------------------------------------------------------ golpes del jugador
func _targets() -> Array:
	return get_tree().get_nodes_in_group(TARGETS).filter(func(n):
		return world.is_ancestor_of(n) and (not n.has_method("targetable") or n.targetable()))

@rpc("any_peer", "call_remote", "reliable")
func srv_swing(yaw: float, heavy: bool) -> void:
	if not world.guard.admit():
		return
	var id := _actor()
	if id == 0 or not is_finite(yaw):
		return
	var f := fighter(id)
	var c: Dictionary = Combat.data["golpe"]
	if _now() < float(f["swing_ready"]):
		return
	f["swing_ready"] = _now() + float(c["cadencia_s"])
	if heavy:
		if float(f["st"]) <= 0.0:
			return
		_spend(f, float(c["aguante_fuerte"]))
	var inv := Inv.norm(world.inv.get_or_add(id, {}))
	var held := Inv.selected(inv)
	if Combat.is_bow(held):
		held = ""
	var w := Combat.melee(held)
	var p := _player(id)
	var from := Vector2(p.px, p.pz)
	var best: Node = null
	var best_d := INF
	for t in _targets():
		if not world.enemies.line_clear(from, t.combat_pos()):
			continue
		var to: Vector2 = t.combat_pos()
		var d := from.distance_to(to) - float(t.combat_radius())
		if d <= float(w["alcance"]) and d < best_d and Combat.in_arc(from, yaw, to, float(c["medio_arco_grados"])):
			best = t
			best_d = d
	if best == null:
		return
	best.take_hit(float(w["dano"]) * (float(c["multiplicador_fuerte"]) if heavy else 1.0), id, from)
	if w["arma"]:
		world.eco.wear(id, int(inv["sel"]))

@rpc("any_peer", "call_remote", "reliable")
func srv_draw() -> void:
	if not world.guard.admit():
		return
	var id := _actor()
	if id != 0:
		fighter(id)["draw_at"] = _now()

@rpc("any_peer", "call_remote", "reliable")
func srv_shoot(yaw: float) -> void:
	if not world.guard.admit():
		return
	var id := _actor()
	if id == 0 or not is_finite(yaw):
		return
	var f := fighter(id)
	var a: Dictionary = Combat.data["arco"]
	var drawn := float(f["draw_at"])
	f["draw_at"] = -1.0
	if drawn < 0.0 or _now() - drawn < float(a["tensar_s"]) - LAG:
		return
	var inv := Inv.norm(world.inv.get_or_add(id, {}))
	var held := Inv.selected(inv)
	if not Combat.is_bow(held):
		return
	var ammo: String = a["municion"]
	if Inv.count(inv, ammo) < 1:
		world._to(id, "cl_msg", ["No te quedan flechas."])
		return
	var slot := int(inv["sel"])
	Inv.remove(inv, {ammo: 1})
	var p := _player(id)
	var from := Vector2(p.px, p.pz)
	var best: Node = null
	var best_d := INF
	for t in _targets():
		if not world.enemies.line_clear(from, t.combat_pos()):
			continue
		var d := Combat.arrow_distance(from, yaw, t.combat_pos())
		if d >= 0.0 and d < best_d:
			best = t
			best_d = d
	var end := from + Vector2(sin(yaw), cos(yaw)) * (best_d if best != null else float(a["alcance"]))
	cl_arrow.rpc(from, end)
	cl_arrow(from, end)
	if best != null:
		best.take_hit(float(Economy.tool_of(held)["dano"]), id, from)
	world.send_inv(id)
	world.eco.wear(id, slot)

## Servidor: dibuja en todos los equipos una flecha que no es de un jugador.
func show_arrow(from: Vector2, to: Vector2) -> void:
	cl_arrow.rpc(from, to)
	cl_arrow(from, to)

@rpc("authority", "call_remote", "reliable")
func cl_arrow(from: Vector2, to: Vector2) -> void:
	arrow_fired.emit(from, to)

# ------------------------------------------------------------------ golpes recibidos
## Servidor: golpe de un enemigo (o de lo que sea) al jugador `id` desde `from`. Devuelve la vida que quita.
func hit_player(id: int, base: float, from: Vector2) -> float:
	if not multiplayer.is_server() or base <= 0.0:
		return 0.0
	var p := _player(id)
	var f := fighter(id)
	if p == null or p.hp <= 0.0 or _now() < float(f["roll_until"]):
		return 0.0
	var inv := Inv.norm(world.inv.get_or_add(id, {}))
	var arm := Slots.armor_of(inv)
	var shield: String = arm[4]["id"] if arm[4] != null else ""
	var block := 0.0
	var eff := stamina_of(id)
	if p.anim in ["block", "block_walk"] and _now() >= float(f["broken_until"]) and eff > 0.0 \
			and Combat.in_arc(Vector2(p.px, p.pz), p.facing, from, float(Combat.data["bloqueo"]["medio_arco_grados"])):
		block = Combat.block_fraction(shield, Inv.selected(inv))
	var dmg := Combat.final_damage(base, block, Combat.armor_fraction(arm))
	var cost := 0.0
	var broken := false
	var worn: Array = [0, 1, 2, 3]
	if block > 0.0:
		cost = float(Combat.data["bloqueo"]["aguante_por_golpe"])
		f["st"] = eff
		_spend(f, cost)
		if f["st"] <= 0.0:
			broken = true
			f["broken_until"] = _now() + float(Combat.data["bloqueo"]["guardia_rota_s"])
		worn.append(4)
	var changed := false
	for i in worn:
		if arm[i] == null:
			continue
		changed = true
		var gone := Combat.wear_piece(arm, i)
		if gone != "":
			world._to(id, "cl_msg", ["Se ha roto: %s." % Economy.name_of(gone)])
	if changed:
		world.send_inv(id)
	var kind := "guardia_rota" if broken else ("bloqueo" if block > 0.0 else ("armadura" if Combat.armor_fraction(arm) > 0.0 else ""))
	if kind != "":
		cl_fx(kind, Vector2(p.px, p.pz))
		cl_fx.rpc(kind, Vector2(p.px, p.pz))
	world.guard.damage(id, dmg)
	if id == multiplayer.get_unique_id():
		cl_hit(dmg, from, cost, broken)
	else:
		cl_hit.rpc_id(id, dmg, from, cost, broken)
	return dmg

@rpc("authority", "call_remote", "reliable")
func cl_fx(kind: String, pos: Vector2) -> void:
	fx.emit(kind, pos)

@rpc("authority", "call_remote", "reliable")
func cl_hit(dmg: float, from: Vector2, block_cost: float, broken: bool) -> void:
	var p := _player(multiplayer.get_unique_id())
	if p != null:
		p.receive_hit(dmg, from, block_cost, broken)
