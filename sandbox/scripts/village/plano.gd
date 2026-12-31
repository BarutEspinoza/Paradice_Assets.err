# © 2026 Byleem Codex.
class_name VillagePlan
extends RefCounted
## Trazado de un pueblo: sale de data/pueblos/*.json y del sitio del generador v3 (semilla), así que todos los
## equipos calculan lo mismo sin mandar nada. No se guarda: los bloques son base de sitio (ver SiteStamps).

const DIR := "res://data/pueblos"
const DOOR_FRONT := Vector2i(0, 1)     # la puerta de una plantilla sin girar mira a +z

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/pueblos.json"))
static var _parts: Dictionary = {}

static func parts() -> Dictionary:
	if _parts.is_empty():
		for f in DirAccess.get_files_at(DIR):
			if not f.ends_with(".json"):
				continue
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join(f)))
			if v is Dictionary:
				_parts[v["id"]] = v
			else:
				push_error("Plantilla de pueblo ilegible: " + f)
	return _parts

static func is_village(site: Dictionary) -> bool:
	return int(site["plane"]) == 0 and site["kind"] in [WorldMacro.K_VILLAGE, WorldMacro.K_TOWN, WorldMacro.K_CITY]

static func kind_name(site: Dictionary) -> String:
	match int(site["kind"]):
		WorldMacro.K_VILLAGE:
			return "aldea"
		WorldMacro.K_TOWN:
			return "pueblo"
	return "ciudad"

static func plan_of(site: Dictionary) -> Dictionary:
	return parts()[data["plantillas"][kind_name(site)]]

static func name_of(site: Dictionary) -> String:
	var n: Dictionary = data["nombres"]
	var h := int(site["seed"])
	return "%s %s" % [n["inicio"][posmod(h / 3, n["inicio"].size())], n["fin"][posmod(h / 97, n["fin"].size())]]

static func _turn(v: Vector2i, rot: int) -> Vector2i:
	return SiteStamps.turn(v, rot)

## Edificios ya colocados: [{tpl, at (casilla del centro), rot, cells: [[casilla, letra, x, z]]}].
static func buildings(site: Dictionary, c: Vector2i) -> Array:
	var res: Array = []
	var srot := int(site["rot"])
	for p in plan_of(site)["partes"]:
		var tpl: Dictionary = parts()[p[0]]
		var rows: Array = tpl["planta"]
		var at := c + _turn(Vector2i(int(p[1]), int(p[2])), srot)
		var rot := posmod(int(p[3]) + srot, 4)
		var cells: Array = []
		for z in rows.size():
			var row: String = rows[z]
			for x in row.length():
				if row[x] != " ":
					cells.append([at + _turn(Vector2i(x - row.length() / 2, z - rows.size() / 2), rot), row[x], x, z])
		res.append({"tpl": tpl, "at": at, "rot": rot, "cells": cells})
	return res

static func _put(out: Dictionary, t: Vector2i, h: int, piece: String, mat: String, r: int = 0) -> void:
	out[Vector3i(t.x, h, t.y)] = {"p": piece, "m": mat, "r": r}

## Bloques base del pueblo: caminos, plaza y edificios con su tejado a dos aguas.
static func stamp(out: Dictionary, site: Dictionary, c: Vector2i) -> void:
	var plan := plan_of(site)
	var srot := int(site["rot"])
	for r in plan["caminos"]:
		for z in range(int(r[1]), int(r[3]) + 1):
			for x in range(int(r[0]), int(r[2]) + 1):
				_put(out, c + _turn(Vector2i(x, z), srot), Building.FLOOR_H, "suelo", "adobe")
	var pl := int(plan["plaza"])
	for z in range(-pl, pl + 1):
		for x in range(-pl, pl + 1):
			_put(out, c + _turn(Vector2i(x, z), srot), Building.FLOOR_H, "suelo", "piedra")
	for b in buildings(site, c):
		_stamp_building(out, b)

static func _stamp_building(out: Dictionary, b: Dictionary) -> void:
	var tpl: Dictionary = b["tpl"]
	var mat: String = tpl["material"]
	var roof: String = tpl["techo"]
	var rows: Array = tpl["planta"]
	var d := rows.size()
	var rot: int = b["rot"]
	for e in b["cells"]:
		var t: Vector2i = e[0]
		var ch: String = e[1]
		var x: int = e[2]
		var z: int = e[3]
		_put(out, t, Building.FLOOR_H, "suelo", "madera")
		match ch:
			"#", "V":
				for h in 3:
					_put(out, t, h, "ventana" if ch == "V" and h == 1 else "muro", mat)
			"D":
				for h in Building.DOOR_H:
					_put(out, t, h, "puerta", "madera")
					if h > 0:
						out[Vector3i(t.x, h, t.y)]["top"] = h
		var k := mini(z, d - 1 - z)
		var top := 3 + mini(k, 2)
		if k < 2 and not (d % 2 == 1 and z == d / 2):
			# sube hacia la cumbrera: +z (0) en la mitad de atrás, -z (2) en la de delante
			_put(out, t, top, "tejado_inclinado", roof, posmod((0 if z < d / 2 else 2) - rot, 4))
		else:
			_put(out, t, top, "tejado", roof)
		if x == 0 or x == String(rows[z]).length() - 1:     # hastial
			for h in range(3, top):
				_put(out, t, h, "muro", mat)

## Puntos de interés (casillas del mundo). Lo usan los personajes (rutinas) y el comercio.
static func info(site: Dictionary, c: Vector2i) -> Dictionary:
	var srot := int(site["rot"])
	var res := {"id": site["id"], "name": name_of(site), "kind": kind_name(site), "kingdom": int(site["kingdom"]),
		"pos": Vector2(c) + Vector2(0.5, 0.5), "radius": float(site["radius"]), "plaza": c, "casas": [], "barracas": [],
		"camas": [], "puestos": [], "mesas": [], "taberna": c, "gaceta": c, "pozo": c, "cartografo": c}
	for p in plan_of(site)["cosas"]:
		var t: Vector2i = c + _turn(Vector2i(int(p[1]), int(p[2])), srot)
		if p[0] == "puesto":
			res["puestos"].append(t)
		else:
			res[p[0]] = t
	res["mercado"] = res["puestos"][0]
	for b in buildings(site, c):
		var kind: String = b["tpl"]["tipo"]
		var front: Vector2i = b["at"]
		var beds: Array = []
		for e in b["cells"]:
			match String(e[1]):
				"D":
					front = e[0] + _turn(DOOR_FRONT, b["rot"])
				"b":
					beds.append(e[0])
				"t":
					res["mesas"].append(e[0])
		res["camas"].append_array(beds)
		var home := {"centro": b["at"], "puerta": front, "camas": beds}
		if kind == "casa":
			res["casas"].append(home)
		elif kind == "barraca":
			res["barracas"].append(home)
		elif kind == "taberna":
			res["taberna"] = b["at"]
			res["taberna_puerta"] = front
	return res

## Cosas a la vista (puestos, muebles…): [[sprite, casilla, medio_x, medio_z]]; medio 0 = no estorba.
static func decor(site: Dictionary, c: Vector2i) -> Array:
	var res: Array = []
	var v := info(site, c)
	for t in v["puestos"]:
		res.append(["mob_table_rect", t, 0.6, 0.45])
		res.append(["cnt_crate_wood", t + Vector2i(1, 0), 0.3, 0.3])
	res.append(["dec_signpost", v["gaceta"], 0.4, 0.15])
	res.append(["dec_well_simple", v["pozo"], 0.45, 0.45])
	res.append(["mob_table_round", v["cartografo"], 0.45, 0.45])
	for b in buildings(site, c):
		for e in b["cells"]:
			match String(e[1]):
				"t":
					res.append(["mob_table_rect", e[0], 0.45, 0.4])
				"s":
					res.append(["mob_stool_round", e[0], 0.0, 0.0])
				"b":
					res.append(["mob_bed_single", e[0], 0.0, 0.0])
	return res
