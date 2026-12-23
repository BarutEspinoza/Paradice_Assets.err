# © 2026 Byleem Codex.
class_name InputHints
extends RefCounted
## Ultimo dispositivo usado (teclado/raton o mando). Los textos muestran la tecla o el boton que corresponde.

static var gamepad := false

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
	return "[%s]" % pick(kb, pad)

static func pick(kb: String, pad: String) -> String:
	return pad if gamepad else kb
