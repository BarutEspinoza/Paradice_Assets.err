#!/usr/bin/env python3
# © 2026 Byleem Codex.
"""Análisis de los WAV generados: un PNG (forma de onda + espectrograma) por sonido, métricas y mezcla demo.

Uso: analizar.py DIR_WAV        (el DIR de `pixmotor-cli audio batch`)
Los PNG van a DIR/png/, la mezcla a DIR/demo_mezcla.wav. Solo necesita numpy.
"""
import json, struct, sys, wave, zlib
from pathlib import Path
import numpy as np

SR, W = 44100, 900


def leer(p):
    with wave.open(str(p), "rb") as f:
        x = np.frombuffer(f.readframes(f.getnframes()), "<i2").astype(np.float64) / 32767
        return x.reshape(-1, f.getnchannels())


def png(p, img):
    h, w, _ = img.shape
    raw = b"".join(b"\0" + img[y].tobytes() for y in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    p.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) +
                  chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def onda(x, h):
    img = np.full((h, W, 3), 24, np.uint8)
    mid = h // 2
    for db in (-1,):  # líneas rojas: techo de -1 dBFS
        a = int(10 ** (db / 20) * (mid - 2))
        img[mid - a, :] = img[mid + a, :] = (110, 40, 40)
    img[mid, :] = (70, 70, 70)
    edges = np.linspace(0, len(x), W + 1).astype(int)
    for i in range(W):
        s = x[edges[i]:max(edges[i + 1], edges[i] + 1)]
        if len(s):
            img[mid - int(s.max() * (mid - 2)):mid - int(s.min() * (mid - 2)) + 1, i] = (120, 210, 140)
    return img


def espectro(x, h):
    n = 1024
    x = np.pad(x, (n // 2, n // 2))
    pos = np.linspace(0, len(x) - n, W).astype(int)
    S = np.abs(np.fft.rfft(np.stack([x[p:p + n] for p in pos]) * np.hanning(n), axis=1)) / (n / 4)
    db = np.clip((20 * np.log10(S + 1e-9) + 90) / 80, 0, 1)
    f = 60 * (18000 / 60) ** np.linspace(1, 0, h)  # eje vertical logarítmico 60 Hz..18 kHz
    v = np.stack([np.interp(f, np.arange(n // 2 + 1) * SR / n, col) for col in db], axis=1)
    img = np.stack([np.clip(v * 2, 0, 1), np.clip(v * 2 - 0.7, 0, 1), np.clip(0.6 * v + (v - 0.8) * 2, 0, 1)], -1)
    img = (img * 255).astype(np.uint8)
    for hz in (100, 1000, 10000):
        y = int(np.argmin(np.abs(f - hz)))
        img[y, ::6] = (90, 90, 90)
    return img


def main(d):
    meta = json.loads((d / "sonidos.json").read_text())["sonidos"]
    (d / "png").mkdir(exist_ok=True)
    sounds = {}
    print(f"{'sonido':18} {'n':>2} {'seg':>5} {'pico dB':>7} {'rms100':>7} {'DC':>8} {'fin':>7} {'centroide':>9}")
    for e in meta:
        xs = [leer(d / a) for a in e["archivos"]]
        sounds[e["id"]] = xs
        x = xs[0].mean(axis=1)
        partes = [onda(x, 200), np.zeros((4, W, 3), np.uint8), espectro(x, 220)]
        for y in xs[1:4]:  # otras variantes, a la misma escala de tiempo
            partes += [np.full((4, W, 3), 90, np.uint8), onda(y.mean(axis=1), 70)]
        png(d / "png" / f"{e['id']}.png", np.vstack(partes))
        pk = max(np.abs(y).max() for y in xs)
        win = min(4410, len(x))
        rms = np.sqrt(np.convolve(x ** 2, np.ones(win) / win, "valid").max())
        dc = max(abs(y.mean(axis=0)).max() for y in xs)
        fin = max(np.abs(y[-1]).max() for y in xs)
        S = np.abs(np.fft.rfft(x))
        cen = (S * np.fft.rfftfreq(len(x), 1 / SR)).sum() / S.sum()
        db = lambda v: 20 * np.log10(v + 1e-9)
        print(f"{e['id']:18} {len(xs):2} {len(x) / SR:5.2f} {db(pk):7.2f} {db(rms):7.1f} {dc:8.5f} {fin:7.4f} {cen:9.0f}")

    # Mezcla demo: hoguera de fondo y una secuencia de acciones.
    mix = np.zeros((SR * 20, 2))
    def poner(i, t, v=0, g=1.0):
        if i not in sounds:
            return
        y = sounds[i][v % len(sounds[i])]
        y = np.repeat(y, 2, axis=1) if y.shape[1] == 1 else y
        a = int(t * SR)
        y = y[:max(0, len(mix) - a)]
        mix[a:a + len(y)] += y * g
    if "fuego_loop" in sounds:
        loop = np.tile(sounds["fuego_loop"][0], (3, 1))[:len(mix)]
        ramp = np.minimum(1, np.minimum(np.arange(len(mix)), np.arange(len(mix))[::-1]) / SR)
        mix[:len(loop)] += loop * ramp[:len(loop), None] * 0.45
    poner("ui_abrir", 0.3); poner("ui_click", 1.0); poner("ui_click", 1.3, 1)
    for k in range(6): poner("paso_hierba", 1.8 + k * 0.33, k)
    for k in range(3): poner("golpe_madera", 4.0 + k * 0.7, k)
    poner("recoger_objeto", 6.2)
    for k in range(5): poner("paso_piedra", 6.8 + k * 0.33, k)
    for k in range(3): poner("golpe_piedra", 8.6 + k * 0.65, k)
    poner("recoger_objeto", 10.6, 1)
    for k in range(5): poner("paso_nieve", 11.2 + k * 0.38, k)
    poner("salto", 13.2); poner("aterrizaje", 13.7); poner("chapoteo", 14.4)
    poner("espada_swing", 15.6); poner("espada_swing", 16.2, 1); poner("espada_impacto", 16.33)
    poner("espada_swing", 17.0, 2); poner("escudo_bloqueo", 17.12)
    poner("recoger_objeto", 18.2, 2); poner("ui_abrir", 18.8, 1)
    pk = np.abs(mix).max()
    if pk > 0.89:
        mix *= 0.89 / pk
    with wave.open(str(d / "demo_mezcla.wav"), "wb") as f:
        f.setnchannels(2); f.setsampwidth(2); f.setframerate(SR)
        f.writeframes(np.round(mix * 32767).astype("<i2").tobytes())
    print(f"mezcla: {len(mix) / SR:.0f} s, pico previo {20 * np.log10(pk):.1f} dB")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
