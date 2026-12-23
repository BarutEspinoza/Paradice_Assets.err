# © 2026 Byleem Codex.
# Determinismo, franja del borde infranqueable y dano por caida:
#   godot --headless --path . -s tests/test_worldgen.gd
extends SceneTree

var fails := 0

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func _initialize() -> void:
	var pack := PackDB.get_instance()
	check(pack.ok, "pack cargado: %d sprites, %d tiles, biomas %s" % [pack.sprites.size(), pack.tiles.size(), pack.biome_ids])
	# --- determinismo
	var a := WorldGen.new()
	var b := WorldGen.new()
	a.setup(777, 62500.0, pack)
	b.setup(777, 62500.0, pack)
	var same := true
	for cc in [Vector2i(0, 0), Vector2i(5, -3), Vector2i(-40, 22), Vector2i(3900, 10)]:
		if a.gen_chunk(cc.x, cc.y) != b.gen_chunk(cc.x, cc.y):
			same = false
	check(same, "misma semilla -> mismos datos de chunk (4 chunks, incluso a ~62 km)")
	var c := WorldGen.new()
	c.setup(778, 62500.0, pack)
	check(a.gen_chunk(5, -3) != c.gen_chunk(5, -3), "otra semilla -> chunk distinto")
	# --- suelo organico y detalles: deterministas por semilla (todos los pares ven lo mismo)
	var g := Ground.new()
	g.load_pack(pack)
	check(g.ok, "pack con suelo organico (%d capas)" % (g.layers.size() - 1))
	var same_g := true
	var decals := 0
	var differ := false
	for cc in [Vector2i(0, 0), Vector2i(5, -3), Vector2i(-40, 22), Vector2i(3900, 10)]:
		var ga := g.compose(a, a.gen_chunk(cc.x, cc.y))
		var gb := g.compose(b, b.gen_chunk(cc.x, cc.y))
		if ga["img"].get_data() != gb["img"].get_data() or ga["wet"] != gb["wet"] or ga["decals"] != gb["decals"]:
			same_g = false
		if ga["img"].get_data() != g.compose(c, c.gen_chunk(cc.x, cc.y))["img"].get_data():
			differ = true
		decals += ga["decals"]
	check(same_g, "misma semilla -> mismo suelo, variantes y detalles (4 chunks)")
	check(differ, "otra semilla -> suelo distinto")
	check(decals > 40, "hay detalles sueltos (%d en 4 chunks)" % decals)
	var t0 := Time.get_ticks_msec()
	for n in 8:
		g.compose(a, a.gen_chunk(n, 1))
	print("  info gen+suelo por chunk: %.1f ms" % ((Time.get_ticks_msec() - t0) / 8.0))
	# la altura continua coincide con los niveles del chunk
	var d := a.gen_chunk(2, 2)
	var okh := true
	for i in range(0, 16, 5):
		var lv: int = d["lv"][(i + 2) + (3 + 2) * WorldGen.W]
		if a.level(2 * 16 + i, 2 * 16 + 3) != lv:
			okh = false
	check(okh, "niveles del chunk == level()")
	# biomas y alturas variadas
	var biomes := {}
	var levels := {}
	for i in 60:
		for j in 60:
			var tx := i * 37 - 1100
			var tz := j * 37 - 1100
			biomes[a.biome_index(tx, tz)] = true
			levels[a.level(tx, tz)] = true
	check(biomes.size() >= 2, "al menos 2 biomas distintos (%d)" % biomes.size())
	check(levels.size() >= 4, "varios niveles de altura (%d)" % levels.size())
	var ramps := 0
	var waters := 0
	for i in 200:
		for j in 200:
			var lv := a.level(i * 3, j * 3)
			if a.ramp_at(i * 3, j * 3, lv) != WorldGen.NONE_RAMP:
				ramps += 1
			if a.is_water_tile(i * 3, j * 3, lv):
				waters += 1
	check(ramps > 20, "hay rampas naturales (%d)" % ramps)
	print("  info agua: ", waters)
	# --- precision a ~62 km: el suelo es estable y coherente
	var far := WorldGen.new()
	far.setup(5, 62500.0, pack)
	var h1 := far.ground_h(55000.37, 21000.61)
	var h2 := far.ground_h(55000.37, 21000.61)
	check(h1 == h2 and h1 < 1000.0, "ground_h a ~59 km es estable (%.2f)" % h1)
	# --- borde: radio de prueba pequeno
	var w := WorldGen.new()
	w.setup(42, 300.0, pack)
	var worst := 0.0
	var all_ok := true
	var blocked_h := 0.0
	for k in 24:
		var ang := k * TAU / 24.0
		var dir := Vector2(cos(ang), sin(ang))
		var st := Movement.State.new()
		Movement.place(w, st, dir.x * (w.d0 - 20.0), dir.y * (w.d0 - 20.0))
		# camina hacia fuera saltando todo el rato 40 s simulados
		for i in 40 * 60:
			Movement.step(w, st, dir, i % 20 == 0, 1.0 / 60.0)
			st.hp = 100.0
		var dist := sqrt(st.x * st.x + st.z * st.z)
		worst = maxf(worst, dist)
		if dist > w.d0 + 3.0:
			all_ok = false
	check(all_ok, "la franja del borde es infranqueable en 24 direcciones (maxima distancia alcanzada %.1f, inicio de franja %.1f, radio 300)" % [worst, w.d0])
	# lo mismo con rampas de por medio: parte desde el centro hacia 8 direcciones
	var all2 := true
	for k in 8:
		var ang2 := k * TAU / 8.0 + 0.3
		var dir2 := Vector2(cos(ang2), sin(ang2))
		var st2 := Movement.State.new()
		Movement.place(w, st2, 0.5, 0.5)
		for i in 120 * 60:
			var dd := Vector2(st2.x, st2.z)
			Movement.step(w, st2, dir2, i % 25 == 0, 1.0 / 60.0)
			st2.hp = 100.0
		if sqrt(st2.x * st2.x + st2.z * st2.z) > w.d0 + 3.0:
			all2 = false
	check(all2, "tampoco se llega al borde desde el centro")
	var cliff := absf(float(w.level(int(w.d0 + 2.0), 0)) - float(w.level(int(w.d0 - 2.0), 0)))
	check(cliff >= 4.0 or w.level(int(w.d0 + 2.0), 0) - w.level(int(w.d0 - 2.0), 0) >= 4, "acantilado en el borde >= 4 m")
	# --- dano por caida
	var s := Movement.State.new()
	Movement.place(w, s, 0.5, 0.5)
	s.y += 2.0
	s.grounded = false
	s.apex = s.y
	for i in 120:
		Movement.step(w, s, Vector2.ZERO, false, 1.0 / 60.0)
	check(s.hp == 100.0, "caer 2 m no hace dano (vida %.0f)" % s.hp)
	var s2 := Movement.State.new()
	Movement.place(w, s2, 0.5, 0.5)
	s2.y += 6.0
	s2.grounded = false
	s2.apex = s2.y
	for i in 120:
		Movement.step(w, s2, Vector2.ZERO, false, 1.0 / 60.0)
	check(s2.hp < 100.0, "caer 6 m hace dano (vida %.0f)" % s2.hp)
	var s3 := Movement.State.new()
	Movement.place(w, s3, 0.5, 0.5)
	s3.y += 40.0
	s3.grounded = false
	s3.apex = s3.y
	for i in 200:
		Movement.step(w, s3, Vector2.ZERO, false, 1.0 / 60.0)
	check(s3.dead, "caer 40 m mata")
	# salto de 1 nivel posible, de 2 niveles no
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)
