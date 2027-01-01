# © 2026 Byleem Codex.
class_name Fishing
extends Node
## Pesca (world.fishing, autoridad del anfitrión): se lanza la caña, se espera la picada y se tira a tiempo.
## Qué pez sale depende de la estación del lugar y de si el agua es dulce o de mar (data/peces.json).
## Todo da "pescado" (la receta de asar no cambia) y la especie queda anotada en el inventario ("peces").

const SEASONS := ["primavera", "verano", "otono", "invierno"]

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/peces.json"))

var world: World
var lines: Dictionary = {}       # servidor: peer -> {x, z, from, wait, bite}
var biting := false              # cliente local
var casting := false             # cliente local

func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func msg(id: int, t: String) -> void:
	world._to(id, "cl_msg", [t])

func clear() -> void:
	lines.clear()
	biting = false
	casting = false

## Especies que pican: las de la estación y las de todo el año. `sea`: agua de mar.
static func table(season: int, sea: bool, ice: bool) -> Array:
	var res: Array = []
	var s: String = SEASONS[season]
	for f in data["especies"]:
		var e: Dictionary = data["especies"][f]
		if e["mar"] != sea or (ice and not e.get("hielo", false)):
			continue
		if e["estaciones"].is_empty() or s in e["estaciones"]:
			res.append(f)
	return res

## Punto de agua (o hielo) delante del jugador, o null.
func water_ahead(p: Player) -> Variant:
	var fw := Vector2(sin(p.facing), cos(p.facing))
	for i in 9:
		var u := fw.rotated((i + 1) / 2 * 0.6 * (1 if i % 2 == 1 else -1))
		for d in [2.0, 1.4, 3.0]:
			var q: Vector2 = Vector2(p.px, p.pz) + u * d
			if world.wg.tile_is_water(q.x, q.y):
				return q
	return null

@rpc("any_peer", "call_remote", "reliable")
func srv_cast() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var p := Boats.player_of(world, id)
	var inv: Dictionary = world.inv.get(id, {})
	if p == null or p.hp <= 0.0 or lines.has(id) or Inv.selected(inv) != "cana_pescar" or world.diving.divers.has(id):
		return
	var at: Variant = water_ahead(p)
	if at == null:
		msg(id, "Aquí delante no hay agua.")
		return
	var wait := randf_range(float(data["espera_s"][0]), float(data["espera_s"][1]))
	if Inv.count(inv, "cebo") > 0:
		world.take(id, {"cebo": 1})
		wait *= float(data["cebo_mult"])
	lines[id] = {"x": at.x, "z": at.y, "from": Vector2(p.px, p.pz), "wait": wait, "bite": 0.0}
	_state(id, true, false)
	msg(id, "Has lanzado la caña.")

## Segunda pulsación: tirar.
@rpc("any_peer", "call_remote", "reliable")
func srv_pull() -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if not lines.has(id):
		return
	var l: Dictionary = lines[id]
	_end(id)
	if l["bite"] <= 0.0:
		msg(id, "Has recogido antes de tiempo.")
		return
	var sea := world.wg.sample2(floori(l["x"]), floori(l["z"])).y == WorldGen.W_SEA
	var list := table(world.sky.season_at(l["x"], l["z"]), sea, not sea and world.wg.frozen(l["x"], l["z"]))
	list = world.caravans.fish_table(list, sea)
	if list.is_empty():
		msg(id, "No pica nada aquí.")
		return
	var fish: String = list[randi() % list.size()]
	var e: Dictionary = data["especies"][fish]
	world.give(id, "pescado", int(e["porciones"]), true)
	var log: Dictionary = world.inv[id].get_or_add("peces", {})
	log[fish] = int(log.get(fish, 0)) + 1
	world.send_inv(id)
	msg(id, "Has pescado: %s (+%d pescado)." % [String(e["nombre"]).to_lower(), int(e["porciones"])])

func _end(id: int) -> void:
	lines.erase(id)
	_state(id, false, false)

func _state(id: int, cast: bool, bite: bool) -> void:
	world._to_node(self, id, "cl_line", [cast, bite])

@rpc("authority", "call_remote", "reliable")
func cl_line(cast: bool, bite: bool) -> void:
	casting = cast
	biting = bite
	if bite:
		world.message.emit("¡Pican! Tira ya.")

func tick(dt: float) -> void:
	for id in lines.keys():
		var l: Dictionary = lines[id]
		var p := Boats.player_of(world, id)
		if p == null or p.hp <= 0.0 or Vector2(p.px, p.pz).distance_to(l["from"]) > 1.5 or Inv.selected(world.inv.get(id, {})) != "cana_pescar":
			_end(id)
			continue
		if l["wait"] > 0.0:
			l["wait"] -= dt
			if l["wait"] <= 0.0:
				l["bite"] = float(data["picada_s"])
				_state(id, true, true)
		else:
			l["bite"] -= dt
			if l["bite"] <= 0.0:
				_end(id)
				msg(id, "Se ha escapado.")

func act(p: Player, item: String) -> bool:
	if item != "cana_pescar":
		return false
	if casting:
		ask("srv_pull")
		return true
	if water_ahead(p) == null or p.swimming:
		return false
	ask("srv_cast")
	return true

func prompt(p: Player, item: String) -> String:
	if item != "cana_pescar":
		return ""
	if casting:
		return "%s ¡Tira!" % InputHints.tag("Clic / F", "X") if biting else "Esperando a que piquen…"
	return "%s pescar" % InputHints.tag("Clic / F", "X") if not p.swimming and water_ahead(p) != null else ""
