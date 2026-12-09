# ServiGest Ecuador — API

Backend del sistema de **gestión de solicitudes de servicio técnico** de ServiGest Ecuador.
Resuelve el ciclo completo de una incidencia: el cliente registra una solicitud, coordinación la
aprueba y asigna un técnico, el técnico la atiende y documenta la resolución, y el cliente la cierra.
Todo el ciclo queda auditado, con control de plazos (SLA), notificaciones en tiempo real y control de
concurrencia.

Este repositorio contiene **solo la API**. El frontend vive en el repositorio `servigest-web`; ambos
comparten el contrato HTTP y los tipos de `packages/shared` (copia local sincronizada manualmente).

---

## 1. Qué problema resuelve

| Necesidad | Cómo la cubre la API |
| :--- | :--- |
| Registrar y dar seguimiento a incidencias | Solicitudes con código `SOL-AAAAMM-NNNNN`, estado, prioridad, sede y equipo. |
| Asignar trabajo al técnico correcto | Asignación/reasignación validada por especialidad, disponibilidad y carga máxima. |
| Cumplir plazos de atención | Motor de SLA con calendario laboral (08:00–17:00, almuerzo 13:00–14:00, feriados). |
| Evitar pérdida de cambios | Bloqueo optimista por `version` (HTTP 409 si otro usuario modificó el registro). |
| Auditar cada acción | Historial inmutable (`request_history`) y notificaciones por usuario. |
| Notificar en tiempo real | Stream SSE autenticado con replay mediante `Last-Event-ID`. |
| Operar con roles claros | `ADMIN`, `COORDINADOR`, `TECNICO`, `CLIENTE` con permisos por endpoint. |

---

## 2. Stack

- **Runtime:** Node.js 20 LTS.
- **Lenguaje:** TypeScript 5.4.
- **Framework HTTP:** Express 4.
- **ORM / base de datos:** Prisma 5 + PostgreSQL 16 (Supabase en producción).
- **Validación:** Zod (contratos en `packages/shared`).
- **Autenticación:** JWT (access 15 min) + refresh token rotativo en cookie (7 días), bcrypt.
- **Tiempo real:** Server-Sent Events (SSE).
- **Adjuntos:** multer + almacenamiento local (`./storage`), máx. 10 MB.
- **Logging:** pino + `requestId` por petición.
- **Empaquetado:** pnpm 12 (`packageManager: pnpm@12.26.0`), Docker multi-stage.
- **Despliegue:** Render (Docker) + Supabase; frontend en Vercel.

---

## 3. Arquitectura en una vista

```
presentation/   middlewares (auth, request-id, rate-limit, error-handler) y health/docs
modules/        auth, users, clients, technicians, catalogs, requests, attachments,
                notifications, dashboard (controller → service → repository)
domain/         reglas puras: máquina de estados y motor de SLA
infrastructure/ Prisma, correo (nodemailer), logging (pino), SSE
packages/shared contratos Zod y tipos compartidos con el frontend
prisma/         schema y migraciones
database/       SQL canónico (extensiones, roles, estados, seed/demo)
```

La dependencia va siempre hacia adentro: `presentation → modules → domain`; `infrastructure`
implementa las interfaces que consumen los módulos. Las reglas de negocio puras viven en `domain/`
sin depender de Express ni Prisma.

---

## 4. Inicio rápido local

### Requisitos

- Node.js **20+**
- pnpm mediante Corepack (`corepack enable`) o usar siempre `corepack pnpm`
- PostgreSQL **16+** accesible (local, Docker o Supabase)

### Pasos

```powershell
# 1. Instalar dependencias
corepack pnpm install --frozen-lockfile

# 2. Crear el archivo de entorno y ajustar DATABASE_URL, JWT_SECRET,
#    CORS_ORIGIN y WEB_URL
copy .env.example .env

# 3. Generar el cliente Prisma y aplicar migraciones
corepack pnpm prisma:generate
corepack pnpm exec prisma migrate deploy

# 4. (Opcional) Cargar datos demo: roles, estados, cuentas y catálogos
corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/01-init-schema.sql
corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/02-seed-data.sql

# 5. Levantar en modo desarrollo
corepack pnpm dev
```

La API queda en `http://localhost:3000/api`:

- Health: `GET /api/health`
- OpenAPI: `GET /api/openapi.json`
- Swagger UI: `GET /api/docs` (solo en desarrollo)

### Cuentas demo

Solo para desarrollo. **Cámbialas o deshabilítalas antes de publicar.**

| Correo | Rol | Contraseña |
| :--- | :--- | :--- |
| `admin@servigest.ec` | ADMIN | `ServiGest2026*` |
| `coordinador@servigest.ec` | COORDINADOR | `ServiGest2026*` |
| `tecnico@servigest.ec` | TECNICO | `ServiGest2026*` |
| `cliente@servigest.ec` | CLIENTE | `ServiGest2026*` |

Prueba rápida de login:

```powershell
$body = @{ email = 'admin@servigest.ec'; password = 'ServiGest2026*' } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri http://localhost:3000/api/auth/login `
  -Body $body -ContentType 'application/json'
```

---

## 5. Comandos de verificación

```powershell
corepack pnpm typecheck        # TypeScript estricto
corepack pnpm test             # unitarias + pruebas node
corepack pnpm test:integration # requiere PostgreSQL (RUN_DB_TESTS=true)
corepack pnpm test:performance # objetivo p95 < 2 s (RUN_PERF_TESTS=true)
corepack pnpm build            # compila shared + API a dist/
corepack pnpm start            # ejecuta dist/main.js
```

Estructura de pruebas: `tests/unit` (dominio, SLA, estados, seguridad, módulos), `tests/integration`
y `tests/performance`.

---

## 6. Documentación

Toda la documentación técnica vive en [`docs/`](docs/README.md):

| Documento | Contenido |
| :--- | :--- |
| [01 — API](docs/01-api.md) | Endpoints, autenticación, ejemplos, errores y SSE. |
| [02 — Modelo de datos](docs/02-modelo-datos.md) | Diccionario de datos, relaciones, índices y semilla. |
| [03 — Reglas de negocio](docs/03-reglas-negocio.md) | Máquina de estados, SLA, asignación, auditoría y seguridad. |
| [04 — Operación](docs/04-operacion.md) | Visión general de operación y variables de entorno. |
| [05 — Instalación](docs/05-instalacion.md) | Guía paso a paso de entorno local. |
| [06 — Despliegue y CI/CD](docs/06-despliegue-ci-cd.md) | Docker, Render, Supabase, Vercel y pipeline recomendado. |
| [07 — Runbook](docs/07-runbook.md) | Diagnóstico, reinicio, rollback e incidentes. |
| [08 — Manual de usuario](docs/08-manual-usuario.md) | Uso por rol y preguntas frecuentes. |
| [09 — Estándares y flujo de trabajo](docs/09-estandares.md) | Convenciones, carpetas, Git y pruebas. |
| [10 - Diagramas](docs/10-diagramas.md) | Contexto, componentes, despliegue, secuencia, actividad, casos de uso, ER y clases (archivos `.drawio`). |
| [ADRs](docs/adr/README.md) | Decisiones de arquitectura y por qué se tomaron. |

---

## 7. Despliegue (resumen)

El despliegue de referencia usa `render.yaml` como Blueprint, `Dockerfile` en la raíz y Supabase
como base de datos. Al arrancar, `docker-entrypoint.sh` aplica `prisma migrate deploy` (idempotente)
y expone `/api/health` para el healthcheck de Render.

Pasos y checklist completos en [docs/06 — Despliegue y CI/CD](docs/06-despliegue-ci-cd.md).
Verificación posterior:

```powershell
.\scripts\verificar-despliegue.ps1 -ApiUrl https://servigest-api.onrender.com
```

---

## 8. Contratos compartidos

`packages/shared` es una copia local de los contratos Zod y tipos usados por ambos repositorios.
Si cambia un DTO, un campo JSON o un evento SSE, aplica el mismo cambio en `packages/shared` de
**este** repo y del repo `servigest-web`. Las rutas HTTP y los nombres de campos JSON no deben
cambiar sin actualizar ambos lados.

---

## 9. Contribución

Lee [docs/09 — Estándares y flujo de trabajo](docs/09-estandares.md) y
[CONTRIBUTING.md](CONTRIBUTING.md) antes de abrir un cambio. Resumen:

```powershell
git switch -c dev/<tu-nombre>
corepack pnpm install --frozen-lockfile
corepack pnpm typecheck
corepack pnpm test
git add .
git commit -m "feat(api): descripción corta"
git push -u origin dev/<tu-nombre>
```
