#!/bin/bash
# Genera el ejecutable desde lo confirmado en git (HEAD). No toca el proyecto.
# Uso: exportar.sh <godot 4.6> <carpeta con las plantillas> <carpeta de salida> <windows|linux>
# pack/ y audio/ llevan .gdignore y el juego los lee como archivos sueltos: en la copia de exportación
# se marcan como «keep» para que entren tal cual en el ejecutable.
set -euo pipefail
GODOT=$1
TPL=$(cd "$2" && pwd)
mkdir -p "$3"
OUT=$(cd "$3" && pwd)
RAIZ=$(git -C "$(dirname "$0")" rev-parse --show-toplevel)
case "$4" in
	windows) PLAT="Windows Desktop"; BASE="$TPL/windows_release_x86_64.exe"; SALIDA="$OUT/Paradice.exe" ;;
	linux) PLAT="Linux"; BASE="$TPL/linux_release.x86_64"; SALIDA="$OUT/Paradice.x86_64" ;;
	*) echo "plataforma: windows o linux" >&2; exit 2 ;;
esac

COPIA=$(mktemp -d)
git -C "$RAIZ" archive HEAD:sandbox | tar -x -C "$COPIA"
rm -r "$COPIA/tests" "$COPIA/tools" "$COPIA/capturas"
rm "$COPIA/pack/.gdignore" "$COPIA/audio/.gdignore"
find "$COPIA/pack" "$COPIA/audio" -type f \( -name '*.png' -o -name '*.wav' -o -name '*.ogg' \) -print0 |
	while IFS= read -r -d '' f; do printf '[remap]\n\nimporter="keep"\n' > "$f.import"; done

# Solo para probar el ejecutable: SONDA=<script.gd> lo añade como autoload.
if [ -n "${SONDA:-}" ]; then
	cp "$SONDA" "$COPIA/sonda.gd"
	printf '\n[autoload]\n\nSonda="*res://sonda.gd"\n' >> "$COPIA/project.godot"
fi

cat > "$COPIA/export_presets.cfg" <<EOF
[preset.0]

name="juego"
platform="$PLAT"
runnable=true
export_filter="all_resources"
include_filter="*.json"
exclude_filter=""
export_path="$SALIDA"

[preset.0.options]

custom_template/release="$BASE"
binary_format/embed_pck=true
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
application/modify_resources=false
debug/export_console_wrapper=0
EOF

"$GODOT" --headless --path "$COPIA" --import
"$GODOT" --headless --path "$COPIA" --export-release juego "$SALIDA"
test -s "$SALIDA"
echo "Listo: $SALIDA"
