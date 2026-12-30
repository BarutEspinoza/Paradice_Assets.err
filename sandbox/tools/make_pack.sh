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
python3 "$AQUI/pack_post.py" "$TMP/pack"
python3 "$AQUI/pack_split.py" "$TMP/pack"
rm -rf "$RAIZ/pack"
mv "$TMP/pack" "$RAIZ/pack"
du -sh "$RAIZ/pack"
