# ADR 0004 — Máquina de estados explícita y bloqueo optimista

- **Estado:** Aceptado
- **Fecha:** 2026-11-29

## Contexto

Una solicitud pasa por varios estados y distintos roles pueden actuar en cada uno. Permitir cambios
arbitrarios de estado produciría transiciones inválidas (por ejemplo, cerrar sin resolver) y
condiciones de carrera cuando dos usuarios editan a la vez.

## Decisión

1. Definir una **tabla explícita de transiciones** en `src/domain/state-machine/transitions.ts`, con
   estado origen, destino, roles, campos obligatorios y longitudes mínimas.
2. Usar **bloqueo optimista** con un campo `version` en `service_requests`: toda escritura envía la
   versión esperada y la API responde `409 CONFLICTO_VERSION` si no coincide.
3. Ejecutar las transiciones dentro de una transacción con `SELECT ... FOR UPDATE` para serializar
   cambios concurrentes.

## Alternativas consideradas

- **Solo validación en el frontend:** insegura; el backend debe ser la autoridad.
- **Bloqueo pesimista siempre:** más contención y peor experiencia; el bloqueo optimista cubre el caso
  normal.
- **Estados libres con auditoría:** no impide transiciones inválidas.

## Consecuencias

- Las reglas son declarativas y fáciles de probar.
- El cliente debe recargar tras un conflicto de versión.
- La tabla de transiciones es el punto único de cambio para el flujo.
- Se evita el “lost update” en ediciones concurrentes.
