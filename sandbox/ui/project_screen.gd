# © 2026 Byleem Codex.
class_name ProjectScreen
extends GamePanel
## El Gran Faro: fase, lo que falta y el botón de entregar. Todo se pide al anfitrión (world.project).

func default_key() -> String:
	return "act"

func signature() -> String:
	var s := ui.world.project.state
	return str([s.get("phase", -1), s.get("given", {}), int(s.get("work", 0.0)), s.get("view", {}), ui.world.my_inv])

func _ask(m: String) -> void:
	UIKit.sound("inventario_mover")
	ui.world.project.ask(m)
	rebuild()

func build_content() -> void:
	var pr := ui.world.project
	var a := UIKit.panel(canvas, 340, 70, 600, 580, "Gran Faro")
	if not pr.founded():
		UIKit.label(a, "La torre de piedra puede sostener el Gran Faro. La campana se queda donde está.", 30, 40, 17, UIKit.INK, 540)
		marks["act"] = UIKit.button(a, "Poner la primera piedra", 160, 520, 280, 40, _ask.bind("srv_found"), "verde")
		return
	if pr.lit():
		UIKit.label(a, "El Gran Faro brilla. En su cima pueden amarrar los dirigibles.", 30, 40, 17, UIKit.INK, 540)
		marks["act"] = UIKit.button(a, "Ver los créditos", 190, 520, 220, 40, ui.open_credits)
		return
	var f := pr.current()
	UIKit.label(a, "Fase %d de %d: %s" % [pr.phase() + 1, Proyecto.phases().size(), f["nombre"]], 30, 34, 19)
	var inv := Inv.norm(ui.world.my_inv.duplicate(true))
	var i := 0
	for item in f["materiales"]:
		var done := pr.given(item) >= pr.need(item)
		UIKit.label(a, "%s: %d/%d · llevas %d" % [Economy.name_of(item), pr.given(item), pr.need(item), Inv.count(inv, item)],
			30 + (i % 2) * 280, 70 + (i / 2) * 30, 14, UIKit.MUTED if done else UIKit.INK)
		i += 1
	var y := 80 + ((i + 1) / 2) * 30
	var view := pr.summary()
	UIKit.label(a, "Trabajo de tu gente: %d/%d (%d trabajando cerca)" % [int(pr.state["work"]), int(f["trabajo"]), view["gente"]], 30, y, 16)
	if int(f["apoyos"]) > 0:
		var names: Array = view["apoyos"]
		UIKit.label(a, "Apoyo de otros: %d/%d %s" % [names.size(), int(f["apoyos"]), ", ".join(names)], 30, y + 30, 16, UIKit.INK, 540)
	marks["act"] = UIKit.button(a, "Entregar lo que llevo", 160, 520, 280, 40, _ask.bind("srv_give"), "verde")
	UIHints.make(canvas, [["Enter", "A", "Elegir"], ["Esc", "B", "Cerrar"]])
