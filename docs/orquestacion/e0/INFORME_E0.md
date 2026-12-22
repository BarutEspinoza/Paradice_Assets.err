# Informe E0: auditoria del catalogo a escala real

Entradas auditadas: 1204 (fuera de rango segun el motor: 0). Resolucion 64 = 32 px/m y 32 = 16 px/m. Vista down, animacion idle, semilla por defecto. Persona de referencia: adulto de 1,75 m.

## Recuento por clase

| Clase | res 64 | res 32 |
|---|---:|---:|
| se queda | 915 | 906 |
| se regenera | 188 | 188 |
| se rescata la idea | 101 | 110 |

## Motivos principales

| Motivo | res 64 | res 32 |
|---|---:|---:|
| ok | 915 | 906 |
| legibilidad | 101 | 110 |
| aspecto | 188 | 188 |
| rango | 0 | 0 |
| render | 0 | 0 |

## Categorias con mas problemas (res 32)

- naturaleza: regenera 107, rescata 7, queda 316
- consumibles: regenera 11, rescata 36, queda 54
- materiales: regenera 3, rescata 22, queda 58
- objetos: regenera 2, rescata 20, queda 40
- vehiculos: regenera 21, rescata 0, queda 40
- iluminacion: regenera 11, rescata 9, queda 32

## Diez peores ejemplos

| id | res | clase | motivo |
|---|---:|---|---|
| arm_shuriken_four | 64 | se rescata la idea | sin pixeles con alfa >= 128 (alfa maxima 90) |
| arm_shuriken_gold | 64 | se rescata la idea | sin pixeles con alfa >= 128 (alfa maxima 90) |
| mat_gem_amethyst | 64 | se rescata la idea | sin pixeles con alfa >= 128 (alfa maxima 0) |
| mat_nails_bronze | 64 | se rescata la idea | sin pixeles con alfa >= 128 (alfa maxima 90) |
| mat_nails_few | 64 | se rescata la idea | sin pixeles con alfa >= 128 (alfa maxima 90) |
| obj_key_iron | 64 | se rescata la idea | sin pixeles con alfa >= 128 (alfa maxima 48) |
| obj_coin_gold | 64 | se rescata la idea | sin pixeles con alfa >= 128 (alfa maxima 0) |
| obj_coin_silver | 64 | se rescata la idea | sin pixeles con alfa >= 128 (alfa maxima 0) |
| obj_coin_copper | 64 | se rescata la idea | sin pixeles con alfa >= 128 (alfa maxima 0) |
| obj_coin_stack | 64 | se rescata la idea | sin pixeles con alfa >= 128 (alfa maxima 0) |

## Metodo y limitaciones

- Caja de pixeles con alfa >= 128 (la sombra semitransparente queda fuera).
- Alto esperado = (alto*cos40 + fondo*sen40)*ppm; ancho esperado = ancho*ppm, con los size_m del motor.
- Rango: el motor ya marca fuera de rango (`ok`); aqui se recoge el rango aplicado de escala_real.json.
- El aspecto compara la caja sin el contorno de 1 px por lado del motor; si la desviacion en ambos lados es <= 2 px (cuantizacion) no falla, y solo se evalua si el lado esperado llega al minimo de legibilidad.
- Los arboles usan la escala de juego aprobada (no se marcan por altura).
- Las entradas de tiles (`tiles entries`) no se auditan aqui: se renderizan con `tiles render`, no a escala real.
- Prioridad de clase: error de render o legibilidad, despues fuera de rango, despues aspecto.

## Como reejecutar

```
python3 catalog/tools/auditoria_e0.py            # render (cache en /tmp/claude-0/e0_cache), CSV, resumen, hojas, informe
python3 catalog/tools/auditoria_e0.py --no-hojas  # sin hojas de contacto
```

Tiempo total: 17 s (render en paralelo: 2 s, 4 procesos). Hojas generadas: 96.
