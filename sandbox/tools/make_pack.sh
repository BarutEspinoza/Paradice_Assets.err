#!/usr/bin/env bash
# © 2026 Byleem Codex.
# Regenera sandbox/pack/ con el pack REAL de pixmotor (res 48 = 24 px/m, tiles de 24 px = 1 m; estilo pixel y transiciones orgánicas).
# Uso: tools/make_pack.sh [RUTA/pixmotor-cli]    (por defecto pixmotor-cli del PATH o $PIXMOTOR_CLI)
# Alternativa sin compilar el motor: python3 tools/make_placeholder_pack.py
set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="$(cd "$AQUI/.." && pwd)"
CLI="${1:-${PIXMOTOR_CLI:-pixmotor-cli}}"
CATALOGO="${PIXMOTOR_CATALOG:-$RAIZ/../catalog}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
"$CLI" pack --catalog "$CATALOGO" --res 48 --style pixel --grade vivid --transitions organic --ids "$AQUI/pack_ids.txt" \
  --characters persona:3:herrero,persona:11:mago,persona:5:aldeano,persona:8:guardia,persona:2:granjero,persona:4:minero,persona:6:mercader,persona:9:aventurero,dog,cat,pig \
  --biome bosque,nieve,playa \
  --tiles t_elev_cliff_montana_pasto,t_elev_cliff_nieve_roca \
  --keep-anims idle,shake,hit,cracking,break,fall,open,close,grow,walk,run \
  --max-sheet-kb 700 --jobs "$(nproc)" --out "$TMP/pack"
# las palmeras están inclinadas y se notan al girar la cámara: 4 vistas (45°) aunque pasen del tope de 700 KiB
"$CLI" pack --catalog "$CATALOGO" --res 48 --style pixel --grade vivid --transitions organic \
  --ids <(printf 'nat_palm_coconut\nnat_palm_short\n') --biome bosque \
  --keep-anims idle,shake,hit,cracking,break,fall,open,close,grow,walk,run --max-sheet-kb 800 --out "$TMP/vistas"
python3 "$AQUI/pack_views.py" "$TMP/pack" "$TMP/vistas"
python3 "$AQUI/pack_post.py" "$TMP/pack"
python3 "$AQUI/pack_split.py" "$TMP/pack"
rm -rf "$RAIZ/pack"
mv "$TMP/pack" "$RAIZ/pack"
# enemigos: las hojas animadas aprobadas salen de docs/diseno/enemigos/anim (se regeneran con gen_anim.py)
ANIM="$RAIZ/../docs/diseno/enemigos/anim"
mkdir -p "$RAIZ/pack/enemies"
cp "$ANIM/anim.json" "$RAIZ/pack/enemies/"
for especie in limo_bosque jabali lobo oso ave; do
  mkdir -p "$RAIZ/pack/enemies/$especie"
  cp "$ANIM/$especie/"*.png "$RAIZ/pack/enemies/$especie/"
done
# fauna de granja, zorro, vagón, montón y máquina del vivero: se generan con el mismo motor
python3 "$RAIZ/../docs/diseno/fauna/gen_fauna.py" --cli "$CLI" --out "$RAIZ/pack/animals"
du -sh "$RAIZ/pack"
