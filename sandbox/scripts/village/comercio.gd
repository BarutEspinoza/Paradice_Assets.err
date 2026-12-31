# © 2026 Byleem Codex.
class_name Trade
extends RefCounted
## Precios y existencias de un pueblo, y las dos operaciones de dinero. Todo son funciones puras sobre el estado
## del pueblo y el inventario; solo las llama el anfitrión. Una operación se hace entera o no se hace: se prueba en
## una copia del inventario y solo al final se escribe, así nunca hay monedas negativas ni objetos duplicados.

const COIN := "moneda"

static func cfg() -> Dictionary:
	return VillagePlan.data["comercio"]

static func base_price(item: String) -> int:
	return int(VillagePlan.data["precios"].get(item, 0))

static func is_food(item: String) -> bool:
	return item in cfg()["comida"]

## Existencias completas de un pueblo de esa clase.
static func full_stock(kind: String) -> Dictionary:
	var res := {}
	var col := 0 if kind == "aldea" else 1
	for item in VillagePlan.data["surtido"]:
		var n := int(VillagePlan.data["surtido"][item][col])
		if n > 0:
			res[item] = n
	return res

## Reposición (cada `repone_dias`): existencias llenas salvo lo que esta vez no ha llegado.
static func restock(st: Dictionary, seed_value: int, cycle: int) -> void:
	st["stock"] = full_stock(st["kind"])
	st["sold"] = {}
	st["cycle"] = cycle
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, st["id"], cycle])
	var items: Array = st["stock"].keys()
	for item in items:
		if rng.randf() < float(cfg()["falta_prob"]) / 3.0:
			st["stock"][item] = int(float(st["stock"][item]) * float(cfg()["falta_queda"]))

static func scarce(st: Dictionary, item: String) -> bool:
	var full := int(full_stock(st["kind"]).get(item, 0))
	return full > 0 and int(st["stock"].get(item, 0)) < full * float(cfg()["escasez_bajo"])

## Cada reino valora lo suyo de otra manera; lo que produce sale más barato.
static func kingdom_mult(resource: String, kingdom: int, item: String) -> float:
	if kingdom < 0:
		return 1.0
	if item in cfg()["recurso_barato"].get(resource, []):
		return float(cfg()["recurso_mult"])
	return 0.85 + posmod(hash([kingdom, item]), 31) / 100.0

## Precio de mercado de una unidad, sin reputación.
static func market(st: Dictionary, item: String, winter: bool, resource: String) -> float:
	var p := float(base_price(item))
	if winter and is_food(item):
		p *= float(cfg()["invierno_comida"])
	p *= kingdom_mult(resource, int(st["kingdom"]), item)
	if is_food(item):
		p *= float(st.get("sequia", 1.0))       # tras una sequía (world.caravans)
	if scarce(st, item):
		p *= float(cfg()["escasez_mult"])
	return p * maxf(float(cfg()["saturacion_minima"]), 1.0 - float(cfg()["saturacion_por_unidad"]) * int(st["sold"].get(item, 0)))

static func buy_price(st: Dictionary, item: String, winter: bool, resource: String, rep: int) -> int:
	var p := market(st, item, winter, resource)
	if rep >= int(cfg()["rep_precio"]):
		p *= 1.0 - float(cfg()["rep_descuento"])
	p *= float(st.get("recargo", 1.0))        # proscrito: le cobran más
	return maxi(2, roundi(p))

## La mitad de lo que se compra (algo más con buena reputación). `wear` = parte de durabilidad que le queda.
static func sell_price(st: Dictionary, item: String, winter: bool, resource: String, rep: int, wear: float = 1.0) -> int:
	if base_price(item) <= 0:
		return 0
	var p := float(maxi(2, roundi(market(st, item, winter, resource)))) * float(cfg()["venta"])
	if rep >= int(cfg()["rep_precio"]):
		p *= 1.0 + float(cfg()["rep_prima_venta"])
	return floori(p * wear + 0.0001)

## {"total"} y la operación hecha, o {"why"} sin haber tocado nada.
static func buy(st: Dictionary, inv: Dictionary, item: String, n: int, winter: bool, resource: String, rep: int) -> Dictionary:
	if n <= 0 or base_price(item) <= 0:
		return {"why": "Eso no se vende aquí."}
	if int(st["stock"].get(item, 0)) < n:
		return {"why": "No quedan tantas existencias."}
	var after := st.duplicate(true)
	var total := 0
	for i in n:
		total += buy_price(after, item, winter, resource, rep)
		after["stock"][item] = int(after["stock"][item]) - 1
		after["sold"][item] = maxi(int(after["sold"].get(item, 0)) - 1, 0)
	if Inv.count(inv, COIN) < total:
		return {"why": "No te llegan las monedas (%d)." % total}
	var copy := inv.duplicate(true)
	Inv.remove(copy, {COIN: total})
	if Inv.add(copy, item, n) > 0:
		return {"why": "No te cabe en la mochila."}
	Inv.auto_bag(copy)
	_write(inv, copy)
	st["stock"] = after["stock"]
	st["sold"] = after["sold"]
	return {"total": total}

static func sell(st: Dictionary, inv: Dictionary, item: String, n: int, winter: bool, resource: String, rep: int) -> Dictionary:
	if n <= 0 or item == COIN or base_price(item) <= 0:
		return {"why": "Aquí no compran eso."}
	var have := Inv.count(inv, item) - int(inv.get("bag", "") == item)     # la mochila puesta no se vende
	if have < n:
		return {"why": "No tienes tantos."}
	var copy := inv.duplicate(true)
	var after := st.duplicate(true)
	var total := 0
	if Economy.max_dur(item) > 0:
		# herramientas: de una en una, la más gastada primero y pagada según lo que le quede
		n = 1
		var worst := -1
		for i in copy["s"].size():
			var sl: Variant = copy["s"][i]
			if sl != null and sl["id"] == item and (worst < 0 or int(sl.get("d", 0)) < int(copy["s"][worst].get("d", 0))):
				worst = i
		if worst < 0:
			return {"why": "No tienes tantos."}
		var wear := clampf(float(copy["s"][worst].get("d", 0)) / Economy.max_dur(item), 0.0, 1.0)
		total = sell_price(after, item, winter, resource, rep, wear)
		copy["s"][worst] = null
		after["stock"][item] = int(after["stock"].get(item, 0)) + 1
		after["sold"][item] = int(after["sold"].get(item, 0)) + 1
	else:
		for i in n:
			total += sell_price(after, item, winter, resource, rep)
			after["stock"][item] = int(after["stock"].get(item, 0)) + 1
			after["sold"][item] = int(after["sold"].get(item, 0)) + 1
		Inv.remove(copy, {item: n})
	if total <= 0:
		return {"why": "No te dan nada por eso."}
	if Inv.add(copy, COIN, total) > 0:
		return {"why": "No te caben las monedas."}
	_write(inv, copy)
	st["stock"] = after["stock"]
	st["sold"] = after["sold"]
	return {"total": total, "n": n}

static func _write(inv: Dictionary, copy: Dictionary) -> void:
	for k in copy:
		inv[k] = copy[k]
