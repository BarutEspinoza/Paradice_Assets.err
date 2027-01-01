# © 2026 Byleem Codex.
extends RefCounted
## Código de invitación (D17) sin servidor propio: dirección IPv4 y puerto en 12 caracteres con dígito de
## control. No es una contraseña: quien lo tenga puede entrar.

const ABC := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"   # sin I, L, O ni U

static func _check(n: int) -> int:
	var c := 0
	for i in 6:
		c = (c * 31 + ((n >> (i * 8)) & 0xff) + 7) % 4093
	return c

static func encode(ip: String, port: int) -> String:
	var parts := ip.split(".")
	if parts.size() != 4 or port <= 0 or port > 65535:
		return ""
	var n := 0
	for part in parts:
		if not part.is_valid_int() or int(part) < 0 or int(part) > 255:
			return ""
		n = (n << 8) | int(part)
	n = (n << 16) | port
	var full := (n << 12) | _check(n)        # 48 + 12 = 60 bits
	var out := ""
	for i in 12:
		out += ABC[(full >> (55 - i * 5)) & 31]
		if i == 3 or i == 7:
			out += "-"
	return out

## {"ip", "port"} o {} si no es un código bueno.
static func decode(code: String) -> Dictionary:
	var c := code.to_upper().replace("-", "").replace(" ", "").replace("O", "0").replace("I", "1").replace("L", "1")
	if c.length() != 12:
		return {}
	var full := 0
	for ch in c:
		var v := ABC.find(ch)
		if v < 0:
			return {}
		full = (full << 5) | v
	var n := full >> 12
	var port := n & 0xffff
	if _check(n) != (full & 0xfff) or port == 0:
		return {}
	var a := n >> 16
	return {"ip": "%d.%d.%d.%d" % [(a >> 24) & 255, (a >> 16) & 255, (a >> 8) & 255, a & 255], "port": port}

## Lo que se escribe para unirse: código, «ip», «ip:puerto» o nombre de equipo.
static func parse(text: String, default_port: int) -> Dictionary:
	var t := text.strip_edges()
	var got := decode(t)
	if not got.is_empty():
		return got
	var port := default_port
	if t.count(":") == 1:
		var p := t.get_slice(":", 1)
		if p.is_valid_int() and int(p) > 0 and int(p) <= 65535:
			port = int(p)
			t = t.get_slice(":", 0)
	return {"ip": t, "port": port}

## Dirección de casa (red local) de este equipo.
static func local_ip() -> String:
	var all := IP.get_local_addresses()
	for prefix in ["192.168.", "10.", "172."]:
		for a in all:
			if a.begins_with(prefix) and a.count(".") == 3 and (prefix != "172." or is_private(a)):
				return a
	return "127.0.0.1"

## Direcciones que desde internet no se alcanzan (casa, operador con NAT compartido, el propio equipo).
static func is_private(ip: String) -> bool:
	var p := ip.split(".")
	if p.size() != 4:
		return true
	var a := int(p[0])
	var b := int(p[1])
	return a == 0 or a == 10 or a == 127 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31) \
		or (a == 100 and b >= 64 and b <= 127) or (a == 169 and b == 254)
