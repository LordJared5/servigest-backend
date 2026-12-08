# 05 — Instalación

Guía paso a paso para levantar la API en un entorno local desde cero.

---

## 1. Prerrequisitos

| Herramienta | Versión | Verificación |
| :--- | :--- | :--- |
| Node.js | 20 LTS o superior | `node --version` |
| Corepack | incluido con Node 20 | `corepack --version` |
| pnpm | 12.26.0 (fijado por el repo) | `corepack pnpm --version` |
| PostgreSQL | 16 o superior | `psql --version` |
| Git | reciente | `git --version` |

> El repositorio fija `packageManager: pnpm@12.26.0`. Usa siempre `corepack pnpm ...` para que se
> respete esa versión.

### 1.1 Habilitar Corepack

```powershell
corepack enable
corepack prepare pnpm@12.26.0 --activate
```

### 1.2 Base de datos: elige una opción

**Opción A — PostgreSQL local**

Crea la base y un usuario (ajusta credenciales):

```sql
CREATE USER servigest WITH PASSWORD 'servigest';
CREATE DATABASE servigest OWNER servigest;
```

Cadena resultante:

```
postgresql://servigest:servigest@localhost:5432/servigest?schema=public
```

**Opción B — Docker**

```powershell
docker run --name servigest-db `
  -e POSTGRES_USER=servigest `
  -e POSTGRES_PASSWORD=servigest `
  -e POSTGRES_DB=servigest `
  -p 5434:5432 `
  -d postgres:16
```

Cadena resultante (puerto 5434 para no chocar con un PostgreSQL en 5432):

```
postgresql://servigest:servigest@localhost:5434/servigest?schema=public
```

**Opción C — Supabase**

Usa la cadena **Session pooler** (IPv4, puerto 5432) y añade `?sslmode=require`. Codifica caracteres
especiales de la contraseña (`@` → `%40`, `#` → `%23`).

```
postgresql://postgres.<ref>:<clave>@aws-0-<region>.pooler.supabase.com:5432/postgres?sslmode=require
```

---

## 2. Clonar e instalar

```powershell
git clone https://github.com/LordJared5/servigest-backend.git
cd servigest-backend
corepack pnpm install --frozen-lockfile
```

`pnpm install` también respeta `pnpm-workspace.yaml`, que autoriza los scripts de build de Prisma y
esbuild (necesario en pnpm 12).

---

## 3. Configurar el entorno

```powershell
copy .env.example .env
```

Edita `.env` como mínimo:

```dotenv
NODE_ENV=development
PORT=3000
DATABASE_URL=postgresql://servigest:servigest@localhost:5434/servigest?schema=public
JWT_SECRET=un_secreto_largo_y_aleatorio_para_desarrollo
CORS_ORIGIN=http://localhost:5173
WEB_URL=http://localhost:5173
APP_TIMEZONE=America/Guayaquil
```

Notas:

- `CORS_ORIGIN` debe ser el origen exacto del frontend, **sin barra final**.
- En desarrollo con frontend y API en el mismo host/puerto puedes usar `COOKIE_SAMESITE=lax`.
- Si no configuras SMTP, el flujo de recuperación de contraseña no envía correos; con
  `LOG_RESET_LINK=true` el enlace aparece en el log.
- No subas `.env` al repositorio (está en `.gitignore`).

Tabla completa de variables en [04 — Operación](04-operacion.md#2-variables-de-entorno).

---

## 4. Preparar la base de datos

```powershell
# Genera el cliente Prisma
corepack pnpm prisma:generate

# Aplica migraciones
corepack pnpm exec prisma migrate deploy
```

### 4.1 Datos demo (recomendado en desarrollo)

```powershell
corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/01-init-schema.sql
corepack pnpm exec prisma db execute --schema prisma/schema.prisma --file database/02-seed-data.sql
```

Esto crea roles, estados, catálogos, feriados, parámetros, clientes/sedes/equipos demo y las cuentas:

| Correo | Rol | Contraseña |
| :--- | :--- | :--- |
| `admin@servigest.ec` | ADMIN | `ServiGest2026*` |
| `coordinador@servigest.ec` | COORDINADOR | `ServiGest2026*` |
| `tecnico@servigest.ec` | TECNICO | `ServiGest2026*` |
| `cliente@servigest.ec` | CLIENTE | `ServiGest2026*` |

### 4.2 Si la base ya existía con SQL

Si creaste las tablas manualmente (por ejemplo, en el SQL Editor de Supabase) y `migrate deploy`
falla con `P3005`:

```powershell
corepack pnpm exec prisma migrate resolve --applied 20261129000000_init
corepack pnpm exec prisma migrate deploy
```

---

## 5. Levantar la API

```powershell
corepack pnpm dev
```

Salida esperada:

```
[ServiGest API] Servidor ejecutándose en http://localhost:3000
[ServiGest API] Entorno: development
```

Servicios disponibles:

| Recurso | URL |
| :--- | :--- |
| API | `http://localhost:3000/api` |
| Health | `http://localhost:3000/api/health` |
| OpenAPI | `http://localhost:3000/api/openapi.json` |
| Swagger UI | `http://localhost:3000/api/docs` (solo desarrollo) |

### 5.1 Verificar

```powershell
Invoke-RestMethod http://localhost:3000/api/health
```

Debe devolver `status: "UP"` y `db: "UP"`.

Prueba de login:

```powershell
$body = @{ email = 'admin@servigest.ec'; password = 'ServiGest2026*' } | ConvertTo-Json
$login = Invoke-RestMethod -Method Post -Uri http://localhost:3000/api/auth/login `
  -Body $body -ContentType 'application/json'
$login.data.accessToken
```

---

## 6. Flujo de trabajo diario

```powershell
corepack pnpm typecheck   # antes de commitear
corepack pnpm test        # pruebas rápidas
corepack pnpm dev         # servidor con recarga
```

Para pruebas de integración necesitas una base disponible:

```powershell
$env:RUN_DB_TESTS='true'
corepack pnpm test:integration
```

Para pruebas de rendimiento (inserta datos y mide p95):

```powershell
$env:RUN_PERF_TESTS='true'
corepack pnpm test:performance
```

---

## 7. Compilar y ejecutar producción en local

```powershell
corepack pnpm build
$env:NODE_ENV='production'
corepack pnpm start
```

El build genera `dist/` (API) y `packages/shared/dist/` (contratos). `pnpm start` ejecuta
`node dist/main.js`.

---

## 8. Problemas frecuentes

| Síntoma | Causa probable | Solución |
| :--- | :--- | :--- |
| `Can't reach database server` | PostgreSQL apagado o URL incorrecta | Verifica el servicio y `DATABASE_URL`. |
| `P3005` al migrar | Base con tablas pero sin historial Prisma | `prisma migrate resolve --applied 20261129000000_init`. |
| `P1001` en Supabase | Conexión directa IPv6 | Usa la cadena Session pooler (IPv4). |
| `EPERM`/`ENOENT` en Windows | Ruta o permisos | Ejecuta como usuario normal; evita rutas con caracteres raros. |
| `packages/shared` sin `dist` | No se compiló | `corepack pnpm build:shared` (o ejecuta `typecheck`/`build`). |
| Login responde 401 | Credenciales demo no cargadas | Ejecuta el seed. |
| CORS bloqueado | `CORS_ORIGIN` no coincide | Ajusta el origen exacto, sin barra final. |
| Cookie no se guarda | `COOKIE_SAMESITE` incorrecto | `lax` en mismo sitio; `none` + HTTPS en dominios distintos. |
| 429 al hacer login | Rate limit por pruebas | Espera la ventana (15 min) o reinicia el proceso. |

Para incidentes en producción, consulta el [Runbook](07-runbook.md).

---

## 9. Siguientes pasos

- Lee [09 — Estándares y flujo de trabajo](09-estandares.md) antes de contribuir.
- Revisa [01 — API](01-api.md) para probar los endpoints.
- Para publicar, sigue [06 — Despliegue y CI/CD](06-despliegue-ci-cd.md).
