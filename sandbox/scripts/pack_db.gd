# © 2026 Byleem Codex.
class_name PackDB
extends RefCounted
## Carga pack/manifest.json (formato del pack de pixmotor) y expone sprites, tiles y biomas.

const PACK_DIR := "res://pack/"
static var _inst: PackDB = null

var manifest: Dictionary = {}
var px_per_m: float = 16.0
var tile_px: int = 16
var pitch_deg: float = 40.0
var sprites: Dictionary = {}    # id -> info (sprites + characters)
var tiles: Dictionary = {}      # id -> {tex, frames, fps, kind}
var biomes: Dictionary = {}
var biome_ids: Array = []
var ok := false

static func get_instance() -> PackDB:
	if _inst == null:
		_inst = PackDB.new()
		_inst.load_pack()
	return _inst

var _tex_cache: Dictionary = {}

func _load_tex(rel: String) -> ImageTexture:
	if _tex_cache.has(rel):
		return _tex_cache[rel]
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(PACK_DIR + rel)) != OK:
		push_error("No se pudo cargar " + rel)
		return null
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[rel] = tex
	return tex

func load_pack() -> void:
	var f := FileAccess.open(PACK_DIR + "manifest.json", FileAccess.READ)
	if f == null:
		push_error("Falta pack/manifest.json (ejecuta tools/make_pack.sh o tools/make_placeholder_pack.py)")
		return
	manifest = JSON.parse_string(f.get_as_text())
	px_per_m = float(manifest.get("px_per_m", 16))
	tile_px = int(manifest.get("tile_px", 16))
	pitch_deg = float(manifest.get("camera_pitch_deg", 40))
	for key in ["sprites", "characters"]:
		for s in manifest.get(key, []):
			var info: Dictionary = s.duplicate(true)
			info["tex"] = _load_tex(s["png"]) if s.has("png") else null   # persona: se compone (CharLayers)
			info["views"] = int(s.get("views", 1))
			var anims: Dictionary = info.get("anims", {})
			var idx := 0
			for an in anims:
				var a: Dictionary = anims[an]
				if not a.has("row"):
					a["row"] = idx * info["views"]
				idx += 1
			info["scale"] = float(s.get("scale", 1.0))
			info["is_character"] = key == "characters"
			info["tags"] = s.get("tags", [])
			sprites[s["id"]] = info
	for t in manifest.get("tiles", []):
		tiles[t["id"]] = {"tex": _load_tex(t["png"]), "frames": int(t.get("frames", 1)),
			"fps": float(t.get("fps", 0)), "kind": t.get("kind", "floor")}
	for b in manifest.get("biomes", []):
		biomes[b["id"]] = b
		biome_ids.append(b["id"])
	ok = sprites.size() > 0 and tiles.size() > 0

## Sprites de una categoria (prefijo) con una etiqueta de bioma permitida (o sin etiquetas de bioma).
func sprites_of(category_prefix: String, biome: String = "") -> Array:
	var res: Array = []
	for id in sprites:
		var s: Dictionary = sprites[id]
		if not String(s.get("category", "")).begins_with(category_prefix):
			continue
		if biome != "":
			var tags: Array = s["tags"]
			var tagged := false
			for b in biome_ids:
				if tags.has(b):
					tagged = true
			if tagged and not tags.has(biome):
				continue
		res.append(id)
	res.sort()
	return res

func role_tile(biome: String, role: String) -> String:
	var b: Dictionary = biomes.get(biome, {})
	var roles: Dictionary = b.get("roles", {})
	if roles.has(role):
		return roles[role]
	if role == "cliff":
		return roles.get("wall", "")
	return roles.get("floor", "")
