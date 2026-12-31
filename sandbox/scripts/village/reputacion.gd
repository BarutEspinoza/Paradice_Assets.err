# © 2026 Byleem Codex.
class_name Reputation
extends RefCounted
## Reputación por jugador y pueblo, de -100 a 100. Tabla: nombre -> {id de pueblo: puntos}.

static func cfg(k: String) -> int:
	return int(VillagePlan.data["reputacion"][k])

const ALL := Vector3i.MAX     # lo que pesa en todos los pueblos a la vez (proscritos)

static func get_of(table: Dictionary, pname: String, vid: Vector3i) -> int:
	var v := int(table.get(pname, {}).get(vid, 0))
	if vid != ALL:
		v += int(table.get(pname, {}).get(ALL, 0))
	return clampi(v, cfg("min"), cfg("max"))

static func add(table: Dictionary, pname: String, vid: Vector3i, d: int) -> int:
	var v := clampi(int(table.get(pname, {}).get(vid, 0)) + d, cfg("min"), cfg("max"))
	if not table.has(pname):
		table[pname] = {}
	table[pname][vid] = v
	return get_of(table, pname, vid)

## El mayor umbral alcanzado, en palabras.
static func rank(v: int) -> String:
	if v >= cfg("aliados"):
		return "aliado"
	if v >= cfg("expertos"):
		return "de confianza"
	if v >= cfg("precios"):
		return "buen cliente"
	if v <= int(VillagePlan.data["comercio"]["rep_sin_trato"]):
		return "no quieren trato"
	if v < 0:
		return "mal visto"
	return "forastero"
