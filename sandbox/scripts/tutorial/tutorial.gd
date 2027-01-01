# © 2026 Byleem Codex.
extends Control
## Tutorial de la primera noche (etapa 10, carril 10-B). Es solo del jugador de este equipo: no manda nada por la
## red ni toca el mundo. Cada paso avanza al hacer la acción. El progreso va en los ajustes (Settings "tutorial").
## Textos en data/tutorial.json. El aviso va a la izquierda (o abajo con un panel abierto), nunca en el centro.

const DATA := "res://data/tutorial.json"
const WIDTH := 330.0
const TOP := 142.0             # debajo de corazones, comida y aguante
const WALK_M := 5.0
const FINAL_S := 12.0

var main: Node
## Solo en el juego con menú: las pruebas y herramientas que entran directas no lo ven (salvo que lo activen).
var here := false
var steps: Array = []
var final_text: Dictionary = {}
var box: PanelContainer
var title_lbl: Label
var body_lbl: Label
var foot_lbl: Label
var _seen: Dictionary = {}     # acciones hechas desde que empezó esta vuelta
var _walked := 0.0
var _base: Dictionary = {}     # construcciones propias que ya había al repetir
var _player: Player
var _last := Vector2.ZERO
var _in_bed := false
var _time := -1.0
var _final_t := 0.0

func setup(p_main: Node) -> void:
	main = p_main
	here = main.show_menu
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	steps = d["pasos"]
	final_text = d["final"]
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box = main.hud._panel(0.8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v)
	title_lbl = _line(v, Color(1.0, 0.85, 0.4))
	body_lbl = _line(v, UIKit.LIGHT)
	foot_lbl = _line(v, Color(UIKit.LIGHT, 0.7))
	box.visible = false
	main.world.consumed.connect(func(_item): _did("comer"))

func _line(parent: Node, color: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

# ------------------------------------------------------------------ estado (ajustes del jugador)
func state() -> Dictionary:
	return Settings.data["tutorial"]

## Hay un tutorial en marcha para este jugador.
func running() -> bool:
	return here and state()["activo"] and not state()["terminado"]

## Número del paso en curso (0 = el primero).
func index() -> int:
	for i in steps.size():
		if steps[i]["id"] == state()["paso"]:
			return i
	return 0

func step_id() -> String:
	return steps[index()]["id"]

func skip_step() -> void:
	if running():
		_advance()

## Saltar el tutorial entero.
func skip_all() -> void:
	state()["terminado"] = true
	state()["paso"] = ""
	_final_t = 0.0
	Settings.save_file()

func set_enabled(on: bool) -> void:
	state()["activo"] = on
	_final_t = 0.0
	Settings.save_file()

## Empieza de cero; lo que ya esté construido no cuenta.
func restart() -> void:
	var s := state()
	s["activo"] = true
	s["terminado"] = false
	s["paso"] = ""
	s["repetido"] = true
	_reset_run()
	Settings.save_file()

func _reset_run() -> void:
	_seen = {}
	_walked = 0.0
	_base = {}
	_in_bed = false
	_final_t = 0.0
	_player = null

# ------------------------------------------------------------------ acciones del jugador
## Avisos del juego principal (main.gd).
func note(what: String) -> void:
	if what != "cama" or not running():
		return
	var h: float = main.world.hora
	if h >= RestNet.SLEEP_FROM or h < RestNet.SLEEP_TO:
		_in_bed = true        # cuenta cuando amanezca
	else:
		_did("dormir")

func _did(what: String) -> void:
	if running():
		_seen[what] = true

func _watch(p: Player) -> void:
	_player = p
	_last = Vector2(p.px, p.pz)
	if not p.swung.is_connected(_on_swung):
		p.swung.connect(_on_swung)
		p.shot.connect(_on_swung.bind(false))

func _on_swung(_heavy: bool) -> void:
	_did("atacar")

## Construcciones de este jugador de un tipo.
func _mine(type: String) -> int:
	var n := 0
	var me: int = main.multiplayer.get_unique_id()
	for e in main.world.all_buildings():
		var b: Dictionary = e[1]
		if b["type"] == type and (b.get("owner", 0) == me or b.get("owner_name", "") == main.my_name):
			n += 1
	return n

func _built(type: String) -> bool:
	return _mine(type) > int(_base.get(type, 0))

func _has(item: String, n: int = 1) -> bool:
	return Inv.count(main.world.my_inv, item) >= n

func _done(id: String) -> bool:
	match id:
		"mover":
			return _walked >= WALK_M
		"madera":
			return _has("tronco", 4) or _has("tablones", 8) or _has("mesa_trabajo") or _built("mesa_trabajo")
		"tablones":
			return _has("tablones", 8) or _has("mesa_trabajo") or _built("mesa_trabajo")
		"mesa":
			return _built("mesa_trabajo")
		"arbustos":
			return _has("fibra", 15) or _has("cama") or _built("cama")
		"comer":
			return _seen.has("comer")
		"defensa":
			return _seen.has("atacar") and _seen.has("bloquear")
		"cama":
			return _built("cama")
		"dormir":
			return _seen.has("dormir")
		"ayuda":
			return main.hud.help_lbl.visible
	return false

func _advance() -> void:
	var i := index() + 1
	if i >= steps.size():
		state()["terminado"] = true
		state()["paso"] = ""
		_final_t = FINAL_S
	else:
		state()["paso"] = steps[i]["id"]
		main.hud.push_message("Tutorial: ¡bien! Ahora: %s" % steps[i]["titulo"])
	Settings.save_file()

# ------------------------------------------------------------------ bucle y aviso
func _process(delta: float) -> void:
	# al salir al menú el jugador se libera antes de que main lo olvide
	var p: Player = main.local_player if is_instance_valid(main.local_player) else null
	if not here or not main.playing or p == null or not main.world.started or not main.world.my_inv.has("s"):
		box.visible = false
		_player = null
		_time = -1.0
		return
	if running():
		_track(p)
		if _done(step_id()):
			_advance()
	_show(delta)

func _track(p: Player) -> void:
	if p != _player:
		_watch(p)
		_base = {}
		if state()["repetido"]:
			for t in ["mesa_trabajo", "cama"]:
				_base[t] = _mine(t)
	var now := Vector2(p.px, p.pz)
	var d := now.distance_to(_last)
	if d < 2.0:               # un traslado no es caminar
		_walked += d
	_last = now
	if p.anim.begins_with("block"):
		_did("bloquear")
	# dormir salta la noche de golpe
	var t: float = main.world.game_time
	if _in_bed and _time >= 0.0 and t - _time > 30.0:
		_in_bed = false
		_did("dormir")
	_time = t

## Cambia {accion} por la tecla o el botón asignado en el dispositivo en uso.
func fill(text: String) -> String:
	for r in Bindings.LIST:
		var a: String = r[0]
		if "{%s}" % a in text:
			text = text.replace("{%s}" % a, "[%s]" % (Bindings.pad_label(a) if InputHints.gamepad else Bindings.kb_label(a)))
	return text

func _panel_open() -> bool:
	return main.ui.any_open() or main.world.boats.panel_open() or main.world.voyage.panel_open()

func _show(delta: float) -> void:
	var hud: HUD = main.hud
	var hidden: bool = hud.pause_box.visible or hud.help_lbl.visible or hud.mapa.visible
	var over: bool = _final_t > 0.0 and state()["terminado"] and state()["activo"]
	box.visible = (running() or over) and not hidden
	if not box.visible:
		return
	var open := _panel_open()
	if over:
		_final_t -= delta
		title_lbl.text = final_text["titulo"]
		body_lbl.text = final_text["texto"]
	else:
		var s: Dictionary = steps[index()]
		title_lbl.text = "Tutorial %d/%d: %s" % [index() + 1, steps.size(), s["titulo"]]
		body_lbl.text = fill(s["corto"] if open else s["mando" if InputHints.gamepad else "teclado"])
	title_lbl.visible = not open
	foot_lbl.visible = not open and not over
	foot_lbl.text = "Saltar: pausa %s" % InputHints.pick("[Esc]", "[Start]")
	for l in [title_lbl, body_lbl, foot_lbl]:
		l.add_theme_font_size_override("font_size", UIKit.ts(15 if l == body_lbl else 14))
	# con un panel abierto, una línea en la franja libre de abajo; si no, columna a la izquierda
	var w := minf(760.0, size.x - 32.0) if open else WIDTH * minf(Settings.text_scale(), 1.25)
	body_lbl.custom_minimum_size.x = w - 28.0
	box.size = Vector2(w, 0.0)
	box.position = Vector2((size.x - w) / 2.0, size.y - box.size.y - 36.0).round() if open else Vector2(16.0, TOP)
