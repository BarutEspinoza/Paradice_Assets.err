# © 2026 Byleem Codex.
class_name CreditsScreen
extends GamePanel
## Créditos al encender el Gran Faro. Se cierran cuando se quiera: el mundo sigue.

const SPEED := 28.0
const TEXT := """PARADICE

El Gran Faro está encendido.

Un juego de
Byleem Codex

Hecho con Godot Engine

Gracias a quienes trajeron piedra,
a quienes trabajaron en la obra
y a quienes os apoyaron.

El mundo sigue.
La luz se queda."""

var _roll: Label
var _y := 0.0

func signature() -> String:
	return "creditos"

func default_key() -> String:
	return "go"

func open_panel() -> void:
	_y = 0.0
	super()

func build_content() -> void:
	var a := UIKit.panel(canvas, 340, 60, 600, 600, "Créditos", "oscuro")
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.add_child(clip)
	UIKit.at(clip, 20, 40, 560, 480)
	_roll = UIKit.label(clip, TEXT, 0, 480, 20, UIKit.LIGHT, 560, HORIZONTAL_ALIGNMENT_CENTER)
	marks["go"] = UIKit.button(a, "Seguir jugando", 190, 540, 220, 40, close_panel, "verde")

func _process(delta: float) -> void:
	super(delta)
	if visible and _roll != null and is_instance_valid(_roll):
		_y += delta * SPEED
		_roll.position.y = maxf(480.0 - _y, 40.0)
