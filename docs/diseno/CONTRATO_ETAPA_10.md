# Contrato de la etapa 10
© 2026 Byleem Codex.

Alcance: `PLAN_JUEGO.md`, «Etapa 10». No se publica nada, no se generan ejecutables ni se gasta dinero sin permiso.

## Conexión (D17)
Código de invitación **sin servidor propio**: el código lleva dirección y puerto, y el anfitrión intenta abrir el
puerto con UPnP (incluido en Godot). Si el router no lo permite se dice claramente y queda la conexión por IP.
Un servidor intermediario cuesta dinero: queda pendiente del propietario.

## Reglas
- El anfitrión decide vida, daño, inventario y movimiento; nada de lo que mande un cliente se cree sin comprobar.
- Guardado versión 13 (lo cierra integración); las versiones 1 a 12 siguen cargando.
- Los avisos nunca en el centro de la pantalla. Todo se puede usar con teclado y con mando.

## Carriles
| Carril | Dueño de |
|---|---|
| 10-A Red segura | `scripts/net/`, comprobaciones en `world.gd`, `player.gd`, `main.gd`, `tests/test_seguridad.gd` |
| 10-C Controles y accesibilidad | `ui/`, `input_hints.gd`, `tests/test_controles.gd` |
| 10-G Guardado | `save_store.gd`, `tests/test_guardado.gd` |
| 10-B Tutorial · 10-D Rendimiento · 10-E Arte y audio · 10-F Tienda | segunda tanda |
