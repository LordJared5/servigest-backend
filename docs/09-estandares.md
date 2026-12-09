# 09 — Estándares y flujo de trabajo

Convenciones para contribuir al backend de ServiGest Ecuador. El objetivo es mantener el código
consistente con el estilo existente y evitar romper el contrato con el frontend.

---

## 1. Estructura del repositorio

```
servigest-backend/
├── src/
│   ├── main.ts                 # punto de entrada
│   ├── app.ts                  # configuración de Express y montaje de rutas
│   ├── domain/                 # reglas puras (sin Express/Prisma)
│   │   ├── errors/
│   │   ├── sla/
│   │   └── state-machine/
│   ├── modules/                # un módulo por dominio
│   │   ├── auth/
│   │   ├── users/
│   │   ├── clients/
│   │   ├── technicians/
│   │   ├── catalogs/
│   │   ├── requests/
│   │   ├── attachments/
│   │   ├── notifications/
│   │   └── dashboard/
│   ├── presentation/
│   │   ├── middlewares/        # auth, request-id, rate-limit, error-handler
│   │   └── routes/             # health, docs
│   ├── infrastructure/         # Prisma, mailer, logging, SSE
│   └── docs/                   # OpenAPI
├── packages/shared/            # contratos Zod y tipos compartidos
├── prisma/
│   ├── schema.prisma
│   └── migrations/
├── database/                   # SQL canónico y seed
├── tests/
│   ├── unit/
│   ├── integration/
│   └── performance/
├── scripts/                    # verificación de despliegue
├── docs/                       # documentación
├── Dockerfile
├── docker-entrypoint.sh
├── render.yaml
└── package.json
```

### 1.1 Capas

- `presentation`: recibe HTTP, valida y delega. No contiene reglas de negocio.
- `modules/<dominio>`: `controller → service → repository`. El controller valida con Zod y traduce a
  HTTP; el service orquesta reglas y transacciones; el repository habla con Prisma.
- `domain`: funciones y clases puras (máquina de estados, SLA). Sin imports de Express ni Prisma.
- `infrastructure`: implementaciones concretas (Prisma, correo, logging, SSE).

La dependencia apunta hacia adentro. Un módulo no debe importar otro módulo de presentación.

---

## 2. Convenciones de código

### 2.1 Nombres

- **Dominio y variables de negocio en español:** `solicitud`, `tecnico`, `cliente`, `estado`.
- **Términos técnicos en inglés cuando son estándar:** `service`, `repository`, `controller`,
  `router`, `request`, `response`.
- **Clases y tipos:** `PascalCase` (`ServicioSolicitudes`, `RegistroSolicitud`).
- **Funciones y variables:** `camelCase` (`crearSolicitud`, `dueAt`).
- **Constantes:** `UPPER_SNAKE_CASE` (`TRANSICIONES`, `HORAS_SLA`).
- **Archivos:** `kebab-case` con sufijo de capa (`requests.service.ts`,
  `transitions.ts`, `error-handler.ts`).
- **Base de datos:** `snake_case` (mapeado desde Prisma con `@map` / `@@map`).

Mantén los nombres de campos JSON **estables**: son el contrato con el frontend.

### 2.2 TypeScript

- `strict: true`. Evita `any`; usa tipos explícitos en interfaces públicas.
- Los imports relativos incluyen la extensión `.ts` (configuración
  `allowImportingTsExtensions` + `rewriteRelativeImportExtensions`).
- Usa `import type` para tipos.
- No dejes `console.log` en código de producción; usa `registrador` (pino).
- Maneja errores con `ErrorDominio` y deja que el middleware central los traduzca.

### 2.3 Validación

- Los DTO se definen con **Zod en `packages/shared`**, no en el controller.
- El controller hace `esquema.parse(req.body)` / `.parse(req.query)`.
- Los errores Zod se convierten en `422 VALIDACION_FALLIDA` con `details`.
- No confíes en datos del cliente para reglas de negocio: valida también en el service.

### 2.4 Errores

- Lanza `new ErrorDominio(codigo, httpStatus, mensaje)` para errores esperados.
- Los códigos viven en `packages/shared/src/errors.ts`.
- No expongas detalles internos ni stack traces al cliente.
- Registra el `requestId` en logs para correlacionar.

### 2.5 Formato

- 2 espacios de indentación, comillas simples, punto y coma.
- Ancho de línea ~100 caracteres.
- Un archivo, una responsabilidad.
- Comenta el **por qué** de lógica no obvia, no el qué.

> Actualmente no hay ESLint/Prettier configurados en el repositorio. Si se añaden, deben aplicarse en
> CI y no reformatear masivamente el código existente.

---

## 3. Flujo de Git

### 3.1 Ramas

| Rama | Uso |
| :--- | :--- |
| `main` | Rama desplegable y estable. |
| `dev/<nombre>` | Trabajo individual (por ejemplo, `dev/neil`). |
| `feature/<tema>` | Funcionalidad acotada (opcional). |
| `fix/<tema>` | Corrección (opcional). |

Crea tu rama desde `main` actualizado:

```powershell
git switch main
git pull --ff-only
git switch -c dev/<tu-nombre>
git push -u origin dev/<tu-nombre>
```

### 3.2 Commits

Usa **Conventional Commits**:

```
<tipo>(<alcance>): <descripción corta en imperativo>
```

Tipos: `feat`, `fix`, `docs`, `test`, `refactor`, `chore`, `perf`, `build`, `ci`.

Ejemplos:

```
feat(solicitudes): permitir reasignación con motivo
fix(auth): corregir expiración del refresh token
docs(api): documentar códigos de error
test(sla): cubrir feriados y almuerzo
```

Reglas:

- Descripción en minúsculas, sin punto final, ≤ 72 caracteres.
- Un commit = un cambio lógico.
- No mezcles refactors masivos con cambios funcionales.
- No commitees `.env`, `dist/`, `node_modules/` ni `storage/`.

### 3.3 Pull requests

1. Actualiza tu rama con `main` (`git rebase main` o merge).
2. Asegura `typecheck`, `test` y `build` en verde.
3. Describe el cambio, el motivo y cómo probarlo.
4. Incluye capturas o ejemplos de request/response si cambia la API.
5. Si cambias el contrato, actualiza `packages/shared` y avisa al equipo de frontend.
6. Revisa que no haya secretos ni datos personales.

### 3.4 Sincronización de contratos

`packages/shared` es una **copia local** en cada repositorio. Al cambiar un DTO, evento SSE o campo
JSON:

1. Aplica el cambio en `packages/shared` de `servigest-backend`.
2. Aplica el mismo cambio en `packages/shared` de `servigest-web`.
3. Verifica que ambos compilen (`pnpm build:shared`).
4. Documenta el cambio en `docs/01-api.md` si afecta la API.

---

## 4. Pruebas

### 4.1 Estructura

| Carpeta | Qué prueba | Cómo se ejecuta |
| :--- | :--- | :--- |
| `tests/unit` | Dominio (SLA, estados), seguridad, errores, módulos, esquemas. | `pnpm test` / `pnpm test:unit` |
| `tests/unit/**/*.node.test.ts` | Pruebas con `node:test`. | `pnpm test:node` |
| `tests/integration` | API contra PostgreSQL real. | `RUN_DB_TESTS=true pnpm test:integration` |
| `tests/performance` | Dashboard con 10 000 solicitudes (p95 < 2 s). | `RUN_PERF_TESTS=true pnpm test:performance` |

### 4.2 Reglas

- Toda regla de negocio nueva debe tener prueba unitaria en `domain` o en el service.
- Todo endpoint nuevo debe tener al menos una prueba de integración si toca la base.
- Las pruebas no dependen del orden de ejecución.
- Usa datos de prueba aislados; limpia lo que crees.
- No commitees pruebas que requieran servicios externos sin marcar el flag correspondiente.

### 4.3 Comandos

```powershell
corepack pnpm typecheck
corepack pnpm test
corepack pnpm test:unit
corepack pnpm test:node
$env:RUN_DB_TESTS='true'; corepack pnpm test:integration
$env:RUN_PERF_TESTS='true'; corepack pnpm test:performance
corepack pnpm build
```

---

## 5. Base de datos y migraciones

- Cambia `prisma/schema.prisma` y genera una migración:

  ```powershell
  corepack pnpm exec prisma migrate dev --name <nombre_descriptivo>
  ```

- Revisa el SQL generado antes de commitear.
- Mantén compatibilidad hacia atrás: añade columnas como nullable o con default antes de hacerlas
  obligatorias.
- Actualiza `database/01-init-schema.sql` si el cambio debe reflejarse en el esquema canónico.
- Actualiza `docs/02-modelo-datos.md` con el campo nuevo.
- No edites migraciones ya aplicadas en producción.

---

## 6. Seguridad en el desarrollo

- Nunca commitear secretos. Usa `.env` local.
- No loguear contraseñas, tokens ni cookies (pino ya los redacta).
- Valida y sanea entradas; no concatenes SQL.
- Revisa permisos por rol en cada endpoint nuevo.
- Los archivos subidos se validan por MIME y tamaño; no confíes en la extensión.
- Reporta vulnerabilidades de forma privada al equipo, no en un issue público.

---

## 7. Documentación

- Todo cambio de API actualiza `docs/01-api.md`.
- Todo cambio de esquema actualiza `docs/02-modelo-datos.md`.
- Toda regla nueva actualiza `docs/03-reglas-negocio.md`.
- Una decisión de arquitectura relevante se registra como ADR en `docs/adr/`.
- Los cambios operativos actualizan `docs/04`, `05`, `06` o `07` según corresponda.
- Si cambia una ruta, tabla, transición o topología, actualiza el diagrama correspondiente en
  [`docs/diagramas/`](diagramas/) y su índice en [`docs/10-diagramas.md`](10-diagramas.md). Los
  diagramas son archivos `.drawio` editables con draw.io o la extensión Draw.io Integration de VS Code.

---

## 8. Checklist antes de abrir un PR

- [ ] `corepack pnpm typecheck` sin errores.
- [ ] `corepack pnpm test` en verde.
- [ ] `corepack pnpm build` correcto.
- [ ] Migraciones revisadas y compatibles.
- [ ] Contratos de `packages/shared` sincronizados.
- [ ] Documentación actualizada.
- [ ] Sin secretos ni archivos generados en el commit.
- [ ] Descripción del PR con pasos de prueba.
