# © 2026 Byleem Codex.
# Pasa la salida de `audio batch` a sandbox/audio: efectos en WAV; bucles y música en OGG (ffmpeg).
#   python3 catalog/sonidos/tools/exportar_juego.py <salida_batch> sandbox/audio
import json
import shutil
import subprocess
import sys
from pathlib import Path

src, dst = Path(sys.argv[1]), Path(sys.argv[2])
dst.mkdir(parents=True, exist_ok=True)
meta = json.loads((src / "sonidos.json").read_text())
for e in meta["sonidos"]:
    ogg = e["loop"] or e["categoria"] == "musica"
    nombres = []
    for a in e["archivos"]:
        if ogg:
            n = Path(a).with_suffix(".ogg").name
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(src / a), "-c:a", "libvorbis", "-q:a", "3",
                            "-map_metadata", "-1", "-bitexact", str(dst / n)], check=True)
        else:
            n = Path(a).name
            shutil.copyfile(src / a, dst / n)
        nombres.append(n)
    e["archivos"] = nombres
(dst / "sonidos.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1) + "\n")
