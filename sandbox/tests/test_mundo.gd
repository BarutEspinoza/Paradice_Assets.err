# © 2026 Byleem Codex.
# Mundo v2: compatibilidad con partidas antiguas, regiones, inicio, escalones y pasos, mar, recursos y oclusión.
#   godot --headless --path . -s tests/test_mundo.gd
extends SceneTree

## huella de la v1 (semilla 777) antes de existir la v2: si cambia, las partidas guardadas verían otro terreno
const GOLD := ["a7e9dc67f07b2d514b7420781d2014f7", "00bb9dce6ad63683ef3e1f288092003d", "6bebf89dbaa69f64f1d559b289427bae",
	"da8da1a5cef038c4af9dafd71f8af30c", "a18c0882490464dc0d3dd753d52898e9"]

var fails := 0

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func make(seed_v: int, gen: int = WorldGen.GEN) -> WorldGen:
	var w := WorldGen.new()
	w.setup(seed_v, 62500.0, PackDB.get_instance(), gen)
	return w

func md5(d: Dictionary) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(var_to_bytes([d["lv"], d["wt"], d["rp"], d["kind"], d["bio"], d["mt"], d["props"]]))
	return h.finish().hex_encode()

## Desde la casilla baja de una pared, ¿se llega a la alta subiendo de nivel en nivel sin alejarse más de 40 m?
func path_up(w: WorldGen, from: Vector2i, to: Vector2i, cache: Dictionary) -> bool:
	var lvl := func(t: Vector2i) -> int:
		if not cache.has(t):
			cache[t] = w.level(t.x, t.y)
		return cache[t]
	var seen := {from: true}
	var q: Array = [from]
	var head := 0
	while head < q.size():
		var t: Vector2i = q[head]
		head += 1
		if t == to:
			return true
		var a: int = lvl.call(t)
		for d in WorldGen.DIRS:
			var n: Vector2i = t + d
			if seen.has(n) or Vector2(n - from).length() > 40.0:
				continue
			var b: int = lvl.call(n)
			if b == 0 or b - a > 1 or a - b > 3:
				continue
			seen[n] = true
			q.append(n)
	return false

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	var pack := PackDB.get_instance()
	# --- compatibilidad
	var old := make(777, 1)
	var same := true
	var k := 0
	for cc in [Vector2i(0, 0), Vector2i(5, -3), Vector2i(-40, 22), Vector2i(12, 9), Vector2i(3900, 10)]:
		same = same and md5(old.gen_chunk(cc.x, cc.y)) == GOLD[k]
		k += 1
	check(same, "el generador v1 da exactamente el mismo terreno que antes")
	SaveStore.root = "user://pruebas_mundo_%d" % Time.get_ticks_usec()
	SaveStore.save("Viejo", {"seed": 777, "radius": 62500.0, "time": 1.0, "diffs": {}, "players": {}, "drops": {}})
	var main: Node = load("res://main.tscn").instantiate()
	main.show_menu = false
	main.render_enabled = false
	root.add_child(main)
	await process_frame
	main.start_solo(1, 62500.0, "Ana", Color.RED, "Viejo")
	await process_frame
	check(main.world.gen == 1 and main.world.wg.gen == 1 and main.world.seed_value == 777, "una partida sin versión se abre con el generador v1")
	main.save_game()
	check(SaveStore.load_world("Viejo").get("gen", 0) == 1, "y se guarda como v1")
	main.start_solo(5, 62500.0, "Ana", Color.RED, "Nuevo")
	await process_frame
	check(main.world.gen == 2 and SaveStore.load_world("Nuevo").get("gen", 0) == 2, "un mundo nuevo usa la v2")
	main.queue_free()
	await process_frame

	# --- determinismo v2
	var w := make(2024)
	var w2 := make(2024)
	var det := true
	for cc in [Vector2i(0, 0), Vector2i(300, -210), Vector2i(-900, 640)]:
		det = det and w.gen_chunk(cc.x, cc.y) == w2.gen_chunk(cc.x, cc.y)
	check(det, "v2 determinista por semilla")
	# --- tamaño de las regiones: longitud media de los tramos en cortes rectos (muestra cada 100 m)
	var runs := {}
	var seen := {}
	for line in 24:
		var z := (line - 12) * 3700 + 511
		var last := -1
		var n := 0
		for i in range(-600, 601):
			var r := w.region_at(i * 100, z) if w.dist0(i * 100, z) < w.d0 else -1
			if r >= 0:
				seen[r] = true
			if r == last:
				n += 1
			else:
				if last >= 0 and n > 2:       # sin las motas de la banda de transición
					runs[last] = runs.get(last, []) + [n * 100]
				last = r
				n = 1
	check(seen.size() == 9, "aparecen las 9 regiones (%d)" % seen.size())
	for r in [WorldGen.R_MEADOW, WorldGen.R_FOREST, WorldGen.R_SNOW, WorldGen.R_MOUNTAIN, WorldGen.R_SEA]:
		var a: Array = runs.get(r, [0])
		var mean := 0.0
		for v in a:
			mean += float(v) / a.size()
		check(mean >= 1400.0, "%s: tramos de %.1f km de media" % [WorldGen.REGION_NAMES[r], mean / 1000.0])
	# --- banda de transición en una frontera bosque/pradera: mezcla de 20 a 300 m
	var widths: Array = []
	for line in 60:
		var z2 := (line - 30) * 900 + 77
		var x := -30000
		while x < 30000 and widths.size() < 30:
			var a2 := w.region_at(x, z2)
			var b2 := w.region_at(x + 400, z2)
			if a2 == WorldGen.R_MEADOW and b2 == WorldGen.R_FOREST and w.dist0(x, z2) > 1500.0:
				var first := -1
				var last2 := -1
				for i in range(-100, 500):
					var r2 := w.region_at(x + i, z2)
					if r2 == WorldGen.R_FOREST and first < 0:
						first = i
					if r2 == WorldGen.R_MEADOW:
						last2 = i
				if first >= 0 and last2 > first:
					widths.append(last2 - first)
				x += 1500
			x += 400
	widths.sort()
	var med: int = widths[widths.size() / 2] if not widths.is_empty() else 0
	check(med >= 20 and med <= 300, "banda de transición pradera-bosque: mediana %d m (%d fronteras)" % [med, widths.size()])
	# --- inicio amable
	for sd in [1, 7, 2024, 99]:
		var s := make(sd)
		var water := 999.0
		var cnt := {"tree": 0, "rock": 0, "pebble": 0}
		var forest := 0
		for x2 in range(-150, 151):
			for z3 in range(-150, 151):
				var d := Vector2(x2, z3).length()
				if d > 150.0:
					continue
				var sm := s.sample2(x2, z3)
				if sm.x == 0:
					water = minf(water, d)
				if sm.w == WorldGen.R_FOREST:
					forest += 1
				var p := s.prop_at(x2, z3)
				if not p.is_empty() and cnt.has(p["kind"]):
					cnt[p["kind"]] += 1
		check(s.region_at(0, 0) == WorldGen.R_MEADOW and water < 150.0 and forest > 4000 and cnt["rock"] > 40 and cnt["tree"] > 200,
			"semilla %d: pradera al inicio, agua a %.0f m, bosque %d m², %d rocas, %d árboles" % [sd, water, forest, cnt["rock"], cnt["tree"]])
	# --- escalones y pasos
	var bad := 0
	var walls: Array = []
	for org in [Vector2i(0, 0), Vector2i(3000, 0), Vector2i(-7000, 5000), Vector2i(12000, -9000), Vector2i(-20000, -15000)]:
		for x3 in range(org.x - 100, org.x + 100):
			for z4 in range(org.y - 100, org.y + 100):
				var a3 := w.level(x3, z4)
				for o in [Vector2i(1, 0), Vector2i(0, 1)]:
					var b3 := w.level(x3 + o.x, z4 + o.y)
					if absi(a3 - b3) > 1 and not w.in_cliff_zone(x3, z4) and not w.in_cliff_zone(x3 + o.x, z4 + o.y):
						bad += 1
	check(bad == 0, "fuera de los acantilados ningún escalón pasa de 1 nivel (%d)" % bad)
	var mts := 0
	var cache := {}
	for i2 in 4000:
		var o2 := Vector2i(Vector2.from_angle(i2 * 2.39) * (2500.0 + i2 * 13.0))
		if not w.in_cliff_zone(o2.x, o2.y) or w.region_at(o2.x, o2.y) != WorldGen.R_MOUNTAIN:
			continue
		var got := 0
		for dx in range(-24, 25):
			for d3 in WorldGen.DIRS:
				var lo := o2 + Vector2i(dx, dx / 3)
				var hi: Vector2i = lo + d3
				var a4 := w.level(lo.x, lo.y)
				if a4 > 0 and w.level(hi.x, hi.y) - a4 >= 2 and got < 2:
					walls.append([lo, hi])
					got += 1
		if got > 0:
			mts += 1
		if walls.size() >= 120:
			break
	var reach := 0
	for pair in walls:
		if path_up(w, pair[0], pair[1], cache):
			reach += 1
	check(walls.size() >= 40 and reach >= walls.size() * 0.97, "acantilados con paso a menos de 40 m: %d de %d (%d sitios)" % [reach, walls.size(), mts])
	# --- mar con profundidades
	var sea := Vector2i.ZERO
	for i3 in range(1, 800):
		var o3 := Vector2i(Vector2.from_angle(i3 * 2.39) * (2000.0 + i3 * 60.0))
		if w.sample2(o3.x, o3.y).z == 3:
			sea = o3
			break
	check(sea != Vector2i.ZERO, "hay mar abierto con fondo hondo")
	var depths := {}
	var dir := Vector2(-sea).normalized()
	for i4 in 60000:
		var t := Vector2i((Vector2(sea) + dir * i4).round())
		var s4 := w.sample2(t.x, t.y)
		if s4.y != WorldGen.W_SEA:
			break
		depths[s4.z] = true
	check(depths.has(1) and depths.has(2) and depths.has(3), "de la costa al mar abierto: orilla, media y honda %s" % [depths.keys()])
	# --- recursos y suelos
	var rivers := {}
	var soils := {}
	for i5 in 200000:
		if rivers.size() > 0 and soils.size() == 4:
			break
		var t5 := Vector2i(i5 % 2000 - 1000, i5 / 2000 * 9 - 450)
		var s5 := w.sample2(t5.x, t5.y)
		if s5.y == WorldGen.W_RIVER:
			rivers[t5] = true
		if i5 % 3 == 0 or s5.y != 0:
			soils[w.soil_of(t5.x, t5.y, s5)] = true
	check(not rivers.is_empty(), "hay ríos cerca del inicio")
	check(soils.has(WorldGen.S_CLAY) and soils.has(WorldGen.S_GRAVEL) and soils.has(WorldGen.S_EARTH), "arcilla y grava junto a los ríos %s" % [soils.keys()])
	var missing: Array = []
	for list in [WorldGen.TREES2, WorldGen.BUSHES2, WorldGen.ROCKS2, WorldGen.FLOWERS2, [WorldGen.ORES2, WorldGen.PEBBLES2, WorldGen.TWIGS2]]:
		for pool in list:
			for id in pool:
				if not pack.sprites.has(id):
					missing.append(id)
	check(missing.is_empty(), "todos los sprites de recursos existen en el pack %s" % [missing])
	check(not WorldGen.respawns({"kind": "tree", "id": "nat_oak"}) and not WorldGen.respawns({"kind": "rock", "id": "nat_rock_big"})
		and not WorldGen.respawns({"kind": "ore", "id": "nat_ore_iron"}) and WorldGen.respawns({"kind": "bush", "id": "nat_bush_green"})
		and WorldGen.respawns({"kind": "pebble", "id": "nat_pebbles"}) and WorldGen.respawns({"kind": "twig", "id": "nat_bush_dry"}), "reaparición según ECONOMIA.md")
	# --- nieve: el agua es líquida
	var g := Ground.new()
	g.load_pack(pack)
	var nb := pack.biome_ids.find("nieve")
	var found := false
	for i6 in 20000:
		var o6 := Vector2i(Vector2.from_angle(i6 * 2.39) * (1500.0 + i6 * 2.7))
		var s6 := w.sample2(o6.x, o6.y)
		if s6.x == 0 and w.art_of(s6) == nb:
			var data := w.gen_chunk(floori(o6.x / 16.0), floori(o6.y / 16.0))
			var res := g.compose(w, data)
			var ok := true
			for j in 16:
				for i in 16:
					if res["wet"][i + j * 16] == 1 and data["bio"][i + 3 + (j + 3) * WorldGen.W] == nb:
						ok = ok and res["liq"][i + j * 16] == 1
			found = true
			check(ok, "el agua de la nieve se dibuja líquida")
			break
	check(found, "hay agua en la nieve")
	# --- oclusión (cámara en +Z)
	var pitch := deg_to_rad(40.0)
	check(Occlusion.covers(Vector3(0, 0, 2), 1.5, 5.0, 0.0, pitch), "un árbol delante tapa")
	check(not Occlusion.covers(Vector3(0, 0, -2), 1.5, 5.0, 0.0, pitch), "detrás no tapa")
	check(not Occlusion.covers(Vector3(4, 0, 2), 1.5, 5.0, 0.0, pitch), "a un lado no tapa")
	check(not Occlusion.covers(Vector3(0, 0, 12), 1.5, 5.0, 0.0, pitch), "muy adelante (queda por debajo) no tapa")
	check(Occlusion.covers(Vector3(2, 0, 0), 1.5, 5.0, PI / 2.0, pitch), "gira con la cámara")
	check(absf(Occlusion.alpha_for(1) - 0.35) < 0.001 and pow(1.0 - Occlusion.alpha_for(6), 6) > 0.4, "con 6 árboles apilados aún se ve al jugador")
	var a7 := SpriteActor.new()
	root.add_child(a7)
	a7.setup(pack.sprites["nat_oak"], pack.px_per_m)
	a7.set_see_alpha(0.35)
	check(absf(a7.spr.modulate.a - 0.35) < 0.01 and a7.spr.alpha_cut == SpriteBase3D.ALPHA_CUT_DISABLED, "se ve al 35 %")
	a7.set_see_alpha(1.0)
	check(a7.spr.alpha_cut == SpriteBase3D.ALPHA_CUT_DISCARD, "y vuelve a opaco")
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)
