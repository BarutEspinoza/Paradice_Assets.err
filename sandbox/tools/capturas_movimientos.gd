# © 2026 Byleem Codex.
# Capturas de nado, ataque corriendo, comer y cojera (necesita pantalla, p. ej. xvfb):
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s tools/capturas_movimientos.gd
extends "res://tools/capturas.gd"

var m: Node
var p: Player

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

## Sin arboles ni arbustos que tapen (la camara mira desde +z).
func clear(wg: WorldGen, x: int, z: int) -> bool:
	for dx in range(-4, 5):
		for dz in range(-3, 9):
			var pr: Dictionary = wg.prop_at(x + dx, z + dz)
			if not pr.is_empty() and pr["kind"] in ["tree", "bush", "rock"]:
				return false
	return true

func close(name: String) -> void:
	m.hud.craft_panel.visible = false
	await process_frame
	await shot_zoom(m, name, 0.4)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	m = make_main("Mov", true)
	await process_frame
	m.start_solo(2024, 62500.0, "Byleem", Color(0.95, 0.35, 0.35))
	await wait_chunks(m, 30)
	p = m.local_player
	p.equip("main_hand", "sword")
	var wg: WorldGen = m.world.wg
	# agua profunda con orilla cercana
	var spot := Vector2.ZERO
	for r in range(30, 700):
		for k in 240:
			var t := Vector2(int(r * cos(k * TAU / 240.0)), int(r * sin(k * TAU / 240.0)))
			if spot == Vector2.ZERO and wg.deep_water(t.x + 0.5, t.y + 0.5) and not wg.tile_is_water(t.x - 2.5, t.y + 0.5) and clear(wg, int(t.x), int(t.y)):
				spot = t + Vector2(0.5, 0.5)
	p.teleport(spot.x, spot.y)
	await wait_chunks(m, 40)
	await ticks(40)
	await close("30_flotando")
	p.injected_dir = Vector2(0, -1)
	await ticks(4)
	p.injected_dir = Vector2(0.1, 1)
	await ticks(16)
	await close("31_nadando")
	p.injected_dir = Vector2(-1, 0)
	var t0 := Time.get_ticks_msec()
	while p.swimming and Time.get_ticks_msec() - t0 < 8000:
		await physics_frame
	await ticks(3)
	await close("32_vadeando")
	p.injected_dir = Vector2.ZERO
	var land := Vector2.ZERO
	for r in range(3, 300):
		for k in 90:
			var t := Vector2i(int(r * cos(k * TAU / 90.0)), int(r * sin(k * TAU / 90.0)))
			if land == Vector2.ZERO and not wg.tile_is_water(t.x + 0.5, t.y + 0.5) and clear(wg, t.x, t.y) and clear(wg, t.x + 4, t.y) \
					and wg.level(t.x, t.y) == wg.level(t.x + 6, t.y + 1):
				land = Vector2(t.x + 0.5, t.y + 0.5)
	p.teleport(land.x, land.y)
	await wait_chunks(m, 30)
	await ticks(40)
	p.sprint_lock = false
	p.injected_dir = Vector2(1, 0.15)
	await ticks(20)
	p.request_attack()
	while "_attack_" in p.action and p.action_t * 18.0 < 3.6:
		await physics_frame
	await close("33_atacar_corriendo")
	p.injected_dir = Vector2.ZERO
	await ticks(50)
	p.facing = 0.3
	m.world.give(1, "bayas", 3, true)
	m._eat()
	await ticks(36)
	await close("34_comiendo")
	await ticks(50)
	p.take_damage(80.0)
	await ticks(40)
	p.injected_dir = Vector2(1, 0.2)
	await ticks(35)
	await close("35_cojeando")
	p.injected_dir = Vector2.ZERO
	p.take_damage(10.0, Vector2(p.px, p.pz + 2.0))
	await ticks(8)
	await close("36_golpe_frente")
	print("FPS ", Engine.get_frames_per_second())
	m.queue_free()
	await process_frame
	quit(0)
