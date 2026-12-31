# © 2026 Byleem Codex.
class_name AttackTokens
extends RefCounted
## Fichas de ataque: solo unos pocos atacan a la vez al mismo rival; el resto espera, cubre o se cubre.

var _held: Dictionary = {}       # rival -> {atacante: [clase, hasta]}

func clear() -> void:
	_held.clear()

func holds(who: int, foe: int) -> bool:
	return _held.get(foe, {}).has(who)

func count(foe: int, kind: String) -> int:
	var n := 0
	for who in _held.get(foe, {}):
		n += int(_held[foe][who][0] == kind)
	return n

## true si `who` ya tiene ficha contra `foe` o queda una libre.
func take(who: int, foe: int, kind: String, limit: int, until: float) -> bool:
	if holds(who, foe):
		_held[foe][who][1] = until
		return true
	if count(foe, kind) >= limit:
		return false
	release(who)
	if not _held.has(foe):
		_held[foe] = {}
	_held[foe][who] = [kind, until]
	return true

func release(who: int) -> void:
	for foe in _held.keys():
		_held[foe].erase(who)
		if _held[foe].is_empty():
			_held.erase(foe)

func prune(now: float) -> void:
	for foe in _held.keys():
		for who in _held[foe].keys():
			if now > float(_held[foe][who][1]):
				_held[foe].erase(who)
		if _held[foe].is_empty():
			_held.erase(foe)
