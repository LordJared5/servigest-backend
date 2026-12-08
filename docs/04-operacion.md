# 04 — Operación

## 1. Requisitos

- Node.js 20 o superior.
- pnpm mediante Corepack (`corepack enable` o usar siempre `corepack pnpm`).
- PostgreSQL 16 o superior (también se puede levantar con Docker desde el monorepo original).

## 2. Instalación

```powershell
cd servigest-backend
corepack pnpm install --frozen-lockfile
copy .env.example .env
# Ajustar DATABASE_URL, JWT_SECRET, CORS_ORIGIN y WEB_URL
corepack pnpm prisma:generate
corepack pnpm exec prisma migrate deploy
corepack pnpm dev
```

La API queda en `http://localhost:3000/api`. Swagger UI solo en desarrollo.

## 3. Base de datos

La migración inicial `20261129000000_init` crea el esquema completo, incluidas las extensiones `uuid-ossp` y `citext`. Los SQL canónicos adicionales se ejecutan con:

```powershell
corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/01-init-schema.sql
corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/02-seed-data.sql
```

`01-init-schema.sql` usa `CREATE TABLE IF NOT EXISTS` e inserta roles y estados; `02-seed-data.sql` inserta especialidades, categorías, feriados, parámetros y cuentas demo. Si la base se creó con los SQL en lugar de Prisma, marcar la migración como aplicada:

```powershell
corepack pnpm exec prisma migrate resolve --applied 20261129000000_init --schema prisma/schema.prisma
```

En este entorno de trabajo se usa una instancia aislada en el puerto **5434** (usuario `servigest`, base `servigest`, trust local) para no interferir con el PostgreSQL existente en 5432.

## 4. Variables de entorno

| Variable | Uso |
| :--- | :--- |
| `NODE_ENV`, `PORT` | Entorno y puerto (3000). |
| `DATABASE_URL` | Cadena de conexión PostgreSQL con `schema=public`. |
| `JWT_SECRET`, `JWT_ISSUER`, `JWT_AUDIENCE` | Firma y validación del token. |
| `ACCESS_TOKEN_TTL`, `REFRESH_TOKEN_TTL_DAYS` | Vigencia de sesión. |
| `CORS_ORIGIN`, `WEB_URL` | Origen permitido y URL del frontend. |
| `APP_TIMEZONE` | Zona operativa (`America/Guayaquil`). |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_SECURE`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM` | Correo de recuperación. |
| `LOG_RESET_LINK` | Solo desarrollo: imprime el enlace de restablecimiento en logs. Nunca en producción. |
| `STORAGE_DRIVER`, `STORAGE_LOCAL_PATH` | Almacenamiento de adjuntos. |
| `LOG_LEVEL` | Nivel de logging. |
| `LOGIN_RATE_LIMIT_MAX_ATTEMPTS`, `LOGIN_RATE_LIMIT_WINDOW_MS` | Límite de intentos de login. |

## 5. Verificación

```powershell
corepack pnpm typecheck
corepack pnpm test
corepack pnpm test:integration   # RUN_DB_TESTS=true, requiere base de prueba
corepack pnpm test:performance   # RUN_PERF_TESTS=true, objetivo p95 < 2 s
corepack pnpm build
```

Estructura de pruebas: `tests/unit` (dominio, SLA, máquina de estados, errores, seguridad, módulos), `tests/integration`, `tests/performance`.

Comprobación rápida de operación:

```powershell
Invoke-RestMethod http://localhost:3000/api/health
# { status: "UP", db: "UP", ... }
```

## 6. Despliegue

`render.yaml` define el servicio `servigest-api` usando el `Dockerfile` de la raíz. Antes de arrancar ejecuta `prisma migrate deploy` y expone `/api/health` para el healthcheck.

Checklist de publicación:

1. Crear la base PostgreSQL administrada y copiar su `DATABASE_URL`.
2. Importar el Blueprint de Render desde `render.yaml`.
3. Cargar `01-init-schema.sql` y `02-seed-data.sql` una sola vez.
4. Configurar `CORS_ORIGIN` y `WEB_URL` con la URL de Vercel del frontend y los `SMTP_*`.
5. Cambiar o deshabilitar las cuentas demo antes de exponer el servicio.
6. Verificar con `.\scripts\verificar-despliegue.ps1 -ApiUrl https://<api>/`.

En Docker local, el `docker-compose.yml` del monorepo original levanta `db`, `api` y `web`; el contenedor de la API usa el puerto interno 3000 y el frontend en `:8080` redirige `/api` hacia él, por lo que no se requiere CORS ni `VITE_API_URL`.

## 7. Notas de operación

- Los logs HTTP incluyen `requestId`, método, URL, estado y duración.
- SSE desactiva el buffering con `X-Accel-Buffering: no` y envía heartbeat cada 25 s.
- El acento visual y las reglas de negocio se documentan en `servigest-frontend/docs/` y en `docs/03-reglas-negocio.md` respectivamente.
