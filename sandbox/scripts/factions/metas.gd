# © 2026 Byleem Codex.
class_name FactionGoals
extends RefCounted
## Metas diarias de una facción, resumidas (sin nodos). Todo sale de su tierra (finita, rebrota como la del jugador),
## del trueque o de la venta: cada entrada y salida queda apuntada en `got` y `spent`, así stock == got - spent.

static func gain(f: Dictionary, item: String, n: int) -> void:
	if n <= 0:
		return
	f["stock"][item] = int(f["stock"].get(item, 0)) + n
	f["got"][item] = int(f["got"].get(item, 0)) + n

## Saca hasta `n` unidades; devuelve cuántas había.
static func spend(f: Dictionary, item: String, n: int) -> int:
	var m := mini(maxi(n, 0), int(f["stock"].get(item, 0)))
	if m > 0:
		f["stock"][item] = int(f["stock"][item]) - m
		f["spent"][item] = int(f["spent"].get(item, 0)) + m
	return m

## Lo que más falta ahora.
static func choose(f: Dictionary, def: Dictionary, cfg: Dictionary) -> String:
	var food: String = def["comida"]
	if int(f["stock"].get(food, 0)) < int(f["people"]) * int(cfg["despensa_dias"]) and int(f["land"].get(food, 0)) > 0:
		return "comida"
	if int(f["level"]) < int(cfg["nivel_max"]) and int(f["stock"].get(def["obra"], 0)) >= int(cfg["coste_nivel"]) * (int(f["level"]) + 1):
		return "construir"
	for item in def["tierra"]:
		if item != food and int(f["stock"].get(item, 0)) > int(cfg["sobrante"]):
			return "vender"
	return "material"

static func _gather(f: Dictionary, item: String, n: int) -> void:
	var m := mini(n, int(f["land"].get(item, 0)))
	f["land"][item] = int(f["land"].get(item, 0)) - m
	gain(f, item, m)

## Un día entero. `sell` = func(item, n) -> monedas que paga un comprador (0 = nadie compra).
static func day(f: Dictionary, def: Dictionary, cfg: Dictionary, sell: Callable) -> void:
	for item in def["rebrote"]:       # naturaleza
		var full := int(def["tierra"][item])
		var add := mini(int(def["rebrote"][item]), full - int(f["land"].get(item, 0)))
		f["land"][item] = int(f["land"].get(item, 0)) + add
		f["grown"][item] = int(f["grown"].get(item, 0)) + add
	var work := int(f["people"]) * int(cfg["recoge_por_persona"])
	for i in int(cfg["turnos_dia"]):
		var goal := choose(f, def, cfg)
		f["goal"] = goal
		match goal:
			"comida":
				_gather(f, def["comida"], ceili(work / 2.0))
			"construir":
				spend(f, def["obra"], int(cfg["coste_nivel"]) * (int(f["level"]) + 1))
				f["level"] = int(f["level"]) + 1
			"vender":
				for item in def["tierra"]:
					if item != def["comida"] and int(f["stock"].get(item, 0)) > int(cfg["sobrante"]):
						var n := int(cfg["venta_de_golpe"])
						var coins := int(sell.call(item, n))
						if coins > 0:
							spend(f, item, n)
							gain(f, Trade.COIN, coins)
						else:
							_gather(f, def["obra"], ceili(work / 2.0))
						break
			_:
				# lo que menos tiene
				var best := ""
				for item in def["tierra"]:
					if item != def["comida"] and (best == "" or int(f["stock"].get(item, 0)) < int(f["stock"].get(best, 0))):
						best = item
				_gather(f, def["obra"] if int(f["level"]) < int(cfg["nivel_max"]) else best, ceili(work / 2.0))
	# comer y dormir
	var people := int(f["people"])
	var ate := spend(f, def["comida"], people)
	if ate < people:
		f["hunger"] = int(f["hunger"]) + 1
		if int(f["hunger"]) >= 4 and people > 2:
			f["people"] = people - 1
			f["hunger"] = 0
	else:
		f["hunger"] = 0
		f["fed"] = int(f.get("fed", 0)) + 1
		if int(f["fed"]) >= 8 and int(f["level"]) >= 2 and people < int(def["gente_max"]):
			f["people"] = people + 1
			f["fed"] = 0
