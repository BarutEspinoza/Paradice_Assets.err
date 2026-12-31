# © 2026 Byleem Codex.
class_name Proscritos
extends RefCounted
## Quién está marcado en la gaceta (lo lleva el anfitrión, dentro de world.villages). Asaltar a un inocente
## baja la reputación con todos y marca 1 o 2 estaciones: sube precios, cierra contratos y trae cazarrecompensas.
## Asaltar a un proscrito no castiga y paga recompensa. La marca caduca sola.

var world: World
var wanted: Dictionary = {}     # nombre -> {until: día en que deja de estarlo, hunt: game_time de la próxima partida}

static func cfg(key: String) -> float:
	return float(VillagePlan.data["proscritos"][key])

func is_wanted(pname: String) -> bool:
	return until(pname) > 0

## Último día marcado + 1, o 0 si no lo está.
func until(pname: String) -> int:
	var w: Dictionary = wanted.get(pname, {})
	return int(w["until"]) if not w.is_empty() and world.clock.day() < int(w["until"]) else 0

## Recargo al comprar en un pueblo.
func surcharge(pname: String) -> float:
	return cfg("recargo") if is_wanted(pname) else 1.0

## Asalto a un inocente. `vid` = pueblo que lo cuenta (o Vector3i.MAX).
func crime(pname: String, vid: Vector3i, place: String, seasons: int = 0) -> void:
	var v := world.villages
	Reputation.add(v.rep, pname, Reputation.ALL, int(cfg("rep")))
	if seasons <= 0:
		seasons = randi_range(int(cfg("estaciones_min")), int(cfg("estaciones_max")))
	var d := world.clock.day() + seasons * maxi(world.sky.season_days, 1)
	wanted[pname] = {"until": maxi(d, until(pname)), "hunt": world.game_time + cfg("primer_cazador_s")}
	if vid != Vector3i.MAX and not v.state_of(vid).is_empty():
		v.add_fact("proscrito", vid, "%s asaltó %s." % [pname, place])
	world._bc("cl_msg", ["La gaceta marca a %s como proscrito." % pname])

## Asalto a un proscrito: fama, sin castigo. Las monedas van con el botín.
func reward(pname: String, vid: Vector3i, place: String) -> void:
	if vid != Vector3i.MAX and not world.villages.state_of(vid).is_empty():
		world.villages.add_reputation(pname, vid, int(cfg("fama")))
		world.villages.add_fact("recompensa", vid, "%s dio su merecido a %s." % [pname, place])

## Líneas de «Se busca» para la gaceta.
func lines() -> Array:
	var res: Array = []
	for pname in wanted:
		if is_wanted(pname):
			res.append({"kind": "proscrito", "t": "Se busca: %s, proscrito hasta el día %d." % [pname, wanted[pname]["until"]]})
	return res

## Cazarrecompensas: van a por los proscritos conectados.
func tick() -> void:
	for pname in wanted.keys():
		if not is_wanted(pname):
			wanted.erase(pname)
			world._bc("cl_msg", ["%s ya no está proscrito." % pname])
			continue
		if world.difficulty == "tranquila" or world.game_time < float(wanted[pname]["hunt"]):
			continue
		var peer := world.villages._peer_of(pname)
		var pos: Variant = world._player_pos(peer)
		if pos == null:
			continue
		wanted[pname]["hunt"] = world.game_time + cfg("cazadores_s")
		hunt(peer, pos)

func hunt(peer: int, pos: Vector2) -> Array:
	var res: Array = []
	var start := randf() * TAU
	for i in 16:
		var at: Vector2 = pos + Vector2.from_angle(start + i * TAU / 16.0) * cfg("cazadores_m")
		if NpcPath.coste(world, Vector2i(floori(at.x), floori(at.y))) <= 0.0:
			continue
		var e := world.enemies.spawn("bandido", at)
		e.set_meta("cazarrecompensas", true)
		res.append(e)
		if res.size() >= int(cfg("cazadores_n")):
			break
	if not res.is_empty():
		world._to(peer, "cl_msg", ["Unos cazarrecompensas van a por ti."])
	return res
