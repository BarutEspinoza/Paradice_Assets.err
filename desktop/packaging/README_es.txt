Pixmotor Studio  -  © 2026 Byleem Codex.
=========================================================

Editor de sprites pixel-art (personajes y catálogo de objetos) con exportación
por lotes directa a tu proyecto de Godot. Funciona sin conexión: no envía
datos a ningún sitio, no tiene telemetría ni actualizaciones automáticas.

CÓMO USARLO (Windows 11)
------------------------
1. Descomprime TODO el .zip en una carpeta (por ejemplo C:\Herramientas\Pixmotor Studio).
   No ejecutes el programa desde dentro del .zip.
2. Haz doble clic en "Pixmotor Studio.exe".
   - Si Windows muestra "Windows protegió su PC" (SmartScreen), es porque el
     programa no está firmado: pulsa "Más información" y luego "Ejecutar de
     todas formas".
3. Requiere el "WebView2 Runtime" de Microsoft, que ya viene con Windows 11.
4. Pestañas: Personajes (creador), Catálogo (objetos), Exportar (por lotes) y
   Tiles (próximamente).

EXPORTAR A GODOT
----------------
- Pestaña Exportar -> "Elegir carpeta..." y elige una carpeta dentro de tu
  proyecto, por ejemplo  MiJuego\sprites\generado .
  Si dentro del proyecto hay un archivo project.godot, el prefijo res:// se
  rellena solo (res://sprites/generado/).
- Se crea  <carpeta>\<N>px\<categoría>\<objeto>\  con la hoja <objeto>_sheet.png,
  los metadatos <objeto>.json y el recurso <objeto>.tres (SpriteFrames), más un
  index.json con todo lo exportado.
- Vuelve a Godot: reimporta y arrastra el .tres a un AnimatedSprite2D.

La carpeta "catalog" junto al programa contiene las recetas y entradas del
catálogo (archivos JSON). Puedes usar otra carpeta con "Carpeta del
catálogo..." en la pestaña Catálogo.

Más información: desktop/README.md del repositorio.
