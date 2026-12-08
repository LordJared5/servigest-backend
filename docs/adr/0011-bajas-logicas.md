# ADR 0011 — Bajas lógicas en lugar de borrado físico

- **Estado:** Aceptado
- **Fecha:** 2026-11-29

## Contexto

Clientes, usuarios, sedes, equipos, técnicos y catálogos aparecen referenciados en solicitudes e
historial. Borrarlos físicamente rompería la integridad referencial y la trazabilidad, y dificultaría
las auditorías.

## Decisión

Aplicar **bajas lógicas** mediante un campo `status`:

- Clientes: `ACTIVO` / `INACTIVO`.
- Usuarios: `ACTIVO` / `INACTIVO`.
- Sedes y catálogos: `ACTIVA` / `INACTIVA`.
- Equipos: `OPERATIVO` / `FUERA_SERVICIO`.

Las operaciones `DELETE` de la API desactivan el registro; no eliminan la fila. Las entidades
referenciadas usan `ON DELETE RESTRICT`. Solo se permite borrado físico en relaciones de composición
(adjuntos, tokens) donde no se pierde trazabilidad del negocio.

## Alternativas consideradas

- **Borrado físico con `ON DELETE CASCADE`:** pierde historial y rompe auditorías.
- **Borrado físico con `SET NULL`:** conserva la fila pero pierde la referencia.
- **Papelera con restauración:** más compleja; el estado `INACTIVO` ya permite reactivar.

## Consecuencias

- Se conserva la integridad y la trazabilidad.
- Las consultas de catálogo deben filtrar por estado activo cuando corresponda.
- Los correos y RUC siguen ocupando su restricción única aunque el registro esté inactivo.
- Reactivar es tan simple como cambiar el estado.
