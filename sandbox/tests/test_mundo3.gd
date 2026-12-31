# © 2026 Byleem Codex.
# Mundo v3 (MUNDO_V3.md §12): reinos, tierra, cupos, biomas, inicio, sitios, escalones, planos y rendimiento.
#   godot --headless --path . -s tests/test_mundo3.gd              (40 semillas)
#   godot --headless --path . -s tests/test_mundo3.gd -- semillas=200
extends SceneTree

var fails := 0
var bad: Dictionary = {}     # comprobación -> [semillas que fallan]
var pack: PackDB
var sizes_in := 0
var sizes_all := 0
var land_min := 1.0
var land_max := 0.0
var prep_max := 0.0
var coast_max := 0.0

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func seed_check(c: bool, what: String, sd: int) -> void:
	if not c:
		bad[what] = bad.get(what, []) + [sd]

func make(sd: int) -> WorldGen3:
	var w: WorldGen3 = WorldGen.make(3)
	w.setup(sd, WorldMacro.RADIUS, pack, 3)
	return w

func _initialize() -> void:
	pack = PackDB.get_instance()
	var n := 40
	for a in OS.get_cmdline_user_args():
		if a.begins_with("semillas="):
			n = int(a.get_slice("=", 1))
	for sd in range(1, n + 1):
		one_seed(sd)
		if sd % 20 == 0:
			print("  ... ", sd, " semillas")
	for what in ["8 reinos en su anillo, inicio en el norte frente al mar interior", "tierra del 45 al 50 %",
			"2 a 4 cordilleras, estrechos en el ecuador y estaño tras cordillera", "cupos de bioma por reino", "3 volcánicos en reinos distintos, nunca el inicial",
			"inicio: pradera, bosque, laguna y pedregal a menos de 150 m", "inicio: campamento, sima, aldea, ruina y costa a sus distancias",
			"capitales, ciudades y 8 guaridas completas", "sitios sin solaparse", "sitios llanos, secos y sin recursos",
			"sin escalones de más de 1 nivel fuera de acantilados", "punto suelto = trozo completo"]:
		check(not bad.has(what), "%d semillas: %s %s" % [n, what, "" if not bad.has(what) else "(fallan %s)" % [bad[what].slice(0, 12)]])
	var frac := float(sizes_in) / maxi(sizes_all, 1)
	check(frac >= 0.9, "manchas de bioma de 10 a 40 km: %.1f %% (%d de %d)" % [frac * 100.0, sizes_in, sizes_all])
	print("  tierra %.1f..%.1f %%, costa del inicio como mucho a %.0f m, preparación máx. %.1f ms" % [land_min * 100.0, land_max * 100.0, coast_max, prep_max])
	general()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)

func one_seed(sd: int) -> void:
	var t0 := Time.get_ticks_usec()
	var w := make(sd)
	prep_max = maxf(prep_max, (Time.get_ticks_usec() - t0) / 1000.0)
	var m := w.macro
	kingdoms(sd, w, m)
	land(sd, w)
	biomes(sd, w, m)
	start(sd, w)
	sites(sd, w, m)
	steps(sd, w, m)

func kingdoms(sd: int, w: WorldGen3, m: WorldMacro) -> void:
	var ok := m.kingdoms.size() == 8 and w.center.x % 64 == 0 and w.center.y % 64 == 0
	var north := 0
	for k in 8:
		var r := Vector2(m.k_x[k], m.k_z[k])
		var ang := rad_to_deg(atan2(r.x, -r.y))
		var want := 22.5 + 45.0 * k
		ok = ok and r.length() >= 131900.0 and r.length() <= 148100.0 and absf(angle_difference(deg_to_rad(ang), deg_to_rad(want))) <= deg_to_rad(5.01)
		var p: Vector2 = w.kingdom(k)["pos"]
		ok = ok and w.kingdom_at(p.x, p.y) == k
		north += int(m.k_z[k] < 0.0)
	ok = ok and north == 4 and m.start_kingdom in [0, 7] and w.kingdom_at(0, 0) == m.start_kingdom
	ok = ok and w.latitude(0) < -60000.0 and w.latitude(0) > -90000.0      # templada
	seed_check(ok, "8 reinos en su anillo, inicio en el norte frente al mar interior", sd)
	var ranges := 0
	for k in 8:
		ranges += int(m.borders[k]["type"] == "cordillera")
		ok = ok and m.borders[k]["width"] >= 8000.0 and m.borders[k]["width"] <= 14000.0
	ok = ok and m.borders[1]["type"] == "estrecho" and m.borders[5]["type"] == "estrecho" and ranges >= 2 and ranges <= 4
	var tin := -1
	var res := {}
	for k in 8:
		res[w.kingdom(k)["resource"]] = k
		if w.kingdom(k)["resource"] == "estaño":
			tin = k
	var s := m.start_kingdom
	ok = ok and res.size() == 8 and ((tin == posmod(s + 1, 8) and m.borders[s]["type"] == "cordillera")
		or (tin == posmod(s - 1, 8) and m.borders[tin]["type"] == "cordillera"))
	var hemi := {}
	for g in ["especias", "seda", "madera ligera"]:
		hemi[w.kingdom(res.get(g, 0))["north"]] = true
	seed_check(ok and hemi.size() == 2, "2 a 4 cordilleras, estrechos en el ecuador y estaño tras cordillera", sd)

func land(sd: int, w: WorldGen3) -> void:
	var total := 0
	var dry := 0
	var step := 4000
	for j in range(-62, 63):
		for i in range(-62, 63):
			var x := i * step + (j & 1) * step / 2
			var z := j * step
			if x * x + z * z > 250000 * 250000:
				continue
			total += 1
			var mc := w.macro.mainland(x, z)
			dry += int(w.macro.coast(x, z, mc[0]) >= 0.0)
	var f := float(dry) / total
	land_min = minf(land_min, f)
	land_max = maxf(land_max, f)
	seed_check(f >= 0.45 and f <= 0.50, "tierra del 45 al 50 %", sd)

func biomes(sd: int, w: WorldGen3, m: WorldMacro) -> void:
	var quota := true
	var volcanic: Array = []
	for k in 8:
		var have := {}
		var warm := false
		var cold := false
		for p in m.p_x.size():
			if m.p_k[p] != k:
				continue
			have[m.p_b[p]] = int(have.get(m.p_b[p], 0)) + 1
			warm = warm or WorldMacro.band_of(m.p_z[p]) == 1
			cold = cold or absf(m.p_z[p]) > 150000.0
		quota = quota and have.get(WorldGen.R_SWAMP, 0) == 1 and have.get(WorldGen.R_MOUNTAIN, 0) == 1 \
			and have.get(WorldGen.R_FOREST, 0) >= 2 and have.get(WorldGen.R_MEADOW, 0) >= 1
		if warm:
			quota = quota and have.get(WorldGen.R_DESERT, 0) >= 1 and have.get(WorldGen.R_DRY, 0) >= 1
		if cold:
			quota = quota and have.get(WorldGen.R_SNOW, 0) >= 1 and have.get(WorldGen3.R_TAIGA, 0) >= 1
		quota = quota and (warm or cold)
		for i in have.get(WorldGen3.R_VOLCANIC, 0):
			volcanic.append(k)
	seed_check(quota, "cupos de bioma por reino", sd)
	seed_check(volcanic.size() == 3 and volcanic[0] != volcanic[1] and volcanic[1] != volcanic[2] and volcanic[0] != volcanic[2]
		and not volcanic.has(m.start_kingdom), "3 volcánicos en reinos distintos, nunca el inicial", sd)
	# tamaño de las manchas (cada 4 semillas basta: el muestreo es caro): rejilla de 2 km, sin las de menos de 8 km²
	if sd % 4 != 1:
		return
	const STEP := 2000
	const N := 250
	var grid := PackedInt32Array()
	grid.resize(N * N)
	for j in N:
		for i in N:
			var x := float((i - N / 2) * STEP)
			var z := float((j - N / 2) * STEP)
			var mc := m.mainland(x, z)
			var v := -1
			if float(mc[0]) > 0.0:
				var wp := m.warp(x, z)
				var two := m.two_parcels(x + wp.x, z + wp.y, mc[2])
				if two[0] >= 0:
					v = int(mc[2]) * 16 + m.p_b[two[0]]
			grid[i + j * N] = v
	for start_i in N * N:
		var v := grid[start_i]
		if v < 0:
			continue
		var q := PackedInt32Array([start_i])
		grid[start_i] = -1
		var head := 0
		while head < q.size():
			var c := q[head]
			head += 1
			for d in [1, -1, N, -N]:
				var o: int = c + d
				if o >= 0 and o < N * N and grid[o] == v:
					grid[o] = -1
					q.append(o)
		var area := q.size() * 4.0      # km²
		if area < 8.0:
			continue
		var diam := 2.0 * sqrt(area / PI)
		sizes_all += 1
		sizes_in += int(diam >= 10.0 and diam <= 40.0)

func start(sd: int, w: WorldGen3) -> void:
	var water := 999.0
	var forest := 0
	var cnt := {"tree": 0, "rock": 0, "pebble": 0}
	for x in range(-150, 151, 3):
		for z in range(-150, 151, 3):
			var d := Vector2(x, z).length()
			if d > 150.0:
				continue
			var s := w.sample2(x, z)
			if s.x == 0:
				water = minf(water, d)
			if s.w == WorldGen.R_FOREST:
				forest += 9
	# pedregal
	var sr := Vector2i(w.spawn_rocks)
	for x in range(sr.x - 16, sr.x + 16):
		for z in range(sr.y - 16, sr.y + 16):
			var p := w.prop_at(x, z)
			if not p.is_empty() and cnt.has(p["kind"]):
				cnt[p["kind"]] += 1
	seed_check(w.region_at(0, 0) == WorldGen.R_MEADOW and w.level(0, 0) == 1 and water < 150.0 and forest > 4000 and cnt["rock"] >= 30
		and w.spawn_rocks.length() < 150.0, "inicio: pradera, bosque, laguna y pedregal a menos de 150 m", sd)
	var dist := func(kind: int) -> float:
		var best := 1.0e9
		for s in w.sites_near(0, 0, 2000.0, kind):
			best = minf(best, s["pos"].length())
		return best
	var camp: float = dist.call(WorldMacro.K_MINER)
	var sink: float = dist.call(WorldMacro.K_SINK)
	var village: float = dist.call(WorldMacro.K_VILLAGE)
	var ruin: float = dist.call(WorldMacro.K_RUIN)
	# costa con profundidad 2: en 32 rumbos, cada 20 m
	var deep := 1.0e9
	for a in 32:
		var dir := Vector2.from_angle(TAU * a / 32.0)
		var r := 100.0
		while r < minf(deep, 3200.0):
			var q := dir * r
			var s := w.sample2(floori(q.x), floori(q.y))
			if s.y == WorldGen.W_SEA and s.z >= 2:
				deep = r
				break
			r += 20.0
	coast_max = maxf(coast_max, deep)
	seed_check(camp >= 90.0 and camp <= 140.0 and sink >= 250.0 and sink <= 400.0 and village >= 350.0 and village <= 550.0
		and ruin >= 700.0 and ruin <= 1200.0 and deep < 2700.0, "inicio: campamento, sima, aldea, ruina y costa a sus distancias", sd)

func sites(sd: int, w: WorldGen3, m: WorldMacro) -> void:
	var count := {}
	var lairs := {}
	var near_start := false
	for s in m.fixed:
		count[s["kind"]] = int(count.get(s["kind"], 0)) + 1
		if s["kind"] == WorldMacro.K_LAIR:
			lairs[s["boss"]] = true
			near_start = near_start or s["pos"].length() < 8000.0
	seed_check(count.get(WorldMacro.K_CAPITAL, 0) == 8 and count.get(WorldMacro.K_CITY, 0) == 24 and lairs.size() == 8 and not near_start
		and m.fixed.filter(func(s): return s.get("port", false)).size() == 8 and count.get(WorldMacro.K_MAST, 0) == 32,
		"capitales, ciudades y 8 guaridas completas", sd)
	# solapes: el inicio, una capital, una ciudad, una guarida y un punto cualquiera
	var spots: Array = [Vector2.ZERO, m.fixed_of(WorldMacro.K_CAPITAL, sd % 8), m.fixed_of(WorldMacro.K_CITY, sd % 8),
		m.fixed_of(WorldMacro.K_LAIR, sd % 6), w.kingdom(sd % 8)["pos"] + Vector2(17000, -9000)]
	var ok := true
	var flat := true
	for i in spots.size():
		var list := w.sites_near(spots[i].x, spots[i].y, 5000.0).filter(func(s): return s["kind"] != WorldMacro.K_MAST)
		for a in list.size():
			for b in range(a + 1, list.size()):
				if list[a]["plane"] == list[b]["plane"] and list[a]["pos"].distance_to(list[b]["pos"]) < list[a]["radius"] + list[b]["radius"] + 12.0:
					ok = false
		var seen := 0
		for s in list:
			if s["plane"] != 0 or seen >= 2:
				continue
			seen += 1
			var p := Vector2i(s["pos"])
			var r := int(s["radius"])
			var base := w.level(p.x, p.y)
			for dz in range(-r + 1, r, 5):
				for dx in range(-r + 1, r, 5):
					if dx * dx + dz * dz >= (r - 1) * (r - 1):
						continue
					var sm := w.sample2(p.x + dx, p.y + dz)
					if sm.x != base or sm.y != WorldGen.W_NONE or not w.prop_at(p.x + dx, p.y + dz).is_empty():
						flat = false
			flat = flat and w.site_at(p).get("id") == s["id"]
	seed_check(ok, "sitios sin solaparse", sd)
	seed_check(flat, "sitios llanos, secos y sin recursos", sd)

## Ventana de side x side: escalones de más de 1 nivel entre casillas vecinas fuera de acantilados.
func window(w: WorldGen3, org: Vector2i, side: int) -> int:
	var n := 0
	var lv := PackedInt32Array()
	lv.resize((side + 1) * (side + 1))
	for j in side + 1:
		for i in side + 1:
			lv[i + j * (side + 1)] = w.level(org.x + i, org.y + j)
	for j in side:
		for i in side:
			var a := lv[i + j * (side + 1)]
			for o in [Vector2i(1, 0), Vector2i(0, 1)]:
				var b := lv[i + o.x + (j + o.y) * (side + 1)]
				if absi(a - b) > 1 and not w.in_cliff_zone(org.x + i, org.y + j) and not w.in_cliff_zone(org.x + i + o.x, org.y + j + o.y):
					n += 1
	return n

func steps(sd: int, w: WorldGen3, m: WorldMacro) -> void:
	var k := m.start_kingdom
	var range_k := 0
	for i in 8:
		if m.borders[i]["type"] == "cordillera":
			range_k = i
	var mid := Vector2i((w.kingdom(range_k)["pos"] + w.kingdom((range_k + 1) % 8)["pos"]) * 0.5)
	var mt := 0
	for p in m.p_x.size():
		if m.p_b[p] == WorldGen.R_MOUNTAIN and m.p_k[p] == k:
			mt = p
	var wp := m.warp(m.p_x[mt], m.p_z[mt])
	var orgs: Array = [Vector2i(-60, -60), mid - Vector2i(60, 60), Vector2i(Vector2(m.p_x[mt], m.p_z[mt]) - wp) + w.center,
		Vector2i(m.fixed_of(WorldMacro.K_LAIR, 1)) + Vector2i(-20, -90), Vector2i(m.fixed_of(WorldMacro.K_CITY, k)) + Vector2i(60, -60)]
	var n := 0
	for org in orgs:
		n += window(w, org, 120)
	seed_check(n == 0, "sin escalones de más de 1 nivel fuera de acantilados", sd)
	# punto suelto (generador recién preparado, sin caché) = trozo completo
	var th: WorldGen3 = w.for_thread()
	var same := true
	for org in [orgs[1], orgs[3]]:
		var cc := Vector2i(org.x >> 4, org.y >> 4)
		var data := w.gen_chunk(cc.x, cc.y)
		for j in range(0, WorldGen.W, 3):
			for i in range(0, WorldGen.W, 3):
				var s := th.sample2(cc.x * 16 - WorldGen.PAD + i, cc.y * 16 - WorldGen.PAD + j)
				var idx := i + j * WorldGen.W
				same = same and data["lv"][idx] == s.x and data["reg"][idx] == s.w and data["dp"][idx] == s.z
				th._cells.clear()
				th._nodes.clear()
	seed_check(same, "punto suelto = trozo completo", sd)

func general() -> void:
	var w := make(777)
	var other := make(777)
	var t0 := Time.get_ticks_usec()
	var th: WorldGen3 = w.for_thread()
	var copy_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var same := true
	for cc in [Vector2i(0, 0), Vector2i(300, -210), Vector2i(-900, 6400)]:
		var a := w.gen_chunk(cc.x, cc.y)
		same = same and a == other.gen_chunk(cc.x, cc.y) and a == th.gen_chunk(cc.x, cc.y)
	check(same, "determinista por semilla, también en la copia de hilo")
	check(w.get_script() == WorldGen3 and w.gen == 3 and th.gen == 3 and copy_ms < 2.0, "make(3) da WorldGen3; copia para hilo en %.2f ms" % copy_ms)
	# planos: cada uno tiene su región propia (11 a 18), roca cerca y la ida y vuelta es exacta
	var planes := true
	for plane in range(1, 9):
		var q := w.to_plane(100.0, -50.0, plane)
		var tx := int(q[0])
		var tz := int(q[1])
		var rock := false
		for k in 4000:
			if w.is_rock(tx + (k % 80) - 40, tz + floori(k / 80.0) - 25):
				rock = true
				break
		planes = planes and w.plane_of(q[0], q[1]) == plane and w.sample2(tx, tz).w == 10 + plane and rock \
			and w.to_plane(q[0], q[1], 0) == [100.0, -50.0] and not w.outside(q[0], q[1]) \
			and absf(w.latitude(q[1]) - w.latitude(-50.0)) < 0.01
	check(planes and w.plane_of(0, 0) == 0 and not w.is_rock(0, 0), "planos 1 a 8: región propia, roca y ida y vuelta exacta")
	var c := Vector2(w.center)
	var far := c + Vector2(0, 249000)
	check(w.plane_of(far.x, far.y) == 0 and not w.outside(far.x, far.y) and w.outside(c.x, c.y + 250000.0)
		and w.level(int(c.x), int(c.y) + 250100) == 1000 and w.level(int(c.x), int(c.y) + 248000) > 5,
		"el borde va con el centro del disco (también al sur de S/2 desde el inicio)")
	var small := WorldGen.make(3)
	small.setup(777, 3000.0, pack, 3)
	check(small.outside(3000.0, 0.0) and not small.outside(2000.0, 0.0) and small.level(0, 0) == 1 and small.level(2900, 0) > 5,
		"un radio de pruebas recorta con montaña alrededor del inicio")
	var s0 := w.far_sample(0.5, 0.5)
	check(s0.x >= 1 and s0.y == 0 and w.map_color(0.5, 0.5).a == 1.0 and w.far_sample(c.x, c.y + 260000.0).x == 1000, "far_sample y map_color")
	# rendimiento contra la v2
	var v2 := WorldGen.make(2)
	v2.setup(777, 62500.0, pack, 2)
	# los mismos 150 trozos repartidos, separando tierra de mar (el mar cuesta mucho menos)
	var v3 := make(777)
	var us := [[0, 0], [0, 0]]     # [v2, v3] x [tierra, resto]
	var num := [0, 0]
	for k in 150:
		var cc := Vector2i((k * 397) % 3001 - 1500, (k * 911) % 3001 - 1500)
		var t := Time.get_ticks_usec()
		var a: Dictionary = v2.gen_chunk(cc.x, cc.y)
		var ta := Time.get_ticks_usec() - t
		t = Time.get_ticks_usec()
		var b: Dictionary = v3.gen_chunk(cc.x, cc.y)
		var tb := Time.get_ticks_usec() - t
		var i := 0 if a["wt"].count(1) < 100 and b["wt"].count(1) < 100 else 1
		us[0][i] += ta
		us[1][i] += tb
		num[i] += 1
	var land2: float = us[0][0] / 1000.0 / num[0]
	var land3: float = us[1][0] / 1000.0 / num[0]
	var all2: float = (us[0][0] + us[0][1]) / 150000.0
	var all3: float = (us[1][0] + us[1][1]) / 150000.0
	print("  gen_chunk en tierra (%d trozos): v2 %.2f ms, v3 %.2f ms; media de los 150: v2 %.2f, v3 %.2f" % [num[0], land2, land3, all2, all3])
	# objetivo: no más lento que v2. Se admite un 30 % de margen en tierra (hay más bosque, y por tanto más recursos)
	check(land3 <= land2 * 1.3, "gen_chunk v3 en tierra: %.0f %% del de v2" % [100.0 * land3 / land2])
	check(prep_max < 300.0, "preparar la semilla: máximo %.1f ms" % prep_max)
	# dibujo: suelo y malla de un trozo en una región nueva
	var g := Ground.new()
	g.load_pack(pack)
	var drawn := 0
	for region in [WorldGen3.R_VOLCANIC, WorldGen3.R_TAIGA]:
		var m := w.macro
		for p in m.p_x.size():
			if m.p_b[p] != region:
				continue
			var wp := m.warp(m.p_x[p], m.p_z[p])
			var at := Vector2i(Vector2(m.p_x[p], m.p_z[p]) - wp) + w.center
			if w.region_at(at.x, at.y) != region:
				continue
			var data := w.gen_chunk(at.x >> 4, at.y >> 4)
			drawn += int(not ChunkBuilder.build(w, data, g.compose(w, data), g, g.phase(w)).is_empty() and WorldGen.REGION_NAMES[region] != "")
			break
	check(drawn == 2, "volcánico y taiga se generan y dibujan con el arte prestado")
