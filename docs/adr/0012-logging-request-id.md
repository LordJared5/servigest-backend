# ADR 0012 — Logging estructurado con requestId

- **Estado:** Aceptado
- **Fecha:** 2026-11-29

## Contexto

En producción es necesario correlacionar una queja del usuario con los logs del servidor. Un log de
texto libre dificulta la búsqueda; además, los logs no deben filtrar contraseñas ni tokens.

## Decisión

- Usar **pino** como logger estructurado (JSON en producción).
- Generar un **`requestId`** por petición en `middlewareIdSolicitud`: se respeta `X-Request-Id` si
  viene, o se genera un UUID; se devuelve en la cabecera `X-Request-Id`.
- `http-logger` registra método, URL, estado, duración y `requestId` al finalizar la respuesta.
- Configurar `redact` para ocultar `authorization`, `cookie`, `set-cookie`, contraseñas y tokens.
- Nivel configurable con `LOG_LEVEL`; `LOG_SILENT` para pruebas.
- El middleware de errores incluye el `requestId` en la respuesta `error`.

## Alternativas consideradas

- **`console.log`:** sin estructura, difícil de filtrar y propenso a filtrar secretos.
- **Winston:** válido, pero pino es más liviano y rápido.
- **Sin requestId:** imposible correlacionar una petición concreta con sus logs.

## Consecuencias

- Soporte puede pedir el `requestId` y localizar el incidente.
- Los secretos no aparecen en los logs por configuración de redacción.
- El `requestId` no se persiste en la base; vive en los logs y en la respuesta.
- En desarrollo los logs son legibles; en producción conviene recolectarlos y retenerlos.
