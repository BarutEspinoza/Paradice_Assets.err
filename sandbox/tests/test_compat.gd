# © 2026 Byleem Codex.
# Los mundos v1 y v2 no pueden cambiar (huellas, también con un pack ampliado) e interfaz neutra de WorldGen.
#   godot --headless --path . -s tests/test_compat.gd
extends SceneTree

const SEED := 777
const RADIUS := 62500.0
## v1: inicio, nieve, mezcla, playa y montaña del borde
const CC1 := [Vector2i(0, 0), Vector2i(-40, 22), Vector2i(12, 9), Vector2i(20, 20), Vector2i(3595, 0)]
## v2: inicio, río en montaña, mar, pantano, desierto, nieve, playa y montaña del borde
const CC2 := [Vector2i(0, 0), Vector2i(-36, -43), Vector2i(-135, 2), Vector2i(-188, -174), Vector2i(240, 128),
	Vector2i(-276, 95), Vector2i(-125, -25), Vector2i(3595, 0)]
## Sacadas con el código anterior a congelar las listas. Si cambian, las partidas guardadas verían otro mundo.
const GOLD1 := ["f059d459f0d8384ba75230ed32d30ac7", "5150683ed4b51a6cacd9c4c47f260550", "f1b1444716e52c8ac2d63919d12d4df8",
	"2d0913644c1350ca42f63a40d1822eec", "bcf5ca2331a9adfb71acb781291ad522"]
const GOLD2 := ["17105b5bcc304270c20bc4cd10bd4a9d", "619bdeada078d40b96030fe5cd2a8a8f", "9a41ec115fad1a2665bbcdd1172b1b16",
	"a9497e19bd1edf061460e8db51ad0404", "90e874b8dacccdb1790c10936d467556", "2d38d96b47176b5d3caa6e1012ee60ff",
	"920fdb571ec3e8b3c3fdfa6d74afe9f0", "b52d3f783c24dd783ddbf6c6a7ed144b"]

var fails := 0

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func make(gen: int, pack: PackDB) -> WorldGen:
	var w := WorldGen.make(gen)
	w.setup(SEED, RADIUS, pack, gen)
	return w

## Niveles, rampas, agua, suelo dibujado, bioma, montaña, props y, en v2, región, profundidad y suelo de pala.
func md5(d: Dictionary) -> String:
	var parts := []
	for k in ["lv", "wt", "rp", "kind", "bio", "mt", "props", "anchors", "reg", "dp", "soil"]:
		parts.append(d.get(k))
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(var_to_bytes(parts))
	return h.finish().hex_encode()

func golden(w: WorldGen, chunks: Array, gold: Array, what: String) -> void:
	var bad := []
	for i in chunks.size():
		if md5(w.gen_chunk(chunks[i].x, chunks[i].y)) != gold[i]:
			bad.append(chunks[i])
	check(bad.is_empty(), "%s: %d trozos idénticos %s" % [what, chunks.size(), "" if bad.is_empty() else "(cambian %s)" % [bad]])

## Pack de verdad más un árbol sin bioma, otro solo de `sabana`, y el bioma `sabana`.
func test_pack() -> PackDB:
	var p := PackDB.new()
	p.load_pack()
	var tree: Dictionary = {}
	for id in p.sprites:
		if String(p.sprites[id].get("category", "")).begins_with("naturaleza/arboles"):
			tree = p.sprites[id]
			break
	for extra in [["aaa_pine_prueba", []], ["aab_pine_sabana", ["sabana"]]]:
		var t := tree.duplicate(true)
		t["id"] = extra[0]
		t["tags"] = extra[1]
		p.sprites[extra[0]] = t
	var b: Dictionary = p.biomes["bosque"].duplicate(true)
	b["id"] = "sabana"
	p.biomes["sabana"] = b
	p.biome_ids.append("sabana")
	return p

func _initialize() -> void:
	var pack := PackDB.get_instance()
	var big := test_pack()
	var frozen: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WorldGen.POOLS_PATH))
	check(pack.biome_ids.slice(0, frozen["biomas"].size()) == frozen["biomas"], "el pack mantiene los biomas antiguos primero y en orden")
	check(big.sprites_of("naturaleza/arboles", "bosque").has("aaa_pine_prueba") and big.biome_ids.has("sabana"),
		"el pack de prueba sí cambiaría las listas del pack")
	var missing := []
	for sec in ["v1", "v2"]:
		for b in frozen[sec]:
			for kind in frozen[sec][b]:
				for id in frozen[sec][b][kind]:
					if not pack.sprites.has(id):
						missing.append(id)
	check(missing.is_empty(), "todos los recursos congelados siguen en el pack %s" % [missing])

	for p in [[pack, "pack actual"], [big, "pack ampliado"]]:
		var w1 := make(1, p[0])
		var w2 := make(2, p[0])
		golden(w1, CC1, GOLD1, "v1, " + p[1])
		golden(w2, CC2, GOLD2, "v2, " + p[1])
		golden(w1.for_thread(), CC1, GOLD1, "v1 en copia de hilo, " + p[1])
		golden(w2.for_thread(), CC2, GOLD2, "v2 en copia de hilo, " + p[1])

	# --- interfaz neutra
	for gen in [1, 2]:
		var w := make(gen, pack)
		var t := w.for_thread()
		check(w.gen == gen and w.get_script() == WorldGen and t != w and t.gen == gen and t.n_h != w.n_h,
			"v%d: make y for_thread dan otra instancia de la misma versión" % gen)
		check(not w.outside(RADIUS - 2.0, 0.0) and w.outside(RADIUS, 0.0) and w.plane_of(9.0, 9.0) == 0
			and w.to_plane(62000.25, -3.5, 3) == [62000.25, -3.5] and w.latitude(5000.0) == 0.0, "v%d: borde, plano único y latitud 0" % gen)
		check(w.kingdom_at(0, 0) == -1 and w.kingdom(0).is_empty() and w.sites_near(0, 0, 1000.0).is_empty()
			and w.site_at(Vector2i.ZERO).is_empty() and w.holes_near(0, 0, 100.0).is_empty(), "v%d: sin reinos, sitios ni agujeros" % gen)
		check(w.ore_at(0, 0) == "" and w.richness(0, 0) == 1.0 and not w.is_rock(0, 0) and not w.carved.is_valid(), "v%d: sin roca ni vetas de minería" % gen)
		var s := w.far_sample(0.5, 0.5)
		check(s.x == 1 and w.map_color(0.5, 0.5).a == 1.0 and w.far_sample(RADIUS + 100.0, 0.0).x == 1000
			and (gen == 1 or s == w.sample2(0, 0)), "v%d: far_sample y map_color" % gen)
	print("FALLOS: %d" % fails)
	quit(1 if fails > 0 else 0)
