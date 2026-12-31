# © 2026 Byleem Codex.
class_name Inv
extends RefCounted
## Inventario por huecos sobre un Dictionary (viaja por red y se guarda tal cual). El servidor es la autoridad.
## Huecos 0..2 = barra rápida; 3..11 = base; a partir de 12, los de la mochila equipada.
## {"s": [null | {"id", "n", "d"?}], "bag": id, "sel": 0..2, "res": {id: n} (sin sitio), "known": {id: true},
##  "t": s jugados, "ms": {hito: s}, "help": bool}

const HOTBAR := 3

static func norm(inv: Dictionary) -> Dictionary:
	if not inv.has("s"):
		inv["s"] = []
		for k in [["bag", ""], ["sel", 0], ["res", {}], ["known", {}], ["t", 0.0], ["ms", {}], ["help", false]]:
			if not inv.has(k[0]):
				inv[k[0]] = k[1]
	var cap := capacity(inv)
	while inv["s"].size() < cap:
		inv["s"].append(null)
	return inv

static func capacity(inv: Dictionary) -> int:
	var c: Dictionary = Economy.data["inventario"]
	return int(c["base"]) + int(c["rapida"]) + int(c["mochilas"].get(inv.get("bag", ""), 0))

static func count(inv: Dictionary, id: String) -> int:
	var n := 0
	for sl in inv.get("s", []):
		if sl != null and sl["id"] == id:
			n += int(sl["n"])
	if inv.get("bag", "") == id:
		n += 1
	return n + int(inv.get("res", {}).get(id, 0))

static func has(inv: Dictionary, cost: Dictionary) -> bool:
	for k in cost:
		if count(inv, k) < int(cost[k]):
			return false
	return true

static func room(inv: Dictionary, id: String) -> int:
	norm(inv)
	var st := Economy.stack_of(id)
	var n := 0
	for sl in inv["s"]:
		if sl == null:
			n += st
		elif sl["id"] == id:
			n += maxi(st - int(sl["n"]), 0)
	return n

## Mete `n` objetos y devuelve los que no caben. Las herramientas van antes a la barra rápida.
static func add(inv: Dictionary, id: String, n: int, dur: int = -1) -> int:
	norm(inv)
	if n <= 0:
		return 0
	inv["known"][id] = true
	var st := Economy.stack_of(id)
	var slots: Array = inv["s"]
	for sl in slots:
		if sl != null and sl["id"] == id and int(sl["n"]) < st:
			var m := mini(n, st - int(sl["n"]))
			sl["n"] = int(sl["n"]) + m
			n -= m
			if n <= 0:
				return 0
	var order: Array = range(slots.size())
	if Economy.tool_of(id).is_empty():
		order = range(HOTBAR, slots.size()) + range(0, HOTBAR)
	for i in order:
		if slots[i] != null:
			continue
		var m2 := mini(n, st)
		slots[i] = {"id": id, "n": m2}
		if Economy.max_dur(id) > 0:
			slots[i]["d"] = dur if dur > 0 else Economy.max_dur(id)
		n -= m2
		if n <= 0:
			break
	return n

## Quita `cost` (se supone comprobado con `has`); empieza por los montones más pequeños.
static func remove(inv: Dictionary, cost: Dictionary) -> void:
	norm(inv)
	for id in cost:
		var left := int(cost[id])
		var res: Dictionary = inv["res"]
		if left > 0 and res.has(id):
			var r := mini(left, int(res[id]))
			res[id] = int(res[id]) - r
			left -= r
			if res[id] <= 0:
				res.erase(id)
		while left > 0:
			var best := -1
			for i in inv["s"].size():
				var sl: Variant = inv["s"][i]
				if sl != null and sl["id"] == id and (best < 0 or sl["n"] < inv["s"][best]["n"]):
					best = i
			if best < 0:
				break
			var m := mini(left, int(inv["s"][best]["n"]))
			inv["s"][best]["n"] = int(inv["s"][best]["n"]) - m
			left -= m
			if inv["s"][best]["n"] <= 0:
				inv["s"][best] = null
		if left > 0 and inv["bag"] == id:
			inv["bag"] = ""
	refill(inv)

## Pasa a los huecos libres lo que quedó en reserva (inventarios antiguos que no cabían).
static func refill(inv: Dictionary) -> void:
	var res: Dictionary = inv.get("res", {})
	for id in res.keys():
		var n := int(res[id])
		var left := add(inv, id, n)
		if left <= 0:
			res.erase(id)
		else:
			res[id] = left

## Equipa la mejor mochila que se lleve (nunca cambia a una peor).
static func auto_bag(inv: Dictionary) -> void:
	norm(inv)
	var bags: Dictionary = Economy.data["inventario"]["mochilas"]
	for i in inv["s"].size():
		var sl: Variant = inv["s"][i]
		if sl != null and not inv.get("nobag", false) and bags.has(sl["id"]) and int(bags[sl["id"]]) > int(bags.get(inv["bag"], 0)):
			var old: String = inv["bag"]
			inv["bag"] = sl["id"]
			inv["s"][i] = null if old == "" else {"id": old, "n": 1}
			norm(inv)
			refill(inv)

## Hueco de la mejor herramienta de un tipo (-1 si no hay): mayor nivel; a igualdad, la más gastada.
static func best_tool(inv: Dictionary, type: String) -> int:
	var best := -1
	var score := -INF
	if type == "":      # no pide herramienta
		return -1
	var slots: Array = inv.get("s", [])
	for i in slots.size():
		if slots[i] == null:
			continue
		var t: Dictionary = Economy.tool_of(slots[i]["id"])
		if t.get("tipo", "") != type:
			continue
		var sc := ToolTiers.TIERS.find(t["nivel"]) * 10000.0 - float(slots[i].get("d", 0))
		if sc > score:
			score = sc
			best = i
	return best

static func selected(inv: Dictionary) -> String:
	var slots: Array = inv.get("s", [])
	var i := int(inv.get("sel", 0))
	return String(slots[i]["id"]) if i < slots.size() and slots[i] != null else ""

## Convierte el inventario antiguo (contadores Madera/Piedra/Bayas/Metal y hacha/pico).
const OLD_IDS := {"madera": "tronco", "piedra": "piedra", "metal": "lingote_hierro", "bayas": "bayas",
	"hacha": "hacha_piedra", "pico": "pico_piedra"}

static func from_old(old: Dictionary) -> Dictionary:
	if old.has("s"):
		return old
	var inv := norm({})
	for k in ["hacha", "pico", "madera", "piedra", "metal", "bayas"]:
		var n := int(old.get(k, 0))
		if n <= 0:
			continue
		var left := add(inv, OLD_IDS[k], n)
		if left > 0:
			inv["res"][OLD_IDS[k]] = left
	return inv
