# © 2026 Byleem Codex.
class_name Globo
extends RefCounted
## Un paso fijo de un globo (autoridad del anfitrión). Todo lo aleatorio sale de la semilla, la nave y el
## número de paso: avanzar de golpe o paso a paso da lo mismo. Su dibujo está en air/arte.gd.

static func level_of(h: float) -> int:
	return 0 if h <= 0.0 else clampi(roundi(h), 1, 3)

static func _roll(air: Aire, c: Dictionary, k: int, salt: String) -> float:
	return Weather._rand([air.world.seed_value, c["id"], k, salt])

static func _damage(c: Dictionary, n: float) -> void:
	c["tela"] = maxf(0.0, float(c["tela"]) - n)

## `k`: número de paso; cubre el tiempo [k·dt, (k+1)·dt].
static func step(air: Aire, c: Dictionary, k: int, dt: float) -> void:
	var w := air.world
	var data: Dictionary = Aire.data
	var cfg: Dictionary = data["globos"][c["kind"]]
	var t := k * dt
	var h := float(c["h"])
	var goal: int = c["goal"]
	c["vh"] = 0.0
	c["vel"] = Vector2.ZERO
	var lift := float(c["fuel"]) > 0.0 and float(c["tela"]) > 0.0
	if goal > 0 and float(c["tela"]) < float(data["tela_minima_para_subir"]):
		goal = 1
	if c["moored"]:
		if goal <= 0 or not lift:
			return
		c["moored"] = false
		air.dirty = true
	var storm_tick := k % maxi(int(round(float(data["tormenta"]["cada_s"]) / dt)), 1) == 0
	# ------------------------------------------------ altura
	var target := float(goal) if lift else 0.0
	var nh := h
	if target > h:
		nh = minf(target, h + float(data["subida_niveles_s"]) * dt)
		c["fuel"] = maxf(0.0, float(c["fuel"]) - float(cfg["carbon_subir_s"]) * dt)
	elif h > 0.0:
		var rate := float(data["bajada_niveles_s"]) if lift else float(data["caida_sin_carbon_s"])
		nh = maxf(target, h - rate * dt)
		c["fuel"] = maxf(0.0, float(c["fuel"]) - float(cfg["carbon_mantener_s"]) * dt)
	if h <= 0.0 and nh <= 0.0:
		if storm_tick and Viento.state(w, c["pos"], t) == "tormenta" and _roll(air, c, k, "suelo") < float(data["tormenta"]["p_suelo"]):
			_damage(c, float(data["tormenta"]["suelo"]))
			air.tell(c, "La tormenta zarandea el globo: amárralo a un mástil.")
		return
	# ------------------------------------------------ viento, mástil y tormenta
	var pos: Vector2 = c["pos"]
	var vel := Viento.at(w, data, pos, maxi(level_of(nh), 1), t)
	var storm := Viento.state(w, pos, t) == "tormenta"
	if storm:
		var slot := int(t / float(data["tormenta"]["cada_s"]))
		vel += Vector2.from_angle(TAU * Weather._rand([w.seed_value, c["id"], slot, "desvio"])) * float(data["tormenta"]["desvio_ms"])
		if storm_tick:
			if _roll(air, c, k, "tela") < float(data["tormenta"]["p_tela"]):
				_damage(c, float(data["tormenta"]["tela"]))
				air.tell(c, "La tormenta rasga la tela.")
			if _roll(air, c, k, "rayo") < float(data["tormenta"]["p_rayo"]):
				_damage(c, float(data["tormenta"]["rayo"]))
				air.tell(c, "¡Un rayo en el globo! La tela se quema.")
	var mast: Variant = null
	if int(c["goal"]) == 0 and nh <= 1.0:
		mast = air.mast_near(pos, float(data["mastil"]["atrae_m"]))
	if mast != null:
		var to: Vector2 = pos.move_toward(mast, float(data["mastil"]["tiron_ms"]) * dt)
		vel = (to - pos) / dt
	var next := pos + vel * dt
	if w.wg.outside(next.x, next.y):
		next = pos
		vel = Vector2.ZERO
	# ------------------------------------------------ tocar tierra
	if nh <= 0.0:
		if mast != null and next.distance_to(mast) < 0.05:
			c["pos"] = mast
			c["h"] = 0.0
			c["vh"] = 0.0
			c["moored"] = true
			air.dirty = true
			air.tell(c, "Globo amarrado al mástil.")
			return
		var spot: Variant = null if mast != null else Boats.safe_spot(w, next, w.wg.ground_h(next.x, next.y), float(data["aterrizaje"]["claro_m"]), 0)
		if spot != null:
			c["pos"] = spot
			c["h"] = 0.0
			c["vh"] = 0.0
			air.dirty = true
			var land: Dictionary = data["aterrizaje"]
			if _roll(air, c, k, "posar") < float(land["riesgo"]):
				_damage(c, lerpf(float(land["dano_min"]), float(land["dano_max"]), _roll(air, c, k, "dano")))
				air.tell(c, "Os habéis posado sin mástil: la tela se ha rasgado un poco.")
			else:
				air.tell(c, "Habéis tocado tierra.")
			return
		nh = 0.05          # sin claro (agua, bosque): flota a ras y sigue hasta encontrarlo
	c["pos"] = next
	c["vel"] = vel
	c["vh"] = (nh - h) / dt
	c["h"] = nh

# ------------------------------------------------------------------ dibujo
## Textura del globo visto de lado; `fuego` 1 o 2 = quemador encendido.
static func art(kind: String, fuego: int = 0) -> Texture2D:
	return AireArte.globo(kind, fuego)
