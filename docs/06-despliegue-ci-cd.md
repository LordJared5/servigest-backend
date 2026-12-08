# 06 — Despliegue y CI/CD

Este documento describe cómo se publica la API y cómo debería integrarse un pipeline de
integración/entrega continua. La configuración de referencia es **Docker + Render + Supabase**, con
el frontend en **Vercel**.

> La topología visual está en [10 — Diagramas](10-diagramas.md#3-diagrama-de-despliegue).

---

## 1. Arquitectura de despliegue

```
┌────────────────┐        HTTPS/JSON + SSE        ┌─────────────────────┐
│  servigest-web │  ───────────────────────────▶  │   servigest-api     │
│  (Vercel)      │  ◀───────────────────────────  │   (Render Docker)   │
└────────────────┘        notifications/stream    └──────────┬──────────┘
                                                             │ Prisma
                                                             ▼
                                                  ┌─────────────────────┐
                                                  │  PostgreSQL 16      │
                                                  │  (Supabase pooler)  │
                                                  └─────────────────────┘
```

- El frontend llama a `VITE_API_URL=https://<api>/api`.
- La API permite CORS solo desde `CORS_ORIGIN` y comparte cookie de refresco con
  `COOKIE_SAMESITE=none` (dominios distintos).
- La base se accede por **Session pooler** de Supabase (IPv4) porque Render no soporta IPv6.

---

## 2. Imagen Docker

`Dockerfile` es multi-stage:

1. **build**: Node 20 slim, instala pnpm 12.26.0, `libssl3`, instala dependencias con
   `--frozen-lockfile`, compila `packages/shared` y la API (`pnpm build`).
2. **runtime**: Node 20 slim, usuario no root `servigest`, copia `node_modules`, `dist`, `prisma` y
   `database`, crea `/app/storage` y usa `docker-entrypoint.sh`.

El entrypoint:

```sh
if [ "${RUN_MIGRATIONS:-true}" = "true" ]; then
  prisma migrate deploy
  # Si detecta P3005, marca la migración inicial como aplicada y reintenta
fi
exec "$@"
```

Esto permite migrar en el arranque incluso en el plan Free de Render (que no tiene
`preDeployCommand`).

Para construir y probar localmente:

```powershell
docker build -t servigest-api .
docker run --rm -p 3000:3000 `
  -e DATABASE_URL="postgresql://..." `
  -e JWT_SECRET="un_secreto_largo" `
  -e CORS_ORIGIN="http://localhost:5173" `
  -e WEB_URL="http://localhost:5173" `
  servigest-api
```

---

## 3. Blueprint de Render (`render.yaml`)

El blueprint define un servicio web Docker llamado `servigest-api`, plan Free, healthcheck
`/api/health`, con variables:

| Variable | Origen |
| :--- | :--- |
| `NODE_ENV` | `production` |
| `PORT` | `3000` |
| `DATABASE_URL` | Manual (`sync: false`) — Session pooler de Supabase. |
| `RUN_MIGRATIONS` | `true` |
| `JWT_SECRET` | Generado por Render (`generateValue: true`). |
| `JWT_ISSUER` / `JWT_AUDIENCE` | `servigest-api` / `servigest-web` |
| `ACCESS_TOKEN_TTL` / `REFRESH_TOKEN_TTL_DAYS` | `15m` / `7` |
| `CORS_ORIGIN` / `WEB_URL` | Manual — URL del frontend. |
| `APP_TIMEZONE` | `America/Guayaquil` |
| `STORAGE_DRIVER` / `STORAGE_LOCAL_PATH` | `local` / `/app/storage` |
| `SMTP_*` | Manual (opcional). |
| `LOG_RESET_LINK` | `false` |
| `LOG_LEVEL` | `info` |
| `LOGIN_RATE_LIMIT_*` | `5` / `900000` |

> No guardes credenciales reales en `render.yaml`. Usa `sync: false` y pégalas en el dashboard.

---

## 4. Pasos de publicación

1. **Crear la base** en Supabase (PostgreSQL 16).
2. **Obtener la cadena Session pooler** (puerto 5432, IPv4) y codificar caracteres especiales.
3. **Importar el Blueprint** en Render desde `render.yaml`.
4. **Cargar el SQL canónico y el seed** una sola vez (SQL Editor de Supabase o `prisma db execute`
   contra la base). El seed de demo es opcional; en producción conviene cargar solo roles, estados,
   catálogos y parámetros.
5. **Configurar variables** en Render: `DATABASE_URL`, `CORS_ORIGIN`, `WEB_URL`, `SMTP_*`.
   Confirmar `JWT_SECRET` generado y `COOKIE_SAMESITE=none`.
6. **Desplegar** y esperar el healthcheck `/api/health`.
7. **Configurar Vercel**: `VITE_API_URL=https://<api>/api` y redeploy (Vite la incrusta en build).
8. **Rotar credenciales demo** o deshabilitar las cuentas de prueba.
9. **Verificar** con el script.

```powershell
.\scripts\verificar-despliegue.ps1 -ApiUrl https://servigest-api.onrender.com
```

El script comprueba:

- `GET /api/health` con `status UP` y `db UP`.
- `GET /api/openapi.json` con rutas declaradas.
- `POST /api/auth/login` con una cuenta demo y `accessToken`.

---

## 5. Migraciones en producción

- `prisma migrate deploy` corre al arrancar el contenedor (`RUN_MIGRATIONS=true`).
- Es idempotente: si no hay migraciones pendientes, no hace nada.
- Si la base se creó con SQL y no tiene historial, el entrypoint detecta `P3005`, marca la migración
  inicial como aplicada y reintenta.
- Para desactivar migraciones automáticas (por ejemplo, si usas `preDeployCommand` en un plan pago):
  `RUN_MIGRATIONS=false`.
- Antes de un cambio de esquema destructivo, haz backup y prueba la migración en staging.

---

## 6. CI/CD recomendado

Actualmente el repositorio **no incluye un workflow de CI versionado**. El flujo recomendado es:

### 6.1 Integración continua (pull request)

En cada PR a `main` o `dev/*`:

1. Instalar con `pnpm install --frozen-lockfile`.
2. `pnpm typecheck`.
3. `pnpm test` (unitarias).
4. `pnpm build`.
5. Opcional: levantar PostgreSQL como servicio y correr `pnpm test:integration`.

Ejemplo de workflow (`.github/workflows/ci.yml`):

```yaml
name: CI

on:
  pull_request:
    branches: [main]
  push:
    branches: [main, 'dev/**']

jobs:
  build-and-test:
    runs-on: ubuntu-latest
    services:
      postgres:
        image: postgres:16
        env:
          POSTGRES_USER: servigest
          POSTGRES_PASSWORD: servigest
          POSTGRES_DB: servigest_test
        ports: ['5432:5432']
        options: >-
          --health-cmd "pg_isready -U servigest"
          --health-interval 5s
          --health-timeout 5s
          --health-retries 10
    env:
      NODE_ENV: test
      DATABASE_URL: postgresql://servigest:servigest@localhost:5432/servigest_test?schema=public
      JWT_SECRET: ci_secret_para_pruebas
      CORS_ORIGIN: http://localhost:5173
      WEB_URL: http://localhost:5173
      RUN_DB_TESTS: 'true'
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: 20
      - run: corepack enable
      - run: corepack pnpm install --frozen-lockfile
      - run: corepack pnpm prisma:generate
      - run: corepack pnpm exec prisma migrate deploy
      - run: corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/01-init-schema.sql
      - run: corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/02-seed-data.sql
      - run: corepack pnpm typecheck
      - run: corepack pnpm test
      - run: corepack pnpm test:integration
      - run: corepack pnpm build
```

### 6.2 Entrega continua

- **Render**: conecta el repo y activa *Auto-Deploy* en la rama `main`. Cada push a `main` reconstruye
  la imagen y despliega.
- **Vercel**: conecta `servigest-web`; cada push a `main` publica el frontend.
- **Orden recomendado**: primero API (migración compatible hacia atrás), luego frontend.
- **Ramas**: `dev/*` para trabajo; `main` como rama desplegable.

### 6.3 Reglas de compatibilidad

- Las migraciones deben ser **compatibles hacia atrás** (expandir y contraer): primero añadir
  columnas/tablas, desplegar API, migrar datos, y después eliminar lo obsoleto.
- No cambies nombres de campos JSON ni rutas sin actualizar `packages/shared` y el frontend.
- Mantén `pnpm-lock.yaml` actualizado y usa `--frozen-lockfile` en CI.

---

## 7. Rollback

### 7.1 Aplicación

- En Render, usa **Rollback** al deploy anterior desde el historial de despliegues.
- Si el problema es de configuración, corrige la variable de entorno y redeploy.
- Si el problema es de datos/esquema, no hagas rollback ciego: evalúa la migración y restaura backup
  si es necesario.

### 7.2 Base de datos

- Las migraciones de Prisma no se revierten automáticamente.
- Para un cambio destructivo, restaura el backup previo o aplica una migración compensatoria.
- Documenta cada migración con su plan de reversa.

### 7.3 Frontend

- En Vercel, promueve el deployment anterior desde el historial.

Checklist de rollback en [07 — Runbook](07-runbook.md#6-rollback).

---

## 8. Verificación posterior

```powershell
# Health
Invoke-RestMethod https://servigest-api.onrender.com/api/health

# OpenAPI
Invoke-RestMethod https://servigest-api.onrender.com/api/openapi.json | Select-Object -ExpandProperty info

# Script completo
.\scripts\verificar-despliegue.ps1 -ApiUrl https://servigest-api.onrender.com
```

Si el health falla, revisa en este orden:

1. Logs de Render (migración, conexión a base, crash al arrancar).
2. `DATABASE_URL` y conectividad (Session pooler, IPv4, `sslmode=require`).
3. Variables obligatorias (`JWT_SECRET`, `CORS_ORIGIN`, `WEB_URL`).
4. Estado de Supabase (proyecto pausado, límites, credenciales).
