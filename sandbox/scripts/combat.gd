# © 2026 Byleem Codex.
class_name Combat
extends RefCounted
## Reglas puras del combate (sin nodos ni red). Los números viven en data/combate.json.

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/combate.json"))

static func kind_of(item: String) -> String:
	return String(Economy.tool_of(item).get("tipo", ""))

static func is_bow(item: String) -> bool:
	return kind_of(item) == "arco"

## Daño y alcance del arma cuerpo a cuerpo que se lleva; lo que no es arma golpea como la mano.
static func melee(item: String) -> Dictionary:
	var kind := kind_of(item)
	if data["armas"].has(kind):
		return {"dano": float(Economy.tool_of(item)["dano"]), "alcance": float(data["armas"][kind]["alcance"]), "arma": true}
	return {"dano": float(data["mano"]["dano"]), "alcance": float(data["mano"]["alcance"]), "arma": false}

## Fracción que quita el bloqueo: escudo puesto; sin escudo, el arma de la mano; con la mano vacía, nada.
static func block_fraction(shield: String, held: String) -> float:
	var s: Dictionary = data["bloqueo"]["escudos"].get(shield, {})
	if not s.is_empty():
		return float(s["quita"])
	return float(data["bloqueo"]["arma"]) if melee(held)["arma"] else 0.0

## Las piezas puestas suman. `arm` = casillas de armadura del inventario (ver Slots.ARM).
static func armor_fraction(arm: Array) -> float:
	var total := 0.0
	for sl in arm:
		if sl != null:
			total += float(data["armadura"].get(sl["id"], {}).get("quita", 0.0))
	return minf(total, 0.9)

## Daño final: arma, menos escudo, menos armadura, nunca menos de 1.
static func final_damage(base: float, block: float, armor: float) -> float:
	return maxf(1.0, base * (1.0 - block) * (1.0 - armor))

## Gasta un punto de la pieza en esa casilla. Devuelve el id si se ha roto, "" si no.
static func wear_piece(arm: Array, i: int) -> String:
	var sl: Variant = arm[i]
	if sl == null:
		return ""
	var id: String = sl["id"]
	var info: Dictionary = data["armadura"].get(id, data["bloqueo"]["escudos"].get(id, {}))
	if info.is_empty():
		return ""
	sl["d"] = int(sl.get("d", info["durabilidad"])) - 1
	if sl["d"] > 0:
		return ""
	arm[i] = null
	return id

## ¿El punto `to` está delante de alguien en `from` mirando a `yaw`?
static func in_arc(from: Vector2, yaw: float, to: Vector2, half_deg: float) -> bool:
	var d := to - from
	if d.length() < 0.3:
		return true
	return Vector2(sin(yaw), cos(yaw)).dot(d.normalized()) >= cos(deg_to_rad(half_deg)) - 0.001

## ¿Alcanza una flecha al punto `to`? Devuelve la distancia recorrida o -1.
static func arrow_distance(from: Vector2, yaw: float, to: Vector2) -> float:
	var dir := Vector2(sin(yaw), cos(yaw))
	var d := to - from
	var along := d.dot(dir)
	if along < 0.0 or along > float(data["arco"]["alcance"]) or absf(d.cross(dir)) > float(data["arco"]["ancho"]):
		return -1.0
	return along
