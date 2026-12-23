# Cómo está construido el mundo

Imágenes: `png/mapa_mundo.png` (mundo entero y recortes) y `png/mapa_zona.png` (512 × 512 m).
Se regeneran con (solo lee `scripts/worldgen.gd`):

```
godot --headless --path sandbox --import
godot --headless --path sandbox -s tools/mapa_mundo.gd -- semilla=2024 radio=62500 zx=0 zz=0
```

- **Semilla.** El mundo es determinista: semilla + coordenadas dan siempre lo mismo. No se guarda el terreno, solo los cambios.
- **Radio.** Disco de 62,5 km de radio (125 km de diámetro). F3 en el juego alterna a 300 m para pruebas.
- **Chunks.** 16 × 16 casillas de 1 m; se generan al acercarse el jugador, en hilos.
- **Biomas.** Bosque, nieve y playa, decididos por dos ruidos (temperatura y humedad). En los primeros 30 m siempre es bosque. Las manchas miden cientos de metros: no hay grandes continentes por región.
- **Alturas.** Niveles enteros de 1 m, de 0 a 6 en casi todo el mundo (el agua está en el nivel 0, a más de 24 m del inicio). En los 10 km anteriores al radio el relieve crece, hasta unos 17 niveles. Cerca del inicio (16 m) todo es plano a nivel 1 y el relieve sube poco a poco hasta los 64 m.
- **Terrazas y rampas.** Los contornos se deforman con ruido; algunas casillas son rampas que suben 1 m.
- **Caminos, árboles, rocas y mineral.** Salen de ruido y de un hash por casilla; la densidad depende del bioma.
- **Borde.** A partir de 57,5 km (banda de 5 km) empieza la montaña: un primer paredón de al menos 5 m que no se puede trepar y repisas cada vez más altas, con coníferas y rocas. Se dibuja hasta 24 m más allá del radio.

## Ideas a decidir

- Si se quiere elegir tamaño al crear el mundo (boceto `png/03_mundos.png`: 4, 16 y 62,5 km), `radius` ya es un parámetro; hoy la interfaz no lo ofrece y la banda de montaña se escala sola (8 % del radio, entre 40 m y 5 km).
- Para que haya regiones reconocibles en un mundo tan grande haría falta un ruido de baja frecuencia adicional.
