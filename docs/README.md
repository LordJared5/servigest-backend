# ServiGestión — Documentación del backend

API REST del sistema ServiGestión: Node.js + Express + TypeScript + Prisma/PostgreSQL, Server-Sent Events y OpenAPI.

| Documento | Contenido |
| :--- | :--- |
| [01 — API](01-api.md) | Rutas, autenticación, contratos y eventos SSE. |
| [02 — Modelo de datos](02-modelo-datos.md) | Entidades, relaciones, índices y datos semilla. |
| [03 — Reglas de negocio](03-reglas-negocio.md) | Máquina de estados, SLA, asignación, auditoría y seguridad. |
| [04 — Operación](04-operacion.md) | Instalación, variables de entorno, migraciones, despliegue y pruebas. |

La documentación funcional, de diseño UI/UX y de arquitectura del cliente vive en `servigest-frontend/docs/`.

## Principios

- **Arquitectura en capas:** `presentation` (middlewares y rutas) → `modules` (controllers, services, repositories) → `domain` (reglas puras) → `infrastructure` (Prisma, correo, logging, SSE).
- **Contratos compartidos:** `packages/shared` contiene los esquemas Zod y tipos usados por ambos repositorios. Es una copia local en cada uno y debe sincronizarse manualmente.
- **Sin acceso directo desde el frontend a la base de datos:** toda operación pasa por esta API.
