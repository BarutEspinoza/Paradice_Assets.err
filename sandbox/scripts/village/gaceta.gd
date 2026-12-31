# © 2026 Byleem Codex.
class_name Gazette
extends RefCounted
## Una edición por estación y pueblo. Solo cuenta lo que hay: hechos anotados en la estación anterior, lo que
## escasea ahora con su precio, y los encargos abiertos con su plazo. Cada noticia de hecho lleva su id.

const MAX_FACTS := 8

static func index(day: int, season_days: int) -> int:
	return floori(float(day - 1) / maxi(season_days, 1))

static func edition(st: Dictionary, facts: Array, day: int, season_days: int, season: int, winter: bool, resource: String) -> Dictionary:
	var idx := index(day, season_days)
	var lines: Array = []
	var news: Array = facts.filter(func(f): return f["village"] == st["id"] and int(f["issue"]) == idx - 1)
	for f in news.slice(maxi(news.size() - MAX_FACTS, 0)):
		lines.append({"kind": "hecho", "fact": f["id"], "t": "Día %d. %s" % [f["day"], f["text"]]})
	if lines.is_empty():
		lines.append({"kind": "calma", "t": "Sin noticias de la estación pasada."})
	for item in Trade.full_stock(st["kind"]):
		if Trade.scarce(st, item) and lines.size() < MAX_FACTS + 4:
			lines.append({"kind": "escasez", "item": item, "t": "Escasea %s: quedan %d, a %d monedas." % [
				Economy.name_of(item).to_lower(), int(st["stock"].get(item, 0)), Trade.buy_price(st, item, winter, resource, 0)]})
	if winter:
		lines.append({"kind": "precio", "t": "Es invierno: la comida está más cara."})
	for q in st["quests"]:
		lines.append({"kind": "encargo", "quest": q["id"], "t": "%s. Paga %d monedas, hasta el día %d." % [Quests.text(q), q["reward"], q["until"]]})
	return {"issue": idx, "season": Weather.season_name(season), "day": day, "lines": lines}
