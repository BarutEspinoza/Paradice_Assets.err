# © 2026 Byleem Codex.
extends RefCounted
## Pide al router por UPnP que abra el puerto y dice su dirección de internet. Sin servicios de fuera: solo se
## habla con el router. Tarda unos segundos, así que va en un hilo. Las pruebas no lo usan nunca.

const Invite := preload("res://scripts/net/invite.gd")

var _thread: Thread
var _upnp: UPNP
var _port := 0
var _result: Dictionary = {}

func start(port: int) -> void:
	_port = port
	_thread = Thread.new()
	_thread.start(_work.bind(port))

func _work(port: int) -> void:
	var u := UPNP.new()
	var res := {"ip": ""}
	if u.discover() == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() != null and u.get_gateway().is_valid_gateway() \
			and u.add_port_mapping(port, port, "Paradice", "UDP") == UPNP.UPNP_RESULT_SUCCESS:
		_upnp = u
		var ip := u.query_external_address()
		if not Invite.is_private(ip):
			res["ip"] = ip
	_result = res

## {} mientras trabaja; después {"ip": dirección de internet, o "" si el router no lo permite}.
func poll() -> Dictionary:
	if _thread != null:
		if _thread.is_alive():
			return {}
		_thread.wait_to_finish()
		_thread = null
	return _result

## Al cerrar la partida: se quita la apertura del router.
func close() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if _upnp != null:
		_upnp.delete_port_mapping(_port, "UDP")
		_upnp = null
	_result = {}
