# © 2026 Byleem Codex.
class_name Occlusion
extends RefCounted
## Props que quedan delante del jugador local se transparentan para que no lo tapen (también nadando).

const ALPHA := 0.35
const SPEED := 5.0            # opacidad por segundo
const PLAYER_H := 1.6         # alto aproximado del jugador en pantalla (m)
const PLAYER_HW := 0.35
const MIN_H := 0.9            # lo más bajo que esto no tapa (flores, piedras)
const THROUGH := 0.45         # fracción del jugador que debe seguir viéndose aunque se apilen varios

static var _frame := -1
static var _now := 0          # props que tapan en este fotograma
static var _last := 1         # y en el anterior

## Opacidad de cada prop cuando hay `n` delante: 35 %, o menos si apilados lo seguirían tapando (bosque denso).
static func alpha_for(n: int) -> float:
	return minf(ALPHA, 1.0 - pow(THROUGH, 1.0 / maxi(n, 1)))

## `rel`: posición del prop menos la del jugador (escena). `half_w`, `h`: medio ancho y alto del dibujo (m).
static func covers(rel: Vector3, half_w: float, h: float, cam_yaw: float, pitch: float) -> bool:
	if h < MIN_H:
		return false
	var depth := rel.x * sin(cam_yaw) + rel.z * cos(cam_yaw)       # + hacia la cámara
	if depth < 0.15:
		return false
	var lat := rel.x * cos(cam_yaw) - rel.z * sin(cam_yaw)
	if absf(lat) > half_w + PLAYER_HW:
		return false
	var base := rel.y * cos(pitch) - depth * sin(pitch)            # pie del prop en pantalla, respecto a los pies
	return base < PLAYER_H * 0.8 and base + h > 0.3

static func apply(a: SpriteActor, players: Node, local_id: int, cam_yaw: float, delta: float) -> void:
	if players == null or not a.is_inside_tree():
		return
	var p: Node3D = players.get_node_or_null(str(local_id))
	if p == null:
		return
	if Engine.get_process_frames() != _frame:
		_frame = Engine.get_process_frames()
		_last = _now
		_now = 0
	var rel := a.global_position - p.global_position
	var target := 1.0
	if absf(rel.x) < 14.0 and absf(rel.z) < 14.0:
		var an: Array = a.info.get("anchor_px", [float(a.info["frame_w"]) / 2.0, a.info["frame_h"]])
		var sz: Array = a.info.get("size_m", [1.0])
		if covers(rel, float(sz[0]) * 0.42, float(an[1]) * a.spr.pixel_size, cam_yaw, deg_to_rad(PackDB.get_instance().pitch_deg)):
			_now += 1
			target = alpha_for(_last)
	if a.see_alpha != target:
		a.set_see_alpha(move_toward(a.see_alpha, target, SPEED * delta))
