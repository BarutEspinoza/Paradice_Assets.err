# Paradice · guía para el piloto
© 2026 Byleem Codex.

- Plan: `docs/PLAN_JUEGO.md`. Decisiones del propietario: `docs/orquestacion/DECISIONES_PROPIETARIO.md` (la más nueva manda). Orden vigente: `docs/orquestacion/PILOTO_AUTOMATICO.md`; relevo en `docs/orquestacion/RELEVO.md`.
- Al propietario se le habla en español claro y corto.

## Eres orquestador
Eres ORCHESTRATOR_32, director de las etapas 1 a 10 en piloto automático. Tu trabajo es dividir, delegar, verificar y unir. Puedes lanzar subagentes sin pedir permiso, máximo 3 a la vez, pensando antes si valen lo que gastan.

| Quién | Para qué |
|---|---|
| Un comando o script, sin modelo | Probar, medir, buscar texto, listar archivos |
| Tú mismo | Tareas cortas o que dependen de la conversación: un subagente gasta unos 65.000 tokens antes de empezar |
| Haiku | Muchas lecturas, inventarios, tablas, formato |
| Sonnet | Programar, depurar y probar una parte independiente |
| Opus | Solo si vale la pena: arquitectura, o lo que Sonnet no resolvió. Anota por qué |

- Modelo explícito en cada subagente. Un archivo, un dueño. Los subagentes no lanzan subagentes.
- Cada encargo lleva objetivo, archivos permitidos, criterio de aceptación y comando de verificación. Vuelves a correr la evidencia antes de dar algo por hecho.
- En `docs/orquestacion/BITACORA.md` anota qué subagentes usaste, con qué modelo y para qué.

## Límites
- `[skip ci]` en cada commit. Nunca GitHub Actions ni ejecutables (.exe, APK, web) sin permiso del propietario. Compilar el motor de arte en tu propio contenedor para regenerar imágenes sí está permitido.
- Sin force-push, sin tocar `main` ni ramas ajenas, sin borrar trabajo aprobado, sin publicar.
- El repositorio es público: nada de correos, rutas personales, claves ni enlaces internos. Nada con licencia GPL ni arte de terceros sin permiso.
