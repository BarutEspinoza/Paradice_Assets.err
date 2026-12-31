# © 2026 Byleem Codex.
class_name Abejas
extends RefCounted
## Panales silvestres (en árboles y rocas; salen de la semilla), colmenar y avispones.
## "Humo" = gastar una antorcha del inventario (supuesto).

const SMOKE := ["antorcha", "antorcha_resina"]
const QUEEN := "abeja_reina"

static func has_hive_prop(d: AnimalDirector, t: Vector2i) -> bool:
	if posmod(d.world.wg.hsh(t.x, t.y, 71), int(AnimalDirector.cfg("panal_uno_de"))) != 0:
		return false
	var p := d.world.prop_present(t)
	return not p.is_empty() and p["kind"] in ["tree", "rock"]

static func wild_hive(d: AnimalDirector, t: Vector2i) -> bool:
	return d.world.game_time >= float(d.hives.get(t, 0.0)) and (d.forced_hives.has(t) or has_hive_prop(d, t))

static func smoke(d: AnimalDirector, peer: int) -> bool:
	var inv := Inv.norm(d.world.inv.get_or_add(peer, {}))
	for item in SMOKE:
		if Inv.count(inv, item) > 0:
			d.world.take(peer, {item: 1})
			return true
	return false

## Usar un panal silvestre: con humo se recoge la reina (y algo de miel y cera); sin él, avispones.
static func use_wild(d: AnimalDirector, peer: int, t: Vector2i) -> void:
	if not wild_hive(d, t):
		return
	if not smoke(d, peer):
		d.msg(peer, "¡Avispones! Lleva una antorcha para echar humo.")
		attack(d, peer, t)
		return
	d.world.give(peer, QUEEN, 1)
	if d.world.sky.season_at(t.x + 0.5, t.y + 0.5) != 3:
		d.world.give(peer, "miel", 1)
		d.world.give(peer, "cera", 1)
	d.hives[t] = d.world.game_time + AnimalDirector.cfg("panal_vuelve_d") * Clock.DAY_S
	d.send_hives()

static func attack(d: AnimalDirector, peer: int, t: Vector2i) -> void:
	for s in d.swarms.values():
		if s.target == peer:
			return
	d.spawn_wasps(Vector2(t.x + 0.5, t.y + 0.5), peer)

static func use_colmenar(d: AnimalDirector, peer: int, t: Vector2i, b: Dictionary) -> void:
	var inv := Inv.norm(d.world.inv.get_or_add(peer, {}))
	if not b.get("reina", false):
		if Inv.count(inv, QUEEN) < 1:
			d.msg(peer, "El colmenar está vacío: trae una reina de un panal silvestre.")
			return
		d.world.take(peer, {QUEEN: 1})
		b["reina"] = true
		d.msg(peer, "La reina ya está en el colmenar.")
	else:
		var buf: Dictionary = b.get("buf", {})
		if buf.is_empty():
			d.msg(peer, "Aún no hay miel." if d.world.sky.season_at(t.x + 0.5, t.y + 0.5) != 3 else "En invierno las abejas no dan nada.")
			return
		if not smoke(d, peer):
			d.msg(peer, "¡Avispones! Lleva una antorcha para echar humo.")
			attack(d, peer, t)
			return
		for k in buf.keys():
			d.world.give(peer, k, int(buf[k]))
		b["buf"] = {}
	d.world._bc("cl_bld", [t.x, t.y, b])

static func produce(d: AnimalDirector, days: float) -> void:
	var cap := int(AnimalDirector.cfg("colmenar_cap"))
	for e in d.world.all_buildings():
		var b: Dictionary = e[1]
		if b["type"] != "colmenar" or not b.get("reina", false) or d.world.sky.season_at(e[0].x + 0.5, e[0].y + 0.5) == 3:
			continue
		var changed := false
		var buf: Dictionary = b.get("buf", {})
		for k in [["miel", "miel_cada_d", "miel_t"], ["cera", "cera_cada_d", "cera_t"]]:
			var every := AnimalDirector.cfg(k[1])
			var acc := float(b.get(k[2], 0.0)) + days
			while acc >= every:
				acc -= every
				if int(buf.get(k[0], 0)) < cap:
					buf[k[0]] = int(buf.get(k[0], 0)) + 1
					changed = true
			b[k[2]] = acc
		b["buf"] = buf
		if changed:
			d.world._bc("cl_bld", [e[0].x, e[0].y, b])
