# © 2026 Byleem Codex.
class_name Slots
extends RefCounted
## Mover objetos entre casillas sobre el modelo de `Inv` (lo usa el servidor). Una casilla es (lugar, índice):
## "inv" = barra rápida + base + mochila, "arm" = armadura y escudo, "bag" = mochila puesta, "box" = cofre.

const ARM := ["casco", "peto", "grebas", "botas", "escudo"]
const BOX_SIZE := 30

static func arm_slot_of(item: String) -> int:
	if item.begins_with("casco_") or item.begins_with("gorro_"):
		return 0
	if item.begins_with("peto_"):
		return 1
	if item.begins_with("grebas_") or item.begins_with("piernas_"):
		return 2
	if item.begins_with("botas_"):
		return 3
	if item.begins_with("escudo_"):
		return 4
	return -1

static func is_bag(item: String) -> bool:
	return Economy.data["inventario"]["mochilas"].has(item)

static func armor_of(inv: Dictionary) -> Array:
	if not inv.has("arm"):
		inv["arm"] = [null, null, null, null, null]
	return inv["arm"]

## Puntos de armadura mostrados (cuero 1, bronce 2, hierro 3 por pieza). El daño que quitan está en data/combate.json.
static func armor_points(inv: Dictionary) -> int:
	var n := 0
	var a := armor_of(inv)
	for i in 4:
		if a[i] != null:
			var id: String = a[i]["id"]
			n += 3 if id.ends_with("hierro") else (2 if id.ends_with("bronce") else 1)
	return n

## Cofre: casillas en b["s"]; b["items"] queda como resumen {id: n} (guardado, desmontaje y partidas antiguas).
static func box(b: Dictionary) -> Dictionary:
	if not b.has("s"):
		var s: Array = []
		s.resize(BOX_SIZE)
		var over := {}
		b["s"] = s
		var old: Dictionary = b.get("items", {})
		for id in old:
			var left := insert(s, 0, BOX_SIZE, {"id": id, "n": int(old[id])})
			if left > 0:
				over[id] = left
		b["over"] = over
	return b

static func sync(b: Dictionary) -> void:
	var items: Dictionary = b.get("over", {}).duplicate()
	for sl in b["s"]:
		if sl != null:
			items[sl["id"]] = int(items.get(sl["id"], 0)) + int(sl["n"])
	b["items"] = items
	# lo que no cabía entra cuando se libera sitio
	var over: Dictionary = b.get("over", {})
	for id in over.keys():
		var left := insert(b["s"], 0, BOX_SIZE, {"id": id, "n": int(over[id])})
		if left <= 0:
			over.erase(id)
		else:
			over[id] = left

static func used(s: Array) -> int:
	var n := 0
	for sl in s:
		if sl != null:
			n += 1
	return n

## Mete un montón en s[from:to] (primero junta, luego huecos). Devuelve lo que no cabe.
static func insert(s: Array, from: int, to: int, sl: Dictionary) -> int:
	var id: String = sl["id"]
	var n := int(sl["n"])
	var st := Economy.stack_of(id)
	for i in range(from, to):
		if n > 0 and s[i] != null and s[i]["id"] == id and int(s[i]["n"]) < st:
			var m := mini(n, st - int(s[i]["n"]))
			s[i]["n"] = int(s[i]["n"]) + m
			n -= m
	for i in range(from, to):
		if n > 0 and s[i] == null:
			var m := mini(n, st)
			s[i] = sl.duplicate()
			s[i]["n"] = m
			n -= m
	return n

static func get_at(inv: Dictionary, b: Dictionary, where: String, i: int) -> Variant:
	match where:
		"inv":
			return inv["s"][i] if i >= 0 and i < inv["s"].size() else null
		"arm":
			return armor_of(inv)[i] if i >= 0 and i < ARM.size() else null
		"bag":
			return null if inv.get("bag", "") == "" else {"id": inv["bag"], "n": 1}
		"box":
			return b["s"][i] if b.has("s") and i >= 0 and i < b["s"].size() else null
	return null

static func _set_at(inv: Dictionary, b: Dictionary, where: String, i: int, v: Variant) -> void:
	match where:
		"inv":
			inv["s"][i] = v
		"arm":
			armor_of(inv)[i] = v
		"box":
			b["s"][i] = v

static func _valid(inv: Dictionary, b: Dictionary, where: String, i: int) -> bool:
	match where:
		"inv":
			return i >= 0 and i < inv["s"].size()
		"arm":
			return i >= 0 and i < ARM.size()
		"bag":
			return true
		"box":
			return b.has("s") and i >= 0 and i < b["s"].size()
	return false

static func accepts(where: String, i: int, item: String) -> bool:
	if where == "arm":
		return arm_slot_of(item) == i
	if where == "bag":
		return is_bag(item)
	return true

## Mueve, junta o intercambia. `half` = solo la mitad. Devuelve "" o el motivo por el que no se hizo.
static func move(inv: Dictionary, b: Dictionary, from_w: String, fi: int, to_w: String, ti: int, half: bool = false) -> String:
	Inv.norm(inv)
	if not _valid(inv, b, from_w, fi) or not _valid(inv, b, to_w, ti) or (from_w == to_w and fi == ti):
		return "Casilla no válida"
	var src: Variant = get_at(inv, b, from_w, fi)
	if src == null:
		return "Casilla vacía"
	if not accepts(to_w, ti, src["id"]):
		return "Eso no va ahí"
	if to_w == "bag":
		return _wear_bag(inv, b, from_w, fi)
	if from_w == "bag":
		return _remove_bag(inv, b, to_w, ti)
	var dst: Variant = get_at(inv, b, to_w, ti)
	var n := int(src["n"])
	var m := ceili(n / 2.0) if half else n
	if dst == null or (dst["id"] == src["id"] and Economy.stack_of(src["id"]) > 1):
		var have := 0 if dst == null else int(dst["n"])
		m = mini(m, Economy.stack_of(src["id"]) - have)
		if m <= 0:
			return "No caben más"
		if dst == null:
			dst = src.duplicate()
			dst["n"] = m
			_set_at(inv, b, to_w, ti, dst)
		else:
			dst["n"] = have + m
		src["n"] = n - m
		if src["n"] <= 0:
			_set_at(inv, b, from_w, fi, null)
		return ""
	if half:
		return "Casilla ocupada"
	if not accepts(from_w, fi, dst["id"]):
		return "Casilla ocupada"
	_set_at(inv, b, from_w, fi, dst)
	_set_at(inv, b, to_w, ti, src)
	return ""

static func _wear_bag(inv: Dictionary, b: Dictionary, from_w: String, fi: int) -> String:
	var src: Dictionary = get_at(inv, b, from_w, fi)
	var bags: Dictionary = Economy.data["inventario"]["mochilas"]
	var old: String = inv.get("bag", "")
	var cap := Inv.HOTBAR + int(Economy.data["inventario"]["base"]) + int(bags[src["id"]])
	for i in range(cap, inv["s"].size()):
		if inv["s"][i] != null and not (from_w == "inv" and fi == i):
			return "Vacía antes las casillas sobrantes de la mochila"
	if old != "" and from_w == "inv" and fi >= cap:
		return "Pasa antes la mochila nueva a una casilla normal"
	_set_at(inv, b, from_w, fi, null if old == "" else {"id": old, "n": 1})
	inv["bag"] = src["id"]
	inv["nobag"] = false
	inv["s"].resize(cap) if inv["s"].size() > cap else null
	Inv.norm(inv)
	return ""

static func _remove_bag(inv: Dictionary, b: Dictionary, to_w: String, ti: int) -> String:
	var bag: String = inv["bag"]
	var cap := Inv.HOTBAR + int(Economy.data["inventario"]["base"])
	for i in range(cap, inv["s"].size()):
		if inv["s"][i] != null:
			return "Vacía antes la mochila"
	if get_at(inv, b, to_w, ti) != null or (to_w == "inv" and ti >= cap):
		return "Deja la mochila en una casilla libre normal"
	_set_at(inv, b, to_w, ti, {"id": bag, "n": 1})
	inv["bag"] = ""
	inv["nobag"] = true      # quitada a mano: no se vuelve a poner sola
	inv["s"].resize(cap)
	return ""

## Paso rápido: al cofre o de vuelta; sin cofre, equipa o alterna entre barra rápida y mochila.
static func quick(inv: Dictionary, b: Dictionary, where: String, i: int) -> String:
	Inv.norm(inv)
	var sl: Variant = get_at(inv, b, where, i)
	if sl == null:
		return "Casilla vacía"
	var id: String = sl["id"]
	var s: Array = inv["s"]
	if where == "bag":
		for j in range(Inv.HOTBAR, Inv.HOTBAR + int(Economy.data["inventario"]["base"])):
			if s[j] == null:
				return _remove_bag(inv, b, "inv", j)
		return "No hay sitio"
	var left := 0
	if where == "box":
		var order := Economy.tool_of(id).is_empty()
		left = insert(s, Inv.HOTBAR, s.size(), sl)
		if left > 0 and not order:
			left = insert(s, 0, Inv.HOTBAR, _with(sl, left))
		elif left > 0:
			left = insert(s, 0, Inv.HOTBAR, _with(sl, left))
	elif where == "arm":
		left = insert(s, Inv.HOTBAR, s.size(), sl)
	elif b.has("s"):
		left = insert(b["s"], 0, b["s"].size(), sl)
	elif arm_slot_of(id) >= 0 and armor_of(inv)[arm_slot_of(id)] == null:
		armor_of(inv)[arm_slot_of(id)] = sl
	elif is_bag(id):
		return _wear_bag(inv, b, where, i)
	elif i < Inv.HOTBAR:
		left = insert(s, Inv.HOTBAR, s.size(), sl)
	else:
		left = insert(s, 0, Inv.HOTBAR, sl)
	if left >= int(sl["n"]):
		return "No hay sitio"
	if left <= 0:
		_set_at(inv, b, where, i, null)
	else:
		sl["n"] = left
	return ""

static func _with(sl: Dictionary, n: int) -> Dictionary:
	var c := sl.duplicate()
	c["n"] = n
	return c

## "take_all", "store_all" (la barra rápida no entra), "stack" (solo lo que el cofre ya tiene) y "sort".
static func bulk(inv: Dictionary, b: Dictionary, op: String) -> int:
	Inv.norm(inv)
	var s: Array = inv["s"]
	var c: Array = b["s"]
	var moved := 0
	if op == "sort":
		var all: Array = c.filter(func(x): return x != null)
		all.sort_custom(func(x, y): return Economy.name_of(x["id"]) < Economy.name_of(y["id"]))
		c.fill(null)
		for sl in all:
			insert(c, 0, c.size(), sl)
		return all.size()
	if op == "take_all":
		for i in c.size():
			if c[i] == null:
				continue
			var n := int(c[i]["n"])
			var left := insert(s, Inv.HOTBAR, s.size(), c[i])
			moved += n - left
			c[i] = null if left <= 0 else _with(c[i], left)
		return moved
	var have := {}
	for sl in c:
		if sl != null:
			have[sl["id"]] = true
	for i in range(Inv.HOTBAR, s.size()):
		if s[i] == null or (op == "stack" and not have.has(s[i]["id"])):
			continue
		var n := int(s[i]["n"])
		var left := insert(c, 0, c.size(), s[i])
		moved += n - left
		s[i] = null if left <= 0 else _with(s[i], left)
	return moved

# ------------------------------------------------------------------ textos
const KINDS := {"materiales": "Material de fabricación.", "comida_y_remedios": "Comida o remedio.", "construccion": "Pieza de construcción.",
	"muebles_y_luz": "Mueble o luz para tu casa.", "estaciones": "Estación: colócala para fabricar.", "edificios": "Edificio: colócalo en el mundo.",
	"agricultura_y_ganaderia": "Útil del campo.", "herramientas": "Herramienta.", "armas": "Arma.", "armaduras": "Armadura: equípala en el inventario.",
	"mochilas": "Mochila: da más casillas."}
const TOOL_TEXT := {"hacha": "Tala árboles.", "pico": "Pica roca y mineral.", "pala": "Cava tierra, arena y arcilla.", "espada": "Arma de combate.",
	"lanza": "Arma de alcance.", "cubo": "Recoge agua.", "martillo": "Para construir.", "garrote": "Arma sencilla."}

static func title(item: String) -> String:
	return Economy.name_of(item)

## Descripción de un objeto: para qué sirve y sus números.
static func describe(sl: Dictionary) -> String:
	var id: String = sl["id"]
	var lines: Array = []
	var tool := Economy.tool_of(id)
	if not tool.is_empty():
		lines.append(TOOL_TEXT.get(tool.get("tipo", ""), "Herramienta."))
		var st := "Nivel %s · durabilidad %d/%d" % [tool.get("nivel", ""), sl.get("d", Economy.max_dur(id)), Economy.max_dur(id)]
		if int(tool.get("dano", 0)) > 0:
			st += " · daño %d" % tool["dano"]
		lines.append(st)
	var gear: Dictionary = Combat.data["armadura"].get(id, Combat.data["bloqueo"]["escudos"].get(id, {}))
	if not gear.is_empty():
		lines.append("%s %d %% · durabilidad %d/%d" % ["Para" if Combat.data["bloqueo"]["escudos"].has(id) else "Protege",
			roundi(float(gear["quita"]) * 100.0), sl.get("d", gear["durabilidad"]), gear["durabilidad"]])
	var f := Economy.food_of(id)
	if not f.is_empty():
		lines.append("Comida +%d%s" % [f["hambre"], " · salud +%d" % f["salud"] if f.has("salud") else ""])
	if lines.is_empty():
		var r := Economy.made_by(id)
		lines.append(KINDS.get(r.get("categoria", ""), "Material para fabricar."))
	var uses: Array = []
	for rid in Economy.recipes:
		var r: Dictionary = Economy.recipes[rid]
		if r["ingredientes"].has(id) and Economy.visible_recipe(rid) and uses.size() < 4:
			uses.append(Economy.name_of(r["resultado"]).to_lower())
	if not uses.is_empty():
		lines.append("Sirve para: " + ", ".join(uses))
	return "\n".join(lines)

static func tooltip(sl: Dictionary) -> String:
	return "%s%s\n%s" % [title(sl["id"]), " ×%d" % sl["n"] if int(sl["n"]) > 1 else "", describe(sl)]
