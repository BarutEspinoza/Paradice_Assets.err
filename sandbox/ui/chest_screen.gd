# © 2026 Byleem Codex.
class_name ChestScreen
extends GamePanel
## Cofre (boceto 11): cofre a la izquierda, lo que llevas a la derecha.

var tile := Vector2i.ZERO

func open_panel() -> void:
	UIKit.sound("cofre_abrir")
	super()

func close_panel() -> void:
	if visible:
		UIKit.sound("cofre_cerrar")
	super()

func box_tile() -> Vector2i:
	return tile

func box_data() -> Dictionary:
	var b: Dictionary = ui.world.get_bld(tile)
	return Slots.box(b.duplicate(true)) if not b.is_empty() else {}

func default_key() -> String:
	return "box0"

func signature() -> String:
	var b := box_data()
	return str([b.get("s"), _inv().get("s"), _inv().get("bag"), held])

func build_content() -> void:
	var b := box_data()
	if b.is_empty():
		return
	var a := UIKit.panel(canvas, 186, 100, 450, 470, "Cofre de madera (%d/%d)" % [Slots.used(b["s"]), Slots.BOX_SIZE])
	for i in Slots.BOX_SIZE:
		slot(a, 51 + (i % 6) * 60, 34 + (i / 6) * 60, "box", i, b["s"][i])
	marks["take_all"] = UIKit.button(a, "Tomar todo", 71, 346, 180, 40, bulk.bind("take_all"), "verde")
	marks["sort"] = UIKit.button(a, "Ordenar", 259, 346, 120, 40, bulk.bind("sort"))
	var p := UIKit.panel(canvas, 648, 100, 450, 470, "Tu mochila")
	draw_bags(p, 47, 48, 260, "Barra rápida", 20.0)
	marks["store_all"] = UIKit.button(p, "Guardar todo", 46, 364, 180, 40, bulk.bind("store_all"), "verde")
	marks["stack"] = UIKit.button(p, "Apilar en cofre", 234, 364, 170, 40, bulk.bind("stack"))
	var d := UIKit.panel(canvas, 190, 590, 904, 76, "", "oscuro")
	var t := "Arrastra para mover · %s paso rápido al otro lado · clic derecho separa la mitad ·\nla barra rápida no entra en «Guardar todo»" % (
		"(X)" if InputHints.gamepad else "Shift+clic")
	UIKit.label(d, t, 20, 18, 14, UIKit.LIGHT, 864, HORIZONTAL_ALIGNMENT_CENTER)
	UIHints.make(canvas, [["Enter", "A", "Coger / dejar"], ["R", "X", "Paso rápido"], ["T", "Y", "Tomar todo"], ["Esc", "B", "Cerrar"]])

func bulk(op: String) -> void:
	held = []
	UIKit.sound("inventario_mover")
	ui.world.eco.ask("srv_box", [tile.x, tile.y, "all", 0, op, 0, false])
	rebuild()

func handle(ev: InputEvent) -> bool:
	var key: int = ev.physical_keycode if ev is InputEventKey and ev.pressed and not ev.echo else 0
	var btn: int = ev.button_index if ev is InputEventJoypadButton and ev.pressed else -1
	if btn == JOY_BUTTON_X or key == KEY_R:
		var f := focused_slot()
		if f != null and f.data != null:
			held = []
			want = _slot_key(f.ref())
			quick_move(f.ref())
			rebuild()
	elif btn == JOY_BUTTON_Y or key == KEY_T:
		bulk("take_all")
	else:
		return false
	return true
