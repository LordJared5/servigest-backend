# ServiGest Ecuador — Documentación del backend

API REST del sistema ServiGest Ecuador: Node.js + Express + TypeScript + Prisma/PostgreSQL,
Server-Sent Events y OpenAPI. Esta carpeta concentra la documentación **técnica, operativa y de
usuario** del backend.

## Índice

### Guías principales

| Documento | Contenido | Audiencia |
| :--- | :--- | :--- |
| [01 — API](01-api.md) | Rutas, autenticación, contratos, ejemplos y eventos SSE. | Backend / frontend |
| [02 — Modelo de datos](02-modelo-datos.md) | Diccionario de datos, relaciones, índices y datos semilla. | Backend / DBA |
| [03 — Reglas de negocio](03-reglas-negocio.md) | Máquina de estados, SLA, asignación, auditoría y seguridad. | Producto / backend |
| [04 — Operación](04-operacion.md) | Visión general de operación y variables de entorno. | DevOps / soporte |
| [05 — Instalación](05-instalacion.md) | Guía paso a paso para levantar el entorno local. | Desarrolladores |
| [06 — Despliegue y CI/CD](06-despliegue-ci-cd.md) | Docker, Render, Supabase, Vercel y pipeline recomendado. | DevOps |
| [07 — Runbook](07-runbook.md) | Diagnóstico de fallos, reinicio, rollback e incidentes. | Soporte / DevOps |
| [08 — Manual de usuario](08-manual-usuario.md) | Uso por rol y preguntas frecuentes. | Usuarios / soporte |
| [09 — Estándares y flujo de trabajo](09-estandares.md) | Convenciones, estructura, Git y pruebas. | Contribuidores |
| [10 — Diagramas](10-diagramas.md) | Contexto, componentes, despliegue, secuencia, actividad, casos de uso, ER y clases (archivos `.drawio`). | Todo el equipo |
| [ADR](adr/README.md) | Registro de decisiones de arquitectura. | Equipo técnico |

### Introducción rápida

- **Qué es:** backend del ciclo de vida de solicitudes de servicio técnico (registro → aprobación →
  asignación → atención → resolución → cierre), con SLA, auditoría y notificaciones en tiempo real.
- **Cómo se levanta:** ver [05 — Instalación](05-instalacion.md).
- **Cómo se despliega:** ver [06 — Despliegue y CI/CD](06-despliegue-ci-cd.md).
- **Qué hacer si falla:** ver [07 — Runbook](07-runbook.md).

## Principios

- **Arquitectura en capas:** `presentation` (middlewares y rutas) → `modules` (controllers, services,
  repositories) → `domain` (reglas puras) → `infrastructure` (Prisma, correo, logging, SSE).
- **Contratos compartidos:** `packages/shared` contiene los esquemas Zod y tipos usados por ambos
  repositorios. Es una copia local en cada uno y debe sincronizarse manualmente.
- **Sin acceso directo desde el frontend a la base de datos:** toda operación pasa por esta API.
- **Seguridad por defecto:** JWT, cookies `HttpOnly`, rate limit de login, bloqueo temporal de cuenta,
  validación Zod de entrada, CORS restringido y errores sin filtrar detalles internos.

## Convenciones de esta documentación

- Idioma: español.
- Rutas de la API relativas a la base `http://localhost:3000/api`.
- Ejemplos de comandos en PowerShell (Windows), con equivalentes Bash cuando aportan claridad.
- Los secretos y credenciales reales **nunca** se documentan aquí; se referencian como variables de
  entorno.

La documentación funcional, de diseño UI/UX y de arquitectura del cliente vive en
`servigest-frontend/docs/`.
