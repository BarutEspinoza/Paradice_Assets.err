# © 2026 Byleem Codex.
class_name NpcStore
extends RefCounted
## Cofres del mundo vistos por las personas (mismo modelo de casillas que los jugadores, ui/slots.gd).

## Casillas de edificios de un tipo a menos de `r` de `at`, las más cercanas primero.
static func edificios(w: World, type: String, at: Vector2, r: float) -> Array:
	var res: Array = []
	var a := w.chunk_of(Vector2i(floori(at.x - r), floori(at.y - r)))
	var b := w.chunk_of(Vector2i(floori(at.x + r), floori(at.y + r)))
	for cx in range(a.x, b.x + 1):
		for cz in range(a.y, b.y + 1):
			var d: Variant = w._d(Vector2i(cx, cz))
			if d == null:
				continue
			for t in d["bld"]:
				if d["bld"][t]["type"] == type and Vector2(t.x + 0.5, t.y + 0.5).distance_to(at) <= r:
					res.append(t)
	res.sort_custom(func(p, q): return Vector2(p).distance_squared_to(at) < Vector2(q).distance_squared_to(at))
	return res

static func cofre(w: World, t: Variant) -> Dictionary:
	if t == null:
		return {}
	var b := w.get_bld(t)
	return Slots.box(b) if b.get("type", "") == "cofre" else {}

static func contar(b: Dictionary, id: String) -> int:
	var n := 0
	for sl in b.get("s", []):
		if sl != null and sl["id"] == id:
			n += int(sl["n"])
	return n

static func _publicar(w: World, t: Vector2i, b: Dictionary) -> void:
	Slots.sync(b)
	w._bc("cl_bld", [t.x, t.y, b])

## Quita `cost` del cofre si está todo.
static func sacar(w: World, t: Vector2i, cost: Dictionary) -> bool:
	var b := cofre(w, t)
	if b.is_empty():
		return false
	for id in cost:
		if contar(b, id) < int(cost[id]):
			return false
	for id in cost:
		var left := int(cost[id])
		for i in b["s"].size():
			var sl: Variant = b["s"][i]
			if left > 0 and sl != null and sl["id"] == id:
				var m := mini(left, int(sl["n"]))
				sl["n"] = int(sl["n"]) - m
				left -= m
				if sl["n"] <= 0:
					b["s"][i] = null
	_publicar(w, t, b)
	return true

## Saca el montón de la casilla `i` entero (herramientas, con su desgaste).
static func sacar_casilla(w: World, t: Vector2i, i: int) -> Dictionary:
	var b := cofre(w, t)
	var sl: Dictionary = b["s"][i]
	b["s"][i] = null
	_publicar(w, t, b)
	return sl

## Mete lo que quepa de `bolsa` ({id: n}); lo que no, se queda en ella. true = entró algo.
static func meter(w: World, t: Vector2i, bolsa: Dictionary) -> bool:
	var b := cofre(w, t)
	if b.is_empty():
		return false
	var moved := false
	for id in bolsa.keys():
		var n := int(bolsa[id])
		var left := Slots.insert(b["s"], 0, b["s"].size(), {"id": id, "n": n})
		moved = moved or left < n
		if left > 0:
			bolsa[id] = left
		else:
			bolsa.erase(id)
	if moved:
		_publicar(w, t, b)
	return moved

## Primera herramienta de alguno de los tipos "a|b": {t, i} o {}.
static func herramienta(w: World, t: Vector2i, tipos: String) -> Dictionary:
	var b := cofre(w, t)
	for i in b.get("s", []).size():
		var sl: Variant = b["s"][i]
		if sl != null and Economy.tool_of(sl["id"]).get("tipo", "") in tipos.split("|"):
			return {"t": t, "i": i}
	return {}

## La mejor comida del cofre (lo crudo, solo si no hay otra cosa), o "".
static func comida(b: Dictionary) -> String:
	var best := ""
	var score := -INF
	for sl in b.get("s", []):
		if sl == null:
			continue
		var f := Economy.food_of(sl["id"])
		if float(f.get("hambre", 0)) <= 0.0 or sl["id"] in ["vendaje", "pocion_salud"]:
			continue
		var s := float(f["hambre"]) - (1000.0 if f.has("riesgo") else 0.0)
		if s > score:
			score = s
			best = sl["id"]
	return best

static func monedas(b: Dictionary) -> int:
	return int(b.get("items", {}).get(NpcDirector.MONEDA, 0))

static func poner_monedas(w: World, t: Vector2i, n: int) -> void:
	var b := w.get_bld(t)
	if n > 0:
		b["items"] = {NpcDirector.MONEDA: n}
	else:
		b["items"] = {}
	w._bc("cl_bld", [t.x, t.y, b])
