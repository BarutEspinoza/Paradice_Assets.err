# © 2026 Byleem Codex.
class_name FactionRivals
extends RefCounted
## Rivales con nombre: quien derriba a alguien y sale vivo gana apodo, marca y una respuesta a la táctica vista.
## Vuelve como mucho una vez cada varios días; si se le perdona (se rinde), hay tregua.

var list: Array = []       # {faction, name, apodo, player, tactic, kind, last_day, truce}

func clear() -> void:
	list = []

static func title(r: Dictionary) -> String:
	return "%s «%s»" % [r["name"], r["apodo"]]

func born(cfg: Dictionary, faction: String, player: String, tactic: String, day: int) -> Dictionary:
	var t := tactic if cfg["apodos"].has(tactic) else "manos"
	var names: Array = cfg["nombres"]
	var r := {"faction": faction, "name": names[posmod(hash([faction, player, day, list.size()]), names.size())],
		"apodo": cfg["apodos"][t], "player": player, "tactic": t, "kind": cfg["respuesta"][t], "last_day": day, "truce": false}
	list.append(r)
	if list.size() > int(cfg["max"]):
		list.pop_front()
	return r

## El rival de esa facción que puede volver hoy contra ese jugador, o {}.
func ready(cfg: Dictionary, faction: String, player: String, day: int) -> Dictionary:
	for r in list:
		if r["faction"] == faction and r["player"] == player and not r["truce"] and day - int(r["last_day"]) >= int(cfg["vuelve_dias"]):
			return r
	return {}
