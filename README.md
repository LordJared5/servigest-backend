# ServiGest Ecuador — API

Repositorio independiente del **backend**: Node + Express + Prisma/PostgreSQL, SSE y OpenAPI.
El frontend vive en el repositorio `servigest-web`. Ambos comparten el mismo contrato HTTP
y los tipos de `packages/shared` (copia local, ver nota al final).

## Requisitos

- Node.js 20 o superior, pnpm (Corepack).
- PostgreSQL 16 o la base administrada de Render.

## Instalación y desarrollo

```powershell
corepack pnpm install --frozen-lockfile
cp .env.example .env
# Ajustar DATABASE_URL, JWT_SECRET, CORS_ORIGIN y WEB_URL
corepack pnpm prisma:generate
corepack pnpm exec prisma migrate deploy
corepack pnpm dev
```

> `pnpm build:shared` se ejecuta automáticamente en `typecheck`, `build` y `test`
> para generar `packages/shared/dist`, que es lo que consume la API.

La API queda en `http://localhost:3000/api`; health en `/api/health` y OpenAPI en
`/api/openapi.json` (Swagger UI solo en desarrollo).

## Base de datos

`prisma/schema.prisma` y las migraciones están en `prisma/`. Los SQL canónicos
(roles, estados y cuentas demo) están en `database/`.

```powershell
$env:DATABASE_URL='postgresql://.../servigest?schema=public&sslmode=require'
corepack pnpm exec prisma migrate deploy
corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/01-init-schema.sql
corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/02-seed-data.sql
```

Si la base se creó con los SQL y no con Prisma, marcar la migración inicial como
aplicada antes de desplegar:

```powershell
corepack pnpm exec prisma migrate resolve --applied 20261129000000_init --schema prisma/schema.prisma
```

## Verificación

```powershell
corepack pnpm typecheck
corepack pnpm test
corepack pnpm test:integration
corepack pnpm test:performance
corepack pnpm build
```

## Despliegue en Render

Importar `render.yaml` como Blueprint. El servicio `servigest-api` usa
`Dockerfile` en la raíz, aplica `prisma migrate deploy` al arrancar
(`docker-entrypoint.sh`, válido también para el plan Free) y expone
`/api/health`.

Variables a completar en Render (Dashboard → Environment):

- `DATABASE_URL`: cadena **Session pooler** de Supabase (puerto 5432, IPv4).
  Render no soporta IPv6, por lo que `db.<ref>.supabase.co` no funciona. Ejemplo:
  `postgresql://postgres.<ref>:<clave>@aws-0-<region>.pooler.supabase.com:5432/postgres?sslmode=require`
  (codificar caracteres especiales: `@` → `%40`, `#` → `%23`, etc.).
- `CORS_ORIGIN`: origen exacto del frontend, sin barra final
  (`https://servigest-frontend.vercel.app`).
- `WEB_URL`: misma URL, sin barra final (se usa en los enlaces de correo).
- `COOKIE_SAMESITE=none`: Vercel y Render son dominios distintos; en
  producción ya es el valor por defecto.

En Vercel, definir `VITE_API_URL=https://servigest-api.onrender.com/api` y
volver a desplegar (Vite la incrusta en tiempo de build).

Verificación posterior:

```powershell
.\scripts\verificar-despliegue.ps1 -ApiUrl https://servigest-api.onrender.com
```

## Contratos compartidos

`packages/shared` es una copia local de los contratos Zod y tipos usados por
ambos repositorios. Si cambia un DTO, un campo JSON o un evento SSE, aplicar el
mismo cambio en `packages/shared` de **este** repo y del repo `servigest-web`.
Las rutas HTTP y los nombres de campos JSON no deben cambiar sin actualizar
ambos lados.
