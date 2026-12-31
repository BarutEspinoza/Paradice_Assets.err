# © 2026 Byleem Codex.
class_name NpcScreen
extends GamePanel
## Ficha de una persona: necesidades, oficio, horario, zona, cofres y sueldo. Con un vecino de un pueblo,
## la gente que busca trabajo. Todo se pide al anfitrión (world.npcs).

var npc_id := ""

func default_key() -> String:
	return "turno_dia"

func npc() -> NPC:
	return ui.world.npcs.list.get(npc_id)

func candidates() -> Array:
	var v: Variant = ui.world.get("villages")
	var n := npc()
	return [] if v == null or n == null else v.candidates(n.ficha.get("pueblo", ""), String(ui.world.get_parent().my_name))

func signature() -> String:
	var n := npc()
	if n == null:
		return "-"
	var f := n.ficha
	var needs: Dictionary = f["necesidades"]
	return str([f["oficio"], f["turno"], f["sueldo"], f["zona"], f["cofre"], f["entrega"], f["cama"], f.get("problema", ""), f.get("rol", ""),
		n.state, int(needs["hambre"]) / 5, int(needs["descanso"]) / 5, int(needs["animo"]) / 5, int(needs["salud"]) / 5,
		needs["paga_debida"], f.get("plano_n", f.get("plano", {}).size()), candidates().size()])

func ask(what: String, arg: String = "") -> void:
	UIKit.sound("inventario_mover")
	ui.world.npcs.ask("srv_config", [npc_id, what, arg])
	rebuild()

func _cycle_job(step: int) -> void:
	var i := NpcDirector.JOBS.find(npc().job)
	ask("oficio", NpcDirector.JOBS[posmod(i + step, NpcDirector.JOBS.size())])

func build_content() -> void:
	var n := npc()
	if n == null:
		close_panel.call_deferred()
		return
	var f := n.ficha
	var job := NpcDirector.oficio(n.job)
	var a := UIKit.panel(canvas, 186, 100, 420, 500, n.display_name)
	UIKit.label(a, "%s · nivel %d · %s" % [job["nombre"], f["nivel"], n.state], 30, 34, 18)
	UIKit.label(a, "Rasgos: " + ", ".join(f["rasgos"]), 30, 62, 14, UIKit.MUTED)
	if f.get("vecino", false):
		_village_panel(n)
	else:
		var needs: Dictionary = f["necesidades"]
		var y := 96
		for e in [["Comida", "hambre"], ["Descanso", "descanso"], ["Ánimo", "animo"], ["Salud", "salud"]]:
			var v := int(needs[e[1]])
			UIKit.label(a, e[0], 30, y, 16)
			UIKit.rect(a, 140, y + 4, 200, 14, UIKit.flat(Color("3a2416")))
			UIKit.rect(a, 140, y + 4, 2 * v, 14, UIKit.flat(UIKit.BAD if v < 30 else UIKit.OK))
			UIKit.label(a, str(v), 350, y, 14)
			y += 30
		var owed := int(needs["paga_debida"])
		UIKit.label(a, "Sueldo al día: %d monedas%s" % [f["sueldo"], "" if owed == 0 else " · se le deben %d días" % owed], 30, y + 4, 16,
			UIKit.BAD if owed > 0 else UIKit.INK)
		marks["pay_down"] = UIKit.button(a, "Sueldo -", 30, y + 34, 110, 36, ask.bind("sueldo", "-1"))
		marks["pay_up"] = UIKit.button(a, "Sueldo +", 150, y + 34, 110, 36, ask.bind("sueldo", "1"))
		var home: Array = ui.world.npcs.vivienda(n)
		UIKit.label(a, "Vive en: %s" % {"casa": "su casa", "barraca": "barraca", "": "ningún sitio (le falta cama)"}[home[0]], 30, y + 80, 16)
		var bolsa: Array = []
		for k in f["bolsa"]:
			bolsa.append("%d %s" % [f["bolsa"][k], Economy.name_of(k).to_lower()])
		UIKit.label(a, "Lleva: %s" % ("nada" if bolsa.is_empty() else ", ".join(bolsa)), 30, y + 108, 14, UIKit.MUTED, 360)
		if String(f.get("problema", "")) != "":
			UIKit.label(a, "¡%s!" % f["problema"], 30, 440, 16, UIKit.BAD, 360)
		var b := UIKit.panel(canvas, 624, 100, 470, 500, "Trabajo")
		UIKit.label(b, "Oficio", 30, 30, 18)
		marks["job_prev"] = UIKit.button(b, "<", 30, 58, 50, 36, _cycle_job.bind(-1))
		UIKit.label(b, job["nombre"], 90, 64, 18, UIKit.INK, 200, HORIZONTAL_ALIGNMENT_CENTER)
		marks["job_next"] = UIKit.button(b, ">", 300, 58, 50, 36, _cycle_job.bind(1))
		var tool := String(job["herramienta"])
		if tool != "":
			UIKit.label(b, "Herramienta: " + tool.replace("|", " o "), 30, 98, 14, UIKit.MUTED)
		UIKit.label(b, "Horario", 30, 126, 18)
		var x := 30
		for t in NpcRoutine.TURNOS:
			marks["turno_" + t] = UIKit.button(b, NpcRoutine.TURNOS[t], x, 152, 130, 36, ask.bind("turno", t),
				"verde" if f["turno"] == t else "")
			x += 138
		var hours: Array = []
		for e in f["rutina"]:
			hours.append("%02d h %s" % [int(e[0]), e[1]])
		UIKit.label(b, " · ".join(hours), 30, 194, 13, UIKit.MUTED, 410)
		var z: Array = ui.world.npcs.zona(n)
		UIKit.label(b, "Zona: %d × %d m en %d, %d%s" % [z[2] - z[0] + 1, z[3] - z[1] + 1, z[0], z[1],
			"" if f["zona"] != null else " (alrededor de su cama)"], 30, 240, 16)
		marks["zona"] = UIKit.button(b, "Zona: estacas", 30, 268, 200, 36, ask.bind("zona"))
		marks["plano"] = UIKit.button(b, "Guardar plano", 240, 268, 180, 36, ask.bind("plano"))
		UIKit.label(b, "Asignar el cofre o la cama que tengas al lado:", 30, 318, 16)
		marks["cofre"] = UIKit.button(b, "Útiles", 30, 346, 140, 36, ask.bind("cofre"))
		marks["entrega"] = UIKit.button(b, "Entrega", 176, 346, 140, 36, ask.bind("entrega"))
		marks["cama"] = UIKit.button(b, "Su cama", 322, 346, 110, 36, ask.bind("cama"))
		if n.state == "caido":
			marks["ayudar"] = UIKit.button(b, "Ayudar", 30, 396, 140, 36, ask.bind("ayudar"), "verde")
		var watch := String(f.get("rol", "")) == "vigia"
		marks["vigia"] = UIKit.button(b, "Dejar de vigía" if watch else "De vigía", 190, 396, 200, 36,
			ask.bind("rol", "" if watch else "vigia"), "verde" if watch else "")
		marks["despedir"] = UIKit.button(b, "Despedir", 290, 430, 140, 36, func():
			confirm("¿Despedir a %s?" % n.display_name, ask.bind("despedir")), "rojo")
	UIHints.make(canvas, [["Enter", "A", "Elegir"], ["Esc", "B", "Cerrar"]])

func _village_panel(n: NPC) -> void:
	var b := UIKit.panel(canvas, 624, 100, 470, 500, "Buscan trabajo")
	var cands := candidates()
	if cands.is_empty():
		UIKit.label(b, "Hoy no hay nadie buscando empleo.", 30, 40, 16)
	for i in mini(cands.size(), 5):
		var c: Dictionary = cands[i]
		var y := 34 + i * 82
		UIKit.label(b, "%s · %s nivel %d" % [c.get("nombre", "?"), NpcDirector.oficio(c.get("oficio", ""))["nombre"], c.get("nivel", 1)], 30, y, 16)
		UIKit.label(b, "%s · %d monedas al día" % [", ".join(c.get("rasgos", [])), c.get("sueldo", NpcDirector.sueldo_base(int(c.get("nivel", 1))))],
			30, y + 24, 13, UIKit.MUTED)
		marks["turno_dia" if i == 0 else "hire%d" % i] = UIKit.button(b, "Contratar", 320, y + 6, 120, 36, func():
			ui.world.npcs.ask("srv_hire", [String(n.ficha.get("pueblo", "")), i])
			rebuild(), "verde")
