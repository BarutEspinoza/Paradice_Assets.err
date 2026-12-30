# © 2026 Byleem Codex.
class_name Lights
extends Node
## Luz y oscuridad (hijo de World). Contrato: is_lit(pos) = ¿hay una luz colocada que alcance esa posición (x, z)?

var world: World

func is_lit(_pos: Vector2) -> bool:
	return false
