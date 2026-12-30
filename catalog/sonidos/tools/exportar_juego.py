# © 2026 Byleem Codex.
# Pasa la salida de `audio batch` a sandbox/audio: efectos en WAV; bucles y música en OGG (ffmpeg).
# El lote puede ser parcial: se funde con el sonidos.json que ya haya.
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
# Si el destino ya tiene sonidos, se conservan: solo se sustituyen los de este lote.
previo = dst / "sonidos.json"
if previo.exists():
    todos = {e["id"]: e for e in json.loads(previo.read_text())["sonidos"]}
    todos.update({e["id"]: e for e in meta["sonidos"]})
    meta["sonidos"] = [todos[i] for i in sorted(todos)]
(dst / "sonidos.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1) + "\n")
