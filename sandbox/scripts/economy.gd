# © 2026 Byleem Codex.
class_name Economy
extends RefCounted
## Datos de la economía, leídos en ejecución de data/recetas.json y data/economia.json (se ajustan sin tocar código).

static var data: Dictionary = _read("res://data/economia.json")
static var recipes: Dictionary = _index()       # id de receta -> receta
static var _made: Dictionary = {}               # objeto -> primera receta que lo produce

static func _read(path: String) -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if v is Dictionary:
		return v
	push_error("No se pudo leer " + path)
	return {}

static func _index() -> Dictionary:
	var res := {}
	for r in _read("res://data/recetas.json").get("recetas", []):
		r["cantidad"] = int(r["cantidad"])
		var ing := {}
		for k in r["ingredientes"]:
			ing[k] = int(r["ingredientes"][k])
		r["ingredientes"] = ing
		res[r["id"]] = r
	return res

static func made_by(item: String) -> Dictionary:
	if _made.is_empty():
		for id in recipes:
			if not _made.has(recipes[id]["resultado"]):
				_made[recipes[id]["resultado"]] = recipes[id]
	return _made.get(item, {})

static func exists(item: String) -> bool:
	return data["objetos"].has(item) or not made_by(item).is_empty()

static func name_of(item: String) -> String:
	if data["objetos"].has(item):
		return data["objetos"][item]["nombre"]
	var r: Dictionary = made_by(item)
	return String(r.get("nombre", item.capitalize()))

static func stack_of(item: String) -> int:
	var inv: Dictionary = data["inventario"]
	if data["herramientas"].has(item) or inv["mochilas"].has(item):
		return 1
	if data["objetos"].has(item):
		return int(data["objetos"][item].get("pila", inv["pila"]))
	if inv["pila_excepciones"].has(item):
		return int(inv["pila_excepciones"][item])
	return int(inv["pila_fabricados"].get(made_by(item).get("categoria", ""), inv["pila"]))

static func tool_of(item: String) -> Dictionary:
	return data["herramientas"].get(item, {})

static func max_dur(item: String) -> int:
	return int(tool_of(item).get("durabilidad", 0))

static func food_of(item: String) -> Dictionary:
	return data["comida"].get(item, {})

## Estación que pide una receta ("mano" = en cualquier sitio).
static func station_of(recipe: String) -> String:
	return data["estaciones"]["forzadas"].get(recipe, recipes[recipe]["estacion"])

static func visible_recipe(recipe: String) -> bool:
	return not recipe in data["recetas_ocultas"] and not recipes.get(recipe, {}).get("desactivada", false)

## Receta (pieza) que se coloca con esa pieza y material de construcción.
static func block_recipe(piece: String, mat: String) -> String:
	return data["construccion"].get(piece, {}).get(mat, "")

static func ingredients_text(cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost:
		parts.append("%d %s" % [cost[k], name_of(k).to_lower()])
	return ", ".join(parts)
