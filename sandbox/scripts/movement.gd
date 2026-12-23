# © 2026 Byleem Codex.
class_name Movement
extends RefCounted
## Cinematica de personaje sobre el campo de alturas del mundo (sin colisionadores fisicos).
## Pura y determinista: la usan el jugador y las pruebas sin cabeza.

const SPEED := 4.2             # andar a tope (m/s)
const RUN_SPEED := 6.8         # correr (m/s)
const GRAV := 18.0
const JUMP_V := 6.5            # apice ~1.17 m: sube 1 nivel, no 2
const STEP := 0.3              # desnivel que se sube andando (rampas)
const LEDGE_MAX := 1.45        # desnivel maximo que se trepa (un nivel de terraza mas la ondulacion)
const RAD := 0.25
const SAFE_FALL := 3.35        # metros; mas de 3 niveles hace dano (cada desnivel ondula +-0.24 m)
const DMG_PER_M := 25.0

class State extends RefCounted:
	var x: float = 0.0
	var z: float = 0.0
	var y: float = 0.0
	var vy: float = 0.0
	var grounded: bool = true
	var apex: float = 0.0
	var hp: float = 100.0
	var last_damage: float = 0.0
	var dead: bool = false

static func place(wg: WorldGen, s: State, x: float, z: float) -> void:
	s.x = x
	s.z = z
	s.y = wg.ground_h(x, z)
	s.vy = 0.0
	s.grounded = true
	s.apex = s.y

static func _blocked(wg: WorldGen, s: State, px: float, pz: float) -> bool:
	if wg.tile_is_water(px, pz):
		return true
	return wg.ground_h(px, pz) > s.y + STEP

## Borde de una terraza (un nivel) justo delante: {"pos": Vector3 donde acaba de pie} o vacio.
static func ledge_ahead(wg: WorldGen, s: State, dir: Vector2) -> Dictionary:
	var u := dir.normalized()
	for i in range(1, 8):
		var d := RAD + 0.07 * i
		var gh := wg.ground_h(s.x + u.x * d, s.z + u.y * d)
		if gh - s.y <= STEP:
			continue
		var tx := s.x + u.x * (d + 0.35)
		var tz := s.z + u.y * (d + 0.35)
		var top := wg.ground_h(tx, tz)
		if gh - s.y > LEDGE_MAX or top - s.y > LEDGE_MAX or top - s.y <= STEP or wg.tile_is_water(tx, tz):
			return {}
		return {"pos": Vector3(tx, top, tz)}
	return {}

## dir: direccion en el plano; su longitud (0..1) escala la velocidad (stick analogico). speed: m/s a tope.
static func step(wg: WorldGen, s: State, dir: Vector2, jump: bool, dt: float, speed: float = SPEED) -> void:
	s.last_damage = 0.0
	var dx := dir.x * speed * dt
	var dz := dir.y * speed * dt
	# se mira el borde del cuerpo y también el centro: los contornos orgánicos tienen entrantes finos
	if dx != 0.0 and not _blocked(wg, s, s.x + dx + signf(dx) * RAD, s.z) and not _blocked(wg, s, s.x + dx, s.z):
		s.x += dx
	if dz != 0.0 and not _blocked(wg, s, s.x, s.z + dz + signf(dz) * RAD) and not _blocked(wg, s, s.x, s.z + dz):
		s.z += dz
	# parche de seguridad: tope duro mas alla del radio (la franja de picos ya lo hace infranqueable)
	var d := sqrt(s.x * s.x + s.z * s.z)
	if d > wg.radius - 1.0:
		var k := (wg.radius - 1.0) / d
		s.x *= k
		s.z *= k
	var gh := wg.ground_h(s.x, s.z)
	if s.grounded:
		if jump:
			s.vy = JUMP_V
			s.grounded = false
			s.apex = s.y
		elif s.y - gh <= 0.35:
			s.y = gh
		else:
			s.grounded = false
			s.vy = 0.0
			s.apex = s.y
	if not s.grounded:
		s.vy -= GRAV * dt
		s.y += s.vy * dt
		s.apex = maxf(s.apex, s.y)
		if s.y <= gh and s.vy <= 0.0:
			var fall := s.apex - gh
			s.y = gh
			s.vy = 0.0
			s.grounded = true
			s.apex = gh
			if fall > SAFE_FALL:
				s.last_damage = (fall - SAFE_FALL) * DMG_PER_M + 10.0
				s.hp -= s.last_damage
				if s.hp <= 0.0:
					s.hp = 0.0
					s.dead = true
