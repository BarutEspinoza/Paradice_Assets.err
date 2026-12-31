# Contrato de la etapa 3
© 2026 Byleem Codex.

## Especies (`kind`)
`vaca`, `buey`, `caballo`, `cerdo`, `oveja`, `cabra`, `gallina`, `pato`, `conejo`, `zorro`. Cría: `young = true`.
Abejas y avispones: enjambres, no animales (`abejas`, `avispon`).

## Vida animal (`scripts/animals/`, `world.animals`, `data/animales.json`)
- Autoridad del servidor; los clientes ven lo mismo. Cada animal es un nodo bajo `World` en el grupo `animal` con
  `kind`, `young`, `state` (`idle`, `walk`, `eat`, `sleep`, `follow`, `flee`), `health` (`sano`, `hambre`, `enfermo`, `moribundo`) y `combat_pos()`.
- El hambre solo corre con alguien en la partida (recomendado en el plan).
- Para los edificios (carril 3-C): `world.animals.worker_for(casilla, kinds) -> nodo o null` (sano y alimentado, asignado a ese edificio),
  `world.animals.assign(nodo, casilla)`.
- Se guardan en el mundo, clave `animals` (versión 6, la cierra integración).

## Arte (`sandbox/pack/animals/<kind>[_cria]/<anim>.png` + `anim.json`)
Animaciones `reposo`, `andar`, `comer`, `dormir`, `enfermo`; 8 direcciones; mismo formato que `pack/enemies`.
Sin dibujo, el juego usa uno sencillo: el carril 3-B no espera al arte.

## Audio
Se deduce de `kind`, `young`, `state`, `health`. Los animales no llaman al audio.
