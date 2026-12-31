# © 2026 Byleem Codex.
class_name SquadMorale
extends RefCounted
## Moral del grupo, de 0 a 100: baja al ver caer a los suyos y verse superados; sube con el jugador cerca,
## la campana y el jefe en pie.

static func value(sq: Squads, s: Dictionary) -> float:
	var c: Dictionary = Squads.data["moral"]
	var total := maxi(int(s["total"]), 1)
	var standing: Array = s["standing"]
	var lost := clampf(1.0 - float(standing.size()) / total, 0.0, 1.0)
	var res := 100.0 - float(c["bajas"]) * lost
	var foes := int(s["foes_seen"])
	if foes > standing.size() * float(c["superados_x"]):
		res -= float(c["superados"])
	if s["had_leader"]:
		res += float(c["jefe"]) if s["leader_up"] else -float(c["sin_jefe"])
	if s["side"] == "aliados" and not standing.is_empty():
		var at: Vector2 = s["center"]
		for p in sq.players():
			if at.distance_to(Vector2(p.px, p.pz)) <= float(c["jugador_m"]):
				res += float(c["jugador"])
				break
		var alarm: Variant = sq.world.get("alarm")
		if alarm != null and alarm.active():
			res += float(c["campana"])
	return clampf(res, 0.0, 100.0)
