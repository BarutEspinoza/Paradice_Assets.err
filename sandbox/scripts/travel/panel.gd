# © 2026 Byleem Codex.
extends CanvasLayer
## Interfaz del viaje: Y (o «Marcar rumbo» en la carga del barco) elige rumbo y tramo; los demás aceptan o no;
## mientras se viaja queda un aviso con «Parar». Solo habla de rumbos, nunca de coordenadas.

const LABELS := {"2h": "2 horas", "6h": "6 horas", "amanecer": "Hasta el amanecer", "1d": "1 día", "3d": "3 días"}
const RUMBOS := ["norte", "noreste", "este", "sureste", "sur", "suroeste", "oeste", "noroeste"]

var travel: Node
var box: PanelContainer
var info: Label
var _mode := ""           # "" | "rumbo" | "voto" | "viaje"
var _dir := 0

func _ready() -> void:
	layer = 19
	if not InputMap.has_action("viajar"):
		InputMap.add_action("viajar")
		var k := InputEventKey.new()
		k.physical_keycode = KEY_Y
		InputMap.action_add_event("viajar", k)

func modal() -> bool:
	return box != null and _mode != "viaje"

func close() -> void:
	if box != null:
		box.queue_free()
	box = null
	info = null
	_mode = ""

func open() -> void:
	var w: World = travel.world
	if travel.vehicle_of(multiplayer.get_unique_id()).is_empty():
		w.message.emit("Hay que ir a bordo para marcar el rumbo.")
		return
	_build("rumbo", "Marcar rumbo", true)
	var v: VBoxContainer = box.get_child(0)
	var grid := GridContainer.new()
	grid.columns = 4
	v.add_child(grid)
	var group := ButtonGroup.new()
	for i in 8:
		var b := _button(grid, travel.NAMES[i], func(): _dir = i)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == _dir
		if i == _dir:
			b.grab_focus.call_deferred()
	for span in travel.cfg["tramos"]:
		_button(v, "Acelerar: " + LABELS.get(span, span), func():
			close()
			travel.ask("srv_propose", [_dir, span]))
	_button(v, "Cerrar", close)

## El estado del viaje ha cambiado.
func refresh() -> void:
	var s: Dictionary = travel.state
	var me := multiplayer.get_unique_id()
	if s.is_empty():
		if _mode != "rumbo":
			close()
		return
	var head := "Rumbo %s, %s" % [RUMBOS[s["dir"]], LABELS.get(s["span"], s["span"])]
	if s["phase"] == "viaje":
		if _mode != "viaje":
			_build("viaje", head, false)
			_button(box.get_child(0), "Parar [%s]" % InputHints.pick(InputHints.kb("Y"), "B"), func(): travel.ask("srv_stop"))
	elif me in s["yes"]:
		_build("voto", head + "\nEsperando a los demás (%d de %d)." % [s["yes"].size(), s["need"].size()], true)
		_button(box.get_child(0), "Cancelar", func(): travel.ask("srv_stop")).grab_focus.call_deferred()
	else:
		_build("voto", "%s propone acelerar el tiempo.\n%s" % [s["name"], head], true)
		_button(box.get_child(0), "Aceptar", func(): travel.ask("srv_vote", [true])).grab_focus.call_deferred()
		_button(box.get_child(0), "No", func(): travel.ask("srv_vote", [false]))

func _build(mode: String, title: String, centered: bool) -> void:
	close()
	_mode = mode
	box = PanelContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER if centered else Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH if centered else Control.GROW_DIRECTION_END
	add_child(box)
	var v := VBoxContainer.new()
	box.add_child(v)
	info = Label.new()
	info.text = title
	info.set_meta("title", title)
	v.add_child(info)

func _button(to: Container, text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(act)
	to.add_child(b)
	return b

func _process(_delta: float) -> void:
	if _mode == "viaje" and travel.active():
		var min_left := ceili(float(travel.state["left"]))      # 1 s de simulación = 1 min de juego
		info.text = "%s\nQuedan %d h %02d min" % [info.get_meta("title"), min_left / 60, min_left % 60]

func _unhandled_input(ev: InputEvent) -> void:
	if travel.world == null or not travel.world.started:
		return
	if ev.is_action_pressed("viajar"):
		if _mode == "":
			open()
		elif _mode == "rumbo":
			close()
		else:
			travel.ask("srv_stop")
		get_viewport().set_input_as_handled()

func _input(ev: InputEvent) -> void:
	# con mando no hay tecla Y: B para el viaje en marcha
	if _mode == "viaje" and ev is InputEventJoypadButton and ev.is_action_pressed("cancelar"):
		travel.ask("srv_stop")
		get_viewport().set_input_as_handled()
	elif modal() and ev.is_action_pressed("cancelar"):
		if _mode == "rumbo":
			close()
		else:
			travel.ask("srv_stop")
		get_viewport().set_input_as_handled()
