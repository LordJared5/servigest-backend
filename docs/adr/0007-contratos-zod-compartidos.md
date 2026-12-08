# ADR 0007 — Contratos Zod compartidos entre API y frontend

- **Estado:** Aceptado
- **Fecha:** 2026-11-29

## Contexto

La API y el frontend son repositorios separados. Si cada uno define sus propios tipos y validaciones,
aparecen divergencias: el frontend envía campos que la API rechaza, o la API cambia un nombre de campo
sin que el cliente lo sepa.

## Decisión

Mantener un paquete `packages/shared` con:

- Esquemas **Zod** de entrada (DTO) y sus tipos inferidos.
- Enums y constantes del dominio (roles, estados, prioridades, tipos de notificación).
- Códigos de error y tipos de respuesta.

La API valida con estos esquemas; el frontend los usa para formularios y tipos. El paquete es una
**copia local sincronizada manualmente** en ambos repositorios (no es un monorepo).

## Alternativas consideradas

- **Publicar un paquete npm privado:** más automatización, pero añade infraestructura de registro y
  versionado.
- **Generar tipos desde OpenAPI:** útil, pero no cubre validación en runtime ni compartir constantes.
- **Duplicar tipos sin validación:** propenso a divergencias.

## Consecuencias

- Una sola fuente de verdad para el contrato.
- Los cambios deben replicarse en ambos repositorios y verificarse con `build:shared`.
- El contrato es explícito y validado en runtime.
- Requiere disciplina de sincronización (documentada en `docs/09`).
