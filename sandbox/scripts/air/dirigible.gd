# © 2026 Byleem Codex.
class_name Dirigible
extends RefCounted
## Dirigibles (etapa 8, carril 8-B): otra `kind` de world.air. Casco x reparto (data/aeronaves.json), tripulación
## NPC que mueve las hélices, gas de pantano ("fuel") y anclaje en el aire. Sin tripulación o sin gas no avanza.
## El paso es fijo y determinista, como el del globo: avanzar de golpe o paso a paso da lo mismo.
## Las personas embarcadas salen de world.npcs y viven en la nave ("npc" tripulación, "troop" tropa o pasaje):
## cada una está en un único sitio y se guarda con la clave `air`.

const TYPES := ["carguero", "pasaje", "asalto", "explorador"]
const TINT := {"carguero": Color("a8743a"), "pasaje": Color("3a78a8"), "asalto": Color("9a2e28"), "explorador": Color("4a8a4a")}

static var _art: Dictionary = {}

static func is_kind(kind: String) -> bool:
	return Aire.data["dirigibles"].has(kind)

static func is_ship(c: Dictionary) -> bool:
	return is_kind(c.get("kind", ""))

## Casco y reparto en una sola tabla, con las mismas claves que usa un globo.
static func cfg(kind: String, tipo: String) -> Dictionary:
	var hull: Dictionary = Aire.data["dirigibles"][kind]
	var res: Dictionary = hull["tipos"][tipo].duplicate()
	for k in ["nombre", "personas", "alto_m", "gas_max", "gas_mantener_s", "gas_avanzar_s", "gas_subir_s"]:
		res[k] = hull[k]
	res["huecos"] = 0
	return res

static func heading(i: int) -> Vector2:
	return Vector2.UP.rotated(posmod(i, 8) * PI / 4.0)      # los mismos rumbos que el viaje: norte = -z

## Campos propios, al botar la nave.
static func setup(c: Dictionary) -> void:
	c.merge({"tipo": "carguero", "rumbo": 0, "marcha": false, "anchored": false, "busy": false,
		"npc": [], "troop": [], "npc_n": 0, "troop_n": 0})

## Fracción de la velocidad que dan sus tripulantes (0 = no avanza).
static func crew_power(c: Dictionary) -> float:
	return clampf(float(c["npc_n"]) / maxf(1.0, float(cfg(c["kind"], c["tipo"])["tripulacion"])), 0.0, 1.0)

static func step(air: Aire, c: Dictionary, k: int, dt: float) -> void:
	var w := air.world
	var data: Dictionary = Aire.data
	var conf := cfg(c["kind"], c["tipo"])
	var t := k * dt
	var h := float(c["h"])
	var goal: int = c["goal"]
	c["vh"] = 0.0
	c["vel"] = Vector2.ZERO
	if c["busy"]:                      # la tropa está fuera: espera donde la dejaron
		return
	var gas := float(c["fuel"]) > 0.0 and float(c["tela"]) > 0.0
	if goal > 0 and float(c["tela"]) < float(data["tela_minima_para_subir"]):
		goal = 1
	if c["moored"] or c["anchored"]:
		if goal <= 0 or not gas:
			if c["anchored"]:
				_storm(air, c, k, dt)
			return
		c["moored"] = false
		c["anchored"] = false
		air.dirty = true
	var pos: Vector2 = c["pos"]
	var mast: Variant = null
	if int(c["goal"]) == 0 and h <= 1.5:
		mast = air.mast_near(pos, float(data["mastil"]["atrae_m"]))
	# ------------------------------------------------ altura
	var target := 0.0
	if gas:
		target = float(goal) if goal > 0 else (0.0 if mast != null or h < 1.0 else 1.0)
	var nh := h
	if target > h:
		nh = minf(target, h + float(data["subida_niveles_s"]) * dt)
		c["fuel"] = maxf(0.0, float(c["fuel"]) - float(conf["gas_subir_s"]) * dt)
	elif h > 0.0:
		var rate := float(data["bajada_niveles_s"]) if gas else float(data["caida_sin_carbon_s"])
		nh = maxf(target, h - rate * dt)
	if h <= 0.0 and nh <= 0.0:
		_storm(air, c, k, dt)
		return
	if h > 0.0:
		c["fuel"] = maxf(0.0, float(c["fuel"]) - float(conf["gas_mantener_s"]) * dt)
	# ------------------------------------------------ hélices y rumbo
	var power := crew_power(c) if float(c["fuel"]) > 0.0 and float(c["tela"]) > 0.0 and c["marcha"] and goal > 0 else 0.0
	var vel := Vector2.ZERO
	if power > 0.0:
		vel = heading(c["rumbo"]) * float(conf["ms"]) * power + Viento.at(w, data, pos, maxi(Globo.level_of(nh), 1), t) * float(data["dirigible"]["viento"])
		if Viento.state(w, pos, t) == "tormenta":
			var slot := int(t / float(data["tormenta"]["cada_s"]))
			vel += Vector2.from_angle(TAU * Weather._rand([w.seed_value, c["id"], slot, "desvio"])) * float(data["tormenta"]["desvio_ms"])
		c["fuel"] = maxf(0.0, float(c["fuel"]) - float(conf["gas_avanzar_s"]) * power * dt)
	_storm(air, c, k, dt)
	if mast != null:
		vel = (pos.move_toward(mast, float(data["mastil"]["tiron_ms"]) * dt) - pos) / dt
	var next := pos + vel * dt
	if w.wg.outside(next.x, next.y):
		next = pos
		vel = Vector2.ZERO
	# ------------------------------------------------ amarrar, anclar o quedar en el suelo
	if int(c["goal"]) == 0:
		if mast != null and nh <= 0.0 and next.distance_to(mast) < 0.05:
			c["pos"] = mast
			c["h"] = 0.0
			c["vh"] = 0.0
			c["moored"] = true
			air.dirty = true
			air.tell(c, "Dirigible amarrado al mástil.")
			return
		if mast == null and gas and absf(nh - 1.0) < 0.001:
			c["h"] = 1.0
			c["anchored"] = true
			air.dirty = true
			air.tell(c, "Anclados en el aire: se baja por cuerda.")
			return
		if mast == null and nh <= 0.0:
			c["h"] = 0.0
			c["vh"] = 0.0
			air.dirty = true
			air.tell(c, "Sin gas, el dirigible se ha posado despacio.")
			return
	elif nh <= 0.0:
		nh = 0.05
	c["pos"] = next
	c["vel"] = vel
	c["vh"] = (nh - h) / dt
	c["h"] = nh

## La tormenta rompe tela y puede caer un rayo. Amarrado al mástil no pasa nada.
static func _storm(air: Aire, c: Dictionary, k: int, dt: float) -> void:
	var cfg_t: Dictionary = Aire.data["tormenta"]
	if k % maxi(int(round(float(cfg_t["cada_s"]) / dt)), 1) != 0 or Viento.state(air.world, c["pos"], k * dt) != "tormenta":
		return
	if float(c["h"]) <= 0.0:
		if Globo._roll(air, c, k, "suelo") < float(cfg_t["p_suelo"]):
			Globo._damage(c, float(cfg_t["suelo"]))
			air.tell(c, "La tormenta zarandea el dirigible: amárralo a un mástil.")
		return
	if Globo._roll(air, c, k, "tela") < float(cfg_t["p_tela"]):
		Globo._damage(c, float(cfg_t["tela"]))
		air.tell(c, "La tormenta rasga la tela.")
	if Globo._roll(air, c, k, "rayo") < float(cfg_t["p_rayo"]):
		Globo._damage(c, float(cfg_t["rayo"]))
		air.tell(c, "¡Un rayo en el dirigible! La tela se quema.")

# ------------------------------------------------------------------ personas a bordo (anfitrión)
## ¿Se puede entrar o salir? En el suelo, amarrado o anclado.
static func reachable(c: Dictionary) -> bool:
	return float(c["h"]) <= 0.0 or c.get("anchored", false)

static func count(c: Dictionary) -> void:
	c["npc_n"] = c["npc"].size()
	c["troop_n"] = c["troop"].size()

## ¿Puede embarcar esa persona en ese hueco ("npc" tripulación, "troop" tropa o pasaje)?
static func _fits(w: World, c: Dictionary, n: NPC, role: String) -> bool:
	if n.ficha.get("vecino", false) or n.es_nino() or n.state == "caido":
		return false
	var soldier: bool = n.ficha.get("milicia", false)
	if role == "npc":
		return not soldier
	return (soldier and w.militia.trained(n)) if c["tipo"] == "asalto" else true

## Suben los que estén cerca hasta llenar el hueco. Devuelve cuántos.
static func embark(air: Aire, c: Dictionary, role: String) -> int:
	var w := air.world
	var conf := cfg(c["kind"], c["tipo"])
	var room: int = int(conf["tripulacion" if role == "npc" else "tropa"]) - c[role].size()
	var reach := float(Aire.data["dirigible"]["gente_m"])
	var near: Array = w.npcs.list.values().filter(func(n): return _fits(w, c, n, role) and n.combat_pos().distance_to(c["pos"]) <= reach)
	near.sort_custom(func(a, b): return a.combat_pos().distance_to(c["pos"]) < b.combat_pos().distance_to(c["pos"]))
	var done := 0
	for n: NPC in near.slice(0, maxi(room, 0)):
		if n.squad != 0:
			w.squads.disband(n.squad)
		var f: Dictionary = w.militia.expedition._ficha(n)
		f["embarcado"] = w.game_time
		c[role].append(f)
		w.npcs._remove(n)
		done += 1
	count(c)
	return done

## Vuelven a tierra junto a la nave. Sin sitio donde pisar (mar abierto) se quedan a bordo.
static func disembark(air: Aire, c: Dictionary, role: String) -> int:
	var w := air.world
	var at: Vector2 = c["pos"]
	if Boats.safe_spot(w, at, w.wg.ground_h(at.x, at.y), 8.0, 0) == null:
		return 0
	var used := {}
	var done := 0
	for f: Dictionary in c[role]:
		var need: Dictionary = f["necesidades"]
		var hours := (w.game_time - float(f.get("embarcado", w.game_time))) * 24.0 / Clock.DAY_S
		need["hambre"] = maxf(20.0, float(need["hambre"]) - hours * float(NpcDirector.data["necesidades"]["hambre_h"]))
		f.erase("embarcado")
		w.militia.expedition._place(f, w.militia.expedition._spot(at, used))
		done += 1
	c[role] = []
	count(c)
	return done

## Cambiar el reparto de huecos. "" = hecho.
static func refit(c: Dictionary, tipo: String) -> String:
	if not tipo in TYPES:
		return "No existe ese reparto."
	if not reachable(c) or c["busy"]:
		return "El reparto se cambia en tierra, amarrado o anclado."
	var conf := cfg(c["kind"], tipo)
	if not c["troop"].is_empty() or c["npc"].size() > int(conf["tripulacion"]):
		return "Primero baja a la gente."
	var full: Array = c["cargo"].filter(func(s): return s != null)
	var size := int(conf["cofres"]) * Slots.BOX_SIZE
	if full.size() > size:
		return "La carga no cabe en ese reparto."
	full.resize(size)
	c["cargo"] = full
	c["tipo"] = tipo
	return ""

# ------------------------------------------------------------------ gas de pantano
## Agua de pantano al alcance de la mano.
static func swamp_near(w: World, at: Vector2) -> bool:
	var r := float(Aire.data["gas"]["recoger_m"])
	for i in 9:
		var q := at if i == 8 else at + Vector2.from_angle(TAU * i / 8.0) * r
		if w.wg.liquid(q.x, q.y) and w.wg.region_at(floori(q.x), floori(q.y)) == WorldGen.R_SWAMP:
			return true
	return false

# ------------------------------------------------------------------ dibujo
## Dirigible de lado: bolsa alargada a franjas, barquilla colgada y hélice atrás. 16 px por metro de alto.
static func art(kind: String, tipo: String) -> Texture2D:
	var key := kind + tipo
	if not _art.has(key):
		var tall := int(float(Aire.data["dirigibles"][kind]["alto_m"]) * 16.0)
		var wide := int(tall * 1.9)
		var img := Image.create_empty(wide, tall, false, Image.FORMAT_RGBA8)
		var dark := Color("33221a")
		var cloth: Color = TINT[tipo]
		var cx := wide / 2.0
		var rx := wide / 2.0 - 2.0
		var ry := tall * 0.3
		for y in int(ry * 2.0):
			for x in wide:
				var u := (x + 0.5 - cx) / rx
				var v := (y + 0.5 - ry) / ry
				var d := u * u + v * v
				if d > 1.0:
					continue
				var col := cloth if int((u + 1.0) * 5.0) % 2 == 0 else cloth.lightened(0.35)
				col = col.darkened(clampf(v * 0.3, 0.0, 0.3))
				img.set_pixel(x, y, dark if d > 0.9 else col)
		var top := int(tall * 0.74)
		var bw := int(wide * 0.42)
		var left := int(cx - bw / 2.0)
		for x in [left + 2, left + bw - 3]:
			img.fill_rect(Rect2i(x, int(ry * 1.7), 1, top - int(ry * 1.7)), dark)
		img.fill_rect(Rect2i(left, top, bw, tall - top - 2), dark)
		img.fill_rect(Rect2i(left + 1, top + 1, bw - 2, tall - top - 4), Color("9a6a3c"))
		for x in range(left + 5, left + bw - 4, 8):
			img.fill_rect(Rect2i(x, top + 3, 3, 3), Color("f0d8a0"))
		var px := left - 6
		img.fill_rect(Rect2i(px, top + 3, 6, 2), dark)
		img.fill_rect(Rect2i(px - 2, top - 5, 3, 18), Color("c8a878"))
		_art[key] = ImageTexture.create_from_image(img)
	return _art[key]
