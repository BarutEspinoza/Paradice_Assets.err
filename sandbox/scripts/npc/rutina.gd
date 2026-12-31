# © 2026 Byleem Codex.
class_name NpcRoutine
extends RefCounted
## Horarios: la rutina de la ficha es [[hora, actividad], ...]; manda la última entrada ya pasada (con vuelta).

const ACTIVIDADES := ["dormir", "comer", "trabajar", "ocio"]
const TURNOS := {"dia": "Día", "noche": "Noche", "vecino": "Descansado"}

## Rutina de un turno, desplazada según los rasgos.
static func de_turno(turno: String, rasgos: Array) -> Array:
	var shift := 0.0
	if "madrugador" in rasgos:
		shift = -1.0
	elif "noctambulo" in rasgos:
		shift = 1.0
	var res: Array = []
	for e in NpcDirector.data["turnos"].get(turno, NpcDirector.data["turnos"]["dia"]):
		res.append([fposmod(float(e[0]) + shift, 24.0), String(e[1])])
	res.sort_custom(func(a, b): return a[0] < b[0])
	return res

## Admite la forma del plan ("06:00") y la numérica.
static func normalizar(r: Array) -> Array:
	var res: Array = []
	for e in r:
		if not e is Array or e.size() < 2 or not String(e[1]) in ACTIVIDADES:
			continue
		var h := 0.0
		if e[0] is String:
			var p: PackedStringArray = String(e[0]).split(":")
			h = float(p[0]) + (float(p[1]) / 60.0 if p.size() > 1 else 0.0)
		else:
			h = float(e[0])
		res.append([fposmod(h, 24.0), String(e[1])])
	res.sort_custom(func(a, b): return a[0] < b[0])
	return res

## [índice del tramo, actividad] a la hora `h`.
static func tramo(r: Array, h: float) -> Array:
	if r.is_empty():
		return [0, "ocio"]
	var i := r.size() - 1
	for k in r.size():
		if float(r[k][0]) <= h:
			i = k
	return [i, String(r[i][1])]
