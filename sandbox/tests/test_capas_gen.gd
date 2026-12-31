# © 2026 Byleem Codex.
# Planos, agujeros y vetas del mundo v3 (explore/planos_gen.gd).
#   godot --headless --path . -s tests/test_capas_gen.gd
extends SceneTree

const VEINS := 20000
const REACH := 60          # casillas que hay que poder alejarse de un agujero andando
const SEEDS := [777, 1, 4242, 90210, 31337]

var fails := 0
var pack: PackDB
var _job_result: Dictionary = {}

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func make(sd: int) -> WorldGen3:
	var w: WorldGen3 = WorldGen.make(3)
	w.setup(sd, 250000.0, pack, 3)
	return w

func off(plane: int) -> Vector2i:
	return WorldGen3.PLANE_OFF[plane] * WorldGen3.PLANE_S

func ms(t0: int) -> float:
	return (Time.get_ticks_usec() - t0) / 1000.0

# ---------------------------------------------------------------- vetas

func ores(w: WorldGen3) -> void:
	var tin := 0
	for k in 8:
		if w.macro.kingdoms[k]["resource"] == "estaño":
			tin = k
	var areas := [["estaño", tin], ["sin estaño", (tin + 3) % 8]]
	for plane in 5:
		for area in areas:
			if plane == 0 and area[0] == "sin estaño":
				continue
			var at := Vector2i(w.kingdom(area[1])["pos"])
			var count := {}
			var n := 0
			var cells := 0
			var side := 400
			var cz := -side / 2
			while n < VEINS:
				for cx in range(-side / 2, side / 2):
					var v := w.planos.vein(w, plane, (at.x >> 3) + cx, (at.y >> 3) + cz)
					cells += 1
					if not v.is_empty() and n < VEINS:
						count[v["m"]] = int(count.get(v["m"], 0)) + 1
						n += 1
				cz += 1
			var want := w.planos.shares(plane, area[0] == "estaño")
			var worst := 0.0
			for m in want:
				var name: String = w.planos.unique_name() if m == "unico" else m
				worst = maxf(worst, absf(100.0 * int(count.get(name, 0)) / n - float(want[m])))
			check(worst <= 1.5 and count.size() == want.size(), "capa %d (%s): %d vetas, %d minerales, desvío máximo %.2f puntos (celdas con veta %.0f %%)"
				% [plane, area[0], n, count.size(), worst, 100.0 * n / cells])
	var sum := 0.0
	for plane in 5:
		var total := 0.0
		for m in w.planos.data["capas"][str(plane)]:
			total += float(w.planos.data["capas"][str(plane)][m])
		sum += absf(total - 100.0)
	check(sum < 0.01, "cada columna de minerales.json suma 100")
	# volcánico: ×1,5 vetas en los planos 3 y 4
	var volc := Vector2i.ZERO
	var m := w.macro
	for p in m.p_x.size():
		if m.p_b[p] == WorldGen3.R_VOLCANIC:
			var wp := m.warp(m.p_x[p], m.p_z[p])
			volc = Vector2i(Vector2(m.p_x[p], m.p_z[p]) - wp) + w.center
			if w.far_sample(volc.x, volc.y).w == WorldGen3.R_VOLCANIC:
				break
	var rich := 0
	var poor := 0
	for cz in range(-20, 20):
		for cx in range(-20, 20):
			var sx := (volc.x >> 3) + cx
			var sz := (volc.y >> 3) + cz
			if w.far_sample(sx * 8 + 4, sz * 8 + 4).w != WorldGen3.R_VOLCANIC:
				continue
			rich += int(not w.planos.vein(w, 3, sx, sz).is_empty())
			poor += int(not w.planos.vein(w, 2, sx, sz).is_empty())
	var q := w.to_plane(volc.x, volc.y, 3)
	check(w.richness(q[0], q[1]) == 1.5 and w.richness(volc.x, volc.y) == 1.0 and rich > poor,
		"volcánico: riqueza 1,5 en el plano 3 (%d celdas con veta frente a %d en el plano 2)" % [rich, poor])

# ---------------------------------------------------------------- agujeros

## Suelo por el que se anda (ni roca, ni lava, ni agua).
func dry(w: WorldGen3, t: Vector2i) -> bool:
	var s := w.sample2(t.x, t.y)
	return s.x >= 1 and s.x <= 2 if w.plane_of(t.x, t.y) != 0 else s.x >= 1 and s.x < 1000 and s.y == 0

## ¿Desde `from` se puede alejar `reach` casillas andando (desniveles de 1 como mucho)?
func escapes(w: WorldGen3, from: Vector2i, reach: int) -> bool:
	var seen := {from: true}
	var queue: Array = [from]
	var i := 0
	# primero lo más lejano sería más rápido, pero en anchura basta: el radio es corto
	while i < queue.size() and queue.size() < 40000:
		var t: Vector2i = queue[i]
		i += 1
		if maxi(absi(t.x - from.x), absi(t.y - from.y)) >= reach:
			return true
		var lv := w.level(t.x, t.y)
		for d in WorldGen.DIRS:
			var n: Vector2i = t + d
			if not seen.has(n):
				seen[n] = true
				if dry(w, n) and absi(w.level(n.x, n.y) - lv) <= 1:
					queue.append(n)
	return false

## Sala de 4 m: casillas de suelo en un disco de radio 4 alrededor del centro del agujero.
func room(w: WorldGen3, c: Vector2) -> bool:
	for dz in range(-4, 5):
		for dx in range(-4, 5):
			var t := Vector2i(floori(c.x) + dx, floori(c.y) + dz)
			if Vector2(t.x + 0.5, t.y + 0.5).distance_to(c) < 4.0 and not dry(w, t):
				return false
	return true

func holes() -> void:
	var total := [0, 0, 0]
	var bad_floor: Array = []
	var bad_way: Array = []
	var close := 999.0
	var mouths := 0
	var sizes := {}
	for sd in SEEDS:
		var w := make(sd)
		for level in 3:
			var found := 0
			var k := 0
			while found < (8 if sd == 777 else 4) and k < 400:
				k += 1
				var g: int = PlanosGen.HOLE_CELL[level]
				var h := w.planos.hole(w, level, (k * 37) % 61 - 30 + (w.center.x / g if k % 2 == 0 else 0), (k * 53) % 47 - 23)
				if h.is_empty():
					continue
				found += 1
				total[level] += 1
				sizes[h["size"]] = true
				mouths += int(h["kind"] == "boca")
				for plane in [level, level + 1]:
					var c: Vector2 = h["c"] + Vector2(off(plane))
					var t: Vector2i = h["t"] + off(plane)
					var ok := true
					for dz in h["size"]:
						for dx in h["size"]:
							ok = ok and dry(w, t + Vector2i(dx, dz))
					if plane > 0:
						ok = ok and room(w, c)
					else:
						for dz in h["size"]:
							for dx in h["size"]:
								ok = ok and w.prop_at(t.x + dx, t.y + dz).is_empty()
					if not ok:
						bad_floor.append([sd, plane, h["t"]])
					if not escapes(w, t, REACH if plane > 0 else 20):
						bad_way.append([sd, plane, h["t"]])
				# a distancia de los demás agujeros
				for o in w.holes_near(h["c"].x + off(level).x, h["c"].y + off(level).y, 30.0):
					var p: Vector2 = Vector2(o["t"] - off(o["from"])) + Vector2.ONE * o["size"] * 0.5
					if not (o["from"] == level and p == h["c"]):
						close = minf(close, p.distance_to(h["c"]))
	check(total[0] >= 24 and total[1] >= 24 and total[2] >= 24, "simas revisadas: %d (0→1), %d (1→2), %d (2→3); %d bocas" % [total[0], total[1], total[2], mouths])
	check(sizes.has(1) and sizes.has(2) and sizes.has(3) and mouths > 0, "hay agujeros de 1, 2 y 3 y bocas de cueva")
	check(bad_floor.is_empty(), "los dos extremos tienen suelo seco y sala de 4 m %s" % [bad_floor.slice(0, 4)])
	check(bad_way.is_empty(), "desde los dos extremos se anda lejos (%d casillas bajo tierra) %s" % [REACH, bad_way.slice(0, 4)])
	check(close >= 8.0, "agujeros separados al menos 8 m (mínimo %.0f)" % close)

func no_deep(w: WorldGen3) -> void:
	var n := 0
	var seen := 0
	for k in 12:
		var p := Vector2(k * 4100 - 20000, k * 1700 - 9000)
		for plane in [3, 4]:
			var q := w.to_plane(p.x, p.y, plane)
			for h in w.holes_near(q[0], q[1], 3000.0):
				seen += 1
				n += int(h["from"] >= 3)
		var deep := w.to_plane(p.x, p.y, 4)
		n += w.holes_near(deep[0], deep[1], 5000.0).size()     # al Corazón no llega ni sale ninguna
	check(n == 0 and seen > 0, "ninguna sima 3→4 (%d llegadas al plano 3 vistas)" % seen)

func start(sd: int) -> void:
	var w := make(sd)
	var sink := {}
	for h in w.holes_near(0.0, 0.0, 420.0):
		if h["from"] == 0 and h["size"] == 2 and (Vector2(h["t"]) + Vector2.ONE).length() >= 248.0:
			var s := w.planos.sink()
			if h["t"] == s["t"]:
				sink = h
	if sink.is_empty():
		check(false, "semilla %d: sima 2×2 a 250-400 m" % sd)
		return
	var t: Vector2i = sink["t"] + off(1)
	var dist: float = (Vector2(sink["t"]) + Vector2.ONE).length()
	# hierro a la vista: roca con hierro junto a un suelo al que se llega desde la sima
	var seen := {t: true}
	var queue: Array = [t]
	var i := 0
	var iron := 0
	var iron_d := 999.0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for d in WorldGen.DIRS:
			var n: Vector2i = c + d
			if seen.has(n) or Vector2(n - t).length() > 45.0:
				continue
			seen[n] = true
			if dry(w, n):
				queue.append(n)
			elif w.is_rock(n.x, n.y) and w.ore_at(n.x, n.y) == "hierro":
				iron += 1
				iron_d = minf(iron_d, Vector2(n - t).length())
	check(dist <= 402.0 and iron >= 3 and room(w, Vector2(t) + Vector2.ONE) and escapes(w, t, REACH),
		"semilla %d: sima 2×2 a %.0f m, sala, túnel y %d casillas de hierro a la vista (la más cercana a %.0f m)" % [sd, dist, iron, iron_d])

# ---------------------------------------------------------------- túnel de 1 m

## Busca una casilla de suelo con `len` casillas de roca maciza (y sus lados) hacia el este.
func rock_front(w: WorldGen3, plane: int, len: int) -> Vector2i:
	for k in 40000:
		var t := Vector2i((k % 200) * 3, (k / 200) * 3) + off(plane) + Vector2i(1000, 1000)
		if not dry(w, t) or w.level(t.x, t.y) != 1:
			continue
		var ok := true
		for dx in range(1, len + 2):
			for dz in range(-1, 7):
				ok = ok and w.is_rock(t.x + dx, t.y + dz)
			if not ok:
				break
		if ok:
			return t
	return Vector2i.ZERO

func walk(w: WorldGen3, s: Movement.State, goal: Vector2) -> bool:
	for i in 900:
		var d := goal - Vector2(s.x, s.z)
		if d.length() < 0.12:
			return true
		Movement.step(w, s, d.normalized() * minf(1.0, d.length() * 3.0), false, 1.0 / 60.0)
	return false

func tunnel(w: WorldGen3) -> void:
	for plane in [1, 2, 3, 4]:
		var from := rock_front(w, plane, 7)
		if from == Vector2i.ZERO:
			check(false, "plano %d: no se encontró pared para excavar" % plane)
			continue
		var s := Movement.State.new()
		Movement.place(w, s, from.x + 0.5, from.y + 0.5)
		var before := walk(w, s, Vector2(from.x + 3.5, from.y + 0.5))
		# en L, de 1 m de ancho: 6 casillas al este y 5 al sur
		var path: Array = []
		for dx in range(1, 7):
			path.append(from + Vector2i(dx, 0))
		for dz in range(1, 6):
			path.append(from + Vector2i(6, dz))
		for t in path:
			w.carve(t)
		Movement.place(w, s, from.x + 0.5, from.y + 0.5)
		var went := walk(w, s, Vector2(from.x + 6.5, from.y + 0.5)) and walk(w, s, Vector2(from.x + 6.5, from.y + 5.5))
		var back := walk(w, s, Vector2(from.x + 6.5, from.y + 0.5)) and walk(w, s, Vector2(from.x + 0.5, from.y + 0.5))
		var walls := w.is_rock(from.x + 3, from.y + 1) and w.ground_h(from.x + 3.5, from.y + 1.5) > 3.5 and w.ore_at(from.x + 3, from.y) == "" \
			and w.sample2(from.x + 3, from.y).x == 1
		check(not before and went and back and walls, "plano %d: túnel excavado de 1 m en L, ida y vuelta andando; la pared sigue chocando" % plane)

# ---------------------------------------------------------------- terreno

func terrain(w: WorldGen3) -> void:
	var at := Vector2i(1200, -800)
	var names := ["subsuelo", "cavernas", "profundo", "corazón"]
	for plane in range(1, 5):
		var count := {"roca": 0, "suelo": 0, "agua": 0, "lava": 0}
		for dz in range(-120, 120, 2):
			for dx in range(-120, 120, 2):
				var s := w.sample2(at.x + dx + off(plane).x, at.y + dz + off(plane).y)
				count["agua" if s.x == 0 else ("lava" if s.y == WorldGen3.W_LAVA else ("roca" if s.x == 4 else "suelo"))] += 1
		var n := 14400.0
		print("  plano %d %s: roca %.0f %%, suelo %.0f %%, agua %.0f %%, lava %.0f %%" % [plane, names[plane - 1], 100 * count["roca"] / n,
			100 * count["suelo"] / n, 100 * count["agua"] / n, 100 * count["lava"] / n])
		check(count["roca"] > n * 0.1 and count["suelo"] > n * 0.1 and (plane != 2 or count["agua"] > 0) and (plane != 4 or count["lava"] > n * 0.08),
			"plano %d: reparto de terreno" % plane)
		check(escapes(w, first_floor(w, at + off(plane)), 100), "plano %d: la red permite alejarse 100 m" % plane)
	# fondos: solo donde la superficie es mar de su profundidad
	var ok := true
	var floors := [0, 0, 0]
	var k := w.macro.start_kingdom
	for a in 64:
		var dir := Vector2.from_angle(TAU * a / 64.0)
		for r in range(100, 14000, 90):
			var p := Vector2i(dir * r)
			var surf := w.sample2(p.x, p.y)
			for plane in [5, 6, 7]:
				var s := w.sample2(p.x + off(plane).x, p.y + off(plane).y)
				if s.x < 4:
					floors[plane - 5] += 1
					ok = ok and surf.y == WorldGen.W_SEA and (surf.z <= 2 if plane == 5 else surf.z == plane - 3)
				ok = ok and s.y == 0 and s.w == 10 + plane
	check(ok and floors[0] > 0 and floors[1] > 0, "fondos 5-7 solo bajo mar de su profundidad (muestras %s, reino %d)" % [floors, k])
	# interiores
	var wreck := {}
	for j in range(-10, 10):
		for i in range(-10, 10):
			if wreck.is_empty():
				wreck = w.macro.grid_site(WorldMacro.K_WRECK, i, j)
	var inside := false
	if not wreck.is_empty():
		var p := Vector2i(wreck["pos"]) + off(8)
		inside = w.sample2(p.x, p.y).x == 1 and w.sample2(p.x + 9, p.y).x == 4
	check(inside, "plano 8: sala en la posición de un pecio y pared fuera")

func first_floor(w: WorldGen3, near: Vector2i) -> Vector2i:
	for k in 4000:
		var t := near + Vector2i(Vector2.from_angle(k * 2.39996) * sqrt(float(k)))
		if dry(w, t):
			return t
	return near

func same_data(a: Dictionary, th: WorldGen3, cc: Vector2i) -> bool:
	for j in range(0, WorldGen.W, 2):
		for i in range(0, WorldGen.W, 2):
			th.planos._cells.clear()
			th._cells.clear()
			th._nodes.clear()
			var s := th.sample2(cc.x * 16 - WorldGen.PAD + i, cc.y * 16 - WorldGen.PAD + j)
			var idx := i + j * WorldGen.W
			if a["lv"][idx] != s.x or a["reg"][idx] != s.w or a["dp"][idx] != s.z:
				return false
	return true

func _job(w: WorldGen3, cc: Vector2i) -> void:
	_job_result = w.gen_chunk(cc.x, cc.y)

func consistency(w: WorldGen3) -> void:
	var same := true
	var threaded := true
	var built := 0
	var ground := Ground.new()
	ground.load_pack(pack)
	var sink: Vector2i = w.planos.sink()["t"]
	var times: Array = []
	for plane in 9:
		var t: Vector2i = sink + off(plane)
		var cc := Vector2i(t.x >> 4, t.y >> 4)
		if plane > 0:
			w.carve(t + Vector2i(7, 7))
		var t0 := Time.get_ticks_usec()
		var data := w.for_thread().gen_chunk(cc.x, cc.y)
		times.append(snappedf(ms(t0), 0.1))
		same = same and same_data(data, w.for_thread(), cc)
		var th: WorldGen3 = w.for_thread()
		var id := WorkerThreadPool.add_task(_job.bind(th, cc))
		WorkerThreadPool.wait_for_task_completion(id)
		threaded = threaded and _job_result == data and data == w.gen_chunk(cc.x, cc.y)
		var meshes := ChunkBuilder.build(th, data, ground.compose(th, data), ground, ground.phase(th))
		built += int(not meshes.is_empty())
	check(same, "punto suelto = trozo, en los planos 0 a 8")
	check(threaded, "mismo resultado en un hilo, con casillas excavadas")
	check(built == 9, "los 9 planos se generan y dibujan")
	print("  gen_chunk con copia nueva, planos 0-8 (ms): ", times)
	var t0 := Time.get_ticks_usec()
	for i in 20:
		w.for_thread()
	var copy := ms(t0) / 20.0
	check(copy < 2.0, "copia para hilo %.2f ms" % copy)
	# rendimiento de trozos vecinos bajo tierra
	for plane in [1, 2, 3, 4, 5]:
		var t1 := Time.get_ticks_usec()
		var mesh_ms := 0.0
		for j in 4:
			for i in 4:
				var th: WorldGen3 = w.for_thread()
				var data := th.gen_chunk((off(plane).x >> 4) + 40 + i, (off(plane).y >> 4) + 40 + j)
				var t2 := Time.get_ticks_usec()
				ChunkBuilder.build(th, data, ground.compose(th, data), ground, ground.phase(th))
				mesh_ms += ms(t2)
		print("  plano %d: datos %.1f ms y dibujo %.1f ms por trozo" % [plane, (ms(t1) - mesh_ms) / 16.0, mesh_ms / 16.0])

func _initialize() -> void:
	pack = PackDB.get_instance()
	var w := make(777)
	ores(w)
	holes()
	no_deep(w)
	for sd in SEEDS:
		start(sd)
	tunnel(make(777))
	terrain(w)
	consistency(make(777))
	print("FALLOS: %d" % fails)
	quit(1 if fails > 0 else 0)
