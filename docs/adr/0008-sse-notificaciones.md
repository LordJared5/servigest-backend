# ADR 0008 — SSE para notificaciones en tiempo real

- **Estado:** Aceptado
- **Fecha:** 2026-11-29

## Contexto

Los usuarios necesitan enterarse de asignaciones, cambios de estado y solicitudes de información sin
recargar la página. El flujo es principalmente **servidor → cliente**; no se requiere comunicación
bidireccional.

## Decisión

Usar **Server-Sent Events (SSE)** en `GET /api/notificaciones/stream`:

- Autenticación con JWT (el navegador no permite cabeceras personalizadas en `EventSource`; el
  frontend usa `fetch` con streaming o un polyfill).
- `Map<userId, Set<response>>` para dirigir eventos por usuario.
- `event: ready` al conectar y heartbeat `: ping` cada 25 s.
- Historial en memoria de 200 eventos con `id` para replay por `Last-Event-ID`.
- Cabeceras anti-buffering (`X-Accel-Buffering: no`).

## Alternativas consideradas

- **WebSockets:** bidireccional y potente, pero más complejo (handshake, reconexión, escalado) para un
  flujo unidireccional.
- **Polling:** simple, pero genera latencia y carga innecesaria.
- **Push notifications:** no aplica al navegador de escritorio en este contexto.

## Consecuencias

- Implementación sencilla sobre HTTP, compatible con proxies.
- El historial es **por proceso**: con varias instancias no hay replay entre ellas.
- Las conexiones largas consumen recursos; el heartbeat detecta conexiones muertas.
- Si se escala horizontalmente, habría que externalizar el bus (Redis/NATS) o usar sticky sessions.
