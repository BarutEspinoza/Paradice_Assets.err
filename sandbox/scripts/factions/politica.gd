# © 2026 Byleem Codex.
class_name FactionPolitics
extends RefCounted
## Relaciones entre facciones y con los pueblos: alianza, paz o guerra. En guerra se asaltan sin nodos y el botín
## pasa de una despensa a otra (nada aparece ni desaparece). La clave de un par es "a|b" en orden.

var score: Dictionary = {}     # par -> -100..100
var state: Dictionary = {}     # par -> alianza | paz | guerra

func clear() -> void:
	score = {}
	state = {}

static func key(a: String, b: String) -> String:
	return "%s|%s" % ([a, b] if a < b else [b, a])

func relation(a: String, b: String) -> String:
	return String(state.get(key(a, b), "paz"))

## Suma y devuelve el nuevo estado si cambia ("" si no). Con histéresis: cuesta más deshacer que hacer.
func shift(a: String, b: String, d: float, th: Dictionary) -> String:
	var k := key(a, b)
	score[k] = clampf(float(score.get(k, 0.0)) + d, -100.0, 100.0)
	var v := float(score[k])
	var was := relation(a, b)
	var h := float(th["histeresis"])
	var now := "paz"
	if v >= float(th["alianza"]) or (was == "alianza" and v > float(th["alianza"]) - h):
		now = "alianza"
	elif v <= float(th["guerra"]) or (was == "guerra" and v < float(th["guerra"]) + h):
		now = "guerra"
	state[k] = now
	return "" if now == was else now

## Asalto resumido entre dos facciones. Devuelve {winner, loser, loot}.
static func raid(a: Dictionary, b: Dictionary, a_id: String, b_id: String, share: float, rng: RandomNumberGenerator) -> Dictionary:
	var atk := int(a["people"]) * (1.0 + 0.3 * int(a["level"])) * rng.randf_range(0.6, 1.4)
	var def := int(b["people"]) * (1.0 + 0.3 * int(b["level"])) * rng.randf_range(0.6, 1.4)
	var won := atk > def
	var winner := a if won else b
	var loser := b if won else a
	var loot := {}
	for item in loser["stock"].keys():
		var n := floori(int(loser["stock"][item]) * share)
		if n > 0:
			FactionGoals.spend(loser, item, n)
			FactionGoals.gain(winner, item, n)
			loot[item] = n
	return {"winner": a_id if won else b_id, "loser": b_id if won else a_id, "loot": loot}

## Trueque de sobrantes: comida por material. True si hubo cambio.
static func barter(a: Dictionary, b: Dictionary, da: Dictionary, db: Dictionary) -> bool:
	var fa: String = da["comida"]
	var fb: String = db["comida"]
	var n := 3
	if int(a["stock"].get(fa, 0)) < int(a["people"]) + n or int(b["stock"].get(fb, 0)) < int(b["people"]) + n:
		return false
	FactionGoals.gain(b, fa, FactionGoals.spend(a, fa, n))
	FactionGoals.gain(a, fb, FactionGoals.spend(b, fb, n))
	return true
