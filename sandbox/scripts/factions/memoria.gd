# © 2026 Byleem Codex.
class_name FactionMemory
extends RefCounted
## Actitud (-100 a 100) y recuerdos por jugador y facción. La memoria decae cada día; el rencor se calma solo.

var att: Dictionary = {}       # jugador -> {facción: puntos}
var mem: Dictionary = {}       # jugador -> {facción: {agravios, favores, tacticas: {nombre: peso}}}
var today: Dictionary = {}     # "jugador|facción|acto" -> [día, sumado hoy] (topes)

func clear() -> void:
	att = {}
	mem = {}
	today = {}

func attitude(fid: String, player: String) -> int:
	return int(att.get(player, {}).get(fid, 0))

func record(fid: String, player: String) -> Dictionary:
	var p: Dictionary = mem.get_or_add(player, {})
	return p.get_or_add(fid, {"agravios": 0.0, "favores": 0.0, "tacticas": {}})

func add(fid: String, player: String, d: int) -> void:
	if d == 0:
		return
	att.get_or_add(player, {})[fid] = clampi(attitude(fid, player) + d, -100, 100)
	var r := record(fid, player)
	var key := "favores" if d > 0 else "agravios"
	r[key] = float(r[key]) + absi(d)

## Recorta `d` al tope diario de ese acto (0 = sin tope).
func capped(fid: String, player: String, act: String, d: int, cap: int, day: int) -> int:
	if cap == 0:
		return d
	var k := "%s|%s|%s" % [player, fid, act]
	var t: Array = today.get(k, [day, 0])
	if t[0] != day:
		t = [day, 0]
	var res := maxi(d, cap - int(t[1])) if cap < 0 else mini(d, cap - int(t[1]))
	t[1] = int(t[1]) + res
	today[k] = t
	return res

func saw(fid: String, player: String, tactic: String) -> void:
	var t: Dictionary = record(fid, player)["tacticas"]
	t[tactic] = float(t.get(tactic, 0.0)) + 1.0

## La táctica que más recuerdan de ese jugador, o "".
func tactic(fid: String, player: String) -> String:
	var t: Dictionary = mem.get(player, {}).get(fid, {}).get("tacticas", {})
	var best := ""
	for k in t:
		if float(t[k]) >= 1.0 and (best == "" or float(t[k]) > float(t[best])):
			best = k
	return best

## Un día que pasa: olvidan un poco y el rencor baja.
func decay(keep: float, calm: int) -> void:
	today = {}
	for p in mem:
		for fid in mem[p]:
			var r: Dictionary = mem[p][fid]
			r["agravios"] = float(r["agravios"]) * keep
			r["favores"] = float(r["favores"]) * keep
			var t: Dictionary = r["tacticas"]
			for k in t.keys():
				t[k] = float(t[k]) * keep
				if float(t[k]) < 0.1:
					t.erase(k)
	for p in att:
		for fid in att[p]:
			if int(att[p][fid]) < 0:
				att[p][fid] = mini(int(att[p][fid]) + calm, 0)
