# © 2026 Byleem Codex.
class_name Quests
extends RefCounted
## Encargos que salen del estado del pueblo y del mundo. Cada uno: {id, type, item, n, reward, rep, until, by, kills}.
## Si no hay motivo (nada escaso, ni lobos, ni daños) no se inventa ninguno.

static func cfg() -> Dictionary:
	return VillagePlan.data["encargos"]

static func text(q: Dictionary) -> String:
	match String(q["type"]):
		"entregar":
			return "Escasea %s: trae %d" % [Economy.name_of(q["item"]).to_lower(), q["n"]]
		"medicina":
			return "Hay enfermos: trae %d %s" % [q["n"], Economy.name_of(q["item"]).to_lower()]
		"reparar":
			return "La tormenta rompió tejados: trae %d %s" % [q["n"], Economy.name_of(q["item"]).to_lower()]
		"escolta":
			return "Escolta la caravana que va a %s" % q["dest"]
		"rescate":
			return "Rescata la carga de la caravana que iba a %s" % q["dest"]
	return "Los lobos rondan: caza %d (llevas %d)" % [q["n"], q.get("kills", 0)]

## La paga, en palabras: en los encargos de caravana es parte de la carga.
static func pay(q: Dictionary) -> String:
	return ("Paga en género (vale %d)" if q.has("caravan") else "Paga %d monedas") % q["reward"]

static func _has(list: Array, type: String) -> bool:
	return list.any(func(q): return q["type"] == type)

static func _make(st: Dictionary, type: String, item: String, n: int, reward: int, day: int) -> Dictionary:
	st["quest_seq"] = int(st.get("quest_seq", 0)) + 1
	return {"id": st["quest_seq"], "type": type, "item": item, "n": n, "reward": maxi(reward, 5),
		"rep": int(cfg()[type]["rep"]), "until": day + int(cfg()["plazo_dias"]), "by": "", "kills": 0}

static func _count(rng: RandomNumberGenerator, type: String) -> int:
	return rng.randi_range(int(cfg()[type]["n"][0]), int(cfg()[type]["n"][1]))

## Añade los que pida el estado. `world_state`: {day, season, wolves (bool), storm (bool)}.
static func refresh(st: Dictionary, ws: Dictionary, seed_value: int) -> void:
	var list: Array = st["quests"]
	var day: int = ws["day"]
	# la paga de traer cosas va por debajo de lo que cuestan en el propio puesto: comprarlas allí no da beneficio
	var res: String = ws.get("resource", "")
	var worth := func(item: String, n: int, type: String) -> int:
		return floori(n * Trade.base_price(item) * Trade.kingdom_mult(res, int(st["kingdom"]), item) * float(cfg()[type]["paga"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, st["id"], day, "encargos"])
	var max_open := int(cfg()["max_abiertos"])
	if list.size() < max_open and ws["wolves"] and not _has(list, "cazar"):
		var n := _count(rng, "cazar")
		list.append(_make(st, "cazar", "", n, n * int(cfg()["cazar"]["paga_cada"]), day))
	if list.size() < max_open and ws["storm"] and not _has(list, "reparar"):
		var item: String = cfg()["reparar"]["item"]
		var n := _count(rng, "reparar")
		list.append(_make(st, "reparar", item, n, worth.call(item, n, "reparar"), day))
	var full := Trade.full_stock(st["kind"])
	if list.size() < max_open and ws["season"] in [2, 3] and not _has(list, "medicina"):
		var item: String = cfg()["medicina"]["item"]
		if int(st["stock"].get(item, 0)) < int(full.get(item, 0)) or ws["season"] == 3:
			var n := _count(rng, "medicina")
			list.append(_make(st, "medicina", item, n, worth.call(item, n, "medicina"), day))
	# lo que más falta primero
	var short: Array = full.keys().filter(func(i): return int(st["stock"].get(i, 0)) < full[i] * float(cfg()["escasez"]) and Economy.max_dur(i) == 0)
	short.sort_custom(func(a, b): return float(st["stock"].get(a, 0)) / full[a] < float(st["stock"].get(b, 0)) / full[b])
	for item in short:
		if list.size() >= max_open:
			break
		if list.any(func(q): return q["item"] == item):
			continue
		var n := mini(_count(rng, "entregar"), int(full[item]))
		list.append(_make(st, "entregar", item, n, worth.call(item, n, "entregar"), day))

static func find(st: Dictionary, qid: int) -> Dictionary:
	for q in st["quests"]:
		if q["id"] == qid:
			return q
	return {}
