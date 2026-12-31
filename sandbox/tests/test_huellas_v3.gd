# © 2026 Byleem Codex.
# El terreno de los mundos v3 está congelado: si estas huellas cambian, las partidas creadas cambiarían de mapa.
# Para grabarlas de nuevo (solo antes de publicar o con un generador nuevo): añade -- grabar
#   godot --headless --path . -s tests/test_huellas_v3.gd
extends SceneTree

const SEEDS := [777, 2024]
## chunk relativo al inicio, plano
const SPOTS := [[0, 0, 0], [21, 2, 0], [-40, 35, 0], [700, -900, 0], [-3000, 5000, 0], [2, 3, 1], [30, -20, 2], [-25, 18, 3], [9, 9, 4], [10, 70, 5], [-8, 90, 6]]
const FILE := "res://tests/fixtures/huellas_v3.json"

func _initialize() -> void:
	var now := {}
	for sd in SEEDS:
		var w := WorldGen.make(3)
		w.setup(sd, 250000.0, PackDB.get_instance(), 3)
		for s in SPOTS:
			var q: Array = w.to_plane(float(s[0] * 16), float(s[1] * 16), int(s[2]))
			now["%d:%s" % [sd, s]] = var_to_str(w.gen_chunk(floori(q[0] / 16.0), floori(q[1] / 16.0))).md5_text()
	if "grabar" in OS.get_cmdline_user_args():
		FileAccess.open(FILE, FileAccess.WRITE).store_string(JSON.stringify(now, " "))
		print("grabadas ", now.size())
		quit()
		return
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	var fails := 0
	for k in now:
		if now[k] != old.get(k, ""):
			fails += 1
			print("  FALLO huella ", k)
	if fails == 0:
		print("  ok   ", now.size(), " trozos del mundo v3 idénticos")
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)
