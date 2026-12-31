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
const STEP_EDGE := 0.5         # margen en el borde del cuerpo: deja subir rampas sin pasar escalones (>= 0.76 m)
const SOLID_REACH := 1.5       # un obstaculo solo frena si esta a una altura parecida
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
	var can_swim: bool = false    # el agua deja de ser pared (jugadores)
	var floor_fn: Callable         # (x, z, y, suelo) -> suelo contando los bloques construidos
	var deny: Callable             # (x, z) -> true si montado o en barco no se puede pasar

static func _gh(wg: WorldGen, s: State, x: float, z: float) -> float:
	var h := wg.ground_h(x, z)
	return s.floor_fn.call(x, z, s.y, h) if s.floor_fn.is_valid() else h

static func place(wg: WorldGen, s: State, x: float, z: float) -> void:
	s.x = x
	s.z = z
	s.y = wg.ground_h(x, z)
	s.vy = 0.0
	s.grounded = true
	s.apex = s.y

static func _blocked(wg: WorldGen, s: State, px: float, pz: float, limit: float = STEP) -> bool:
	# el agua es pared para quien no nada, salvo que ya esté dentro (se le rompió el hielo)
	if not s.can_swim and wg.liquid(px, pz) and not wg.liquid(s.x, s.z):
		return true
	if s.deny.is_valid() and s.deny.call(px, pz):
		return true
	return _gh(wg, s, px, pz) > s.y + limit

## Empuje para sacar el cuerpo de los obstaculos (cajas redondeadas [cx, cz, medio_x, medio_z, radio]).
## Todo se calcula relativo a la casilla: Vector2 es float32 y lejos del origen redondea varios centimetros.
static func push_out(wg: WorldGen, y: float, x: float, z: float, solids: Callable) -> Vector2:
	if not solids.is_valid():
		return Vector2.ZERO
	var bx := floorf(x)
	var bz := floorf(z)
	var start := Vector2(x - bx, z - bz)
	var p := start
	var list: Array = solids.call(x, z)
	for i in 2:
		for o in list:
			var cx: float = o[0] - bx
			var cz: float = o[1] - bz
			var near := Vector2(clampf(p.x, cx - o[2], cx + o[2]), clampf(p.y, cz - o[3], cz + o[3]))
			var v := p - near
			var need: float = RAD + o[4]
			var dist := v.length()
			if dist >= need:
				continue
			if o.size() > 5:      # bloques: [.., y0, y1], frenan si se cruzan con el cuerpo
				if y + Building.BODY <= o[5] or y >= o[6] - STEP:
					continue
			elif absf(wg.ground_h(o[0], o[1]) - y) > SOLID_REACH:
				continue
			if dist > 0.0001:
				p = near + v / dist * need
			else:            # el centro dentro de la caja: salir por el lado mas cercano
				var d := p - Vector2(cx, cz)
				var ex: float = o[2] + need - absf(d.x)
				var ez: float = o[3] + need - absf(d.y)
				if ex < ez:
					p.x += ex if d.x >= 0.0 else -ex
				else:
					p.y += ez if d.y >= 0.0 else -ez
	return p - start

## Hay una pared (escalon) justo delante en la direccion pedida.
static func wall_ahead(wg: WorldGen, s: State, dir: Vector2) -> bool:
	var u := dir.normalized()
	for d in [RAD + 0.05, RAD + 0.15]:
		if _gh(wg, s, s.x + u.x * d, s.z + u.y * d) - s.y > STEP_EDGE:
			return true
	return false

## Borde de una terraza (un nivel) delante: {"pos": Vector3 donde acaba de pie, "x", "z" (float64)} o vacio. Prueba tambien
## angulos cercanos para que los entrantes del contorno organico no dejen al jugador atascado.
static func ledge_ahead(wg: WorldGen, s: State, dir: Vector2, solids: Callable = Callable()) -> Dictionary:
	for ang in [0.0, 0.35, -0.35, 0.7, -0.7]:
		var r := _ledge_dir(wg, s, dir.normalized().rotated(ang), solids)
		if not r.is_empty():
			return r
	return {}

static func _ledge_dir(wg: WorldGen, s: State, u: Vector2, solids: Callable) -> Dictionary:
	for i in range(1, 8):
		var d := RAD + 0.07 * i
		var gh := _gh(wg, s, s.x + u.x * d, s.z + u.y * d)
		if gh - s.y <= STEP_EDGE:
			continue
		if gh - s.y > LEDGE_MAX:
			return {}
		for depth in [0.35, 0.55, 0.2, 0.75]:
			var tx: float = s.x + u.x * (d + depth)
			var tz: float = s.z + u.y * (d + depth)
			var top := _gh(wg, s, tx, tz)
			if top - s.y > LEDGE_MAX or top - s.y <= STEP or wg.liquid(tx, tz):
				continue
			if push_out(wg, top, tx, tz, solids).length() > 0.01:
				continue
			return {"pos": Vector3(tx, top, tz), "x": tx, "z": tz}
		return {}
	return {}

static func _move(wg: WorldGen, s: State, dx: float, dz: float) -> void:
	# se mira el borde del cuerpo y también el centro: los contornos orgánicos tienen entrantes finos
	if dx != 0.0 and not _blocked(wg, s, s.x + dx + signf(dx) * RAD, s.z, STEP_EDGE) and not _blocked(wg, s, s.x + dx, s.z):
		s.x += dx
	if dz != 0.0 and not _blocked(wg, s, s.x, s.z + dz + signf(dz) * RAD, STEP_EDGE) and not _blocked(wg, s, s.x, s.z + dz):
		s.z += dz

## dir: direccion en el plano; su longitud (0..1) escala la velocidad (stick analogico). speed: m/s a tope.
static func step(wg: WorldGen, s: State, dir: Vector2, jump: bool, dt: float, speed: float = SPEED,
		solids: Callable = Callable()) -> void:
	s.last_damage = 0.0
	var dx := dir.x * speed * dt
	var dz := dir.y * speed * dt
	var x0 := s.x
	var z0 := s.z
	_move(wg, s, dx, dz)
	# atascado en una esquina del contorno: deslizar probando direcciones vecinas
	if (dx != 0.0 or dz != 0.0) and Vector2(s.x - x0, s.z - z0).length() < 0.1 * speed * dt:
		for ang in [0.6, -0.6, 1.1, -1.1]:
			var v := Vector2(dx, dz).rotated(ang) * cos(ang)
			_move(wg, s, v.x, v.y)
			if Vector2(s.x - x0, s.z - z0).length() >= 0.1 * speed * dt:
				break
	var out := push_out(wg, s.y, s.x, s.z, solids)
	if out != Vector2.ZERO:
		if _blocked(wg, s, s.x + out.x, s.z + out.y):
			s.x = x0
			s.z = z0
		else:
			s.x += out.x
			s.z += out.y
	# parche de seguridad: tope duro mas alla del borde (la franja de picos ya lo hace infranqueable)
	if wg.outside(s.x, s.z):
		if wg.gen < 3:      # v1 y v2: disco centrado en el origen, se vuelve al circulo
			var k := (wg.radius - 1.0) / sqrt(s.x * s.x + s.z * s.z)
			s.x *= k
			s.z *= k
		elif not wg.outside(s.x, z0):      # v3 (planos, centro desplazado): se desliza por el eje que quede dentro
			s.z = z0
		elif not wg.outside(x0, s.z):
			s.x = x0
		else:
			s.x = x0
			s.z = z0
	var gh := _gh(wg, s, s.x, s.z)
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
			if fall > SAFE_FALL and not (s.can_swim and wg.liquid(s.x, s.z)):   # el agua amortigua
				s.last_damage = (fall - SAFE_FALL) * DMG_PER_M + 10.0
				s.hp -= s.last_damage
				if s.hp <= 0.0:
					s.hp = 0.0
					s.dead = true
