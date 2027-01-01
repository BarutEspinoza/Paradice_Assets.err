# © 2026 Byleem Codex.
class_name InputHints
extends RefCounted
## Ultimo dispositivo usado (teclado/raton o mando). Los textos muestran la tecla o el boton que corresponde.

static var gamepad := false
## Teclas y botones reasignados: nombre de serie en los avisos -> nombre actual (los rellena Bindings.apply).
static var kb_map: Dictionary = {}
static var pad_map: Dictionary = {}

## Llamar desde _input: marca el dispositivo segun el ultimo evento real del usuario.
static func observe(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton and ev.is_pressed():
		gamepad = true
	elif ev is InputEventJoypadMotion and absf((ev as InputEventJoypadMotion).axis_value) > 0.5:
		gamepad = true
	elif (ev is InputEventKey or ev is InputEventMouseButton) and ev.is_pressed():
		gamepad = false

## "[F]" con teclado o "[X]" con mando.
static func tag(kb: String, pad: String) -> String:
	return "[%s]" % pick(InputHints.kb(kb), pad if kb.begins_with("Esc") else InputHints.btn(pad))

## Nombre actual de una tecla o de un botón dado su nombre de serie ("Clic / F", "W/S").
static func kb(label: String) -> String:
	return _tr(label, kb_map)

static func btn(label: String) -> String:
	return _tr(label, pad_map)

static func _tr(label: String, map: Dictionary) -> String:
	for sep in [" / ", "/"]:
		if sep in label:
			return sep.join(Array(label.split(sep)).map(func(t): return map.get(t, t)))
	return map.get(label, label)

static func pick(kb: String, pad: String) -> String:
	return pad if gamepad else kb
