# © 2026 Byleem Codex.
class_name NpcNeeds
extends RefCounted
## Necesidades de una persona: cuentas puras sobre su ficha (ver data/npc.json). `ctx` dice cómo vive:
## {actividad, en_cama, cama: "casa"|"barraca"|"", camas_sala, frio, comedor, trabajando}

static func nueva() -> Dictionary:
	return {"hambre": 80.0, "descanso": 90.0, "animo": 70.0, "salud": 100.0, "paga_debida": 0}

## Adónde tiende el ánimo con lo que tiene y lo que le falta.
static func objetivo(f: Dictionary, ctx: Dictionary) -> float:
	var c: Dictionary = NpcDirector.data["animo"]
	var n: Dictionary = f["necesidades"]
	var res := float(c["base"])
	match String(ctx.get("cama", "")):
		"casa": res += float(c["casa"])
		"barraca": res += float(c["barraca"])
		_: res += float(c["sin_cama"])
	if int(ctx.get("camas_sala", 0)) > int(c["hacinado_camas"]):
		res += float(c["hacinado"])
	if float(n["hambre"]) <= 5.0:
		res += float(c["famelico"])
	elif float(n["hambre"]) < float(NpcDirector.data["necesidades"]["hambre_baja"]):
		res += float(c["hambre"])
	res += float(c["paga_dia"]) * int(n["paga_debida"])
	if ctx.get("frio", false):
		res += float(c["frio"])
	if ctx.get("comedor", false):
		res += float(c["comedor"])
	if float(f.get("susto", 0.0)) > 0.0:
		res += float(c["susto"])
	if "ordenado" in f.get("rasgos", []):
		res += float(c["ordenado"])
	var base_pay := NpcDirector.sueldo_base(int(f.get("nivel", 1)))
	res += clampf((float(f.get("sueldo", base_pay)) - base_pay) * float(c["sueldo_extra"]), 0.0, 10.0)
	return clampf(res, 0.0, 100.0)

## Avanza `h` horas de juego.
static func avanzar(f: Dictionary, h: float, ctx: Dictionary) -> void:
	if h <= 0.0:
		return
	var c: Dictionary = NpcDirector.data["necesidades"]
	var n: Dictionary = f["necesidades"]
	var comer := float(c["hambre_h"]) * (float(c["gloton"]) if "gloton" in f.get("rasgos", []) else 1.0)
	n["hambre"] = clampf(float(n["hambre"]) - comer * h, 0.0, 100.0)
	var act := String(ctx.get("actividad", "ocio"))
	var rest := 0.0
	if act in ["dormir", "herido", "caido"]:
		rest = float(c["duerme_cama_h"]) if ctx.get("en_cama", false) else float(c["duerme_suelo_h"])
	else:
		rest = -float(c["cansa_trabajo_h"] if ctx.get("trabajando", false) else c["cansa_ocio_h"])
	n["descanso"] = clampf(float(n["descanso"]) + rest * h, 0.0, 100.0)
	var hp := 0.0
	if float(n["hambre"]) <= 0.0:
		hp -= float(c["hambre_dana_h"])
	if ctx.get("frio", false):
		hp -= float(c["frio_dana_h"])
	if hp == 0.0 and act != "caido" and float(n["salud"]) > 0.0 and float(n["hambre"]) > 20.0:
		hp = float(c["sana_h"]) * (2.0 if ctx.get("en_cama", false) else 1.0)
	if act != "caido":
		n["salud"] = clampf(float(n["salud"]) + hp * h, 0.0, 100.0)
	var a: Dictionary = NpcDirector.data["animo"]
	n["animo"] = move_toward(float(n["animo"]), objetivo(f, ctx), float(a["por_h"]) * h)
	f["susto"] = maxf(0.0, float(f.get("susto", 0.0)) - h)
	f["horas_mal"] = float(f.get("horas_mal", 0.0)) + h if float(n["animo"]) < float(a["se_niega"]) else 0.0

## "" si se queda; si no, por qué se marcha.
static func motivo_de_marcha(f: Dictionary) -> String:
	var a: Dictionary = NpcDirector.data["animo"]
	var n: Dictionary = f["necesidades"]
	if int(n["paga_debida"]) >= int(a["dias_sin_paga"]):
		return "lleva %d días sin cobrar" % int(n["paga_debida"])
	if float(n["animo"]) <= float(a["se_va"]) or float(f.get("horas_mal", 0.0)) >= float(a["horas_mal"]):
		if float(n["hambre"]) < float(NpcDirector.data["necesidades"]["hambre_baja"]):
			return "pasa hambre"
		return "está harto de cómo vive"
	return ""

## Cuánto rinde trabajando.
static func eficacia(f: Dictionary) -> float:
	var c: Dictionary = NpcDirector.data["eficacia"]
	var n: Dictionary = f["necesidades"]
	var res := 1.0 + float(c["por_nivel"]) * (int(f.get("nivel", 1)) - 1)
	if float(n["hambre"]) < 25.0:
		res *= float(c["hambre"])
	if float(n["animo"]) < 40.0:
		res *= float(c["triste"])
	elif float(n["animo"]) > 80.0:
		res *= float(c["contento"])
	if "manitas" in f.get("rasgos", []):
		res *= float(c["manitas"])
	return res
