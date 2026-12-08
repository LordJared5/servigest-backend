# 04 — Operación

Visión general de la operación del backend. Para el detalle paso a paso usa:

- [05 — Instalación](05-instalacion.md) para entornos locales.
- [06 — Despliegue y CI/CD](06-despliegue-ci-cd.md) para publicación.
- [07 — Runbook](07-runbook.md) para diagnóstico e incidentes.
- [10 — Diagramas](10-diagramas.md#3-diagrama-de-despliegue) para ver la topología de producción.

---

## 1. Requisitos

- Node.js **20+**
- pnpm mediante Corepack (`corepack enable` o usar `corepack pnpm`)
- PostgreSQL **16+** (local, Docker o Supabase)

---

## 2. Variables de entorno

| Variable | Obligatoria | Ejemplo / defecto | Uso |
| :--- | :--- | :--- | :--- |
| `NODE_ENV` | Sí | `development` | `development` / `production` / `test`. |
| `PORT` | No | `3000` | Puerto HTTP. |
| `DATABASE_URL` | Sí | `postgresql://...` | Conexión PostgreSQL. |
| `JWT_SECRET` | Sí | cadena larga | Firma de JWT. En producción se genera. |
| `JWT_ISSUER` | No | `servigest-api` | Emisor esperado. |
| `JWT_AUDIENCE` | No | `servigest-web` | Audiencia esperada. |
| `ACCESS_TOKEN_TTL` | No | `15m` | Vigencia del access token. |
| `REFRESH_TOKEN_TTL_DAYS` | No | `7` | Vigencia del refresh token. |
| `CORS_ORIGIN` | Sí | `https://servigest-frontend.vercel.app` | Origen exacto permitido, sin barra final. |
| `WEB_URL` | Sí | igual que CORS | URL usada en enlaces de correo. |
| `APP_TIMEZONE` | No | `America/Guayaquil` | Zona operativa de referencia. |
| `COOKIE_SAMESITE` | No | `none` | `none` en dominios distintos (Vercel + Render). |
| `SMTP_HOST` | No | — | Servidor de correo; si falta, no se envían correos. |
| `SMTP_PORT` | No | `587` | Puerto SMTP. |
| `SMTP_SECURE` | No | `false` | `true` para TLS implícito. |
| `SMTP_USER` | No | — | Usuario SMTP. |
| `SMTP_PASS` | No | — | Contraseña SMTP. |
| `SMTP_FROM` | No | `ServiGest Ecuador <no-reply@servigest.ec>` | Remitente. |
| `LOG_RESET_LINK` | No | `false` | Solo desarrollo: imprime el enlace de restablecimiento. Nunca en producción. |
| `STORAGE_DRIVER` | No | `local` | Driver de adjuntos. |
| `STORAGE_LOCAL_PATH` | No | `./storage` | Ruta de adjuntos (`/app/storage` en Docker). |
| `LOG_LEVEL` | No | `info` | Nivel de pino (`debug`, `info`, `warn`, `error`). |
| `LOG_SILENT` | No | — | `true` silencia logs (pruebas). |
| `LOGIN_RATE_LIMIT_MAX_ATTEMPTS` | No | `5` | Intentos de login por ventana. |
| `LOGIN_RATE_LIMIT_WINDOW_MS` | No | `900000` | Ventana del rate limit (15 min). |
| `RUN_MIGRATIONS` | No | `true` | Si `true`, el contenedor aplica migraciones al arrancar. |

> `APP_TIMEZONE` documenta la zona operativa. El motor de SLA usa un desplazamiento fijo UTC-5; si
> cambia la zona del servicio, revisa `src/domain/sla/sla-engine.ts`.

Nunca se versiona `.env`; solo se versiona `.env.example` con valores de ejemplo.

---

## 3. Base de datos y migraciones

- Esquema Prisma: `prisma/schema.prisma`.
- Migración inicial: `prisma/migrations/20261129000000_init`.
- SQL canónico: `database/01-init-schema.sql` (extensiones, tablas, roles y estados) y
  `database/02-seed-data.sql` (datos demo).

```powershell
# Aplicar migraciones
corepack pnpm exec prisma migrate deploy

# Ver estado
corepack pnpm exec prisma migrate status

# Ejecutar SQL canónico / seed (una vez)
corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/01-init-schema.sql
corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/02-seed-data.sql

# Si la base se creó con SQL y no con Prisma
corepack pnpm exec prisma migrate resolve --applied 20261129000000_init
```

La migración es **idempotente** para `prisma migrate deploy`; el seed usa `ON CONFLICT DO NOTHING`
y puede ejecutarse sin duplicar datos.

En el entorno de trabajo del equipo se usa una instancia aislada en el puerto **5434** (usuario
`servigest`, base `servigest`, trust local) para no interferir con el PostgreSQL existente en 5432.

---

## 4. Verificación

```powershell
corepack pnpm typecheck
corepack pnpm test
corepack pnpm test:integration   # RUN_DB_TESTS=true, requiere base de prueba
corepack pnpm test:performance   # RUN_PERF_TESTS=true, objetivo p95 < 2 s
corepack pnpm build
```

Estructura de pruebas:

- `tests/unit`: dominio (estados, SLA), seguridad, errores, módulos y esquemas.
- `tests/integration`: API contra PostgreSQL real (health, login, flujo).
- `tests/performance`: dashboard con 10 000 solicitudes, objetivo p95 < 2 s.

Comprobación rápida con el servicio arriba:

```powershell
Invoke-RestMethod http://localhost:3000/api/health
# { status: "UP", db: "UP", uptime: ..., version: "1.0.0", ... }
```

---

## 5. Logs y observabilidad

- Cada petición lleva `requestId` (cabecera `X-Request-Id`, generada si falta).
- `http-logger` registra método, URL, estado, duración y `requestId`.
- pino redacta `authorization`, `cookie`, `set-cookie`, contraseñas y tokens.
- Errores 500 se registran con `requestId`; la respuesta no expone el stack.
- No hay APM ni métricas Prometheus integradas; el health check es la sonda principal.

Búsqueda típica de un incidente:

```powershell
# En Render: Logs → filtrar por el requestId devuelto al cliente
# Local: la salida de pnpm dev
```

---

## 6. SSE

- Endpoint: `GET /api/notificaciones/stream` (autenticado).
- Heartbeat cada 25 s.
- Historial de 200 eventos en memoria por proceso.
- Cabeceras para evitar buffering (`X-Accel-Buffering: no`).
- Con varias instancias, el replay por `Last-Event-ID` no cruza instancias; para escalar habría que
  externalizar el bus de eventos (ver ADR de SSE).

---

## 7. Copias de seguridad y retención

- La base vive en Supabase: usar backups automáticos del plan y/o `pg_dump` programado.
- Adjuntos locales en `STORAGE_LOCAL_PATH`: en Render el disco es efímero salvo que se monte un
  disco persistente. Para producción, planifica almacenamiento persistente u objeto (S3).
- Los tokens de refresco y recuperación son revocables; no requieren respaldo especial.
- El historial es inmutable y crece con la operación; inclúyelo en la retención.

Comando de respaldo de referencia:

```powershell
pg_dump $env:DATABASE_URL --format=custom --file "servigest-$(Get-Date -Format yyyyMMdd).dump"
```

---

## 8. Checklist operativo mínimo

- [ ] `/api/health` responde `UP` y `db: UP`.
- [ ] Migraciones aplicadas (`prisma migrate status` sin pendientes).
- [ ] `CORS_ORIGIN` y `WEB_URL` coinciden con el dominio real del frontend.
- [ ] Cuentas demo rotadas o deshabilitadas.
- [ ] `JWT_SECRET` propio y distinto del valor de ejemplo.
- [ ] SMTP configurado si se usa recuperación de contraseña.
- [ ] Almacenamiento de adjuntos persistente.
- [ ] Backups de base de datos activos.
- [ ] `LOG_RESET_LINK=false` en producción.
