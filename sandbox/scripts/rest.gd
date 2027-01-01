# © 2026 Byleem Codex.
class_name RestNet
extends Node
## Cama, sueño y saco al morir (hijo de World, autoridad del servidor).
## La cama dentro de un hogar fija dónde se reaparece. Se duerme de 20:00 a 04:00 sin enemigos a menos de 15 m,
## y la noche se salta cuando todos los conectados están en cama. Al morir se conserva lo puesto y la barra
## rápida; el resto queda en un saco que no desaparece.

const SLEEP_FROM := 20.0
const SLEEP_TO := 4.0
const WAKE_H := 6.0
const SAFE_M := 15.0
const SLEEP_FOOD := 15.0
const SACK_REACH := 1.2
const SACK_DELAY := 2.0

var world: World
var beds: Dictionary = {}       # servidor: nombre -> Vector2i
var sacks: Dictionary = {}      # id -> {x, z, name, s: [casillas]}  (todos los equipos)
var my_bed: Variant = null      # copia local de la cama propia
var sleepers: Dictionary = {}   # servidor: peer -> {tile, at, hp}
var _next := 1
var _nodes: Dictionary = {}
var _age: Dictionary = {}
var _acc := 0.0

func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func _player(id: int) -> Player:
	return world.players_root.get_node_or_null(str(id)) as Player if world.players_root != null else null

func clear() -> void:
	beds = {}
	sacks = {}
	my_bed = null
	sleepers = {}
	_age = {}
	_next = 1
	for n in _nodes.values():
		n.queue_free()
	_nodes = {}

func load_state(data: Dictionary) -> void:
	clear()
	beds = data.get("beds", {}).duplicate(true)
	sacks = data.get("sacks", {}).duplicate(true)
	for id in sacks:
		_next = maxi(_next, int(id) + 1)

## Al entrar: la cama propia y los sacos que haya.
func join(id: int) -> void:
	var name: String = world.names.get(id, "")
	if id != multiplayer.get_unique_id():
		cl_sacks.rpc_id(id, sacks)
	if beds.has(name):
		world._to_node(self, id, "cl_bed", [beds[name]])

# ------------------------------------------------------------------ reaparición
## Casilla libre junto a la cama propia, o null si no hay cama válida (quitada o ya sin hogar).
func bed_point() -> Variant:
	if my_bed == null or String(world.get_bld(my_bed).get("type", "")) != "cama":
		return null
	var room := world.building.room_at(my_bed)
	if room.is_empty():
		return null
	var best: Variant = null
	var best_d := INF
	for c in room:
		if c != my_bed and world.building.get_block(Vector3i(c.x, 0, c.y)).is_empty() and world.get_bld(c).is_empty():
			var d: float = Vector2(c - my_bed).length()
			if d < best_d:
				best_d = d
				best = Vector2(c.x + 0.5, c.y + 0.5)
	return best

@rpc("authority", "call_remote", "reliable")
func cl_bed(t: Vector2i) -> void:
	my_bed = t

# ------------------------------------------------------------------ dormir
@rpc("any_peer", "call_remote", "reliable")
func srv_use_bed(t: Vector2i) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := _player(id)
	if p == null or p.hp <= 0.0 or String(world.get_bld(t).get("type", "")) != "cama" or not world._in_range(id, t.x, t.y, 3.5):
		return
	var name: String = world.names.get(id, "")
	if world.building.room_at(t).is_empty():
		world._to(id, "cl_msg", ["La cama fija tu reaparición solo dentro de un hogar."])
	elif beds.get(name) != t:
		beds[name] = t
		world._to_node(self, id, "cl_bed", [t])
		world._to(id, "cl_msg", ["Cama tuya: aquí reaparecerás."])
	var h := world.hora
	if not (h >= SLEEP_FROM or h < SLEEP_TO):
		world._to(id, "cl_msg", ["Solo se puede dormir de 20:00 a 04:00."])
		return
	if world.enemies.near(Vector2(p.px, p.pz), SAFE_M):
		world._to(id, "cl_msg", ["No puedes dormir: hay enemigos cerca."])
		return
	sleepers[id] = {"tile": t, "at": Vector2(p.px, p.pz), "hp": p.hp}
	var total := world.players_root.get_child_count()
	if sleepers.size() < total:
		for pl in world.players_root.get_children():
			world._to(pl.peer_id, "cl_msg", ["%s está en cama (%d de %d)." % [name, sleepers.size(), total]])
	_try_skip()

func _try_skip() -> void:
	if sleepers.is_empty() or world.players_root == null:
		return
	for pl in world.players_root.get_children():
		if not sleepers.has(pl.peer_id):
			return
	world.game_time += fposmod(WAKE_H - world.hora, 24.0) * Clock.DAY_S / 24.0
	for id in sleepers:
		world.clock.send(id)
		world._to_node(self, id, "cl_woke", [])
	sleepers = {}

@rpc("authority", "call_remote", "reliable")
func cl_woke() -> void:
	var p := _player(multiplayer.get_unique_id())
	if p != null:
		p.food = maxf(0.0, p.food - SLEEP_FOOD)
	world.message.emit("Amanece. Has dormido hasta las 06:00.")

# ------------------------------------------------------------------ saco
## El cliente avisa de su muerte (solo le perjudica a él).
@rpc("any_peer", "call_remote", "reliable")
func srv_died(at: Vector2) -> void:
	if not world.guard.admit(false):
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := _player(id)
	if p == null:
		return
	if not at.is_finite():
		return
	world.guard.respawned(id)
	sleepers.erase(id)
	world.diving.stop(id)      # «Volver a mi cama» desde el fondo: sin esto se seguía sin aire en tierra
	var here := Vector2(p.px, p.pz)
	if at.distance_to(here) > 6.0:
		at = here
	var inv := Inv.norm(world.inv.get_or_add(id, {}))
	var lost: Array = []
	for i in range(Inv.HOTBAR, inv["s"].size()):
		if inv["s"][i] != null:
			lost.append(inv["s"][i])
			inv["s"][i] = null
	for k in inv["res"]:
		lost.append({"id": k, "n": int(inv["res"][k])})
	inv["res"] = {}
	if lost.is_empty():
		return
	sacks[_next] = {"x": at.x, "z": at.y, "name": world.names.get(id, ""), "s": lost}
	_age[_next] = 0.0
	_next += 1
	world.send_inv(id)
	_publish()
	world._to(id, "cl_msg", ["Tus cosas de la mochila quedan en un saco donde caíste."])

## Solo su dueño lo recoge, al pasar por encima; lo que no quepa se queda dentro.
func _collect() -> void:
	var changed := false
	for k in sacks.keys():
		var sack: Dictionary = sacks[k]
		if float(_age.get(k, SACK_DELAY)) < SACK_DELAY:
			continue
		for pl in world.players_root.get_children():
			var id: int = pl.peer_id
			if pl.hp <= 0.0 or world.names.get(id, "") != sack["name"] or Vector2(pl.px, pl.pz).distance_to(Vector2(sack["x"], sack["z"])) > SACK_REACH:
				continue
			var inv := Inv.norm(world.inv.get_or_add(id, {}))
			var rest: Array = []
			var took := false
			for sl in sack["s"]:
				var left := Inv.add(inv, sl["id"], int(sl["n"]), int(sl.get("d", -1)))
				took = took or left < int(sl["n"])
				if left > 0:
					var r: Dictionary = sl.duplicate()
					r["n"] = left
					rest.append(r)
			if not took:
				continue
			changed = true
			sack["s"] = rest
			world.send_inv(id)
			world._to(id, "cl_msg", ["Has recuperado tu saco." if rest.is_empty() else "No cabe todo: el resto sigue en el saco."])
			if rest.is_empty():
				sacks.erase(k)
	if changed:
		_publish()

func _publish() -> void:
	if world._has_remote():
		cl_sacks.rpc(sacks)

@rpc("authority", "call_remote", "reliable")
func cl_sacks(all: Dictionary) -> void:
	sacks = all

# ------------------------------------------------------------------ bucle
## Lo llama World en el servidor.
func tick(dt: float) -> void:
	for k in _age:
		_age[k] += dt
	for id in sleepers.keys():
		var p := _player(id)
		# se mide desde donde se acostó: la cama se usa a hasta 3,5 m y medir desde ella lo levantaba al instante
		if p == null or p.hp < float(sleepers[id]["hp"]) or Vector2(p.px, p.pz).distance_to(sleepers[id]["at"]) > 1.0:
			sleepers.erase(id)
	_acc += dt
	if _acc >= 0.2 and world.players_root != null:
		_acc = 0.0
		_collect()
		_try_skip()      # alguien que se desconecta no deja a los demás esperando

func _process(_delta: float) -> void:
	if world == null or not world.started or world.wg == null or DisplayServer.get_name() == "headless":
		return
	for k in _nodes.keys():
		if not sacks.has(k):
			_nodes[k].queue_free()
			_nodes.erase(k)
	for k in sacks:
		if not _nodes.has(k):
			_nodes[k] = world._new_actor("cnt_sack_grain", world)
		var s: Dictionary = sacks[k]
		var node: Node3D = _nodes[k]
		node.position = Vector3(s["x"] - world.origin_x, world.wg.ground_h(s["x"], s["z"]), s["z"] - world.origin_z)
		node.update(0.0, world.cam_yaw)
