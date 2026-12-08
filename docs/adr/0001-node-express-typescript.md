# ADR 0001 — Node.js + Express + TypeScript como stack HTTP

- **Estado:** Aceptado
- **Fecha:** 2026-11-29

## Contexto

El sistema necesitaba una API REST para gestionar solicitudes de servicio técnico, con validación de
entrada, autenticación JWT, subida de archivos y notificaciones en tiempo real. El equipo ya tenía
experiencia en JavaScript/TypeScript y el frontend usa TypeScript, por lo que compartir tipos reducía
errores de integración.

## Decisión

Usar **Node.js 20 LTS + Express 4 + TypeScript 5.4** con ejecución en desarrollo mediante `tsx` y
compilación a `dist/` para producción.

## Alternativas consideradas

- **NestJS:** buena estructura, pero añade decoradores, DI y una curva de aprendizaje innecesaria para
  el tamaño del proyecto.
- **Fastify:** mayor rendimiento, pero el ecosistema y la familiaridad del equipo favorecían Express.
- **JavaScript puro:** menos fricción inicial, pero sin tipos ni verificación en compilación.

## Consecuencias

- Tipado estricto (`strict: true`) y verificación con `tsc --noEmit`.
- Express es maduro y bien documentado; el rendimiento es suficiente para la carga prevista.
- La estructura se organiza manualmente (capas y módulos), sin el andamiaje de un framework.
- El frontend consume los mismos tipos de `packages/shared`.
