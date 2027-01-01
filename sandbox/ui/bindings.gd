# © 2026 Byleem Codex.
class_name Bindings
extends RefCounted
## Controles reasignables. Los de serie salen del InputMap de main.gd; en ajustes solo se guardan los cambios.
## Código: tecla física; botón de mando; gatillo = TRIGGER + eje. Sticks, ratón y teclas fijas no se cambian.

const TRIGGER := 100
## [acción, nombre, nombre de serie en los avisos (teclado), ídem (mando), ¿admite gatillo?]
const LIST := [
	["mov_adelante", "Avanzar", "W", "", true], ["mov_atras", "Retroceder", "S", "", true],
	["mov_izq", "Izquierda", "A", "", true], ["mov_der", "Derecha", "D", "", true],
	["saltar", "Saltar / trepar", "Espacio", "A", true], ["correr", "Correr", "Shift", "L3", false],
	["andar", "Andar", "Z", "", true], ["agacharse", "Agacharse", "Ctrl", "B", true], ["rodar", "Rodar", "R", "R3", true],
	["accion", "Usar / recoger", "F", "X", false], ["atacar", "Atacar", "J", "RT", true], ["bloquear", "Bloquear", "K", "LT", true],
	["inventario", "Inventario", "I", "View", false], ["panel", "Fabricar / estación", "C", "Y", false],
	["equipo", "Apariencia", "Tab", "", false], ["comer", "Comer", "G", "", false], ["mejorar", "Mejorar / desmontar", "U", "Cruceta", false],
	["hot_1", "Barra rápida 1", "1", "", false], ["hot_2", "Barra rápida 2", "2", "", false], ["hot_3", "Barra rápida 3", "3", "", false],
	["rot_izq", "Girar cámara izq.", "Q", "LB", false], ["rot_der", "Girar cámara der.", "E", "RB", false],
	["zoom_mas", "Acercar", "", "", false], ["zoom_menos", "Alejar", "", "", false],
	["mapa", "Mapa", "M", "", false], ["viajar", "Viajar", "Y", "", false], ["ayuda", "Ayuda", "F1", "", false],
	["guardar", "Guardar partida", "F5", "", false], ["orden_reunir", "Orden: reunir", "4", "", false],
	["orden_mantener", "Orden: mantener", "5", "", false], ["orden_replegar", "Orden: replegar", "6", "", false]]
const FIXED_KEYS := {KEY_ESCAPE: "pausa y cerrar", KEY_P: "pausa", KEY_B: "construir", KEY_H: "silbar al caballo",
	KEY_F3: "ayudas de prueba", KEY_F4: "ayudas de prueba", KEY_F11: "pantalla completa"}
const FIXED_PAD := {JOY_BUTTON_START: "pausa", JOY_BUTTON_GUIDE: "el sistema"}
const KEY_LABELS := {KEY_SPACE: "Espacio", KEY_CTRL: "Ctrl", KEY_SHIFT: "Shift", KEY_ALT: "Alt", KEY_UP: "↑", KEY_DOWN: "↓",
	KEY_LEFT: "←", KEY_RIGHT: "→", KEY_ENTER: "Intro", KEY_BACKSPACE: "Borrar", KEY_DELETE: "Supr", KEY_PAGEUP: "RePág",
	KEY_PAGEDOWN: "AvPág", KEY_INSERT: "Ins", KEY_HOME: "Inicio", KEY_END: "Fin", KEY_CAPSLOCK: "BloqMayús"}
const PAD_LABELS := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 5: "Guide", 6: "Start", 7: "L3", 8: "R3", 9: "LB", 10: "RB",
	11: "Cruceta ↑", 12: "Cruceta ↓", 13: "Cruceta ←", 14: "Cruceta →", 104: "LT", 105: "RT"}

static var _defaults: Dictionary = {}

static func info(a: String) -> Array:
	for r in LIST:
		if r[0] == a:
			return r
	return []

static func _code(ev: InputEvent, dev: String) -> int:
	if dev == "teclado":
		return (ev as InputEventKey).physical_keycode if ev is InputEventKey else -1
	if ev is InputEventJoypadButton:
		return (ev as InputEventJoypadButton).button_index
	if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis >= JOY_AXIS_TRIGGER_LEFT:
		return TRIGGER + (ev as InputEventJoypadMotion).axis
	return -1

static func _event(code: int, dev: String) -> InputEvent:
	if dev == "teclado":
		var k := InputEventKey.new()
		k.physical_keycode = code
		return k
	if code >= TRIGGER:
		var m := InputEventJoypadMotion.new()
		m.axis = code - TRIGGER
		m.axis_value = 1.0
		return m
	var b := InputEventJoypadButton.new()
	b.button_index = code
	return b

## Se llama con el InputMap de serie ya creado, antes de aplicar ningún cambio.
static func capture_defaults() -> void:
	if not _defaults.is_empty():
		return
	for r in LIST:
		var d := {"teclado": [], "mando": []}
		for ev in InputMap.action_get_events(r[0]):
			for dev in d:
				var c := _code(ev, dev)
				if c >= 0:
					d[dev].append(c)
		_defaults[r[0]] = d

static func codes(a: String, dev: String) -> Array:
	var over: Dictionary = Settings.data["controles"].get(dev, {})
	if over.has(a):
		return [] if int(over[a]) < 0 else [int(over[a])]
	return (_defaults.get(a, {}).get(dev, []) as Array).duplicate()

## Lleva al InputMap los controles de serie con los cambios de ajustes, y actualiza los avisos.
static func apply() -> void:
	capture_defaults()
	InputHints.kb_map = {}
	InputHints.pad_map = {}
	for r in LIST:
		var a: String = r[0]
		for ev in InputMap.action_get_events(a):
			if _code(ev, "teclado") >= 0 or _code(ev, "mando") >= 0:
				InputMap.action_erase_event(a, ev)
		for dev in ["teclado", "mando"]:
			for c in codes(a, dev):
				InputMap.action_add_event(a, _event(c, dev))
		if Settings.data["controles"]["teclado"].has(a) and r[2] != "":
			InputHints.kb_map[r[2]] = kb_label(a)
		if Settings.data["controles"]["mando"].has(a) and r[3] != "":
			InputHints.pad_map[r[3]] = pad_label(a)
			if a == "mejorar":
				InputHints.pad_map["↑"] = pad_label(a)

static func key_name(code: int) -> String:
	if KEY_LABELS.has(code):
		return KEY_LABELS[code]
	return OS.get_keycode_string(code)

static func pad_name(code: int) -> String:
	return PAD_LABELS.get(code, "Botón %d" % code)

static func kb_label(a: String) -> String:
	var c := codes(a, "teclado")
	return "sin tecla" if c.is_empty() else key_name(c[0])

static func pad_label(a: String) -> String:
	var c := codes(a, "mando")
	return "sin botón" if c.is_empty() else pad_name(c[0])

## Texto de la casilla de la pantalla de controles.
static func cell(a: String, dev: String) -> String:
	var names := codes(a, dev).map(func(c): return key_name(c) if dev == "teclado" else pad_name(c))
	if dev == "mando" and a.begins_with("mov_"):
		names.push_front("Stick izq.")
	return "—" if names.is_empty() else " / ".join(names)

static func _other(a: String, dev: String, code: int) -> String:
	for r in LIST:
		if r[0] != a and code in codes(r[0], dev):
			return r[0]
	return ""

## {"error": motivo por el que no se puede, "choca": acción que ya usa ese control}
static func check(a: String, dev: String, code: int) -> Dictionary:
	var fixed: Dictionary = FIXED_KEYS if dev == "teclado" else FIXED_PAD
	var name := key_name(code) if dev == "teclado" else pad_name(code)
	if fixed.has(code):
		return {"error": "%s está reservado para %s." % [name, fixed[code]], "choca": ""}
	var other := _other(a, dev, code)
	var gives: Array = codes(a, dev)
	if dev == "mando" and code >= TRIGGER and not info(a)[4]:
		return {"error": "%s no se puede poner en un gatillo." % info(a)[1], "choca": other}
	if other != "" and not info(other)[4] and not gives.is_empty() and int(gives[0]) >= TRIGGER:
		return {"error": "No se puede intercambiar: %s quedaría en un gatillo." % info(other)[1], "choca": other}
	return {"error": "", "choca": other}

## Asigna el control. Si otra acción lo usaba, las dos se intercambian (nunca queda repetido).
static func assign(a: String, dev: String, code: int) -> bool:
	var c := check(a, dev, code)
	if c["error"] != "":
		return false
	var old := codes(a, dev)
	Settings.data["controles"][dev][a] = code
	if c["choca"] != "":
		Settings.data["controles"][dev][c["choca"]] = -1 if old.is_empty() else int(old[0])
	apply()
	return true

static func reset() -> void:
	Settings.data["controles"] = {"teclado": {}, "mando": {}}
	apply()
