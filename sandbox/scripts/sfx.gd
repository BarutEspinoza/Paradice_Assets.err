# © 2026 Byleem Codex.
class_name Sfx
extends RefCounted
## Acceso al autoload "Sonido" desde los guiones del juego: con `godot -s` (pruebas) los guiones se compilan antes
## de que exista el identificador global del autoload, así que los ganchos pasan por aquí.

static func n() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Sonido")
