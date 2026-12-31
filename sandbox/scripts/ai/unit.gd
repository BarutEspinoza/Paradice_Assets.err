# © 2026 Byleem Codex.
class_name SquadUnit
extends RefCounted
## Un combatiente para la táctica de grupo: envuelve a una persona (NPC), un enemigo (Enemy) o un jugador.
## Aliados y enemigos se manejan igual; lo que cambia queda aquí.

var node: Node3D
var key := 0
var squad := 0
var side := "aliados"
var role := "apoyo"
var alive_in_world := true

# conocimiento propio (ver SquadBoard): clave -> {pos, seen_at, ready_at, visible}
var known: Dictionary = {}

# decisión
var job := "hold"
var slot := Vector2.ZERO      # su puesto en la formación
var goal := Vector2.ZERO      # adónde va cuando tiene algo concreto que hacer
var run := false
var target := 0              # clave del rival elegido
var think_t := 0.0
var spot_t := 0.0
var spot := Vector2.INF
# golpe o disparo en curso
var action := ""             # "" | "windup" | "recover"
var act_t := 0.0
var shot := false            # el golpe en curso es un disparo
var aim := Vector2.ZERO
var cool := 0.0
var hurt_t := 0.0
var hit_at := -100.0         # cuándo se le vio recibir un golpe
# caídos y rescate
var down_t := 0.0
var rescue := 0              # clave del caído al que atiende
var rescuer := 0             # clave de quien arrastra a este
var help_t := 0.0
# camino
var path: Array = []
var path_to := Vector2i(1 << 30, 0)
var walk_t := randf() * 0.03
var walked := false
var path_at := -100.0
var line_at := 0.0           # ¿se puede ir en recta? (se mira de vez en cuando)
var line_to := Vector2.INF
var direct := false

func setup(p_node: Node3D, p_side: String, p_role: String) -> void:
	node = p_node
	key = p_node.get_instance_id()
	side = p_side
	role = p_role
	goal = pos()
	slot = goal

func is_player() -> bool:
	return node is Player

func is_npc() -> bool:
	return node is NPC

func pos() -> Vector2:
	if node is Player:
		return Vector2(node.px, node.pz)
	return node.combat_pos()

func state() -> String:
	return "" if node is Player else String(node.state)

## Caído: en el suelo, se le puede rescatar; no se le golpea.
func down() -> bool:
	if node is Player:
		return node.hp <= 0.0
	return state() in ["caido", "down"]

func surrendered() -> bool:
	return state() in ["rendido", "surrender"]

## Fuera de combate (nadie le ataca y no hace nada).
func out() -> bool:
	if node is NPC and node.es_nino():
		return true
	return down() or surrendered() or state() == "dead"

func melee_only() -> bool:
	return not role == "arquero"

## Lo propio sí se sabe: fracción de vida que me queda (nunca se usa sobre un rival).
func own_health() -> float:
	if node is NPC:
		return float(node.ficha["necesidades"]["salud"]) / 100.0
	if node is Enemy:
		return node.hp / node.max_hp
	return 1.0

## Lo que cualquiera ve de otro: que cojea o le acaban de dar.
func looks_hurt(now: float) -> bool:
	return down() or state() == "herido" or now - hit_at < 3.0
